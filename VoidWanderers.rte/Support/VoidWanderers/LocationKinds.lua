return {
	locationKinds = {
		["Site"] = {
			attributes = {
				{ id = "NOBOMBS", name = "Can't be bombed" },
			},
		},
		["Abandoned Vessel"] = {
			attributes = {
				{ id = "NOBOMBS", name = "Can't be bombed" },
			},
			sceneScript = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
		},
		["Vessel"] = {
			attributes = {
				{ id = "NOBOMBS", name = "Can't be bombed" },
				{ id = "SCOUT", name = "Ambushes as scout" },
				{ id = "CORVETTE", name = "Ambushes as corvette" },
				{ id = "FRIGATE", name = "Ambushes as frigate" },
				{ id = "DESTROYER", name = "Ambushes as destroyer" },
				{ id = "CRUISER", name = "Ambushes as cruiser" },
				{ id = "BATTLESHIP", name = "Ambushes as battleship" },
			},
		},
		["Trade Star"] = {},
		["Black Market"] = {},
		["Shipyard"] = {},
	},
};
