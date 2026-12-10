-- Answer to the research question, one row per department: rate of recorded violence
-- per 1,000 inhabitants in 2016 and 2025 (physical violence within and outside the
-- family, sexual violence), its evolution, and the evolution of property crime.
-- Mayotte (976) is kept but not ranked: its population is frozen on the 2017 census.
{{ config(location=data_location('gold')) }}

with silver as (
  select * from {{ ref('stg_departements') }}
  where annee in (2016, 2025)
),

per_year as (
  select
    code_departement,
    code_region,
    annee,
    any_value(population_figee) as population_figee,
    any_value(population) as population,
    sum(nombre) filter (where indicateur in (
      'Violences physiques intrafamiliales',
      'Violences physiques hors cadre familial',
      'Violences sexuelles')) as violences,
    sum(nombre) filter (where indicateur = 'Violences physiques intrafamiliales') as v_intrafamiliales,
    sum(nombre) filter (where indicateur = 'Violences physiques hors cadre familial') as v_hors_famille,
    sum(nombre) filter (where indicateur = 'Violences sexuelles') as v_sexuelles,
    sum(nombre) filter (where indicateur = 'Cambriolages de logement') as cambriolages,
    any_value(logements) as logements,
    sum(nombre) filter (where indicateur = 'Vols de véhicule') as vols_vehicules
  from silver
  group by all
),

wide as (
  select
    code_departement,
    code_region,
    bool_or(population_figee) as population_figee,
    max(population) filter (where annee = 2025) as population_2025,
    max(violences) filter (where annee = 2016) as violences_2016,
    max(violences) filter (where annee = 2025) as violences_2025,
    max(1000.0 * violences / population) filter (where annee = 2016) as taux_violences_2016,
    max(1000.0 * violences / population) filter (where annee = 2025) as taux_violences_2025,
    max(1000.0 * v_intrafamiliales / population) filter (where annee = 2016) as taux_intrafamiliales_2016,
    max(1000.0 * v_intrafamiliales / population) filter (where annee = 2025) as taux_intrafamiliales_2025,
    max(1000.0 * v_hors_famille / population) filter (where annee = 2016) as taux_hors_famille_2016,
    max(1000.0 * v_hors_famille / population) filter (where annee = 2025) as taux_hors_famille_2025,
    max(1000.0 * v_sexuelles / population) filter (where annee = 2016) as taux_sexuelles_2016,
    max(1000.0 * v_sexuelles / population) filter (where annee = 2025) as taux_sexuelles_2025,
    max(1000.0 * cambriolages / logements) filter (where annee = 2016) as taux_cambriolages_2016,
    max(1000.0 * cambriolages / logements) filter (where annee = 2025) as taux_cambriolages_2025,
    max(1000.0 * vols_vehicules / population) filter (where annee = 2016) as taux_vols_vehicules_2016,
    max(1000.0 * vols_vehicules / population) filter (where annee = 2025) as taux_vols_vehicules_2025
  from per_year
  group by all
),

evolution as (
  select
    *,
    taux_violences_2025 - taux_violences_2016 as evolution_violences_points,
    100.0 * (taux_violences_2025 / taux_violences_2016 - 1) as evolution_violences_pct,
    100.0 * (taux_intrafamiliales_2025 / taux_intrafamiliales_2016 - 1) as evolution_intrafamiliales_pct,
    100.0 * (taux_hors_famille_2025 / taux_hors_famille_2016 - 1) as evolution_hors_famille_pct,
    100.0 * (taux_sexuelles_2025 / taux_sexuelles_2016 - 1) as evolution_sexuelles_pct,
    100.0 * (taux_cambriolages_2025 / taux_cambriolages_2016 - 1) as evolution_cambriolages_pct,
    100.0 * (taux_vols_vehicules_2025 / taux_vols_vehicules_2016 - 1) as evolution_vols_vehicules_pct
  from wide
)

select
  case when not population_figee then
    rank() over (partition by population_figee order by evolution_violences_points desc)
  end as rang_hausse_violences,
  *
from evolution
order by rang_hausse_violences nulls last, code_departement
