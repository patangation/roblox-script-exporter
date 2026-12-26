from pathlib import Path
import sys
import tempfile
import PyInstaller.__main__

root = Path(__file__).resolve().parent
front = root / "Roblox_Exporter_Frontend"
icon = front / "logo.ico"
console_build = "--console" in sys.argv[1:]
if not icon.is_file():
    raise FileNotFoundError(f"Windows icon is missing: {icon}")

with tempfile.TemporaryDirectory(prefix="RobloxScriptExporter-pyinstaller-") as temp_dir:
    temp_path = Path(temp_dir)
    specpath = temp_path / "spec"
    specpath.mkdir()

    PyInstaller.__main__.run([
        str(front / "main.py"), "--noconfirm", "--clean", "--console" if console_build else "--windowed", "--onedir",
        "--name", "RobloxScriptExporter", "--icon", str(icon), "--contents-directory", ".",
        "--add-data", f"{front};Roblox_Exporter_Frontend",
        "--add-data", f"{root / 'export-scripts.lua'};.",
        "--add-data", f"{root / 'export-objects.lua'};.",
        "--add-data", f"{root / 'export-models.lua'};.",
        "--add-data", f"{root / 'export-all.lua'};.",
        "--add-data", f"{root / 'export-scripts-lib.lua'};.",
        "--add-data", f"{root / 'export-objects-lib.lua'};.",
        "--add-data", f"{root / 'export-models-lib.lua'};.",
        "--add-binary", f"{root / 'lune.exe'};.",
        "--distpath", str(root / "dist-portable"),
        "--specpath", str(specpath),
        "--workpath", str(temp_path / "work"),
    ])







