# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

La especificación está en `prompt.md`. Los comandos, los ejemplos de `curl` y las decisiones de diseño están en `README.md`.

## Comandos

```sh
cargo test                                  # desde la raíz; no necesita PostgreSQL
cargo test <nombre>                         # un solo test
cargo fmt && cargo clippy --all-targets -- -D warnings
API_PORT=8088 docker compose up --build -d  # el 8080 lo suele usar otro proyecto del equipo

cd mobile
flutter analyze && flutter test
flutter test --plain-name '<nombre>'        # un solo test
```

## Arquitectura

**Backend** (`backend/`, workspace de Cargo): `presentation → business ← persistence`.

- `business/` tiene prohibido importar `axum` o `sqlx`. Define el trait `RaceRepository`, que `persistence/` implementa.
- Las reglas (mínimo de `lap_ms`, desempates, puntos) viven solo en `business/`. No las repitas en SQL ni en los handlers.
- `presentation/error.rs` es el único lugar que convierte errores de dominio en códigos HTTP y en los `code` de la API.
- Usa `sqlx::query`, no las macros `query!`: el proyecto debe compilar sin base de datos.
- Las migraciones ya aplicadas no se editan; añade una nueva.

**App** (`mobile/`): `ui → logic → data`.

- La interfaz lee siempre de SQLite. La red solo escribe en SQLite a través de `SyncService`.
- Toda vuelta nace `pending`, haya o no conexión.
- `server_time` se guarda y se reenvía como texto sin interpretarlo.
- El visor 3D se inyecta en `FunoApp`, porque en las pruebas no hay WebView.

**Entre ambos:** el catálogo de pilotos y circuitos está duplicado en `backend/migrations/0002_catalog.sql` y `mobile/lib/data/catalog.dart`, y la tabla de puntos en `business/scoring.rs` y `lib/logic/leaderboard_merge.dart`. Cambia siempre las dos copias.

## Idioma

Responder al usuario en español; identificadores, comandos y rutas se mantienen tal cual.
