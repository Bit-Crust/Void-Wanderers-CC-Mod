--[[
	Map Pack by Gotcha!
	http://forums.datarealms.com/viewtopic.php?f=24&t=12224
	Supported out of the box
]]
return {
	planets = {
		["MapPack-Snow"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/MP3-GTC-SNW.png",
			position = Vector(-26, 0),
		},
	},
	locations = {
		["Arctic Pole"] = {
			planet = "MapPack-Snow",
			position = Vector(-6, -9),
			goldPresent = true,
			scenes = { "Arctic Pole" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Summit"] = {
			planet = "MapPack-Snow",
			position = Vector(-0, -22),
			goldPresent = true,
			scenes = { "Summit" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Snow Cave"] = {
			planet = "MapPack-Snow",
			position = Vector(-2, -46),
			goldPresent = true,
			scenes = { "Snow Cave" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Missile Silo"] = {
			planet = "MapPack-Snow",
			position = Vector(-43, 9),
			goldPresent = true,
			scenes = { "Missile Silo" },
			missions = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Evacuate" },
		},
		["Glacier"] = {
			planet = "MapPack-Snow",
			position = Vector(-26, 13),
			goldPresent = true,
			scenes = { "Glacier" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Ice Caves"] = {
			planet = "MapPack-Snow",
			position = Vector(23, -2),
			goldPresent = true,
			scenes = { "Ice Caves" },
			missions = { "Assault", "Assassinate", "Zombies", "Destroy", "Squad", "Evacuate" },
		},
		["Cold Slabs"] = {
			planet = "MapPack-Snow",
			position = Vector(-6, 6),
			goldPresent = true,
			scenes = { "Cold Slabs" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Cliffside"] = {
			planet = "MapPack-Snow",
			position = Vector(21, 31),
			security = 10,
			goldPresent = true,
			scenes = { "Cliffside" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Ant Hill"] = {
			planet = "MapPack-Snow",
			position = Vector(40, -7),
			security = 10,
			goldPresent = true,
			scenes = { "Ant Hill" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Drilling Rig"] = {
			planet = "MapPack-Snow",
			position = Vector(14, -29),
			security = 10,
			goldPresent = true,
			scenes = { "Drilling Rig" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
	},
};
