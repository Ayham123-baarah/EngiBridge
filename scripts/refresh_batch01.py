"""EngiBridge Batch 01: refresh 50 approved parts using TechnoLab's public API.

Usage from Flutter project root:
    py scripts/refresh_batch01.py

Requires: requests  (py -m pip install requests)
Does NOT read or write Supabase or any Flutter files.
"""

from __future__ import annotations

import csv
import html
import json
import re
import time
from collections import Counter
from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urljoin, urlparse

try:
    import requests
except ImportError:
    raise SystemExit("Missing 'requests'. Run: py -m pip install requests")

BASE = Path(__file__).resolve().parent
INPUT = BASE / "EngiBridge_Batch01_50_Review.csv"
OUTPUT = BASE / "Batch01_Refresh_Output"
RAW = OUTPUT / "raw_api"
IMAGES = OUTPUT / "images"
API = "https://api.technolab.ps/item/getItem"
PRODUCT_PAGE = "https://technolab.ps/detail/{}"
DELAY_SECONDS = 1.0
MAX_IMAGE_BYTES = 6 * 1024 * 1024


class PlainText(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []
        self.hidden = 0

    def handle_starttag(self, tag, attrs):
        if tag.lower() in {"script", "style", "svg"}:
            self.hidden += 1
        if not self.hidden and tag.lower() in {"br", "p", "li", "div", "tr"}:
            self.parts.append(" ")

    def handle_endtag(self, tag):
        if tag.lower() in {"script", "style", "svg"}:
            self.hidden = max(0, self.hidden - 1)

    def handle_data(self, data):
        if not self.hidden and data.strip():
            self.parts.append(data)


def clean_description(value):
    if not isinstance(value, str):
        return ""
    parser = PlainText()
    parser.feed(value)
    text = html.unescape(" ".join(parser.parts))
    # English catalog; no automatic translation, and no fabricated content.
    text = re.sub(r"[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]+", " ", text)
    text = re.sub(r"[\u200b-\u200f\u202a-\u202e\ufeff]", "", text)
    text = re.sub(r"\s+", " ", text).strip()
    return text[:2500] if len(text) >= 25 else ""


class ImageHints(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.images: list[tuple[str, str, str]] = []
        self.title = ""
        self.in_title = False

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        tag = tag.lower()
        if tag == "title":
            self.in_title = True
        if tag == "meta":
            kind = (attrs.get("property") or attrs.get("name") or "").lower()
            if kind in {"og:image", "og:image:url", "twitter:image"}:
                value = attrs.get("content") or ""
                if value:
                    self.images.append((value, "", "meta:" + kind))
        if tag == "img":
            alt = attrs.get("alt") or ""
            for attr in ("src", "data-src", "data-lazy-src"):
                value = attrs.get(attr) or ""
                if value:
                    self.images.append((value, alt, attr))
        if tag == "source":
            srcset = attrs.get("srcset") or ""
            if srcset:
                self.images.append((srcset.split(",")[0].strip().split(" ")[0], "", "srcset"))

    def handle_endtag(self, tag):
        if tag.lower() == "title":
            self.in_title = False

    def handle_data(self, data):
        if self.in_title:
            self.title += data


def unique_pairs(items):
    seen = set()
    for item in items:
        if item not in seen:
            seen.add(item)
            yield item


def get_with_retries(session, url, *, params=None, stream=False):
    for attempt in range(3):
        try:
            response = session.get(url, params=params, timeout=(10, 25), stream=stream)
            if response.status_code in {429, 500, 502, 503, 504}:
                response.close()
                if attempt < 2:
                    time.sleep(2.0 * (attempt + 1))
                    continue
            response.raise_for_status()
            return response
        except requests.RequestException:
            if attempt == 2:
                raise
            time.sleep(2.0 * (attempt + 1))
    raise RuntimeError("Exhausted retries")


def get_product(session, item_id):
    response = get_with_retries(session, API, params={"barcodeOrId": item_id})
    try:
        payload = response.json()
    finally:
        response.close()
    if not isinstance(payload, dict) or payload.get("status") != "success":
        raise ValueError("Supplier API did not return success")
    product = payload.get("message")
    if not isinstance(product, dict):
        raise ValueError("Supplier API returned an unexpected product shape")
    if str(product.get("id", "")).strip() != item_id:
        raise ValueError("Supplier returned a different TechnoLab ID")
    return product


def parse_price(value):
    if value is None or isinstance(value, bool):
        return "", "MISSING"
    try:
        price = Decimal(str(value).replace(",", "").strip())
        if not price.is_finite() or price < 0:
            return "", "INVALID_PRICE"
        if price == 0:
            return "0.00", "REVIEW_ZERO_PRICE"
        return f"{price:.2f}", "SUPPLIER_API_PRICE0"
    except (InvalidOperation, ValueError):
        return "", "INVALID_PRICE"


def image_filename(value):
    if isinstance(value, str):
        return value.strip()
    if isinstance(value, dict):
        return str(value.get("url") or value.get("image") or value.get("path") or "").strip()
    return ""


def image_sources_from_api(product):
    """Build the provider's real /images/ URL for API filenames.

    TechnoLab product.image may contain only a file name, e.g. UUID.webp.
    Its provider image base has been validated against product ID 1.
    """
    from urllib.parse import quote

    def provider_url(item):
        val = image_filename(item)
        if not val:
            return ""
        if val.startswith(("https://", "http://")):
            return val
        filename = Path(urlparse(val.replace("\\", "/")).path).name
        if not filename or "." not in filename:
            return ""
        return "https://api.technolab.ps/images/" + quote(filename, safe="-_.")

    result = []
    for key in ("image", "imageUrl", "imageURL", "images", "imageUrls", "imageList"):
        value = product.get(key)
        items = value if isinstance(value, list) else [value]
        for item in items:
            url = provider_url(item)
            if url:
                result.append((url, "api:" + key))
    return result


def image_sources_from_page(session, product_id, supplier_name, image_hint):
    url = PRODUCT_PAGE.format(product_id)
    response = get_with_retries(session, url)
    try:
        page = response.text
    finally:
        response.close()
    parser = ImageHints()
    parser.feed(page)
    name_tokens = {t.lower() for t in re.findall(r"[a-zA-Z0-9]+", supplier_name) if len(t) > 3}
    filename = Path(urlparse(image_hint).path).name.lower() if image_hint else ""
    candidates = []
    for src, alt, origin in parser.images:
        if src.startswith(("data:", "blob:", "javascript:")):
            continue
        image_url = urljoin(url, src)
        if not image_url.startswith(("http://", "https://")):
            continue
        url_basename = Path(urlparse(image_url).path).name.lower()
        alt_tokens = {t.lower() for t in re.findall(r"[a-zA-Z0-9]+", alt) if len(t) > 3}
        overlap = len(name_tokens.intersection(alt_tokens))
        is_exact_filename = bool(filename and filename == url_basename)
        required_overlap = max(2, (len(name_tokens) * 3 + 4) // 5)
        # Conservative matching: avoid similarly named accessories or related items.
        if is_exact_filename or (len(name_tokens) >= 2 and overlap >= required_overlap):
            score = (100 if is_exact_filename else 0) + overlap * 5
            candidates.append((score, image_url, origin))
    candidates.sort(reverse=True)
    return [(url, origin) for _, url, origin in candidates[:7]]


def download_verified_image(session, candidates, product_id):
    for url, origin in unique_pairs(candidates):
        try:
            time.sleep(DELAY_SECONDS)
            response = get_with_retries(session, url, stream=True)
            try:
                mime = response.headers.get("Content-Type", "").split(";")[0].lower().strip()
                extensions = {
                    "image/jpeg": ".jpg", "image/png": ".png",
                    "image/webp": ".webp", "image/gif": ".gif",
                }
                ext = extensions.get(mime)
                if not ext:
                    continue
                size = 0
                chunks = []
                for chunk in response.iter_content(chunk_size=65536):
                    if chunk:
                        size += len(chunk)
                        if size > MAX_IMAGE_BYTES:
                            break
                        chunks.append(chunk)
                if size == 0 or size > MAX_IMAGE_BYTES:
                    continue
                signature = b"".join(chunks)[:16]
                valid = (ext == ".jpg" and signature.startswith(b"\xff\xd8\xff")) or (
                    ext == ".png" and signature.startswith(b"\x89PNG\r\n\x1a\n")) or (
                    ext == ".webp" and signature.startswith(b"RIFF") and signature[8:12] == b"WEBP") or (
                    ext == ".gif" and signature[:6] in (b"GIF87a", b"GIF89a"))
                if not valid:
                    continue
                path = IMAGES / f"{product_id}{ext}"
                path.write_bytes(b"".join(chunks))
                return url, str(path.relative_to(BASE)).replace("\\", "/"), "VERIFIED_DOWNLOADED", origin
            finally:
                response.close()
        except (requests.RequestException, OSError):
            continue
    return "", "", "NOT_VERIFIED", ""


def write_csv(path, rows):
    headers = [
        "Catalog ID", "Component Name", "Main Category", "Subcategory",
        "TechnoLab ID", "Supplier Original Name", "Supplier Product URL",
        "Price NIS (API)", "Price Status", "Historical Price NIS",
        "Image Filename (API)", "Image URL (verified)", "Local Image File", "Image Status",
        "Description (English)", "Description Status", "Technical Specs Status",
        "Data Status", "Review Notes", "Last Refreshed UTC",
    ]
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.DictWriter(f, headers, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def main():
    OUTPUT.mkdir(exist_ok=True)
    RAW.mkdir(exist_ok=True)
    IMAGES.mkdir(exist_ok=True)
    if not INPUT.exists():
        raise SystemExit(f"Missing input CSV: {INPUT}")
    with INPUT.open(encoding="utf-8-sig", newline="") as f:
        approved = list(csv.DictReader(f))
    ids = [str(r["TechnoLab ID"]).strip() for r in approved]
    if len(approved) != 50 or len(set(ids)) != 50 or any(not x.isdigit() for x in ids):
        raise SystemExit("Input must contain exactly 50 unique numeric TechnoLab IDs")
    if any(not r["Main Category"].strip() or not r["Subcategory"].strip() or not r["Component Name"].strip() for r in approved):
        raise SystemExit("Input missing approved component name/category")

    session = requests.Session()
    session.headers.update({"User-Agent": "EngiBridge-StudentCatalogQA/1.0", "Accept": "application/json, text/html, image/*"})
    results = []
    print("Fetching 50 approved components; this may take a few minutes.", flush=True)
    for idx, row in enumerate(approved, 1):
        product_id = str(row["TechnoLab ID"]).strip()
        notes = []
        source_name = ""
        img_filename = ""
        price, price_status = "", "MISSING"
        description = ""
        image_url, local_image, img_status = "", "", "NOT_VERIFIED"
        api_ok = False
        try:
            time.sleep(DELAY_SECONDS)
            product = get_product(session, product_id)
            api_ok = True
            (RAW / f"{product_id}.json").write_text(json.dumps(product, ensure_ascii=False, indent=2), encoding="utf-8")
            source_name = str(product.get("name") or "").strip()
            price, price_status = parse_price(product.get("price0"))
            description = clean_description(product.get("description"))
            img_filename = image_filename(product.get("image"))
            sources = image_sources_from_api(product)
            # Only fall back to product HTML when the API has no image reference.
            if not sources:
                try:
                    time.sleep(DELAY_SECONDS)
                    page_sources = image_sources_from_page(session, product_id, source_name, img_filename)
                    sources.extend(page_sources)
                except (requests.RequestException, ValueError, UnicodeError) as err:
                    notes.append("Product page image lookup failed: " + str(err)[:90])
            if sources:
                image_url, local_image, img_status, _ = download_verified_image(session, sources, product_id)
            else:
                notes.append("No trustworthy absolute product-image URL found")
        except (requests.RequestException, ValueError, KeyError) as err:
            notes.append("API error: " + str(err)[:130])
        if img_status != "VERIFIED_DOWNLOADED":
            notes.append("Image unavailable or could not be verified")
        if price_status != "SUPPLIER_API_PRICE0":
            notes.append("Supplier price needs review")
        if not description:
            notes.append("No usable English description")
        if source_name and source_name != row.get("Supplier Original Name", "").strip():
            notes.append("Supplier name changed; compare approved name")

        card_ready = bool(api_ok and price_status == "SUPPLIER_API_PRICE0" and img_status == "VERIFIED_DOWNLOADED")
        record = {
            "Catalog ID": row["Catalog ID"],
            "Component Name": row["Component Name"],
            "Main Category": row["Main Category"],
            "Subcategory": row["Subcategory"],
            "TechnoLab ID": product_id,
            "Supplier Original Name": source_name,
            "Supplier Product URL": PRODUCT_PAGE.format(product_id),
            "Price NIS (API)": price,
            "Price Status": price_status,
            "Historical Price NIS": row.get("Price NIS (historical snapshot)", ""),
            "Image Filename (API)": img_filename,
            "Image URL (verified)": image_url,
            "Local Image File": local_image,
            "Image Status": img_status,
            "Description (English)": description,
            "Description Status": "SUPPLIER_TEXT" if description else "MISSING",
            "Technical Specs Status": "PENDING_MANUAL_VERIFICATION",
            "Data Status": "CARD_READY_NEEDS_SPECS_REVIEW" if card_ready else "DRAFT_NEEDS_REVIEW",
            "Review Notes": "; ".join(notes),
            "Last Refreshed UTC": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        }
        results.append(record)
        # Save after every item, even if user stops early; rerun allowed.
        write_csv(OUTPUT / "Batch01_50_Live_Review.csv", results)
        print(f"{idx:02d}/50 ID={product_id} | price={price or '-'} | image={img_status} | {record['Data Status']}", flush=True)

    counts = Counter(r["Data Status"] for r in results)
    summary = {
        "total": len(results),
        "api_prices_available": sum(r["Price Status"] == "SUPPLIER_API_PRICE0" for r in results),
        "verified_downloaded_images": sum(r["Image Status"] == "VERIFIED_DOWNLOADED" for r in results),
        "english_descriptions": sum(r["Description Status"] == "SUPPLIER_TEXT" for r in results),
        "card_ready": counts.get("CARD_READY_NEEDS_SPECS_REVIEW", 0),
        "technical_specs_verified": 0,
        "categories": dict(Counter(r["Main Category"] for r in results)),
        "database_modified": False,
    }
    (OUTPUT / "Batch01_Summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print("\n=== BATCH 01 SUMMARY ===")
    for key, value in summary.items():
        if key != "categories":
            print(f"{key}: {value}")
    print("Output: ", OUTPUT)
    print("Supabase: unchanged")


if __name__ == "__main__":
    main()
