-- export-objects.lua
-- Reusable exporter module; the CLI entry point is export-objects.lua.
-- Exports the full Roblox instance hierarchy from .rbxl files as structured JSON.
-- Complements export-scripts.lua: scripts are also included (without source by default).
--
-- Usage:
--   lune run export-objects.lua <input.rbxl> [output-dir] [options]
--
-- Options:
--   --mode objects     (default) All instances; scripts show metadata but not Source
--   --mode all         All instances including full script Source code
--   --mode no-scripts  Exclude all Script/LocalScript/ModuleScript instances
--   --filter <Class>   Only include instances of this class (can repeat)
--   --depth <n>        Max recursion depth (default: 50)
--
-- Output:
--   <output-dir>/manifest.json          — Summary + per-service stats
--   <output-dir>/<ServiceName>/<ServiceName>.json — Full object tree per populated service

local roblox = require("@lune/roblox")
local fs     = require("@lune/fs")
local process = require("@lune/process")
local serde  = require("@lune/serde")

-- ============================================================
-- DEFAULTS (overridden by CLI flags)
-- ============================================================
local CONFIG = {
    mode     = "objects",   -- "objects" | "all" | "no-scripts"
    maxDepth = 50,
    filters  = {},          -- If non-empty, only instances matching these ClassName(s)

    services = {
        "Workspace",
        "ServerScriptService",
        "ReplicatedStorage",
        "ServerStorage",
        "StarterPlayer",
        "StarterGui",
        "ReplicatedFirst",
        "StarterPack",
        "Lighting",
        "SoundService",
        "Teams",
        "Players",
        "Chat",
        "TextChatService",
    },

    skipInstances = { "Camera", "Terrain" },
}

local SCRIPT_CLASSES = {
    Script       = true,
    LocalScript  = true,
    ModuleScript = true,
}

-- ============================================================
-- VALUE SERIALIZER  (Roblox datatypes → plain Lua tables)
-- ============================================================
local function serializeValue(value)
    if value == nil then return nil end

    local t = typeof(value)

    if t == "number" then
        -- Avoid NaN / Inf in JSON
        if value ~= value or value == math.huge or value == -math.huge then
            return tostring(value)
        end
        return value
    elseif t == "boolean" then
        return value
    elseif t == "string" then
        return value

    elseif t == "Vector3" then
        return { _type = "Vector3", x = value.X, y = value.Y, z = value.Z }

    elseif t == "Vector2" then
        return { _type = "Vector2", x = value.X, y = value.Y }

    elseif t == "CFrame" then
        local p = value.Position
        local rx, ry, rz = value:ToEulerAnglesXYZ()
        return {
            _type    = "CFrame",
            position = { x = p.X, y = p.Y, z = p.Z },
            rotation_deg = {
                x = math.round(math.deg(rx) * 1000) / 1000,
                y = math.round(math.deg(ry) * 1000) / 1000,
                z = math.round(math.deg(rz) * 1000) / 1000,
            },
        }

    elseif t == "Color3" then
        local r = math.round(value.R * 255)
        local g = math.round(value.G * 255)
        local b = math.round(value.B * 255)
        return {
            _type = "Color3",
            r = r, g = g, b = b,
            hex = string.format("#%02X%02X%02X", r, g, b),
        }

    elseif t == "BrickColor" then
        return { _type = "BrickColor", name = tostring(value) }

    elseif t == "EnumItem" then
        return { _type = "Enum", enumType = tostring(value.EnumType), value = value.Name }

    elseif t == "UDim2" then
        return {
            _type = "UDim2",
            x = { scale = value.X.Scale, offset = value.X.Offset },
            y = { scale = value.Y.Scale, offset = value.Y.Offset },
        }

    elseif t == "UDim" then
        return { _type = "UDim", scale = value.Scale, offset = value.Offset }

    elseif t == "Rect" then
        return {
            _type = "Rect",
            min  = { x = value.Min.X, y = value.Min.Y },
            max  = { x = value.Max.X, y = value.Max.Y },
        }

    elseif t == "NumberRange" then
        return { _type = "NumberRange", min = value.Min, max = value.Max }

    elseif t == "NumberSequence" then
        local kps = {}
        for _, kp in ipairs(value.Keypoints) do
            table.insert(kps, { time = kp.Time, value = kp.Value, envelope = kp.Envelope })
        end
        return { _type = "NumberSequence", keypoints = kps }

    elseif t == "ColorSequence" then
        local kps = {}
        for _, kp in ipairs(value.Keypoints) do
            local c = kp.Value
            table.insert(kps, {
                time  = kp.Time,
                color = { r = math.round(c.R * 255), g = math.round(c.G * 255), b = math.round(c.B * 255) },
            })
        end
        return { _type = "ColorSequence", keypoints = kps }

    elseif t == "Instance" then
        -- Reference — just capture identity, never recurse (avoids circular refs)
        return { _type = "InstanceRef", name = value.Name, class = value.ClassName }

    else
        local ok, str = pcall(tostring, value)
        return ok and str or nil
    end
