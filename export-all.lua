local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local scriptsExporter = require("./export-scripts-lib")
local objectsExporter = require("./export-objects-lib")
local modelsExporter = require("./export-models-lib")

local args = process.args
local inputPath = args[1]
local outputDir = args[2]

if not inputPath or not outputDir then
    error("Usage: lune run export-all.lua <place.rbxl> <output-folder>")
end

local dataModel = roblox.deserializePlace(fs.readFile(inputPath))

scriptsExporter.run(dataModel, inputPath, outputDir .. "/scripts")
objectsExporter.run(dataModel, inputPath, outputDir .. "/objects", "objects")
modelsExporter.run(dataModel, outputDir .. "/models")
