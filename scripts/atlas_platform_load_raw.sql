TRUNCATE
    raw.cable_dcm_1650,
    raw.cable_vac_1650,
    raw.elec_parts_1650,
    raw.die_inventory,
    raw.machine_inventory,
    raw.maintenance_inventory,
    raw.die_downtime,
    raw.machine_downtime
RESTART IDENTITY;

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

