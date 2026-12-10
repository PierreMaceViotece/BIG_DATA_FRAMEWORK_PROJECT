-- Fails if a non drug indicator differs between the sum of the departments and the
-- regional base published by the SSMSI.
select *
from {{ ref('gold_verification_regions') }}
where not ecart_attendu and egaux <> couples_region_annee
