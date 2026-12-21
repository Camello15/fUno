use std::sync::Arc;

use chrono::{DateTime, Duration, SubsecRound, Utc};

use super::{
    error::DomainError,
    model::{Lap, Leaderboard, NewLap, Registration},
    repository::{Catalog, InsertOutcome, RaceRepository},
    scoring,
};

/// Una vuelta debe durar MÁS que esto; por debajo es trampa o dato corrupto.
const MIN_LAP_MS: i64 = 40_000;
const MAX_BATCH: usize = 500;
/// Margen para no perder vueltas que estaban guardándose durante la consulta.
const CURSOR_MARGIN: Duration = Duration::seconds(5);

#[derive(Clone)]
pub struct RaceService {
    repository: Arc<dyn RaceRepository>,
}

impl RaceService {
    pub fn new(repository: Arc<dyn RaceRepository>) -> Self {
        Self { repository }
    }

    pub async fn register_lap(&self, lap: NewLap) -> Result<Registration, DomainError> {
        let catalog = self.repository.catalog().await?;
        self.register_with(&catalog, lap).await
    }

    /// Cada vuelta tiene su propio resultado: una inválida no bloquea al resto.
    /// Solo un fallo de almacenamiento aborta el lote, y reintentarlo es seguro
    /// porque registrar es idempotente.
    pub async fn register_batch(
        &self,
        laps: Vec<NewLap>,
    ) -> Result<Vec<Result<Registration, DomainError>>, DomainError> {
        if laps.is_empty() || laps.len() > MAX_BATCH {
            return Err(DomainError::InvalidBatchSize { max: MAX_BATCH });
        }
        let catalog = self.repository.catalog().await?;
        let mut results = Vec::with_capacity(laps.len());
        for lap in laps {
            match self.register_with(&catalog, lap).await {
                Err(error @ DomainError::Repository(_)) => return Err(error),
                result => results.push(result),
            }
        }
        Ok(results)
    }

    pub async fn leaderboard(
        &self,
        track_id: &str,
        updated_after: Option<DateTime<Utc>>,
    ) -> Result<Leaderboard, DomainError> {
        // Se toma ANTES de leer: lo que llegue durante la consulta saldrá en la próxima.
        let server_time = Utc::now() - CURSOR_MARGIN;

        if !self.repository.catalog().await?.tracks.contains(track_id) {
            return Err(DomainError::UnknownTrack);
        }
        let changed = match updated_after {
            Some(after) => {
                self.repository
                    .has_laps_received_after(track_id, after)
                    .await?
            }
            None => true,
        };
        // Se envía completa: una vuelta puede mover la posición y los puntos de todos.
        let entries = if changed {
            scoring::rank(&self.repository.laps_for_track(track_id).await?)
        } else {
            Vec::new()
        };
        Ok(Leaderboard {
            track_id: track_id.to_owned(),
            changed,
            server_time,
            entries,
        })
    }

    async fn register_with(
        &self,
        catalog: &Catalog,
        new: NewLap,
    ) -> Result<Registration, DomainError> {
        if new.lap_ms <= MIN_LAP_MS {
            return Err(DomainError::LapTooFast { min_ms: MIN_LAP_MS });
        }
        if !catalog.drivers.contains(&new.driver_id) {
            return Err(DomainError::UnknownDriver);
        }
        if !catalog.tracks.contains(&new.track_id) {
            return Err(DomainError::UnknownTrack);
        }
        let lap = Lap {
            id: new.id,
            driver_id: new.driver_id,
            track_id: new.track_id,
            lap_ms: new.lap_ms,
            // Precisión fija de microsegundos: si el almacenamiento guardara menos
            // decimales que los recibidos, un reenvío idéntico parecería distinto.
            recorded_at: new.recorded_at.trunc_subsecs(6),
            received_at: Utc::now().trunc_subsecs(6),
        };
        match self.repository.insert_if_absent(&lap).await? {
            InsertOutcome::Inserted => Ok(Registration::Accepted),
            InsertOutcome::AlreadyExists(saved) if saved.same_content(&lap) => {
                Ok(Registration::Duplicate)
            }
            InsertOutcome::AlreadyExists(_) => Err(DomainError::IdConflict),
        }
    }
}

#[cfg(test)]
mod tests {
    use chrono::TimeZone;
    use uuid::Uuid;

    use super::super::memory::InMemoryRaceRepository;
    use super::*;

    const TRACK: &str = "trk-costa";

    fn service() -> RaceService {
        RaceService::new(Arc::new(InMemoryRaceRepository::new()))
    }

    fn at(second: u32) -> DateTime<Utc> {
        Utc.with_ymd_and_hms(2026, 1, 1, 12, 0, second).unwrap()
    }

    fn lap(driver: &str, lap_ms: i64) -> NewLap {
        NewLap {
            id: Uuid::new_v4(),
            driver_id: driver.into(),
            track_id: TRACK.into(),
            lap_ms,
            recorded_at: at(0),
        }
    }

    #[tokio::test]
    async fn lap_time_limit_is_exclusive() {
        let service = service();
        for bad in [-1, 0, 40_000] {
            assert!(matches!(
                service.register_lap(lap("drv-01", bad)).await,
                Err(DomainError::LapTooFast { .. })
            ));
        }
        assert_eq!(
            service.register_lap(lap("drv-01", 40_001)).await.unwrap(),
            Registration::Accepted
        );
    }

