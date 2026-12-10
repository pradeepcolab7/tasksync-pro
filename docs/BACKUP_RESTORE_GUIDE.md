# Backup & Restore Guide

## Verify & Dry-Run Restore
```powershell
python scripts/backup_restore_cli.py --verify path/to/backup.enc.json
python scripts/backup_restore_cli.py --restore path/to/backup.enc.json --dry-run
```

## Staging Restoration
```powershell
python scripts/backup_restore_cli.py --restore path/to/backup.enc.json --out-json restored_staging.json
```
Inspect record counts before importing into a staging PostgreSQL database.
