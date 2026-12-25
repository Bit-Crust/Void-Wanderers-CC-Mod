PointSetKind {
	{ PresetName = "Deployment" },
	{ AddPointType = PointType { { Name = "Beam Target" }, { IsBox = true }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Enemy LZ" } } },
	{ AddPointType = PointType { { Name = "Ambient Enemy" } } },
	{ AddPointType = PointType { { Name = "Crate" } } },
};

PointSetKind {
	{ PresetName = "Garrison" },
	{ AddPointType = PointType { { Name = "Commander" }, { IsOrdered = true } } },
	{ AddPointType = PointType { { Name = "Any" } } },
	{ AddPointType = PointType { { Name = "Rifle" } } },
	{ AddPointType = PointType { { Name = "Heavy" } } },
	{ AddPointType = PointType { { Name = "Shotgun" } } },
	{ AddPointType = PointType { { Name = "Turret" } } },
	{ AddPointType = PointType { { Name = "Armor" } } },
	{ AddPointType = PointType { { Name = "Sniper" } } },
	{ AddPointType = PointType { { Name = "Base" }, { IsBox = true } } },
	{ AddPointType = PointType { { Name = "Deck" }, { IsBox = true } } },
	{ AddPointType = PointType { { Name = "LZ" } } },
};

PointSetKind {
	{ PresetName = "Mining" },
	{ AddPointType = PointType { { Name = "Miner" } } },
	{ AddPointType = PointType { { Name = "Miner Sentry" } } },
	{ AddPointType = PointType { { Name = "Miner LZ" } } },
};

PointSetKind {
	{ PresetName = "Devices" },
	{ AddPointType = PointType { { Name = "Device" } } },
};

PointSetKind {
	{ PresetName = "Squad" },
	{ AddPointType = PointType { { Name = "Commander" }, { IsOrdered = true } } },
	{ AddPointType = PointType { { Name = "Trooper" } } },
};

PointSetKind {
	{ PresetName = "Firefight" },
	{ AddPointType = PointType { { Name = "Team 1" } } },
	{ AddPointType = PointType { { Name = "Team 2" } } },
	{ AddPointType = PointType { { Name = "Waypoint 1" }, { IsOrdered = true }, { IsPath = true } } },
	{ AddPointType = PointType { { Name = "Waypoint 2" }, { IsOrdered = true }, { IsPath = true } } },
};

PointSetKind {
	{ PresetName = "Vessel" },
	{ AddPointType = PointType { { Name = "Left Gates" }, { IsBox = true } } },
	{ AddPointType = PointType { { Name = "Right Gates" }, { IsBox = true } } },
	{ AddPointType = PointType { { Name = "Explore" } } },
};

PointSetKind {
	{ PresetName = "Systems" },
	{ AddPointType = PointType { { Name = "Engine" } } },
	{ AddPointType = PointType { { Name = "Ship Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Beam Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Beam Box" }, { IsBox = true }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Storage Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Storage Input" }, { IsBox = true }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Clones Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Clones Deploy" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Clones Input" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Item Shop Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Clone Shop Control Panel" }, { IsSingle = true } } },
	{ AddPointType = PointType { { Name = "Clone Shop Deploy" }, { IsSingle = true } } },
};
