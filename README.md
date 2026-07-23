# BDS SecureVault

Self-hosted, production-grade password manager infrastructure — designed and deployed end-to-end on AWS with a zero-trust network architecture.

> Originally scoped as a 12-week infrastructure rollout. Deployed to production in 3 working sessions (~4.5 hours total).

## Overview

BDS SecureVault replaces insecure credential storage (browser autofill, shared spreadsheets) with a centralized, encrypted, self-hosted password manager for a 50–100 user organization — at **$0 real cost** in year one (AWS Free Tier + credits).

## Architecture

```
User (browser / mobile / desktop app)
        │  HTTPS
        ▼
Cloudflare Tunnel (Zero Trust — no public ports exposed)
        │
        ▼
Vaultwarden (Docker, EC2 — AWS Free Tier)
        │
        ├──▶ PostgreSQL (Amazon RDS, SSL-verified, not publicly accessible)
        ├──▶ Amazon S3 (encrypted daily backups, 30-day lifecycle)
        ├──▶ AWS Secrets Manager (all credentials — zero plaintext secrets on disk)
        └──▶ Amazon SES (transactional email: verification, password reset, 2FA)
```

## Key security decisions

- **Zero exposed ports** — the server has no public inbound ports; all traffic goes through an outbound Cloudflare Tunnel.
- **No plaintext credentials anywhere** — every secret (DB password, admin token, SMTP credentials, tunnel token) lives in AWS Secrets Manager and is pulled into a runtime-only `.env` file (never committed, `chmod 600`).
- **SSL-verified database connection** — `sslmode=verify-full` against the RDS CA bundle, not just "SSL enabled."
- **Argon2-hashed admin token** — the Vaultwarden admin panel never stores its token in plaintext.
- **Least-privilege IAM** — the EC2 instance role can only read the specific secrets and write to the specific S3 bucket it needs, nothing else.
- **Encrypted, automated backups** — nightly `pg_dump` → AES-encrypted zip → S3, with no dump files ever left on local disk.

## Stack

| Layer | Technology |
|---|---|
| Application | [Vaultwarden](https://github.com/dani-garcia/vaultwarden) (Bitwarden-compatible, Rust) |
| Container runtime | Docker + Docker Compose |
| Compute | AWS EC2 (t3.micro, Free Tier) |
| Database | AWS RDS PostgreSQL (db.t4g.micro, Free Tier) |
| Networking | Cloudflare Tunnel (Zero Trust) |
| Secrets | AWS Secrets Manager + IAM Roles |
| Backups | AWS S3 (lifecycle-managed, encrypted) |
| Email | AWS SES (SMTP, domain-verified, DKIM) |

## Repository contents

- [`docker-compose.example.yml`](./docker-compose.example.yml) — service definitions (Vaultwarden + Cloudflare Tunnel), values templated via environment variables
- [`load-secrets.example.sh`](./load-secrets.example.sh) — pulls credentials from AWS Secrets Manager into a local, non-committed `.env`
- [`backup-to-s3.example.sh`](./backup-to-s3.example.sh) — nightly encrypted PostgreSQL backup to S3
- [`iam-policy-secrets-manager.json`](./iam-policy-secrets-manager.json) — least-privilege IAM policy for the EC2 instance role

All example files use placeholders (`<YOUR_DOMAIN>`, `<YOUR_REGION>`, etc.) — no real infrastructure details are included in this repository.

## Results

| Metric | Before | After |
|---|---|---|
| Time to access a credential | 15–20 min (searching files/chats) | < 10 seconds |
| Password reuse across systems | Common | Eliminated (unique, generated per login) |
| Cost vs. commercial alternative | — | $0 real cost (year 1) vs. ~$4,800/year for a 50-seat commercial plan |
| Infrastructure delivery time | 12 weeks (planned) | 3 sessions, same day |

## License

Vaultwarden is licensed under GPLv3. This repository's deployment configuration is shared for portfolio/educational purposes.
