local Constants = {};

Constants.PlayerTeam = Activity.TEAM_1;
Constants.CPUTeam = Activity.TEAM_2;
Constants.RogueTeam = Activity.NOTEAM;
Constants.MOIDLimit = math.huge;
Constants.ModuleName = "VoidWanderers.rte";

-- Used in flight mode
Constants.KmPerPixel = 100;

Constants.BlackMarketRefreshInterval = 1200;
Constants.BlackMarketPriceMultiplier = 3;
Constants.BlackMarketItemVariety = 1;
Constants.BlackMarketCloneVariety = 1;

Constants.MissionResultShowInterval = 10;
Constants.MissionStages = { ACTIVE = 0, COMPLETED = 1, FAILED = 2 };

Constants.UnknownItemPrice = 50;
Constants.UnknownActorPrice = 100;

Constants.TechPriceMultiplier = 1.5;
Constants.SellPriceCoeff = 0.25;

Constants.OrdersRange = 175;

Constants.MaxMissions = 30;

Constants.UniqueHolograms = 24;

Constants.BombsPerBay = 5;
Constants.BombInterval = 1;
Constants.BombLoadInterval = 2;
Constants.BombFlightInterval = 10;
Constants.BombSeenRange = 150;
Constants.BombUnseenRange = 400;

Constants.KeyRepeatDelay = 100;

-- Units go to another scene as the same objects, or else as clones. A clone's scripts start over without having been given
-- OnSave, which the engine runs only for a saved game; the same object's go on, and a script VW can't tell to let go of the
-- scene left behind reads freed memory.
Constants.MoveUnitsAcrossScenes = true;

Constants.MaxLevel = 150;
Constants.ExpPerLevel = 250;

Constants.PrestigeSlice = CreatePieSlice("Claim Prestige PieSlice", Constants.ModuleName);

Constants.QuantumCapacityPerLevel = 50;
Constants.QuantumSplitterEffectiveness = 1 / 6;

Constants.SecurityIncrementPerMission = 5;
Constants.SecurityIncrementPerDeployment = 2;

Constants.ReputationPerDifficulty = 1000;

-- When reputation is below this level, the enemy starts attacking the player
Constants.ReputationHuntThreshold = -500;

-- The rate of reputation points subtracted from the mission target faction
Constants.ReputationPenaltyRatio = 1.75;

-- The rate of reputation points subtracted from both reputations when failing a mission
Constants.MissionFailedReputationPenaltyRatio = 0.3;

Constants.EnableIcons = true;

Constants.TeamReturnDelay = 2;

Constants.CratesRate = 0.25; -- Percentage of cases among available case spawn points
Constants.ActorCratesRate = 0.1; -- Percentage of actor-cases among all deployed cases
Constants.CrateRandomLocationsRate = 0.5;
Constants.AmbientEnemyRate = 0.5;
Constants.ArtifactItemRate = 0.1;
Constants.ArtifactActorRate = 0.1;
Constants.AmbientEnemyDoubleSpawn = 0.25;
Constants.AmbientReinforcementsInterval = 80; -- In ticks

Constants.MaxMissionReportLines = 10;

Constants.ClonePrice = 1500;
Constants.StoragePrice = 200;
Constants.LifeSupportPrice = 2500;
Constants.CommunicationPrice = 3000;
Constants.EnginePrice = 500;
Constants.TurretPrice = 1500;
Constants.TurretStoragePrice = 1000;
Constants.BombBayPrice = 5000;
Constants.BombStoragePrice = 200;

Constants.ShipSellCoeff = 0.25;
Constants.ShipDevInstallCoeff = 0.1;

Constants.AssaultDifficultyTexts = {};
Constants.AssaultDifficultyTexts[1] = "scout";
Constants.AssaultDifficultyTexts[2] = "corvette";
Constants.AssaultDifficultyTexts[3] = "frigate";
Constants.AssaultDifficultyTexts[4] = "destroyer";
Constants.AssaultDifficultyTexts[5] = "cruiser";
Constants.AssaultDifficultyTexts[6] = "battleship";

Constants.LocationDifficultyTexts = {};
Constants.LocationDifficultyTexts[1] = "minimum";
Constants.LocationDifficultyTexts[2] = "low";
Constants.LocationDifficultyTexts[3] = "moderate";
Constants.LocationDifficultyTexts[4] = "high";
Constants.LocationDifficultyTexts[5] = "extreme";
Constants.LocationDifficultyTexts[6] = "maximum";

Constants.AssaultDifficultyUnitCount = {};
Constants.AssaultDifficultyUnitCount[1] = 4;
Constants.AssaultDifficultyUnitCount[2] = 8;
Constants.AssaultDifficultyUnitCount[3] = 12;
Constants.AssaultDifficultyUnitCount[4] = 16;
Constants.AssaultDifficultyUnitCount[5] = 22;
Constants.AssaultDifficultyUnitCount[6] = 30;

Constants.AssaultDifficultySpawnInterval = {};
Constants.AssaultDifficultySpawnInterval[1] = 9;
Constants.AssaultDifficultySpawnInterval[2] = 9;
Constants.AssaultDifficultySpawnInterval[3] = 8;
Constants.AssaultDifficultySpawnInterval[4] = 8;
Constants.AssaultDifficultySpawnInterval[5] = 8;
Constants.AssaultDifficultySpawnInterval[6] = 7;

