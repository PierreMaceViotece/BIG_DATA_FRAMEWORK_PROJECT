-- Is the increase of violence widespread or concentrated? One row of indicators
-- computed on the 100 ranked departments (Mayotte excluded, frozen population).
{{ config(location=data_location('gold')) }}

with d as (
  select
    *,
    violences_2025 - violences_2016 as hausse_faits
  from {{ ref('gold_departements_evolution') }}
  where not population_figee
),

top10 as (
  select code_departement
  from d
  order by hausse_faits desc
  limit 10
)

select
  count(*) as departements,
  count(*) filter (where evolution_violences_points > 0) as departements_en_hausse,
  round(100.0 * count(*) filter (where evolution_violences_points > 0) / count(*), 1) as part_en_hausse_pct,
  round(min(evolution_violences_pct), 1) as evolution_min_pct,
  round(quantile_cont(evolution_violences_pct, 0.25), 1) as evolution_q1_pct,
  round(median(evolution_violences_pct), 1) as evolution_mediane_pct,
  round(quantile_cont(evolution_violences_pct, 0.75), 1) as evolution_q3_pct,
  round(max(evolution_violences_pct), 1) as evolution_max_pct,
  round(stddev_samp(evolution_violences_pct) / avg(evolution_violences_pct), 2) as coefficient_variation,
  sum(hausse_faits) as hausse_totale_faits,
  sum(hausse_faits) filter (where code_departement in (select code_departement from top10)) as hausse_top10_faits,
  round(100.0 * sum(hausse_faits) filter (where code_departement in (select code_departement from top10))
    / sum(hausse_faits), 1) as part_hausse_top10_pct,
  round(100.0 * sum(population_2025) filter (where code_departement in (select code_departement from top10))
    / sum(population_2025), 1) as part_population_top10_pct,
  round(median(evolution_cambriolages_pct), 1) as evolution_mediane_cambriolages_pct,
  count(*) filter (where evolution_cambriolages_pct > 0) as departements_cambriolages_en_hausse,
  round(median(evolution_vols_vehicules_pct), 1) as evolution_mediane_vols_vehicules_pct,
  count(*) filter (where evolution_vols_vehicules_pct > 0) as departements_vols_vehicules_en_hausse
from d
