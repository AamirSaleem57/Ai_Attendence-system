"""
Automated backup script for database, uploads, and AI models.

Usage:
    python scripts/backup.py                   # full backup
    python scripts/backup.py --db-only          # database only
    python scripts/backup.py --uploads-only     # uploads only
    python scripts/backup.py --models-only      # AI models only
    python scripts/backup.py --restore <path>   # restore from a backup
"""
import argparse
import datetime
import os
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

BACKUP_DIR = Path(__file__).resolve().parent.parent / "backups"
UPLOADS_DIR = Path(__file__).resolve().parent.parent / "uploads"
MODELS_DIR = Path(__file__).resolve().parent.parent / "ai_models"

os.makedirs(BACKUP_DIR, exist_ok=True)


def timestamp() -> str:
    return datetime.datetime.now().strftime("%Y%m%d_%H%M%S")


def run_mysqldump() -> str:
    """Database dump using mysqldump."""
    host = os.getenv("DB_HOST", "localhost")
    user = os.getenv("DB_USER", "root")
    password = os.getenv("DB_PASSWORD", "")
    dbname = os.getenv("DB_NAME", "ai_attendance_db")

    filename = f"db_{timestamp()}.sql"
    outpath = BACKUP_DIR / filename

    cmd = [
        "mysqldump",
        f"--host={host}",
        f"--user={user}",
        f"--password={password}" if password else "",
        "--routines",
        "--triggers",
        "--single-transaction",
        dbname,
    ]
    cmd = [c for c in cmd if c]

    with open(outpath, "w") as f:
        subprocess.run(cmd, stdout=f, check=True)

    print(f"Database backup: {outpath}")
    return str(outpath)


def archive_directory(src: Path, archive_name: str) -> str:
    """Compress a directory into a tar.gz archive."""
    outpath = BACKUP_DIR / f"{archive_name}_{timestamp()}.tar.gz"
    with tarfile.open(outpath, "w:gz") as tar:
        tar.add(src, arcname=src.name)
    print(f"Archived {src.name}: {outpath}")
    return str(outpath)


def full_backup():
    paths = []
    paths.append(run_mysqldump())
    if UPLOADS_DIR.exists():
        paths.append(archive_directory(UPLOADS_DIR, "uploads"))
    if MODELS_DIR.exists():
        paths.append(archive_directory(MODELS_DIR, "ai_models"))

    manifest = BACKUP_DIR / f"manifest_{timestamp()}.txt"
    with open(manifest, "w") as f:
        f.write("\n".join(paths))
    print(f"Backup manifest: {manifest}")


def restore(path: str):
    target = Path(path)
    if not target.exists():
        print(f"Backup not found: {path}")
        sys.exit(1)

    if target.suffix == ".sql":
        host = os.getenv("DB_HOST", "localhost")
        user = os.getenv("DB_USER", "root")
        password = os.getenv("DB_PASSWORD", "")
        dbname = os.getenv("DB_NAME", "ai_attendance_db")

        cmd = [
            "mysql",
            f"--host={host}",
            f"--user={user}",
            f"--password={password}" if password else "",
            dbname,
        ]
        cmd = [c for c in cmd if c]

        with open(target) as f:
            subprocess.run(cmd, stdin=f, check=True)
        print(f"Database restored from {path}")

    elif target.suffix == ".gz":
        with tarfile.open(target, "r:gz") as tar:
            tar.extractall(path=BACKUP_DIR.parent)
        print(f"Archive restored to {BACKUP_DIR.parent}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Backup / Restore Utility")
    parser.add_argument("--db-only", action="store_true")
    parser.add_argument("--uploads-only", action="store_true")
    parser.add_argument("--models-only", action="store_true")
    parser.add_argument("--restore", type=str, help="Path to backup file")
    args = parser.parse_args()

    if args.restore:
        restore(args.restore)
    elif args.db_only:
        run_mysqldump()
    elif args.uploads_only:
        archive_directory(UPLOADS_DIR, "uploads")
    elif args.models_only:
        archive_directory(MODELS_DIR, "ai_models")
    else:
        full_backup()
