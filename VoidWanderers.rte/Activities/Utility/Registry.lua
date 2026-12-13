local Registry = {};

function Registry.create(activity)
	local registry = {};

	registry.Factions = {};

	registry.FactionIds = {};
	registry.FactionNames = {};
	registry.FactionDescriptions = {};
	registry.FactionPlayable = {};

	registry.ScanBonuses = {};
	registry.RelationsBonuses = {};
	registry.ExpansionBonuses = {};

	registry.MineBonuses = {};
	registry.LabBonuses = {};
	registry.AirfieldBonuses = {};
	registry.SuperWeaponBonuses = {};
	registry.FactoryBonuses = {};
	registry.CloneBonuses = {};
	registry.HospitalBonuses = {};

	registry.HackTimeBonuses = {};
	registry.HackRewardBonuses = {};

	registry.DropShipCapacityBonuses = {};

	-- Special arrays for factions with pre-equipped items
	-- Everything in this array (indexed by preset name) will not be included by inventory saving routines
	registry.DiscardableItems = {};
	-- Everything in this array will be marked for deletion after actor is created
	registry.ItemsToRemove = {};

	registry.BrainHuntRatios = {};

	registry.PreferedBrainInventory = {};

	registry.SuperWeaponScripts = {};

	registry.ResearchQueues = {};

	-- Specify presets which are not affected by tactical AI unit management
	registry.UnassignableUnits = {};

	-- Set this to true if your faction uses pre-equipped actors
	registry.PreEquippedActors = {};

	-- Arrays with a combination of presets used by this faction, script will randomly select presets for deployment from this arrays if available
	registry.PreferedTacticalPresets = {};

	registry.FactionAIModels = {};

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

	registry.Planet = {};
	registry.PlanetName = {};
	registry.PlanetGlow = {};
	registry.PlanetPos = {};
	registry.PlanetScale = {}; -- Used just to show realistic km distances when traveling near moons or stations

	registry.Location = {};
	registry.LocationName = {};
	registry.LocationPos = {};
	registry.LocationDescription = {};
	registry.LocationSecurity = {};
	registry.LocationGoldPresent = {};
	registry.LocationScenes = {};
	registry.LocationPlanet = {};
	registry.LocationScript = {};
	registry.LocationSceneScript = {};
	registry.LocationMissions = {};
	registry.LocationPlayable = {}; -- Used by scene editor to discard service locations
	registry.LocationAttributes = {};

	registry.Vessel = {};
	registry.VesselName = {};
	registry.VesselScene = {};
	registry.VesselModule = {};

	registry.VesselPrice = {};

	-- Amount of bodies which can be stored on the ship
	registry.VesselMaxClonesCapacity = {};
	registry.VesselStartClonesCapacity = {};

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

	registry.ArtItmPresets = {};
	registry.ArtItmModules = {};
	registry.ArtItmClasses = {};
	registry.ArtItmPrices = {};
	registry.ArtItmDescriptions = {};

	registry.ArtActPresets = {};
	registry.ArtActModules = {};
	registry.ArtActClasses = {};
	registry.ArtActPrices = {};
	registry.ArtActDescriptions = {};

	registry.BlackMarketItmPresets = {};
	registry.BlackMarketItmModules = {};
	registry.BlackMarketItmClasses = {};
	registry.BlackMarketItmPrices = {};
	registry.BlackMarketItmDescriptions = {};
	registry.BlackMarketItmTypes = {};

	registry.QuantumItems = {};
	registry.QuantumItmPresets = {};
	registry.QuantumItmModules = {};
	registry.QuantumItmClasses = {};
	registry.QuantumItmPrices = {};

	registry.RandomEncounters = {};
	registry.RandomEncounterScripts = {};
	registry.PirateBands = {};
	registry.RandomEncounterEligibilityTests = {};

	for _, musicType in pairs(activity.constants.MusicTypes) do
		registry.Music[musicType] = {};
	end

	return registry;
end

function Registry.load(activity)
	activity.registry = Registry.create(activity);

	activity.legacyCF.runContent(activity, function()
		local registry = activity.registry;
		local moduleName = "VoidWanderers.rte";
		local extensionFiles = {};

		local function addDirectoryFiles(directory)
			local files = {};

			--TODO: For the next release, LuaMan's directory and file listings should resolve module paths like its other file functions do.
			for file in LuaMan:GetFileList(PresetMan:GetFullModulePath(directory)) do
				if file:match("%.lua$") and file ~= "Faction.lua" then
					table.insert(files, file);
				end
			end

			table.sort(files);

			for _, file in ipairs(files) do
				table.insert(extensionFiles, { path = directory .. file, supplier = moduleName });
			end
		end

		addDirectoryFiles(moduleName .. "/Extensions/");

		for module in PresetMan.Modules do
			addDirectoryFiles(moduleName .. "/Support/" .. module.FileName .. "/");
		end

		--A file that returns a table supplies data for presets; a module's Support/VoidWanderers.lua does, and lists in it the files to run besides.
		local suppliedBy = {};

		local function supply(supplier, data)
			if type(data) == "table" then
				suppliedBy[supplier] = suppliedBy[supplier] or {};
				table.insert(suppliedBy[supplier], data);
			end
		end

		for module in PresetMan.Modules do
			local supportpath = module.FileName .. "/Support/VoidWanderers.lua";

			if LuaMan:FileExists(supportpath) then
				print("EXTENSION SUPPORT " .. supportpath .. " FOUND, EXECUTING");
				local f = loadfile(supportpath);

				if f ~= nil then
					local data = f();
					supply(module.FileName, data);

					for i = 1, type(data) == "table" and #data or 0 do
						table.insert(extensionFiles, { path = data[i], supplier = module.FileName });
					end
				else
					print("ERR: CAN'T LOAD " .. supportpath .. " SUPPORT, EXTENSIONS DISABLED");
				end
			end
		end

		for _, file in ipairs(extensionFiles) do
			supply(file.supplier, dofile(file.path));
		end

		local supplied = {};

		for module in PresetMan.Modules do
			for _, data in ipairs(suppliedBy[module.FileName] or {}) do
				table.insert(supplied, data);
			end
		end

		dofile("VoidWanderers.rte/Activities/Utility/Listings.lua").apply(activity, supplied);

		for _, id in ipairs(registry.Factions) do
			for m = 1, #registry.RequiredModules[id] do
				local module = registry.RequiredModules[id][m];

				if module ~= nil then
					if PresetMan:GetModuleID(module) == -1 then
						registry.FactionPlayable[id] = false;
						print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.RequiredModules[id][m] .. " NOT FOUND!!!");
					end
				end
			end

			local factionok = true;
			local err = "";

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

				if not factionok then
					registry.FactionPlayable[id] = false;
					print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.ItmNames[id][i] .. " : " .. err);
					break;
				end
			end

			local info = {};
			local data = {};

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

			local factionok = true;
			local err = "";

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

				if not factionok then
					registry.FactionPlayable[id] = false;
					print("ERROR!!! " .. id .. " DISABLED!!! " .. registry.ActNames[id][i] .. " : " .. err);
					break;
				end
			end
		end
	end);
end

return Registry;
