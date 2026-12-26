local Derivation = {};

Derivation.reputationPerPrice = { Actor = 14, Device = 18, Bomb = 0 };

Derivation.baseOffers = {
	{ { Actor = "Base.rte/Medic Drone" }, { Type = "ARMOR" }, { MinReputation = 1300 }, { Power = 0 } },
	{ { Device = "Base.rte/Remote Explosive" }, { Type = "GRENADE" }, { MinReputation = 500 }, { Power = 1 } },
	{ { Device = "Base.rte/Anti Personnel Mine" }, { Type = "GRENADE" }, { MinReputation = 1000 }, { Power = 0 } },
	{ { Device = "Base.rte/Light Digger" }, { Type = "DIGGER" }, { MinReputation = 0 }, { Power = 1 } },
	{ { Device = "Base.rte/Medium Digger" }, { Type = "DIGGER" }, { MinReputation = 600 }, { Power = 3 } },
	{ { Device = "Base.rte/Heavy Digger" }, { Type = "DIGGER" }, { MinReputation = 1200 }, { Power = 5 } },
	{ { Device = "Base.rte/Detonator" }, { Type = "TOOL" }, { MinReputation = 500 }, { Power = 0 } },
	{ { Device = "Base.rte/Grapple Gun" }, { Type = "TOOL" }, { MinReputation = 800 }, { Power = 0 } },
	{ { Device = "Base.rte/Medikit" }, { Type = "TOOL" }, { MinReputation = 700 }, { Power = 3 } },
	{ { Device = "Base.rte/Disarmer" }, { Type = "TOOL" }, { MinReputation = 900 }, { Power = 0 } },
	{ { Device = "Base.rte/Constructor" }, { Type = "TOOL" }, { MinReputation = 1000 }, { Power = 0 } },
	{ { Device = "Base.rte/Scanner" }, { Type = "TOOL" }, { MinReputation = 800 }, { Power = 0 } },
	{ { Device = "Base.rte/Riot Shield" }, { Type = "SHIELD" }, { MinReputation = 500 }, { Power = 1 } },
};

--The type that a preset's groups give it, the last of them deciding.
function Derivation.typeOf(registry, preset, kind)
	local constants = registry.activity.constants;
	local presetType = kind == "Actor" and constants.ActorTypes.LIGHT
		or preset.ClassName == "TDExplosive" and constants.WeaponTypes.GRENADE
		or preset.ClassName == "HDFirearm" and constants.WeaponTypes.RIFLE
		or constants.WeaponTypes.TOOL;

	for _, group in ipairs(kind == "Actor" and constants.ActorGroups or constants.WeaponGroups) do
		if preset:IsInGroup(group[1]) then
			presetType = group[2];
		end
	end

	return presetType;
end

function Derivation.define(registry, className, moduleName, properties)
	local origin = moduleName .. " (derived)";

	for i, property in ipairs(properties) do
		if property.AddOffer then
			properties[i] = { AddOffer = registry:read("Offer", property.AddOffer, moduleName, origin) };
		end
	end

	registry:read(className, properties, moduleName, origin);
end

--A module marked as a faction is one by its own name, unless it defines a faction or a catalog.
function Derivation.defineFactions(registry, modules)
	local defining = {};

	for _, className in ipairs({ "Faction", "Catalog" }) do
		for _, preset in ipairs(registry.presets[className]) do
			defining[preset.ModuleName] = true;
		end
	end

	for _, module in ipairs(modules) do
		if module.IsFaction and not defining[module.FileName] then
			Derivation.define(registry, "Faction", module.FileName, { { PresetName = module.FriendlyName }, { Description = module.Description } });
		end
	end
end

