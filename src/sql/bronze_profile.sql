-- Profile of the raw departmental file (bronze layer).
-- Usage: duckdb -init init.sql -c ".read src/sql/bronze_profile.sql"
-- init.sql sets the location of the raw files, locally or on S3:
--   SET VARIABLE raw = 'data/raw';
--   SET VARIABLE raw = 's3://<bucket>/delinquance/bronze';

CREATE OR REPLACE TEMP TABLE bronze_dep AS
FROM read_csv(getvariable('raw') || '/delinquance_departements.csv',
  delim = ';', header = true, all_varchar = true);

-- Volume and coverage: 18 indicators x 101 departments x 10 years
SELECT count(*) AS rows_count,
  count(DISTINCT Code_departement) AS departments,
  count(DISTINCT indicateur) AS indicators,
  min(annee) AS first_year,
  max(annee) AS last_year
FROM bronze_dep;

-- Duplicated keys (department, year, indicator)
SELECT count(*) AS duplicated_keys
FROM (
  SELECT Code_departement, annee, indicateur
  FROM bronze_dep
  GROUP BY ALL
  HAVING count(*) > 1
);

-- Missing values and French decimal separator in the rate column
SELECT
  count(*) FILTER (nombre IS NULL OR nombre = '') AS missing_count,
  count(*) FILTER (taux_pour_mille IS NULL OR taux_pour_mille = '') AS missing_rate,
  count(*) FILTER (taux_pour_mille LIKE '%,%') AS rate_with_decimal_comma
FROM bronze_dep;

-- Population reference year different from the year of the facts
SELECT annee, insee_pop_millesime, insee_log_millesime, count(*) AS rows_count
FROM bronze_dep
WHERE annee <> insee_pop_millesime OR annee <> insee_log_millesime
GROUP BY ALL
ORDER BY annee, insee_pop_millesime;

-- Departments whose population is frozen on an old census
SELECT Code_departement, min(insee_pop_millesime) AS census, count(*) AS rows_count
FROM bronze_dep
WHERE insee_pop_millesime = '2017' AND annee <> '2017'
GROUP BY ALL;

-- Zero counts per indicator, structural zeros before the AFD fines existed
SELECT indicateur, count(*) AS zero_rows,
  count(*) FILTER (annee < '2020') AS zero_rows_before_2020
FROM bronze_dep
WHERE nombre::BIGINT = 0
GROUP BY ALL
ORDER BY zero_rows DESC;

-- Published rate consistent with count / population (dwellings for burglaries)
SELECT count(*) AS inconsistent_rates
FROM bronze_dep
WHERE abs(
  replace(taux_pour_mille, ',', '.')::DOUBLE
  - 1000.0 * nombre::BIGINT / CASE
      WHEN indicateur = 'Cambriolages de logement' THEN insee_log::BIGINT
      ELSE insee_pop::BIGINT
    END
) > 1e-4;
