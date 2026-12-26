from datetime import datetime
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile

from PySide6.QtCore import QObject, Property, Signal, Slot, QProcess, QSettings, QUrl, QStandardPaths, QThread, QTimer, QCoreApplication
from PySide6.QtGui import QDesktopServices
from PySide6.QtWidgets import QFileDialog, QInputDialog

from backend import google_drive

ROOT = Path(sys._MEIPASS) if getattr(sys, "frozen", False) else Path(__file__).resolve().parents[2]


class DriveConnectThread(QThread):
    connected = Signal(str, str, str)
    failed = Signal(str)

    def __init__(self, client_id, client_secret, email_hint, refresh_token, parent=None):
        super().__init__(parent)
        self.client_id = client_id
        self.client_secret = client_secret
        self.email_hint = email_hint
        self.refresh_token = refresh_token

    def run(self):
        try:
            access, refresh, email = google_drive.authorize(self.client_id, self.client_secret,
                                                            self.email_hint, self.refresh_token)
            self.connected.emit(access, refresh, email)
        except Exception as exc:
            self.failed.emit(str(exc))


class DriveUploadThread(QThread):
    progress = Signal(int)
    credentialsChanged = Signal(str)
    completed = Signal(str)
    failed = Signal(str)

    def __init__(self, client_id, client_secret, refresh_token, export_root, archive_path, folder_id, compressed, parent=None):
        super().__init__(parent)
        self.client_id = client_id
        self.client_secret = client_secret
        self.refresh_token = refresh_token
        self.export_root = export_root
        self.archive_path = archive_path
        self.folder_id = folder_id
        self.compressed = compressed

    def run(self):
        try:
            access, refresh = google_drive.refresh_access_token(self.client_id, self.client_secret, self.refresh_token)
            self.credentialsChanged.emit(refresh)
            folder_id = google_drive.upload_export(
                access, self.export_root, self.archive_path, self.folder_id,
                self.compressed, self.progress.emit)
            self.completed.emit(folder_id)
        except Exception as exc:
            self.failed.emit(str(exc))


class DriveManualUploadThread(QThread):
    progress = Signal(int)
    credentialsChanged = Signal(str)
    completed = Signal(str, str)
    failed = Signal(str)

    def __init__(self, client_id, client_secret, refresh_token, kind, source, parent_id, drive_name, parent=None):
        super().__init__(parent)
        self.client_id = client_id
        self.client_secret = client_secret
        self.refresh_token = refresh_token
        self.kind = kind
        self.source = Path(source)
        self.parent_id = parent_id
        self.drive_name = drive_name.strip()

    def run(self):
        try:
            access, refresh = google_drive.refresh_access_token(
                self.client_id, self.client_secret, self.refresh_token)
            self.credentialsChanged.emit(refresh)
            target_folder_id = self.parent_id
            if self.kind == "folder":
                name = self.drive_name or self.source.name
                target_folder_id = google_drive.upload_folder(
                    access, self.source, self.parent_id, name, self.progress.emit)
                summary = f"Uploaded folder to Google Drive: {name}"
            elif self.kind == "file":
                name = self.drive_name or self.source.name
                size = self.source.stat().st_size
                google_drive.upload_file(access, self.source, self.parent_id, name,
                                         lambda current: self.progress.emit(100 if not size else max(1, min(100, int(current * 100 / size)))))
                summary = f"Uploaded file to Google Drive: {name}"
            elif self.kind == "zip":
                name = self.drive_name or (self.source.name + ".zip")
                if not name.lower().endswith(".zip"):
                    name += ".zip"
                with tempfile.TemporaryDirectory(prefix="rse-drive-") as temporary:
                    archive = Path(temporary) / "upload.zip"
                    files = [path for path in self.source.rglob("*") if path.is_file()]
                    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
                        for path in files:
                            output.write(path, path.relative_to(self.source.parent))
                    size = archive.stat().st_size
                    google_drive.upload_file(
                        access, archive, self.parent_id, name,
                        lambda current: self.progress.emit(100 if not size else max(1, min(100, int(current * 100 / size))))
                    )
                summary = f"Zipped and uploaded folder to Google Drive: {name}"
            else:
                raise RuntimeError("Unknown Google Drive upload type.")
            self.completed.emit(summary, target_folder_id)
        except Exception as exc:
            self.failed.emit(str(exc))


