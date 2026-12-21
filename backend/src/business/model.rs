use chrono::{DateTime, Utc};
use uuid::Uuid;

/// Vuelta tal como la propone un cliente, todavía sin validar.
#[derive(Debug, Clone)]
pub struct NewLap {
    pub id: Uuid,
    pub driver_id: String,
    pub track_id: String,
    pub lap_ms: i64,
    pub recorded_at: DateTime<Utc>,
}

/// Vuelta aceptada. `received_at` lo pone el servidor: el reloj del móvil
/// puede estar mal y no sirve para saber qué hay de nuevo.
#[derive(Debug, Clone, PartialEq)]
pub struct Lap {
    pub id: Uuid,
    pub driver_id: String,
    pub track_id: String,
    pub lap_ms: i64,
    pub recorded_at: DateTime<Utc>,
    pub received_at: DateTime<Utc>,
}

impl Lap {
    /// ¿Es un reenvío de la misma vuelta? Ignora `received_at`, que siempre
    /// cambia entre un intento y otro.
    pub fn same_content(&self, other: &Lap) -> bool {
        self.id == other.id
            && self.driver_id == other.driver_id
            && self.track_id == other.track_id
            && self.lap_ms == other.lap_ms
            && self.recorded_at == other.recorded_at
    }
}

/// Resultado de registrar una vuelta válida.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Registration {
    Accepted,
    Duplicate,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LeaderboardEntry {
    pub position: u32,
    pub driver_id: String,
    pub best_lap_ms: i64,
    pub points: u32,
}

#[derive(Debug, Clone)]
pub struct Leaderboard {
    pub track_id: String,
    pub changed: bool,
    pub server_time: DateTime<Utc>,
    pub entries: Vec<LeaderboardEntry>,
}
