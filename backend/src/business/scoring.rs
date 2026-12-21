use std::collections::HashMap;

use super::model::{Lap, LeaderboardEntry};

const POINTS: [u32; 10] = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1];

fn points_for(position: usize) -> u32 {
    position
        .checked_sub(1)
        .and_then(|index| POINTS.get(index))
        .copied()
        .unwrap_or(0)
}

/// Clasifica las vueltas de un circuito. Es una función pura y no una consulta
/// SQL porque decidir qué vuelta cuenta y cómo se desempata son reglas del juego.
pub fn rank(laps: &[Lap]) -> Vec<LeaderboardEntry> {
    // El id cierra el desempate para que el orden sea siempre el mismo.
    let key = |lap: &Lap| (lap.lap_ms, lap.recorded_at, lap.id);

    let mut best: HashMap<&str, &Lap> = HashMap::new();
    for lap in laps {
        best.entry(&lap.driver_id)
            .and_modify(|current| {
                if key(lap) < key(current) {
                    *current = lap;
                }
            })
            .or_insert(lap);
    }

    let mut ranked: Vec<&Lap> = best.into_values().collect();
    ranked.sort_by_key(|lap| key(lap));

    ranked
        .into_iter()
        .zip(1u32..)
        .map(|(lap, position)| LeaderboardEntry {
            position,
            driver_id: lap.driver_id.clone(),
            best_lap_ms: lap.lap_ms,
            points: points_for(position as usize),
        })
        .collect()
}