Constants.AssaultDifficultySpawnBurst = {};
Constants.AssaultDifficultySpawnBurst[1] = 1;
Constants.AssaultDifficultySpawnBurst[2] = 2;
Constants.AssaultDifficultySpawnBurst[3] = 2;
Constants.AssaultDifficultySpawnBurst[4] = 2;
Constants.AssaultDifficultySpawnBurst[5] = 3;
Constants.AssaultDifficultySpawnBurst[6] = 3;

Constants.MaxDifficulty = 6;

Constants.MaxCPUPlayers = 255;
Constants.MaxSaveGames = 16;
Constants.MaxStoredActorInventory = 32; -- Good luck exceeding this haha
Constants.MaxItemsPerPreset = 3; -- Max items per AI unit preset
Constants.MaxStorageItems = 1000;
Constants.MaxClones = 100; -- Max clones in clone storage
Constants.MaxTurrets = 1000;
Constants.MaxBombs = 1000;
Constants.MaxUnitsPerDropship = 3;

Constants.MaxSavedActors = 40;
Constants.MaxSavedItemsPerActor = 20;

Constants.LaunchActivities = true;
Constants.MissionReturnInterval = 2500;

Constants.TickInterval = 1000;

-- How much percents of price to add if player and ally factions natures are not the same
Constants.SyntheticsToOrganicRatio = 0.70;

Constants.RandomEncountersEnabled = true;
Constants.RandomEncounterProbability = 0.0015;

Constants.FogOfWarResolution = 10;

Constants.Nobody = "Nobody";
Constants.CPUFaction = "Nobody";

Constants.PresetNames = {
	"Infantry 1",
	"Infantry 2",
	"Shotgun",
	"Sniper",
	"Heavy 1",
	"Heavy 2",
	"Armor 1",
	"Armor 2",
	"Engineer",
	"Defender",
};

Constants.PresetTypes = {
	INFANTRY1 = 1,
	INFANTRY2 = 2,
	SHOTGUN = 3,
	SNIPER = 4,
	HEAVY1 = 5,
	HEAVY2 = 6,
	ARMOR1 = 7,
	ARMOR2 = 8,
	ENGINEER = 9,
	DEFENDER = 10,
};

-- Default presets array, everything is evenly selected by AI
Constants.DefaultTacticalPresets = {
	Constants.PresetTypes.INFANTRY1,
	Constants.PresetTypes.INFANTRY2,
	Constants.PresetTypes.SNIPER,
	Constants.PresetTypes.SHOTGUN,
	Constants.PresetTypes.HEAVY1,
	Constants.PresetTypes.HEAVY2,
	Constants.PresetTypes.ARMOR1,
	Constants.PresetTypes.ARMOR2,
	Constants.PresetTypes.ENGINEER,
};
-- These AI models are left over from UL2 but preserved for backwards compatibility
Constants.AIModels = { "RANDOM", "SIMPLE", "CONSOLE HUNTERS", "SQUAD" };

Constants.WeaponTypes = {
	ANY = -1,
	PISTOL = 0,
	RIFLE = 1,
	SHOTGUN = 2,
	SNIPER = 3,
	HEAVY = 4,
	SHIELD = 5,
	DIGGER = 6,
	GRENADE = 7,
	TOOL = 8,
	BOMB = 9,
};

-- When an item is in several of these groups, the last one decides its type.
Constants.WeaponGroups = {
	{ "Weapons - Light", Constants.WeaponTypes.RIFLE },
	{ "Weapons - Heavy", Constants.WeaponTypes.HEAVY },
	{ "Weapons - Sniper", Constants.WeaponTypes.SNIPER },
	{ "Weapons - Shotguns", Constants.WeaponTypes.SHOTGUN },
	{ "Weapons - Secondary", Constants.WeaponTypes.PISTOL },
	{ "Weapons - Melee", Constants.WeaponTypes.PISTOL }, -- Force melee weapons as "Secondary" but not as starter secondary
	{ "Tools", Constants.WeaponTypes.TOOL },
	{ "Tools - Diggers", Constants.WeaponTypes.DIGGER },
	{ "Shields", Constants.WeaponTypes.SHIELD },
	{ "Bombs", Constants.WeaponTypes.GRENADE },
	{ "Bombs - Grenades", Constants.WeaponTypes.GRENADE },
};

Constants.ActorTypes = {
	ANY = -1,
	LIGHT = 0,
	HEAVY = 1,
	ARMOR = 2,
	TURRET = 3
};

Constants.FactionNatureTypes = { NONE = -1, ORGANIC = 0, SYNTHETIC = 1 };

Constants.MusicTypes = { SHIP_CALM = 0, SHIP_INTENSE = 1, MISSION_CALM = 2, MISSION_INTENSE = 3, VICTORY = 4, DEFEAT = 5, COMMERCE = 6 };

Constants.LocationAttributeTypes = {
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

Constants.AssaultDifficultyVesselClass = {
	Constants.LocationAttributeTypes.SCOUT;
	Constants.LocationAttributeTypes.CORVETTE;
	Constants.LocationAttributeTypes.FRIGATE;
	Constants.LocationAttributeTypes.DESTROYER;
	Constants.LocationAttributeTypes.CRUISER;
	Constants.LocationAttributeTypes.BATTLESHIP;
};

return Constants;
