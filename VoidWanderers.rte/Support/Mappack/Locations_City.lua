--[[
	Map Pack by Gotcha!
	http://forums.datarealms.com/viewtopic.php?f=24&t=12224
	Supported out of the box
]]
return {
	planets = {
		["MapPack-City"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/MP3-GTC-CTY.png",
			position = Vector(-15, 15),
		},
	},
	locations = {
		["Suburbs"] = {
			planet = "MapPack-City",
			position = Vector(27, 22),
			security = 10,
			goldPresent = true,
			scenes = { "Suburbs" },
			missions = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Tenements"] = {
			planet = "MapPack-City",
			position = Vector(-2, 54),
			goldPresent = true,
			scenes = { "Tenements" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy" },
		},
		["Towers"] = {
			planet = "MapPack-City",
			position = Vector(-24, -28),
			goldPresent = true,
			scenes = { "Towers" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy" },
		},
		["City Prison"] = {
			planet = "MapPack-City",
			position = Vector(-45, 19),
			goldPresent = true,
			scenes = { "City Prison" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["The Bank"] = {
			planet = "MapPack-City",
			position = Vector(-10, -22),
			security = 20,
			goldPresent = true,
			scenes = { "The Bank" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Skyrise"] = {
			planet = "MapPack-City",
			position = Vector(32, 32),
			goldPresent = true,
			scenes = { "Skyrise" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Office"] = {
			planet = "MapPack-City",
			position = Vector(27, -40),
			security = 10,
			goldPresent = true,
			scenes = { "Office" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["The Projects"] = {
			planet = "MapPack-City",
			position = Vector(17, -24),
			security = 10,
			goldPresent = true,
			scenes = { "The Projects" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Sewers"] = {
			planet = "MapPack-City",
			position = Vector(-7, 44),
			security = 10,
			goldPresent = true,
			scenes = { "Sewers" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["UniTec"] = {
			planet = "MapPack-City",
			position = Vector(0, -33),
			security = 10,
			goldPresent = true,
			scenes = { "UniTec" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
	},
};
