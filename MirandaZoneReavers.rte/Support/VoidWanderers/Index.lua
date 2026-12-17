return {
	factions = {
		["Miranda Zone Reavers"] = {
			description = "Savages who raid together and answer to nobody. They hold no territory, honor no contracts and have no friends.",
			modules = { "Base.rte", "MirandaZoneReavers.rte" },
			playable = false,
		},
	},
	encounters = {
		["REAVERS"] = { script = "MirandaZoneReavers.rte/Support/VoidWanderers/Encounters/Reavers.lua" },
	},
};
