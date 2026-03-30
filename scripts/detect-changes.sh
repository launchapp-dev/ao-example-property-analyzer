#!/usr/bin/env bash
# detect-changes.sh — Diff today's listing scan against yesterday's
# Usage: scripts/detect-changes.sh <scan-dir>
# Output: output/alerts/changes-YYYY-MM-DD.json

set -euo pipefail

SCAN_DIR="${1:-output/scans}"
TODAY=$(date +%Y-%m-%d)
OUTPUT_DIR="output/alerts"
OUTPUT_FILE="${OUTPUT_DIR}/changes-${TODAY}.json"

mkdir -p "${OUTPUT_DIR}"

# Find the two most recent scan files
SCANS=($(ls -t "${SCAN_DIR}"/scan-*.json 2>/dev/null || true))

if [ "${#SCANS[@]}" -eq 0 ]; then
  echo '{"error": "No scan files found", "changes": []}' > "${OUTPUT_FILE}"
  echo "No scan files found in ${SCAN_DIR}"
  exit 0
fi

LATEST="${SCANS[0]}"
PREVIOUS="${SCANS[1]:-}"

# If only one scan file exists, treat everything as new
if [ -z "${PREVIOUS}" ]; then
  echo "Only one scan file found. Treating all listings as new."
  python3 - <<EOF
import json, sys
from datetime import datetime

with open("${LATEST}") as f:
    today = json.load(f)

changes = []
for listing in today.get("listings", []):
    changes.append({
        "property_id": listing["property_id"],
        "address": listing["address"],
        "change_type": "new_to_scan",
        "current_price": listing["listing_price"],
        "previous_price": None,
        "price_change": 0,
        "price_change_pct": 0,
        "days_on_market": listing.get("days_on_market", 0),
        "is_fresh_listing": listing.get("days_on_market", 999) <= 7,
        "is_stale_listing": listing.get("days_on_market", 0) >= 60
    })

output = {
    "generated_at": datetime.utcnow().isoformat() + "Z",
    "scan_date": "${TODAY}",
    "previous_scan_date": None,
    "total_changes": len(changes),
    "new_listings": len([c for c in changes if c["change_type"] == "new_to_scan"]),
    "price_drops": 0,
    "price_increases": 0,
    "removed_listings": 0,
    "changes": changes
}

with open("${OUTPUT_FILE}", "w") as f:
    json.dump(output, f, indent=2)

print(f"Changes written to ${OUTPUT_FILE}")
print(f"Total: {len(changes)} new listings detected")
EOF
  exit 0
fi

# Compare the two scans
python3 - <<EOF
import json
from datetime import datetime

with open("${LATEST}") as f:
    today = json.load(f)

with open("${PREVIOUS}") as f:
    yesterday = json.load(f)

# Build lookup by property_id
today_map = {l["property_id"]: l for l in today.get("listings", [])}
yesterday_map = {l["property_id"]: l for l in yesterday.get("listings", [])}

changes = []

# Check for new listings and price changes
for pid, listing in today_map.items():
    if pid not in yesterday_map:
        changes.append({
            "property_id": pid,
            "address": listing["address"],
            "change_type": "new_listing",
            "current_price": listing["listing_price"],
            "previous_price": None,
            "price_change": 0,
            "price_change_pct": 0.0,
            "days_on_market": listing.get("days_on_market", 0),
            "is_fresh_listing": listing.get("days_on_market", 999) <= 7,
            "is_stale_listing": listing.get("days_on_market", 0) >= 60
        })
    else:
        prev = yesterday_map[pid]
        curr_price = listing["listing_price"]
        prev_price = prev["listing_price"]
        if curr_price != prev_price:
            change = curr_price - prev_price
            change_pct = (change / prev_price) * 100
            changes.append({
                "property_id": pid,
                "address": listing["address"],
                "change_type": "price_drop" if change < 0 else "price_increase",
                "current_price": curr_price,
                "previous_price": prev_price,
                "price_change": change,
                "price_change_pct": round(change_pct, 2),
                "days_on_market": listing.get("days_on_market", 0),
                "is_fresh_listing": listing.get("days_on_market", 999) <= 7,
                "is_stale_listing": listing.get("days_on_market", 0) >= 60
            })

# Check for removed listings
removed = []
for pid in yesterday_map:
    if pid not in today_map:
        removed.append({
            "property_id": pid,
            "address": yesterday_map[pid]["address"],
            "change_type": "removed",
            "current_price": None,
            "previous_price": yesterday_map[pid]["listing_price"],
            "price_change": 0,
            "price_change_pct": 0.0,
            "days_on_market": 0,
            "is_fresh_listing": False,
            "is_stale_listing": False
        })

all_changes = changes + removed
price_drops = [c for c in all_changes if c["change_type"] == "price_drop"]
price_increases = [c for c in all_changes if c["change_type"] == "price_increase"]
new_listings = [c for c in all_changes if c["change_type"] == "new_listing"]

output = {
    "generated_at": datetime.utcnow().isoformat() + "Z",
    "scan_date": "${TODAY}",
    "previous_scan_date": "${PREVIOUS}".split("scan-")[-1].replace(".json", ""),
    "total_changes": len(all_changes),
    "new_listings": len(new_listings),
    "price_drops": len(price_drops),
    "price_increases": len(price_increases),
    "removed_listings": len(removed),
    "notable": {
        "significant_price_drops": [c for c in price_drops if c["price_change_pct"] <= -5],
        "fresh_listings": [c for c in new_listings if c.get("is_fresh_listing")],
        "stale_with_drop": [c for c in price_drops if c.get("is_stale_listing")]
    },
    "changes": all_changes
}

with open("${OUTPUT_FILE}", "w") as f:
    json.dump(output, f, indent=2)

print(f"Changes detected: {len(all_changes)} total")
print(f"  New listings:    {len(new_listings)}")
print(f"  Price drops:     {len(price_drops)}")
print(f"  Price increases: {len(price_increases)}")
print(f"  Removed:         {len(removed)}")
print(f"Output: ${OUTPUT_FILE}")
EOF
