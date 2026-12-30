local Classes = {};

--A property is a Lua value, the name of one of the constants of a table, an object of a class that is a part, or else the name
--of a preset, either one of these classes or one of the game's own actors and devices. A property named Add and something adds
--it to a list named for the thing: AddOffer to Offers. A part that is optional is left out alone if there is a mistake in it,
--and any other part takes what it is in with it.
Classes.classes = {
	PointType = {
		isPart = true,
		properties = { Name = "string", IsBox = "boolean", IsSingle = "boolean", IsOrdered = "boolean", IsPath = "boolean" },
		defaults = { IsBox = false, IsSingle = false, IsOrdered = false, IsPath = false },
		required = { "Name" },
	},
	Requirement = {
		isPart = true,
		properties = { PointSetKind = "PointSetKind", AddPointType = "string" },
		required = { "PointSetKind" },
	},
	Garrison = {
		isPart = true,
		properties = { Set = "number", Rooms = "number", Posts = "number" },
		required = { "Set", "Rooms", "Posts" },
	},
	Offer = {
		isPart = true,
		isOptional = true,
		properties = {
			Actor = "Actor",
			Device = "Device",
			Bomb = "Device",
			Price = "number",
			Description = "string",
			MinReputation = "number",
			Type = "string",
			Power = "number",
			Offset = "Vector",
			Equipment = "WeaponTypes",
			AddRemovedItem = "string",
			AddDiscardedItem = "string",
		},
	},
	Track = {
		isPart = true,
		isOptional = true,
		properties = { Type = "MusicTypes", FilePath = "FilePath" },
		required = { "Type", "FilePath" },
	},
	PointSetKind = {
		properties = { AddPointType = "PointType" },
	},
	LocationKind = {
		properties = { FriendlyName = "string", Adrift = "boolean", Classed = "boolean", AddRequirement = "Requirement", SceneScriptPath = "FilePath" },
		defaults = { Adrift = false, Classed = false },
	},
	Mission = {
		properties = {
			FriendlyName = "string",
			ScriptPath = "FilePath",
			LocationKind = "LocationKind",
			Contract = "boolean",
			MinReputation = "number",
			Briefing = "string",
			GoldRewardPerDifficulty = "number",
			ReputationRewardPerDifficulty = "number",
			GarrisonDensityPerDifficulty = "number",
			AddRequirement = "Requirement",
		},
		defaults = { LocationKind = "Site", Contract = true, MinReputation = 0, Briefing = "", GoldRewardPerDifficulty = 0, ReputationRewardPerDifficulty = 0, GarrisonDensityPerDifficulty = 0 },
		required = { "ScriptPath" },
	},
	Planet = {
		properties = { FriendlyName = "string", GlowPath = "string", Position = "Vector", Scale = "number" },
		defaults = { Scale = 1 },
	},
	Location = {
		properties = {
			FriendlyName = "string",
			Kind = "LocationKind",
			Class = "string",
			Planet = "Planet",
			Position = "Vector",
			Description = "string",
			Security = "number",
			Playable = "boolean",
			Bombable = "boolean",
			AddMission = "Mission",
			AddGarrison = "Garrison",
			SceneScriptPath = "FilePath",
		},
		defaults = { Kind = "Site", Description = "", Security = 0, Playable = true, Bombable = true },
	},
	Vessel = {
		properties = { FriendlyName = "string", Scene = "string", Price = "number" },
		defaults = { Price = 0 },
	},
	Encounter = {
		properties = { ScriptPath = "FilePath" },
		required = { "ScriptPath" },
	},
	PirateBand = {
		properties = {
			Captain = "string",
			Ship = "string",
			Fee = "number",
			AddActor = "Actor",
			AddDevice = "Device",
			AddGrenade = "Device",
			Units = "number",
			Burst = "number",
			Interval = "number",
			GreetingMessage = "string",
			BribeMessage = "string",
			DebtMessage = "string",
			BrokeMessage = "string",
			HostileMessage = "string",
			DefeatMessage = "string",
		},
		required = { "Captain", "Ship", "Fee", "Units", "Burst", "Interval" },
	},
	Soundtrack = {
		properties = { AddTrack = "Track" },
	},
	Faction = {
		properties = {
			FriendlyName = "string",
			Description = "string",
			Playable = "boolean",
			Nature = "FactionNatureTypes",
			Brain = "Actor",
			Craft = "Actor",
			BrainHuntRatio = "number",
			AddPreferredBrainWeapon = "WeaponTypes",
			PreEquipped = "boolean",
			AddUnassignableUnit = "string",
			IngroupPreference = "boolean",
			StaticInvolvement = "boolean",
		},
		defaults = { Description = "", Playable = true, PreEquipped = false, IngroupPreference = false, StaticInvolvement = false },
	},
	Catalog = {
		properties = { Faction = "Faction", Market = "MarketTypes", AddOffer = "Offer" },
	},
};

--Presets are finished in this order, so that each finds what it names finished.
Classes.order = { "PointSetKind", "LocationKind", "Mission", "Planet", "Location", "Vessel", "Encounter", "PirateBand", "Soundtrack", "Faction", "Catalog" };

