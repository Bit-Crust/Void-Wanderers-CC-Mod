return {
	missions = {
		["Deploy"] = {
			generic = true,
			pointTypes = {
				{ name = "PlayerLZ", type = "Vector", max = 8 },
				{ name = "EnemyLZ", type = "Vector", max = 8 },
				{ name = "PlayerUnit", type = "Vector", max = 16 },
				{ name = "AmbientEnemy", type = "Vector", max = 16 },
				{ name = "Crates", type = "Vector", max = 16 },
			},
		},
		["Enemy"] = {
			generic = true,
			maxSets = 6,
			pointTypes = {
				{ name = "Any", type = "Vector", max = 6 },
				{ name = "Rifle", type = "Vector", max = 6 },
				{ name = "Heavy", type = "Vector", max = 4 },
				{ name = "Shotgun", type = "Vector", max = 4 },
				{ name = "Defender", type = "Vector", max = 4 },
				{ name = "Armor", type = "Vector", max = 4 },
				{ name = "Sniper", type = "Vector", max = 4 },
				{ name = "Base", type = "Box", max = 16 },
				{ name = "LZ", type = "Vector", max = 12 },
			},
		},
		["Firefight"] = {
			name = "Vessel_Firefight",
			generic = true,
			maxSets = 6,
			pointTypes = {
				{ name = "Team 1", type = "Vector", max = 8 },
				{ name = "Team 2", type = "Vector", max = 8 },
				{ name = "Waypoint 1", type = "Vector", max = 6 },
				{ name = "Waypoint 2", type = "Vector", max = 6 },
			},
		},
		["Exploration"] = {
			name = "Vessel_exploration",
			generic = true,
			maxSets = 6,
			pointTypes = {
				{ name = "Explore", type = "Vector", max = 16 },
			},
		},
		["Assault"] = {
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Assault.lua",
			minReputation = -math.huge,
			briefing = "Attack the enemy installation and wipe out any enemy forces.",
			reputationRewardPerDifficulty = 100,
			maxSets = 6,
			pointTypes = {
			},
		},
		["Assassinate"] = {
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Assassinate.lua",
			briefing = "Locate and assassinate enemy commander.",
			goldRewardPerDifficulty = 600,
			reputationRewardPerDifficulty = 70,
			maxSets = 6,
			pointTypes = {
				{ name = "Commander", type = "Vector", max = 4 },
			},
		},
		["Mine"] = {
			name = "Establish Mining",
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Mine.lua",
			minReputation = 700,
			briefing = "Establish mining camp and protect enough miners from enemy. Brain presence recommended.",
			reputationRewardPerDifficulty = 175,
			maxSets = 6,
			pointTypes = {
				{ name = "Miners", type = "Vector", max = 6 },
				{ name = "MinerSentries", type = "Vector", max = 6 },
				{ name = "MinerLZ", type = "Vector", max = 6 },
			},
		},
		["Dropships"] = {
			name = "Disrupt Mining",
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Dropships.lua",
			minReputation = 600,
			briefing = "Disrupt enemy mining operations and destroy all incoming drop ships. Brain presence recommended.",
			goldRewardPerDifficulty = 750,
			reputationRewardPerDifficulty = 150,
			maxSets = 6,
			pointTypes = {
			},
		},
		["Zombies"] = {
			name = "Zombie onslaught",
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Zombies.lua",
			minReputation = 800,
			briefing = "Destroy hacked cloning vats producing aggressive unbaked bodies.",
			goldRewardPerDifficulty = 800,
			reputationRewardPerDifficulty = 175,
			maxSets = 6,
			pointTypes = {
				{ name = "Vat", type = "Vector", max = 8 },
			},
		},
		["Defend"] = {
			name = "Hold position",
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Defend.lua",
			minReputation = 1000,
			briefing = "Assist allied troops and protect the base from incoming enemies. Brain presence recommended.",
			goldRewardPerDifficulty = 1000,
			reputationRewardPerDifficulty = 200,
			maxSets = 6,
			pointTypes = {
			},
		},
		["Destroy"] = {
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Destroy.lua",
			minReputation = 1300,
			briefing = "Locate and destroy enemy data relays.",
			goldRewardPerDifficulty = 1250,
			reputationRewardPerDifficulty = 200,
			maxSets = 6,
			pointTypes = {
			},
		},
		["Squad"] = {
			name = "Wipe squad",
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Squad.lua",
			minReputation = 1500,
			briefing = "Locate and destroy enemy spec ops squad and their commander.",
			goldRewardPerDifficulty = 1300,
			reputationRewardPerDifficulty = 220,
			maxSets = 6,
			pointTypes = {
				{ name = "Commander", type = "Vector", max = 1 },
				{ name = "Trooper", type = "Vector", max = 4 },
			},
		},
		["Evacuate"] = {
			script = "VoidWanderers.rte/Activities/Tactics/Missions/Evacuate.lua",
			minReputation = 1700,
			briefing = "Rescue and evacuate allied commander amid the enemy assault.",
			goldRewardPerDifficulty = 1500,
			reputationRewardPerDifficulty = 300,
			maxSets = 6,
			pointTypes = {
				{ name = "Commander", type = "Vector", max = 4 },
			},
		},
	},
};
