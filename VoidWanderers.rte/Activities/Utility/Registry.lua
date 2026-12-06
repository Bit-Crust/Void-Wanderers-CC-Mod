local Registry = {};
-----------------------------------------------------------------------
-- Make the empty registry which faction files and extensions fill
-----------------------------------------------------------------------
function Registry.create(activity)
	local registry = {};

	registry.Factions = {}

	registry.FactionIds = {}
	registry.FactionNames = {}
	registry.FactionDescriptions = {}
	registry.FactionPlayable = {}

	registry.ScanBonuses = {}
	registry.RelationsBonuses = {}
	registry.ExpansionBonuses = {}

	registry.MineBonuses = {}
	registry.LabBonuses = {}
	registry.AirfieldBonuses = {}
	registry.SuperWeaponBonuses = {}
	registry.FactoryBonuses = {}
	registry.CloneBonuses = {}
	registry.HospitalBonuses = {}

	registry.HackTimeBonuses = {}
	registry.HackRewardBonuses = {}

	registry.DropShipCapacityBonuses = {}

	-- Special arrays for factions with pre-equipped items
	-- Everything in this array (indexed by preset name) will not be included by inventory saving routines
	registry.DiscardableItems = {}
	-- Everything in this array will be marked for deletion after actor is created
	registry.ItemsToRemove = {}

	registry.BrainHuntRatios = {}

	registry.PreferedBrainInventory = {}

	registry.SuperWeaponScripts = {}

	registry.ResearchQueues = {}

	-- Specify presets which are not affected by tactical AI unit management
	registry.UnassignableUnits = {}

	-- Set this to true if your faction uses pre-equipped actors
	registry.PreEquippedActors = {}

	-- Arrays with a combination of presets used by this faction, script will randomly select presets for deployment from this arrays if available
	registry.PreferedTacticalPresets = {}

	registry.FactionAIModels = {}

	registry.ItmNames = {};
	registry.ItmPresets = {};
	registry.ItmModules = {};
	registry.ItmPrices = {};
	registry.ItmDescriptions = {};
	registry.ItmUnlockData = {};
	registry.ItmClasses = {};
	registry.ItmTypes = {};
	registry.ItmPowers = {}; -- AI will select weapons based on this value

	registry.ActNames = {};
	registry.ActPresets = {};
	registry.ActModules = {};
	registry.ActPrices = {};
	registry.ActDescriptions = {};
	registry.ActUnlockData = {};
	registry.ActClasses = {};
	registry.ActTypes = {};
	registry.EquipmentTypes = {}; -- Factions with pre-equipped actors specify which weapons class this unit is equivalent
	registry.ActPowers = {};
	registry.ActOffsets = {};

	-- Bombs, used only by VoidWanderers
	registry.BombNames = {};
	registry.BombPresets = {};
	registry.BombModules = {};
	registry.BombClasses = {};
	registry.BombPrices = {};
	registry.BombDescriptions = {};
	registry.BombOwnerFactions = {};
	registry.BombUnlockData = {};

	registry.RequiredModules = {};

	registry.FactionNatures = {};

	registry.FactionIngroupPreference = {};
	registry.FactionStaticInvolvement = {};

	registry.BrainPresets = {};
	registry.BrainModules = {};
	registry.BrainClasses = {};
	registry.BrainPrices = {};

	registry.CraftPresets = {};
	registry.CraftModules = {};
	registry.CraftClasses = {};
	registry.CraftPrices = {};

	registry.Music = {};

	-- Init planet data structures
	registry.Planet = {};
	registry.PlanetName = {};
	registry.PlanetGlow = {};
	registry.PlanetPos = {};
	registry.PlanetScale = {}; -- Used just to show realistic km distances when traveling near moons or stations

	-- Init locations data structures
	registry.Location = {};
	registry.LocationName = {};
	registry.LocationPos = {};
	registry.LocationDescription = {};
	registry.LocationSecurity = {};
	registry.LocationGoldPresent = {};
	registry.LocationScenes = {};
	registry.LocationPlanet = {};
	registry.LocationScript = {};
	registry.LocationAmbientScript = {};
	registry.LocationMissions = {};
	registry.LocationPlayable = {}; -- Used by scene editor to discard service locations
	registry.LocationAttributes = {};

	-- Init ship data structures
	registry.Vessel = {};
	registry.VesselName = {};
	registry.VesselScene = {};
	registry.VesselModule = {};

	-- Price of the vesel
	registry.VesselPrice = {}

	-- Amount of bodies which can be stored on the ship
	registry.VesselMaxClonesCapacity = {}
	registry.VesselStartClonesCapacity = {};

	-- Amount of items which can be stored on the ship
	registry.VesselMaxStorageCapacity = {};
	registry.VesselStartStorageCapacity = {};

	-- How many units can be active on the ship simultaneously
	registry.VesselMaxLifeSupport = {};
	registry.VesselStartLifeSupport = {};

	-- How many units can be active on the planet surface simultaneously
	registry.VesselMaxCommunication = {};
	registry.VesselStartCommunication = {};

	registry.VesselMaxSpeed = {};
	registry.VesselStartSpeed = {};

	registry.VesselMaxTurrets = {};
	registry.VesselStartTurrets = {};

	registry.VesselMaxTurretStorage = {};
	registry.VesselStartTurretStorage = {};

	registry.VesselMaxBombBays = {};
	registry.VesselStartBombBays = {};

	registry.VesselMaxBombStorage = {};
	registry.VesselStartBombStorage = {};

	registry.Mission = {};

	registry.MissionName = {};
	registry.MissionRequiredData = {};
	registry.MissionScript = {};
	registry.MissionMinReputation = {};
	registry.MissionBriefingText = {};
	registry.MissionGoldRewardPerDifficulty = {};
	registry.MissionReputationRewardPerDifficulty = {};
	registry.MissionMaxSets = {};

	-- Artifact items
	registry.ArtItmPresets = {};
	registry.ArtItmModules = {};
	registry.ArtItmClasses = {};
	registry.ArtItmPrices = {};
	registry.ArtItmDescriptions = {};

	-- Artifact actors
	registry.ArtActPresets = {};
	registry.ArtActModules = {};
	registry.ArtActClasses = {};
	registry.ArtActPrices = {};
	registry.ArtActDescriptions = {};

	-- Black Market items
	registry.BlackMarketItmPresets = {};
	registry.BlackMarketItmModules = {};
	registry.BlackMarketItmClasses = {};
	registry.BlackMarketItmPrices = {};
	registry.BlackMarketItmDescriptions = {};
	registry.BlackMarketItmTypes = {};

	-- Quantum items
	registry.QuantumItems = {};
	registry.QuantumItmPresets = {};
	registry.QuantumItmModules = {};
	registry.QuantumItmClasses = {};
	registry.QuantumItmPrices = {};

	-- Random encounters
	registry.RandomEncounters = {};
	registry.RandomEncounterScripts = {};
	registry.RandomEncounterEligibilityTests = {};

	for _, musicType in pairs(activity.constants.MusicTypes) do
		registry.Music[musicType] = {};
	end

	return registry;
