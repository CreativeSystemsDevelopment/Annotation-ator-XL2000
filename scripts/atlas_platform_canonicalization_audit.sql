\set ON_ERROR_STOP on
\set QUIET 1
\echo 'STEP A: Refresh location/wire alias canonicalization audit'

DELETE FROM quality.canonicalization_audit
WHERE ingest_run_id = :run_id::bigint;

INSERT INTO quality.canonicalization_audit (
    ingest_run_id,
    domain,
    source_table,
    source_field,
    source_row_id,
    source_row_no,
    source_file,
    raw_value,
    normalized_value,
    expanded_value,
    canonical_hit,
    status,
    notes
)
SELECT
    :run_id::bigint,
    'location_alias'::text,
    c.source_table,
    c.source_field,
    c.source_row_id,
    c.source_row_no,
    c.source_file,
    c.raw_value,
    c.normalized_value,
    c.expanded_value,
    c.canonical_hit,
    CASE WHEN c.canonical_hit THEN 'mapped' ELSE 'unmapped' END,
    NULL
FROM (
    WITH candidates AS (
        SELECT
            'raw.cable_dcm_1650' AS source_table,
            'cable_dcm_originating_point' AS source_field,
            r.id AS source_row_id,
            r.source_row_no,
            r.source_file,
            r.originating_point AS raw_value
        FROM raw.cable_dcm_1650 r

        UNION ALL
        SELECT
            'raw.cable_dcm_1650',
            'cable_dcm_termination_point',
            r.id,
            r.source_row_no,
            r.source_file,
            r.termination_point
        FROM raw.cable_dcm_1650 r

        UNION ALL
        SELECT
            'raw.cable_dcm_1650',
            'cable_dcm_wire',
            r.id,
            r.source_row_no,
            r.source_file,
            token_positions.wire_label
        FROM raw.cable_dcm_1650 r
        CROSS JOIN LATERAL (
            SELECT *
            FROM unnest(ARRAY[r.wire1, r.wire2, r.wire3, r.wire4, r.wire5, r.wire6, r.wire7, r.wire8, r.wire9, r.wire10]) AS t(wire_label)
        ) token_positions(wire_label)

        UNION ALL
        SELECT
            'raw.cable_vac_1650',
            'cable_vac_origination_point',
            r.id,
            r.source_row_no,
            r.source_file,
            r.origination_point
        FROM raw.cable_vac_1650 r

        UNION ALL
        SELECT
            'raw.cable_vac_1650',
            'cable_vac_termination_point',
            r.id,
            r.source_row_no,
            r.source_file,
            r.termination_point
        FROM raw.cable_vac_1650 r

        UNION ALL
        SELECT
            'raw.cable_vac_1650',
            'cable_vac_wire',
            r.id,
            r.source_row_no,
            r.source_file,
            token_positions.wire_label
        FROM raw.cable_vac_1650 r
        CROSS JOIN LATERAL (
            SELECT *
            FROM unnest(ARRAY[r.wire1, r.wire2, r.wire3, r.wire4, r.wire5, r.wire6, r.wire7, r.wire8, r.wire9, r.wire10]) AS t(wire_label)
        ) token_positions(wire_label)

        UNION ALL
        SELECT
            'raw.elec_parts_1650',
            'electrical_part_location',
            r.id,
            r.source_row_no,
            r.source_file,
            r.location
        FROM raw.elec_parts_1650 r
    )
    SELECT
        source_table,
        source_field,
        source_row_id,
        source_row_no,
        source_file,
        NULLIF(trim(raw_value), '') AS raw_value,
        core.normalize_wire_label(raw_value) AS normalized_value,
        core.expand_location_alias(raw_value) AS expanded_value,
        EXISTS (
            SELECT 1
            FROM core.location_alias la
            WHERE la.is_active
              AND core.normalize_wire_label(la.abbreviation) = core.normalize_wire_label(raw_value)
        ) AS canonical_hit
    FROM candidates
    WHERE
        core.normalize_wire_label(raw_value) IS NOT NULL
        AND core.normalize_wire_label(raw_value) !~ '^[0-9]+$'
        AND length(core.normalize_wire_label(raw_value)) BETWEEN 1 AND 8
) c
WHERE NOT c.canonical_hit
ON CONFLICT DO NOTHING;

\echo 'STEP B: Canonicalization audit complete for run ' :run_id

