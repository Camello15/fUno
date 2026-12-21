# Arquitectura de Fórmula Uno

La app móvil funciona sin conexión y guarda todo en el teléfono. El backend reúne las vueltas de todos los teléfonos y calcula la clasificación oficial.

## 1. Vista general

```mermaid
flowchart LR
    jugador(["Jugador"])

    subgraph telefono["Teléfono"]
        app["App Flutter"]
        sqlite[("SQLite")]
    end

    subgraph docker["Docker Compose"]
        api["API en Rust<br/>axum"]
        pg[("PostgreSQL")]
    end

    blender["Blender"] -. "car.glb incluido en la app" .-> app
    jugador --> app
    app <--> sqlite
    app -- "HTTP/JSON, solo al sincronizar" --> api
    api <--> pg
```

- Las pantallas leen siempre de SQLite, nunca de la red.
- Solo la API accede a PostgreSQL, que no publica su puerto.

### Despliegue

![Diagrama de despliegue: los jugadores usan la app Flutter, que guarda en SQLite dentro del teléfono y se comunica por HTTP con la API Rust; la API y PostgreSQL corren en Docker Compose](docs/despliegue.png)

Hecho con [Breakscale](https://breakscale.tech/). Para editarlo o simular carga, ábrelo allí en *Menu → Your designs → Open a file* con [`docs/despliegue.breakscale`](docs/despliegue.breakscale). Las cargas y los tiempos son de ejemplo, no medidos. El simulador envía cada petición también a la API; en la app real eso solo ocurre al sincronizar.

## 2. Capas del backend

Las flechas indican quién depende de quién.

```mermaid
flowchart TB
    main["main.rs<br/>crea y conecta las capas"]

    subgraph presentation["presentation: HTTP y JSON"]
        handlers["handlers"]
        dto["dto"]
        apierror["error<br/>dominio → código HTTP"]
    end

    subgraph business["business: reglas del juego"]
        service["RaceService"]
        scoring["scoring<br/>orden, desempates y puntos"]
        repo{{"trait RaceRepository"}}
    end

    subgraph persistence["persistence: PostgreSQL"]
        pgrepo["PgRaceRepository"]
    end

    main -.-> presentation
    main -.-> persistence
    handlers --> dto
    handlers --> apierror
    handlers --> service
    service --> scoring
    service --> repo
    pgrepo -- "implementa" --> repo
```

`business` define el trait y `persistence` lo implementa. Por eso las reglas no dependen de `axum` ni de `sqlx`, y se prueban con un repositorio en memoria.

| Regla | Dónde vive | Por qué |
|---|---|---|
| `lap_ms` mayor que 40000 | `business/service.rs` | Vale igual para `/laps` y para `/sync/batch` |
| Mejor vuelta, desempates y puntos | `business/scoring.rs` | Son reglas del juego, no consultas |
| Decidir si un `id` repetido es reenvío o conflicto | `business/service.rs` | Depende del contenido de la vuelta |
| Guardar un `id` una sola vez | `persistence`, con `ON CONFLICT DO NOTHING` | Solo la base puede garantizarlo con envíos simultáneos |
| Conflicto → `409` | `presentation/error.rs` | HTTP es un detalle de entrada |

## 3. Capas de la app

```mermaid
flowchart TB
    subgraph ui["ui: pantallas"]
        race["RaceScreen"]
        board["LeaderboardScreen"]
        viewer["CarViewer<br/>visor 3D"]
    end

    subgraph logic["logic: estado y reglas"]
        controller["AppController"]
        sync["SyncService"]
        merge["mergeLeaderboard"]
    end

    subgraph data["data: acceso a datos"]
        db["LocalDatabase"]
        client["ApiClient"]
    end

    race --> controller
    board --> controller
    race -. "se inyecta" .- viewer
    controller --> merge
    controller --> sync
    controller --> db
    sync --> db
    sync --> client
    db --> sqlite[("SQLite")]
    client --> api["API"]
```

Los widgets no ejecutan SQL ni HTTP.

## 4. Registrar una vuelta

Es el mismo camino con o sin conexión.

```mermaid
sequenceDiagram
    actor J as Jugador
    participant R as RaceScreen
    participant C as AppController
    participant D as SQLite

    J->>R: Iniciar / Registrar vuelta
    R->>R: Simula la vuelta durante 8 s
    R->>C: registerLap(piloto, circuito, lapMs)
    C->>D: INSERT con UUID y estado pending
    C->>D: Lee vueltas y última clasificación
    D-->>C: Datos locales
    C-->>R: Actualiza las pantallas
    R-->>J: Vuelta guardada
```

## 5. Sincronizar

```mermaid
sequenceDiagram
    actor J as Jugador
    participant S as SyncService
    participant D as SQLite
    participant A as API
    participant P as PostgreSQL

    J->>S: Sincronizar
    loop Mientras haya vueltas pendientes, hasta 500 por lote
        S->>D: Lee vueltas pending
        S->>A: POST /sync/batch
        A->>P: INSERT ... ON CONFLICT DO NOTHING
        A-->>S: Un resultado por vuelta
        S->>D: Marca synced o rejected
    end
    loop Por cada circuito
        S->>A: GET /leaderboard con el último server_time
        A->>P: ¿Hay vueltas recibidas después?
        alt Hay cambios
            A-->>S: Clasificación completa y server_time
        else Sin cambios
            A-->>S: changed = false y server_time
        end
        S->>D: Guarda clasificación y server_time en una transacción
    end
    S-->>J: Vueltas enviadas y rechazadas
```

- **Reintentar es seguro.** Si se corta la red, las vueltas siguen `pending`. Al reenviarlas conservan su `id`, y las que ya habían llegado vuelven como `duplicate`.
- **`server_time` lo pone el servidor**, con 5 segundos de margen. Así no importa si el reloj del teléfono está mal, ni se pierden vueltas que se estaban guardando durante la consulta.
- **La clasificación se envía completa**, porque una sola vuelta puede cambiar la posición y los puntos de todos.

## 6. Estados de una vuelta en el teléfono

```mermaid
stateDiagram-v2
    [*] --> pending: se registra
    pending --> synced: accepted, duplicate
    pending --> rejected: rejected
    synced --> [*]
    rejected --> [*]
```

Si falla la red, la vuelta sigue `pending` hasta el próximo intento. Una vuelta se rechaza si incumple una regla o si su `id` ya existe con otros datos.

El leaderboard marca como **provisional** un tiempo local mejor que el último descargado. Las vueltas `rejected` no cuentan.

## 7. Datos

### PostgreSQL

```mermaid
erDiagram
    drivers ||--o{ laps : registra
    tracks ||--o{ laps : recibe

    drivers {
        text id PK
        text name
        text team
    }
    tracks {
        text id PK
        text name
    }
    laps {
        uuid id PK "lo genera el teléfono"
        text driver_id FK
        text track_id FK
        bigint lap_ms
        timestamptz recorded_at "reloj del teléfono"
        timestamptz received_at "reloj del servidor"
    }
```

### SQLite

Las tablas no tienen claves foráneas entre sí; se relacionan por `track_id`.

```mermaid
erDiagram
    laps {
        text id PK
        text driver_id
        text track_id
        integer lap_ms
        text recorded_at
        text sync_status "pending, synced o rejected"
        text reject_reason
    }
    leaderboard {
        text track_id PK
        text driver_id PK
        integer position
        integer best_lap_ms
        integer points
    }
    sync_state {
        text track_id PK
        text server_time "se reenvía sin interpretar"
        text synced_at
    }
```

## 8. Límites conocidos

- **Sin autenticación:** cualquiera con acceso a la API puede registrar vueltas de cualquier piloto.
- **Clasificación calculada en cada consulta:** lee todas las vueltas del circuito. Con mucho volumen convendría guardar la mejor vuelta de cada piloto.
- **Datos repetidos en backend y app:** el catálogo y la tabla de puntos. Hay que cambiar siempre las dos copias.
- **Sincronización manual:** solo ocurre al pulsar el botón.

Los comandos y las decisiones de diseño están en el [README](README.md).
