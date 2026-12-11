"""Alternative measured and rejected: the same aggregation with PySpark.

Spark runs in local mode inside the vscode-pyspark service, on the raw CSV
downloaded by dataset-download. The start of the session and the query are timed
separately and compared with DuckDB (benchmark.py).
Usage, with the Python of the image which provides PySpark:
  /opt/python/bin/python src/delinquance/benchmark_spark.py [--runs 5]
"""

import argparse
import statistics
import time

QUERY = """
SELECT Code_departement AS code, annee,
  1000.0 * sum(CAST(nombre AS BIGINT)) / first(CAST(insee_pop AS BIGINT)) AS taux
FROM raw
WHERE indicateur IN ('Violences physiques intrafamiliales',
  'Violences physiques hors cadre familial', 'Violences sexuelles')
GROUP BY Code_departement, annee
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--csv", default="data/raw/delinquance_departements.csv")
    parser.add_argument("--runs", default=5, type=int)
    args = parser.parse_args()

    start = time.perf_counter()
    from pyspark.sql import SparkSession

    spark = (
        SparkSession.builder.master("local[*]")
        .appName("delinquance-benchmark")
        .config("spark.ui.enabled", "false")
        .getOrCreate()
    )
    session_seconds = time.perf_counter() - start

    durations, rows = [], 0
    for _ in range(args.runs):
        start = time.perf_counter()
        frame = spark.read.option("header", True).option("sep", ";").option(
            "encoding", "UTF-8"
        ).csv(args.csv)
        frame = frame.withColumnRenamed(frame.columns[0], "Code_departement")
        frame.createOrReplaceTempView("raw")
        rows = len(spark.sql(QUERY).collect())
        durations.append(time.perf_counter() - start)
    spark.stop()

    print(f"spark {spark.version if hasattr(spark, 'version') else ''} local[*]")
    print(f"  session start          {session_seconds * 1000:8.1f} ms")
    print(
        f"  aggregation (raw CSV)  {statistics.median(durations) * 1000:8.1f} ms "
        f"({min(durations) * 1000:.1f} ms)  {rows:>6} rows"
    )


if __name__ == "__main__":
    main()
