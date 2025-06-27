# Examples

This directory contains example usage and configuration files for the Roblox Script Exporter.

## Basic Usage Examples

### Export a single game file
```bash
lune run export-scripts.lua MyGame.rbxl
```

### Export with custom output directory
```bash
lune run export-scripts.lua MyGame.rbxl exported-code
```

### Windows PowerShell
```powershell
lune run export-scripts.lua "C:\Games\MyProject.rbxl" "C:\Exports\MyProject-Code"
```

### macOS/Linux
```bash
lune run export-scripts.lua ~/Games/MyProject.rbxl ~/Exports/MyProject-Code
```

## Configuration Examples

### Custom Service Priority
Modify the `CONFIG.services` array in `export-scripts.lua`:

```lua
services = {
    "ServerScriptService",    -- Server-side logic first
    "ReplicatedStorage",      -- Shared modules
    "StarterPlayer",          -- Client scripts
    "ServerStorage",          -- Server-only assets
    "ReplicatedFirst",        -- Loading scripts
    "Workspace",              -- World scripts (if any)
}
```

### Custom File Extensions
Modify the `CONFIG.extensions` table:

```lua
extensions = {
    Script = ".server.lua",
    LocalScript = ".client.lua", 
    ModuleScript = ".lua"
}
```

### Skip Additional Instances
Add to `CONFIG.skipInstances`:

```lua
skipInstances = {
    "Camera",
    "Terrain",
    "SpawnLocation",        -- Skip spawn points
    "ScreenGui",           -- Skip UI instances
    "RemoteEvent",         -- Skip remote objects
}
```

## Batch Processing Example

Create a batch script to process multiple files:

### Windows Batch (process-all.bat)
```bat
@echo off
echo Processing Roblox place files...

for %%f in (*.rbxl) do (
    echo Exporting %%f...
    lune run export-scripts.lua "%%f"
)

echo All files processed!
pause
```

### PowerShell (process-all.ps1)
```powershell
Write-Host "Processing Roblox place files..."

Get-ChildItem -Filter "*.rbxl" | ForEach-Object {
    Write-Host "Exporting $($_.Name)..."
    lune run export-scripts.lua $_.FullName
}

Write-Host "All files processed!" -ForegroundColor Green
```

### Bash/Zsh (process-all.sh)
```bash
#!/bin/bash
echo "Processing Roblox place files..."

for file in *.rbxl; do
    if [ -f "$file" ]; then
        echo "Exporting $file..."
        lune run export-scripts.lua "$file"
    fi
done

echo "All files processed!"
```

## Integration Examples

### GitHub Actions Workflow
Create `.github/workflows/export-scripts.yml`:

```yaml
name: Export Roblox Scripts

on:
  push:
    paths:
      - '*.rbxl'
  pull_request:
    paths:
      - '*.rbxl'

jobs:
  export:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Install Lune
        run: |
          curl -fsSL https://github.com/lune-org/lune/releases/latest/download/lune-linux-x86_64.zip -o lune.zip
          unzip lune.zip
          chmod +x lune
          sudo mv lune /usr/local/bin/
      
      - name: Export Scripts
        run: |
          for file in *.rbxl; do
            if [ -f "$file" ]; then
              lune run export-scripts.lua "$file"
            fi
          done
      
      - name: Commit exported scripts
        run: |
          git config --local user.email "action@github.com"
          git config --local user.name "GitHub Action"
          git add *-scripts/
          git diff --staged --quiet || git commit -m "Auto-export scripts from .rbxl files"
          git push
```

### VS Code Task
Add to `.vscode/tasks.json`:

```json
{
    "version": "2.0.0",
    "tasks": [
        {
            "label": "Export Roblox Scripts",
            "type": "shell",
            "command": "lune",
            "args": ["run", "export-scripts.lua", "${input:rbxlFile}"],
            "group": "build",
            "presentation": {
                "echo": true,
                "reveal": "always",
                "focus": false,
                "panel": "shared"
            },
            "problemMatcher": []
        }
    ],
    "inputs": [
        {
            "id": "rbxlFile",
            "description": "Select .rbxl file to export",
            "type": "pickString",
            "options": [
                "MyGame.rbxl",
                "TestPlace.rbxl"
            ]
        }
    ]
}
```

## Output Structure Examples

### Small Project
```
MyGame-scripts/
├── project-info.lua
├── ServerScriptService/
│   └── MainScript.server.lua
├── ReplicatedStorage/
│   ├── Config.lua
│   └── Utils.lua
└── StarterPlayer/
    └── StarterPlayerScripts/
        └── ClientMain.client.lua
```

### Complex Project with Nested Scripts
```
ComplexGame-scripts/
├── project-info.lua
├── ServerScriptService/
│   ├── GameServer.server.lua
│   ├── Services/
│   │   ├── PlayerService.lua
│   │   ├── DataService.lua
│   │   └── EconomyService.lua
│   └── Libraries/
│       ├── Signal.lua
│       └── Promise.lua
├── ReplicatedStorage/
│   ├── Shared/
│   │   ├── Constants.lua
│   │   ├── Types.lua
│   │   └── NetworkProtocol.lua
│   ├── Packages/
│   │   ├── Roact.lua
│   │   ├── Roact_contents/         # Nested scripts
│   │   │   ├── Component.lua
│   │   │   └── createElement.lua
│   │   └── Rodux.lua
│   └── Assets/
│       └── GameAssets.lua
└── StarterPlayer/
    └── StarterPlayerScripts/
        ├── ClientApp.client.lua
        └── Controllers/
            ├── InputController.lua
            ├── UIController.lua
            └── SoundController.lua
```

## Error Handling Examples

### Common Error Scenarios

1. **File Not Found**
   ```
   Error: Could not read file: MyGame.rbxl
   Solution: Check file path and permissions
   ```

2. **Invalid .rbxl File**
   ```
   Error: Failed to deserialize place file
   Solution: Verify file isn't corrupted, try opening in Roblox Studio
   ```

3. **Permission Denied**
   ```
   Error: Permission denied creating directory
   Solution: Run with appropriate permissions or choose different output location
   ```

4. **Disk Space**
   ```
   Error: No space left on device  
   Solution: Free up disk space or choose different output location
   ```

## Tips and Best Practices

1. **Large Files**: For very large .rbxl files, expect longer processing times
2. **Memory Usage**: The script loads the entire place file into memory
3. **Nested Scripts**: Pay attention to `_contents` folders for complex hierarchies
4. **Version Control**: Add `*-scripts/` to .gitignore if you don't want exported scripts in git
5. **File Names**: Special characters in script names are automatically sanitized

## Troubleshooting

### Performance Issues
- **Large Projects**: Consider selective export by modifying CONFIG
- **Memory**: Close other applications when processing very large files
- **Storage**: Ensure adequate free space (exported files can be 2-3x source size)

### Output Issues
- **Missing Scripts**: Check if they're in services not listed in CONFIG
- **Empty Folders**: Normal behavior - empty folders aren't created
- **Weird Names**: Script names are sanitized for filesystem compatibility
