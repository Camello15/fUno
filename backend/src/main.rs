//! Único lugar que conoce las tres capas: las crea y las conecta.

mod business;
mod persistence;
mod presentation;

use std::{env, error::Error, sync::Arc};

use sqlx::postgres::PgPoolOptions;
use tokio::{
    net::TcpListener,
    signal::unix::{SignalKind, signal},
};

use business::RaceService;
use persistence::PgRaceRepository;

#[tokio::main]
async fn main() -> Result<(), Box<dyn Error>> {
    let database_url = env::var("DATABASE_URL").map_err(|_| "falta la variable DATABASE_URL")?;
    let address = env::var("BIND_ADDR").unwrap_or_else(|_| "0.0.0.0:8080".into());

    let pool = PgPoolOptions::new()
        .max_connections(5)
        .connect(&database_url)
        .await?;
    sqlx::migrate!().run(&pool).await?;

    let service = RaceService::new(Arc::new(PgRaceRepository::new(pool)));
    let listener = TcpListener::bind(&address).await?;
    println!("API escuchando en {address}");

    // Docker detiene con SIGTERM; sin esto esperaría 10 s y mataría el proceso.
    let mut terminate = signal(SignalKind::terminate())?;
    axum::serve(listener, presentation::router(service))
        .with_graceful_shutdown(async move {
            tokio::select! {
                _ = terminate.recv() => {}
                _ = tokio::signal::ctrl_c() => {}
            }
        })
        .await?;
    Ok(())
}
