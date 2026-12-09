# Recorded crime in French departments, 2016-2025

## Authors

- MACE VIOT Pierre
- SCHUTTIG Louis

## Prerequisites

- An Onyxia account with a `vscode-pyspark` service (it provides `uv`, the AWS CLI, `kubectl` and the DuckDB CLI)
- The S3 profile of Onyxia configured in the service (Data Storage tab, S3 profile details)
- Network access to `static.data.gouv.fr`

## Dataset

- Name: Bases statistiques communale, départementale et régionale de la délinquance enregistrée par la police et la
  gendarmerie nationales, SSMSI (Ministère de l'Intérieur), edition of July 2026. Files used: departmental base (DEP)
  and regional base (REG).
- URL: <https://www.data.gouv.fr/datasets/bases-statistiques-communale-departementale-et-regionale-de-la-delinquance-enregistree-par-la-police-et-la-gendarmerie-nationales>
- License: Licence Ouverte / Open Licence 2.0 (Etalab)
- Download date: 2026-12-09
- Size: 2,347,394 bytes (2.35 MB) in total
  - `delinquance_departements.csv`: 2,001,231 bytes, 18,180 rows (101 departments x 18 indicators x 10 years)
  - `delinquance_regions.csv`: 346,163 bytes, 3,240 rows (18 regions x 18 indicators x 10 years)

## Problem statement

Between 2016 and 2025, in which French departments did the rate of recorded violence per 1,000 inhabitants (physical
violence within and outside the family, sexual violence) increase the most, and is the increase widespread or
concentrated in a few territories? The evolution is compared with property crime (burglaries, vehicle thefts).
Results are verified independently by aggregating departments by region and comparing them with the regional base
published by the SSMSI.

## S3 paths

Bucket: `user-<onyxia-id>`, the personal bucket of Onyxia, equal to `$KUBERNETES_NAMESPACE`.

- Raw data: `s3://user-<onyxia-id>/delinquance/bronze/`
- Processed data: `s3://user-<onyxia-id>/delinquance/silver/` and `s3://user-<onyxia-id>/delinquance/gold/`

## Reproduction

1. Clone the repository in the `vscode-pyspark` service and install the project:

   ```bash
   cd /home/onyxia/work
   git clone https://github.com/PierreMaceViotece/BIG_DATA_FRAMEWORK_PROJECT.git
   cd BIG_DATA_FRAMEWORK_PROJECT
   uv sync
   ```

2. Download the raw files. The script checks their SHA-256 against the snapshot of the project and writes
   `data/raw/manifest.json` (date, URL, size, rows, checksum). It can be run again at any time, the files are
   overwritten:

   ```bash
   uv run dataset-download
   ```

3. Profile the raw data and run the independent verification with DuckDB:

   ```bash
   echo "SET VARIABLE raw = 'data/raw';" > init.sql
   duckdb -init init.sql -c ".read src/sql/bronze_profile.sql"
   duckdb -init init.sql -c ".read src/sql/check_dep_vs_reg.sql"
   ```
