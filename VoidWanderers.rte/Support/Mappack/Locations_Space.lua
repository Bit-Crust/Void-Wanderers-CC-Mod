--[[
	Map Pack by Gotcha!
	http://forums.datarealms.com/viewtopic.php?f=24&t=12224
	Supported out of the box
]]
return {
	planets = {
		["MapPack-Space"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/MP3-GTC-SPC.png",
			position = Vector(28, 22),
		},
	},
	locations = {
		["Command"] = {
			planet = "MapPack-Space",
			position = Vector(3, -32),
			goldPresent = true,
			scenes = { "Command" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad" },
		},
		["Craters"] = {
			planet = "MapPack-Space",
			position = Vector(29, 17),
			goldPresent = true,
			scenes = { "Craters" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Asteroids"] = {
			planet = "MapPack-Space",
			position = Vector(-50, 50),
			goldPresent = true,
			scenes = { "Asteroids" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Evacuate" },
		},
		["Outpost"] = {
			planet = "MapPack-Space",
			position = Vector(6, -16),
			goldPresent = true,
			scenes = { "Outpost" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Comm Tower"] = {
			planet = "MapPack-Space",
			position = Vector(-28, 27),
			goldPresent = true,
			scenes = { "Comm Tower" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["The Dig"] = {
			planet = "MapPack-Space",
			position = Vector(29, -16),
			goldPresent = true,
			scenes = { "The Dig" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Nova"] = {
			planet = "MapPack-Space",
			position = Vector(25, 3),
			security = 10,
			goldPresent = true,
			scenes = { "Nova" },
			missions = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Hollow"] = {
			planet = "MapPack-Space",
			position = Vector(34, -39),
			security = 10,
			goldPresent = true,
			scenes = { "Hollow" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["Colony"] = {
			planet = "MapPack-Space",
			position = Vector(-8, -19),
			security = 10,
			goldPresent = true,
			scenes = { "Colony" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad", "Evacuate" },
		},
		["In-Flight"] = {
			planet = "MapPack-Space",
			position = Vector(50, -50),
			security = 10,
			scenes = { "In-Flight" },
			missions = { "Squad" },
		},
	},
};
