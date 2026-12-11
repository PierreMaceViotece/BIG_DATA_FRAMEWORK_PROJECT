# Recorded crime in French departments, 2016-2025

## Authors

- MACE VIOT Pierre
- SCHUTTIG Louis

## Prerequisites

- An Onyxia account with a `vscode-pyspark` service, Kubernetes role `admin` (default). The image provides `uv`, the
  AWS CLI, `kubectl`, the DuckDB CLI and PySpark.
- The `default` S3 profile configured in the service: Onyxia, Data Storage, settings of the `default` profile, AWS CLI
  script pasted in the terminal.
- Network access to `static.data.gouv.fr` from the service and from the pods of the namespace.

## Dataset

- Name: Bases statistiques communale, départementale et régionale de la délinquance enregistrée par la police et la
  gendarmerie nationales, SSMSI (Ministère de l'Intérieur), edition of July 2026 (data 2016-2025). Files used:
  departmental base (DEP) and regional base (REG).
- URL: <https://www.data.gouv.fr/datasets/bases-statistiques-communale-departementale-et-regionale-de-la-delinquance-enregistree-par-la-police-et-la-gendarmerie-nationales>
- License: Licence Ouverte / Open Licence 2.0 (Etalab)
- Download date: 2026-12-09
- Size: 2,347,394 bytes (2.35 MB): `delinquance_departements.csv` 2,001,231 bytes, 18,180 rows (101 departments x 18
  indicators x 10 years), `delinquance_regions.csv` 346,163 bytes, 3,240 rows (18 regions)

## Problem statement

Between 2016 and 2025, in which French departments did the rate of recorded violence per 1,000 inhabitants (physical
violence within and outside the family, sexual violence) increase the most, and is the increase widespread or
concentrated in a few territories? The evolution is compared with property crime (burglaries, vehicle thefts).

## S3 paths

Bucket `user-<onyxia-id>` = `$KUBERNETES_NAMESPACE` (ours: `user-l-schuttig-ece`), prefix `delinquance/`:

- Raw (bronze, CSV): `s3://user-<onyxia-id>/delinquance/bronze/`
- Processed (silver, Parquet): `s3://user-<onyxia-id>/delinquance/silver/` (`stg_departements`, `stg_regions`)
- Final (gold, Parquet): `s3://user-<onyxia-id>/delinquance/gold/`, final dataset `gold_departements_evolution.parquet`,
  plus `gold_concentration`, `gold_tendance_nationale` and `gold_verification_regions`

## Reproduction

Every step can be run again, the objects of S3 are overwritten. Screenshots of a run are in `evidence/`.

```bash
# 1. Install, in the vscode-pyspark service
cd /home/onyxia/work && git clone https://github.com/PierreMaceViotece/BIG_DATA_FRAMEWORK_PROJECT.git
cd BIG_DATA_FRAMEWORK_PROJECT && uv sync
export BUCKET="$KUBERNETES_NAMESPACE" AWS_PROFILE=default
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN   # variables of the service expire, use the profile
duckdb -c "DROP PERSISTENT SECRET IF EXISTS s3_onyxia_connection; CREATE PERSISTENT SECRET s3_onyxia_connection
  (TYPE s3, PROVIDER credential_chain, ENDPOINT 's3.seaweedfs.adm.adaltas.cloud', REGION 'us-east-1', URL_STYLE 'path');"

# 2. Bronze: a Kubernetes Job downloads the raw files, checks their SHA-256 and uploads them to S3
bash src/k8s/create_s3_config.sh                 # ConfigMap + Secret, run it again when the credentials are renewed
kubectl delete job ingest-bronze --ignore-not-found
kubectl apply -f k8s/job-ingest-bronze.yaml
kubectl wait --for=condition=complete job/ingest-bronze --timeout=300s && kubectl logs job/ingest-bronze

# 3. Data quality profile and departments vs regions check, on the bronze files of S3
echo "SET VARIABLE raw = 's3://$BUCKET/delinquance/bronze';" > init.sql
duckdb -init init.sql -c ".read src/sql/bronze_profile.sql"
duckdb -init init.sql -c ".read src/sql/check_dep_vs_reg.sql"

# 4. Silver and gold with dbt-duckdb: Parquet files on S3 and 11 data tests
(cd src/dbt && uv run dbt build)
echo "SET VARIABLE gold = 's3://$BUCKET/delinquance/gold';" >> init.sql
duckdb -init init.sql -c ".read src/sql/gold_results.sql"   # ranking, concentration, national trend

# 5. Independent verification: the Python csv module on the raw files vs the gold dataset
uv run dataset-download && uv run verify-gold

# 6. Measurements: CSV vs Parquet, DuckDB vs PySpark, dataset 100 times larger
uv run benchmark
/opt/python/bin/python src/delinquance/benchmark_spark.py
```

Without S3, the models run on local files: copy the raw CSV to `<dir>/bronze/` and set `DATA_ROOT=<dir>` before
`dbt build`.
