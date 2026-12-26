LocationKind {
	{ PresetName = "Site" },
};

LocationKind {
	{ PresetName = "Abandoned Vessel" },
	{ Adrift = true },
	{ Classed = true },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Base" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Vessel" }, { AddPointType = "Explore" } } },
	{ SceneScriptPath = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua" },
};

LocationKind {
	{ PresetName = "Vessel" },
	{ Adrift = true },
	{ Classed = true },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Base" }, { AddPointType = "Commander" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Systems" }, { AddPointType = "Ship Control Panel" }, { AddPointType = "Beam Box" } } },
};

LocationKind {
	{ PresetName = "Trade Star" },
};

LocationKind {
	{ PresetName = "Black Market" },
};

LocationKind {
	{ PresetName = "Shipyard" },
};
