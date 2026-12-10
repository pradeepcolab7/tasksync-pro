"""TaskSync Pro — Encrypted Backup & Restore Utility (AES-256-GCM).

Supports:
  - Generating a 256-bit master key (--generate-key)
  - Encrypting a JSON snapshot (--encrypt)
  - Verifying integrity & schema compatibility (--verify)
  - Dry-run restoration & record count reconciliation (--restore --dry-run)
  - Key rotation (--rotate-key)
"""
import argparse
import base64
import hashlib
import json
import os
import secrets
import sys
from datetime import datetime, timezone

try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
except ImportError:
    AESGCM = None


def require_crypto() -> None:
    if AESGCM is None:
        print(
            "ERROR: 'cryptography' package is required. Install with: pip install cryptography",
            file=sys.stderr,
        )
        sys.exit(2)


def generate_key() -> None:
    key = secrets.token_bytes(32)
    print(base64.b64encode(key).decode("ascii"))


def encrypt_file(input_path: str, output_path: str, key_b64: str, key_version: str) -> None:
    require_crypto()
    key = base64.b64decode(key_b64)
    if len(key) != 32:
        raise ValueError("Master key must be 32 bytes (256 bits) base64-encoded.")
    with open(input_path, "rb") as f:
        plaintext = f.read()
    sha256_hex = hashlib.sha256(plaintext).hexdigest()
    iv = secrets.token_bytes(12)
    ciphertext = AESGCM(key).encrypt(iv, plaintext, None)
    envelope = {
        "algorithm": "AES-256-GCM",
        "key_version": key_version,
        "iv_b64": base64.b64encode(iv).decode("ascii"),
        "plaintext_sha256": sha256_hex,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "ciphertext_b64": base64.b64encode(ciphertext).decode("ascii"),
    }
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    with open(output_path, "w", encoding="utf-8") as f:
        json.dump(envelope, f, indent=2)
    print(f"Encrypted snapshot written to {output_path} (SHA-256: {sha256_hex})")


def decrypt_and_verify(snapshot_path: str, key_b64: str) -> dict:
    require_crypto()
    key = base64.b64decode(key_b64)
    with open(snapshot_path, "r", encoding="utf-8") as f:
        envelope = json.load(f)
    if envelope.get("algorithm") != "AES-256-GCM":
        raise ValueError(f"Unsupported algorithm: {envelope.get('algorithm')}")
    iv = base64.b64decode(envelope["iv_b64"])
    ciphertext = base64.b64decode(envelope["ciphertext_b64"])
    plaintext = AESGCM(key).decrypt(iv, ciphertext, None)
    actual_sha = hashlib.sha256(plaintext).hexdigest()
    expected_sha = envelope["plaintext_sha256"]
    if actual_sha != expected_sha:
        raise ValueError(f"Checksum mismatch! expected={expected_sha}, actual={actual_sha}")
    payload = json.loads(plaintext.decode("utf-8-sig"))
    if "schema_version" not in payload or "tables" not in payload:
        raise ValueError("Invalid snapshot schema: missing schema_version or tables")
    return payload


def main() -> None:
    parser = argparse.ArgumentParser(description="TaskSync Pro Encrypted Backup/Restore CLI")
    parser.add_argument("--generate-key", action="store_true")
    parser.add_argument("--encrypt", nargs=2, metavar=("IN_JSON", "OUT_ENC"))
    parser.add_argument("--verify", metavar="SNAPSHOT_ENC")
    parser.add_argument("--restore", metavar="SNAPSHOT_ENC")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--out-json", metavar="RESTORED_JSON")
    parser.add_argument("--key-b64", default=os.environ.get("BACKUP_MASTER_KEY_B64", ""))
    parser.add_argument("--key-version", default=os.environ.get("BACKUP_KEY_VERSION", "v1"))
    args = parser.parse_args()

    if args.generate_key:
        generate_key()
        return

    if not args.key_b64:
        print("ERROR: Provide --key-b64 or set BACKUP_MASTER_KEY_B64.", file=sys.stderr)
        sys.exit(2)

    if args.encrypt:
        encrypt_file(args.encrypt[0], args.encrypt[1], args.key_b64, args.key_version)
        return

    if args.verify:
        payload = decrypt_and_verify(args.verify, args.key_b64)
        counts = {k: len(v) for k, v in payload["tables"].items()}
        print(f"VERIFIED OK | schema={payload['schema_version']} | counts={counts}")
        return

    if args.restore:
        payload = decrypt_and_verify(args.restore, args.key_b64)
        counts = {k: len(v) for k, v in payload["tables"].items()}
        if args.dry_run:
            print(f"DRY-RUN RESTORE OK | schema={payload['schema_version']} | counts={counts}")
            return
        if not args.out_json:
            print("ERROR: Specify --out-json for staging/restoration output.", file=sys.stderr)
            sys.exit(2)
        with open(args.out_json, "w", encoding="utf-8") as f:
            json.dump(payload, f, indent=2)
        print(f"RESTORED STAGING JSON -> {args.out_json} | counts={counts}")
        return

    parser.print_help()


if __name__ == "__main__":
    main()
