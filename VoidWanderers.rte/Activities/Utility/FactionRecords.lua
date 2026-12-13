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

function FactionRecords.gather(supplied)
	local records = {};

	for _, data in ipairs(supplied) do
		for id, entry in pairs(type(data.factions) == "table" and data.factions or {}) do
			records[id] = records[id] or {};

			for field, value in pairs(entry) do
				if records[id][field] == nil then
					records[id][field] = value;
				end
			end
		end
	end

	return records;
end

function FactionRecords.rosterRows(registry, prefix, id)
	local rows = {};

	for _, field in ipairs({ "Names", "Presets", "Modules", "Prices", "Descriptions", "UnlockData", "Classes", "Types", "Powers" }) do
		registry[prefix .. field][id] = {};
		rows[field] = registry[prefix .. field][id];
	end

	return rows;
end

function FactionRecords.addRow(rows, preset, values)
	local i = #rows.Names + 1;
	rows.Names[i] = preset:GetModuleAndPresetName();
	rows.Presets[i] = preset.PresetName;
	rows.Modules[i] = preset.ModuleName;
	rows.Classes[i] = preset.ClassName;
	rows.Prices[i] = values.price or preset:GetGoldValue(0, 1, 1);
	rows.Descriptions[i] = values.description or preset.Description;
	rows.UnlockData[i] = values.unlockData;
	rows.Types[i] = values.type;
	rows.Powers[i] = values.power;
	return i;
end

function FactionRecords.entryOf(entry)
	if type(entry) == "string" then
		return entry, {};
	end

	return entry[1], entry;
end

function FactionRecords.build(activity, id, record, presets, listings)
	local registry = activity.registry;
	local constants = activity.constants;

	registry.FactionNames[id] = record.name or id;
	registry.FactionDescriptions[id] = record.description or "";
	registry.FactionPlayable[id] = record.playable ~= false;
	registry.RequiredModules[id] = record.modules;
	registry.FactionNatures[id] = constants.FactionNatureTypes.SYNTHETIC;
	registry.BrainHuntRatios[id] = record.brainHuntRatio;
	registry.PreferedBrainInventory[id] = {};

	for _, weaponType in ipairs(record.preferredBrainInventory or { "DIGGER", "RIFLE" }) do
		table.insert(registry.PreferedBrainInventory[id], constants.WeaponTypes[weaponType]);
	end

	local function setUnit(kind, entry, defaultPrice)
		local name, values = FactionRecords.entryOf(entry);
		local preset = presets.byName[name];

		if preset then
			registry[kind .. "Presets"][id] = preset.PresetName;
			registry[kind .. "Modules"][id] = preset.ModuleName;
			registry[kind .. "Classes"][id] = preset.ClassName;
			registry[kind .. "Prices"][id] = values.price or defaultPrice or preset:GetGoldValue(0, 1, 1);
		end
	end

	setUnit("Brain", "Base.rte/Brain Robot", 500);
	setUnit("Craft", "Base.rte/Dropship MK1", 500);

	local items = FactionRecords.rosterRows(registry, "Itm", id);
	local actors = FactionRecords.rosterRows(registry, "Act", id);
	registry.ActOffsets[id] = {};

	local function addItem(preset, values)
		local unlockData = values.unlockData or (values.price or preset:GetGoldValue(0, 1, 1)) * 18;
		return FactionRecords.addRow(items, preset, {
			price = values.price,
			description = values.description,
			unlockData = unlockData,
			type = values.type and constants.WeaponTypes[values.type] or listings.weaponTypeOf(activity, preset),
			power = values.power or math.ceil((unlockData + 1) / 250),
		});
	end

	local function addActor(preset, values)
		local unlockData = values.unlockData or (values.price or preset:GetGoldValue(0, 1, 1)) * 14;
		local i = FactionRecords.addRow(actors, preset, {
			price = values.price,
			description = values.description,
			unlockData = unlockData,
			type = values.type and constants.ActorTypes[values.type] or listings.actorTypeOf(activity, preset),
			power = values.power or math.ceil((unlockData + 1) / 400),
		});
		registry.ActOffsets[id][i] = values.offset or (preset.ClassName == "ACrab" and Vector(0, 12) or Vector());
	end

	if record.items or record.actors then
		for _, entry in ipairs(record.items or {}) do
			local name, values = FactionRecords.entryOf(entry);

			if presets.byName[name] then
				addItem(presets.byName[name], values);
			end
		end

		for _, entry in ipairs(record.actors or {}) do
			local name, values = FactionRecords.entryOf(entry);

			if presets.byName[name] then
				addActor(presets.byName[name], values);
			end
		end
	else
		FactionRecords.derive(activity, id, record, presets, items, actors, addItem, addActor);
	end

	if record.nature then
		registry.FactionNatures[id] = constants.FactionNatureTypes[record.nature];
	end

	if record.brain then
		setUnit("Brain", record.brain);
	end

	if record.craft then
		setUnit("Craft", record.craft);
	end
