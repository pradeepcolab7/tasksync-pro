# Private GitHub Encrypted Backup Setup

TaskSync Pro separates source code (`TaskSync-Pro-Source`) from encrypted backups (`TaskSync-Pro-Data`).

## Repository Structure (`TaskSync-Pro-Data`)
```text
TaskSync-Pro-Data/
├── manifests/
├── snapshots/
│   ├── daily/
│   ├── weekly/
│   └── monthly/
├── incremental/
├── encrypted-attachments/
├── checksums/
├── schemas/
└── README.md
```

## Security Rules
1. Create a **least-privilege GitHub App** with `Contents: Read & Write` scoped ONLY to `TaskSync-Pro-Data`.
2. Never embed a GitHub PAT in the APK or Flutter Web bundle.
3. Generate a 256-bit AES-GCM master key: `python scripts/backup_restore_cli.py --generate-key`.
4. Store `BACKUP_MASTER_KEY_B64` in Supabase Edge Function Secrets (never in `TaskSync-Pro-Data`).
5. Note on Retention: Deleting a file from the current Git branch does not purge Git history; use key rotation + cryptographic erasure if permanent deletion of historical snapshots is required.
