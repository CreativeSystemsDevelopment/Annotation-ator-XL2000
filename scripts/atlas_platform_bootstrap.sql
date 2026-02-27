-- Atlas Platform bootstrap + first-pass migration for CSV datasets
\set ON_ERROR_STOP on
\set QUIET 1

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

-- Annotation artifacts schema (desktop annotator + geometric fingerprinting outputs)
CREATE SCHEMA IF NOT EXISTS annotator;

CREATE TABLE IF NOT EXISTS annotator.document (
    document_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_key TEXT NOT NULL UNIQUE,
    source_pdf_path TEXT,
    pdf_file_name TEXT,
    source_root TEXT,
    display_dpi NUMERIC(8, 2),
    master_dpi NUMERIC(8, 2),
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS annotator_document_root_idx
    ON annotator.document (source_root, source_pdf_path);

CREATE TABLE IF NOT EXISTS annotator.load_run (
    load_run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_token TEXT NOT NULL UNIQUE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    completed_at TIMESTAMPTZ,
    status TEXT NOT NULL DEFAULT 'running',
    status_message TEXT,
    source_root TEXT,
    run_summary JSONB,
    error_text TEXT
);

CREATE INDEX IF NOT EXISTS annotator_load_run_doc_idx
    ON annotator.load_run (document_id, started_at DESC);

CREATE TABLE IF NOT EXISTS annotator.document_page (
    page_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_number INTEGER NOT NULL,
    page_source_id INTEGER,
    image_name TEXT,
    master_image_name TEXT,
    display_image_key TEXT,
    master_image_key TEXT,
    display_image_url TEXT,
    master_image_url TEXT,
    pdf_width NUMERIC(14, 4),
    pdf_height NUMERIC(14, 4),
    display_width INTEGER,
    display_height INTEGER,
    source_dpi NUMERIC(8, 2),
    text_blocks JSONB,
    shapes JSONB,
    page_payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (document_id, page_number)
);

CREATE INDEX IF NOT EXISTS annotator_document_page_idx
    ON annotator.document_page (document_id, page_number);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'annotator'
      AND table_name = 'document_page'
      AND column_name = 'display_image_key'
  ) THEN
    ALTER TABLE annotator.document_page ADD COLUMN display_image_key TEXT;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'annotator'
      AND table_name = 'document_page'
      AND column_name = 'master_image_key'
  ) THEN
    ALTER TABLE annotator.document_page ADD COLUMN master_image_key TEXT;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'annotator'
      AND table_name = 'document_page'
      AND column_name = 'display_image_url'
  ) THEN
    ALTER TABLE annotator.document_page ADD COLUMN display_image_url TEXT;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'annotator'
      AND table_name = 'document_page'
      AND column_name = 'master_image_url'
  ) THEN
    ALTER TABLE annotator.document_page ADD COLUMN master_image_url TEXT;
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS annotator.annotation_pair (
    pair_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT NOT NULL REFERENCES annotator.document_page (page_id) ON DELETE CASCADE,
    source_pair_index INTEGER NOT NULL,
    annotation_type TEXT NOT NULL DEFAULT 'component',
    component_x0 NUMERIC(14, 6) NOT NULL,
    component_y0 NUMERIC(14, 6) NOT NULL,
    component_x1 NUMERIC(14, 6) NOT NULL,
    component_y1 NUMERIC(14, 6) NOT NULL,
    label_text TEXT,
    label_x0 NUMERIC(14, 6),
    label_y0 NUMERIC(14, 6),
    label_x1 NUMERIC(14, 6),
    label_y1 NUMERIC(14, 6),
    raw_json JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, page_id, source_pair_index)
);

CREATE INDEX IF NOT EXISTS annotator_annotation_pair_doc_idx
    ON annotator.annotation_pair (document_id, page_id);
CREATE INDEX IF NOT EXISTS annotator_annotation_pair_label_idx
    ON annotator.annotation_pair (label_text);

CREATE TABLE IF NOT EXISTS annotator.wire_label (
    wire_label_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT NOT NULL REFERENCES annotator.document_page (page_id) ON DELETE CASCADE,
    source_wire_index INTEGER NOT NULL,
    wire_text TEXT NOT NULL,
    wire_x0 NUMERIC(14, 6),
    wire_y0 NUMERIC(14, 6),
    wire_x1 NUMERIC(14, 6),
    wire_y1 NUMERIC(14, 6),
    raw_json JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, page_id, source_wire_index)
);

CREATE INDEX IF NOT EXISTS annotator_wire_label_page_idx
    ON annotator.wire_label (document_id, page_id);

CREATE TABLE IF NOT EXISTS annotator.mask_set (
    mask_set_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT NOT NULL REFERENCES annotator.document_page (page_id) ON DELETE CASCADE,
    source_file TEXT NOT NULL,
    masked_pairs INTEGER[] NOT NULL DEFAULT '{}'::INTEGER[],
    has_overlay BOOLEAN NOT NULL DEFAULT FALSE,
    overlay_path TEXT,
    overlay_width INTEGER,
    overlay_height INTEGER,
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, page_id)
);