--A faction with no catalog of its own module's has what is buyable in the module. A module without a faction gives artifacts.
function Derivation.defineCatalogs(registry, modules)
	local supplied = {};
	local ofFaction = {};

	for _, catalog in ipairs(registry.presets.Catalog) do
		local faction = catalog.Faction and registry:find("Faction", catalog.Faction, catalog.lineage);

		if faction and faction.ModuleName == catalog.ModuleName then
			supplied[faction] = true;
		end
	end

	for _, faction in ipairs(registry.presets.Faction) do
		ofFaction[faction.ModuleName] = true;

		if not supplied[faction] then
			Derivation.defineFactionCatalog(registry, faction);
		end
	end

	for _, module in ipairs(modules) do
		if module.FileName ~= "VoidWanderers.rte" and not module.IsFaction then
			Derivation.defineArtifacts(registry, module);
		end
	end
end

function Derivation.isDevice(entity)
	return entity.ClassName == "HDFirearm" or entity.ClassName == "TDExplosive" or entity.ClassName == "HeldDevice";
end

--The game's own modules say Bombs - Payloads, and some mods say only Payloads.
function Derivation.isPayload(entity)
	return entity:HasObjectInGroup("Bombs - Payloads") or entity:HasObjectInGroup("Payloads");
end

function Derivation.defineFactionCatalog(registry, faction)
	local constants = registry.activity.constants;
	local weaponTypes = constants.WeaponTypes;
	local reputationPerPrice = Derivation.reputationPerPrice;
	local offers = { Actor = {}, Device = {}, Bomb = {} };
	local brain = nil;

	for entity in PresetMan:GetDataModule(PresetMan:GetModuleID(faction.ModuleName)).Presets do
		local name = entity:GetModuleAndPresetName();

		if Derivation.isDevice(entity) and ToMOSRotating(entity).Buyable and not ToMovableObject(entity).MissionCritical then
			entity = ToMOSRotating(entity);
			local price = entity:GetGoldValue(0, 1, 1);

			if Derivation.isPayload(entity) then
				table.insert(offers.Bomb, { name = name, price = price, reputation = price * 16, power = 0 });
			else
				table.insert(offers.Device, Derivation.deviceOffer(entity, name, price, constants));
			end
		elseif (entity.ClassName == "AHuman" or entity.ClassName == "ACrab") and ToMOSRotating(entity).Buyable then
			entity = ToActor(entity);

			if entity:HasObjectInGroup("Brains") then
				brain = name;
			else
				local offer = { name = name, class = entity.ClassName, price = entity:GetGoldValue(0, 1, 1), type = constants.ActorTypes.LIGHT };
				offer.reputation = offer.price * reputationPerPrice.Actor;
				offer.power = math.ceil((offer.reputation + 1) / 400);
				offer.hasFlesh = entity.ClassName == "AHuman" and ToAHuman(entity).Head and ToAHuman(entity).Head.Material.PresetName:find("Flesh") ~= nil;

				for _, group in ipairs(constants.ActorGroups) do
					if entity:HasObjectInGroup(group[1]) then
						offer.type = group[2];
					end
				end

				table.insert(offers.Actor, offer);
			end
		end
	end

	--The cheapest rifle, pistol and human are to be had from the start, or whatever comes nearest to them.
	local function starterOf(candidates, field, preferred)
		local starter = nil;

		for _, offer in ipairs(candidates) do
			if
				not starter
				or (starter[field] ~= preferred and offer[field] == preferred)
				or (starter[field] == offer[field] and offer.price < starter.price)
			then
				starter = offer;
			end
		end

		return starter;
	end

	local ranged = {};

	for _, offer in ipairs(offers.Device) do
		table.insert(ranged, not offer.isMelee and offer or nil);
	end

	local starterActor = starterOf(offers.Actor, "class", "AHuman");
	local starters = {
		[starterActor or false] = true,
		[starterOf(offers.Device, "type", weaponTypes.RIFLE) or false] = true,
		[starterOf(ranged, "type", weaponTypes.PISTOL) or false] = true,
	};

	if starterActor and starterActor.hasFlesh then
		faction.Nature = faction.Nature or constants.FactionNatureTypes.ORGANIC;
	end

	faction.Brain = faction.Brain or brain;
	faction.BrainHuntRatio = faction.BrainHuntRatio or 40;

	local properties = { { PresetName = "Derived " .. faction.PresetName }, { Faction = faction.ModuleName .. "/" .. faction.PresetName } };

	for _, offer in ipairs(Derivation.baseOffers) do
		table.insert(properties, { AddOffer = offer });
	end

	for _, kind in ipairs({ "Actor", "Device", "Bomb" }) do
		for _, offer in ipairs(offers[kind]) do
			local offerProperties = { { [kind] = offer.name }, { MinReputation = starters[offer] and 0 or offer.reputation }, { Power = offer.power } };

			if offer.type then
				table.insert(offerProperties, { Type = registry.nameOf(kind == "Actor" and constants.ActorTypes or weaponTypes, offer.type) });
			end

			table.insert(properties, { AddOffer = offerProperties });
		end
	end

	Derivation.define(registry, "Catalog", faction.ModuleName, properties);
