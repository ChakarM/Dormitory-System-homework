CREATE TABLE IF NOT EXISTS maintenance_requests (
    id        SERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL,
    room      TEXT NOT NULL,
    problem   TEXT NOT NULL,
    floor     INTEGER NOT NULL DEFAULT 0,
    fixed     BOOLEAN NOT NULL DEFAULT FALSE
);
