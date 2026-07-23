#!/bin/bash
# ============================================================
# Pulls credentials from AWS Secrets Manager into a local .env
# (permissions 600, never committed to version control).
# Run this before `docker compose up`.
# ============================================================
set -e

SECRET_ID="<YOUR_SECRET_NAME>"
REGION="<YOUR_AWS_REGION>"
DOMAIN_NAME="<YOUR_DOMAIN>"
DB_HOST="<YOUR_RDS_ENDPOINT>"
DB_USER="<YOUR_DB_USERNAME>"
AWS_REGION="$REGION"

SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "$SECRET_ID" --region "$REGION" \
  --query SecretString --output text)

ADMIN_TOKEN=$(echo "$SECRET_JSON" | jq -r '."app/admin-token"')
CLOUDFLARE_TOKEN=$(echo "$SECRET_JSON" | jq -r '."app/cloudflare-token"')
DB_PASSWORD=$(echo "$SECRET_JSON" | jq -r '."app/db-password"')
SMTP_USERNAME=$(echo "$SECRET_JSON" | jq -r '."app/smtp-username"')
SMTP_PASSWORD=$(echo "$SECRET_JSON" | jq -r '."app/smtp-password"')

# Escape literal "$" (e.g. inside an Argon2 hash) so Docker Compose
# doesn't try to interpolate it as a variable reference.
esc() { echo "$1" | sed 's/\$/\$\$/g'; }

cat > .env << EOF
DOMAIN_NAME=${DOMAIN_NAME}
ADMIN_TOKEN=$(esc "$ADMIN_TOKEN")
CLOUDFLARE_TOKEN=${CLOUDFLARE_TOKEN}
DB_HOST=${DB_HOST}
DB_USER=${DB_USER}
DB_PASSWORD=$(esc "$DB_PASSWORD")
SMTP_USERNAME=${SMTP_USERNAME}
SMTP_PASSWORD=$(esc "$SMTP_PASSWORD")
AWS_REGION=${AWS_REGION}
EOF

chmod 600 .env
echo "Secrets loaded into .env (permissions 600). Never commit this file."
