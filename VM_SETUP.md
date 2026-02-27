# Atlas Platform — VM Setup for Codespaces Agents

This document explains how **Annotation-ator XL2000** fits into the larger **Atlas Platform** and how to set up the VM for deployment and development.

## Architecture Overview

| Component | Role | Repo / Location |
|-----------|------|-----------------|
| **Atlas Platform** | Main app — continuous ingestion pipeline, dashboards, web UI | To be created on VM; will consume Annotation-ator as a feature |
| **Annotation-ator XL2000** | Feature — schematic annotator, mask painting, fingerprint matching | This repo: `CreativeSystemsDevelopment/Annotation-ator-XL2000` |
| **ap.atlas-platform.cloud** | Subdomain for the Atlas Platform app | Caddy + Cloudflare on VM |

## VM Details

| Property | Value |
|----------|-------|
| **Hostname** | `atlas-platform` |
| **External IP** | `136.112.148.169` |
| **Internal IP** | `10.128.0.7` |
| **Zone** | `us-central1-a` |
| **Machine type** | `e2-standard-2` (2 vCPU, 8 GB RAM) |
| **Boot disk** | 40 GB, Ubuntu 22.04 LTS |
| **Status** | RUNNING |
| **SSH user** | `eshan` |
| **SSH** | `ssh atlas-platform` or `ssh ap.atlas-platform.cloud` (see `~/.ssh/config`) |

**Network tags:** `agent-zero`, `http-server`, `https-server` — HTTP/HTTPS ports open.

**Service account:** GCS read-only (`devstorage.read_only`), logging, monitoring. No GCS write scope.

**gcloud SSH (if configured):** `gcloud compute ssh atlas-platform --zone us-central1-a`

**Existing subdomains on this VM:** `aac.atlas-platform.cloud`, `oc.atlas-platform.cloud`, etc. Add `ap.atlas-platform.cloud` for Atlas Platform.

## Recommended Layout on VM

```
/opt/atlas-platform/           # Main Atlas Platform app (to be built)
├── Annotation-ator-XL2000/   # This repo — cloned as feature
│   ├── tools/annotator/      # Desktop annotator + fingerprint stack
│   ├── scripts/              # Migration, export, Neon ingest
│   └── data_archive/         # CSV datasets
├── data/                     # Runtime data (vectors.db, annotations, masks)
│   ├── vector_store/
│   ├── annotations/
│   └── masks/
└── (main app UI, API, Caddy config)
```

## Clone This Repo on the VM

```bash
ssh atlas-platform
sudo mkdir -p /opt/atlas-platform
sudo chown eshan:eshan /opt/atlas-platform
cd /opt/atlas-platform

# Clone Annotation-ator XL2000 as the feature component
git clone https://github.com/CreativeSystemsDevelopment/Annotation-ator-XL2000.git .
# Or, if main app will live in parent and this is a subfolder:
# git clone https://github.com/CreativeSystemsDevelopment/Annotation-ator-XL2000.git Annotation-ator-XL2000
```

## For Codespaces Agents: Main App vs Feature

1. **Main app (Atlas Platform)** — Create the web UI, dashboards, and ingestion pipeline. This is the shell that users interact with at `ap.atlas-platform.cloud`.

2. **Annotation-ator XL2000** — Add as a feature:
   - Embed or link to the annotator workflow (e.g. "Annotate schematic" button → opens annotator UI or API)
   - Use `tools/annotator/` for PDF preprocessing, fingerprint search, and mask workflows
   - Use `scripts/migrate_annotator_data_to_neon.py` to sync annotator outputs to Neon
   - Data layer: Neon (`atlas_platform` DB) + local `vectors.db` for geometric fingerprinting

3. **Caddy** — Add a block for `ap.atlas-platform.cloud` pointing to the main app (port or static build).

## Quick Reference

- **GitHub repo:** https://github.com/CreativeSystemsDevelopment/Annotation-ator-XL2000
- **Neon DB:** `atlas_platform` (PostgreSQL) — cross-reference data, annotator schema
- **Local vector store:** `tools/annotator/data/vectors.db` — PDF vector geometry for fingerprinting
- **Neon MCP:** See [`docs/NEON_MCP_REFERENCE.md`](docs/NEON_MCP_REFERENCE.md) for project IDs, tool params, and schema overview
