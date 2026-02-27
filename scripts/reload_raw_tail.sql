TRUNCATE raw.machine_inventory, raw.maintenance_inventory, raw.die_downtime, raw.machine_downtime;

\copy raw.machine_inventory (item, item_description, item_status, quantity, subinventory, uom, location, lot_number, organization) FROM 'data_archive/machine_inventory.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.maintenance_inventory (location, item_number, manufacturer, part_number, description, quantity, first_check, second_check, notes, work_order, cost, total_value, cost_new, trailing1, trailing2) FROM 'data_archive/maintenance_inventory.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.die_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/mar2022_jun2024_die_downtime.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks/machine_dow_part_000.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');
\copy raw.machine_downtime (event_date, plant, shift, machine_number, part_description, die_number, reason, downtime_minutes, downtime_notes, dt_description, start_time, stop_time) FROM 'data_archive/machine_dow_chunks/machine_dow_part_001.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8');

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.machine_inventory
)
UPDATE raw.machine_inventory r
SET source_file = 'c:/new_atlas/data_archive/machine_inventory.csv',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.maintenance_inventory
)
UPDATE raw.maintenance_inventory r
SET source_file = 'c:/new_atlas/data_archive/maintenance_inventory.csv',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.die_downtime
)
UPDATE raw.die_downtime r
SET source_file = 'c:/new_atlas/data_archive/mar2022_jun2024_die_downtime.csv',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;

WITH numbered AS (
    SELECT id, row_number() OVER (ORDER BY id) AS rn
    FROM raw.machine_downtime
)
UPDATE raw.machine_downtime r
SET source_file = 'c:/new_atlas/data_archive/mar2022_jun2024_machine_downtime.csv',
    source_row_no = numbered.rn
FROM numbered
WHERE r.id = numbered.id;
