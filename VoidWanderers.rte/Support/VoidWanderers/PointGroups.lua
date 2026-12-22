return {
	pointGroups = {
		["Deployment"] = {
			pointTypes = {
				{ name = "Beam Target", type = "Box", single = true },
				{ name = "Enemy LZ", type = "Vector" },
				{ name = "Ambient Enemy", type = "Vector" },
				{ name = "Crate", type = "Vector" },
			},
		},
		["Garrison"] = {
			pointTypes = {
				{ name = "Commander", type = "Vector", ordered = true },
				{ name = "Any", type = "Vector" },
				{ name = "Rifle", type = "Vector" },
				{ name = "Heavy", type = "Vector" },
				{ name = "Shotgun", type = "Vector" },
				{ name = "Turret", type = "Vector" },
				{ name = "Armor", type = "Vector" },
				{ name = "Sniper", type = "Vector" },
				{ name = "Base", type = "Box" },
				{ name = "Deck", type = "Box" },
				{ name = "LZ", type = "Vector" },
			},
		},
		["Mining"] = {
			pointTypes = {
				{ name = "Miner", type = "Vector" },
				{ name = "Miner Sentry", type = "Vector" },
				{ name = "Miner LZ", type = "Vector" },
			},
		},
		["Devices"] = {
			pointTypes = {
				{ name = "Device", type = "Vector" },
			},
		},
		["Squad"] = {
			pointTypes = {
				{ name = "Commander", type = "Vector", ordered = true },
				{ name = "Trooper", type = "Vector" },
			},
		},
		["Firefight"] = {
			pointTypes = {
				{ name = "Team 1", type = "Vector" },
				{ name = "Team 2", type = "Vector" },
				{ name = "Waypoint 1", type = "Vector", ordered = true, path = true },
				{ name = "Waypoint 2", type = "Vector", ordered = true, path = true },
			},
		},
		["Vessel"] = {
			pointTypes = {
				{ name = "Left Gates", type = "Box" },
				{ name = "Right Gates", type = "Box" },
				{ name = "Explore", type = "Vector" },
			},
		},
		["Systems"] = {
			pointTypes = {
				{ name = "Engine", type = "Vector" },
				{ name = "Ship Control Panel", type = "Vector", single = true },
				{ name = "Beam Box", type = "Box", single = true },
				{ name = "Storage Control Panel", type = "Vector", single = true },
				{ name = "Storage Input", type = "Box", single = true },
				{ name = "Clones Control Panel", type = "Vector", single = true },
				{ name = "Clones Deploy", type = "Vector", single = true },
				{ name = "Clones Input", type = "Vector", single = true },
				{ name = "Item Shop Control Panel", type = "Vector", single = true },
				{ name = "Clone Shop Control Panel", type = "Vector", single = true },
				{ name = "Clone Shop Deploy", type = "Vector", single = true },
			},
		},
	},
};
