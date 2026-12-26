# Roblox Script Exporter frontend

Run from repository root after installing `../requirements.txt`:

```powershell
python Roblox_Exporter_Frontend\main.py
```

`backend/controller.py` is the PySide6/QML bridge. It launches the retained Lune scripts with QProcess, streams output, supports cancellation, and finalizes local output manifests and optional ZIP archives. See the root README and TEST_RESULTS for tested and unsupported features.
