--[[
	Southlands by uberhen
	http://forums.datarealms.com/viewtopic.php?f=24&t=37713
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
		["Southlands"] = {
			planet = "Miranda",
			position = Vector(-12, 52),
			security = 15,
			scenes = { "Southlands" },
			missions = { "Assault", "Assassinate", "Defend", "Squad" },
		},
	},
};
