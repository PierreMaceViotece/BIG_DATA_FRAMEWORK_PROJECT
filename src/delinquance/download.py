"""Download the raw datasets of the project (bronze layer).

Source: SSMSI, "Bases statistiques communale, departementale et regionale de la
delinquance enregistree par la police et la gendarmerie nationales", published
on data.gouv.fr under the Licence Ouverte / Open Licence 2.0.

The files are written exactly as served, without any transformation. The
URLs point to the July 2026 edition (data 2016-2025). The SHA-256 checksum of
each file is compared with the one of the snapshot used in the project, and a
manifest records the download date, the size and the number of rows.
"""

import argparse
import csv
import datetime
import hashlib
import io
import json
import pathlib
import time
import urllib.request

DATASET_PAGE = (
    "https://www.data.gouv.fr/datasets/bases-statistiques-communale-departementale-et-regionale"
    "-de-la-delinquance-enregistree-par-la-police-et-la-gendarmerie-nationales"
)
BASE_URL = (
    "https://static.data.gouv.fr/resources/bases-statistiques-communale-departementale-et"
    "-regionale-de-la-delinquance-enregistree-par-la-police-et-la-gendarmerie-nationales"
)
FILES = [
    {
        "file": "delinquance_departements.csv",
        "resource_id": "2b27a675-e3bf-41ef-a852-5fb9ab483967",
        "url": f"{BASE_URL}/20260709-120038/donnee-dep-data.gouv-2025-geographie2026-produit-le2026-06-25.csv",
        "sha256": "05fd70cbfe72f694826a8431630aa798071ab1f653b61fafbfc90a816b0122b1",
    },
    {
        "file": "delinquance_regions.csv",
        "resource_id": "75753852-aca0-4c53-bfd4-a29513358d2f",
        "url": f"{BASE_URL}/20260709-120055/donnee-reg-data.gouv-2025-geographie2026-produit-le2026-06-25.csv",
        "sha256": "c4eb0da46ca1e1a955ea8a8bcd1fb03e7ad956fdb0105508f58106db48150328",
    },
]


def count_rows(content):
    """Number of records, without the header."""
    reader = csv.reader(io.StringIO(content.decode("utf-8-sig")), delimiter=";")
    return sum(1 for _ in reader) - 1


def download(url, retries=5):
    for attempt in range(1, retries + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "delinquance-france"})
            with urllib.request.urlopen(request, timeout=120) as response:
                return response.read()
        except OSError as error:
            if attempt == retries:
                raise
            print(f"attempt {attempt} failed ({error}), retrying")
            time.sleep(5 * attempt)


def main():
    parser = argparse.ArgumentParser(
        prog="dataset-download", description="Download the raw SSMSI datasets"
    )
    parser.add_argument(
        "-o", "--output-dir", help="Output directory.", default="data/raw", type=pathlib.Path
    )
    args = parser.parse_args()

    args.output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {
        "source": "SSMSI - Ministere de l'Interieur",
        "page": DATASET_PAGE,
        "license": "Licence Ouverte / Open Licence 2.0",
        "downloaded_at": datetime.datetime.now(datetime.UTC).isoformat(timespec="seconds"),
        "files": [],
    }
    for entry in FILES:
        content = download(entry["url"])
        target = args.output_dir / entry["file"]
        target.write_bytes(content)
        checksum = hashlib.sha256(content).hexdigest()
        if entry["sha256"] and checksum != entry["sha256"]:
            print(f"WARNING: {target.name} differs from the snapshot used in the project")
        manifest["files"].append(
            {
                "file": target.name,
                "resource_id": entry["resource_id"],
                "url": entry["url"],
                "bytes": len(content),
                "rows": count_rows(content),
                "sha256": checksum,
            }
        )
        print(f"{target} {len(content)} bytes {checksum}")
    total = sum(f["bytes"] for f in manifest["files"])
    manifest["total_bytes"] = total
    (args.output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"total {total} bytes ({total / 1_000_000:.2f} MB)")
    # 1 Mo and 5 Mo are checked in both conventions: 1 MiB minimum and 5 MB maximum
    if not 1_048_576 <= total <= 5_000_000:
        print("WARNING: the raw data is outside the 1 Mo - 5 Mo range required by the project")


if __name__ == "__main__":
    main()
