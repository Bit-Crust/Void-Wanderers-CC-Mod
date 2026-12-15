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