end

function FactionRecords.derive(activity, id, record, presets, items, actors, addItem, addActor)
	local registry = activity.registry;
	local constants = activity.constants;
	local weaponTypes = constants.WeaponTypes;
	local starterPrimary, starterSecondary, starterActor;

	registry.BrainHuntRatios[id] = record.brainHuntRatio or 40;

	for _, base in ipairs(FactionRecords.baseActors) do
		local preset = presets.byName["Base.rte/" .. base.presetName];

		if preset then
			addActor(preset, base);
		end
	end

	for _, base in ipairs(FactionRecords.baseItems) do
		local preset = presets.byName["Base.rte/" .. base.presetName];

		if preset then
			local i = addItem(preset, base);
			items.Types[i] = base.type and weaponTypes[base.type]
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
					local n = #registry.BombNames + 1;
					registry.BombNames[n] = entity:GetModuleAndPresetName();
					registry.BombPresets[n] = entity.PresetName;
					registry.BombModules[n] = moduleName;
					registry.BombClasses[n] = entity.ClassName;
					registry.BombPrices[n] = entity:GetGoldValue(0, 1, 1);
					registry.BombDescriptions[n] = entity.Description;
					registry.BombOwnerFactions[n] = { id };
					registry.BombUnlockData[n] = registry.BombPrices[n] * 16;
				else
					local i = FactionRecords.addRow(items, entity, { unlockData = entity:GetGoldValue(0, 1, 1) * 18, type = weaponTypes.RIFLE });

					for _, group in ipairs(constants.WeaponGroups) do
						if entity:HasObjectInGroup(group[1]) then
							items.Types[i] = group[2];
						end
					end

					if IsHDFirearm(entity) then
						entity = ToHDFirearm(entity);

						--Secondary weapons require more data because they're cheap already
						if entity:HasObjectInGroup("Weapons - Secondary") then
							items.UnlockData[i] = items.UnlockData[i] * 1.8;
						end

						if entity:HasObjectInGroup("Weapons - Explosive") then
							items.UnlockData[i] = items.UnlockData[i] * 1.1;
						end

						if entity.FullAuto then
							items.UnlockData[i] = items.UnlockData[i] * 1.1;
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
							items.Types[i] = weaponTypes.SHOTGUN;
						end
					elseif IsTDExplosive(entity) then
						--Bombs/grenades also require more data because they're cheap already
						if entity:HasObjectInGroup("Bombs") then
							items.UnlockData[i] = items.UnlockData[i] * 1.8;
						end

						items.Types[i] = weaponTypes.GRENADE;
					end

					items.Powers[i] = math.ceil((items.UnlockData[i] + 1) / 250);
					items.UnlockData[i] = math.floor(items.UnlockData[i] + 0.5);

					if
						not starterPrimary
						or (items.Types[starterPrimary] ~= weaponTypes.RIFLE and items.Types[i] == weaponTypes.RIFLE)
						or (items.Types[starterPrimary] == items.Types[i] and items.Prices[i] < items.Prices[starterPrimary])
					then
						starterPrimary = i;
					end

					if
						not entity:HasObjectInGroup("Weapons - Melee")
						and (
							not starterSecondary
							or (items.Types[starterSecondary] ~= weaponTypes.PISTOL and items.Types[i] == weaponTypes.PISTOL)
							or (items.Types[starterSecondary] == items.Types[i] and items.Prices[i] < items.Prices[starterSecondary])
						)
					then
						starterSecondary = i;
					end
				end
			elseif (entity.ClassName == "AHuman" or entity.ClassName == "ACrab") and ToMOSRotating(entity).Buyable and inGroups(entity) then
				entity = ToActor(entity);

				if entity:HasObjectInGroup("Brains") then
					registry.BrainPresets[id] = entity.PresetName;
					registry.BrainModules[id] = moduleName;
					registry.BrainClasses[id] = entity.ClassName;
					registry.BrainPrices[id] = entity:GetGoldValue(0, 1, 1) * 5;
				else
					local i = FactionRecords.addRow(actors, entity, { unlockData = entity:GetGoldValue(0, 1, 1) * 14, type = constants.ActorTypes.LIGHT });
					registry.ActOffsets[id][i] = entity.ClassName == "ACrab" and Vector(0, 12) or Vector();

					for _, group in ipairs(constants.ActorGroups) do
						if entity:HasObjectInGroup(group[1]) then
							actors.Types[i] = group[2];
						end
					end

					actors.Powers[i] = math.ceil((actors.UnlockData[i] + 1) / 400);

					if
						not starterActor
						or (actors.Classes[starterActor] ~= "AHuman" and actors.Classes[i] == "AHuman")
						or (actors.Classes[starterActor] == actors.Classes[i] and actors.Prices[i] < actors.Prices[starterActor])
					then
						starterActor = i;

						if entity.ClassName == "AHuman" and ToAHuman(entity).Head and string.find(ToAHuman(entity).Head.Material.PresetName, "Flesh") then
							registry.FactionNatures[id] = constants.FactionNatureTypes.ORGANIC;
						end
					end
				end
			end
		end
	end

	if starterPrimary then
		items.UnlockData[starterPrimary] = 0;
	end

	if starterSecondary then
		items.UnlockData[starterSecondary] = 0;
	end

	if starterActor then
		actors.UnlockData[starterActor] = 0;
	end
end

--A record that gives modules is built over any old faction file's faction of its id; one that doesn't only adds to another.
--A module whose faction nothing else gives is given the default record, which takes the supplied fields for its id.
function FactionRecords.apply(activity, supplied, defaults, presets, listings)
	local registry = activity.registry;
	local records = FactionRecords.gather(supplied);
	local covered = {};

	for _, id in ipairs(registry.Factions) do
		for _, moduleName in ipairs(records[id] and records[id].modules or registry.RequiredModules[id] or {}) do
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

	local factions = {};
	local listed = {};

	for _, id in ipairs(registry.Factions) do
		local record = records[id];

		if not listed[id] and record and record.modules then
			local loaded = true;

			for _, moduleName in ipairs(record.modules) do
				loaded = loaded and PresetMan:GetModuleID(moduleName) ~= -1;
			end

			if loaded then
				FactionRecords.build(activity, id, record, presets, listings);
				table.insert(factions, id);
				listed[id] = true;
			end
		elseif not listed[id] and registry.FactionNames[id] ~= nil then
			table.insert(factions, id);
			listed[id] = true;
		end
	end

	for i = 1, math.max(#factions, #registry.Factions) do
		registry.Factions[i] = factions[i];
	end
end

return FactionRecords;