CREATE TABLE IF NOT EXISTS annotator.mask_pair (
    mask_pair_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    mask_set_id BIGINT NOT NULL REFERENCES annotator.mask_set (mask_set_id) ON DELETE CASCADE,
    source_pair_index INTEGER NOT NULL,
    label_text TEXT,
    component_x0 NUMERIC(14, 6),
    component_y0 NUMERIC(14, 6),
    component_x1 NUMERIC(14, 6),
    component_y1 NUMERIC(14, 6),
    raw_json JSONB NOT NULL DEFAULT '{}'::JSONB,
    UNIQUE (mask_set_id, source_pair_index)
);

CREATE TABLE IF NOT EXISTS annotator.fingerprint_template (
    template_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT NOT NULL REFERENCES annotator.document_page (page_id) ON DELETE CASCADE,
    pair_id BIGINT REFERENCES annotator.annotation_pair (pair_id) ON DELETE SET NULL,
    source_pair_index INTEGER NOT NULL,
    source_file TEXT NOT NULL,
    label_text TEXT,
    component_x0 NUMERIC(14, 6),
    component_y0 NUMERIC(14, 6),
    component_x1 NUMERIC(14, 6),
    component_y1 NUMERIC(14, 6),
    painted_x0 NUMERIC(14, 6),
    painted_y0 NUMERIC(14, 6),
    painted_x1 NUMERIC(14, 6),
    painted_y1 NUMERIC(14, 6),
    mask_pixels INTEGER,
    top_limit INTEGER,
    combined_top_coverage NUMERIC(10, 6),
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, page_id, source_pair_index, source_file)
);

CREATE INDEX IF NOT EXISTS annotator_fingerprint_template_label_idx
    ON annotator.fingerprint_template (document_id, label_text);

CREATE TABLE IF NOT EXISTS annotator.fingerprint_template_drawing (
    template_drawing_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    template_id BIGINT NOT NULL REFERENCES annotator.fingerprint_template (template_id) ON DELETE CASCADE,
    source_drawing_id BIGINT,
    seqno INTEGER,
    bbox_x0 NUMERIC(14, 6),
    bbox_y0 NUMERIC(14, 6),
    bbox_x1 NUMERIC(14, 6),
    bbox_y1 NUMERIC(14, 6),
    stroke_width NUMERIC(14, 6),
    mask_pixels INTEGER,
    hit_pixels INTEGER,
    coverage NUMERIC(10, 6),
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    UNIQUE (template_id, source_drawing_id, COALESCE(seqno, -1))
);

CREATE TABLE IF NOT EXISTS annotator.fingerprint_distance_run (
    distance_run_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    source_file TEXT NOT NULL,
    template_page INTEGER,
    template_pair INTEGER,
    params JSONB,
    source_path TEXT,
    status TEXT NOT NULL DEFAULT 'succeeded',
    total_hits INTEGER,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, source_file)
);

CREATE TABLE IF NOT EXISTS annotator.fingerprint_distance_match (
    distance_match_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    distance_run_id BIGINT NOT NULL REFERENCES annotator.fingerprint_distance_run (distance_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT REFERENCES annotator.document_page (page_id) ON DELETE SET NULL,
    source_page INTEGER NOT NULL,
    source_pair_index INTEGER,
    label_text TEXT,
    score NUMERIC(8, 6),
    bbox_x0 NUMERIC(14, 6),
    bbox_y0 NUMERIC(14, 6),
    bbox_x1 NUMERIC(14, 6),
    bbox_y1 NUMERIC(14, 6),
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (distance_run_id, source_page, source_pair_index)
);

CREATE TABLE IF NOT EXISTS annotator.runtime_snapshot (
    snapshot_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    snapshot_type TEXT NOT NULL CHECK (snapshot_type IN ('session', 'settings')),
    source_file TEXT NOT NULL,
    payload JSONB NOT NULL DEFAULT '{}'::JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, snapshot_type, source_file)
);

CREATE TABLE IF NOT EXISTS annotator.vector_page (
    vector_page_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    document_id BIGINT NOT NULL REFERENCES annotator.document (document_id) ON DELETE CASCADE,
    page_id BIGINT REFERENCES annotator.document_page (page_id) ON DELETE SET NULL,
    source_page_id BIGINT NOT NULL,
    page_number INTEGER NOT NULL,
    pdf_width NUMERIC(14, 4),
    pdf_height NUMERIC(14, 4),
    page_payload JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (load_run_id, source_page_id)
);

CREATE TABLE IF NOT EXISTS annotator.vector_drawing (
    vector_drawing_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    source_drawing_id BIGINT NOT NULL,
    vector_page_id BIGINT NOT NULL REFERENCES annotator.vector_page (vector_page_id) ON DELETE CASCADE,
    seqno INTEGER,
    x0 NUMERIC(14, 4),
    y0 NUMERIC(14, 4),
    x1 NUMERIC(14, 4),
    y1 NUMERIC(14, 4),
    stroke_color TEXT,
    stroke_width NUMERIC(14, 6),
    fill_color TEXT,
    raw_json JSONB,
    UNIQUE (load_run_id, source_drawing_id)
);

