# -*- mode: python ; coding: utf-8 -*-


a = Analysis(
    ['C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/Roblox_Exporter_Frontend/main.py'],
    pathex=[],
    binaries=[('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/lune.exe', '.')],
    datas=[('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/Roblox_Exporter_Frontend', 'Roblox_Exporter_Frontend'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-scripts.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-objects.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-models.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-all.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-scripts-lib.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-objects-lib.lua', '.'), ('C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/export-models-lib.lua', '.')],
    hiddenimports=[],
    hookspath=[],
    hooksconfig={},
    runtime_hooks=[],
    excludes=[],
    noarchive=False,
    optimize=0,
)
pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name='RobloxScriptExporter',
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=True,
    console=False,
    disable_windowed_traceback=False,
    argv_emulation=False,
    target_arch=None,
    codesign_identity=None,
    entitlements_file=None,
    icon=['C:/Users/Admin/OneDrive/文档/GitHub/roblox-script-exporter/Roblox_Exporter_Frontend/logo.ico'],
)
coll = COLLECT(
    exe,
    a.binaries,
    a.datas,
    strip=False,
    upx=True,
    upx_exclude=[],
    name='RobloxScriptExporter',
)
