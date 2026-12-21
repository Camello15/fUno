CREATE TABLE drivers (
    id   TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    team TEXT NOT NULL
);

CREATE TABLE tracks (
    id   TEXT PRIMARY KEY,
    name TEXT NOT NULL
);

-- Aquí solo hay integridad de datos (claves y referencias). El tiempo mínimo
-- de vuelta NO se repite como CHECK: es una regla de negocio y vive en business/.
CREATE TABLE laps (
    id          UUID PRIMARY KEY,
    driver_id   TEXT NOT NULL REFERENCES drivers (id),
    track_id    TEXT NOT NULL REFERENCES tracks (id),
    lap_ms      BIGINT NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL,
    received_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX laps_track_received_idx ON laps (track_id, received_at);