Classes.vesselStats = { "ClonesCapacity", "StorageCapacity", "LifeSupport", "Communication", "Speed", "Turrets", "TurretStorage", "BombBays", "BombStorage" };

for _, stat in ipairs(Classes.vesselStats) do
	for _, bound in ipairs({ "Start", "Max" }) do
		Classes.classes.Vessel.properties[bound .. stat] = "number";
		Classes.classes.Vessel.defaults[bound .. stat] = 0;
	end
end

for _, className in ipairs(Classes.order) do
	Classes.classes[className].properties.PresetName = "string";
	Classes.classes[className].properties.CopyOf = "string";
end

--The rest of what makes an object of a class whole, once the presets it names are found and its defaults are given. It gives
--what is wrong with the object, if anything is, or false to leave it out without a word.
Classes.finish = {};

function Classes.finish.Requirement(requirement, registry)
	local pointSetKind = registry.presets.PointSetKind[requirement.PointSetKind];

	if not pointSetKind then
		return false;
	end

	for _, name in ipairs(requirement.PointTypes) do
		local found = false;

		for _, pointType in ipairs(pointSetKind.PointTypes) do
			found = found or pointType.Name == name;
		end

		if not found then
			return requirement.PointSetKind .. " has no points " .. name .. ".";
		end
	end
end

function Classes.finish.Offer(offer, registry)
	local constants = registry.activity.constants;
	local offered = offer.Actor or offer.Device or offer.Bomb;

	if not offered then
		return false;
	end

	local preset = registry:entity(offered);
	local types = offer.Actor and constants.ActorTypes or constants.WeaponTypes;
	offer.kind = offer.Actor and "Actor" or offer.Device and "Device" or "Bomb";
	offer.preset, offer.module, offer.class = offered.preset, offered.module, offered.class;

	if type(offer.Type) == "string" then
		if not types[offer.Type] then
			return "Type can't be " .. offer.Type .. ".";
		end

		offer.Type = types[offer.Type];
	end

	offer.Type = offer.Type or registry.derivation.typeOf(registry, preset, offer.kind);
	offer.Price = offer.Price or preset:GetGoldValue(0, 1, 1);
	offer.Description = offer.Description or preset.Description;
	offer.MinReputation = offer.MinReputation or offer.Price * registry.derivation.reputationPerPrice[offer.kind];
	offer.Power = offer.Power or math.ceil((offer.MinReputation + 1) / (offer.Actor and 400 or 250));
	offer.Offset = offer.Offset or (offer.class == "ACrab" and Vector(0, 12) or Vector());
end

function Classes.finish.Mission(mission, registry)
	local kind = registry.presets.LocationKind[mission.LocationKind];

	if not kind then
		return false;
	elseif mission.Contract and kind.Adrift then
		return "Mission is a contract for a " .. mission.LocationKind .. ", which no ship can fly to.";
	end
end

function Classes.finish.Planet(planet)
	planet.Position = planet.Position or Vector();
end

function Classes.finish.Location(location, registry)
	local vesselClasses = registry.activity.constants.VesselClasses;
	local kind = registry.presets.LocationKind[location.Kind];

	if not kind then
		return false;
	end

	location.Position = location.Position or Vector();

	for i = #location.Missions, 1, -1 do
		local mission = registry.presets.Mission[location.Missions[i]];

		if mission and mission.LocationKind ~= location.Kind then
			registry.report(location.origin, "Mission " .. location.Missions[i] .. " isn't for a " .. location.Kind .. ".");
			table.remove(location.Missions, i);
		end
	end

	--What is adrift has no gravity to drop bombs by, and is nowhere that anyone contests.
	if kind.Adrift then
		location.Planet = nil;
		location.Position = Vector();
		location.Bombable = false;
		location.Security = nil;
	end

	if kind.Classed then
		local isKnown = false;

		for _, class in ipairs(vesselClasses) do
			isKnown = isKnown or class == location.Class;
		end

		if not isKnown then
			return "Class can't be " .. tostring(location.Class) .. ".";
		end
	else
		location.Class = nil;
	end

	if location.Playable and not registry.sceneModules[location.id] then
		registry.report(location.origin, location.id .. " is not the name of any scene, so no team can be deployed there.");
		location.Playable = false;
	end
end

--An encounter's script may give an isEligible(activity) function.
function Classes.finish.Encounter(encounter)
	encounter.isEligible = encounter.isEligible or dofile(encounter.ScriptPath).isEligible;
end

function Classes.finish.PirateBand(band)
	if #band.Actors == 0 then
		return false;
	end
end

function Classes.finish.Faction(faction, registry)
	local constants = registry.activity.constants;
	faction.Brain = faction.Brain or registry:describe("Actor", "Base.rte/Brain Robot");
	faction.Craft = faction.Craft or registry:describe("Actor", "Base.rte/Dropship MK1");
	faction.Nature = faction.Nature or constants.FactionNatureTypes.SYNTHETIC;

	if #faction.PreferredBrainWeapons == 0 then
		faction.PreferredBrainWeapons = { constants.WeaponTypes.DIGGER, constants.WeaponTypes.RIFLE };
	end
end

function Classes.finish.Catalog(catalog)
	if (catalog.Faction == nil) == (catalog.Market == nil) then
		return "Catalog must be for either a Faction or a Market.";
	end
end

return Classes;
