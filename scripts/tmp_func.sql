CREATE SCHEMA IF NOT EXISTS core;
CREATE OR REPLACE FUNCTION core.normalize_text_value(value text)
RETURNS text
LANGUAGE sql
IMMUTABLE
AS $$
SELECT NULLIF(trim(upper(regexp_replace(regexp_replace(COALESCE(value, ''''), ''\\s+'', '' '', ''g''), ''[^A-Z0-9._/()\\-'', ''''), '''', ''g'')), '''')
$$;
