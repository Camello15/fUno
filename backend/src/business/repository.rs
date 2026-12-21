use std::collections::HashSet;

use async_trait::async_trait;
use chrono::{DateTime, Utc};
use thiserror::Error;

use super::model::Lap;

/// Error opaco: el negocio sabe que el almacenamiento falló, no con qué motor.
#[derive(Debug, Error)]
#[error("{0}")]
pub struct RepositoryError(pub String);

/// Identificadores válidos de pilotos y circuitos.
#[derive(Debug, Clone, Default)]
pub struct Catalog {
    pub drivers: HashSet<String>,
    pub tracks: HashSet<String>,
}

#[derive(Debug, Clone)]
pub enum InsertOutcome {
    Inserted,
    /// Ya había una vuelta con ese id; se devuelve la guardada.
    AlreadyExists(Lap),
}

/// Lo que el negocio necesita del almacenamiento. El trait vive aquí, y no en
/// `persistence`, para que la dependencia apunte hacia el negocio.
#[async_trait]
pub trait RaceRepository: Send + Sync {
    async fn catalog(&self) -> Result<Catalog, RepositoryError>;

    /// Debe ser atómico: dos llamadas simultáneas con el mismo id guardan una.
    async fn insert_if_absent(&self, lap: &Lap) -> Result<InsertOutcome, RepositoryError>;

    async fn laps_for_track(&self, track_id: &str) -> Result<Vec<Lap>, RepositoryError>;

    async fn has_laps_received_after(
        &self,
        track_id: &str,
        after: DateTime<Utc>,
    ) -> Result<bool, RepositoryError>;
}
