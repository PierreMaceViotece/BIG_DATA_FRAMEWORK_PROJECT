-- Independent verification: the departments summed by region compared with the
-- regional base published separately by the SSMSI, per indicator.
-- Drug offences count each offender once per territory: they are not expected to add up.
{{ config(location=data_location('gold')) }}

with departements as (
  select code_region, annee, indicateur, sum(nombre_publie) as somme_departements
  from (
    select *, coalesce(nombre, 0) as nombre_publie from {{ ref('stg_departements') }}
  )
  group by all
)

select
  r.indicateur,
  r.indicateur like '%stupéfiants%' as ecart_attendu,
  count(*) as couples_region_annee,
  count(*) filter (where d.somme_departements = r.nombre) as egaux,
  max(abs(d.somme_departements - r.nombre)) as ecart_max
from {{ ref('stg_regions') }} as r
join departements as d using (code_region, annee, indicateur)
group by all
order by egaux, r.indicateur
