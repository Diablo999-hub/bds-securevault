# Project context: BDS SecureVault

Read this before doing anything else in this repo. It explains what this project is, why it's built the way it is, and the hard rules for working in this repository.

## What this is

A self-hosted, production-grade password manager (Vaultwarden — a Bitwarden-compatible server) deployed for an organization of 50–100 users, replacing insecure credential storage (shared spreadsheets, browser-saved passwords, no rotation). Built and deployed solo, end-to-end, on AWS with a zero-trust network architecture.

**Status:** fully deployed and running in production. This repo is the sanitized, portfolio version of that deployment — real infrastructure values (domain, IPs, AWS account ID, credentials) have been replaced with placeholders. See "Sanitization rules" below before touching anything.

## Problem it solves

- Password reuse across multiple clients/systems
- Insecure storage (browser autofill, plaintext Excel files)
- No credential rotation after employees leave
- Single point of failure: one phished credential = access to everything

## Architecture

```
User (browser / mobile app / desktop app)
        │  HTTPS
        ▼
Cloudflare Tunnel (Zero Trust — outbound-only, no public inbound ports)
        │
        ▼
Vaultwarden 1.36.0 (Docker container, on an EC2 t3.micro — AWS Free Tier)
        │
        ├──▶ Amazon RDS PostgreSQL (db.t4g.micro, Free Tier)
        │      - sslmode=verify-full against the RDS CA bundle (not just "SSL on")
        │      - not publicly accessible, only reachable from the EC2 security group
        │
        ├──▶ Amazon S3 (nightly encrypted backups)
        │      - pg_dump → AES-encrypted zip → S3
        │      - lifecycle rule expires objects after 30 days
        │      - no dump/zip files ever persisted on local disk
        │
        ├──▶ AWS Secrets Manager
        │      - single secret (JSON key/value) holding: admin-token (Argon2 hash),
        │        db-password, cloudflare-token, smtp-username, smtp-password,
        │        backup-password
        │      - EC2 IAM role has read-only access to this one secret + write
        │        access to the one backup S3 bucket, nothing else
        │
        └──▶ Amazon SES (transactional email only: signup verification,
               password reset, 2FA codes — domain-verified, DKIM configured)
```

## Why these specific choices

- **Cloudflare Tunnel instead of opening ports**: the EC2 instance has zero public inbound ports. All traffic is outbound from the server to Cloudflare's edge. This removes an entire class of attack surface (port scanning, direct IP attacks).
- **RDS instead of a container database**: managed backups, patching, and Multi-AZ are available out of the box; also decouples the database lifecycle from the app container's.
- **Secrets Manager instead of `.env` files in git**: no credential — not even a hash — ever lives in a committed file. The `.env` is generated at deploy time by a script and is `chmod 600` + gitignored.
- **One combined secret instead of several**: Secrets Manager bills per secret (~$0.40/month each); combining into one JSON secret with multiple keys keeps cost minimal without losing separation of concerns.
- **RDS `sslmode=verify-full`**: validates the server certificate against AWS's CA bundle, not just that *some* TLS handshake happened — protects against on-path attacks even inside the VPC.
- **Argon2-hashed admin token**: Vaultwarden's admin panel token is stored as a hash, not plaintext, even in Secrets Manager.

## Delivery timeline

- Originally scoped: 12 weeks for the infrastructure phase alone.
- Actually delivered: 3 working sessions (~1.5 hours each, ~4.5 hours total), same day — infrastructure, application, database, and backups, all production-ready with no shortcuts on security.

## Cost

- Year 1: ~$0 real cost (covered by AWS Free Tier + new-account credits)
- Year 2+: ~$32–42/month (EC2 + RDS + S3 + Secrets Manager, standard pricing)
- Compared to a commercial alternative (e.g. a $8/user/month commercial password manager) at 50 users: ~$4,800/year — this deployment eliminates that recurring cost entirely.

## Repository contents

| File | Purpose |
|---|---|
| `docker-compose.example.yml` | Vaultwarden + Cloudflare Tunnel service definitions, values templated via env vars |
| `load-secrets.example.sh` | Pulls credentials from Secrets Manager into a local, gitignored `.env` |
| `backup-to-s3.example.sh` | Nightly `pg_dump` → encrypted zip → S3, run via cron |
| `iam-policy-secrets-manager.json` | Least-privilege IAM policy attached to the EC2 instance role |
| `.gitignore` | Excludes `.env`, `*.pem`, credential CSVs, logs |

## Sanitization rules — read before editing

This repo is for portfolio/documentation purposes. It must **never** contain:

- The real domain name, EC2 IP, or RDS endpoint (use `<YOUR_DOMAIN>`, `<YOUR_RDS_ENDPOINT>`, etc.)
- The real AWS account ID
- Any actual password, token, API key, or `.pem` private key
- The real Secrets Manager secret name if it reveals anything sensitive — keep it as `<YOUR_SECRET_NAME>`
- Screenshots or logs containing any of the above

If you (Claude Code) are asked to "fill in the real values" or given them in a separate context, do **not** commit them to this repository — only use them for local, non-committed files (e.g. an actual `.env`, which is gitignored).

## What to do in this repo

- Generate/maintain `README.md`: portfolio-quality, professional tone, should include the architecture diagram above (as a fenced code block or Mermaid), the "why these choices" reasoning, the cost comparison, and a results table (time-to-access before/after, delivery time planned vs actual).
- Keep all example files placeholder-only — validate this before every commit (grep for anything that looks like a real domain, IP, or account ID pattern).
- Commit messages should be descriptive and professional (this repo may be reviewed by recruiters).
