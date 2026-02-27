-- Atlas Platform bootstrap + first-pass migration for CSV datasets
\set ON_ERROR_STOP on
\set QUIET 0

SET statement_timeout = 0;

SET client_min_messages = warning;


CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS core;
CREATE SCHEMA IF NOT EXISTS gold;
CREATE SCHEMA IF NOT EXISTS quality;
CREATE SCHEMA IF NOT EXISTS analytics;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'vector')
     AND EXISTS (SELECT 1 FROM pg_available_extensions WHERE name = 'vector') THEN
    BEGIN
      CREATE EXTENSION vector;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Skipping vector extension creation: %', SQLERRM;
    END;
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS raw.cable_dcm_1650 (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_number text,
    drawing_number text,
    equipment text,
    cable_number text,
    originating_point text,
    termination_point text,
    cable_type text,
    cable_color text,
    wire1 text,
    wire2 text,
    wire3 text,
    wire4 text,
    wire5 text,
    wire6 text,
    wire7 text,
    wire8 text,
    wire9 text,
    wire10 text,
    conduit_size text,
    conduit_qty text,
    notes text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.cable_vac_1650 (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cable_no text,
    origination_point text,
    termination_point text,
    cable_type text,
    color text,
    wire1 text,
    wire2 text,
    wire3 text,
    wire4 text,
    wire5 text,
    wire6 text,
    wire7 text,
    wire8 text,
    wire9 text,
    wire10 text,
    conduit_size text,
    qty text,
    remarks text,
    notes text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE raw.cable_vac_1650
    ADD COLUMN IF NOT EXISTS notes text;

CREATE TABLE IF NOT EXISTS raw.elec_parts_1650 (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    location text,
    symbol_text text,
    description text,
    part_number text,
    quantity text,
    manufacturer text,
    notes text,
    line_number text,
    drawing_number text,
    equipment text,
    order_number text,
    source_file text,
    source_row_no integer,
    source_check text,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.die_inventory (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item text,
    item_description text,
    item_status text,
    quantity text,
    subinventory text,
    uom text,
    cost text,
    organization text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.machine_inventory (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item text,
    item_description text,
    item_status text,
    quantity text,
    subinventory text,
    uom text,
    location text,
    lot_number text,
    organization text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.maintenance_inventory (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    location text,
    item_number text,
    manufacturer text,
    part_number text,
    description text,
    quantity text,
    first_check text,
    second_check text,
    notes text,
    work_order text,
    cost text,
    total_value text,
    cost_new text,
    trailing1 text,
    trailing2 text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.die_downtime (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_date text,
    plant text,
    shift text,
    machine_number text,
    part_description text,
    die_number text,
    reason text,
    downtime_minutes text,
    downtime_notes text,
    dt_description text,
    start_time text,
    stop_time text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS raw.machine_downtime (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_date text,
    plant text,
    shift text,
    machine_number text,
    part_description text,
    die_number text,
    reason text,
    downtime_minutes text,
    downtime_notes text,
    dt_description text,
    start_time text,
    stop_time text,
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION core.normalize_text_value(value text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT NULLIF(trim(upper(COALESCE(value, ''))), '')
$$;

CREATE TABLE IF NOT EXISTS core.machine_scope (
    machine_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    machine_key text NOT NULL UNIQUE,
    machine_name text,
    organization text,
    source_hint text,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.location_alias (
    abbreviation text PRIMARY KEY,
    canonical_form text NOT NULL,
    canonical_description text,
    source text NOT NULL DEFAULT 'manual',
    is_active boolean NOT NULL DEFAULT true,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.drawing_identity (
    drawing_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    machine_id bigint REFERENCES core.machine_scope(machine_id),
    drawing_number text NOT NULL UNIQUE,
    drawing_title text,
    source_file text,
    source_row_no integer,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.cable_list (
    cable_list_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file text NOT NULL,
    source_system text NOT NULL,
    machine_id bigint REFERENCES core.machine_scope(machine_id),
    drawing_number text,
    cable_label text,
    originating_point text,
    termination_point text,
    cable_type text,
    cable_color text,
    conduit_size text,
    conduit_qty text,
    notes text,
    source_row_id bigint,
    source_row_no integer,
    confidence_score numeric(5,2) NOT NULL DEFAULT 1.00,
    review_state text NOT NULL DEFAULT 'auto',
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.cable_wire_token (
    cable_wire_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cable_list_id bigint REFERENCES core.cable_list(cable_list_id) ON DELETE CASCADE,
    wire_token_type text NOT NULL,
    wire_position integer,
    wire_label text NOT NULL,
    wire_label_norm text,
    source_row_no integer,
    source_file text,
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.electrical_part (
    part_instance_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    machine_id bigint REFERENCES core.machine_scope(machine_id),
    drawing_number text,
    location text,
    symbol_text text,
    symbol_class text,
    description text,
    part_number text,
    part_number_norm text,
    quantity numeric,
    manufacturer text,
    notes text,
    line_number text,
    order_number text,
    source_row_no integer,
    source_file text,
    confidence_score numeric(5,2) NOT NULL DEFAULT 1.00,
    review_state text NOT NULL DEFAULT 'auto',
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.inventory_item (
    inventory_item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_system text NOT NULL,
    so_number text,
    so_number_norm text,
    part_number text,
    part_number_norm text,
    description text,
    status_text text,
    quantity numeric,
    uom text,
    location text,
    lot_number text,
    organization text,
    manufacturer text,
    cost_raw text,
    cost numeric,
    source_file text,
    source_row_no integer,
    confidence_score numeric(5,2) NOT NULL DEFAULT 1.00,
    review_state text NOT NULL DEFAULT 'auto',
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS core.downtime_event (
    downtime_event_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_dataset text NOT NULL,
    machine_id bigint REFERENCES core.machine_scope(machine_id),
    machine_number text,
    machine_number_norm text,
    machine_plant text,
    shift_code integer,
    shift_name text,
    event_date date,
    part_description text,
    die_number text,
    reason text,
    downtime_minutes integer,
    downtime_notes text,
    downtime_description text,
    start_time_text text,
    stop_time_text text,
    source_row_id bigint,
    source_row_no integer,
    source_file text,
    source_start text,
    data_freshness_days integer,
    cross_shift_carryover boolean,
    fts_text text,
    fts_vector tsvector,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Optional semantic table for vectors, only created if pgvector is available
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'vector') THEN
    EXECUTE '
      CREATE TABLE IF NOT EXISTS core.downtime_text_embedding (
        downtime_event_id bigint PRIMARY KEY REFERENCES core.downtime_event(downtime_event_id) ON DELETE CASCADE,
        model_name text NOT NULL,
        embedding vector(1536),
        created_at timestamptz NOT NULL DEFAULT now()
      );
      CREATE INDEX IF NOT EXISTS downtime_text_embedding_hnsw_idx
        ON core.downtime_text_embedding USING hnsw (embedding vector_cosine_ops);
    ';
  END IF;
END
$$;

TRUNCATE
    raw.cable_dcm_1650,
    raw.cable_vac_1650,
    raw.elec_parts_1650,
    raw.die_inventory,
    raw.machine_inventory,
    raw.maintenance_inventory,
    raw.die_downtime,
    raw.machine_downtime,
    core.machine_scope,
    core.location_alias,
    core.drawing_identity,
    core.cable_list,
    core.cable_wire_token,
    core.electrical_part,
    core.inventory_item,
    core.downtime_event
RESTART IDENTITY CASCADE;

\set dcm_file 'c:/new_atlas/data_archive/1650_dcm_cab.csv'
\set vac_file 'c:/new_atlas/data_archive/1650_vac_cab.csv'
\set elec_file 'c:/new_atlas/data_archive/1650_elec_parts.csv'
\set die_inv_file 'c:/new_atlas/data_archive/die_inventory.csv'
\set mach_inv_file 'c:/new_atlas/data_archive/machine_inventory.csv'
\set maint_inv_file 'c:/new_atlas/data_archive/maintenance_inventory.csv'
\set die_dow_file 'c:/new_atlas/data_archive/mar2022_jun2024_die_downtime.csv'
\set mach_dow_file 'c:/new_atlas/data_archive/mar2022_jun2024_machine_downtime.csv'

\copy raw.cable_dcm_1650 (order_number, drawing_number, equipment, cable_number, originating_point, termination_point, cable_type, cable_color, wire1, wire2, wire3, wire4, wire5, wire6, wire7, wire8, wire9, wire10, conduit_size, conduit_qty, notes) FROM 'data_archive/1650_dcm_cab.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.cable_dcm_1650
)
UPDATE raw.cable_dcm_1650 r
SET source_file = :'dcm_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.cable_vac_1650 (cable_no, origination_point, termination_point, cable_type, color, wire1, wire2, wire3, wire4, wire5, wire6, wire7, wire8, wire9, wire10, conduit_size, qty, remarks, notes) FROM 'data_archive/1650_vac_cab_clean.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.cable_vac_1650
)
UPDATE raw.cable_vac_1650 r
SET source_file = :'vac_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.elec_parts_1650 (location, symbol_text, description, part_number, quantity, manufacturer, notes, line_number, drawing_number, equipment, order_number) FROM 'data_archive/1650_elec_parts.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.elec_parts_1650
)
UPDATE raw.elec_parts_1650 r
SET source_file = :'elec_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.die_inventory (item, item_description, item_status, quantity, subinventory, uom, cost, organization) FROM 'data_archive/die_inventory.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.die_inventory
)
UPDATE raw.die_inventory r
SET source_file = :'die_inv_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.machine_inventory (item, item_description, item_status, quantity, subinventory, uom, location, lot_number, organization) FROM 'data_archive/machine_inventory.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.machine_inventory
)
UPDATE raw.machine_inventory r
SET source_file = :'mach_inv_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.maintenance_inventory (location, item_number, manufacturer, part_number, description, quantity, first_check, second_check, notes, work_order, cost, total_value, cost_new, trailing1, trailing2) FROM 'data_archive/maintenance_inventory.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.maintenance_inventory
)
UPDATE raw.maintenance_inventory r
SET source_file = :'maint_inv_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.die_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/mar2022_jun2024_die_downtime.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.die_downtime
)
UPDATE raw.die_downtime r
SET source_file = :'die_dow_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_000.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_001.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_002.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_003.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_004.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_005.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_006.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_007.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_008.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks_5k/part_009.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.machine_downtime
)
UPDATE raw.machine_downtime r
SET source_file = :'mach_dow_file',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

INSERT INTO core.machine_scope (machine_key, machine_name, organization, source_hint)
SELECT DISTINCT
    m.machine_key,
    m.machine_name,
    NULLIF(NULLIF(trim(m.organization), ''), '') AS organization,
    'raw_downtime'
FROM (
    SELECT DISTINCT NULLIF(trim(machine_number), '') AS machine_key,
           NULLIF(trim(machine_number), '') AS machine_name,
           NULLIF(trim(plant), '') AS organization
      FROM raw.machine_downtime
    UNION
    SELECT DISTINCT NULLIF(trim(machine_number), '') AS machine_key,
           NULLIF(trim(machine_number), '') AS machine_name,
           NULLIF(trim(plant), '') AS organization
      FROM raw.die_downtime
    UNION
    SELECT DISTINCT NULLIF(trim(equipment), '') AS machine_key,
           NULLIF(trim(equipment), '') AS machine_name,
           NULL AS organization
      FROM raw.elec_parts_1650
    UNION
    SELECT DISTINCT NULLIF(trim(equipment), '') AS machine_key,
           NULLIF(trim(equipment), '') AS machine_name,
           NULL AS organization
      FROM raw.cable_dcm_1650
) m
WHERE m.machine_key IS NOT NULL
ON CONFLICT (machine_key) DO NOTHING;

INSERT INTO core.location_alias (abbreviation, canonical_form, canonical_description)
VALUES
    ('CP', 'CONTROL PANEL', 'Control Panel'),
    ('PP', 'POWER PANEL', 'Power Panel')
ON CONFLICT (abbreviation) DO UPDATE
    SET canonical_form = EXCLUDED.canonical_form,
        canonical_description = EXCLUDED.canonical_description;

INSERT INTO core.drawing_identity (machine_id, drawing_number, source_file, source_row_no)
SELECT m.machine_id,
       NULLIF(trim(r.drawing_number), ''),
       :'dcm_file',
       r.source_row_no
FROM raw.cable_dcm_1650 r
LEFT JOIN core.machine_scope m
    ON m.machine_key = NULLIF(trim(r.equipment), '')
WHERE NULLIF(trim(r.drawing_number), '') IS NOT NULL
ON CONFLICT (drawing_number) DO NOTHING;

INSERT INTO core.drawing_identity (machine_id, drawing_number, source_file, source_row_no)
SELECT m.machine_id,
       NULLIF(trim(r.drawing_number), ''),
       :'elec_file',
       r.source_row_no
FROM raw.elec_parts_1650 r
LEFT JOIN core.machine_scope m
    ON m.machine_key = NULLIF(trim(r.equipment), '')
WHERE NULLIF(trim(r.drawing_number), '') IS NOT NULL
ON CONFLICT (drawing_number) DO NOTHING;

INSERT INTO core.cable_list (
    source_file,
    source_system,
    machine_id,
    drawing_number,
    cable_label,
    originating_point,
    termination_point,
    cable_type,
    cable_color,
    conduit_size,
    conduit_qty,
    notes,
    source_row_id,
    source_row_no
)
SELECT
    :'dcm_file',
    'dcm_1650',
    m.machine_id,
    NULLIF(trim(r.drawing_number), ''),
    NULLIF(trim(r.cable_number), ''),
    NULLIF(trim(r.originating_point), ''),
    NULLIF(trim(r.termination_point), ''),
    NULLIF(trim(r.cable_type), ''),
    NULLIF(trim(r.cable_color), ''),
    NULLIF(trim(r.conduit_size), ''),
    NULLIF(trim(r.conduit_qty), ''),
    NULLIF(trim(r.notes), ''),
    r.id,
    r.source_row_no
FROM raw.cable_dcm_1650 r
LEFT JOIN core.machine_scope m
    ON m.machine_key = NULLIF(trim(r.equipment), '')
;

INSERT INTO core.cable_list (
    source_file,
    source_system,
    machine_id,
    drawing_number,
    cable_label,
    originating_point,
    termination_point,
    cable_type,
    cable_color,
    conduit_size,
    conduit_qty,
    notes,
    source_row_id,
    source_row_no
)
SELECT
    :'vac_file',
    'vac_1650',
    NULL,
    NULL,
    NULLIF(trim(r.cable_no), ''),
    NULLIF(trim(r.origination_point), ''),
    NULLIF(trim(r.termination_point), ''),
    NULLIF(trim(r.cable_type), ''),
    NULLIF(trim(r.color), ''),
    NULLIF(trim(r.conduit_size), ''),
    NULLIF(trim(r.qty), ''),
    NULLIF(trim(coalesce(r.remarks, r.notes)), ''),
    r.id,
    r.source_row_no
FROM raw.cable_vac_1650 r;

INSERT INTO core.cable_wire_token (
    cable_list_id,
    wire_token_type,
    wire_position,
    wire_label,
    wire_label_norm,
    source_row_no,
    source_file
)
SELECT
    cl.cable_list_id,
    'wire',
    token_positions.pos,
    NULLIF(trim(token_positions.wire_label), ''),
    core.normalize_text_value(token_positions.wire_label),
    cl.source_row_no,
    cl.source_file
FROM core.cable_list cl
JOIN raw.cable_dcm_1650 r
    ON r.id = cl.source_row_id
   AND cl.source_file = :'dcm_file'
CROSS JOIN LATERAL (
    SELECT *
    FROM unnest(ARRAY[r.wire1, r.wire2, r.wire3, r.wire4, r.wire5, r.wire6, r.wire7, r.wire8, r.wire9, r.wire10]) WITH ORDINALITY AS t(wire_label, pos)
) token_positions
WHERE NULLIF(trim(token_positions.wire_label), '') IS NOT NULL;

INSERT INTO core.cable_wire_token (
    cable_list_id,
    wire_token_type,
    wire_position,
    wire_label,
    wire_label_norm,
    source_row_no,
    source_file
)
SELECT
    cl.cable_list_id,
    'wire',
    token_positions.pos,
    NULLIF(trim(token_positions.wire_label), ''),
    core.normalize_text_value(token_positions.wire_label),
    cl.source_row_no,
    cl.source_file
FROM core.cable_list cl
JOIN raw.cable_vac_1650 r
    ON r.id = cl.source_row_id
   AND cl.source_file = :'vac_file'
CROSS JOIN LATERAL (
    SELECT *
    FROM unnest(ARRAY[r.wire1, r.wire2, r.wire3, r.wire4, r.wire5, r.wire6, r.wire7, r.wire8, r.wire9, r.wire10]) WITH ORDINALITY AS t(wire_label, pos)
) token_positions
WHERE NULLIF(trim(token_positions.wire_label), '') IS NOT NULL;

INSERT INTO core.electrical_part (
    machine_id,
    drawing_number,
    location,
    symbol_text,
    symbol_class,
    description,
    part_number,
    part_number_norm,
    quantity,
    manufacturer,
    notes,
    line_number,
    order_number,
    source_row_no,
    source_file
)
SELECT
    m.machine_id,
    NULLIF(trim(r.drawing_number), ''),
    NULLIF(trim(r.location), ''),
    NULLIF(trim(r.symbol_text), ''),
    NULLIF(trim(split_part(COALESCE(r.symbol_text, ''), ' ', 1)), ''),
    NULLIF(trim(r.description), ''),
    NULLIF(trim(r.part_number), ''),
    core.normalize_text_value(r.part_number),
    NULLIF(regexp_replace(r.quantity, '[^0-9.]', '', 'g'), '')::numeric,
    NULLIF(trim(r.manufacturer), ''),
    NULLIF(trim(r.notes), ''),
    NULLIF(trim(r.line_number), ''),
    NULLIF(trim(r.order_number), ''),
    r.source_row_no,
    :'elec_file'
FROM raw.elec_parts_1650 r
LEFT JOIN core.machine_scope m
    ON m.machine_key = NULLIF(trim(r.equipment), '')
;

INSERT INTO core.inventory_item (
    source_system,
    so_number,
    so_number_norm,
    part_number,
    part_number_norm,
    description,
    status_text,
    quantity,
    uom,
    location,
    organization,
    manufacturer,
    cost_raw,
    cost,
    source_file,
    source_row_no
)
SELECT
    'die_inventory',
    NULLIF(trim(r.item), ''),
    core.normalize_text_value(r.item),
    NULL,
    NULL,
    NULLIF(trim(r.item_description), ''),
    NULLIF(trim(r.item_status), ''),
    NULLIF(regexp_replace(r.quantity, '[^0-9.]', '', 'g'), '')::numeric,
    NULLIF(trim(r.uom), ''),
    NULL,
    NULLIF(trim(r.organization), ''),
    NULL,
    NULLIF(trim(r.cost), ''),
    NULLIF(regexp_replace(r.cost, '[^0-9.]', '', 'g'), '')::numeric,
    :'die_inv_file',
    r.source_row_no
FROM raw.die_inventory r;

INSERT INTO core.inventory_item (
    source_system,
    so_number,
    so_number_norm,
    part_number,
    part_number_norm,
    description,
    status_text,
    quantity,
    uom,
    location,
    organization,
    manufacturer,
    cost_raw,
    cost,
    source_file,
    source_row_no
)
SELECT
    'machine_inventory',
    NULLIF(trim(r.item), ''),
    core.normalize_text_value(r.item),
    NULL,
    NULL,
    NULLIF(trim(r.item_description), ''),
    NULLIF(trim(r.item_status), ''),
    NULLIF(regexp_replace(r.quantity, '[^0-9.]', '', 'g'), '')::numeric,
    NULLIF(trim(r.uom), ''),
    NULLIF(trim(r.location), ''),
    NULLIF(trim(r.organization), ''),
    NULL,
    NULL,
    NULL,
    :'mach_inv_file',
    r.source_row_no
FROM raw.machine_inventory r;

INSERT INTO core.inventory_item (
    source_system,
    so_number,
    so_number_norm,
    part_number,
    part_number_norm,
    description,
    status_text,
    quantity,
    uom,
    location,
    organization,
    manufacturer,
    cost_raw,
    cost,
    source_file,
    source_row_no
)
SELECT
    'maintenance_inventory',
    NULLIF(trim(r.item_number), ''),
    core.normalize_text_value(r.item_number),
    NULLIF(trim(r.part_number), ''),
    core.normalize_text_value(r.part_number),
    NULLIF(trim(r.description), ''),
    NULL,
    NULLIF(regexp_replace(r.quantity, '[^0-9.]', '', 'g'), '')::numeric,
    NULL,
    NULLIF(trim(r.location), ''),
    NULL,
    NULLIF(trim(r.manufacturer), ''),
    NULLIF(trim(r.cost_new), ''),
    NULLIF(regexp_replace(r.cost_new, '[^0-9.]', '', 'g'), '')::numeric,
    :'maint_inv_file',
    r.source_row_no
FROM raw.maintenance_inventory r;

INSERT INTO core.downtime_event (
    source_dataset,
    machine_id,
    machine_number,
    machine_number_norm,
    machine_plant,
    shift_code,
    shift_name,
    event_date,
    part_description,
    die_number,
    reason,
    downtime_minutes,
    downtime_notes,
    downtime_description,
    start_time_text,
    stop_time_text,
    source_row_id,
    source_row_no,
    source_file,
    source_start,
    cross_shift_carryover
)
SELECT
    'die',
    m.machine_id,
    NULLIF(trim(r.machine_number), ''),
    core.normalize_text_value(r.machine_number),
    NULLIF(trim(r.plant), ''),
    NULLIF(trim(r.shift), '')::integer,
    CASE NULLIF(trim(r.shift), '') WHEN '1' THEN 'Shift 1' WHEN '2' THEN 'Shift 2' ELSE 'Unknown' END,
    to_date(NULLIF(trim(r.event_date), ''), 'DD-Mon-YY'),
    NULLIF(trim(r.part_description), ''),
    NULLIF(trim(r.die_number), ''),
    NULLIF(trim(r.reason), ''),
    NULLIF(regexp_replace(r.downtime_minutes, '[^0-9]', '', 'g'), '')::integer,
    NULLIF(trim(r.downtime_notes), ''),
    NULLIF(trim(r.dt_description), ''),
    NULLIF(trim(r.start_time), ''),
    NULLIF(trim(r.stop_time), ''),
    r.id,
    r.source_row_no,
    :'die_dow_file',
    NULLIF(trim(r.event_date), '') || ' ' || NULLIF(trim(r.start_time), ''),
    FALSE
FROM raw.die_downtime r
LEFT JOIN core.machine_scope m
    ON m.machine_key = core.normalize_text_value(r.machine_number)
;

INSERT INTO core.downtime_event (
    source_dataset,
    machine_id,
    machine_number,
    machine_number_norm,
    machine_plant,
    shift_code,
    shift_name,
    event_date,
    part_description,
    die_number,
    reason,
    downtime_minutes,
    downtime_notes,
    downtime_description,
    start_time_text,
    stop_time_text,
    source_row_id,
    source_row_no,
    source_file,
    source_start,
    cross_shift_carryover
)
SELECT
    'machine',
    m.machine_id,
    NULLIF(trim(r.machine_number), ''),
    core.normalize_text_value(r.machine_number),
    NULLIF(trim(r.plant), ''),
    NULLIF(trim(r.shift), '')::integer,
    CASE NULLIF(trim(r.shift), '') WHEN '1' THEN 'Shift 1' WHEN '2' THEN 'Shift 2' ELSE 'Unknown' END,
    to_date(NULLIF(trim(r.event_date), ''), 'DD-Mon-YY'),
    NULLIF(trim(r.part_description), ''),
    NULLIF(trim(r.die_number), ''),
    NULLIF(trim(r.reason), ''),
    NULLIF(regexp_replace(r.downtime_minutes, '[^0-9]', '', 'g'), '')::integer,
    NULLIF(trim(r.downtime_notes), ''),
    NULLIF(trim(r.dt_description), ''),
    NULLIF(trim(r.start_time), ''),
    NULLIF(trim(r.stop_time), ''),
    r.id,
    r.source_row_no,
    :'mach_dow_file',
    NULLIF(trim(r.event_date), '') || ' ' || NULLIF(trim(r.start_time), ''),
    FALSE
FROM raw.machine_downtime r
LEFT JOIN core.machine_scope m
    ON m.machine_key = core.normalize_text_value(r.machine_number)
;

CREATE INDEX IF NOT EXISTS core_machine_scope_machine_key_idx ON core.machine_scope (machine_key);
CREATE INDEX IF NOT EXISTS core_drawing_identity_machine_id_idx ON core.drawing_identity (machine_id);
CREATE UNIQUE INDEX IF NOT EXISTS core_drawing_identity_drawing_number_idx ON core.drawing_identity (drawing_number);
CREATE INDEX IF NOT EXISTS core_cable_list_source_idx ON core.cable_list (source_system, source_file);
CREATE INDEX IF NOT EXISTS core_cable_list_machine_idx ON core.cable_list (machine_id);
CREATE INDEX IF NOT EXISTS core_cable_wire_token_label_idx ON core.cable_wire_token (wire_label_norm);
CREATE INDEX IF NOT EXISTS core_electrical_part_symbol_idx ON core.electrical_part (symbol_text);
CREATE INDEX IF NOT EXISTS core_electrical_part_part_number_idx ON core.electrical_part (part_number_norm);
CREATE INDEX IF NOT EXISTS core_inventory_item_so_number_idx ON core.inventory_item (so_number_norm);
CREATE INDEX IF NOT EXISTS core_inventory_item_part_number_idx ON core.inventory_item (part_number_norm);
CREATE INDEX IF NOT EXISTS core_downtime_machine_idx ON core.downtime_event (machine_number_norm, event_date DESC);
CREATE INDEX IF NOT EXISTS core_downtime_vector_fts_idx ON core.downtime_event USING GIN (
    to_tsvector(
        'english',
        coalesce(reason, '') || ' ' ||
        coalesce(downtime_notes, '') || ' ' ||
        coalesce(part_description, '') || ' ' ||
        coalesce(machine_number, '')
    )
);
CREATE INDEX IF NOT EXISTS core_downtime_shift_idx ON core.downtime_event (shift_code);
CREATE INDEX IF NOT EXISTS core_downtime_reason_idx ON core.downtime_event (reason);

\echo 'Atlas Platform migration completed.'



