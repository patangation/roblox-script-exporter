# Roblox Script Exporter desktop app

A Windows desktop shell for the repository's existing Lune exporters. The QML interface lives in `Roblox_Exporter_Frontend/`; the PySide6 controller launches the bundled Lune executable without blocking the UI.

## Current capabilities

- Script export, object/property JSON export, and individual binary `.rbxm` export for every `Model` instance in an `.rbxl` place.
- Export All runs script, object, and model exporters sequentially.
- Output is created beside the place as `<place>-export` by default, or under the selected output directory. Existing export directories are never overwritten; a numeric suffix is chosen.
- Creates `scripts`, `objects`, `models`, `metadata`, and `logs` directories. Writes `metadata/manifest.json` with observed script/JSON counts and timestamp, and `logs/export.log`.
- Optional ZIP upload, process output in the UI, cancellation, output folder opening, output permission/free-space checks.
- Google Drive desktop OAuth with PKCE, account email hint/display, Drive folder selection, and resumable uploads. Uncompressed exports keep their folder hierarchy inside a new Drive folder; ZIP archives and standalone files upload directly into the selected folder.
- Original place file is read only.

## Known unsupported or unverified features

- `.rbxlx` is rejected until compatibility is verified against bundled Lune 0.9.3.
- Google Drive requires the user to enable Drive API and create a Desktop OAuth client in Google Cloud. Enter its client ID and client secret in the Drive panel; the app does not include shared credentials.
- Drive credentials and tokens are stored in the current Windows user’s QSettings store. Disconnect removes the saved refresh token from this device.
- The current object exporter’s JSON format does not include a per-node original instance path or Roblox attributes. The manifest therefore reports source file and actual aggregate counts, not paths/attributes. Properties are limited to what the existing exporter serializes.
- PyInstaller packaging is configured but must be built and smoke-tested on Windows before distribution.

## Run from source

1. Install 64-bit Python 3.10+ and ensure the bundled `lune.exe` runs on the target Windows version.
2. In PowerShell, from the repository root:

   ```powershell
   py -m venv .venv
   .\.venv\Scripts\Activate.ps1
   py -m pip install -r requirements.txt
   py Roblox_Exporter_Frontend\main.py
   ```

3. Select an `.rbxl`, optionally select output, then choose Scripts, Objects, Models, or All. For Drive upload, enter the Desktop OAuth client ID and client secret, optionally enter the Gmail account hint, connect, and select a destination folder.

## Google Drive setup

In Google Cloud, enable the Drive API, configure the OAuth consent screen, and create an OAuth client whose application type is **Desktop app**. Add the Google account as a test user if the consent screen is still in testing. Paste the client ID into the Drive panel; the Gmail field is used as Google's account hint and is updated to the signed-in address. The app uses Google's installed-app loopback OAuth flow with PKCE. It requests `drive.file`, `drive.metadata.readonly`, and `userinfo.email` to upload exports, list destination folders, and show the signed-in account. See Google's [desktop OAuth guide](https://developers.google.com/identity/protocols/oauth2/native-app) and [Drive scopes guide](https://developers.google.com/workspace/drive/api/guides/api-specific-auth).

## Portable Windows folder build

```powershell
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe build_windows.py
```

The portable application folder is placed at `dist-portable\RobloxScriptExporter`. Copy the entire folder to the target machine and run `RobloxScriptExporter.exe` inside it; do not move the EXE by itself. It includes the PySide6/QML frontend, Lune, and the Lua exporters, so Python does not need to be installed on the target machine. The build uses `Roblox_Exporter_Frontend\logo.ico` and temporary spec/work directories, does not reuse a stale root-level `.spec` file, and leaves previous build output untouched. Test launch and a sample export on a clean Windows machine before release.

## Repository layout

- `Roblox_Exporter_Frontend/`: QML views, components, icon, Python entry point, and backend controller.
- `export-all.lua`: runs script, object, and model exports after one place-file deserialization. The `*-lib.lua` modules also back the standalone exporter commands.
- `lune.exe`, `rokit.toml`, `LICENSE`: retained original toolchain and license.
- `build_windows.py`: PyInstaller build entry point.

## Verification

See `TEST_RESULTS.md`. No Roblox place fixture or Google OAuth configuration is included, so end-to-end extraction and cloud tests require user-provided fixtures/configuration.
