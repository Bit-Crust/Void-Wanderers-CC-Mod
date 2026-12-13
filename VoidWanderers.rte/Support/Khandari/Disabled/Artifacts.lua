--[[
	Khandari by Major
	http://forums.datarealms.com/viewtopic.php?f=61&p=495858
	Supported out of the box
]]
--

-- Add items
local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "Jia Z-KK";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "SKorpion";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "Dune Spider";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "Talon KV";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "Aurochs T52";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

local id = #CF.ArtItmPresets + 1;
CF.ArtItmPresets[id] = "RAM T98";
CF.ArtItmModules[id] = "Khandari.rte";
CF.ArtItmClasses[id] = "HDFirearm";

-- Add actors
local id = #CF.ArtActPresets + 1;
CF.ArtActPresets[id] = "Khandastar Medium Infantry";
CF.ArtActModules[id] = "Khandari.rte";
CF.ArtActClasses[id] = "AHuman";

-- Add pirates only if pirate encounters are loaded
if CF.RandomEncountersInitialTexts["PIRATE_GENERIC"] ~= nil then
	local pid = #CF.PirateBands + 1;
	CF.PirateBands[pid] = {};
	CF.PirateBands[pid]["Captain"] = "Major";
	CF.PirateBands[pid]["Ship"] = "Jizzrah";
	CF.PirateBands[pid]["Org"] = "The Continent-Republic of Khandastar";
	CF.PirateBands[pid]["FeeInc"] = 650;

	CF.PirateBands[pid]["Act"] = { "Khandastar Medium Infantry" };
	CF.PirateBands[pid]["ActMod"] = { "Khandari.rte" };

	CF.PirateBands[pid]["Itm"] = { "RAM T98", "Talon KV" };
	CF.PirateBands[pid]["ItmMod"] = { "Khandari.rte", "Khandari.rte" };

	CF.PirateBands[pid]["Units"] = 5;
	CF.PirateBands[pid]["Burst"] = 1;
	CF.PirateBands[pid]["Interval"] = 16;
end
