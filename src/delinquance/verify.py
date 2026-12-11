"""Independent verification of the final dataset.

The violence rate of each department in 2016 and 2025 is computed again from the
raw departmental CSV with the Python standard library only (csv module, no SQL,
no dbt), then compared with the gold dataset written by dbt on S3.

Usage: uv run verify-gold [--raw data/raw] [--gold s3://<bucket>/delinquance/gold]
"""

import argparse
import csv
import os
import pathlib

import duckdb

VIOLENCE = {
    "Violences physiques intrafamiliales",
    "Violences physiques hors cadre familial",
    "Violences sexuelles",
}


def rates_from_raw(path):
    """{department: {year: rate per 1,000 inhabitants}} computed with the csv module."""
    counts, population = {}, {}
    with open(path, encoding="utf-8-sig", newline="") as handle:
        for row in csv.DictReader(handle, delimiter=";"):
            year = int(row["annee"])
            if year not in (2016, 2025) or row["indicateur"] not in VIOLENCE:
                continue
            key = (row["Code_departement"], year)
            counts[key] = counts.get(key, 0) + int(row["nombre"])
            population[key] = int(row["insee_pop"])
    rates = {}
    for (department, year), count in counts.items():
        rates.setdefault(department, {})[year] = 1000 * count / population[(department, year)]
    return rates


def main():
    bucket = os.environ.get("BUCKET") or os.environ.get("KUBERNETES_NAMESPACE", "")
    parser = argparse.ArgumentParser(prog="verify-gold", description=__doc__.splitlines()[0])
    parser.add_argument("--raw", default="data/raw", type=pathlib.Path)
    parser.add_argument("--gold", default=f"s3://{bucket}/delinquance/gold")
    args = parser.parse_args()

    rates = rates_from_raw(args.raw / "delinquance_departements.csv")
    # Mayotte is not ranked: its population is frozen on the 2017 census
    evolution = {
        department: r[2025] - r[2016] for department, r in rates.items() if department != "976"
    }
    python_ranking = sorted(evolution, key=evolution.get, reverse=True)

    gold = duckdb.sql(
        f"""
        SELECT code_departement, taux_violences_2016, taux_violences_2025,
          evolution_violences_points, rang_hausse_violences
        FROM read_parquet('{args.gold}/gold_departements_evolution.parquet')
        """
    ).fetchall()
    gold_by_department = {row[0]: row for row in gold}
    gold_ranking = [
        row[0] for row in sorted((r for r in gold if r[4] is not None), key=lambda r: r[4])
    ]

    max_difference = max(
        max(abs(rates[d][2016] - g[1]), abs(rates[d][2025] - g[2]))
        for d, g in gold_by_department.items()
    )
    print(f"departments: python={len(rates)} gold={len(gold)}")
    print(f"max absolute difference of the rates: {max_difference:.2e}")
    print(f"same ranking of the {len(gold_ranking)} departments: {python_ranking == gold_ranking}")
    print("top 10 python:", " ".join(python_ranking[:10]))
    print("top 10 gold:  ", " ".join(gold_ranking[:10]))
    ok = len(rates) == len(gold) and max_difference < 1e-9 and python_ranking == gold_ranking
    print("VERIFICATION OK" if ok else "VERIFICATION FAILED")
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()
