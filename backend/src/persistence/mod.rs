//! Capa de persistencia: traduce el trait del negocio a PostgreSQL.
//!
//! Aquí no se decide nada del juego (ni mínimos, ni puntos, ni desempates).
//! Solo se garantiza lo que la base hace mejor: atomicidad y claves únicas.

mod pg_race_repository;

pub use pg_race_repository::PgRaceRepository;
