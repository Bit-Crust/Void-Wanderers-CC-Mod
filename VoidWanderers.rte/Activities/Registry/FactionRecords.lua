local FactionRecords = {};

FactionRecords.baseItems = {
	{ presetName = "Remote Explosive", unlockData = 500, power = 1 },
	{ presetName = "Anti Personnel Mine", unlockData = 1000, power = 0 },
	{ presetName = "Light Digger", unlockData = 0, power = 1, type = "DIGGER" },
	{ presetName = "Medium Digger", unlockData = 600, power = 3, type = "DIGGER" },
	{ presetName = "Heavy Digger", unlockData = 1200, power = 5, type = "DIGGER" },
	{ presetName = "Detonator", unlockData = 500, power = 0 },
	{ presetName = "Grapple Gun", unlockData = 800, power = 0 },
	{ presetName = "Medikit", unlockData = 700, power = 3 },
	{ presetName = "Disarmer", unlockData = 900, power = 0 },
	{ presetName = "Constructor", unlockData = 1000, power = 0 },
	{ presetName = "Scanner", unlockData = 800, power = 0 },
	{ presetName = "Riot Shield", unlockData = 500, power = 1 },
};

FactionRecords.baseActors = {
	{ presetName = "Medic Drone", unlockData = 1300, power = 0, type = "ARMOR" },
};

--A record that gives modules is the faction's own, and what old scripts supplied for its id is passed over.
function FactionRecords.gather(supplied)
	local records = {};

	for _, data in ipairs(supplied) do
		for id, entry in pairs(type(data.factions) == "table" and data.factions or {}) do
			records[id] = records[id] or {};

			if not (data.isLegacy and records[id].modules) then
				for field, value in pairs(entry) do
					if records[id][field] == nil then
						records[id][field] = value;
					end
				end
			end
		end
	end

	return records;
end

function FactionRecords.entryOf(entry)
	if type(entry) == "string" then
		return entry, {};
	end

	return entry[1], entry;
end

function FactionRecords.newEntry(preset, values)
	return {
		preset = preset.PresetName,
		module = preset.ModuleName,
		class = preset.ClassName,
		price = values.price or preset:GetGoldValue(0, 1, 1),
		description = values.description or preset.Description,
		unlockData = values.unlockData,
		type = values.type,
		power = values.power,
	};
end

function FactionRecords.addItem(activity, faction, preset, values, listings)
	local constants = activity.constants;
	local unlockData = values.unlockData or (values.price or preset:GetGoldValue(0, 1, 1)) * 18;
	local item = FactionRecords.newEntry(preset, {
		price = values.price,
		description = values.description,
		unlockData = unlockData,
		type = values.type and constants.WeaponTypes[values.type] or listings.weaponTypeOf(activity, preset),
		power = values.power or math.ceil((unlockData + 1) / 250),
	});
	table.insert(faction.items, item);
	return item;
end

function FactionRecords.addActor(activity, faction, preset, values, listings)
	local constants = activity.constants;
	local unlockData = values.unlockData or (values.price or preset:GetGoldValue(0, 1, 1)) * 14;
	local actor = FactionRecords.newEntry(preset, {
		price = values.price,
		description = values.description,
		unlockData = unlockData,
		type = values.type and constants.ActorTypes[values.type] or listings.actorTypeOf(activity, preset),
		power = values.power or math.ceil((unlockData + 1) / 400),
	});
	actor.offset = values.offset or (preset.ClassName == "ACrab" and Vector(0, 12) or Vector());
	actor.equipment = values.equipment and constants.WeaponTypes[values.equipment];
	activity.registry.itemsToRemove[preset.PresetName] = values.itemsToRemove or activity.registry.itemsToRemove[preset.PresetName];
	activity.registry.discardableItems[preset.PresetName] = values.discardableItems or activity.registry.discardableItems[preset.PresetName];
	table.insert(faction.actors, actor);
	return actor;
end

