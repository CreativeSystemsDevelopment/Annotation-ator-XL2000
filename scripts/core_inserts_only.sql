\set dcm_file 'c:/new_atlas/data_archive/1650_dcm_cab.csv'
\set vac_file 'c:/new_atlas/data_archive/1650_vac_cab.csv'
\set elec_file 'c:/new_atlas/data_archive/1650_elec_parts.csv'
\set die_inv_file 'c:/new_atlas/data_archive/die_inventory.csv'
\set mach_inv_file 'c:/new_atlas/data_archive/machine_inventory.csv'
\set maint_inv_file 'c:/new_atlas/data_archive/maintenance_inventory.csv'
\set die_dow_file 'c:/new_atlas/data_archive/mar2022_jun2024_die_downtime.csv'
\set mach_dow_file 'c:/new_atlas/data_archive/mar2022_jun2024_machine_downtime.csv'

INSERT INTO core.machine_scope (machine_key, machine_name, organization, source_hint)
SELECT DISTINCT
    m.machine_key,
    m.machine_name,
    NULLIF(NULLIF(trim(m.organization), ''), '') AS organization,
    'raw_downtime'
FROM (
    SELECT DISTINCT core.normalize_machine_key(machine_number) AS machine_key,
           NULLIF(trim(machine_number), '') AS machine_name,
           NULLIF(trim(plant), '') AS organization
      FROM raw.machine_downtime
    UNION
    SELECT DISTINCT core.normalize_machine_key(machine_number) AS machine_key,
           NULLIF(trim(machine_number), '') AS machine_name,
           NULLIF(trim(plant), '') AS organization
      FROM raw.die_downtime
    UNION
    SELECT DISTINCT core.normalize_machine_key(equipment) AS machine_key,
           NULLIF(trim(equipment), '') AS machine_name,
           NULL AS organization
      FROM raw.elec_parts_1650
    UNION
    SELECT DISTINCT core.normalize_machine_key(equipment) AS machine_key,
           NULLIF(trim(equipment), '') AS machine_name,
           NULL AS organization
      FROM raw.cable_dcm_1650
) m
WHERE m.machine_key IS NOT NULL
ON CONFLICT (machine_key) DO NOTHING;

INSERT INTO core.drawing_identity (machine_id, drawing_number, source_file, source_row_no)
SELECT m.machine_id,
       NULLIF(trim(r.drawing_number), ''),
       :'dcm_file',
       r.source_row_no
FROM raw.cable_dcm_1650 r
    LEFT JOIN core.machine_scope m
    ON m.machine_key = core.normalize_machine_key(r.equipment)
WHERE NULLIF(trim(r.drawing_number), '') IS NOT NULL
ON CONFLICT (drawing_number) DO NOTHING;

INSERT INTO core.drawing_identity (machine_id, drawing_number, source_file, source_row_no)
SELECT m.machine_id,
       NULLIF(trim(r.drawing_number), ''),
       :'elec_file',
       r.source_row_no
FROM raw.elec_parts_1650 r
    LEFT JOIN core.machine_scope m
    ON m.machine_key = core.normalize_machine_key(r.equipment)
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
    originating_point_norm,
    termination_point_norm,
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
    core.expand_location_alias(r.originating_point),
    core.expand_location_alias(r.termination_point),
    NULLIF(trim(r.cable_type), ''),
    NULLIF(trim(r.cable_color), ''),
    NULLIF(trim(r.conduit_size), ''),
    NULLIF(trim(r.conduit_qty), ''),
    NULLIF(trim(r.notes), ''),
    r.id,
    r.source_row_no
FROM raw.cable_dcm_1650 r
    LEFT JOIN core.machine_scope m
    ON m.machine_key = core.normalize_machine_key(r.equipment)
;

INSERT INTO core.cable_list (
    source_file,
    source_system,
    machine_id,
    drawing_number,
    cable_label,
    originating_point,
    termination_point,
    originating_point_norm,
    termination_point_norm,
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
    core.expand_location_alias(r.origination_point),
    core.expand_location_alias(r.termination_point),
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
    core.normalize_wire_label(token_positions.wire_label),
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
    core.normalize_wire_label(token_positions.wire_label),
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
    location_norm,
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
    core.expand_location_alias(r.location),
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
    ON m.machine_key = core.normalize_machine_key(r.equipment)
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
    core.normalize_machine_key(r.machine_number),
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
    ON m.machine_key = core.normalize_machine_key(r.machine_number)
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
    core.normalize_machine_key(r.machine_number),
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
    ON m.machine_key = core.normalize_machine_key(r.machine_number)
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



