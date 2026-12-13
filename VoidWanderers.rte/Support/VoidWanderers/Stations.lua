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
			planet = "TradeStar",
			position = Vector(25, 20),
			security = 60,
			playable = false,
			attributes = { "TRADESTAR" },
		},
		["TradeStar Pier #625"] = {
			planet = "TradeStar",
			position = Vector(-25, 20),
			security = 60,
			playable = false,
			attributes = { "TRADESTAR" },
		},
		["TradeStar Pier #707"] = {
			planet = "TradeStar",
			position = Vector(-1, 19),
			security = 60,
			playable = false,
			attributes = { "TRADESTAR" },
		},
		["Station Ypsilon-2"] = {
			planet = "CC-11Y",
			position = Vector(52, 50),
			security = 60,
			scenes = { "Station Ypsilon-2" },
			playable = false,
			attributes = { "BLACKMARKET" },
		},
		["Toha Shipyards"] = {
			planet = "CC-11Y",
			position = Vector(-32, -50),
			security = 60,
			scenes = { "Toha Shipyards" },
			playable = false,
			attributes = { "SHIPYARD" },
		},
	},
};