function FactionRecords.build(activity, id, record, presets, listings)
	local constants = activity.constants;
	local faction = {
		id = id,
		name = record.name or id,
		description = record.description or "",
		playable = record.playable ~= false,
		modules = record.modules,
		nature = constants.FactionNatureTypes.SYNTHETIC,
		brainHuntRatio = record.brainHuntRatio,
		preferredBrainInventory = {},
		preEquipped = record.preEquipped == true,
		ingroupPreference = record.ingroupPreference,
		staticInvolvement = record.staticInvolvement,
		unassignableUnits = record.unassignableUnits,
		actors = {},
		items = {},
	};

	for _, weaponType in ipairs(record.preferredBrainInventory or { "DIGGER", "RIFLE" }) do
		table.insert(faction.preferredBrainInventory, constants.WeaponTypes[weaponType]);
	end

	local function unitOf(entry, defaultPrice)
		local name, values = FactionRecords.entryOf(entry);
		local preset = presets.actors[name];

		if preset then
			return { preset = preset.PresetName, module = preset.ModuleName, class = preset.ClassName, price = values.price or defaultPrice or preset:GetGoldValue(0, 1, 1) };
		end
	end

	faction.brain = unitOf("Base.rte/Brain Robot", 500);
	faction.craft = unitOf("Base.rte/Dropship MK1", 500);

	if record.items or record.actors then
		for _, entry in ipairs(record.items or {}) do
			local name, values = FactionRecords.entryOf(entry);

			if presets.devices[name] then
				FactionRecords.addItem(activity, faction, presets.devices[name], values, listings);
			end
		end

		for _, entry in ipairs(record.actors or {}) do
			local name, values = FactionRecords.entryOf(entry);

			if presets.actors[name] then
				FactionRecords.addActor(activity, faction, presets.actors[name], values, listings);
			end
		end
	else
		FactionRecords.derive(activity, faction, record, presets, listings);
	end

	if record.nature then
		faction.nature = constants.FactionNatureTypes[record.nature];
	end

	faction.brain = record.brain and unitOf(record.brain) or faction.brain;
	faction.craft = record.craft and unitOf(record.craft) or faction.craft;

	return faction;
end

function FactionRecords.derive(activity, faction, record, presets, listings)
	local registry = activity.registry;
	local constants = activity.constants;
	local weaponTypes = constants.WeaponTypes;
	local starterPrimary, starterSecondary, starterActor;

	faction.brainHuntRatio = record.brainHuntRatio or 40;

	for _, base in ipairs(FactionRecords.baseActors) do
		local preset = presets.actors["Base.rte/" .. base.presetName];

		if preset then
			FactionRecords.addActor(activity, faction, preset, base, listings);
		end
	end

	for _, base in ipairs(FactionRecords.baseItems) do
		local preset = presets.devices["Base.rte/" .. base.presetName];

		if preset then
			local item = FactionRecords.addItem(activity, faction, preset, base, listings);
			item.type = base.type and weaponTypes[base.type]
				or preset.ClassName == "TDExplosive" and weaponTypes.GRENADE
				or preset.ClassName == "HDFirearm" and weaponTypes.TOOL
				or weaponTypes.SHIELD;
		end
	end

	local function inGroups(entity)
		for _, group in ipairs(record.groups or {}) do
			if entity:IsInGroup(group) then
				return true;
			end
		end

		return record.groups == nil;
	end

	for _, moduleName in ipairs(record.modules) do
		local module = moduleName ~= "Base.rte" and PresetMan:GetDataModule(PresetMan:GetModuleID(moduleName));

		for entity in module and module.Presets or function() end do
			if
				(entity.ClassName == "HDFirearm" or entity.ClassName == "TDExplosive" or entity.ClassName == "HeldDevice")
				and ToMOSRotating(entity).Buyable
				and not ToMovableObject(entity).MissionCritical
				and inGroups(entity)
			then
				entity = ToMOSRotating(entity);

				if entity:HasObjectInGroup("Bombs - Payloads") then
					local bomb = FactionRecords.newEntry(entity, {});
					bomb.module = moduleName;
					bomb.factions = { faction.id };
					bomb.unlockData = bomb.price * 16;
					table.insert(registry.bombs, bomb);
				else
					local item = FactionRecords.newEntry(entity, { unlockData = entity:GetGoldValue(0, 1, 1) * 18, type = weaponTypes.RIFLE });
					table.insert(faction.items, item);

					for _, group in ipairs(constants.WeaponGroups) do
						if entity:HasObjectInGroup(group[1]) then
							item.type = group[2];
						end
					end

					if IsHDFirearm(entity) then
						entity = ToHDFirearm(entity);

						--Secondary weapons require more data because they're cheap already
						if entity:HasObjectInGroup("Weapons - Secondary") then
							item.unlockData = item.unlockData * 1.8;
						end

						if entity:HasObjectInGroup("Weapons - Explosive") then
							item.unlockData = item.unlockData * 1.1;
						end

						if entity.FullAuto then
							item.unlockData = item.unlockData * 1.1;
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
							item.type = weaponTypes.SHOTGUN;
						end
					elseif IsTDExplosive(entity) then
						--Bombs/grenades also require more data because they're cheap already
						if entity:HasObjectInGroup("Bombs") then
							item.unlockData = item.unlockData * 1.8;
						end

						item.type = weaponTypes.GRENADE;
					end

					item.power = math.ceil((item.unlockData + 1) / 250);
					item.unlockData = math.floor(item.unlockData + 0.5);

					if
						not starterPrimary
						or (starterPrimary.type ~= weaponTypes.RIFLE and item.type == weaponTypes.RIFLE)
						or (starterPrimary.type == item.type and item.price < starterPrimary.price)
					then
						starterPrimary = item;
					end

					if
						not entity:HasObjectInGroup("Weapons - Melee")
						and (
							not starterSecondary
							or (starterSecondary.type ~= weaponTypes.PISTOL and item.type == weaponTypes.PISTOL)
							or (starterSecondary.type == item.type and item.price < starterSecondary.price)
						)
					then
						starterSecondary = item;
					end
				end
			elseif (entity.ClassName == "AHuman" or entity.ClassName == "ACrab") and ToMOSRotating(entity).Buyable and inGroups(entity) then
				entity = ToActor(entity);

				if entity:HasObjectInGroup("Brains") then
					faction.brain = { preset = entity.PresetName, module = moduleName, class = entity.ClassName, price = entity:GetGoldValue(0, 1, 1) * 5 };
				else
					local actor = FactionRecords.newEntry(entity, { unlockData = entity:GetGoldValue(0, 1, 1) * 14, type = constants.ActorTypes.LIGHT });
					actor.offset = entity.ClassName == "ACrab" and Vector(0, 12) or Vector();
					table.insert(faction.actors, actor);

					for _, group in ipairs(constants.ActorGroups) do
						if entity:HasObjectInGroup(group[1]) then
							actor.type = group[2];
						end
					end

					actor.power = math.ceil((actor.unlockData + 1) / 400);

					if
						not starterActor
						or (starterActor.class ~= "AHuman" and actor.class == "AHuman")
						or (starterActor.class == actor.class and actor.price < starterActor.price)
					then
						starterActor = actor;

						if entity.ClassName == "AHuman" and ToAHuman(entity).Head and string.find(ToAHuman(entity).Head.Material.PresetName, "Flesh") then
							faction.nature = constants.FactionNatureTypes.ORGANIC;
						end
					end
				end
			end
		end
	end

	for _, starter in ipairs({ starterPrimary or false, starterSecondary or false, starterActor or false }) do
		if starter then
			starter.unlockData = 0;
		end
	end
