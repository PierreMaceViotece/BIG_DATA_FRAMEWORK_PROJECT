{#
  Root of the data of the project: s3://<bucket>/delinquance by default, the
  bucket is read from the BUCKET environment variable. DATA_ROOT overrides it,
  for example with a local directory to test the models without S3.
#}
{% macro data_root() -%}
  {{ env_var('DATA_ROOT', 's3://' ~ env_var('BUCKET', 'missing-bucket') ~ '/delinquance') }}
{%- endmacro %}

{% macro data_location(layer) -%}
  {{ data_root() }}/{{ layer }}/{{ this.identifier }}.parquet
{%- endmacro %}
