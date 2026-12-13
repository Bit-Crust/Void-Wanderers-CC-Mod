local Listings = {};

--What a preset's owner writes in INI. Each listing's values are named "Void Wanderers " .. its prefix .. the field's title.
Listings.listings = {
	rosters = { prefix = "" },
	bombs = { prefix = "Bomb ", group = "Void Wanderers Bomb" },
	blackMarket = { prefix = "Black Market ", group = "Void Wanderers Black Market" },
	quantum = { prefix = "Quantum ", group = "Void Wanderers Quantum" },
	artifacts = { prefix = "Artifact ", group = "Void Wanderers Artifact" },
};

Listings.numberFields = { price = "Price", unlockData = "Unlock Data", power = "Power" };
Listings.stringFields = { description = "Description", type = "Type" };
Listings.listFields = { factions = "Factions" };

Listings.unlistedGroup = "Void Wanderers Unlisted";

function Listings.weaponTypeOf(activity, preset)
	local weaponType = preset.ClassName == "TDExplosive" and activity.constants.WeaponTypes.GRENADE
		or preset.ClassName == "HDFirearm" and activity.constants.WeaponTypes.RIFLE
		or activity.constants.WeaponTypes.TOOL;

	for _, group in ipairs(activity.constants.WeaponGroups) do
		if preset:IsInGroup(group[1]) then
			weaponType = group[2];
		end
	end

	return weaponType;
end

function Listings.actorTypeOf(activity, preset)
	local actorType = activity.constants.ActorTypes.LIGHT;

	for _, group in ipairs(activity.constants.ActorGroups) do
		if preset:IsInGroup(group[1]) then
			actorType = group[2];
		end
	end

	return actorType;
end

function Listings.ownerEntry(preset, listing)
	local entry = {};
	local valueName = "Void Wanderers " .. listing.prefix;

	for field, title in pairs(Listings.numberFields) do
		if preset:NumberValueExists(valueName .. title) then
			entry[field] = preset:GetNumberValue(valueName .. title);
		end
	end

	for field, title in pairs(Listings.stringFields) do
		if preset:StringValueExists(valueName .. title) then
			entry[field] = preset:GetStringValue(valueName .. title);
		end
	end

	for field, title in pairs(Listings.listFields) do
		if preset:StringValueExists(valueName .. title) then
			entry[field] = {};

			for item in preset:GetStringValue(valueName .. title):gmatch("[^,]+") do
				table.insert(entry[field], item:match("^%s*(.-)%s*$"));
			end
		end
	end

	return entry;
end

--Each listing's records, by module and preset name and in the order first named. A record's fields are its owner's, else
--those of the earliest module in load order to supply them; so is whether it is listed, true, false or nil for no opinion.
function Listings.gather(presets, supplied)
	local records = {};

	for name in pairs(Listings.listings) do
		records[name] = { byName = {}, order = {} };
	end

	local function merge(listingName, presetName, entry, listed)
		local listingRecords = records[listingName];
		local record = listingRecords.byName[presetName];

		if not record then
			record = {};
			listingRecords.byName[presetName] = record;
			table.insert(listingRecords.order, presetName);
		end

		if record.listed == nil then
			record.listed = listed;
		end

		for field, value in pairs(type(entry) == "table" and entry or {}) do
			if record[field] == nil then
				record[field] = value;
			end
		end
	end

	for _, presetName in ipairs(presets.order) do
		local preset = presets.byName[presetName];
		local unlisted = preset:IsInGroup(Listings.unlistedGroup);

		for listingName, listing in pairs(Listings.listings) do
			local listed = nil;

			if listing.group and preset:IsInGroup(listing.group) then
				listed = true;
			elseif unlisted then
				listed = false;
			end

			local entry = Listings.ownerEntry(preset, listing);

			if listed ~= nil or next(entry) then
				merge(listingName, presetName, entry, listed);
			end
		end
	end

	local position = {};

	for i, presetName in ipairs(presets.order) do
		position[presetName] = i;
	end

	--Supplied entries are taken in the order of their presets, since the order of a table's keys isn't the same from one run to the next.
	for _, data in ipairs(supplied) do
		for listingName in pairs(Listings.listings) do
			local entries = type(data[listingName]) == "table" and data[listingName] or {};
			local presetNames = {};

			for presetName in pairs(entries) do
				if position[presetName] then
					table.insert(presetNames, presetName);
				end
			end

			table.sort(presetNames, function(a, b)
				return position[a] < position[b];
			end);

			for _, presetName in ipairs(presetNames) do
				local entry = entries[presetName];
				local listed = true;

				--A roster is joined by naming its faction, so that an entry can give values without listing anything.
				if entry == false then
					listed = false;
				elseif listingName == "rosters" then
					listed = nil;
				end

				merge(listingName, presetName, entry, listed);
			end
		end
	end

	return records;
