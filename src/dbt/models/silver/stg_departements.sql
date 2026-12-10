-- Typed and cleaned departmental base, one row per department, year and indicator.
-- Quality rules, see the README and the report:
--   * decimal comma of the published rate replaced by a dot (all rows)
--   * structural zeros of 'Usage de stupéfiants (AFD)' before 2020, when the fixed fine
--     did not exist yet: count and rate set to NULL (not applicable) instead of 0
--   * Mayotte (976): population frozen on the 2017 census, flagged as unreliable rate
--   * census lag: reference year of the population and of the dwellings kept and flagged
{{ config(location=data_location('silver')) }}

with source as (
  select * from {{ source('bronze', 'delinquance_departements') }}
),

typed as (
  select
    Code_departement as code_departement,
    Code_region as code_region,
    annee::integer as annee,
    indicateur,
    unite_de_compte,
    nombre::bigint as nombre_publie,
    replace(taux_pour_mille, ',', '.')::double as taux_pour_mille_publie,
    insee_pop::bigint as population,
    insee_pop_millesime::integer as population_millesime,
    insee_log::bigint as logements,
    insee_log_millesime::integer as logements_millesime
  from source
)

select
  code_departement,
  code_region,
  annee,
  indicateur,
  unite_de_compte,
  indicateur = 'Usage de stupéfiants (AFD)' and annee < 2020 as non_applicable,
  case when not (indicateur = 'Usage de stupéfiants (AFD)' and annee < 2020)
    then nombre_publie end as nombre,
  case when not (indicateur = 'Usage de stupéfiants (AFD)' and annee < 2020)
    then taux_pour_mille_publie end as taux_pour_mille,
  case when indicateur = 'Cambriolages de logement' then 'logements' else 'habitants' end as base_du_taux,
  population,
  population_millesime,
  logements,
  logements_millesime,
  code_departement = '976' as population_figee,
  population_millesime <> annee or logements_millesime <> annee as recensement_decale
from typed