class FrontendController(QObject):
    sourcePathChanged = Signal(); outputPathChanged = Signal(); driveFolderPathChanged = Signal(); driveAccountChanged = Signal(); driveClientIdChanged = Signal()
    operationStateChanged = Signal(); activeExportModeChanged = Signal(); driveConnectionStateChanged = Signal()
    driveOpenFolderChanged = Signal()
    statusTextChanged = Signal(); summaryChanged = Signal(); uploadProgressChanged = Signal()
    logEntriesChanged = Signal(); historyEntriesChanged = Signal()

    _VALID_LOG_LEVELS = {"INFO", "WARNING", "ERROR", "SUCCESS"}

    def __init__(self, parent=None):
        super().__init__(parent)
        self._settings = QSettings("RobloxScriptExporter", "RobloxScriptExporter")
        self._source_path = ""; self._output_path = ""; self._drive_folder_path = ""; self._drive_folder_name = ""
        self._drive_client_id = self._settings_value("drive/clientId")
        self._drive_client_secret = self._settings_value("drive/clientSecret")
        self._drive_email = self._settings_value("drive/email")
        self._drive_folder_path = self._settings_value("drive/folderId")
        self._drive_folder_name = self._settings_value("drive/folderName")
        self._drive_open_folder_id = self._drive_folder_path
        self._drive_open_folder_available = bool(self._drive_folder_name)
        self._drive_refresh_token = self._settings_value("drive/refreshToken")
        self._drive_retry_requested = False
        self._drive_access_token = ""
        self._oauth_thread = None; self._upload_thread = None
        self._manual_upload_thread = None
        self._operation_state = "idle"; self._active_export_mode = ""
        self._drive_connection_state = "disconnected"; self._status_text = "Ready · No export is running"
        self._scripts_count = -1; self._objects_count = -1; self._models_count = -1
        self._processed_data = ""; self._upload_progress = -1; self._log_entries = []; self._history_entries = []
        self.process = QProcess(self)
        self.process.readyReadStandardOutput.connect(self._read_stdout)
        self.process.readyReadStandardError.connect(self._read_stderr)
        self.process.finished.connect(self._process_finished)
        self.process.errorOccurred.connect(self._process_error)
        self._queue = []; self._run = None; self._export_root = None; self._errors = []
        if self._drive_client_id and self._drive_client_secret and self._drive_refresh_token:
            QTimer.singleShot(0, self.connectDrive)

    @Property(str, notify=sourcePathChanged)
    def sourcePath(self): return self._source_path
    @Property(str, notify=outputPathChanged)
    def outputPath(self): return self._output_path
    @Property(str, notify=driveFolderPathChanged)
    def driveFolderPath(self): return self._drive_folder_path
    @Property(str, notify=driveFolderPathChanged)
    def driveFolderName(self): return self._drive_folder_name
    @Property(str, notify=driveAccountChanged)
    def driveEmail(self): return self._drive_email
    @Property(str, notify=driveClientIdChanged)
    def driveClientId(self): return self._drive_client_id
    @Property(str, notify=driveClientIdChanged)
    def driveClientSecret(self): return self._drive_client_secret
    @Property(str, notify=operationStateChanged)
    def operationState(self): return self._operation_state
    @Property(str, notify=activeExportModeChanged)
    def activeExportMode(self): return self._active_export_mode
    @Property(bool, notify=operationStateChanged)
    def busy(self): return self._operation_state in {"running", "cancelling"}
    @Property(bool, notify=operationStateChanged)
    def canCancel(self): return self._operation_state == "running"
    @Property(str, notify=driveConnectionStateChanged)
    def driveConnectionState(self): return self._drive_connection_state
    @Property(bool, notify=driveConnectionStateChanged)
    def driveConnected(self): return self._drive_connection_state == "connected"
    @Property(bool, notify=driveOpenFolderChanged)
    def driveOpenFolderAvailable(self):
        return self.driveConnected and self._drive_open_folder_available
    @Property(str, notify=statusTextChanged)
    def statusText(self): return self._status_text
    @Property(int, notify=summaryChanged)
    def scriptsCount(self): return self._scripts_count
    @Property(int, notify=summaryChanged)
    def objectsCount(self): return self._objects_count
    @Property(int, notify=summaryChanged)
    def modelsCount(self): return self._models_count
    @Property(str, notify=summaryChanged)
    def processedData(self): return self._processed_data
    @Property(int, notify=uploadProgressChanged)
    def uploadProgress(self): return self._upload_progress
    @Property('QVariantList', notify=logEntriesChanged)
    def logEntries(self): return self._log_entries
    @Property('QVariantList', notify=historyEntriesChanged)
    def historyEntries(self): return self._history_entries

    @Slot(str)
    def setSourcePath(self, path):
        self._source_path = path.strip(); self.sourcePathChanged.emit()
    @Slot(str)
    def setOutputPath(self, path):
        self._output_path = path.strip(); self.outputPathChanged.emit()
    @Slot(str)
    def setDriveFolderPath(self, path):
        self._drive_folder_path = path.strip(); self.driveFolderPathChanged.emit()

    @Slot(str)
    def setDriveClientId(self, value):
        self._drive_client_id = value.strip()
        self._settings.setValue("drive/clientId", self._drive_client_id)
        self._settings.sync()
        self.driveClientIdChanged.emit()

    @Slot(str)
    def setDriveClientSecret(self, value):
        self._drive_client_secret = value.strip()
        self._settings.setValue("drive/clientSecret", self._drive_client_secret)
        self._settings.sync()
        self.driveClientIdChanged.emit()

    @Slot(str)
    def setDriveEmail(self, value):
        self._drive_email = value.strip()
        self._settings.setValue("drive/email", self._drive_email)
        self._settings.sync()
        self.driveAccountChanged.emit()

    def _settings_value(self, key):
        return str(self._settings.value(key, ""))

    @Slot()
    def chooseSourceFile(self):
        start = self._source_path or QStandardPaths.writableLocation(QStandardPaths.DocumentsLocation)
        path, _ = QFileDialog.getOpenFileName(None, "Select a Roblox place file", start,
                                               "Roblox place files (*.rbxl *.rbxlx);;All files (*)")
        if path:
            self.setSourcePath(path)

    @Slot()
    def chooseOutputFolder(self):
        start = self._output_path or QStandardPaths.writableLocation(QStandardPaths.DocumentsLocation)
        path = QFileDialog.getExistingDirectory(None, "Select an output folder", start,
                                                QFileDialog.ShowDirsOnly)
        if path:
            self.setOutputPath(path)

    def _manual_upload_ready(self):
        if self.busy:
            self.reportLog("WARNING", "Wait for the current operation to finish before uploading.")
            return False
        if not self.driveConnected or not self._drive_refresh_token:
            self.reportLog("WARNING", "Connect Google Drive before uploading.")
            return False
        if not self._drive_folder_name:
            self.reportLog("WARNING", "Choose a Google Drive destination folder first.")
            return False
        if self._manual_upload_thread and self._manual_upload_thread.isRunning():
            return False
        return True

    @Slot(str)
    def uploadDriveFile(self, drive_name=""):
        if not self._manual_upload_ready():
            return
        path, _ = QFileDialog.getOpenFileName(None, "Select a file to upload", "", "All files (*)")
        if path:
            self._start_manual_upload("file", path, drive_name)

    @Slot(str)
    def uploadDriveFolder(self, drive_name=""):
        if not self._manual_upload_ready():
            return
        path = QFileDialog.getExistingDirectory(None, "Select a folder to upload", "", QFileDialog.ShowDirsOnly)
        if path:
            self._start_manual_upload("folder", path, drive_name)

    @Slot(str)
    def zipDriveFolder(self, drive_name=""):
        if not self._manual_upload_ready():
            return
        path = QFileDialog.getExistingDirectory(None, "Select a folder to zip and upload", "", QFileDialog.ShowDirsOnly)
        if path:
            self._start_manual_upload("zip", path, drive_name)

    def _start_manual_upload(self, kind, path, drive_name):
        self._manual_upload_thread = DriveManualUploadThread(
            self._drive_client_id, self._drive_client_secret, self._drive_refresh_token,
            kind, path, self._drive_folder_path, drive_name, self)
        self._manual_upload_thread.progress.connect(self._set_upload_progress)
        self._manual_upload_thread.credentialsChanged.connect(self._store_drive_refresh_token)
        self._manual_upload_thread.completed.connect(self._manual_upload_completed)
        self._manual_upload_thread.failed.connect(self._manual_upload_failed)
        self._upload_progress = 1
        self.uploadProgressChanged.emit()
        self._set_state("running", "Uploading to Google Drive")
        self._manual_upload_thread.start()

    @Slot(str, str)
    def _manual_upload_completed(self, message, folder_id):
        self._drive_open_folder_id = folder_id
        self._drive_open_folder_available = True
        self.driveOpenFolderChanged.emit()
        self.reportLog("SUCCESS", message)
        self._set_state("completed", message)

    @Slot(str)
    def _manual_upload_failed(self, message):
        self.reportLog("ERROR", f"Google Drive upload failed: {message}")
        self._set_state("failed", "Google Drive upload failed")

    @Slot(str, str, str, str, str, bool, bool, bool)
    def requestExport(self, mode, source, destination, drive_folder, export_name, organized, upload, compress):
        if self.busy:
            self._fail("An export is already running."); return
        self._queue.clear()
        source_path = Path(source).expanduser().resolve()
        if mode not in {"scripts", "objects", "models", "all"}:
            self.reportLog("ERROR", "Unknown export mode."); return
        if not source_path.is_file() or source_path.suffix.lower() not in {".rbxl", ".rbxlx"}:
            self._fail("Choose a readable .rbxl or .rbxlx file."); return
        if source_path.suffix.lower() == ".rbxlx":
            self._fail(".rbxlx compatibility has not been verified with the bundled Lune version."); return
        lune = ROOT / "lune.exe"
        if not lune.is_file(): self._fail("Bundled lune.exe is missing."); return
        free_at = Path(destination).expanduser() if destination else source_path.parent
        try:
            free_at.mkdir(parents=True, exist_ok=True)
            if shutil.disk_usage(free_at).free < max(source_path.stat().st_size * 2, 100 * 1024 * 1024):
                self._fail("Insufficient free space (need at least twice the source size or 100 MB)."); return
            probe = free_at / ".rse-write-check"; probe.write_text("", encoding="utf-8"); probe.unlink()
        except OSError as exc:
            self._fail(f"Output location is not writable: {exc}"); return
        if upload and not self._drive_refresh_token:
            self._fail("Connect Google Drive before enabling automatic upload."); return
        export_name = export_name.strip()
        if export_name and (export_name in {".", ".."} or any(char in '<>:"/\\|?*' for char in export_name)
                            or export_name.endswith((".", " "))):
            self._fail("Export folder name contains characters Windows does not allow."); return
        base_name = export_name or (source_path.stem + "-export")
        root = free_at / base_name
        n = 1
        while root.exists():
            root = free_at / f"{base_name}-{n}"; n += 1
        try:
            for folder in ("metadata", "logs"):
                (root / folder).mkdir(parents=True)
            if mode in {"scripts", "all"}:
                (root / "scripts").mkdir()
            if mode in {"objects", "all"}:
                (root / "objects").mkdir()
            if mode in {"models", "all"}:
                (root / "models").mkdir()
        except OSError as exc:
            self._fail(f"Could not create export folders: {exc}"); return
        if mode == "all":
            self._queue.append(("all", [str(lune), "run", str(ROOT / "export-all.lua"), str(source_path), str(root)]))
        if mode == "scripts":
            self._queue.append(("scripts", [str(lune), "run", str(ROOT / "export-scripts.lua"), str(source_path), str(root / "scripts")]))
        if mode == "objects":
            self._queue.append(("objects", [str(lune), "run", str(ROOT / "export-objects.lua"), str(source_path), str(root / "objects"), "--mode", "objects"]))
        if mode == "models":
            self._queue.append(("models", [str(lune), "run", str(ROOT / "export-models.lua"), str(source_path), str(root / "models")]))
        if not self._queue: self._fail("No supported operation selected."); return
        self._run = {"mode": mode, "source": str(source_path), "root": root, "zip": bool(compress),
                     "upload": bool(upload), "drive_folder": drive_folder.strip()}
        self._export_root = root; self._errors = []
        self._active_export_mode = mode; self.activeExportModeChanged.emit()
        self._set_state("running", f"Exporting {source_path.name}")
        self.reportLog("INFO", f"Export destination: {root}")
        self._start_next()

    def _start_next(self):
        if not self._queue:
            self._finish_export(); return
        label, args = self._queue.pop(0)
        self.reportLog("INFO", f"Starting {label} extraction with bundled Lune")
        self.process.setProgram(args[0]); self.process.setArguments(args[1:]); self.process.start()

    def _read_stdout(self): self._consume(self.process.readAllStandardOutput().data(), "INFO")
    def _read_stderr(self): self._consume(self.process.readAllStandardError().data(), "WARNING")
    def _consume(self, data, level):
        for line in data.decode("utf-8", "replace").splitlines():
            if line.strip(): self.reportLog(level, line.strip())
    def _process_finished(self, code, status):
        if self._operation_state == "cancelling":
            self._queue.clear(); self._set_state("failed", "Export cancelled"); self._write_log(); return
        if code != 0:
            self._errors.append(f"Lune exited with code {code}")
            self._set_state("failed", f"Lune failed with exit code {code}"); self._write_log(); return
        self._start_next()
    def _process_error(self, error):
        if error == QProcess.FailedToStart:
            self._errors.append(self.process.errorString()); self._set_state("failed", "Could not start Lune"); self._write_log()
    def _finish_export(self):
        root = self._export_root
        try:
            script_files = list((root / "scripts").rglob("*.lua"))
            object_files = [p for p in (root / "objects").rglob("*.json") if p.name != "manifest.json"]
            model_files = list((root / "models").rglob("*.rbxm"))
            instances = 0
            for p in object_files:
                try:
                    def count_nodes(x):
                        if isinstance(x, dict): return (1 if "class" in x else 0) + count_nodes(x.get("children", []))
                        if isinstance(x, list): return sum(count_nodes(v) for v in x)
                        return 0
                    instances += count_nodes(json.loads(p.read_text(encoding="utf-8")))
                except (OSError, ValueError): self._errors.append(f"Could not count {p.name}")
            manifest = {"source": self._run["source"], "exportedAt": datetime.now().astimezone().isoformat(), "mode": self._run["mode"], "counts": {"scripts": len(script_files), "objectFiles": len(object_files), "instances": instances, "models": len(model_files)}, "warnings": [], "errors": self._errors}
            (root / "metadata" / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
            for kind in ("scripts", "objects", "models"):
                category_root = root / kind
                if category_root.exists():
                    empty_dirs = sorted((path for path in category_root.rglob("*") if path.is_dir()),
                                        key=lambda path: len(path.parts), reverse=True)
                    for path in empty_dirs:
                        if not any(path.iterdir()):
                            path.rmdir()
                    if not any(category_root.iterdir()):
                        category_root.rmdir()
            archive = root.with_suffix(".zip")
            if self._run["zip"]:
                with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as zf:
                    for p in root.rglob("*"):
                        if p.is_file(): zf.write(p, p.relative_to(root.parent))
                self.reportLog("SUCCESS", f"Created ZIP archive: {archive}")
            self._scripts_count = len(script_files); self._objects_count = instances; self._models_count = len(model_files)
            self._processed_data = f"{sum(p.stat().st_size for p in root.rglob('*') if p.is_file()) / 1024:.1f} KB"
            self.summaryChanged.emit(); self._write_log()
            self._output_path = str(root); self.outputPathChanged.emit()
            self.reportLog("SUCCESS", f"Local export completed: {len(script_files)} scripts, {instances} instances, {len(model_files)} models")
            if self._run["upload"]:
                self._start_drive_upload(archive if self._run["zip"] else None)
            else:
                self._complete_run()
        except Exception as exc:
            self._errors.append(str(exc)); self.reportLog("ERROR", f"Finalizing export failed: {exc}"); self._set_state("failed", "Export finalization failed")

    def _start_drive_upload(self, archive_path):
        if not self._drive_refresh_token:
            self.reportLog("ERROR", "Drive upload could not start because Google Drive is not connected.")
            self._set_state("failed", "Local export completed; Drive upload was not connected")
            self._write_log(); self._record_history("failed"); return
        self._upload_progress = 1
        self.uploadProgressChanged.emit()
        self._set_state("running", "Uploading export to Google Drive")
        self._upload_thread = DriveUploadThread(
            self._drive_client_id, self._drive_client_secret, self._drive_refresh_token, str(self._export_root),
            str(archive_path or ""), self._run["drive_folder"], self._run["zip"], self
        )
        self._upload_thread.progress.connect(self._set_upload_progress)
        self._upload_thread.credentialsChanged.connect(self._store_drive_refresh_token)
        self._upload_thread.completed.connect(self._drive_upload_completed)
        self._upload_thread.failed.connect(self._drive_upload_failed)
        self._upload_thread.start()

    @Slot(int)
    def _set_upload_progress(self, value):
        value = max(1, min(100, int(value)))
        if self._upload_progress >= 0:
            value = max(self._upload_progress, value)
        if value == self._upload_progress:
            return
        self._upload_progress = value
        self.uploadProgressChanged.emit()

    @Slot(str)
    def _store_drive_refresh_token(self, refresh_token):
        if refresh_token:
            self._drive_refresh_token = refresh_token
            self._settings.setValue("drive/refreshToken", refresh_token)

    @Slot(str)
    def _drive_upload_completed(self, folder_id):
        self._drive_open_folder_id = folder_id
        self._drive_open_folder_available = True
        self.driveOpenFolderChanged.emit()
        self.reportLog("SUCCESS", "Export uploaded to Google Drive")
        self._complete_run()

    @Slot(str)
    def _drive_upload_failed(self, message):
        self.reportLog("ERROR", f"Drive upload failed: {message}")
        self._set_state("failed", "Local export completed; Drive upload failed")
        self._write_log()
        self._record_history("failed")

    def _complete_run(self):
        root = self._export_root
        self._write_log()
        self._set_state("completed", f"Export completed: {root}")
        self._record_history("completed")

    def _record_history(self, status):
        self._history_entries = [{"mode": self._run["mode"], "source": self._run["source"],
                                  "status": status,
                                  "timestamp": datetime.now().astimezone().strftime("%Y-%m-%d %H:%M")}]+self._history_entries[:49]
        self.historyEntriesChanged.emit()

    def _write_log(self):
        if self._export_root:
            try: (self._export_root / "logs" / "export.log").write_text("\n".join(f"{e['time']} {e['level']} {e['message']}" for e in self._log_entries), encoding="utf-8")
            except OSError: pass
    def _fail(self, message): self.reportLog("ERROR", message); self._set_state("failed", message)
    def _set_state(self, state, message):
        self._operation_state = state; self._status_text = message
        self.operationStateChanged.emit(); self.statusTextChanged.emit()
    @Slot()
    def cancelOperation(self):
        if self.process.state() != QProcess.NotRunning:
            self._set_state("cancelling", "Stopping Lune…"); self.process.kill()
    @Slot()
    def connectDrive(self):
        if self._oauth_thread and self._oauth_thread.isRunning():
            return
        if not self._drive_client_id or not self._drive_client_secret:
            self.reportLog("ERROR", "Enter the Google OAuth Desktop client ID and client secret before connecting Drive.")
            self._drive_connection_state = "failed"; self.driveConnectionStateChanged.emit()
            self.driveOpenFolderChanged.emit()
            return
        self._drive_connection_state = "connecting"; self.driveConnectionStateChanged.emit()
        self.driveOpenFolderChanged.emit()
        self._oauth_thread = DriveConnectThread(self._drive_client_id, self._drive_client_secret,
                                                self._drive_email, self._drive_refresh_token, self)
        self._oauth_thread.connected.connect(self._drive_connected)
        self._oauth_thread.failed.connect(self._drive_connect_failed)
        self._oauth_thread.finished.connect(self._drive_connect_finished)
        self._oauth_thread.start()

    @Slot()
    def refreshDrive(self):
        """Discard a rejected saved token and start a fresh Google sign-in."""
        self._drive_refresh_token = ""
        self._settings.remove("drive/refreshToken")
        self._settings.sync()
        if self._oauth_thread and self._oauth_thread.isRunning():
            self._drive_retry_requested = True
            return
        self.connectDrive()

    @Slot()
    def _drive_connect_finished(self):
        if self._drive_retry_requested:
            self._drive_retry_requested = False
            QTimer.singleShot(0, self.connectDrive)

    @Slot(str, str, str)
    def _drive_connected(self, access_token, refresh_token, email):
        self._drive_access_token = access_token
        self._drive_refresh_token = refresh_token
        self._drive_email = email
        self._settings.setValue("drive/refreshToken", refresh_token)
        self._settings.setValue("drive/email", email)
        self._settings.sync()
        self._drive_connection_state = "connected"
        self.driveConnectionStateChanged.emit(); self.driveAccountChanged.emit()
        self.driveOpenFolderChanged.emit()
        self.reportLog("SUCCESS", f"Google Drive connected as {email or 'Google account'}")

    @Slot(str)
    def _drive_connect_failed(self, message):
        self._drive_connection_state = "failed"; self.driveConnectionStateChanged.emit()
        self.driveOpenFolderChanged.emit()
        self.reportLog("ERROR", f"Google Drive connection failed: {message}")

    @Slot()
    def disconnectDrive(self):
        self._drive_access_token = ""; self._drive_refresh_token = ""
        self._settings.remove("drive/refreshToken")
        self._drive_connection_state = "disconnected"
        self.driveConnectionStateChanged.emit()
        self.driveOpenFolderChanged.emit()
        self.reportLog("INFO", "Google Drive disconnected on this device")

    @Slot()
    def chooseDriveFolder(self):
        if not self.driveConnected or not self._drive_refresh_token:
            self.reportLog("WARNING", "Connect Google Drive before choosing a folder."); return
        try:
            access, refresh = google_drive.refresh_access_token(self._drive_client_id, self._drive_client_secret,
                                                                self._drive_refresh_token)
            self._drive_access_token = access; self._drive_refresh_token = refresh
            self._settings.setValue("drive/refreshToken", refresh)
            folders = google_drive.list_folders(access)
            choices = [("My Drive (root)", "")]
            for folder in folders:
                parent = (folder.get("parents") or [""])[0]
                suffix = f"  · parent {parent[:8]}" if parent else "  · My Drive"
                choices.append((folder.get("name", "Unnamed folder") + suffix, folder["id"]))
            labels = [choice[0] for choice in choices]
            selected, accepted = QInputDialog.getItem(None, "Choose Google Drive folder", "Upload destination:", labels, 0, False)
            if accepted:
                index = labels.index(selected)
                self._drive_folder_path = choices[index][1]
                self._drive_folder_name = "My Drive (root)" if index == 0 else choices[index][0].split("  · parent ")[0].split("  · My Drive")[0]
                self._drive_open_folder_id = self._drive_folder_path
                self._drive_open_folder_available = True
                self._settings.setValue("drive/folderId", self._drive_folder_path)
                self._settings.setValue("drive/folderName", self._drive_folder_name)
                self.driveFolderPathChanged.emit(); self.driveOpenFolderChanged.emit()
        except Exception as exc:
            self.reportLog("ERROR", f"Could not list Google Drive folders: {exc}")
    @Slot()
    def openOutputFolder(self):
        if self._output_path and Path(self._output_path).is_dir():
            QDesktopServices.openUrl(QUrl.fromLocalFile(self._output_path))
    @Slot()
    def openDriveFolder(self):
        if not self.driveOpenFolderAvailable:
            self.reportLog("WARNING", "Connect Google Drive and select a folder or complete an upload first.")
            return
        folder_id = self._drive_open_folder_id
        url = "https://drive.google.com/drive/my-drive" if not folder_id else f"https://drive.google.com/drive/u/0/folders/{folder_id}"
        if not QDesktopServices.openUrl(QUrl(url)):
            self.reportLog("ERROR", "Could not open the Google Drive folder in the system browser.")
    @Slot(bool, bool, bool)
    def saveSettings(self, organized, upload, compress):
        self._settings.setValue("organized", organized); self._settings.setValue("upload", upload); self._settings.setValue("compress", compress)
        self._settings.sync()

    @Slot(bool, bool, bool)
    def saveAndExit(self, organized, upload, compress):
        self.saveSettings(organized, upload, compress)
        self.reportLog("SUCCESS", "Settings and Google Drive sign-in saved")
        QCoreApplication.quit()
    @Slot(str, str)
    def reportLog(self, level, message):
        level = level.upper() if level.upper() in self._VALID_LOG_LEVELS else "ERROR"
        self._log_entries = (self._log_entries + [{"time": datetime.now().astimezone().strftime("%H:%M:%S"), "level": level, "message": str(message)}])[-500:]
        self.logEntriesChanged.emit()
    @Slot()
    def clearLog(self): self._log_entries = []; self.logEntriesChanged.emit()
    @Slot('QVariantList')
    def setHistory(self, entries): self._history_entries = list(entries); self.historyEntriesChanged.emit()


