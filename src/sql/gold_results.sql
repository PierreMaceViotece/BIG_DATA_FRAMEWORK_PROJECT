-- Answer to the problem statement, read from the gold layer (results of the report, evidence 06).
-- Usage: duckdb -init init.sql -c ".read src/sql/gold_results.sql"
-- init.sql sets the location of the gold Parquet files, locally or on S3:
--   SET VARIABLE gold = 'data/lake/gold';
--   SET VARIABLE gold = 's3://<bucket>/delinquance/gold';

-- Top 10 departments by increase of the violence rate (points per 1,000 inhabitants)
SELECT rang_hausse_violences AS rang,
  code_departement AS dep,
  round(taux_violences_2016, 2) AS taux_2016,
  round(taux_violences_2025, 2) AS taux_2025,
  round(evolution_violences_points, 2) AS evol_points,
  round(evolution_violences_pct, 1) AS evol_pct,
  round(evolution_cambriolages_pct, 1) AS cambr_pct
FROM read_parquet(getvariable('gold') || '/gold_departements_evolution.parquet')
WHERE rang_hausse_violences <= 10
ORDER BY rang;

-- Widespread or concentrated: one row of indicators on the 100 ranked departments
SELECT departements,
  departements_en_hausse,
  evolution_min_pct,
  evolution_q1_pct,
  evolution_mediane_pct,
  evolution_q3_pct,
  evolution_max_pct,
  coefficient_variation,
  part_hausse_top10_pct,
  part_population_top10_pct,
  evolution_mediane_cambriolages_pct,
  departements_cambriolages_en_hausse,
  evolution_mediane_vols_vehicules_pct,
  departements_vols_vehicules_en_hausse
FROM read_parquet(getvariable('gold') || '/gold_concentration.parquet');

-- National rates per year, violence vs property crime
SELECT annee, taux_violences, taux_cambriolages, taux_vols_vehicules
FROM read_parquet(getvariable('gold') || '/gold_tendance_nationale.parquet')
ORDER BY annee;
