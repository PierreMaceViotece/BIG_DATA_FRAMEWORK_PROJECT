"""Measurements used to justify the technical choices of the project.

1. Storage: size of the raw CSV (bronze) and of the Parquet files (silver) on S3.
2. Query time with DuckDB of the same aggregation (violence rate per department and
   year) on the bronze CSV and on the silver Parquet, read from S3.
3. Same aggregation on the silver data replicated 100 times (dataset 100x larger).

Each query runs in a new DuckDB connection, the median of several runs is reported.
Usage: uv run benchmark [--runs 5]
"""

import argparse
import os
import statistics
import time

import duckdb

AGGREGATION = """
SELECT code, annee, 1000.0 * sum(n) / any_value(pop) AS taux
FROM ({source})
WHERE ind IN ('Violences physiques intrafamiliales', 'Violences physiques hors cadre familial',
  'Violences sexuelles')
GROUP BY ALL
"""


def sources(root):
    csv = (
        "SELECT Code_departement AS code, annee::INTEGER AS annee, indicateur AS ind, "
        "nombre::BIGINT AS n, insee_pop::BIGINT AS pop "
        f"FROM read_csv('{root}/bronze/delinquance_departements.csv', delim = ';', "
        "header = true, all_varchar = true)"
    )
    parquet = (
        "SELECT code_departement AS code, annee, indicateur AS ind, nombre AS n, "
        f"population AS pop FROM read_parquet('{root}/silver/stg_departements.parquet')"
    )
    parquet_x100 = (
        "SELECT code_departement || '-' || i AS code, annee, indicateur AS ind, nombre AS n, "
        f"population AS pop FROM read_parquet('{root}/silver/stg_departements.parquet'), "
        "range(100) AS copies(i)"
    )
    return {
        "bronze CSV (S3)": csv,
        "silver Parquet (S3)": parquet,
        "silver Parquet x100": parquet_x100,
    }


def timed(query, runs):
    durations, rows = [], 0
    for _ in range(runs):
        connection = duckdb.connect()
        start = time.perf_counter()
        rows = len(connection.sql(query).fetchall())
        durations.append(time.perf_counter() - start)
        connection.close()
    return statistics.median(durations), min(durations), rows


def main():
    bucket = os.environ.get("BUCKET") or os.environ.get("KUBERNETES_NAMESPACE", "")
    parser = argparse.ArgumentParser(prog="benchmark", description=__doc__.splitlines()[0])
    parser.add_argument("--root", default=f"s3://{bucket}/delinquance")
    parser.add_argument("--runs", default=5, type=int)
    args = parser.parse_args()

    sizes = duckdb.sql(
        f"""
        SELECT 'bronze CSV' AS layer, sum(size) AS bytes
        FROM read_blob('{args.root}/bronze/delinquance_departements.csv')
        UNION ALL
        SELECT 'silver Parquet', sum(size)
        FROM read_blob('{args.root}/silver/stg_departements.parquet')
        """
    ).fetchall()
    print("departmental data, size on S3")
    for layer, size in sizes:
        print(f"  {layer:<16} {size:>10,} bytes")
    print(f"  ratio CSV / Parquet: {sizes[0][1] / sizes[1][1]:.1f}")

    print(f"aggregation, median of {args.runs} runs (min)")
    for name, source in sources(args.root).items():
        median, best, rows = timed(AGGREGATION.format(source=source), args.runs)
        print(f"  {name:<22} {median * 1000:8.1f} ms ({best * 1000:.1f} ms)  {rows:>6} rows")


if __name__ == "__main__":
    main()
