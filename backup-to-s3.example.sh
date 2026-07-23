#!/bin/bash
# ============================================================
# Nightly PostgreSQL backup: pg_dump -> AES-encrypted zip -> S3.
# Uses the EC2 instance's IAM Role — no credentials stored on disk.
# Schedule via cron, e.g.: 0 3 * * * /path/to/backup-to-s3.sh
# ============================================================
set -e

SECRET_ID="<YOUR_SECRET_NAME>"
REGION="<YOUR_AWS_REGION>"
RDSHOST="<YOUR_RDS_ENDPOINT>"
DB_NAME="vaultwarden"
DB_USER="<YOUR_DB_USERNAME>"
S3_BUCKET="<YOUR_BACKUP_BUCKET>"
WORKDIR="<PATH_TO_YOUR_COMPOSE_DIR>"
BACKUP_DIR="/tmp/vault-backup"
DATE=$(date +%Y-%m-%d_%H%M%S)
DUMP_FILE="${BACKUP_DIR}/vaultwarden_${DATE}.sql"
ZIP_FILE="${BACKUP_DIR}/vaultwarden_${DATE}.zip"

mkdir -p "$BACKUP_DIR"

SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "$SECRET_ID" --region "$REGION" \
  --query SecretString --output text)

DB_PASSWORD=$(echo "$SECRET_JSON" | jq -r '."app/db-password"')
ZIP_PASSWORD=$(echo "$SECRET_JSON" | jq -r '."app/backup-password"')

# Use a pg_dump client version matching (or newer than) your RDS engine version.
PGPASSWORD="$DB_PASSWORD" pg_dump \
  "host=$RDSHOST port=5432 dbname=$DB_NAME user=$DB_USER sslmode=verify-full sslrootcert=${WORKDIR}/global-bundle.pem" \
  -F p -f "$DUMP_FILE"

zip -e -j "$ZIP_FILE" "$DUMP_FILE" -P "$ZIP_PASSWORD"

aws s3 cp "$ZIP_FILE" "s3://${S3_BUCKET}/$(basename "$ZIP_FILE")" --region "$REGION"

rm -f "$DUMP_FILE" "$ZIP_FILE"

echo "[$(date)] Backup completed: $(basename "$ZIP_FILE")"
