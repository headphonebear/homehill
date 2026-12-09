#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["requests", "pyyaml"]
# ///
"""Load skeleton.yaml into NetBox: create what is missing, update what differs.

Never deletes. Dry run unless --apply is given.

  NETBOX_URL=https://netbox.homehill.de NETBOX_TOKEN=... ./load.py [--apply]
"""
import os
import sys
from pathlib import Path

import requests
import yaml

APPLY = "--apply" in sys.argv
URL = os.environ.get("NETBOX_URL", "https://netbox.homehill.de").rstrip("/")
TOKEN = os.environ["NETBOX_TOKEN"]

s = requests.Session()
# NetBox 4.5+ v2 tokens start with nbt_ and use Bearer; v1 tokens use "Token"
scheme = "Bearer" if TOKEN.startswith("nbt_") else "Token"
s.headers.update({"Authorization": f"{scheme} {TOKEN}", "Accept": "application/json"})

# section in skeleton.yaml -> API endpoint
ENDPOINTS = {
    "sites": "dcim/sites",
    "locations": "dcim/locations",
    "device_roles": "dcim/device-roles",
    "inventory_item_roles": "dcim/inventory-item-roles",
    "tags": "extras/tags",
}
site_ids: dict[str, int | None] = {}


def find(endpoint: str, slug: str, extra: dict | None = None) -> dict | None:
    r = s.get(f"{URL}/api/{endpoint}/", params={"slug": slug, **(extra or {})})
    r.raise_for_status()
    res = r.json()["results"]
    return res[0] if res else None


def current(obj: dict, key: str):
    v = obj.get(key)
    if isinstance(v, dict):  # nested object -> id, choice field -> value
        return v.get("id", v.get("value"))
    return v


def upsert(section: str, want: dict) -> None:
    endpoint = ENDPOINTS[section]
    want = {"description": "", **want}
    # an unquoted comma in YAML flow style splits a value into a stray key
    stray = [k for k, v in want.items() if v is None]
    if stray:
        sys.exit(f"{section}/{want.get('slug')}: stray keys {stray}, quote the value")
    if "color" in want:  # YAML reads an all-digit color like 795548 as a number
        want["color"] = f"{want['color']:06}" if isinstance(want["color"], int) else want["color"]
    extra = None
    if section == "locations":
        want["site"] = site_ids[want["site"]]
        extra = {"site_id": want["site"]}
    label = f"{section}/{want['slug']}"
    # dry run: a site that doesn't exist yet has no id, so its rooms are new too
    unborn = section == "locations" and want["site"] is None
    have = None if unborn else find(endpoint, want["slug"], extra)
    if have is None:
        print(f"+ {label}")
        if APPLY:
            r = s.post(f"{URL}/api/{endpoint}/", json=want)
            if not r.ok:
                sys.exit(f"{label}: {r.status_code} {r.text}")
            have = r.json()
    else:
        diff = {k: v for k, v in want.items() if current(have, k) != v}
        if diff:
            print(f"~ {label}: {', '.join(f'{k}={v!r}' for k, v in diff.items())}")
            if APPLY:
                r = s.patch(f"{URL}/api/{endpoint}/{have['id']}/", json=diff)
                if not r.ok:
                    sys.exit(f"{label}: {r.status_code} {r.text}")
        else:
            print(f"= {label}")
    if section == "sites":
        site_ids[want["slug"]] = have["id"] if have else None


def main() -> None:
    data = yaml.safe_load((Path(__file__).parent / "skeleton.yaml").read_text())
    for section in ENDPOINTS:
        for item in data.get(section, []):
            upsert(section, dict(item))
    print("applied" if APPLY else "dry run, nothing written (use --apply)")


if __name__ == "__main__":
    main()
