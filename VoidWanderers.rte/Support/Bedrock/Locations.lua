--[[
	Aspect's Scene Pack 1.0! by Aspect
	http://forums.datarealms.com/viewtopic.php?f=24&t=31954
	Supported out of the box
]]
return {
	planets = {
		["Miranda"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/Miranda.png",
			position = Vector(-43, 10),
		},
	},
	locations = {
		["Canyons"] = {
			planet = "Miranda",
			position = Vector(29, 5),
			security = 35,
			goldPresent = true,
			scenes = { "Canyons" },
			missions = { "Assault", "Assassinate", "Dropships", "Mine", "Defend", "Squad" },
		},
	},
};