end

function Derivation.deviceOffer(entity, name, price, constants)
	local weaponTypes = constants.WeaponTypes;
	local offer = { name = name, price = price, reputation = price * Derivation.reputationPerPrice.Device, type = weaponTypes.RIFLE, isMelee = entity:HasObjectInGroup("Weapons - Melee") };

	for _, group in ipairs(constants.WeaponGroups) do
		if entity:HasObjectInGroup(group[1]) then
			offer.type = group[2];
		end
	end

	if IsHDFirearm(entity) then
		entity = ToHDFirearm(entity);

		--Secondary weapons require more reputation because they're cheap already
		if entity:HasObjectInGroup("Weapons - Secondary") then
			offer.reputation = offer.reputation * 1.8;
		end

		if entity:HasObjectInGroup("Weapons - Explosive") then
			offer.reputation = offer.reputation * 1.1;
		end

		if entity.FullAuto then
			offer.reputation = offer.reputation * 1.1;
		end

		if
			entity:HasObjectInGroup("Weapons - CQB")
			or (
				entity:HasObjectInGroup("Weapons")
				and entity.ParticleSpreadRange >= 5
				and (
					entity.Magazine
					and entity.Magazine.NextRound
					and (entity.Magazine.NextRound.ParticleCount > 1 or entity.Magazine.NextRound.NextParticle.ClassName == "AEmitter")
				)
			)
		then
			offer.type = weaponTypes.SHOTGUN;
		end
	elseif IsTDExplosive(entity) then
		--Bombs/grenades also require more reputation because they're cheap already
		if entity:HasObjectInGroup("Bombs") then
			offer.reputation = offer.reputation * 1.8;
		end

		offer.type = weaponTypes.GRENADE;
	end

	offer.power = math.ceil((offer.reputation + 1) / 250);
	offer.reputation = math.floor(offer.reputation + 0.5);
	return offer;
end

--What can be bought or found at random is an artifact, and a payload is a bomb that anyone sells.
function Derivation.defineArtifacts(registry, module)
	local artifacts = { { PresetName = "Derived Artifacts" }, { Market = "ARTIFACTS" } };
	local bombs = { { PresetName = "Derived Bombs" }, { Market = "TRADE_STAR" } };

	for entity in module.Presets do
		if IsMOSRotating(entity) then
			local preset = ToMOSRotating(entity);
			local name = preset:GetModuleAndPresetName();

			if (preset.Buyable and preset.RandomWeight ~= 0) or preset:HasObjectInGroup("Artifact") then
				if Derivation.isDevice(preset) then
					local isPayload = Derivation.isPayload(preset);
					table.insert(isPayload and bombs or artifacts, { AddOffer = { { [isPayload and "Bomb" or "Device"] = name } } });
				elseif preset.ClassName == "AHuman" or preset.ClassName == "ACrab" then
					table.insert(artifacts, { AddOffer = { { Actor = name } } });
				end
			end
		end
	end

	for _, properties in ipairs({ artifacts, bombs }) do
		if #properties > 2 then
			Derivation.define(registry, "Catalog", module.FileName, properties);
		end
	end
end

return Derivation;
