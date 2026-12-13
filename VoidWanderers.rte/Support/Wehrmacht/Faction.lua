return {
	factions = {
		["Wehrmacht"] = {
			modules = { "Base.rte", "Wehrmacht.rte" },
			nature = "ORGANIC",
			preEquipped = true,
			craft = { "Wehrmacht.rte/Lwf.gPz Saucer D3", price = 120 },
			actors = {
				{ "Wehrmacht.rte/Volks Grenadier", price = 25, description = "Standard 2nd Regiment Infantrymen, conscripted fom the masses. These expendable soldiers are perfect for your light duties and forward infantry.", unlockData = 0, type = "LIGHT", power = 2, equipment = "RIFLE", itemsToRemove = { "Kar-98k", "Luger", "Panzerfaust", "Model 24" } },
				{ "Wehrmacht.rte/Sturm Infanterie", price = 120, description = "Elite stormtrooper. Armed with an STG-44, an M1912, and M39 grenades.", unlockData = 850, type = "HEAVY", power = 4, equipment = "RIFLE", itemsToRemove = { "StG44", "M1912", "M39", "M39" } },
				{ "Wehrmacht.rte/Scharfschutze", price = 130, description = "German sharpshooter. Armed with the deadly semi-automatic sniper rifle G43. As a back-up wapon carries the VSG 1-5, and two land mines for strategic sniping scenarios.", unlockData = 1000, type = "LIGHT", power = 4, equipment = "SNIPER", itemsToRemove = { "Gewehr 43", "C96", "S-mine", "S-mine" } },
				{ "Wehrmacht.rte/Fallschirmjager", price = 185, description = "Elite paratroopers, masters of camoflauge, equipped with an FG-42, P-24 Revolver, and a deployable recoilless AT rifle.", unlockData = 1500, type = "LIGHT", power = 6, equipment = "SNIPER", itemsToRemove = { "FG42", "P-24 Revolver", "Deployable AT Rifle", "SD2 Designator" } },
				{ "Wehrmacht.rte/Flammenkrieger", price = 350, description = "Mrrph mrrph!", unlockData = 2000, type = "HEAVY", power = 7, equipment = "SHOTGUN", itemsToRemove = { "MP40" }, discardableItems = { "Der Flammenkrieg" } },
				{ "Wehrmacht.rte/20mm FlaK 88", price = 235, description = "", unlockData = 950, type = "TURRET", power = 6, offset = Vector(), equipment = "HEAVY" },
			},
			items = {
				{ "Base.rte/Light Digger", price = 10, description = "Lightest in the digger family. Cheapest of them all and works as a nice melee weapon on soft targets.", unlockData = 0 },
				{ "Base.rte/Medium Digger", price = 40, description = "Stronger digger. This one can pierce rocks with some effort and dig impressive tunnels and its melee weapon capabilities are much greater.", unlockData = 500, power = 4 },
				{ "Base.rte/Heavy Digger", description = "Heaviest and the most powerful of them all. Eats concrete with great hunger and allows you to make complex mining caves incredibly fast. Shreds anyone unfortunate who stand in its way.", unlockData = 1000, power = 8 },
				{ "Base.rte/Riot Shield", unlockData = 500, power = 1 },
			},
		},
	},
};
