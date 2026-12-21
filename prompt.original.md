# Titulo: 

Formula Uno

## Descripción:

Actúa como un arquitecto de software senior en Rust y desarrollo móvil. Construye un proyecto base funcional en **arquitectura de 3 capas** (backend en Rust) integrado con una **app móvil frontend offline-first**, usando el dominio de un **juego de telemetría y tiempos de carrera estilo Fórmula 1**.

### Stack
- **Backend:** Rust (`axum`, `serde`, `sqlx` con PostgreSQL, `uuid`, `chrono`) en Docker Compose.
- **App Móvil (solo frontend):** Flutter + sqflite

### Requisitos del Backend (3 Capas en `backend/`)
1. `src/presentation/`:
   - `POST /laps` (idempotente por `id` UUID): registra un tiempo de vuelta.
   - `POST /sync/batch`: recibe un lote de vueltas pendientes desde el móvil.
   - `GET /leaderboard?track_id=...&updated_after=...`: devuelve clasificación ordenada por mejor tiempo y puntos estilo F1.
2. `src/business/`:
   - `RaceService` y trait `RaceRepository`.
   - Invariantes: `lap_ms` mayor que un mínimo válido (p. ej., `40000` ms para evitar trampas/corrupción), sin duplicar el mismo `id` UUID.
   - Cálculo de puntos F1 (25, 18, 15, 12, 10, 8, 6, 4, 2, 1).
   - Prohibido importar `axum` o `sqlx` aquí.
3. `src/persistence/`:
   - `PgRaceRepository` implementando `RaceRepository` con PostgreSQL.
4. Pruebas unitarias en `business/` con un repositorio en memoria (`cargo test` sin levantar PostgreSQL).

### Requisitos de la App Móvil (`mobile/`, Offline-First)
1. Interfaz simple de simulación (Con motor 3D Blender): selector de piloto y circuito + botón **"Iniciar / Registrar vuelta"** que guarda el tiempo en milisegundos.
2. En **modo avión**, cada vuelta se guarda al instante en SQLite local con un `UUID` y `sync_status = 'pending'`.
3. Pantalla de **Leaderboard** que lee siempre primero de SQLite local.
4. Botón **"Sincronizar"** que envía las vueltas pendientes a `POST /sync/batch`, las marca como `synced` y descarga cambios desde `GET /leaderboard?updated_after=...`.

### Entregables
1. Árbol de carpetas (`backend/` y `mobile/`) y `docker-compose.yml`.
2. Código completo y comentado explicando **por qué** cada regla vive en su capa.

