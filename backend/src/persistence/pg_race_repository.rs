use async_trait::async_trait;
use chrono::{DateTime, Utc};
use sqlx::{FromRow, PgPool};
use uuid::Uuid;

use crate::business::{Catalog, InsertOutcome, Lap, RaceRepository, RepositoryError};

const SELECT_LAP: &str =
    "SELECT id, driver_id, track_id, lap_ms, recorded_at, received_at FROM laps";

pub struct PgRaceRepository {
    pool: PgPool,
}

impl PgRaceRepository {
    pub fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

/// Fila de la tabla. Se separa de `Lap` para que el modelo de negocio no
/// tenga que derivar nada de `sqlx`.
#[derive(FromRow)]
struct LapRow {
    id: Uuid,
    driver_id: String,
    track_id: String,
    lap_ms: i64,
    recorded_at: DateTime<Utc>,
    received_at: DateTime<Utc>,
}

impl From<LapRow> for Lap {
    fn from(row: LapRow) -> Self {
        Lap {
            id: row.id,
            driver_id: row.driver_id,
            track_id: row.track_id,
            lap_ms: row.lap_ms,
            recorded_at: row.recorded_at,
            received_at: row.received_at,
        }
    }
}

fn storage_error(error: sqlx::Error) -> RepositoryError {
    RepositoryError(error.to_string())
}

#[async_trait]
impl RaceRepository for PgRaceRepository {
    async fn catalog(&self) -> Result<Catalog, RepositoryError> {
        let drivers: Vec<String> = sqlx::query_scalar("SELECT id FROM drivers")
            .fetch_all(&self.pool)
            .await
            .map_err(storage_error)?;
        let tracks: Vec<String> = sqlx::query_scalar("SELECT id FROM tracks")
            .fetch_all(&self.pool)
            .await
            .map_err(storage_error)?;
        Ok(Catalog {
            drivers: drivers.into_iter().collect(),
            tracks: tracks.into_iter().collect(),
        })
    }

    async fn insert_if_absent(&self, lap: &Lap) -> Result<InsertOutcome, RepositoryError> {
        // Una sola sentencia: "comprobar y luego insertar" dejaría un hueco en el
        // que dos envíos simultáneos creerían ser el primero.
        let result = sqlx::query(
            "INSERT INTO laps (id, driver_id, track_id, lap_ms, recorded_at, received_at)
             VALUES ($1, $2, $3, $4, $5, $6)
             ON CONFLICT (id) DO NOTHING",
        )
        .bind(lap.id)
        .bind(&lap.driver_id)
        .bind(&lap.track_id)
        .bind(lap.lap_ms)
        .bind(lap.recorded_at)
        .bind(lap.received_at)
        .execute(&self.pool)
        .await
        .map_err(storage_error)?;

        if result.rows_affected() == 1 {
            return Ok(InsertOutcome::Inserted);
        }
        let saved: LapRow = sqlx::query_as(&format!("{SELECT_LAP} WHERE id = $1"))
            .bind(lap.id)
            .fetch_one(&self.pool)
            .await
            .map_err(storage_error)?;
        Ok(InsertOutcome::AlreadyExists(saved.into()))
    }

    async fn laps_for_track(&self, track_id: &str) -> Result<Vec<Lap>, RepositoryError> {
        let rows: Vec<LapRow> = sqlx::query_as(&format!("{SELECT_LAP} WHERE track_id = $1"))
            .bind(track_id)
            .fetch_all(&self.pool)
            .await
            .map_err(storage_error)?;
        Ok(rows.into_iter().map(Lap::from).collect())
    }

    async fn has_laps_received_after(
        &self,
        track_id: &str,
        after: DateTime<Utc>,
    ) -> Result<bool, RepositoryError> {
        sqlx::query_scalar(
            "SELECT EXISTS (SELECT 1 FROM laps WHERE track_id = $1 AND received_at > $2)",
        )
        .bind(track_id)
        .bind(after)
        .fetch_one(&self.pool)
        .await
        .map_err(storage_error)
    }
}
