-- Independent verification: the sum of the departments of a region must equal
-- the figure published in the regional file of the SSMSI.
-- Drug offences count each offender once per territory, so departments are not
-- expected to add up for them (SSMSI documentation, July 2026).
-- Usage: duckdb -init init.sql -c ".read src/sql/check_dep_vs_reg.sql"

WITH departments AS (
  SELECT Code_region, annee, indicateur, sum(nombre::BIGINT) AS sum_departments
  FROM read_csv(getvariable('raw') || '/delinquance_departements.csv',
    delim = ';', header = true, all_varchar = true)
  GROUP BY ALL
),
regions AS (
  SELECT Code_region, annee, indicateur, nombre::BIGINT AS published
  FROM read_csv(getvariable('raw') || '/delinquance_regions.csv',
    delim = ';', header = true, all_varchar = true)
)
SELECT indicateur,
  count(*) AS region_years,
  count(*) FILTER (sum_departments = published) AS equal,
  max(abs(sum_departments - published)) AS max_difference
FROM regions
JOIN departments USING (Code_region, annee, indicateur)
GROUP BY ALL
ORDER BY equal, indicateur;
