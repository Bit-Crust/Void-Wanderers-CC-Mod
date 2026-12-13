return {
	factions = {
		["Free Trade"] = {
			description = "The enabler of interstellar trade on the multi-civilizational scale and the hand that feeds most factions, so to speak. You probably do not want to make enemies with these guys.",
			modules = { "Base.rte" },
			playable = false,
			nature = "ORGANIC",
			brain = { "Base.rte/AI Box", price = 500 },
			craft = { "Base.rte/Rocket MK2", price = 500 },
			actors = {
				{ "Base.rte/Green Dummy", price = 150, unlockData = 500, type = "LIGHT", power = 5 },
				{ "Base.rte/Medic Drone", price = 240, unlockData = 1000, type = "LIGHT", power = 1, offset = Vector() },
				{ "Base.rte/Anti-Air Drone", price = 300, unlockData = 1400, type = "HEAVY", offset = Vector() },
				{ "Base.rte/TradeStar Turret", price = 200, unlockData = 800, power = 4, offset = Vector() },
			},
			items = {
				{ "Base.rte/Pistol", price = 20, unlockData = 500, power = 2 },
				{ "Base.rte/SMG", price = 40, unlockData = 900, type = "PISTOL", power = 3 },
				{ "Base.rte/Shotgun", price = 70, unlockData = 1000, type = "SHOTGUN", power = 3 },
				{ "Base.rte/Battle Rifle", price = 60, unlockData = 500 },
				{ "Base.rte/Rocket Launcher", price = 140, unlockData = 2000, power = 3 },
			},
		},
	},
};