end

--A module whose faction nothing else gives is given the default record, which takes the supplied fields for its id.
--A faction is built in the order its id was first declared, and only when all its modules are loaded and its units exist.
function FactionRecords.apply(activity, supplied, defaults, order, presets, listings, definitions)
	local registry = activity.registry;
	local records = FactionRecords.gather(supplied);
	local covered = {};
	local definedIn = {};

	for _, faction in ipairs(definitions.factions) do
		if records[faction.id] then
			print("Void Wanderers faction " .. faction.id .. " is defined by " .. faction.origin .. ", so what else was supplied for it was passed over.");
		end

		records[faction.id] = definitions:recordOf(faction, presets);
		definedIn[faction.id] = faction.module;
		covered[faction.module] = true;
	end

	for _, catalog in ipairs(definitions.catalogs) do
		covered[catalog.module] = true;
	end

	for _, record in pairs(records) do
		for _, moduleName in ipairs(record.modules or {}) do
			covered[moduleName] = true;
		end
	end

	for _, default in ipairs(defaults) do
		if not covered[default.module] then
			records[default.id] = records[default.id] or {};

			for field, value in pairs(default.record) do
				if records[default.id][field] == nil then
					records[default.id][field] = value;
				end
			end
		end
	end

	registry.factionIds = {};
	registry.factions = {};

	for _, id in ipairs(order) do
		local record = records[id];

		if not registry.factions[id] and record and record.modules then
			local missing = nil;

			for _, moduleName in ipairs(record.modules) do
				missing = missing or (PresetMan:GetModuleID(moduleName) == -1 and moduleName);
			end

			if missing then
				print("Void Wanderers faction " .. id .. " was left out: its module " .. missing .. " isn't loaded.");
			else
				local faction = FactionRecords.build(activity, id, record, presets, listings);

				if faction.brain and faction.craft then
					faction.definedIn = definedIn[id];
					table.insert(registry.factionIds, id);
					registry.factions[id] = faction;
				else
					print("ERROR: Void Wanderers faction " .. id .. " was left out: its " .. (faction.brain and "craft" or "brain") .. " doesn't exist.");
				end
			end
		end
	end

	definitions:supply(activity, presets, listings, FactionRecords);
end

return FactionRecords;
