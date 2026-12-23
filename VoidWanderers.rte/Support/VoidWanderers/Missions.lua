Mission {
	{ PresetName = "Assault" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Assault.lua" },
	{ MinReputation = -math.huge },
	{ Briefing = "Attack the enemy installation and wipe out any enemy forces." },
	{ GoldRewardPerDifficulty = 200 },
	{ ReputationRewardPerDifficulty = 100 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Base" }, { AddPointType = "LZ" } } },
};

Mission {
	{ PresetName = "Assassinate" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Assassinate.lua" },
	{ MinReputation = 0 },
	{ Briefing = "Locate and assassinate enemy commander." },
	{ GoldRewardPerDifficulty = 600 },
	{ ReputationRewardPerDifficulty = 70 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Commander" }, { AddPointType = "Base" }, { AddPointType = "LZ" } } },
};

Mission {
	{ PresetName = "Mine" },
	{ FriendlyName = "Establish Mining" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Mine.lua" },
	{ MinReputation = 700 },
	{ Briefing = "Establish mining camp and protect enough miners from enemy. Brain presence recommended." },
	{ GoldRewardPerDifficulty = 250 },
	{ ReputationRewardPerDifficulty = 175 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Mining" }, { AddPointType = "Miner" } } },
};

Mission {
	{ PresetName = "Dropships" },
	{ FriendlyName = "Disrupt Mining" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Dropships.lua" },
	{ MinReputation = 600 },
	{ Briefing = "Disrupt enemy mining operations and destroy all incoming drop ships. Brain presence recommended." },
	{ GoldRewardPerDifficulty = 750 },
	{ ReputationRewardPerDifficulty = 150 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Mining" }, { AddPointType = "Miner" }, { AddPointType = "Miner LZ" } } },
};

Mission {
	{ PresetName = "Zombies" },
	{ FriendlyName = "Zombie onslaught" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Zombies.lua" },
	{ MinReputation = 800 },
	{ Briefing = "Destroy hacked cloning vats producing aggressive unbaked bodies." },
	{ GoldRewardPerDifficulty = 800 },
	{ ReputationRewardPerDifficulty = 175 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Devices" }, { AddPointType = "Device" } } },
};

Mission {
	{ PresetName = "Defend" },
	{ FriendlyName = "Hold position" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Defend.lua" },
	{ MinReputation = 1000 },
	{ Briefing = "Assist allied troops and protect the base from incoming enemies. Brain presence recommended." },
	{ GoldRewardPerDifficulty = 1000 },
	{ ReputationRewardPerDifficulty = 200 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Base" }, { AddPointType = "LZ" } } },
};

Mission {
	{ PresetName = "Destroy" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Destroy.lua" },
	{ MinReputation = 1300 },
	{ Briefing = "Locate and destroy enemy data relays." },
	{ GoldRewardPerDifficulty = 1250 },
	{ ReputationRewardPerDifficulty = 200 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" }, { AddPointType = "Ambient Enemy" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Devices" }, { AddPointType = "Device" } } },
};

Mission {
	{ PresetName = "Squad" },
	{ FriendlyName = "Wipe squad" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Squad.lua" },
	{ MinReputation = 1500 },
	{ Briefing = "Locate and destroy enemy spec ops squad and their commander." },
	{ GoldRewardPerDifficulty = 1300 },
	{ ReputationRewardPerDifficulty = 220 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Squad" }, { AddPointType = "Commander" }, { AddPointType = "Trooper" } } },
};

Mission {
	{ PresetName = "Evacuate" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Evacuate.lua" },
	{ MinReputation = 1700 },
	{ Briefing = "Rescue and evacuate allied commander amid the enemy assault." },
	{ GoldRewardPerDifficulty = 1500 },
	{ ReputationRewardPerDifficulty = 300 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Commander" }, { AddPointType = "LZ" } } },
};

Mission {
	{ PresetName = "Skirmish" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Skirmish.lua" },
	{ Contract = false },
	{ Briefing = "Roaming factions fight over the place." },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" }, { AddPointType = "Ambient Enemy" }, { AddPointType = "Enemy LZ" } } },
};

Mission {
	{ PresetName = "Stragglers" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Stragglers.lua" },
	{ LocationKind = "Abandoned Vessel" },
	{ Contract = false },
	{ Briefing = "A mutiny has split a faction's crew aboard the vessel. Some of them may be friendly." },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" }, { AddPointType = "Ambient Enemy" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Vessel" }, { AddPointType = "Explore" } } },
};

Mission {
	{ PresetName = "Infestation" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Infestation.lua" },
	{ LocationKind = "Abandoned Vessel" },
	{ Contract = false },
	{ Briefing = "Zombies keep appearing aboard the wreck." },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" }, { AddPointType = "Ambient Enemy" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Systems" }, { AddPointType = "Clones Deploy" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Vessel" }, { AddPointType = "Explore" } } },
};

Mission {
	{ PresetName = "Standoff" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Standoff.lua" },
	{ LocationKind = "Abandoned Vessel" },
	{ Contract = false },
	{ Briefing = "Two factions fight each other aboard the wreck." },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Firefight" }, { AddPointType = "Team 1" }, { AddPointType = "Team 2" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Vessel" }, { AddPointType = "Explore" } } },
};

Mission {
	{ PresetName = "Boarding" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Boarding.lua" },
	{ LocationKind = "Vessel" },
	{ Contract = false },
	{ Briefing = "Board the ship of a faction that ambushed yours, and kill its commander." },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Commander" } } },
};
