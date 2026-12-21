//! Repositorio en memoria para probar las reglas sin PostgreSQL.

use std::{collections::HashMap, sync::Mutex};

use async_trait::async_trait;
use chrono::{DateTime, Utc};
use uuid::Uuid;

use super::{
    model::Lap,
    repository::{Catalog, InsertOutcome, RaceRepository, RepositoryError},
};

pub struct InMemoryRaceRepository {
    laps: Mutex<HashMap<Uuid, Lap>>,
}

impl InMemoryRaceRepository {
    pub fn new() -> Self {
        Self {
            laps: Mutex::new(HashMap::new()),
        }
    }
}

#[async_trait]
impl RaceRepository for InMemoryRaceRepository {
    async fn catalog(&self) -> Result<Catalog, RepositoryError> {
        Ok(Catalog {
            drivers: (1..=12).map(|n| format!("drv-{n:02}")).collect(),
            tracks: ["trk-costa".into(), "trk-andes".into()].into(),
        })
    }

    async fn insert_if_absent(&self, lap: &Lap) -> Result<InsertOutcome, RepositoryError> {
        let mut laps = self.laps.lock().unwrap();
        if let Some(saved) = laps.get(&lap.id) {
            return Ok(InsertOutcome::AlreadyExists(saved.clone()));
        }
        laps.insert(lap.id, lap.clone());
        Ok(InsertOutcome::Inserted)
    }

    async fn laps_for_track(&self, track_id: &str) -> Result<Vec<Lap>, RepositoryError> {
        let laps = self.laps.lock().unwrap();
        Ok(laps
            .values()
            .filter(|lap| lap.track_id == track_id)
            .cloned()
            .collect())
    }

    async fn has_laps_received_after(
        &self,
        track_id: &str,
        after: DateTime<Utc>,
    ) -> Result<bool, RepositoryError> {
        let laps = self.laps.lock().unwrap();
        Ok(laps
            .values()
            .any(|lap| lap.track_id == track_id && lap.received_at > after))
    }
}