end
-----------------------------------------------------------------------
-- Fill the activity's registry from faction files and extensions
-----------------------------------------------------------------------
function Registry.load(activity)
	activity.registry = Registry.create(activity);

	activity.legacyCF.runContent(activity, function()
		local registry = activity.registry;
		local factionCount = #registry.Factions;

		dofile("Mods/VoidWanderers.rte/Factions/Factions.lua");

		if factionCount ~= #registry.Factions then
			Registry.verifyFaction(registry, registry.Factions[#registry.Factions]);
		end

		local moduleName = activity.constants.ModuleName;
		local extensionFiles = Registry.readExtensionsList(activity, moduleName .. "/Extensions/Extensions.cfg", moduleName .. "/Extensions/");

		for i = 1, #extensionFiles do
			dofile(extensionFiles[i]);
		end
	end);
end
-----------------------------------------------------------------------
-- Disable a faction whose files are missing modules or data
-----------------------------------------------------------------------
function Registry.verifyFaction(registry, id)
	--Check if faction modules installed. Check only works with old v1 or most new v2 faction files.
	for m = 1, #registry.RequiredModules[id] do
		local module = registry.RequiredModules[id][m];

		if module ~= nil then
			if PresetMan:GetModuleID(module) == -1 then
				registry.FactionPlayable[id] = false;
				print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.RequiredModules[id][m] .. " NOT FOUND!!!");
			end
		end
	end

	-- Assume that faction file is correct
	local factionok = true;
	local err = "";

	-- Verify faction file data and add mission values if any
	-- Verify items
	for i = 1, #registry.ItmNames[id] do
		if registry.ItmClasses[id][i] == nil then
			factionok = false;
			err = "CF.ItmClasses is missing.";
		end

		if registry.ItmPresets[id][i] == nil then
			factionok = false;
			err = "CF.ItmPresets is missing.";
		end

		if registry.ItmModules[id][i] == nil then
			factionok = false;
			err = "CF.ItmModules is missing.";
		end

		if registry.ItmPrices[id][i] == nil then
			factionok = false;
			err = "CF.ItmPrices is missing.";
		end

		if registry.ItmDescriptions[id][i] == nil then
			factionok = false;
			err = "CF.ItmDescriptions is missing.";
		end

		if registry.ItmUnlockData[id][i] == nil then
			factionok = false;
			err = "CF.ItmUnlockData is missing.";
		end

		if registry.ItmTypes[id][i] == nil then
			factionok = false;
			err = "CF.ItmTypes is missing.";
		end

		if registry.ItmPowers[id][i] == nil then
			factionok = false;
			err = "CF.ItmPowers is missing.";
		end

		-- If something is wrong then disable faction and print error message
		if not factionok then
			registry.FactionPlayable[id] = false;
			print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.ItmNames[id][i] .. " : " .. err);
			break;
		end
	end

	-- Assume that faction file is correct
	local info = {};
	local data = {};

	-- Verify faction generic data
	info[#info + 1] = "CF['FactionNames']";
	data[#info] = registry.FactionNames[id];

	info[#info + 1] = "CF['FactionDescriptions']";
	data[#info] = registry.FactionDescriptions[id];

	info[#info + 1] = "CF['FactionPlayable']";
	data[#info] = registry.FactionPlayable[id];

	info[#info + 1] = "CF['RequiredModules']";
	data[#info] = registry.RequiredModules[id];

	info[#info + 1] = "CF['FactionNatures']";
	data[#info] = registry.FactionNatures[id];

	info[#info + 1] = "CF['Brains']";
	data[#info] = registry.BrainPresets[id];

	info[#info + 1] = "CF['BrainModules']";
	data[#info] = registry.BrainModules[id];

	info[#info + 1] = "CF['BrainClasses']";
	data[#info] = registry.BrainClasses[id];

	info[#info + 1] = "CF['BrainPrices']";
	data[#info] = registry.BrainPrices[id];

	info[#info + 1] = "CF['Crafts']";
	data[#info] = registry.CraftPresets[id];

	info[#info + 1] = "CF['CraftModules']";
	data[#info] = registry.CraftModules[id];

	info[#info + 1] = "CF['CraftClasses']";
	data[#info] = registry.CraftClasses[id];

	info[#info + 1] = "CF['CraftPrices']";
	data[#info] = registry.CraftPrices[id];

	for i = 1, #info do
		if data[i] == nil then
			registry.FactionPlayable[id] = false;
			print("ERROR!!! " .. id .. " DISABLED!!! " .. info[i] .. " is missing");
			break;
		end
	end

	-- Assume that faction file is correct
	local factionok = true;
	local err = "";

	-- Verify actors
	for i = 1, #registry.ActNames[id] do
		if registry.ActModules[id][i] == nil then
			factionok = false;
			err = "CF['ActModules'] is missing.";
		end

		if registry.ActPrices[id][i] == nil then
			factionok = false;
			err = "CF['ActPrices'] is missing.";
		end

		if registry.ActDescriptions[id][i] == nil then
			factionok = false;
			err = "CF['ActDescriptions'] is missing.";
		end

		if registry.ActUnlockData[id][i] == nil then
			factionok = false;
			err = "CF['ActUnlockData'] is missing.";
		end

		if registry.ActTypes[id][i] == nil then
			factionok = false;
			err = "CF['ActTypes'] is missing.";
		end

		if registry.ActPowers[id][i] == nil then
			factionok = false;
			err = "CF['ActPowers'] is missing.";
		end

		-- If something is wrong then disable faction and print error message
		if not factionok then
			registry.FactionPlayable[id] = false;
			print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.ActNames[id][i] .. " : " .. err);
			break;
		end
	end
end
-----------------------------------------------------------------------
-- Read the extension list, following mods' own support files
-----------------------------------------------------------------------
function Registry.readExtensionsList(activity, filename, defaultpath)
	local config = {};
	local fileid = LuaMan:FileOpen(filename, "r");

	while not LuaMan:FileEOF(fileid) do
		local line = LuaMan:FileReadLine(fileid);
		local s = string.gsub(line, "\n", "");
		s = string.gsub(s, "\r", "");
		local enabled = false;

		if string.find(s, "*") == nil then
			enabled = true;
		end

		if enabled then
			if activity.dataFiles.stringEnds(s, ".rte") then
				local supportpath = s .. "/Support/VoidWanderers.lua";

				if LuaMan:FileExists(supportpath) then
					print("EXTENSION SUPPORT " .. supportpath .. " FOUND, EXECUTING");
					local paths;
					local f = loadfile(supportpath);

					if f ~= nil then
						paths = f();

						if paths ~= nil then
							for i = 1, #paths do
								config[#config + 1] = paths[i];
							end
						end
					else
						print("ERR: CAN'T LOAD " .. supportpath .. " SUPPORT, EXTENSIONS DISABLED");
					end
				else
					print("ERR: FILE " .. supportpath .. " NOT FOUND, EXTENSION NOT AUTOLOADED");
				end
			else
				config[#config + 1] = defaultpath .. s;
			end
		end
	end

	LuaMan:FileClose(fileid);
	return config;
end

return Registry;