end

--Rows are the registry's parallel arrays of one list, by field. Rows a record unlists are dropped, a record's fields are
--written over those of the rows of its preset, and a preset listed where no row is gets one, from the preset and defaults.
function Listings.applyToRows(rows, records, presets, isListed, accepts, defaults, convert)
	local count = #rows.presets;
	local kept = 0;

	for i = 1, count do
		local record = records.byName[tostring(rows.modules[i]) .. "/" .. tostring(rows.presets[i])];

		if not (record and isListed(record) == false) then
			kept = kept + 1;

			for _, array in pairs(rows) do
				array[kept] = array[i];
			end
		end
	end

	for i = kept + 1, count do
		for _, array in pairs(rows) do
			array[i] = nil;
		end
	end

	local present = {};

	for i = 1, kept do
		local presetName = tostring(rows.modules[i]) .. "/" .. tostring(rows.presets[i]);
		local record = records.byName[presetName];
		present[presetName] = true;

		for field, array in pairs(record and rows or {}) do
			local value = record[field] ~= nil and convert(field, record[field]);

			if value ~= nil and value ~= false then
				array[i] = value;
			end
		end
	end

	for _, presetName in ipairs(records.order) do
		local record = records.byName[presetName];
		local preset = presets.byName[presetName];

		if not present[presetName] and isListed(record) and accepts(preset) then
			local i = #rows.presets + 1;
			local values = defaults(preset, record);
			values.names = presetName;
			values.presets = preset.PresetName;
			values.modules = preset.ModuleName;
			values.classes = preset.ClassName;
			values.price = values.price or preset:GetGoldValue(0, 1, 1);
			values.description = values.description or preset.Description;

			for field, array in pairs(rows) do
				local value = record[field] ~= nil and convert(field, record[field]);

				if value ~= nil and value ~= false then
					array[i] = value;
				else
					array[i] = values[field];
				end
			end
		end
	end
end

--Every device and actor preset, by module and preset name.
function Listings.presets()
	local presets = { byName = {}, order = {} };

	for module in PresetMan.Modules do
		for entity in module.Presets do
			if IsHeldDevice(entity) or IsActor(entity) then
				local presetName = entity:GetModuleAndPresetName();

				if not presets.byName[presetName] then
					presets.byName[presetName] = ToMOSRotating(entity);
					table.insert(presets.order, presetName);
				end
			end
		end
	end

	return presets;
end

