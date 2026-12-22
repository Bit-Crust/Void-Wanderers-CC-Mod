local LegacyCF = {};

LegacyCF.renamedKeys = {
	FactionTypes = "FactionNatureTypes",
	Brains = "BrainPresets",
	Crafts = "CraftPresets",
	LocationAmbientScript = "LocationSceneScript",
	AssaultDifficultyTexts = "VesselClasses",
};

LegacyCF.renamedSaveKeys = {
	sceneScriptData = "ambientData",
};

LegacyCF.renamedLocations = {
	["Hostile Vessel Lynx"] = "Vessel Lynx",
	["Hostile Vessel Gryphon"] = "Vessel Gryphon",
	["Hostile Vessel Titan"] = "Vessel Titan",
};

LegacyCF.renamedPlanets = {
	["MapPack-City"] = "Chrysorrhoas",
	["MapPack-Earth"] = "Earth",
	["MapPack-Snow"] = "CC-23R",
	["MapPack-Space"] = "CC-11Y I",
};

--Points used to belong to missions, some of which existed only to hold points. An Enemy set's commander was in the Assassinate set of the same number.
LegacyCF.movedPointGroups = {
	Deploy = "Deployment",
	Enemy = "Garrison",
	Assassinate = "Garrison",
	Mine = "Mining",
	Zombies = "Devices",
	Exploration = "Vessel",
};

LegacyCF.renamedPointTypes = {
	Vat = "Device",
	Defender = "Turret",
	PlayerLZ = "Player LZ",
	PlayerUnit = "Player Unit",
	EnemyLZ = "Enemy LZ",
	AmbientEnemy = "Ambient Enemy",
	Crates = "Crate",
	Miners = "Miner",
	MinerSentries = "Miner Sentry",
	MinerLZ = "Miner LZ",
};

--Where the player's units arrived used to be given by the points of their landing zones and of each unit, which now span one box.
LegacyCF.retiredPointTypes = { Deployment = { "Player LZ", "Player Unit" } };
LegacyCF.beamTargetMargin = 60;

