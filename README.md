# Fórmula Uno

Juego de tiempos de vuelta estilo Fórmula 1. La app registra vueltas sin conexión y las sincroniza después con una API en Rust.

```
backend/                 API en Rust (3 capas)
  migrations/            esquema y catálogo de pilotos y circuitos
  src/business/          reglas del juego; no conoce HTTP ni SQL
  src/persistence/       PostgreSQL
  src/presentation/      HTTP y JSON
  src/main.rs            conecta las capas
blender/                 scripts enviados por el MCP de Blender y escena .blend
mobile/                  app Flutter offline-first
  assets/                carro 3D (Blender → GLB) e imagen de respaldo
  lib/data/              SQLite, cliente HTTP y catálogo
  lib/logic/             sincronización, clasificación provisional y estado
  lib/ui/                pantallas
  test/                  pruebas de sincronización, clasificación y app
docker-compose.yml       API y PostgreSQL
```

Dependencias del backend: `presentation → business ← persistence`.

## Backend

```sh
docker compose up --build                 # API en http://localhost:8080
API_PORT=8088 docker compose up --build   # si el 8080 está ocupado
docker compose down                       # detener (añade -v para borrar los datos)

cargo test                                # no necesita PostgreSQL
cargo test ties_go                        # solo las pruebas cuyo nombre lo contiene
cargo clippy --all-targets -- -D warnings
```

### Ejemplos

```sh
curl -i localhost:8080/laps -H 'content-type: application/json' -d '{
  "id": "7b0c1f0e-3d57-4b8e-9d43-111111111111", "driver_id": "drv-01",
  "track_id": "trk-costa", "lap_ms": 71234, "recorded_at": "2026-01-01T12:00:00Z" }'

curl -i localhost:8080/sync/batch -H 'content-type: application/json' -d '{ "laps": [
  { "id": "7b0c1f0e-3d57-4b8e-9d43-222222222222", "driver_id": "drv-02",
    "track_id": "trk-costa", "lap_ms": 70500, "recorded_at": "2026-01-01T12:01:00Z" } ] }'

curl -i 'localhost:8080/leaderboard?track_id=trk-costa'
curl -i 'localhost:8080/leaderboard?track_id=trk-costa&updated_after=2026-01-01T00:00:00Z'
```

| Código de error | Significado |
|---|---|
| `lap_too_fast` | `lap_ms` es 40000 o menos |
| `unknown_driver`, `unknown_track` | no está en el catálogo |
| `id_conflict` | el `id` ya existe con otros datos |
| `invalid_batch_size` | el lote no tiene entre 1 y 500 vueltas |
| `invalid_body`, `invalid_query` | petición mal formada |

## App

Requiere Flutter y, según la plataforma, Android Studio o Xcode.

```sh
cd mobile
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:8080
flutter analyze
flutter test
flutter test --plain-name 'fallo de red'                 # una sola prueba
flutter test test/backend_e2e_test.dart \
  --dart-define=E2E_API_URL=http://localhost:8080        # contra la API real; crea vueltas
```

| Dónde corre la app | `API_URL` |
|---|---|
| Emulador de Android | `http://10.0.2.2:8080` (por defecto) |
| Simulador de iOS | `http://localhost:8080` |
| Teléfono Android físico | `http://<IP de tu equipo>:8080` |
| iPhone físico | `http://<nombre de tu Mac>.local:8080` |

En Android, HTTP sin cifrar hacia cualquier servidor solo se permite en compilaciones de depuración. En las de publicación se permite solo hacia `localhost`, porque el visor 3D sirve el modelo desde ahí.

Para comprobar el modo sin conexión: activa el modo avión, registra 3 vueltas, cierra y abre la app, y revisa el leaderboard. Después recupera la conexión y pulsa **Sincronizar**.

## Demostración

`demo.sh` comprueba en orden los criterios de aceptación: pruebas y clippy del backend, que `business/` no use `axum` ni `sqlx`, Docker Compose, los códigos de `POST /laps`, el lote enviado dos veces sin duplicar, el leaderboard y las pruebas de Flutter, incluida la de extremo a extremo. Se detiene en el primer paso que falle.

```sh
./demo.sh                  # API en el puerto 8080
API_PORT=8088 ./demo.sh    # si el 8080 está ocupado
```

## Decisiones

- **Orden de clasificación en Rust, no en SQL.** Lee todas las vueltas del circuito en cada consulta. Es lo más claro y mantiene la regla en `business/`; con muchísimas vueltas convendría guardar la mejor de cada piloto.
- **Un fallo de base de datos aborta el lote entero** con `500`. Reintentar es seguro: lo ya guardado vuelve como `duplicate`.
- **Un `id` o una fecha con formato inválido rechaza todo el lote** (`invalid_body`), porque sin un `id` válido no hay forma de informar el resultado de esa vuelta.
- **Las fechas se guardan con microsegundos**, la precisión de PostgreSQL. Si no se recortaran, un reenvío idéntico parecería distinto.
- **La app repite la tabla de puntos** solo para la vista previa sin conexión. El resultado oficial es el del servidor.
- **El catálogo está duplicado** en `backend/migrations/0002_catalog.sql` y `mobile/lib/data/catalog.dart`. Si cambia uno, cambia el otro.
- **`async-trait`** se añadió al stack para poder usar `Arc<dyn RaceRepository>`.

## Modelo 3D (Blender MCP)

El monoplaza se modeló en Blender a través del MCP `mcp-for-blender`. Los scripts, la escena `.blend` y los pasos para reproducirlo están en [blender/README.md](blender/README.md).

## Documentación y licencia

Los diagramas están en [arquitectura.md](arquitectura.md). Código bajo [licencia MIT](LICENSE).
