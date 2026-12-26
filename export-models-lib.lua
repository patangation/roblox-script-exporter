local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")

-- Reusable exporter module; the CLI entry point is export-models.lua.
local function run(dataModel, outputDir)
fs.writeDir(outputDir)
local models = {}
for _, instance in ipairs(dataModel:GetDescendants()) do
    if instance:IsA("Model") then
        table.insert(models, instance)
    end
end

local function safeName(name)
    local result = name:gsub("[^%w%-%_%.]", "_"):gsub("_+", "_")
    if result == "" then result = "Model" end
    return result:sub(1, 96)
end

local written = 0
for index, model in ipairs(models) do
    local filename = string.format("%04d_%s.rbxm", index, safeName(model.Name))
    local category = model
    while category.Parent and category.Parent ~= dataModel do
        category = category.Parent
    end
    local categoryDir = outputDir .. "/" .. safeName(category.Name)
    fs.writeDir(categoryDir)
    local path = categoryDir .. "/" .. filename
    local success, err = pcall(function()
        fs.writeFile(path, roblox.serializeModel({ model }))
    end)
    if success then
        written += 1
        print("Exported " .. path)
    else
        print("Failed " .. path .. ": " .. tostring(err))
    end
end

if written ~= #models then
    error(string.format("Model export incomplete: %d of %d models written", written, #models))
end
print(string.format("Exported %d model file(s)", written))
end

local function runCli()
    local args = process.args
    if #args < 2 then
        error("Usage: lune run export-models.lua <place.rbxl> <output-folder>")
    end

    local sourcePath = args[1]
    local outputDir = args[2]
    local ok, dataModel = pcall(function()
        return roblox.deserializePlace(fs.readFile(sourcePath))
    end)
    if not ok then
        error("Could not deserialize place: " .. tostring(dataModel))
    end

    run(dataModel, outputDir)
end

return { run = run, runCli = runCli }