end

-- ============================================================
-- PROPERTY MAP  (class → list of property names to try)
-- Organized from most-specific to base class; pcall protects every read.
-- ============================================================
local PROPERTY_MAP = {
    -- ── Geometry ─────────────────────────────────────────────
    BasePart = {
        "Size", "Position", "CFrame",
        "Anchored", "CanCollide", "CastShadow", "Massless", "Locked",
        "Material", "Color", "BrickColor", "Transparency", "Reflectance",
        "CollisionGroupId", "RenderFidelity", "CollisionFidelity",
    },
    Part              = { "Shape" },
    MeshPart          = { "MeshId", "TextureID" },
    SpecialMesh       = { "MeshType", "MeshId", "TextureId", "Scale", "Offset" },
    UnionOperation    = { "UsePartColor" },
    TrussPart         = { "Style" },
    WedgePart         = {},
    CornerWedgePart   = {},
    SpawnLocation     = { "Neutral", "AllowTeamChangeOnTouch", "Duration", "TeamColor" },
    Seat              = { "Disabled" },
    VehicleSeat       = { "Disabled", "MaxSpeed", "SteerFloat", "ThrottleFloat" },

    -- ── Models / hierarchy ────────────────────────────────────
    Model             = { "LevelOfDetail" },
    Folder            = {},
    Configuration     = {},

    -- ── Scripts ───────────────────────────────────────────────
    Script            = { "Disabled", "RunContext" },
    LocalScript       = { "Disabled" },
    ModuleScript      = {},

    -- ── Remotes & Bindables ───────────────────────────────────
    RemoteEvent       = {},
    RemoteFunction    = {},
    BindableEvent     = {},
    BindableFunction  = {},

    -- ── Value objects ─────────────────────────────────────────
    StringValue       = { "Value" },
    IntValue          = { "Value" },
    NumberValue       = { "Value" },
    BoolValue         = { "Value" },
    Vector3Value      = { "Value" },
    CFrameValue       = { "Value" },
    Color3Value       = { "Value" },
    ObjectValue       = { "Value" },  -- serialized as InstanceRef

    -- ── Humanoid / Characters ─────────────────────────────────
    Humanoid          = {
        "MaxHealth", "Health", "WalkSpeed", "JumpPower", "AutoRotate",
        "DisplayName", "NameDisplayDistance", "HealthDisplayDistance",
        "HipHeight", "UseJumpPower", "RigType",
    },
    HumanoidDescription = {
        "HatAccessory", "HairAccessory", "FaceAccessory",
        "BodyTypeScale", "HeadScale", "HeightScale", "ProportionScale",
        "BackAccessory", "FrontAccessory", "NeckAccessory", "ShouldersAccessory",
        "WaistAccessory",
    },
    Animator          = {},
    AnimationTrack    = {},
    Animation         = { "AnimationId" },

    -- ── Audio ─────────────────────────────────────────────────
    Sound             = {
        "SoundId", "Volume", "Looped", "Playing", "PlaybackSpeed",
        "RollOffMaxDistance", "RollOffMinDistance", "RollOffMode", "TimePosition",
    },
    SoundGroup        = { "Volume" },
    EqualizerSoundEffect   = { "HighGain", "MidGain", "LowGain", "Enabled" },
    ReverbSoundEffect      = { "DecayTime", "Density", "Diffusion", "DryLevel", "WetLevel", "Enabled" },
    DistortionSoundEffect  = { "Level", "Enabled" },
    EchoSoundEffect        = { "Delay", "Feedback", "DryLevel", "WetLevel", "Enabled" },

    -- ── Lighting & FX ─────────────────────────────────────────
    Lighting          = {
        "Ambient", "Brightness", "ColorShift_Bottom", "ColorShift_Top",
        "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
        "ExposureCompensation", "FogColor", "FogEnd", "FogStart",
        "GlobalShadows", "OutdoorAmbient", "ShadowSoftness",
        "ClockTime", "GeographicLatitude", "Technology",
    },
    Atmosphere        = { "Color", "Decay", "Density", "Glare", "Haze", "Offset" },
    Sky               = {
        "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp",
        "SunTextureId", "MoonTextureId", "CelestialBodiesShown",
    },
    BloomEffect       = { "Enabled", "Intensity", "Size", "Threshold" },
    ColorCorrectionEffect = { "Enabled", "Brightness", "Contrast", "Saturation", "TintColor" },
    SunRaysEffect     = { "Enabled", "Intensity", "Spread" },
    DepthOfFieldEffect = { "Enabled", "FarIntensity", "FocusDistance", "InFocusRadius", "NearIntensity" },
    PointLight        = { "Brightness", "Color", "Range", "Enabled", "Shadows" },
    SpotLight         = { "Brightness", "Color", "Range", "Angle", "Enabled", "Shadows", "Face" },
    SurfaceLight      = { "Brightness", "Color", "Range", "Angle", "Enabled", "Shadows", "Face" },

    -- ── Surfaces / appearance ─────────────────────────────────
    Decal             = { "Texture", "Transparency", "Color3", "Face", "ZIndex" },
    Texture           = {
        "Texture", "Transparency", "Color3", "Face",
        "StudsPerTileU", "StudsPerTileV", "OffsetStudsU", "OffsetStudsV",
    },
    SurfaceAppearance = { "AlphaMode", "ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap" },

    -- ── Constraints & physics ─────────────────────────────────
    WeldConstraint       = { "Enabled" },
    RigidConstraint      = { "Enabled" },
    NoCollisionConstraint = { "Enabled" },
    HingeConstraint      = { "ActuatorType", "Enabled", "LimitsEnabled" },
    BallSocketConstraint = { "Enabled", "LimitsEnabled" },
    CylindricalConstraint = { "ActuatorType", "Enabled", "LimitsEnabled" },
    RopeConstraint       = { "Length", "Thickness", "Enabled", "Restitution" },
    Motor6D              = { "MaxVelocity", "CurrentAngle", "DesiredAngle" },
    BodyPosition         = { "MaxForce", "Position", "P", "D" },
    BodyVelocity         = { "MaxForce", "Velocity", "P" },
    BodyAngularVelocity  = { "MaxTorque", "AngularVelocity", "P" },
    BodyGyro             = { "MaxTorque", "P", "D" },
    LinearVelocity       = { "MaxForce", "VelocityConstraintMode", "Enabled" },
    VectorForce          = { "Force", "Enabled", "RelativeTo" },

    -- ── Workspace ─────────────────────────────────────────────
    Workspace         = {
        "Gravity", "StreamingEnabled", "StreamingMinRadius",
        "StreamingTargetRadius", "FallenPartsDestroyHeight",
        "SignalBehavior",
    },

    -- ── Teams ─────────────────────────────────────────────────
    Team              = { "AutoAssignable", "TeamColor" },

    -- ── GUI – Base ────────────────────────────────────────────
    GuiBase = {
        "Position", "Size", "AnchorPoint",
        "BackgroundColor3", "BackgroundTransparency",
        "BorderColor3", "BorderSizePixel",
        "Visible", "ZIndex", "LayoutOrder",
        "SizeConstraint", "AutomaticSize",
    },
    ScreenGui         = {
        "DisplayOrder", "Enabled", "IgnoreGuiInset",
        "ResetOnSpawn", "ZIndexBehavior",
    },
    Frame             = {},
    ScrollingFrame    = {
        "CanvasSize", "ScrollBarThickness", "ScrollingEnabled",
        "HorizontalScrollBarInset", "VerticalScrollBarInset",
    },
    ViewportFrame     = { "CurrentCamera", "Ambient", "LightColor", "LightDirection" },
    BillboardGui      = {
        "Size", "StudsOffset", "AlwaysOnTop",
        "Enabled", "MaxDistance", "LightInfluence",
    },
    SurfaceGui        = {
        "Face", "SizingMode", "CanvasSize", "AlwaysOnTop",
        "Enabled", "PixelsPerStud", "ZOffset", "LightInfluence",
    },
    TextLabel         = {
        "Text", "TextColor3", "TextSize", "Font",
        "TextWrapped", "TextXAlignment", "TextYAlignment",
        "TextTransparency", "TextScaled", "RichText",
        "LineHeight", "MaxVisibleGraphemes",
    },
    TextButton        = {
        "Text", "TextColor3", "TextSize", "Font",
        "TextWrapped", "AutoButtonColor", "Modal",
    },
    TextBox           = {
        "Text", "PlaceholderText", "PlaceholderColor3",
        "TextColor3", "TextSize", "Font",
        "ClearTextOnFocus", "MultiLine",
    },
    ImageLabel        = { "Image", "ImageColor3", "ImageTransparency", "ScaleType" },
    ImageButton       = { "Image", "ImageColor3", "ImageTransparency", "ScaleType", "AutoButtonColor" },

    -- ── GUI – Layout ──────────────────────────────────────────
    UIListLayout      = {
        "FillDirection", "HorizontalAlignment", "VerticalAlignment",
        "SortOrder", "Padding", "ItemLineAlignment",
    },
    UIGridLayout      = {
        "CellSize", "CellPadding", "FillDirection",
        "HorizontalAlignment", "VerticalAlignment", "SortOrder",
    },
    UITableLayout     = { "FillEmptySpaceColumns", "FillEmptySpaceRows", "SortOrder" },
    UICorner          = { "CornerRadius" },
    UIPadding         = { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" },
    UIStroke          = { "Color", "Thickness", "Transparency", "ApplyStrokeMode" },
    UIAspectRatioConstraint = { "AspectRatio", "AspectType", "DominantAxis" },
    UIScale           = { "Scale" },
    UITextSizeConstraint = { "MaxTextSize", "MinTextSize" },
    UISizeConstraint  = { "MaxSize", "MinSize" },
    UIGradient        = { "Color", "Rotation", "Transparency", "Enabled", "Offset" },

    -- ── Interaction ───────────────────────────────────────────
    ProximityPrompt   = {
        "ActionText", "ObjectText", "HoldDuration",
        "MaxActivationDistance", "Enabled", "RequiresLineOfSight",
        "Style", "KeyboardKeyCode", "GamepadKeyCode",
    },
    ClickDetector     = { "MaxActivationDistance" },
    DragDetector      = { "DragStyle", "MaxDragAngle", "MaxDragTranslation", "Enabled" },
    SelectionBox      = { "Color3", "LineThickness", "SurfaceTransparency" },
    SelectionSphere   = { "Color3", "SurfaceTransparency" },

    -- ── Terrain-related (non-terrain itself) ──────────────────
    TerrainRegion     = {},

    -- ── Tween / animation ─────────────────────────────────────
    TweenService      = {},
    Tween             = {},
}

-- Base-class inheritance table for property lookup chaining
local BASE_CLASSES = {
    Part            = "BasePart",
    MeshPart        = "BasePart",
    UnionOperation  = "BasePart",
    TrussPart       = "BasePart",
    WedgePart       = "BasePart",
    CornerWedgePart = "BasePart",
    SpawnLocation   = "BasePart",
    Seat            = "BasePart",
    VehicleSeat     = "BasePart",
    TextLabel       = "GuiBase",
    TextButton      = "GuiBase",
    TextBox         = "GuiBase",
    ImageLabel      = "GuiBase",
    ImageButton     = "GuiBase",
    Frame           = "GuiBase",
    ScrollingFrame  = "GuiBase",
    ViewportFrame   = "GuiBase",
}

local propertyListCache = {}

local function buildPropertyList(className)
    local cached = propertyListCache[className]
    if cached then return cached end

    local seen  = {}
    local props = {}
    local function add(list)
        if not list then return end
        for _, p in ipairs(list) do
            if not seen[p] then seen[p] = true; table.insert(props, p) end
        end
    end
    add(PROPERTY_MAP[className])
    local base = BASE_CLASSES[className]
    if base then add(PROPERTY_MAP[base]) end
    propertyListCache[className] = props
    return props
end

local function extractProperties(instance)
    local propNames = buildPropertyList(instance.ClassName)
    if #propNames == 0 then return {} end

    local result = {}
    for _, name in ipairs(propNames) do
        local ok, raw = pcall(function() return instance[name] end)
        if ok and raw ~= nil then
            local serialized = serializeValue(raw)
            if serialized ~= nil then
                result[name] = serialized
            end
        end
    end
    return result
end

-- ============================================================
-- TREE BUILDER
-- ============================================================
local stats = {
    totalNodes   = 0,
    scripts      = 0,
    classCounts  = {},
    errors       = {},
}

local function shouldSkip(instance)
    for _, name in ipairs(CONFIG.skipInstances) do
        if instance.Name == name or instance.ClassName == name then return true end
    end
    return false
end

local function passesFilter(instance)
    if #CONFIG.filters == 0 then return true end
    for _, f in ipairs(CONFIG.filters) do
        if instance.ClassName == f then return true end
    end
    return false
end

local function buildTree(instance, depth)
    depth = depth or 0
    if depth > CONFIG.maxDepth then return nil end
    if shouldSkip(instance) then return nil end

    local isScriptInstance = SCRIPT_CLASSES[instance.ClassName] == true

    -- Mode: no-scripts → skip script nodes entirely
    if CONFIG.mode == "no-scripts" and isScriptInstance then return nil end

    -- Mode filter
    if not passesFilter(instance) then
        -- Still recurse into containers even if they don't match the filter
        local children = {}
        for _, child in ipairs(instance:GetChildren()) do
            local n = buildTree(child, depth + 1)
            if n then table.insert(children, n) end
        end
        if #children > 0 then
            -- Return a slim container node
            return {
                name     = instance.Name,
                class    = instance.ClassName,
                children = children,
            }
        end
        return nil
    end

    local node = {
        name       = instance.Name,
        class      = instance.ClassName,
        properties = extractProperties(instance),
        children   = {},
    }

    -- In "objects" mode, strip Source from scripts
    if isScriptInstance then
        stats.scripts = stats.scripts + 1
        if CONFIG.mode == "objects" then
            node.properties.Source = nil
            node.isScript = true
        end
    end

    stats.totalNodes = stats.totalNodes + 1
    stats.classCounts[instance.ClassName] = (stats.classCounts[instance.ClassName] or 0) + 1

    for _, child in ipairs(instance:GetChildren()) do
        local childNode = buildTree(child, depth + 1)
        if childNode then
            table.insert(node.children, childNode)
        end
    end

    return node
end

-- ============================================================
-- UTILITIES
-- ============================================================
local function sanitize(name)
    return name:gsub("[^%w%-%_%.%s]", "_")
               :gsub("%s+", "_")
               :gsub("_+", "_")
               :gsub("^_", "")
               :gsub("_$", "")
end

local function ensureDir(path)
    pcall(function() fs.writeDir(path) end)
end

local function basename(path)
    local name = path:match("([^/\\]+)$") or path
    return name:match("(.+)%..+$") or name
end

local function writeJson(path, value)
    local ok, err = pcall(function()
        fs.writeFile(path, serde.encode("json", value, true))
    end)
    if not ok then
        table.insert(stats.errors, "Failed to write " .. path .. ": " .. tostring(err))
        return false
    end
    return true
end

-- ============================================================
-- CLI ARG PARSER
-- ============================================================
local function parseArgs(args)
    local inputPath = nil
    local outputDir = nil
    local i = 1
    while i <= #args do
        local a = args[i]
        if a == "--mode" and args[i + 1] then
            CONFIG.mode = args[i + 1]; i = i + 2
        elseif a:sub(1, 7) == "--mode=" then
            CONFIG.mode = a:sub(8); i = i + 1
        elseif a == "--depth" and args[i + 1] then
            CONFIG.maxDepth = tonumber(args[i + 1]) or CONFIG.maxDepth; i = i + 2
        elseif a:sub(1, 8) == "--depth=" then
            CONFIG.maxDepth = tonumber(a:sub(9)) or CONFIG.maxDepth; i = i + 1
        elseif a == "--filter" and args[i + 1] then
            table.insert(CONFIG.filters, args[i + 1]); i = i + 2
        elseif a:sub(1, 9) == "--filter=" then
            table.insert(CONFIG.filters, a:sub(10)); i = i + 1
        elseif a:sub(1, 2) ~= "--" then
            if not inputPath then inputPath = a
            elseif not outputDir then outputDir = a
            end
            i = i + 1
        else
            i = i + 1
        end
    end
    return inputPath, outputDir
end

-- ============================================================
-- MAIN
-- ============================================================
local function main(sharedDataModel, sharedInputPath, sharedOutputDir, sharedMode)
    local inputPath, outputDir
    if sharedDataModel then
        inputPath = sharedInputPath
        outputDir = sharedOutputDir
        CONFIG.mode = sharedMode or "objects"
    else
        inputPath, outputDir = parseArgs(process.args)
    end

    if not inputPath then
        print("Roblox Object Exporter  (Lune 0.9+)")
        print("=====================================")
        print("Usage:")
        print("  lune run export-objects.lua <input.rbxl> [output-dir] [options]")
        print("")
        print("Options:")
        print("  --mode objects      (default) Hierarchy + properties, no script Source")
        print("  --mode all          Full hierarchy including script Source")
        print("  --mode no-scripts   Exclude all Script/LocalScript/ModuleScript nodes")
        print("  --filter <Class>    Only include instances of this ClassName (repeatable)")
        print("  --depth <n>         Max recursion depth (default: 50)")
        print("")
        print("Examples:")
        print("  lune run export-objects.lua MyGame.rbxl")
        print("  lune run export-objects.lua MyGame.rbxl my-folder --mode all")
        print("  lune run export-objects.lua MyGame.rbxl --filter Part --filter MeshPart")
        return
    end

    if not outputDir then
        outputDir = sanitize(basename(inputPath)) .. "-objects"
    end

    local validModes = { objects = true, all = true, ["no-scripts"] = true }
    if not validModes[CONFIG.mode] then
        print("✗ Unknown mode: " .. CONFIG.mode .. "  (valid: objects | all | no-scripts)")
        return
    end

    print("🔍 Roblox Object Exporter")
    print("==========================")
    print(string.format("Input:     %s", inputPath))
    print(string.format("Output:    %s/", outputDir))
    print(string.format("Mode:      %s", CONFIG.mode))
    print(string.format("Max depth: %d", CONFIG.maxDepth))
    if #CONFIG.filters > 0 then
        print(string.format("Filter:    %s", table.concat(CONFIG.filters, ", ")))
    end
    print()

    -- Read file
    local dataModel = sharedDataModel
    if not dataModel then
        local fileContent
        local ok, err = pcall(function() fileContent = fs.readFile(inputPath) end)
        if not ok then
            print("✗ Cannot read file: " .. tostring(err))
            return
        end

        -- Deserialize
        ok, err = pcall(function() dataModel = roblox.deserializePlace(fileContent) end)
        if not ok then
            print("✗ Cannot deserialize place: " .. tostring(err))
            return
        end
    end

    ensureDir(outputDir)

    local manifest = {
        meta = {
            sourceFile  = inputPath,
            exportDate  = os.date("%Y-%m-%d %H:%M:%S"),
            mode        = CONFIG.mode,
            maxDepth    = CONFIG.maxDepth,
            filters     = CONFIG.filters,
            exporter    = "roblox-object-exporter v2.0",
            companion   = "export-scripts.lua (for .lua file extraction)",
        },
        services = {},
        stats    = {},
    }

    local totalServices = 0

    for _, serviceName in ipairs(CONFIG.services) do
        local service = dataModel:FindFirstChild(serviceName)
        if service then
            print(string.format("📁 %s ...", serviceName))

            local serviceData = {
                name       = serviceName,
                class      = service.ClassName,
                properties = extractProperties(service),
                children   = {},
            }

            for _, child in ipairs(service:GetChildren()) do
                local node = buildTree(child, 0)
                if node then
                    table.insert(serviceData.children, node)
                end
            end

            -- Skip empty services so no empty category folders are produced.
            if #serviceData.children > 0 then
                local serviceDir = outputDir .. "/" .. sanitize(serviceName)
                ensureDir(serviceDir)
                local fileName = sanitize(serviceName) .. ".json"
                local outFile = serviceDir .. "/" .. fileName
                if writeJson(outFile, serviceData) then
                    print(string.format("   ✓ %d top-level nodes → %s", #serviceData.children, outFile))
                    table.insert(manifest.services, {
                        name          = serviceName,
                        class         = service.ClassName,
                        topLevelNodes = #serviceData.children,
                        file          = sanitize(serviceName) .. "/" .. fileName,
                    })
                    totalServices = totalServices + 1
                else
                    print(string.format("   ✗ Write failed for %s", outFile))
                end
            else
                print("   - No objects exported; category omitted")
            end
        end
    end

    -- Compute top-10 classes for manifest
    local classEntries = {}
    for cls, cnt in pairs(stats.classCounts) do
        table.insert(classEntries, { class = cls, count = cnt })
    end
    table.sort(classEntries, function(a, b) return a.count > b.count end)
    local top10 = {}
    for i = 1, math.min(10, #classEntries) do
        table.insert(top10, classEntries[i])
    end

    manifest.stats = {
        totalNodes       = stats.totalNodes,
        scriptsFound     = stats.scripts,
        servicesExported = totalServices,
        uniqueClasses    = #classEntries,
        topClasses       = top10,
        errors           = stats.errors,
    }

    writeJson(outputDir .. "/manifest.json", manifest)

    -- ── Summary ──────────────────────────────────────────────
    print("\n📊 Export Summary")
    print("==================")
    print(string.format("Services exported : %d", totalServices))
    print(string.format("Nodes exported    : %d", stats.totalNodes))
    print(string.format("Scripts found     : %d", stats.scripts))
    print(string.format("Unique classes    : %d", #classEntries))

    if #classEntries > 0 then
        print("\nTop classes:")
        for i = 1, math.min(10, #classEntries) do
            local e = classEntries[i]
            print(string.format("  %-35s %d", e.class, e.count))
        end
        if #classEntries > 10 then
            print(string.format("  … and %d more", #classEntries - 10))
        end
    end

    if #stats.errors > 0 then
        print(string.format("\n⚠️  Errors: %d", #stats.errors))
        for _, e in ipairs(stats.errors) do print("  " .. e) end
    end

    print(string.format("\n✅ Done: %s/", outputDir))
    print(string.format("   manifest.json + %d service file(s)", totalServices))
end

return {
    run = main,
    runCli = function() main() end,
}
