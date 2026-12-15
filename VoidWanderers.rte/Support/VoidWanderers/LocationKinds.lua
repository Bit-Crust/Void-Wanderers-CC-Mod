return {
	locationKinds = {
		["Site"] = {
			allows = { "Vessel" },
		},
		["Abandoned Vessel"] = {
			adrift = true,
			requires = { Vessel = { "Interior" } },
			sceneScript = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
		},
		["Vessel"] = {
			adrift = true,
			classed = true,
			requires = {
				Vessel = { "Interior" },
				Systems = { "Brain Spawn", "Away Team Spawn", "Ship Control Panel", "Beam Control Panel", "Beam Box" },
			},
		},
		["Trade Star"] = {},
		["Black Market"] = {},
		["Shipyard"] = {},
	},
};