LegacyCF.movedScriptPaths = {
	["VoidWanderers.rte/Activities/Tactics/Ambience/Smokes.lua"] = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
	["VoidWanderers.rte/Activities/Tactics/Ambience/Space.lua"] = false,
	["VoidWanderers.rte/Activities/Tactics/Ambience/Generic.lua"] = false,
	["VoidWanderers.rte/Activities/Tactics/Missions/Generic.lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/Skirmish.lua",
	["VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Faction.lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/Stragglers.lua",
	["VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Zombies.lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/Infestation.lua",
	["VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Firefight.lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/Standoff.lua",
	["VoidWanderers.rte/Activities/Tactics/Missions/Counterattack.lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/Boarding.lua",
	["MirandaZoneReavers.rte/Support/Encounters/Reavers.lua"] = "MirandaZoneReavers.rte/Support/VoidWanderers/Encounters/Reavers.lua",
	["VoidWanderers.rte/Scripts/Ambient_Smokes.lua"] = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
	["VoidWanderers.rte/Scripts/Ambient_Space.lua"] = false,
	["VoidWanderers.rte/Scripts/Ambient_Generic.lua"] = false,
};

for old, new in pairs({
	Assassinate = "Assassinate",
	Assault = "Assault",
	Defend = "Defend",
	Destroy = "Destroy",
	Dropships = "Dropships",
	Evacuate = "Evacuate",
	Mine = "Mine",
	Squad = "Squad",
	Zombies = "Zombies",
	Generic = "Skirmish",
	AbandonedVessel_Faction = "Stragglers",
	AbandonedVessel_Zombies = "Infestation",
	AbandonedVessel_Firefight = "Standoff",
	Counterattack = "Boarding",
}) do
	LegacyCF.movedScriptPaths["VoidWanderers.rte/Scripts/Mission_" .. old .. ".lua"] = "VoidWanderers.rte/Support/VoidWanderers/Missions/" .. new .. ".lua";
end

for directory, names in pairs({
	Encounters = { "AbandonedVessel", "AsteroidField", "FactionAmbush", "HostileDrone", "Pirates" },
	Missions = { "Assassinate", "Assault", "Boarding", "Defend", "Destroy", "Dropships", "Evacuate", "Infestation", "Mine", "Skirmish", "Squad", "Standoff", "Stragglers", "Zombies" },
}) do
	for _, name in ipairs(names) do
		local path = directory .. "/" .. name .. ".lua";
		LegacyCF.movedScriptPaths["VoidWanderers.rte/Activities/Tactics/" .. path] = "VoidWanderers.rte/Support/VoidWanderers/" .. path;
	end
end

LegacyCF.locationAttributeTypes = {
	BLACKMARKET = 0,
	TRADESTAR = 1,
	SHIPYARD = 2,
	VESSEL = 3,
	NOTMISSIONASSIGNABLE = 4,
	ALWAYSUNSEEN = 5,
	TEMPLOCATION = 6,
	ABANDONEDVESSEL = 7,
	SCOUT = 8,
	CORVETTE = 9,
	FRIGATE = 10,
	DESTROYER = 11,
	CRUISER = 12,
	BATTLESHIP = 13,
	NOBOMBS = 14,
};

--The attributes that used to make a location what its kind now does. The first of them decides the kind.
LegacyCF.kindAttributes = {
	["Black Market"] = { "BLACKMARKET" },
	["Trade Star"] = { "TRADESTAR" },
	["Shipyard"] = { "SHIPYARD" },
	["Vessel"] = { "VESSEL", "NOTMISSIONASSIGNABLE", "ALWAYSUNSEEN", "TEMPLOCATION" },
	["Abandoned Vessel"] = { "ABANDONEDVESSEL", "NOTMISSIONASSIGNABLE", "ALWAYSUNSEEN", "TEMPLOCATION" },
};

--Locations used to name the scripts run there without a contract, which are now missions. A location without any ran the generic one.
LegacyCF.genericScript = "VoidWanderers.rte/Support/VoidWanderers/Missions/Skirmish.lua";
LegacyCF.scriptMissions = {
	[LegacyCF.genericScript] = { id = "Skirmish", kind = "Site" },
	["VoidWanderers.rte/Support/VoidWanderers/Missions/Stragglers.lua"] = { id = "Stragglers", kind = "Abandoned Vessel" },
	["VoidWanderers.rte/Support/VoidWanderers/Missions/Infestation.lua"] = { id = "Infestation", kind = "Abandoned Vessel" },
	["VoidWanderers.rte/Support/VoidWanderers/Missions/Standoff.lua"] = { id = "Standoff", kind = "Abandoned Vessel" },
	["VoidWanderers.rte/Support/VoidWanderers/Missions/Boarding.lua"] = { id = "Boarding", kind = "Vessel" },
};

--Point types and point groups used to have a maximum, of points and of sets, which old scripts may count up to.
LegacyCF.pointMax = 64;
LegacyCF.setMax = 16;

--A vessel's areas used to belong to no point group.
LegacyCF.movedSceneAreas = {
	["Vessel"] = "Garrison 1 Base",
	["Vessel Spacedeck"] = "Garrison 1 Deck",
	["Vessel Left Gates"] = "Vessel 1 Left Gates",
	["Vessel Right Gates"] = "Vessel 1 Right Gates",
};

function LegacyCF.moveAreas(activity, areas, scene)
	for old, new in pairs(LegacyCF.movedSceneAreas) do
		if not areas[new] and scene:HasArea(old) then
			areas[new] = activity.sceneAreas.boxesOf(scene:GetArea(old), scene);
		end
	end

	local moved = { ["Exploration 1 Explore"] = "Vessel 1 Explore", ["Brain Spawn"] = "Garrison 1 Commander" };

	for _, pointType in ipairs(activity.registry.pointGroups.Systems.pointTypes) do
		moved[pointType.name] = activity.sceneAreas.pointAreaName("Systems", 1, pointType.name);
	end

	for old, new in pairs(moved) do
		areas[new] = areas[new] or areas[old];
		areas[old] = nil;
	end

	for _, set in ipairs(activity.sceneAreas.setsOf(areas, "Deployment")) do
		local xs, ys = {}, {};

		for _, pointType in ipairs(LegacyCF.retiredPointTypes.Deployment) do
			local name = activity.sceneAreas.pointAreaName("Deployment", set, pointType);

			for _, center in ipairs(activity.sceneAreas.centers(areas, name)) do
				table.insert(xs, center.X);
				table.insert(ys, center.Y);
			end

			areas[name] = nil;
		end

		local beamTarget = activity.sceneAreas.pointAreaName("Deployment", set, "Beam Target");

		if #xs > 0 and not areas[beamTarget] then
			local width = scene.Width;

			if scene.WrapsX and math.max(unpack(xs)) - math.min(unpack(xs)) > width / 2 then
				for i, x in ipairs(xs) do
					xs[i] = x < width / 2 and x + width or x;
				end
			end

			local margin = LegacyCF.beamTargetMargin;
			areas[beamTarget] = { activity.sceneAreas.cornerBox(
				scene,
				Vector(math.min(unpack(xs)) - margin, math.min(unpack(ys)) - margin),
				Vector(math.max(unpack(xs)) + margin, math.max(unpack(ys)) + margin)
			) };
		end
	end
end

--The possible prefixes, before the number, of a point's keys in an old scene data file.
function LegacyCF.pointKeyStems(groupName, set, pointType)
	local groups = { groupName };
	local names = { pointType };
	local stems = {};

	for old, new in pairs(LegacyCF.movedPointGroups) do
		if new == groupName then
			table.insert(groups, old);
		end
	end

	for old, new in pairs(LegacyCF.renamedPointTypes) do
		if new == pointType then
			table.insert(names, old);
		end
	end

	for _, group in ipairs(groups) do
		for _, name in ipairs(names) do
			table.insert(stems, group .. set .. name);
		end
	end

	return stems;
end

--What old scripts write to CF is kept in arrays of these names, which are translated into supplied data once they have run.
function LegacyCF.createStore(activity)
	local store = {};

	store.Factions = {};

	store.FactionIds = {};
	store.FactionNames = {};
	store.FactionDescriptions = {};
	store.FactionPlayable = {};

	store.ScanBonuses = {};
	store.RelationsBonuses = {};
	store.ExpansionBonuses = {};

	store.MineBonuses = {};
	store.LabBonuses = {};
	store.AirfieldBonuses = {};
	store.SuperWeaponBonuses = {};
	store.FactoryBonuses = {};
	store.CloneBonuses = {};
	store.HospitalBonuses = {};

	store.HackTimeBonuses = {};
	store.HackRewardBonuses = {};

	store.DropShipCapacityBonuses = {};

	-- Special arrays for factions with pre-equipped items
	-- Everything in this array (indexed by preset name) will not be included by inventory saving routines
	store.DiscardableItems = {};
	-- Everything in this array will be marked for deletion after actor is created
	store.ItemsToRemove = {};

	store.BrainHuntRatios = {};

	store.PreferedBrainInventory = {};

	store.SuperWeaponScripts = {};

	store.ResearchQueues = {};

	-- Specify presets which are not affected by tactical AI unit management
	store.UnassignableUnits = {};

	-- Set this to true if your faction uses pre-equipped actors
	store.PreEquippedActors = {};

	-- Arrays with a combination of presets used by this faction, script will randomly select presets for deployment from this arrays if available
	store.PreferedTacticalPresets = {};

	store.FactionAIModels = {};

	store.ItmNames = {};
	store.ItmPresets = {};
	store.ItmModules = {};
	store.ItmPrices = {};
	store.ItmDescriptions = {};
	store.ItmUnlockData = {};
	store.ItmClasses = {};
	store.ItmTypes = {};
	store.ItmPowers = {}; -- AI will select weapons based on this value

	store.ActNames = {};
	store.ActPresets = {};
	store.ActModules = {};
	store.ActPrices = {};
	store.ActDescriptions = {};
	store.ActUnlockData = {};
	store.ActClasses = {};
	store.ActTypes = {};
	store.EquipmentTypes = {}; -- Factions with pre-equipped actors specify which weapons class this unit is equivalent
	store.ActPowers = {};
	store.ActOffsets = {};

	store.BombNames = {};
	store.BombPresets = {};
	store.BombModules = {};
	store.BombClasses = {};
	store.BombPrices = {};
	store.BombDescriptions = {};
	store.BombOwnerFactions = {};
	store.BombUnlockData = {};

	store.RequiredModules = {};

	store.FactionNatures = {};

	store.FactionIngroupPreference = {};
	store.FactionStaticInvolvement = {};

	store.BrainPresets = {};
	store.BrainModules = {};
	store.BrainClasses = {};
	store.BrainPrices = {};

	store.CraftPresets = {};
	store.CraftModules = {};
	store.CraftClasses = {};
	store.CraftPrices = {};

	store.Music = {};

	store.Planet = {};
	store.PlanetName = {};
	store.PlanetGlow = {};
	store.PlanetPos = {};
	store.PlanetScale = {}; -- Used just to show realistic km distances when traveling near moons or stations

	store.Location = {};
	store.LocationName = {};
	store.LocationPos = {};
	store.LocationDescription = {};
	store.LocationSecurity = {};
	store.LocationGoldPresent = {};
	store.LocationScenes = {};
	store.LocationPlanet = {};
	store.LocationScript = {};
	store.LocationSceneScript = {};
	store.LocationMissions = {};
	store.LocationPlayable = {}; -- Used by scene editor to discard service locations
	store.LocationAttributes = {};
	store.LocationAttributeTypes = LegacyCF.locationAttributeTypes;

	store.Vessel = {};
	store.VesselName = {};
	store.VesselScene = {};
	store.VesselModule = {};

	store.VesselPrice = {};

	-- Amount of bodies which can be stored on the ship
	store.VesselMaxClonesCapacity = {};
	store.VesselStartClonesCapacity = {};

	store.VesselMaxStorageCapacity = {};
	store.VesselStartStorageCapacity = {};

	-- How many units can be active on the ship simultaneously
	store.VesselMaxLifeSupport = {};
	store.VesselStartLifeSupport = {};

	-- How many units can be active on the planet surface simultaneously
	store.VesselMaxCommunication = {};
	store.VesselStartCommunication = {};

	store.VesselMaxSpeed = {};
	store.VesselStartSpeed = {};

	store.VesselMaxTurrets = {};
	store.VesselStartTurrets = {};

	store.VesselMaxTurretStorage = {};
	store.VesselStartTurretStorage = {};

	store.VesselMaxBombBays = {};
	store.VesselStartBombBays = {};

	store.VesselMaxBombStorage = {};
	store.VesselStartBombStorage = {};

	store.Mission = {};

	store.MissionName = {};
	store.MissionRequiredData = {};
	store.MissionScript = {};
	store.MissionMinReputation = {};
	store.MissionBriefingText = {};
	store.MissionGoldRewardPerDifficulty = {};
	store.MissionReputationRewardPerDifficulty = {};
	store.MissionMaxSets = {};

	store.ArtItmPresets = {};
	store.ArtItmModules = {};
	store.ArtItmClasses = {};
	store.ArtItmPrices = {};
	store.ArtItmDescriptions = {};

	store.ArtActPresets = {};
	store.ArtActModules = {};
	store.ArtActClasses = {};
	store.ArtActPrices = {};
	store.ArtActDescriptions = {};

	store.BlackMarketItmPresets = {};
	store.BlackMarketItmModules = {};
	store.BlackMarketItmClasses = {};
	store.BlackMarketItmPrices = {};
	store.BlackMarketItmDescriptions = {};
	store.BlackMarketItmTypes = {};

	store.QuantumItems = {};
	store.QuantumItmPresets = {};
	store.QuantumItmModules = {};
	store.QuantumItmClasses = {};
	store.QuantumItmPrices = {};

	store.RandomEncounters = {};
	store.RandomEncounterScripts = {};
	store.PirateBands = {};
	store.RandomEncounterEligibilityTests = {};

	for _, musicType in pairs(activity.constants.MusicTypes) do
		store.Music[musicType] = {};
	end

	return store;
end

--Old scripts name a preset and its module apart.
function LegacyCF.qualified(names, modules)
	local list = {};

	for i, name in ipairs(names or {}) do
		list[i] = modules and modules[i] and modules[i] .. "/" .. name or name;
	end

	return list;
end

function LegacyCF.unqualified(names)
	local list = {};

	for i, name in ipairs(names) do
		list[i] = name:match("/(.*)$") or name;
	end

	return list;
end

function LegacyCF.modulesOf(names)
	local list = {};

	for i, name in ipairs(names) do
		list[i] = name:match("^(.-)/") or "";
	end

	return list;
end

--What old scripts wrote, as data of the index's format, to be supplied after every module's own.
function LegacyCF.translate(activity, presets)
	local store = activity.legacyCF.store;
	local constants = activity.constants;
	local data = { isLegacy = true, music = {} };

	for typeName, musicType in pairs(activity.constants.MusicTypes) do
		data.music[typeName] = store.Music[musicType];
	end

	data.pirateBands = {};

	for _, band in ipairs(store.PirateBands) do
		data.pirateBands[band.Org] = {
			captain = band.Captain,
			ship = band.Ship,
			fee = band.FeeInc,
			actors = LegacyCF.qualified(band.Act, band.ActMod),
			items = LegacyCF.qualified(band.Itm, band.ItmMod),
			thrown = LegacyCF.qualified(band.Thrown, band.ThrownMod),
			units = band.Units,
			burst = band.Burst,
			interval = band.Interval,
			messages = {
				greeting = band.EncounterText,
				bribe = band.MsgBribe,
				hostile = band.MsgHostile,
				defeat = band.MsgDefeat,
				broke = band.MsgBroke,
				debt = band.MsgDebt,
			},
		};
	end

	data.missions = {};
	data.pointGroups = {};

	--The first missions were generic ones that only held points. Any other mission is assumed to require the points it declares.
	for i, id in ipairs(store.Mission) do
		local groupName = LegacyCF.movedPointGroups[id] or id;
		local group = data.pointGroups[groupName] or { pointTypes = {} };
		local required = {};

		for _, requiredData in ipairs(store.MissionRequiredData[id] or {}) do
			local name = LegacyCF.renamedPointTypes[requiredData.Name] or requiredData.Name;
			table.insert(group.pointTypes, { name = name, type = requiredData.Type, single = requiredData.Max == 1 });
			table.insert(required, name);
		end

		if #required > 0 then
			data.pointGroups[groupName] = group;
		end

		if i > (store.GenericMissionCount or 0) then
			data.missions[id] = {
				name = store.MissionName[id],
				script = LegacyCF.movedScriptPaths[store.MissionScript[id]] or store.MissionScript[id],
				minReputation = store.MissionMinReputation[id],
				briefing = store.MissionBriefingText[id],
				goldRewardPerDifficulty = store.MissionGoldRewardPerDifficulty[id],
				reputationRewardPerDifficulty = store.MissionReputationRewardPerDifficulty[id],
				requires = #required > 0 and { [groupName] = required } or nil,
			};
		end
	end

	data.planets = {};

	for _, id in ipairs(store.Planet) do
		data.planets[id] = { name = store.PlanetName[id], glow = store.PlanetGlow[id], position = store.PlanetPos[id], scale = store.PlanetScale[id] };
	end

	data.locations = {};

	for _, id in ipairs(store.Location) do
		local has = {};

		for _, attribute in ipairs(store.LocationAttributes[id] or {}) do
			has[LegacyCF.nameOf(LegacyCF.locationAttributeTypes, attribute) or ""] = true;
		end

		local kind = constants.DefaultLocationKind;

		for kindId, names in pairs(LegacyCF.kindAttributes) do
			if has[names[1]] then
				kind = kindId;
			end
		end

		--A vessel used to be of several classes, of which it is now the largest.
		local class = (kind == "Vessel" or kind == "Abandoned Vessel") and constants.VesselClasses[1] or nil;

		for _, name in ipairs(constants.VesselClasses) do
			class = class and has[name:upper()] and name or class;
		end

		local missions = {};

		if kind == constants.DefaultLocationKind and not has.NOTMISSIONASSIGNABLE then
			missions = { unpack(store.LocationMissions[id] or {}) };
		end

		for _, script in ipairs(store.LocationPlayable[id] ~= false and (store.LocationScript[id] or { LegacyCF.genericScript }) or {}) do
			script = LegacyCF.movedScriptPaths[script] or script;
			local mission = LegacyCF.scriptMissions[script];

			if not mission or mission.kind ~= kind then
				mission = { id = kind .. " " .. script, kind = kind };
				data.missions[mission.id] = {
					name = script:match("([^/]+)%.lua$"),
					locationKind = kind,
					script = script,
					contract = false,
					requires = { Deployment = { "Beam Target" } },
				};
			end

			table.insert(missions, mission.id);
		end

		--A location used to list several scenes. Each location is now a single scene.
		local scenes = store.LocationScenes[id] or {};

		local sceneScript = store.LocationSceneScript[id];

		if LegacyCF.movedScriptPaths[sceneScript] ~= nil then
			sceneScript = LegacyCF.movedScriptPaths[sceneScript] or nil;
		end

		for _, scene in ipairs(#scenes > 0 and scenes or { id }) do
			if data.locations[scene] then
				print("ERROR: Void Wanderers location " .. id .. " shares the scene " .. scene .. " with another, so it was skipped.");
			else
				data.locations[scene] = {
					name = store.LocationName[id] or id,
					kind = kind,
					planet = store.LocationPlanet[id] ~= "" and store.LocationPlanet[id] or nil,
					position = store.LocationPos[id],
					description = store.LocationDescription[id],
					security = store.LocationSecurity[id],
					missions = missions,
					playable = store.LocationPlayable[id],
					class = class,
					bombable = not has.NOBOMBS,
					sceneScript = sceneScript,
				};
			end
		end
	end

	data.vessels = {};

	for _, id in ipairs(store.Vessel) do
		local vessel = { name = store.VesselName[id], scene = store.VesselScene[id], price = store.VesselPrice[id] };

		for _, stat in ipairs({ "ClonesCapacity", "StorageCapacity", "LifeSupport", "Communication", "Speed", "Turrets", "TurretStorage", "BombBays", "BombStorage" }) do
			vessel[stat:sub(1, 1):lower() .. stat:sub(2)] = { start = store["VesselStart" .. stat][id], max = store["VesselMax" .. stat][id] };
		end

		data.vessels[id] = vessel;
	end

	data.encounters = {};

	for _, id in ipairs(store.RandomEncounters) do
		data.encounters[id] = { script = store.RandomEncounterScripts[id], isEligible = store.RandomEncounterEligibilityTests[id] };
	end

	data.factions = {};

	for _, id in ipairs(store.Factions) do
		local faction = {
			name = store.FactionNames[id],
			description = store.FactionDescriptions[id],
			playable = store.FactionPlayable[id],
			modules = store.RequiredModules[id] or {},
			nature = LegacyCF.nameOf(constants.FactionNatureTypes, store.FactionNatures[id]),
			brainHuntRatio = store.BrainHuntRatios[id],
			preferredBrainInventory = store.PreferedBrainInventory[id] and {},
			preEquipped = store.PreEquippedActors[id],
			ingroupPreference = store.FactionIngroupPreference[id],
			staticInvolvement = store.FactionStaticInvolvement[id],
			unassignableUnits = store.UnassignableUnits[id],
			brain = store.BrainPresets[id] and { (store.BrainModules[id] or "Base.rte") .. "/" .. store.BrainPresets[id], price = store.BrainPrices[id] },
			craft = store.CraftPresets[id] and { (store.CraftModules[id] or "Base.rte") .. "/" .. store.CraftPresets[id], price = store.CraftPrices[id] },
			actors = {},
			items = {},
		};

		for i, weaponType in ipairs(store.PreferedBrainInventory[id] or {}) do
			faction.preferredBrainInventory[i] = LegacyCF.nameOf(constants.WeaponTypes, weaponType);
		end

		for i = 1, #(store.ItmPresets[id] or {}) do
			faction.items[i] = {
				tostring(store.ItmModules[id][i]) .. "/" .. store.ItmPresets[id][i],
				price = store.ItmPrices[id][i],
				description = store.ItmDescriptions[id][i],
				unlockData = store.ItmUnlockData[id][i],
				type = LegacyCF.nameOf(constants.WeaponTypes, store.ItmTypes[id][i]),
				power = store.ItmPowers[id][i],
			};
		end

		for i = 1, #(store.ActPresets[id] or {}) do
			local preset = store.ActPresets[id][i];
			faction.actors[i] = {
				tostring(store.ActModules[id][i]) .. "/" .. preset,
				price = store.ActPrices[id][i],
				description = store.ActDescriptions[id][i],
				unlockData = store.ActUnlockData[id][i],
				type = LegacyCF.nameOf(constants.ActorTypes, store.ActTypes[id][i]),
				power = store.ActPowers[id][i],
				offset = store.ActOffsets[id] and store.ActOffsets[id][i] or Vector(),
				equipment = store.EquipmentTypes[id] and LegacyCF.nameOf(constants.WeaponTypes, store.EquipmentTypes[id][i]),
				itemsToRemove = store.ItemsToRemove[preset],
				discardableItems = store.DiscardableItems[preset],
			};
		end

		data.factions[id] = faction;
	end

	data.bombs = {};

	for n = 1, #store.BombPresets do
		local name = tostring(store.BombModules[n]) .. "/" .. store.BombPresets[n];
		local bomb = data.bombs[name] or { price = store.BombPrices[n], description = store.BombDescriptions[n], unlockData = store.BombUnlockData[n], factions = {} };

		for _, owner in ipairs(store.BombOwnerFactions[n] or {}) do
			table.insert(bomb.factions, owner);
		end

		data.bombs[name] = bomb;
	end

	data.blackMarket = {};

	for n = 1, #store.BlackMarketItmPresets do
		data.blackMarket[tostring(store.BlackMarketItmModules[n]) .. "/" .. store.BlackMarketItmPresets[n]] = {
			price = store.BlackMarketItmPrices[n],
			description = store.BlackMarketItmDescriptions[n],
			type = LegacyCF.nameOf(constants.WeaponTypes, store.BlackMarketItmTypes[n]),
		};
	end

	data.artifacts = {};

	for _, kind in ipairs({ "ArtItm", "ArtAct" }) do
		for n = 1, #store[kind .. "Presets"] do
			data.artifacts[tostring(store[kind .. "Modules"][n]) .. "/" .. store[kind .. "Presets"][n]] = {
				price = store[kind .. "Prices"][n],
				description = store[kind .. "Descriptions"][n],
			};
		end
	end

	data.quantum = {};

	for _, id in ipairs(store.QuantumItems) do
		if store.QuantumItmPresets[id] then
			data.quantum[tostring(store.QuantumItmModules[id]) .. "/" .. store.QuantumItmPresets[id]] = { price = store.QuantumItmPrices[id] };
		end
	end

	return data;
end

function LegacyCF.nameOf(types, value)
	for name, typeValue in pairs(types) do
		if typeValue == value and name ~= "ANY" then
			return name;
		end
	end
end

--Scripts that read CF while the activity runs are given what the registry holds, in the arrays they know.
function LegacyCF.project(activity)
	local registry = activity.registry;
	local store = LegacyCF.createStore(activity);
	activity.legacyCF.store = store;

	for _, id in ipairs(registry.factionIds) do
		local faction = registry.factions[id];
		table.insert(store.Factions, id);
		store.FactionNames[id] = faction.name;
		store.FactionDescriptions[id] = faction.description;
		store.FactionPlayable[id] = faction.playable;
		store.RequiredModules[id] = faction.modules;
		store.FactionNatures[id] = faction.nature;
		store.BrainHuntRatios[id] = faction.brainHuntRatio;
		store.PreferedBrainInventory[id] = faction.preferredBrainInventory;
		store.PreEquippedActors[id] = faction.preEquipped;
		store.FactionIngroupPreference[id] = faction.ingroupPreference;
		store.FactionStaticInvolvement[id] = faction.staticInvolvement;
		store.UnassignableUnits[id] = faction.unassignableUnits;

		for _, kind in ipairs({ "Brain", "Craft" }) do
			local unit = faction[kind:lower()];
			store[kind .. "Presets"][id] = unit.preset;
			store[kind .. "Modules"][id] = unit.module;
			store[kind .. "Classes"][id] = unit.class;
			store[kind .. "Prices"][id] = unit.price;
		end

		for prefix, entries in pairs({ Itm = faction.items, Act = faction.actors }) do
			for _, field in ipairs({ "Names", "Presets", "Modules", "Classes", "Prices", "Descriptions", "UnlockData", "Types", "Powers" }) do
				store[prefix .. field][id] = {};
			end

			for i, entry in ipairs(entries) do
				store[prefix .. "Names"][id][i] = entry.preset;
				store[prefix .. "Presets"][id][i] = entry.preset;
				store[prefix .. "Modules"][id][i] = entry.module;
				store[prefix .. "Classes"][id][i] = entry.class;
				store[prefix .. "Prices"][id][i] = entry.price;
				store[prefix .. "Descriptions"][id][i] = entry.description;
				store[prefix .. "UnlockData"][id][i] = entry.unlockData;
				store[prefix .. "Types"][id][i] = entry.type;
				store[prefix .. "Powers"][id][i] = entry.power;
			end
		end

		store.ActOffsets[id] = {};
		store.EquipmentTypes[id] = {};

		for i, actor in ipairs(faction.actors) do
			store.ActOffsets[id][i] = actor.offset;
			store.EquipmentTypes[id][i] = actor.equipment;
		end
	end

	store.ItemsToRemove = registry.itemsToRemove;
	store.DiscardableItems = registry.discardableItems;

	for n, bomb in ipairs(registry.bombs) do
		store.BombNames[n] = bomb.module .. "/" .. bomb.preset;
		store.BombPresets[n] = bomb.preset;
		store.BombModules[n] = bomb.module;
		store.BombClasses[n] = bomb.class;
		store.BombPrices[n] = bomb.price;
		store.BombDescriptions[n] = bomb.description;
		store.BombOwnerFactions[n] = bomb.factions;
		store.BombUnlockData[n] = bomb.unlockData;
	end

	for n, item in ipairs(registry.blackMarket) do
		store.BlackMarketItmPresets[n] = item.preset;
		store.BlackMarketItmModules[n] = item.module;
		store.BlackMarketItmClasses[n] = item.class;
		store.BlackMarketItmPrices[n] = item.price;
		store.BlackMarketItmDescriptions[n] = item.description;
		store.BlackMarketItmTypes[n] = item.type;
	end

	for prefix, entries in pairs({ ArtItm = registry.artifactItems, ArtAct = registry.artifactActors }) do
		for n, entry in ipairs(entries) do
			store[prefix .. "Presets"][n] = entry.preset;
			store[prefix .. "Modules"][n] = entry.module;
			store[prefix .. "Classes"][n] = entry.class;
			store[prefix .. "Prices"][n] = entry.price;
			store[prefix .. "Descriptions"][n] = entry.description;
		end
	end

	for _, item in ipairs(registry.quantum) do
		local id = item.module .. "/" .. item.preset;
		table.insert(store.QuantumItems, id);
		store.QuantumItmPresets[id] = item.preset;
		store.QuantumItmModules[id] = item.module;
		store.QuantumItmClasses[id] = item.class;
		store.QuantumItmPrices[id] = item.price;
	end

	for musicType, tracks in pairs(registry.music) do
		store.Music[musicType] = tracks;
	end

	for _, band in ipairs(registry.pirateBands) do
		table.insert(store.PirateBands, {
			Captain = band.captain,
			Ship = band.ship,
			Org = band.organization,
			FeeInc = band.fee,
			Act = LegacyCF.unqualified(band.actors),
			ActMod = LegacyCF.modulesOf(band.actors),
			Itm = LegacyCF.unqualified(band.items),
			ItmMod = LegacyCF.modulesOf(band.items),
			Thrown = LegacyCF.unqualified(band.thrown),
			ThrownMod = LegacyCF.modulesOf(band.thrown),
			Units = band.units,
			Burst = band.burst,
			Interval = band.interval,
			EncounterText = band.messages.greeting,
			MsgBribe = band.messages.bribe,
			MsgHostile = band.messages.hostile,
			MsgDefeat = band.messages.defeat,
			MsgBroke = band.messages.broke,
			MsgDebt = band.messages.debt,
		});
	end

	for _, id in ipairs(registry.encounterIds) do
		local encounter = registry.encounters[id];
		table.insert(store.RandomEncounters, id);
		store.RandomEncounterScripts[id] = encounter.script;
		store.RandomEncounterEligibilityTests[id] = encounter.isEligible;
	end

	--Old scripts expect the first missions to be the generic ones that only held points.
	for _, id in ipairs(registry.pointGroupIds) do
		local group = registry.pointGroups[id];

		if not (registry.missions[id] and registry.missions[id].contract) then
			table.insert(store.Mission, id);
			store.MissionName[id] = id;
			store.MissionScript[id] = "";
			store.MissionMinReputation[id] = 0;
			store.MissionBriefingText[id] = "";
		end

		store.MissionMaxSets[id] = LegacyCF.setMax;
		store.MissionRequiredData[id] = {};

		for i, pointType in ipairs(group.pointTypes) do
			store.MissionRequiredData[id][i] = { Name = pointType.name, Type = pointType.type, Max = pointType.single and 1 or LegacyCF.pointMax };
		end
	end

	store.GenericMissionCount = #store.Mission;

	for _, id in ipairs(registry.missionIds) do
		local mission = registry.missions[id];

		if mission.contract then
			table.insert(store.Mission, id);
			store.MissionName[id] = mission.name;
			store.MissionScript[id] = mission.script;
			store.MissionMinReputation[id] = mission.minReputation;
			store.MissionBriefingText[id] = mission.briefing;
			store.MissionGoldRewardPerDifficulty[id] = mission.goldRewardPerDifficulty;
			store.MissionReputationRewardPerDifficulty[id] = mission.reputationRewardPerDifficulty;
			store.MissionMaxSets[id] = store.MissionMaxSets[id] or 1;
			store.MissionRequiredData[id] = store.MissionRequiredData[id] or {};
		end
	end

	for _, id in ipairs(registry.planetIds) do
		local planet = registry.planets[id];
		table.insert(store.Planet, id);
		store.PlanetName[id] = planet.name;
		store.PlanetGlow[id] = planet.glow;
		store.PlanetPos[id] = planet.position;
		store.PlanetScale[id] = planet.scale;
	end

	for _, id in ipairs(registry.locationIds) do
		local location = registry.locations[id];
		local scripts = {};
		local contracts = {};
		local attributes = {};

		for _, missionId in ipairs(location.missions) do
			local mission = registry.missions[missionId];

			if mission and mission.contract then
				table.insert(contracts, missionId);
			elseif mission then
				table.insert(scripts, mission.script);
			end
		end

		for _, name in ipairs(LegacyCF.kindAttributes[location.kind] or {}) do
			table.insert(attributes, LegacyCF.locationAttributeTypes[name]);
		end

		if location.class then
			table.insert(attributes, LegacyCF.locationAttributeTypes[location.class:upper()]);
		end

		if not location.bombable then
			table.insert(attributes, LegacyCF.locationAttributeTypes.NOBOMBS);
		end

		table.insert(store.Location, id);
		store.LocationName[id] = location.name;
		store.LocationPos[id] = location.position;
		store.LocationDescription[id] = location.description;
		store.LocationSecurity[id] = location.security or 0;
		store.LocationScenes[id] = { id };
		store.LocationPlanet[id] = location.planet or "";
		store.LocationScript[id] = #scripts > 0 and scripts or nil;
		store.LocationSceneScript[id] = location.sceneScript or registry.locationKinds[location.kind].sceneScript;
		store.LocationMissions[id] = contracts;
		store.LocationPlayable[id] = location.playable;
		store.LocationAttributes[id] = attributes;
	end

	for _, id in ipairs(registry.vesselIds) do
		local vessel = registry.vessels[id];
		table.insert(store.Vessel, id);
		store.VesselName[id] = vessel.name;
		store.VesselScene[id] = vessel.scene;
		store.VesselPrice[id] = vessel.price;

		for _, stat in ipairs({ "ClonesCapacity", "StorageCapacity", "LifeSupport", "Communication", "Speed", "Turrets", "TurretStorage", "BombBays", "BombStorage" }) do
			local range = vessel[stat:sub(1, 1):lower() .. stat:sub(2)];
			store["VesselStart" .. stat][id] = range.start;
			store["VesselMax" .. stat][id] = range.max;
		end
	end
end
-----------------------------------------------------------------------
-- Faction files, extensions and the closures they leave behind address the constants and registry through a CF global,
-- so one stands in for them while the activity runs, and gives back whatever it displaced when it ends.
-----------------------------------------------------------------------
function LegacyCF.install(activity)
	local displaced = rawget(_G, "CF");
	local displacedMetatable = type(displaced) == "table" and getmetatable(displaced);

	if displacedMetatable and displacedMetatable.isVoidWanderersProxy then
		displaced = displacedMetatable.displaced;
	end

	rawset(_G, "CF", setmetatable({}, {
		isVoidWanderersProxy = true,
		displaced = displaced,
		__index = function(_, key)
			key = LegacyCF.renamedKeys[key] or key;
			local value = activity.constants[key];

			if value == nil then
				value = activity.legacyCF.store[key];
			end

			return value;
		end,
		__newindex = function(_, key, value)
			key = LegacyCF.renamedKeys[key] or key;

			if activity.constants[key] ~= nil then
				activity.constants[key] = value;
			else
				activity.legacyCF.store[key] = value;
			end
		end,
	}));
end

function LegacyCF.uninstall(activity)
	local proxy = rawget(_G, "CF");
	local metatable = type(proxy) == "table" and getmetatable(proxy);

	if metatable and metatable.isVoidWanderersProxy then
		rawset(_G, "CF", metatable.displaced);
	end
end
-----------------------------------------------------------------------
-- Older faction files write ad hoc CF_ prefixed globals, so those are routed onto CF while content loads, and only then,
-- because the metatable answers every missed global in the master state.
-----------------------------------------------------------------------
function LegacyCF.runContent(activity, load)
	local displaced = getmetatable(_G);
	local displacedIndex = displaced and displaced.__index;
	local displacedNewIndex = displaced and displaced.__newindex;
	local renamedKeys = LegacyCF.renamedKeys;

	setmetatable(_G, {
		__index = function(globals, key)
			if type(key) == "string" and key:sub(1, 3) == "CF_" then
				local legacyKey = key:sub(4, -1);
				return CF[renamedKeys[legacyKey] or legacyKey];
			elseif type(displacedIndex) == "function" then
				return displacedIndex(globals, key);
			elseif displacedIndex then
				return displacedIndex[key];
			end
		end,
		__newindex = function(globals, key, value)
			if type(key) == "string" and key:sub(1, 3) == "CF_" then
				local legacyKey = key:sub(4, -1);
				CF[renamedKeys[legacyKey] or legacyKey] = value;
			elseif type(displacedNewIndex) == "function" then
				displacedNewIndex(globals, key, value);
			elseif displacedNewIndex then
				displacedNewIndex[key] = value;
			else
				rawset(globals, key, value);
			end
		end,
	});

	local loaded, message = pcall(load);
	setmetatable(_G, displaced);

	if not loaded then
		error(message, 0);
	end
end

return LegacyCF;
