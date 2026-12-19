return {
	planets = {
		["TradeStar"] = {
			name = "FreeTrade TradeStar",
			glow = "VoidWanderers.rte/GUIs/Planets/Station.png",
			position = Vector(25, -20),
			scale = 0.05,
		},
		["CC-11Y"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/CC-11Y.png",
			position = Vector(27, 32),
		},
		["Chrysorrhoas"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/Chrysorrhoas.png",
			position = Vector(-15, 15),
		},
		["Earth"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/Earth.png",
			position = Vector(-12, 42),
		},
		["Miranda"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/Miranda.png",
			position = Vector(-43, 10),
		},
		["CC-23R"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/CC-23R.png",
			position = Vector(-26, 0),
		},
		["CC-11Y I"] = {
			glow = "VoidWanderers.rte/GUIs/Planets/CC-11Y I.png",
			position = Vector(28, 22),
			scale = 0.4
		},
	},
	locations = {
		["TradeStar Pier #792"] = {
			kind = "Trade Star",
			planet = "TradeStar",
			position = Vector(25, 20),
			security = 60,
			playable = false,
		},
		["TradeStar Pier #625"] = {
			kind = "Trade Star",
			planet = "TradeStar",
			position = Vector(-25, 20),
			security = 60,
			playable = false,
		},
		["TradeStar Pier #707"] = {
			kind = "Trade Star",
			planet = "TradeStar",
			position = Vector(-1, 19),
			security = 60,
			playable = false,
		},
		["Station Ypsilon-2"] = {
			kind = "Black Market",
			planet = "CC-11Y",
			position = Vector(52, 50),
			security = 60,
			playable = false,
		},
		["Toha Shipyards"] = {
			kind = "Shipyard",
			planet = "CC-11Y",
			position = Vector(-32, -50),
			security = 60,
			playable = false,
		},
	},
};
