\set ON_ERROR_STOP on
\set QUIET 0
\set step_label 'atlas_platform_migration_staged'
\set run_id ''
\echo 'STEP 1/3: Bootstrap (schemas, extensions, raw/core tables)'
\i c:/new_atlas/scripts/atlas_platform_bootstrap.sql
INSERT INTO quality.ingest_run (run_token, status, notes)
SELECT
    'atlas_platform_' || to_char(clock_timestamp(), 'YYYYMMDDHH24MISS.US') || '_' || txid_current()::text,
    'running',
    :'step_label'
RETURNING run_id, run_token \gset
\echo 'STEP 2/3: Load raw CSV datasets'
\i c:/new_atlas/scripts/atlas_platform_load_raw.sql
\echo 'STEP 3/3: Build core tables from raw staging'
\i c:/new_atlas/scripts/atlas_platform_truncate_core.sql
\i c:/new_atlas/scripts/atlas_platform_seed_aliases.sql
\i c:/new_atlas/scripts/core_inserts_only.sql
\echo 'STEP 4: Run canonicalization audit and capture unresolved labels'
\i c:/new_atlas/scripts/atlas_platform_canonicalization_audit.sql
\echo 'STEP 5: Update run manifest and sanity counts'
\echo 'Run token: ' :run_token
\echo 'Run id: ' :run_id
UPDATE quality.ingest_run
SET
    completed_at = clock_timestamp(),
    status = 'succeeded',
    status_message = 'Atlas Platform staged migration completed.',
    raw_counts = jsonb_build_object(
        'raw_cable_dcm', (SELECT count(*) FROM raw.cable_dcm_1650),
        'raw_cable_vac', (SELECT count(*) FROM raw.cable_vac_1650),
        'raw_elec_parts', (SELECT count(*) FROM raw.elec_parts_1650),
        'raw_die_inventory', (SELECT count(*) FROM raw.die_inventory),
        'raw_machine_inventory', (SELECT count(*) FROM raw.machine_inventory),
        'raw_maintenance_inventory', (SELECT count(*) FROM raw.maintenance_inventory),
        'raw_die_downtime', (SELECT count(*) FROM raw.die_downtime),
        'raw_machine_downtime', (SELECT count(*) FROM raw.machine_downtime)
    ),
    core_counts = jsonb_build_object(
        'core_machine_scope', (SELECT count(*) FROM core.machine_scope),
        'core_drawing', (SELECT count(*) FROM core.drawing_identity),
        'core_cable_list', (SELECT count(*) FROM core.cable_list),
        'core_inventory', (SELECT count(*) FROM core.inventory_item),
        'core_electrical_part', (SELECT count(*) FROM core.electrical_part),
        'core_downtime_event', (SELECT count(*) FROM core.downtime_event),
        'core_wire_token', (SELECT count(*) FROM core.cable_wire_token),
        'core_location_alias', (SELECT count(*) FROM core.location_alias)
    ),
    audit_counts = jsonb_build_object(
        'unmapped_location_alias_candidates', (
            SELECT count(*)
            FROM quality.canonicalization_audit q
            WHERE q.ingest_run_id = :run_id::bigint
              AND q.status = 'unmapped'
        ),
        'total_audit_rows', (
            SELECT count(*)
            FROM quality.canonicalization_audit q
            WHERE q.ingest_run_id = :run_id::bigint
        )
    )
WHERE run_id = :run_id::bigint;

SELECT
  (SELECT count(*) FROM raw.cable_dcm_1650) AS raw_cable_dcm,
  (SELECT count(*) FROM raw.cable_vac_1650) AS raw_cable_vac,
  (SELECT count(*) FROM raw.elec_parts_1650) AS raw_elec_parts,
  (SELECT count(*) FROM raw.die_inventory) AS raw_die_inv,
  (SELECT count(*) FROM raw.machine_inventory) AS raw_machine_inv,
  (SELECT count(*) FROM raw.maintenance_inventory) AS raw_maint_inv,
  (SELECT count(*) FROM raw.die_downtime) AS raw_die_dow,
  (SELECT count(*) FROM raw.machine_downtime) AS raw_machine_dow,
  (SELECT count(*) FROM core.machine_scope) AS core_machine_scope,
  (SELECT count(*) FROM core.drawing_identity) AS core_drawing,
  (SELECT count(*) FROM core.cable_list) AS core_cable_list,
  (SELECT count(*) FROM core.inventory_item) AS core_inventory,
  (SELECT count(*) FROM core.electrical_part) AS core_electrical_part,
  (SELECT count(*) FROM core.downtime_event) AS core_downtime_event,
  (SELECT count(*) FROM core.cable_wire_token) AS core_wire_token,
  (SELECT count(*) FROM core.location_alias) AS core_alias;
