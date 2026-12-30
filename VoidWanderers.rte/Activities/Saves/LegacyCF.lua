local LegacyCF = {};

LegacyCF.renamedKeys = {
	FactionTypes = "FactionNatureTypes",
	Brains = "BrainPresets",
	Crafts = "CraftPresets",
	LocationAmbientScript = "LocationSceneScript",
	AssaultDifficultyTexts = "VesselClasses",
	LocationDifficultyTexts = "SecurityTexts",
	MaxDifficulty = "HighDifficulty",
};

LegacyCF.renamedSaveKeys = {
	sceneScriptData = "ambientData",
};

LegacyCF.renamedLocations = {
	["Hostile Vessel Lynx"] = "Vessel Lynx",
	["Hostile Vessel Gryphon"] = "Vessel Gryphon",
	["Hostile Vessel Titan"] = "Vessel Titan",
};

LegacyCF.renamedItems = {
	["Imperatus Arm"] = "Prosthetic Arm",
	["Imperatus Leg"] = "Prosthetic Leg",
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

--Brains and craft used to have a price that nothing charged.
LegacyCF.unitPrice = 500;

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

	for _, pointType in ipairs(activity.registry.presets.PointSetKind.Systems.PointTypes) do
		moved[pointType.Name] = activity.sceneAreas.pointAreaName("Systems", 1, pointType.Name);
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

--What old scripts write to CF is kept in arrays of these names, which are defined as presets once they have run.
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

function LegacyCF.namesOf(entities)
	local list = {};

	for i, entity in ipairs(entities) do
		list[i] = entity.preset;
	end

	return list;
end

function LegacyCF.modulesOf(entities)
	local list = {};

	for i, entity in ipairs(entities) do
		list[i] = entity.module;
	end

	return list;
end

--What the old scripts of a module have added to these arrays since the last module was read is that module's to define.
LegacyCF.claimedArrays = { "Factions", "Planet", "Location", "Mission", "Vessel", "RandomEncounters", "PirateBands" };

function LegacyCF.claim(activity, moduleName)
	local store = activity.legacyCF.store;
	store.owners = store.owners or {};

	for _, name in ipairs(LegacyCF.claimedArrays) do
		store.owners[name] = store.owners[name] or {};

		for _, value in ipairs(store[name]) do
			store.owners[name][value] = store.owners[name][value] or moduleName;
		end
	end
end

--What old scripts wrote is defined once they have all run, since any of them could have gone on writing to what another began.
--It never replaces what a module defines otherwise.
function LegacyCF.define(activity)
	local store = activity.legacyCF.store;
	local registry = activity.registry;
	local constants = activity.constants;

	local function ownerOf(arrayName, value)
		return store.owners[arrayName][value];
	end

	local function read(className, moduleName, properties)
		return registry:read(className, properties, moduleName, moduleName .. " (old script)");
	end

	local function define(className, moduleName, name, properties)
		if registry:find(className, moduleName .. "/" .. name, {}) then
			return nil;
		end

		table.insert(properties, 1, { PresetName = name });
		return read(className, moduleName, properties);
	end

	--Lists the properties that have a value.
	local function list(values)
		local properties = {};

		for name, value in pairs(values) do
			table.insert(properties, { [name] = value });
		end

		return properties;
	end

	local function addAll(properties, name, values)
		for _, value in ipairs(values) do
			table.insert(properties, { [name] = value });
		end

		return properties;
	end

	local tracks = {};

	for typeName, musicType in pairs(constants.MusicTypes) do
		local songs = store.Music[musicType];

		for _, song in ipairs(type(songs) == "string" and { songs } or songs) do
			table.insert(tracks, { AddTrack = read("Track", "VoidWanderers.rte", { { Type = typeName }, { Song = song } }) });
		end
	end

	if #tracks > 0 then
		define("Soundtrack", "VoidWanderers.rte", "Old Scripts", tracks);
	end

	for _, band in ipairs(store.PirateBands) do
		local properties = list{
			Captain = band.Captain,
			Ship = band.Ship,
			Fee = band.FeeInc,
			Units = band.Units,
			Burst = band.Burst,
			Interval = band.Interval,
			GreetingMessage = band.EncounterText,
			BribeMessage = band.MsgBribe,
			HostileMessage = band.MsgHostile,
			DefeatMessage = band.MsgDefeat,
			BrokeMessage = band.MsgBroke,
			DebtMessage = band.MsgDebt,
		};
		addAll(properties, "AddActor", LegacyCF.qualified(band.Act, band.ActMod));
		addAll(properties, "AddDevice", LegacyCF.qualified(band.Itm, band.ItmMod));
		addAll(properties, "AddGrenade", LegacyCF.qualified(band.Thrown, band.ThrownMod));
		define("PirateBand", ownerOf("PirateBands", band), band.Org, properties);
	end

	--The first missions were generic ones that only held points. Any other mission is assumed to require the points it declares.
	local pointTypes = {};

	for i, id in ipairs(store.Mission) do
		local setKind = LegacyCF.movedPointGroups[id] or id;
		local requirement = { { PointSetKind = setKind } };

		for _, requiredData in ipairs(store.MissionRequiredData[id] or {}) do
			local name = LegacyCF.renamedPointTypes[requiredData.Name] or requiredData.Name;
			pointTypes[setKind] = pointTypes[setKind] or { owner = ownerOf("Mission", id) };
			table.insert(pointTypes[setKind], { AddPointType = read("PointType", pointTypes[setKind].owner, { { Name = name }, { IsBox = requiredData.Type == "Box" }, { IsSingle = requiredData.Max == 1 } }) });
			table.insert(requirement, { AddPointType = name });
		end

		if i > (store.GenericMissionCount or 0) then
			define("Mission", ownerOf("Mission", id), id, list{
				FriendlyName = store.MissionName[id],
				ScriptPath = LegacyCF.movedScriptPaths[store.MissionScript[id]] or store.MissionScript[id],
				MinReputation = store.MissionMinReputation[id],
				Briefing = store.MissionBriefingText[id],
				GoldRewardPerDifficulty = store.MissionGoldRewardPerDifficulty[id],
				ReputationRewardPerDifficulty = store.MissionReputationRewardPerDifficulty[id],
				AddRequirement = #requirement > 1 and read("Requirement", ownerOf("Mission", id), requirement) or nil,
			});
		end
	end

	for setKind, properties in pairs(pointTypes) do
		if not registry:find("PointSetKind", setKind, {}) then
			define("PointSetKind", properties.owner, setKind, { unpack(properties) });
		end
	end

	for _, id in ipairs(store.Planet) do
		define("Planet", ownerOf("Planet", id), id, list{ FriendlyName = store.PlanetName[id], GlowPath = store.PlanetGlow[id], Position = store.PlanetPos[id], Scale = store.PlanetScale[id] });
	end

	for _, id in ipairs(store.Location) do
		local has = {};

		for _, attribute in ipairs(store.LocationAttributes[id] or {}) do
			has[registry.nameOf(LegacyCF.locationAttributeTypes, attribute) or ""] = true;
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
				define("Mission", ownerOf("Location", id), mission.id, {
					{ FriendlyName = script:match("([^/]+)%.lua$") },
					{ LocationKind = kind },
					{ ScriptPath = script },
					{ Contract = false },
					{ AddRequirement = read("Requirement", ownerOf("Location", id), { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } }) },
				});
			end

			table.insert(missions, mission.id);
		end

		--A location used to list several scenes. Each location is now a single scene.
		local scenes = store.LocationScenes[id] or {};

		local sceneScript = store.LocationSceneScript[id];

		if LegacyCF.movedScriptPaths[sceneScript] ~= nil then
			sceneScript = LegacyCF.movedScriptPaths[sceneScript] or nil;
		end

		--A scene that some module makes a location of is not made another by an old script.
		for _, scene in ipairs(#scenes > 0 and scenes or { id }) do
			local moduleName, sceneName = registry.split(scene);

			define("Location", moduleName or registry.sceneModules[scene] or ownerOf("Location", id), sceneName, addAll(list{
				FriendlyName = store.LocationName[id] or id,
				Kind = kind,
				Planet = store.LocationPlanet[id] ~= "" and store.LocationPlanet[id] or nil,
				Position = store.LocationPos[id],
				Description = store.LocationDescription[id],
				Playable = store.LocationPlayable[id],
				Class = class,
				Bombable = not has.NOBOMBS,
				SceneScriptPath = sceneScript,
			}, "AddMission", missions));
		end
	end

	for _, id in ipairs(store.Vessel) do
		local values = { FriendlyName = store.VesselName[id], Scene = store.VesselScene[id], Price = store.VesselPrice[id] };

		for _, stat in ipairs(registry.classes.vesselStats) do
			values["Start" .. stat] = store["VesselStart" .. stat][id];
			values["Max" .. stat] = store["VesselMax" .. stat][id];
		end

		define("Vessel", ownerOf("Vessel", id), id, list(values));
	end

	for _, id in ipairs(store.RandomEncounters) do
		local encounter = define("Encounter", ownerOf("RandomEncounters", id), id, list{ ScriptPath = store.RandomEncounterScripts[id] });

		if encounter then
			encounter.isEligible = store.RandomEncounterEligibilityTests[id];
		end
	end

	LegacyCF.defineFactions(activity, define, read, list, addAll);
end

function LegacyCF.defineFactions(activity, define, read, list, addAll)
	local store = activity.legacyCF.store;
	local registry = activity.registry;
	local constants = activity.constants;

	for _, id in ipairs(store.Factions) do
		local owner = store.owners.Factions[id];
		local missing = nil;

		for _, moduleName in ipairs(store.RequiredModules[id] or {}) do
			missing = missing or PresetMan:GetModuleID(moduleName) == -1 and moduleName;
		end

		if missing then
			print("Void Wanderers faction " .. id .. " was left out: its module " .. missing .. " isn't loaded.");
		else
			local properties = list{
				FriendlyName = store.FactionNames[id],
				Description = store.FactionDescriptions[id],
				Playable = store.FactionPlayable[id],
				Nature = registry.nameOf(constants.FactionNatureTypes, store.FactionNatures[id]),
				BrainHuntRatio = store.BrainHuntRatios[id],
				PreEquipped = store.PreEquippedActors[id],
				IngroupPreference = store.FactionIngroupPreference[id],
				StaticInvolvement = store.FactionStaticInvolvement[id],
				Brain = store.BrainPresets[id] and (store.BrainModules[id] or "Base.rte") .. "/" .. store.BrainPresets[id],
				Craft = store.CraftPresets[id] and (store.CraftModules[id] or "Base.rte") .. "/" .. store.CraftPresets[id],
			};
			addAll(properties, "AddUnassignableUnit", store.UnassignableUnits[id] or {});

			for _, weaponType in ipairs(store.PreferedBrainInventory[id] or {}) do
				table.insert(properties, { AddPreferredBrainWeapon = registry.nameOf(constants.WeaponTypes, weaponType) });
			end

			if define("Faction", owner, id, properties) then
				local offers = {};

				for i, preset in ipairs(store.ItmPresets[id] or {}) do
					table.insert(offers, { AddOffer = read("Offer", owner, list{
						Device = tostring(store.ItmModules[id][i]) .. "/" .. preset,
						Price = store.ItmPrices[id][i],
						Description = store.ItmDescriptions[id][i],
						MinReputation = store.ItmUnlockData[id][i],
						Type = registry.nameOf(constants.WeaponTypes, store.ItmTypes[id][i]),
						Power = store.ItmPowers[id][i],
					}) });
				end

				for i, preset in ipairs(store.ActPresets[id] or {}) do
					local offer = list{
						Actor = tostring(store.ActModules[id][i]) .. "/" .. preset,
						Price = store.ActPrices[id][i],
						Description = store.ActDescriptions[id][i],
						MinReputation = store.ActUnlockData[id][i],
						Type = registry.nameOf(constants.ActorTypes, store.ActTypes[id][i]),
						Power = store.ActPowers[id][i],
						Offset = store.ActOffsets[id] and store.ActOffsets[id][i] or Vector(),
						Equipment = store.EquipmentTypes[id] and registry.nameOf(constants.WeaponTypes, store.EquipmentTypes[id][i]),
					};
					addAll(offer, "AddRemovedItem", store.ItemsToRemove[preset] or {});
					addAll(offer, "AddDiscardedItem", store.DiscardableItems[preset] or {});
					table.insert(offers, { AddOffer = read("Offer", owner, offer) });
				end

				define("Catalog", owner, id, { { Faction = owner .. "/" .. id }, unpack(offers) });
			end
		end
	end

	--What isn't of one faction is defined as Void Wanderers' own, by supplier.
	local offersBySupplier = {};

	local function offer(supplier, values)
		local name = next(supplier) .. " " .. select(2, next(supplier));
		offersBySupplier[name] = offersBySupplier[name] or { supplier };
		table.insert(offersBySupplier[name], { AddOffer = read("Offer", "VoidWanderers.rte", list(values)) });
	end

	for n, preset in ipairs(store.BombPresets) do
		local values = { Bomb = tostring(store.BombModules[n]) .. "/" .. preset, Price = store.BombPrices[n], Description = store.BombDescriptions[n], MinReputation = store.BombUnlockData[n] };

		for _, owner in ipairs(store.BombOwnerFactions[n] or {}) do
			if registry:find("Faction", owner, {}) then
				offer({ Faction = owner }, values);
			end
		end

		if #(store.BombOwnerFactions[n] or {}) == 0 then
			offer({ Market = "TRADE_STAR" }, values);
		end
	end

	for n, preset in ipairs(store.BlackMarketItmPresets) do
		offer({ Market = "BLACK_MARKET" }, {
			Device = tostring(store.BlackMarketItmModules[n]) .. "/" .. preset,
			Price = store.BlackMarketItmPrices[n],
			Description = store.BlackMarketItmDescriptions[n],
			Type = registry.nameOf(constants.WeaponTypes, store.BlackMarketItmTypes[n]),
		});
	end

	for prefix, kind in pairs({ ArtItm = "Device", ArtAct = "Actor" }) do
		for n, preset in ipairs(store[prefix .. "Presets"]) do
			offer({ Market = "ARTIFACTS" }, { [kind] = tostring(store[prefix .. "Modules"][n]) .. "/" .. preset, Price = store[prefix .. "Prices"][n], Description = store[prefix .. "Descriptions"][n] });
		end
	end

	for _, id in ipairs(store.QuantumItems) do
		if store.QuantumItmPresets[id] then
			offer({ Market = "QUANTUM" }, { Device = tostring(store.QuantumItmModules[id]) .. "/" .. store.QuantumItmPresets[id], Price = store.QuantumItmPrices[id] });
		end
	end

	for name, properties in pairs(offersBySupplier) do
		define("Catalog", "VoidWanderers.rte", "Old Scripts " .. name, properties);
	end
end

--Scripts that read CF while the activity runs are given what the registry holds, in the arrays they know.
function LegacyCF.project(activity)
	local registry = activity.registry;
	local presets = registry.presets;
	local marketOffers = registry.marketOffers;
	local marketTypes = activity.constants.MarketTypes;
	local store = LegacyCF.createStore(activity);
	activity.legacyCF.store = store;

	for _, faction in ipairs(presets.Faction) do
		local id = faction.id;
		table.insert(store.Factions, id);
		store.FactionNames[id] = faction.FriendlyName;
		store.FactionDescriptions[id] = faction.Description;
		store.FactionPlayable[id] = faction.Playable;
		store.RequiredModules[id] = faction.ModuleName == "Base.rte" and { "Base.rte" } or { "Base.rte", faction.ModuleName };
		store.FactionNatures[id] = faction.Nature;
		store.BrainHuntRatios[id] = faction.BrainHuntRatio;
		store.PreferedBrainInventory[id] = faction.PreferredBrainWeapons;
		store.PreEquippedActors[id] = faction.PreEquipped;
		store.FactionIngroupPreference[id] = faction.IngroupPreference;
		store.FactionStaticInvolvement[id] = faction.StaticInvolvement;
		store.UnassignableUnits[id] = faction.UnassignableUnits;

		for _, kind in ipairs({ "Brain", "Craft" }) do
			store[kind .. "Presets"][id] = faction[kind].preset;
			store[kind .. "Modules"][id] = faction[kind].module;
			store[kind .. "Classes"][id] = faction[kind].class;
			store[kind .. "Prices"][id] = LegacyCF.unitPrice;
		end

		for prefix, offers in pairs({ Itm = registry.factionOffers[id].Device, Act = registry.factionOffers[id].Actor }) do
			for _, field in ipairs({ "Names", "Presets", "Modules", "Classes", "Prices", "Descriptions", "UnlockData", "Types", "Powers" }) do
				store[prefix .. field][id] = {};
			end

			for i, offer in ipairs(offers) do
				store[prefix .. "Names"][id][i] = offer.preset;
				store[prefix .. "Presets"][id][i] = offer.preset;
				store[prefix .. "Modules"][id][i] = offer.module;
				store[prefix .. "Classes"][id][i] = offer.class;
				store[prefix .. "Prices"][id][i] = offer.Price;
				store[prefix .. "Descriptions"][id][i] = offer.Description;
				store[prefix .. "UnlockData"][id][i] = offer.MinReputation;
				store[prefix .. "Types"][id][i] = offer.Type;
				store[prefix .. "Powers"][id][i] = offer.Power;
			end
		end

		store.ActOffsets[id] = {};
		store.EquipmentTypes[id] = {};

		for i, offer in ipairs(registry.factionOffers[id].Actor) do
			store.ActOffsets[id][i] = offer.Offset;
			store.EquipmentTypes[id][i] = offer.Equipment;
		end
	end

	store.ItemsToRemove = registry.removedItems;
	store.DiscardableItems = registry.discardedItems;

	local function addBomb(bomb, owners)
		table.insert(store.BombNames, bomb.module .. "/" .. bomb.preset);
		table.insert(store.BombPresets, bomb.preset);
		table.insert(store.BombModules, bomb.module);
		table.insert(store.BombClasses, bomb.class);
		table.insert(store.BombPrices, bomb.Price);
		table.insert(store.BombDescriptions, bomb.Description);
		table.insert(store.BombOwnerFactions, owners);
		table.insert(store.BombUnlockData, bomb.MinReputation);
	end

	for _, bomb in ipairs(marketOffers[marketTypes.TRADE_STAR].Bomb) do
		addBomb(bomb, {});
	end

	for _, faction in ipairs(presets.Faction) do
		for _, bomb in ipairs(registry.factionOffers[faction.id].Bomb) do
			addBomb(bomb, { faction.id });
		end
	end

	for n, item in ipairs(marketOffers[marketTypes.BLACK_MARKET].Device) do
		store.BlackMarketItmPresets[n] = item.preset;
		store.BlackMarketItmModules[n] = item.module;
		store.BlackMarketItmClasses[n] = item.class;
		store.BlackMarketItmPrices[n] = item.Price;
		store.BlackMarketItmDescriptions[n] = item.Description;
		store.BlackMarketItmTypes[n] = item.Type;
	end

	for prefix, offers in pairs({ ArtItm = marketOffers[marketTypes.ARTIFACTS].Device, ArtAct = marketOffers[marketTypes.ARTIFACTS].Actor }) do
		for n, offer in ipairs(offers) do
			store[prefix .. "Presets"][n] = offer.preset;
			store[prefix .. "Modules"][n] = offer.module;
			store[prefix .. "Classes"][n] = offer.class;
			store[prefix .. "Prices"][n] = offer.Price;
			store[prefix .. "Descriptions"][n] = offer.Description;
		end
	end

	for _, item in ipairs(marketOffers[marketTypes.QUANTUM].Device) do
		local id = item.module .. "/" .. item.preset;
		table.insert(store.QuantumItems, id);
		store.QuantumItmPresets[id] = item.preset;
		store.QuantumItmModules[id] = item.module;
		store.QuantumItmClasses[id] = item.class;
		store.QuantumItmPrices[id] = item.Price;
	end

	for musicType, tracks in pairs(registry.music) do
		store.Music[musicType] = tracks;
	end

	for _, band in ipairs(presets.PirateBand) do
		table.insert(store.PirateBands, {
			Captain = band.Captain,
			Ship = band.Ship,
			Org = band.PresetName,
			FeeInc = band.Fee,
			Act = LegacyCF.namesOf(band.Actors),
			ActMod = LegacyCF.modulesOf(band.Actors),
			Itm = LegacyCF.namesOf(band.Devices),
			ItmMod = LegacyCF.modulesOf(band.Devices),
			Thrown = LegacyCF.namesOf(band.Grenades),
			ThrownMod = LegacyCF.modulesOf(band.Grenades),
			Units = band.Units,
			Burst = band.Burst,
			Interval = band.Interval,
			EncounterText = band.GreetingMessage,
			MsgBribe = band.BribeMessage,
			MsgHostile = band.HostileMessage,
			MsgDefeat = band.DefeatMessage,
			MsgBroke = band.BrokeMessage,
			MsgDebt = band.DebtMessage,
		});
	end

	for _, encounter in ipairs(presets.Encounter) do
		table.insert(store.RandomEncounters, encounter.id);
		store.RandomEncounterScripts[encounter.id] = encounter.ScriptPath;
		store.RandomEncounterEligibilityTests[encounter.id] = encounter.isEligible;
	end

	--Old scripts expect the first missions to be the generic ones that only held points.
	for _, setKind in ipairs(presets.PointSetKind) do
		local id = setKind.id;

		if not (presets.Mission[id] and presets.Mission[id].Contract) then
			table.insert(store.Mission, id);
			store.MissionName[id] = id;
			store.MissionScript[id] = "";
			store.MissionMinReputation[id] = 0;
			store.MissionBriefingText[id] = "";
		end

		store.MissionMaxSets[id] = LegacyCF.setMax;
		store.MissionRequiredData[id] = {};

		for i, pointType in ipairs(setKind.PointTypes) do
			store.MissionRequiredData[id][i] = { Name = pointType.Name, Type = pointType.IsBox and "Box" or "Vector", Max = pointType.IsSingle and 1 or LegacyCF.pointMax };
		end
	end

	store.GenericMissionCount = #store.Mission;

	for _, mission in ipairs(presets.Mission) do
		local id = mission.id;

		if mission.Contract then
			table.insert(store.Mission, id);
			store.MissionName[id] = mission.FriendlyName;
			store.MissionScript[id] = mission.ScriptPath;
			store.MissionMinReputation[id] = mission.MinReputation;
			store.MissionBriefingText[id] = mission.Briefing;
			store.MissionGoldRewardPerDifficulty[id] = mission.GoldRewardPerDifficulty;
			store.MissionReputationRewardPerDifficulty[id] = mission.ReputationRewardPerDifficulty;
			store.MissionMaxSets[id] = store.MissionMaxSets[id] or 1;
			store.MissionRequiredData[id] = store.MissionRequiredData[id] or {};
		end
	end

	for _, planet in ipairs(presets.Planet) do
		table.insert(store.Planet, planet.id);
		store.PlanetName[planet.id] = planet.FriendlyName;
		store.PlanetGlow[planet.id] = planet.GlowPath;
		store.PlanetPos[planet.id] = planet.Position;
		store.PlanetScale[planet.id] = planet.Scale;
	end

	for _, location in ipairs(presets.Location) do
		local id = location.id;
		local scripts = {};
		local contracts = {};
		local attributes = {};

		for _, missionId in ipairs(location.Missions) do
			local mission = presets.Mission[missionId];

			if mission and mission.Contract then
				table.insert(contracts, missionId);
			elseif mission then
				table.insert(scripts, mission.ScriptPath);
			end
		end

		for _, name in ipairs(LegacyCF.kindAttributes[location.Kind] or {}) do
			table.insert(attributes, LegacyCF.locationAttributeTypes[name]);
		end

		if location.Class then
			table.insert(attributes, LegacyCF.locationAttributeTypes[location.Class:upper()]);
		end

		if not location.Bombable then
			table.insert(attributes, LegacyCF.locationAttributeTypes.NOBOMBS);
		end

		table.insert(store.Location, id);
		store.LocationName[id] = location.FriendlyName;
		store.LocationPos[id] = location.Position;
		store.LocationDescription[id] = location.Description;
		store.LocationSecurity[id] = 0;
		store.LocationScenes[id] = { id };
		store.LocationPlanet[id] = location.Planet or "";
		store.LocationScript[id] = #scripts > 0 and scripts or nil;
		store.LocationSceneScript[id] = location.SceneScriptPath or presets.LocationKind[location.Kind].SceneScriptPath;
		store.LocationMissions[id] = contracts;
		store.LocationPlayable[id] = location.Playable;
		store.LocationAttributes[id] = attributes;
	end

	for _, vessel in ipairs(presets.Vessel) do
		table.insert(store.Vessel, vessel.id);
		store.VesselName[vessel.id] = vessel.FriendlyName;
		store.VesselScene[vessel.id] = vessel.Scene;
		store.VesselPrice[vessel.id] = vessel.Price;

		for _, stat in ipairs(registry.classes.vesselStats) do
			store["VesselStart" .. stat][vessel.id] = vessel["Start" .. stat];
			store["VesselMax" .. stat][vessel.id] = vessel["Max" .. stat];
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
