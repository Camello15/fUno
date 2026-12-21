//! Capa de negocio: las reglas del juego.
//!
//! No conoce HTTP ni SQL. Por eso las reglas se prueban en memoria y seguirían
//! intactas si mañana cambiara el framework web o la base de datos.

mod error;
#[cfg(test)]
pub mod memory;
mod model;
mod repository;
mod scoring;
mod service;

pub use error::DomainError;
pub use model::{Lap, Leaderboard, LeaderboardEntry, NewLap, Registration};
pub use repository::{Catalog, InsertOutcome, RaceRepository, RepositoryError};
pub use service::RaceService;
