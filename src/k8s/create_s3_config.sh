#!/usr/bin/env bash
# Create the ConfigMap and the Secret used by the Kubernetes Jobs of the project.
# The S3 credentials of Onyxia are temporary: run this script again before a Job
# if they were renewed. The credentials are never printed.
# Usage: bash src/k8s/create_s3_config.sh
set -euo pipefail

BUCKET="${BUCKET:-$KUBERNETES_NAMESPACE}"
S3_ENDPOINT_URL=$(aws configure get endpoint_url --profile default || echo "https://$AWS_S3_ENDPOINT")
REGION=$(aws configure get region --profile default || echo "us-east-1")

kubectl delete configmap delinquance-s3-config --ignore-not-found
kubectl create configmap delinquance-s3-config \
  --from-literal=AWS_ENDPOINT_URL="$S3_ENDPOINT_URL" \
  --from-literal=AWS_DEFAULT_REGION="$REGION" \
  --from-literal=BUCKET="$BUCKET"

umask 077
ENV_FILE=$(mktemp)
trap 'rm -f "$ENV_FILE"' EXIT
aws configure export-credentials --profile default --format env-no-export \
  | grep -E '^AWS_(ACCESS_KEY_ID|SECRET_ACCESS_KEY|SESSION_TOKEN)=' > "$ENV_FILE"
kubectl delete secret delinquance-s3-credentials --ignore-not-found
kubectl create secret generic delinquance-s3-credentials --from-env-file="$ENV_FILE"

kubectl get configmap delinquance-s3-config
kubectl get secret delinquance-s3-credentials
