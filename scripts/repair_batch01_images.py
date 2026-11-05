"""Repair Batch01 supplier images using already-cached API JSON (no 50-product refetch).

Usage (project root): py scripts/repair_batch01_images.py
This updates only scripts/Batch01_Refresh_Output/ CSV, summary and local images.
It DOES NOT touch Supabase, Flutter or the existing price values.
"""
from __future__ import annotations

import csv
import json
from collections import Counter
from pathlib import Path

import requests

from refresh_batch01 import (
    BASE, OUTPUT, RAW, IMAGES,
    image_sources_from_api, download_verified_image, write_csv,
)

REVIEW_CSV = OUTPUT / "Batch01_50_Live_Review.csv"
SUMMARY_JSON = OUTPUT / "Batch01_Summary.json"


def main():
    if not REVIEW_CSV.is_file():
        raise SystemExit(f"Missing previous refresh file: {REVIEW_CSV}")
    with REVIEW_CSV.open("r", encoding="utf-8-sig", newline="") as f:
        rows = list(csv.DictReader(f))
    if len(rows) != 50:
        raise SystemExit(f"Expected 50 reviewed components; found {len(rows)}")
    if not all((RAW / (str(r["TechnoLab ID"]).strip() + ".json")).is_file() for r in rows):
        raise SystemExit("Not all 50 raw API cache files exist. Run refresh_batch01.py first.")
    IMAGES.mkdir(parents=True, exist_ok=True)
    session = requests.Session()
    session.headers.update({"User-Agent": "EngiBridge-StudentCatalogQA/1.0", "Accept": "image/*"})
    print("Repairing images using cached TechnoLab data (no product API refresh).", flush=True)

    for idx, row in enumerate(rows, 1):
        product_id = str(row["TechnoLab ID"]).strip()
        product = json.loads((RAW / f"{product_id}.json").read_text(encoding="utf-8"))
        if str(product.get("id")) != product_id:
            raise SystemExit(f"Cached product ID mismatch for {product_id}")
        sources = image_sources_from_api(product)
        if sources:
            url, local_path, status, origin = download_verified_image(session, sources, product_id)
        else:
            url, local_path, status, origin = "", "", "NOT_VERIFIED", ""
        row["Image Filename (API)"] = str(product.get("image") or "").strip()
        row["Image URL (verified)"] = url
        row["Local Image File"] = local_path
        row["Image Status"] = status

        old_notes = [x.strip() for x in (row.get("Review Notes") or "").split(";") if x.strip()]
        old_notes = [n for n in old_notes if not n.startswith((
            "No trustworthy absolute product-image URL found",
            "Image unavailable or could not be verified",
            "Product page image lookup failed",
            "Image not verified from the API",
        ))]
        if status != "VERIFIED_DOWNLOADED":
            old_notes.append("Image not verified from the API")
        row["Review Notes"] = "; ".join(old_notes)
        ready = row["Price Status"] == "SUPPLIER_API_PRICE0" and status == "VERIFIED_DOWNLOADED"
        row["Data Status"] = "CARD_READY_NEEDS_SPECS_REVIEW" if ready else "DRAFT_NEEDS_REVIEW"
        write_csv(REVIEW_CSV, rows)
        print(f"{idx:02d}/50 ID={product_id} | image={status}", flush=True)

    summary = {
        "total": len(rows),
        "api_prices_available": sum(r["Price Status"] == "SUPPLIER_API_PRICE0" for r in rows),
        "verified_downloaded_images": sum(r["Image Status"] == "VERIFIED_DOWNLOADED" for r in rows),
        "english_descriptions": sum(r["Description Status"] == "SUPPLIER_TEXT" for r in rows),
        "card_ready": sum(r["Data Status"] == "CARD_READY_NEEDS_SPECS_REVIEW" for r in rows),
        "technical_specs_verified": 0,
        "categories": dict(Counter(r["Main Category"] for r in rows)),
        "database_modified": False,
    }
    SUMMARY_JSON.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
    print("\n=== BATCH 01 SUMMARY ===")
    for key, value in summary.items():
        if key != "categories":
            print(f"{key}: {value}")
    print("Output:", OUTPUT)
    print("Supabase: unchanged")


if __name__ == "__main__":
    main()
