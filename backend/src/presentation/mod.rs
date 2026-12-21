//! Capa de presentación: traduce entre HTTP/JSON y el negocio.
//!
//! Decide códigos de estado y formato, nunca reglas: si una vuelta es válida
//! lo dice `RaceService`, para que valga igual por `/laps` que por `/sync/batch`.

mod dto;
mod error;
mod handlers;

use axum::{
    Router,
    routing::{get, post},
};

use crate::business::RaceService;

pub fn router(service: RaceService) -> Router {
    Router::new()
        .route("/laps", post(handlers::create_lap))
        .route("/sync/batch", post(handlers::sync_batch))
        .route("/leaderboard", get(handlers::leaderboard))
        .with_state(service)
}

#[cfg(test)]
mod tests;
