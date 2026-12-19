return {
	locationKinds = {
		["Site"] = {},
		["Abandoned Vessel"] = {
			adrift = true,
			classed = true,
			requires = { Garrison = { "Base" } },
			sceneScript = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
		},
		["Vessel"] = {
			adrift = true,
			classed = true,
			requires = {
				Garrison = { "Base", "Commander" },
				Systems = { "Ship Control Panel", "Beam Box" },
			},
		},
		["Trade Star"] = {},
		["Black Market"] = {},
		["Shipyard"] = {},
	},
};
