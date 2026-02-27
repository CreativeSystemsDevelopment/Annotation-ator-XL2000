-- Atlas Platform bootstrap + first-pass migration for CSV datasets
\set ON_ERROR_STOP on
\set QUIET 1

SET client_min_messages = warning;

BEGIN;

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
    source_file text,
    source_row_no integer,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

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
    SELECT NULLIF(trim(upper(regexp_replace(regexp_replace(COALESCE(value, ''), '\\s+', ' ', 'g'), '[^A-Z0-9._/()\-]', '', 'g')), '')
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
