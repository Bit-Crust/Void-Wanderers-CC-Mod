return {
	planet = "",
	position = Vector(0, 0),
	missions = {},
	attributes = { "ABANDONEDVESSEL", "NOTMISSIONASSIGNABLE", "ALWAYSUNSEEN", "TEMPLOCATION", "NOBOMBS" },
	scripts = {
		"VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Firefight.lua",
		"VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Faction.lua",
		"VoidWanderers.rte/Activities/Tactics/Missions/AbandonedVessel_Zombies.lua",
	},
	sceneScript = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
};
