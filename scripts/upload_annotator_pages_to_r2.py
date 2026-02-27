"""Upload annotator page images to Cloudflare R2 and emit an index file."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Upload page images to Cloudflare R2")
    parser.add_argument(
        "--annotator-root",
        default=str(Path(__file__).resolve().parent.parent / "tools" / "annotator"),
        help="Path containing annotations, data, and image files.",
    )
    parser.add_argument(
        "--document-key",
        default=None,
        help="Document key override. Defaults to metadata pdf stem.",
    )
    parser.add_argument("--bucket", required=True, help="Cloudflare R2 bucket name.")
    parser.add_argument(
        "--prefix",
        default="annotator/pages",
        help="Object key prefix inside bucket (without trailing slash).",
    )
    parser.add_argument(
        "--wrangler-cmd",
        default="npx",
        help="Wrangler executable command (for example: npx, pnpm wrangler, wrangler).",
    )
    parser.add_argument(
        "--wrangler-subcommand",
        default="wrangler",
        help="Optional wrapper command when using npx/pnpm/yarn.",
    )
    parser.add_argument("--public-base-url", default=None, help="Optional base URL for public R2 objects.")
    parser.add_argument(
        "--output-index",
        default=str(Path(__file__).resolve().parent.parent / "tools" / "annotator" / "data" / "image_assets.json"),
        help="Where to write page image key/url map.",
    )
    parser.add_argument(
        "--skip-master",
        action="store_true",
        help="Do not upload master images.",
    )
    parser.add_argument("--dry-run", action="store_true", help="Build index only, do not call wrangler.")
    return parser.parse_args()


def _require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def _to_int(value: Any) -> Optional[int]:
    if value is None:
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def _to_str(value: Any) -> Optional[str]:
    if isinstance(value, str):
        text = value.strip()
        return text if text else None
    return None


def _load_metadata(annotator_root: Path) -> Dict[str, Any]:
    metadata_path = annotator_root / "data" / "metadata.json"
    _require(metadata_path.exists(), f"Missing metadata file: {metadata_path}")
    with metadata_path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    _require(isinstance(data, dict), f"Malformed metadata: {metadata_path}")
    return data


def _document_key(meta: Dict[str, Any], explicit: Optional[str]) -> str:
    if explicit:
        return explicit.strip()
    pdf = str(meta.get("pdf", "annotator-document"))
    stem = Path(pdf).stem
    return stem if stem else pdf


def _build_wrangler_cmd(args: argparse.Namespace) -> List[str]:
    base = args.wrangler_cmd.strip().split()
    if (
        len(base) == 1
        and base[0] in {"npx", "pnpm", "yarn"}
    ):
        base.extend([args.wrangler_subcommand])
    return base


def _put_object_command(
    wrangler_cmd: List[str],
    bucket: str,
    object_key: str,
    source: Path,
) -> List[str]:
    return [
        *wrangler_cmd,
        "r2",
        "object",
        "put",
        f"{bucket}/{object_key}",
        "--file",
        str(source),
        "--content-type",
        "image/png",
    ]


def _public_url(base: Optional[str], object_key: str) -> Optional[str]:
    if not base:
        return None
    return f"{base.rstrip('/')}/{object_key}"


def _safe_stem(file_name: Optional[str]) -> Optional[str]:
    return _to_str(file_name)


def _upload(
    source_root: Path,
    asset_key: str,
    source_dir: str,
    filename: Optional[str],
    args: argparse.Namespace,
    wrangler_cmd: List[str],
    public_base: Optional[str],
    page_entry: Dict[str, Any],
) -> None:
    if not filename:
        return
    source = source_root / source_dir / filename
    if not source.exists():
        return

    object_key = f"{args.prefix.strip('/')}/{page_entry['document_key']}/{source_dir}/{filename}"
    cmd = _put_object_command(wrangler_cmd, args.bucket, object_key, source)
    if not args.dry_run:
        result = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
        )
    else:
        result = None

    if result is not None and result.returncode != 0:
        raise SystemExit(f"wrangler upload failed for {filename}: {result.stderr or result.stdout}")

    page_entry[f"{asset_key}_key"] = object_key
    page_entry[f"{asset_key}_name"] = filename
    page_entry[f"{asset_key}_url"] = _public_url(public_base, object_key)


def main() -> None:
    args = parse_args()
    annotator_root = Path(args.annotator_root).expanduser().resolve()
    _require(annotator_root.exists(), f"annotator-root does not exist: {annotator_root}")

    metadata = _load_metadata(annotator_root)
    pages = metadata.get("pages")
    _require(isinstance(pages, list), "metadata pages field must be a list")
    document_key = _document_key(metadata, args.document_key)

    data_root = annotator_root / "data"
    _require(data_root.exists(), f"Missing data directory: {data_root}")
    _require((data_root / "pages").exists(), f"Missing data/pages directory: {data_root / 'pages'}")

    wrangler_cmd = _build_wrangler_cmd(args)
    index: List[Dict[str, Any]] = []

    for page in pages:
        if not isinstance(page, dict):
            continue
        raw_page_no = page.get("page")
        if raw_page_no is None:
            raw_page_no = page.get("page_no")
        if raw_page_no is None:
            raw_page_no = page.get("page_num")
        if raw_page_no is None:
            raw_page_no = page.get("index")
        page_no = _to_int(raw_page_no)
        if page_no is None:
            continue

        page_entry: Dict[str, Any] = {
            "page": page_no,
            "document_key": document_key,
        }

        _upload(
            data_root,
            "display_image",
            "pages",
            _safe_stem(page.get("image")),
            args,
            wrangler_cmd,
            args.public_base_url,
            page_entry,
        )

        if not args.skip_master:
            _upload(
                data_root,
                "master_image",
                "master",
                _safe_stem(page.get("master_image")),
                args,
                wrangler_cmd,
                args.public_base_url,
                page_entry,
            )
        index.append(page_entry)

    payload = {
        "version": 1,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "document_key": document_key,
        "bucket": args.bucket,
        "prefix": args.prefix.strip("/"),
        "public_base_url": args.public_base_url,
        "pages": index,
    }
    output = Path(args.output_index).expanduser().resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2, ensure_ascii=False)

    print(
        "R2 image upload complete\n"
        f"document_key={document_key}\n"
        f"uploaded_pages={len(index)}\n"
        f"dry_run={args.dry_run}\n"
        f"index={output}"
    )


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1)
