# Neon MCP Reference for Agents

Quick reference for AI agents using the Neon MCP server with the Atlas Platform database.

## MCP Server Identity

- **Cursor/IDE server name:** `plugin-neon-postgres-neon` (not `neon`)
- **Docs:** https://neon.tech/docs/ai/neon-mcp-server

## Atlas Platform Project (Neon)

| Resource | Value |
|----------|-------|
| Project ID | `restless-art-91953835` |
| Main branch ID | `br-damp-dream-adtixaqy` |
| Database name | `atlas_platform` |

## Tool Parameter Conventions

Use **camelCase** (not snake_case):

- `projectId`
- `branchId`
- `databaseName`
- `sql` (for `run_sql`)

## Common Operations

**List tables:**
```
get_database_tables(projectId, branchId, databaseName)
```

**Run SQL:**
```
run_sql(projectId, branchId, databaseName, sql)
```

**Describe table:**
```
describe_table_schema(projectId, branchId, databaseName, schemaName, tableName)
```

## Schema Overview (atlas_platform)

| Schema | Purpose |
|--------|---------|
| `raw` | Staging tables from CSV ingestion (cable_dcm_1650, elec_parts_1650, machine_inventory, etc.) |
| `core` | Normalized entities (cable_list, electrical_part, machine_scope, inventory_item, downtime_event) |
| `quality` | Ingest runs, canonicalization audit |
| `annotator` | Annotator artifacts (document, load_run, annotation_pair, mask_set, fingerprint_template, etc.) — apply `scripts/atlas_platform_bootstrap.sql` to create |

## Notes

- The `annotator` schema is defined in `scripts/atlas_platform_bootstrap.sql` and must be applied before using annotator tables.
- Use `scripts/migrate_annotator_data_to_neon.py` to ingest annotator outputs into Neon.