function Listings.apply(activity, supplied, presets)
	local registry = activity.registry;
	local constants = activity.constants;
	local records = Listings.gather(presets, supplied);

	local function listedByPresence(record)
		return record.listed;
	end

	local function converter(types)
		return function(field, value)
			if field == "type" and type(value) == "string" then
				if types[value] == nil then
					print("ERROR!!! Void Wanderers type " .. value .. " is unknown");
				end

				return types[value];
			end

			return value;
		end
	end

	for _, faction in ipairs(registry.Factions) do
		local function listedByFaction(record)
			if record.listed == false then
				return false;
			end

			for _, recordFaction in ipairs(record.factions or {}) do
				if recordFaction == faction then
					return true;
				end
			end

			return nil;
		end

		if registry.ItmNames[faction] then
			Listings.applyToRows({
				names = registry.ItmNames[faction],
				presets = registry.ItmPresets[faction],
				modules = registry.ItmModules[faction],
				classes = registry.ItmClasses[faction],
				price = registry.ItmPrices[faction],
				description = registry.ItmDescriptions[faction],
				unlockData = registry.ItmUnlockData[faction],
				type = registry.ItmTypes[faction],
				power = registry.ItmPowers[faction],
			}, records.rosters, presets, listedByFaction, IsHeldDevice, function(preset, record)
				local unlockData = record.unlockData or preset:GetGoldValue(0, 1, 1) * 18;
				return { unlockData = unlockData, type = Listings.weaponTypeOf(activity, preset), power = math.ceil((unlockData + 1) / 250) };
			end, converter(constants.WeaponTypes));
		end

		if registry.ActNames[faction] then
			Listings.applyToRows({
				names = registry.ActNames[faction],
				presets = registry.ActPresets[faction],
				modules = registry.ActModules[faction],
				classes = registry.ActClasses[faction],
				price = registry.ActPrices[faction],
				description = registry.ActDescriptions[faction],
				unlockData = registry.ActUnlockData[faction],
				type = registry.ActTypes[faction],
				power = registry.ActPowers[faction],
				offset = registry.ActOffsets[faction],
			}, records.rosters, presets, listedByFaction, IsActor, function(preset, record)
				local unlockData = record.unlockData or preset:GetGoldValue(0, 1, 1) * 14;
				return {
					unlockData = unlockData,
					type = Listings.actorTypeOf(activity, preset),
					power = math.ceil((unlockData + 1) / 400),
					offset = preset.ClassName == "ACrab" and Vector(0, 12) or Vector(),
				};
			end, converter(constants.ActorTypes));
		end
	end

	Listings.applyToRows({
		names = registry.BombNames,
		presets = registry.BombPresets,
		modules = registry.BombModules,
		classes = registry.BombClasses,
		price = registry.BombPrices,
		description = registry.BombDescriptions,
		factions = registry.BombOwnerFactions,
		unlockData = registry.BombUnlockData,
	}, records.bombs, presets, listedByPresence, IsHeldDevice, function()
		return { factions = {}, unlockData = 0 };
	end, converter({}));

	Listings.applyToRows({
		presets = registry.BlackMarketItmPresets,
		modules = registry.BlackMarketItmModules,
		classes = registry.BlackMarketItmClasses,
		price = registry.BlackMarketItmPrices,
		description = registry.BlackMarketItmDescriptions,
		type = registry.BlackMarketItmTypes,
	}, records.blackMarket, presets, listedByPresence, IsHeldDevice, function(preset)
		return { type = Listings.weaponTypeOf(activity, preset) };
	end, converter(constants.WeaponTypes));

	Listings.applyToRows({
		presets = registry.ArtItmPresets,
		modules = registry.ArtItmModules,
		classes = registry.ArtItmClasses,
		price = registry.ArtItmPrices,
		description = registry.ArtItmDescriptions,
	}, records.artifacts, presets, listedByPresence, IsHeldDevice, function()
		return {};
	end, converter({}));

	Listings.applyToRows({
		presets = registry.ArtActPresets,
		modules = registry.ArtActModules,
		classes = registry.ArtActClasses,
		price = registry.ArtActPrices,
		description = registry.ArtActDescriptions,
	}, records.artifacts, presets, listedByPresence, IsActor, function()
		return {};
	end, converter({}));

	--Quantum items are kept by an id; one listed here is identified by its module and preset name.
	local quantumIDs = registry.QuantumItems;
	local listedIDs = {};
	local present = {};

	for _, id in ipairs(quantumIDs) do
		local presetName = tostring(registry.QuantumItmModules[id]) .. "/" .. tostring(registry.QuantumItmPresets[id]);
		local record = records.quantum.byName[presetName];

		if record and record.listed == false then
			registry.QuantumItmPresets[id] = nil;
			registry.QuantumItmModules[id] = nil;
			registry.QuantumItmClasses[id] = nil;
			registry.QuantumItmPrices[id] = nil;
		else
			table.insert(listedIDs, id);
			present[presetName] = true;
			registry.QuantumItmPrices[id] = record and record.price or registry.QuantumItmPrices[id];
		end
	end

	for _, presetName in ipairs(records.quantum.order) do
		local record = records.quantum.byName[presetName];
		local preset = presets.byName[presetName];

		if not present[presetName] and record.listed and IsHeldDevice(preset) then
			table.insert(listedIDs, presetName);
			registry.QuantumItmPresets[presetName] = preset.PresetName;
			registry.QuantumItmModules[presetName] = preset.ModuleName;
			registry.QuantumItmClasses[presetName] = preset.ClassName;
			registry.QuantumItmPrices[presetName] = record.price or preset:GetGoldValue(0, 1, 1);
		end
	end

	for i = 1, math.max(#quantumIDs, #listedIDs) do
		quantumIDs[i] = listedIDs[i];
	end
end

return Listings;
