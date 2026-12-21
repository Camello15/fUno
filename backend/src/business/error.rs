use thiserror::Error;

use super::repository::RepositoryError;

/// Errores en el lenguaje del dominio. Aquí no hay códigos HTTP: decidir que
/// `IdConflict` es un 409 es tarea de `presentation`.
#[derive(Debug, Error)]
pub enum DomainError {
    #[error("el tiempo de vuelta debe ser mayor que {min_ms} ms")]
    LapTooFast { min_ms: i64 },
    #[error("el piloto no existe")]
    UnknownDriver,
    #[error("el circuito no existe")]
    UnknownTrack,
    #[error("ya existe una vuelta con ese id y datos distintos")]
    IdConflict,
    #[error("el lote debe tener entre 1 y {max} vueltas")]
    InvalidBatchSize { max: usize },
    #[error("fallo de almacenamiento")]
    Repository(#[from] RepositoryError),
}
