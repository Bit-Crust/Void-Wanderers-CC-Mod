--[[
	Cliffside by Lizardheim
	http://forums.datarealms.com/viewtopic.php?f=24&t=19321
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
		["Mirokan's Cliffside"] = {
			planet = "Miranda",
			position = Vector(51, -25),
			security = 25,
			scenes = { "Mirokan's Cliffside" },
			missions = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Squad" },
		},
	},
};
