# Verification results

Environment: Windows workspace, 2026-12-25.

- Bundled Lune starts and reports version `0.11.2`.
- Both retained Luau scripts start through `lune run` and print their usage help.
- Python compilation and PySide6/QML launch were blocked: Windows `py` launcher is unavailable and the `python.exe` app alias could not be accessed.
- No Roblox place fixture is included, so `.rbxl`/`.rbxlx` extraction, duplicate instance names, large-file progress/cancellation, and generated ZIP contents were not exercised end to end.
- `.rbxlx` is explicitly rejected pending compatibility verification.
- Individual binary `.rbxm` model export is implemented with Lune's `roblox.serializeModel`; end-to-end export still needs a user-provided `.rbxl` fixture.
- Google Drive desktop OAuth/PKCE, account hint, folder listing, and resumable upload are implemented but not authorized or tested because no Google OAuth client is configured in this environment.
- PyInstaller portable build is configured but not built or smoke-tested.
- `rokit.toml` declares Lune 0.9.3 while the retained executable reports 0.11.2. This existing version mismatch is preserved and noted for maintainers.
