//! Formas del JSON. Se separan del modelo para poder cambiar la API sin tocar
//! el negocio, y al revés.

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use uuid::Uuid;

use crate::business::{Leaderboard, LeaderboardEntry, NewLap};

#[derive(Deserialize)]
pub struct LapRequest {
    id: Uuid,
    driver_id: String,
    track_id: String,
    lap_ms: i64,
    recorded_at: DateTime<Utc>,
}

impl LapRequest {
    pub fn id(&self) -> Uuid {
        self.id
    }
}

impl From<LapRequest> for NewLap {
    fn from(request: LapRequest) -> Self {
        NewLap {
            id: request.id,
            driver_id: request.driver_id,
            track_id: request.track_id,
            lap_ms: request.lap_ms,
            recorded_at: request.recorded_at,
        }
    }
}

#[derive(Deserialize)]
pub struct BatchRequest {
    pub laps: Vec<LapRequest>,
}

#[derive(Serialize)]
pub struct LapResult {
    pub id: Uuid,
    pub status: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub reason: Option<&'static str>,
}

#[derive(Serialize)]
pub struct BatchResponse {
    pub results: Vec<LapResult>,
}

#[derive(Deserialize)]
pub struct LeaderboardQuery {
    pub track_id: String,
    pub updated_after: Option<DateTime<Utc>>,
}

#[derive(Serialize)]
pub struct EntryResponse {
    position: u32,
    driver_id: String,
    best_lap_ms: i64,
    points: u32,
}

#[derive(Serialize)]
pub struct LeaderboardResponse {
    track_id: String,
    changed: bool,
    server_time: DateTime<Utc>,
    entries: Vec<EntryResponse>,
}

impl From<LeaderboardEntry> for EntryResponse {
    fn from(entry: LeaderboardEntry) -> Self {
        EntryResponse {
            position: entry.position,
            driver_id: entry.driver_id,
            best_lap_ms: entry.best_lap_ms,
            points: entry.points,
        }
    }
}

impl From<Leaderboard> for LeaderboardResponse {
    fn from(board: Leaderboard) -> Self {
        LeaderboardResponse {
            track_id: board.track_id,
            changed: board.changed,
            server_time: board.server_time,
            entries: board.entries.into_iter().map(Into::into).collect(),
        }
    }
}
