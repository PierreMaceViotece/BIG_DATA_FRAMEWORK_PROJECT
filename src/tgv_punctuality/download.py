"""Download the raw SNCF datasets used by the project (bronze layer).

The files are written exactly as served by the SNCF open data portal, without
any transformation. A manifest records the download date, the source URL, the
size and the SHA-256 checksum of every file so that the snapshot stored on S3
can be verified later.
"""

import argparse
import csv
import datetime
import hashlib
import io
import json
import pathlib
import urllib.parse
import urllib.request

API = "https://ressources.data.sncf.com/api/explore/v2.1/catalog/datasets"

DATASETS = {
    "regularite_tgv": {
        "id": "regularite-mensuelle-tgv-aqst",
        "title": "Regularite mensuelle TGV par liaisons",
        "page": "https://ressources.data.sncf.com/explore/dataset/regularite-mensuelle-tgv-aqst/",
        "license": "ODbL 1.0",
    },
}


def export_url(dataset_id, date_from, date_to):
    """CSV export URL of a dataset, optionally restricted to a period (YYYY-MM)."""
    params = {"delimiter": ";"}
    clauses = []
    if date_from:
        clauses.append(f'date >= date"{date_from}-01"')
    if date_to:
        clauses.append(f'date <= date"{date_to}-01"')
    if clauses:
        params["where"] = " AND ".join(clauses)
    return f"{API}/{dataset_id}/exports/csv?{urllib.parse.urlencode(params)}"


def count_rows(content):
    """Number of records, quoted fields may contain line breaks."""
    reader = csv.reader(io.StringIO(content.decode("utf-8-sig")), delimiter=";")
    return sum(1 for _ in reader) - 1


def download(url, target):
    request = urllib.request.Request(url, headers={"User-Agent": "tgv-punctuality"})
    with urllib.request.urlopen(request, timeout=120) as response:
        content = response.read()
    target.write_bytes(content)
    return content


def main():
    parser = argparse.ArgumentParser(
        prog="dataset-download", description="Download the raw SNCF datasets"
    )
    parser.add_argument(
        "-o", "--output-dir", help="Output directory.", default="data/raw", type=pathlib.Path
    )
    parser.add_argument("--date-from", help="First month (YYYY-MM).", default="2018-01")
    parser.add_argument("--date-to", help="Last month (YYYY-MM).", default="2025-12")
    args = parser.parse_args()

    args.output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {
        "downloaded_at": datetime.datetime.now(datetime.UTC).isoformat(timespec="seconds"),
        "files": [],
    }
    for name, dataset in DATASETS.items():
        url = export_url(dataset["id"], args.date_from, args.date_to)
        target = args.output_dir / f"{name}.csv"
        content = download(url, target)
        manifest["files"].append(
            {
                "file": target.name,
                "dataset_id": dataset["id"],
                "title": dataset["title"],
                "page": dataset["page"],
                "license": dataset["license"],
                "url": url,
                "bytes": len(content),
                "rows": count_rows(content),
                "sha256": hashlib.sha256(content).hexdigest(),
            }
        )
        print(f"{target} {len(content)} bytes")
    total = sum(f["bytes"] for f in manifest["files"])
    manifest["total_bytes"] = total
    (args.output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"total {total} bytes ({total / 1_000_000:.2f} MB)")
    # 1 Mo and 5 Mo are checked in both conventions: 1 MiB minimum and 5 MB maximum
    if not 1_048_576 <= total <= 5_000_000:
        print("WARNING: the raw data is outside the 1 Mo - 5 Mo range required by the project")


if __name__ == "__main__":
    main()
