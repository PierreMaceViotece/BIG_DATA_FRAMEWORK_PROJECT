-- Typed regional base published by the SSMSI, used for the independent verification.
{{ config(location=data_location('silver')) }}

select
  Code_region as code_region,
  annee::integer as annee,
  indicateur,
  unite_de_compte,
  nombre::bigint as nombre,
  replace(taux_pour_mille, ',', '.')::double as taux_pour_mille,
  insee_pop::bigint as population,
  insee_log::bigint as logements
from {{ source('bronze', 'delinquance_regions') }}
