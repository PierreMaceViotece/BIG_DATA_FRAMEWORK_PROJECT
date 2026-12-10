-- National rates per year (sum of the 101 departments), violence vs property crime.
{{ config(location=data_location('gold')) }}

with per_dep as (
  select
    annee,
    code_departement,
    any_value(population) as population,
    any_value(logements) as logements,
    sum(nombre) filter (where indicateur in (
      'Violences physiques intrafamiliales',
      'Violences physiques hors cadre familial',
      'Violences sexuelles')) as violences,
    sum(nombre) filter (where indicateur = 'Cambriolages de logement') as cambriolages,
    sum(nombre) filter (where indicateur = 'Vols de véhicule') as vols_vehicules
  from {{ ref('stg_departements') }}
  group by all
)

select
  annee,
  sum(violences) as violences,
  sum(cambriolages) as cambriolages,
  sum(vols_vehicules) as vols_vehicules,
  round(1000.0 * sum(violences) / sum(population), 3) as taux_violences,
  round(1000.0 * sum(cambriolages) / sum(logements), 3) as taux_cambriolages,
  round(1000.0 * sum(vols_vehicules) / sum(population), 3) as taux_vols_vehicules
from per_dep
group by annee
order by annee