CREATE TABLE IF NOT EXISTS annotator.vector_drawing_item (
    vector_drawing_item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    load_run_id BIGINT NOT NULL REFERENCES annotator.load_run (load_run_id) ON DELETE CASCADE,
    source_item_id BIGINT NOT NULL,
    vector_drawing_id BIGINT NOT NULL REFERENCES annotator.vector_drawing (vector_drawing_id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    x1 NUMERIC(14, 4),
    y1 NUMERIC(14, 4),
    x2 NUMERIC(14, 4),
    y2 NUMERIC(14, 4),
    x3 NUMERIC(14, 4),
    y3 NUMERIC(14, 4),
    x4 NUMERIC(14, 4),
    y4 NUMERIC(14, 4),
    raw_json JSONB,
    UNIQUE (load_run_id, source_item_id)
);

CREATE INDEX IF NOT EXISTS annotator_vector_page_idx
    ON annotator.vector_page (document_id, page_number);
CREATE INDEX IF NOT EXISTS annotator_vector_drawing_idx
    ON annotator.vector_drawing (load_run_id, vector_page_id, seqno);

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

CREATE OR REPLACE FUNCTION core.normalize_wire_label(value text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT NULLIF(regexp_replace(upper(COALESCE(value, '')), '[^A-Z0-9]', '', 'g'), '')
$$;

CREATE OR REPLACE FUNCTION core.normalize_machine_key(value text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT NULLIF(regexp_replace(upper(COALESCE(value, '')), '[^A-Z0-9]', '', 'g'), '')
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

ALTER TABLE core.location_alias
    ADD COLUMN IF NOT EXISTS source text NOT NULL DEFAULT 'manual';

ALTER TABLE core.location_alias
    ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

CREATE OR REPLACE FUNCTION core.expand_location_alias(value text)
RETURNS text
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(
        (
            SELECT la.canonical_form
            FROM core.location_alias la
            WHERE core.normalize_wire_label(la.abbreviation) = core.normalize_wire_label(value)
            LIMIT 1
        ),
        NULLIF(trim(upper(COALESCE(value, ''))), '')
    )
$$;

CREATE INDEX IF NOT EXISTS core_location_alias_abbrev_norm_idx
    ON core.location_alias (core.normalize_wire_label(abbreviation))
    WHERE is_active;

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
    originating_point_norm text,
    termination_point_norm text,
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
    location_norm text,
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

ALTER TABLE core.cable_list
    ADD COLUMN IF NOT EXISTS originating_point_norm text,
    ADD COLUMN IF NOT EXISTS termination_point_norm text;

ALTER TABLE core.electrical_part
    ADD COLUMN IF NOT EXISTS location_norm text;

CREATE TABLE IF NOT EXISTS quality.ingest_run (
    run_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_token text NOT NULL UNIQUE,
    started_at timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    status text NOT NULL DEFAULT 'running',
    status_message text,
    raw_counts jsonb,
    core_counts jsonb,
    created_by text,
    notes text,
    error_text text
);

ALTER TABLE quality.ingest_run
    ADD COLUMN IF NOT EXISTS audit_counts jsonb;

CREATE INDEX IF NOT EXISTS quality_ingest_run_started_idx
    ON quality.ingest_run (started_at DESC);

CREATE TABLE IF NOT EXISTS quality.canonicalization_audit (
    audit_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ingest_run_id bigint REFERENCES quality.ingest_run (run_id) ON DELETE CASCADE,
    audited_at timestamptz NOT NULL DEFAULT now(),
    domain text NOT NULL,
    source_table text NOT NULL,
    source_field text NOT NULL,
    source_row_id bigint,
    source_row_no integer,
    source_file text,
    raw_value text NOT NULL,
    normalized_value text,
    expanded_value text,
    canonical_hit boolean NOT NULL DEFAULT false,
    status text NOT NULL DEFAULT 'unmapped',
    notes text
);

CREATE INDEX IF NOT EXISTS quality_canonicalization_audit_run_idx
    ON quality.canonicalization_audit (ingest_run_id, domain, status);

CREATE UNIQUE INDEX IF NOT EXISTS quality_canonicalization_audit_unique_idx
    ON quality.canonicalization_audit (
        domain,
        ingest_run_id,
        source_table,
        source_field,
        COALESCE(source_row_id, -1),
        COALESCE(source_row_no, -1),
        raw_value
    )
    WHERE canonical_hit = false;

CREATE OR REPLACE VIEW quality.v_canonicalization_audit_summary AS
SELECT
    COALESCE(ia.ingest_run_id, 0) AS ingest_run_id,
    ia.domain,
    ia.status,
    COUNT(*) AS sample_count,
    array_agg(DISTINCT ia.raw_value ORDER BY ia.raw_value) FILTER (WHERE ia.raw_value IS NOT NULL) AS sample_values,
    max(ia.audited_at) AS last_audited_at
FROM quality.canonicalization_audit ia
GROUP BY COALESCE(ia.ingest_run_id, 0), ia.domain, ia.status;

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
