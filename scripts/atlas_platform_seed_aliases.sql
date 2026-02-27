INSERT INTO core.location_alias (abbreviation, canonical_form, canonical_description, source, is_active)
VALUES
    ('CP', 'CONTROL PANEL', 'Control Panel', 'manual', TRUE),
    ('(CP)', 'CONTROL PANEL', 'Control Panel', 'manual', TRUE),
    ('PP', 'POWER PANEL', 'Power Panel', 'manual', TRUE),
    ('P/P', 'POWER PANEL', 'Power Panel', 'manual', TRUE),
    ('LP', 'LOCAL PANEL', 'Local Panel', 'manual', TRUE),
    ('XFER', 'TRANSFER', 'Transfer Station', 'manual', TRUE),
    ('PLC', 'PLC', 'Programmable Logic Controller', 'manual', TRUE),
    ('CAB', 'CABINET', 'Electrical Cabinet', 'manual', TRUE)
ON CONFLICT (abbreviation) DO UPDATE
    SET canonical_form = EXCLUDED.canonical_form,
        canonical_description = EXCLUDED.canonical_description,
        source = EXCLUDED.source,
        is_active = EXCLUDED.is_active;

