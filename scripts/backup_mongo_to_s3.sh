#!/usr/bin/env bash
set -euo pipefail

# Automated MongoDB backup from Kubernetes pod -> compressed archive -> AWS S3
# Relies on EC2 IAM Instance Profile (no hardcoded AWS credentials).

NAMESPACE="${K8S_NAMESPACE:-chat-app}"
DEPLOYMENT="${MONGO_DEPLOYMENT:-deployment/mongodb-deployment}"
SECRET_NAME="${K8S_SECRET:-chatapp-secrets}"
S3_BUCKET="${S3_BUCKET:-abdulkhadar-chatapp-backups-2026}"
S3_PREFIX="${S3_PREFIX:-mongodb}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="/tmp/chatapp-mongo-${TIMESTAMP}.archive.gz"

export KUBECONFIG="${KUBECONFIG:-$HOME/.kube/config}"

cleanup() {
  rm -f "${BACKUP_FILE}"
}
trap cleanup EXIT

for cmd in kubectl aws base64; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "ERROR: Required command '${cmd}' not found." >&2
    exit 1
  fi
done

echo "[1/4] Reading MongoDB credentials from Kubernetes Secret '${SECRET_NAME}'..."
MONGO_USER="$(kubectl get secret "${SECRET_NAME}" -n "${NAMESPACE}" -o jsonpath='{.data.mongo-username}' | base64 -d)"
MONGO_PASS="$(kubectl get secret "${SECRET_NAME}" -n "${NAMESPACE}" -o jsonpath='{.data.mongo-password}' | base64 -d)"

echo "[2/4] Dumping MongoDB from '${DEPLOYMENT}' in namespace '${NAMESPACE}'..."
kubectl exec -n "${NAMESPACE}" "${DEPLOYMENT}" -- \
  mongodump \
    --username "${MONGO_USER}" \
    --password "${MONGO_PASS}" \
    --authenticationDatabase admin \
    --archive \
    --gzip > "${BACKUP_FILE}"

FILE_SIZE="$(wc -c < "${BACKUP_FILE}")"
if [ "${FILE_SIZE}" -eq 0 ]; then
  echo "ERROR: Backup file is empty." >&2
  exit 1
fi

S3_URI="s3://${S3_BUCKET}/${S3_PREFIX}/chatapp-mongo-${TIMESTAMP}.archive.gz"
echo "[3/4] Uploading backup (${FILE_SIZE} bytes) to ${S3_URI}..."
aws s3 cp "${BACKUP_FILE}" "${S3_URI}" --only-show-errors

echo "[4/4] Verifying object in S3..."
aws s3 ls "${S3_URI}"
echo "Backup completed successfully: ${S3_URI}"