    #[tokio::test]
    async fn unknown_driver_and_track_are_rejected() {
        let service = service();
        assert!(matches!(
            service.register_lap(lap("nadie", 70_000)).await,
            Err(DomainError::UnknownDriver)
        ));
        let mut other = lap("drv-01", 70_000);
        other.track_id = "ninguno".into();
        assert!(matches!(
            service.register_lap(other).await,
            Err(DomainError::UnknownTrack)
        ));
        assert!(matches!(
            service.leaderboard("ninguno", None).await,
            Err(DomainError::UnknownTrack)
        ));
    }

    #[tokio::test]
    async fn resending_is_idempotent_even_with_nanoseconds() {
        let service = service();
        let mut original = lap("drv-01", 70_000);
        original.recorded_at += Duration::nanoseconds(123_456_789);
        service.register_lap(original.clone()).await.unwrap();
        assert_eq!(
            service.register_lap(original).await.unwrap(),
            Registration::Duplicate
        );
    }

    #[tokio::test]
    async fn same_id_with_other_data_conflicts_and_keeps_the_original() {
        let service = service();
        let original = lap("drv-01", 70_000);
        let mut altered = original.clone();
        altered.lap_ms = 50_000;
        service.register_lap(original).await.unwrap();
        assert!(matches!(
            service.register_lap(altered).await,
            Err(DomainError::IdConflict)
        ));
        let board = service.leaderboard(TRACK, None).await.unwrap();
        assert_eq!(board.entries[0].best_lap_ms, 70_000);
    }

    #[tokio::test]
    async fn batch_reports_each_lap_separately() {
        let service = service();
        let good = lap("drv-01", 70_000);
        let results = service
            .register_batch(vec![
                good.clone(),
                good,
                lap("drv-02", 10),
                lap("drv-03", 80_000),
            ])
            .await
            .unwrap();
        assert!(matches!(results[0], Ok(Registration::Accepted)));
        assert!(matches!(results[1], Ok(Registration::Duplicate)));
        assert!(matches!(results[2], Err(DomainError::LapTooFast { .. })));
        assert!(matches!(results[3], Ok(Registration::Accepted)));
    }

    #[tokio::test]
    async fn batch_size_is_limited() {
        let service = service();
        for size in [0, MAX_BATCH + 1] {
            let laps = (0..size).map(|_| lap("drv-01", 70_000)).collect();
            assert!(matches!(
                service.register_batch(laps).await,
                Err(DomainError::InvalidBatchSize { .. })
            ));
        }
        let full = (0..MAX_BATCH).map(|_| lap("drv-01", 70_000)).collect();
        assert_eq!(service.register_batch(full).await.unwrap().len(), MAX_BATCH);
    }

    #[tokio::test]
    async fn points_use_best_lap_and_eleventh_scores_zero() {
        let service = service();
        for n in 1..=12 {
            let driver = format!("drv-{n:02}");
            service
                .register_lap(lap(&driver, 90_000 + n))
                .await
                .unwrap();
            service
                .register_lap(lap(&driver, 70_000 + n))
                .await
                .unwrap();
        }
        let board = service.leaderboard(TRACK, None).await.unwrap();
        let points: Vec<u32> = board.entries.iter().map(|e| e.points).collect();
        assert_eq!(points, [25, 18, 15, 12, 10, 8, 6, 4, 2, 1, 0, 0]);
        assert_eq!(board.entries[0].driver_id, "drv-01");
        assert_eq!(board.entries[0].best_lap_ms, 70_001);
        assert_eq!(board.entries[11].position, 12);
    }

    #[tokio::test]
    async fn ties_go_to_the_earliest_lap_then_to_the_lowest_id() {
        let service = service();
        let make = |driver: &str, id: u128, second| NewLap {
            id: Uuid::from_u128(id),
            recorded_at: at(second),
            ..lap(driver, 70_000)
        };
        for new in [
            make("drv-01", 1, 9),
            make("drv-02", 3, 5),
            make("drv-03", 2, 5),
        ] {
            service.register_lap(new).await.unwrap();
        }
        let board = service.leaderboard(TRACK, None).await.unwrap();
        let order: Vec<&str> = board.entries.iter().map(|e| e.driver_id.as_str()).collect();
        assert_eq!(order, ["drv-03", "drv-02", "drv-01"]);
    }

    #[tokio::test]
    async fn updated_after_reports_changes_only_when_there_are_any() {
        let service = service();
        let first = service.leaderboard(TRACK, None).await.unwrap();
        assert!(first.changed);

        let quiet = service
            .leaderboard(TRACK, Some(first.server_time))
            .await
            .unwrap();
        assert!(!quiet.changed);

        for n in 1..=2 {
            let driver = format!("drv-{n:02}");
            service.register_lap(lap(&driver, 70_000)).await.unwrap();
        }
        let updated = service
            .leaderboard(TRACK, Some(first.server_time))
            .await
            .unwrap();
        assert!(updated.changed);
        assert_eq!(updated.entries.len(), 2);

        let future = Utc::now() + Duration::minutes(1);
        let none = service.leaderboard(TRACK, Some(future)).await.unwrap();
        assert!(!none.changed && none.entries.is_empty());
    }
}
