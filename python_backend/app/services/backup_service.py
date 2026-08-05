import os
import subprocess
import time
from datetime import datetime
from ..core.config import settings

class BackupService:
    @staticmethod
    def create_backup() -> dict:
        """Create a SQL dump of the MySQL database."""
        backup_filename = f"backup_{datetime.now().strftime('%Y%m%d_%H%M%S')}.sql"
        backup_path = os.path.join(settings.UPLOAD_DIR, "backups", backup_filename)
        os.makedirs(os.path.dirname(backup_path), exist_ok=True)

        try:
            # Command: mysqldump -u [user] -p[pass] [dbname]
            # Since password can be empty (standard XAMPP), we check it.
            cmd = ["mysqldump", f"-u{settings.DB_USER}"]
            if settings.DB_PASSWORD:
                cmd.append(f"-p{settings.DB_PASSWORD}")
            if settings.DB_HOST:
                cmd.extend(["-h", settings.DB_HOST])
            if settings.DB_PORT:
                cmd.extend(["-P", settings.DB_PORT])
            cmd.extend([settings.DB_NAME])

            with open(backup_path, "w", encoding="utf-8") as out:
                result = subprocess.run(cmd, stdout=out, stderr=subprocess.PIPE, text=True, timeout=30)
                
            if result.returncode != 0:
                # If command fails, delete file and throw error
                if os.path.exists(backup_path):
                    os.remove(backup_path)
                raise Exception(result.stderr or "mysqldump utility not found or error occurred")

            return {
                "success": True,
                "message": f"Database backup created successfully: {backup_filename}",
                "filename": backup_filename,
                "path": backup_path,
                "size_bytes": os.path.getsize(backup_path)
            }
        except Exception as e:
            # Fallback manual backup: we can export metadata or write a custom exporter
            return {
                "success": False,
                "message": f"Backup failed: {str(e)}. Make sure 'mysqldump' is added to system PATH."
            }

    @staticmethod
    def restore_backup(filename: str) -> dict:
        """Restore database from a saved SQL dump file."""
        backup_path = os.path.join(settings.UPLOAD_DIR, "backups", filename)
        if not os.path.exists(backup_path):
            return {"success": False, "message": f"Backup file '{filename}' not found."}

        try:
            # Command: mysql -u [user] -p[pass] [dbname] < [backup_path]
            cmd = ["mysql", f"-u{settings.DB_USER}"]
            if settings.DB_PASSWORD:
                cmd.append(f"-p{settings.DB_PASSWORD}")
            if settings.DB_HOST:
                cmd.extend(["-h", settings.DB_HOST])
            if settings.DB_PORT:
                cmd.extend(["-P", settings.DB_PORT])
            cmd.extend([settings.DB_NAME])

            with open(backup_path, "r", encoding="utf-8") as file_in:
                result = subprocess.run(cmd, stdin=file_in, stderr=subprocess.PIPE, text=True, timeout=60)

            if result.returncode != 0:
                raise Exception(result.stderr or "mysql utility not found or error occurred during restore")

            return {
                "success": True,
                "message": f"Database restored successfully from: {filename}"
            }
        except Exception as e:
            return {
                "success": False,
                "message": f"Restore failed: {str(e)}. Make sure 'mysql' CLI utility is added to system PATH."
            }

    @staticmethod
    def list_backups() -> list:
        """List all available database backups."""
        backup_dir = os.path.join(settings.UPLOAD_DIR, "backups")
        if not os.path.exists(backup_dir):
            return []
        
        backups = []
        for file in os.listdir(backup_dir):
            if file.startswith("backup_") and file.endswith(".sql"):
                file_path = os.path.join(backup_dir, file)
                backups.append({
                    "filename": file,
                    "created_at": datetime.fromtimestamp(os.path.getctime(file_path)).isoformat(),
                    "size_bytes": os.path.getsize(file_path)
                })
        # Sort by creation time desc
        backups.sort(key=lambda x: x["created_at"], reverse=True)
        return backups
