--[[
	Map Pack by Gotcha!
	http://forums.datarealms.com/viewtopic.php?f=24&t=12224
	Supported out of the box
]]
return {
	planets = {
		["MapPack-Earth"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/MP3-GTC-RTH.png",
			position = Vector(-12, 42),
		},
	},
	locations = {
		["Wastelands"] = {
			planet = "MapPack-Earth",
			position = Vector(-34, 27),
			goldPresent = true,
			scenes = { "Wastelands" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Excavation"] = {
			planet = "MapPack-Earth",
			position = Vector(-7, 12),
			goldPresent = true,
			scenes = { "Excavation" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Evacuate" },
		},
		["Ragnarok"] = {
			planet = "MapPack-Earth",
			position = Vector(-14, 31),
			goldPresent = true,
			scenes = { "Ragnarok" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Gryphon"] = {
			planet = "MapPack-Earth",
			position = Vector(25, 9),
			description = "Gryphon",
			security = 30,
			goldPresent = true,
			scenes = { "Gryphon" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Old Dam"] = {
			planet = "MapPack-Earth",
			position = Vector(23, -22),
			security = 20,
			goldPresent = true,
			scenes = { "Old Dam" },
			missions = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Station 134"] = {
			planet = "MapPack-Earth",
			position = Vector(14, 8),
			goldPresent = true,
			scenes = { "Station 134" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Dry Flats"] = {
			planet = "MapPack-Earth",
			position = Vector(-8, -45),
			goldPresent = true,
			scenes = { "Dry Flats" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad" },
		},
		["Snaggleteeth"] = {
			planet = "MapPack-Earth",
			position = Vector(34, -39),
			security = 10,
			goldPresent = true,
			scenes = { "Snaggleteeth" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Sand Crawler"] = {
			planet = "MapPack-Earth",
			position = Vector(-14, -39),
			security = 10,
			goldPresent = true,
			scenes = { "Sand Crawler" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Bunker S57-A"] = {
			planet = "MapPack-Earth",
			position = Vector(-18, -29),
			security = 10,
			goldPresent = true,
			scenes = { "Bunker S57-A" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
	},
};
