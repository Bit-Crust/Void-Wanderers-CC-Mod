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
--those of the earliest module in load order to supply them, but for lists, which gather every supplier's; so is whether
--it is listed, true, false or nil for no opinion.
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
			if Listings.listFields[field] and record[field] ~= nil then
				for _, item in ipairs(value) do
					local present = false;

					for _, recorded in ipairs(record[field]) do
						present = present or recorded == item;
					end

					if not present then
						table.insert(record[field], item);
					end
				end
			elseif record[field] == nil then
				record[field] = Listings.listFields[field] and { unpack(value) } or value;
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

--A record unlists the entries of its preset or writes its fields over theirs, and a preset listed where no entry is gets one,
--from the preset and defaults. Entries that are kept are neither unlisted nor written over.
function Listings.applyToEntries(entries, fields, records, presetsOfKind, isListed, defaults, convert, areKept)
	local kept = {};
	local present = {};

	local function overwrite(entry, record)
		for _, field in ipairs(fields) do
			local value = record[field] ~= nil and convert(field, record[field]);

			if value ~= nil and value ~= false then
				entry[field] = value;
			end
		end
	end

	for _, entry in ipairs(entries) do
		local presetName = entry.module .. "/" .. entry.preset;
		local record = not areKept and records.byName[presetName];

		if not (record and isListed(record) == false) then
			table.insert(kept, entry);
			present[presetName] = true;

			if record then
				overwrite(entry, record);
			end
		end
	end

	for _, presetName in ipairs(records.order) do
		local record = records.byName[presetName];
		local preset = presetsOfKind[presetName];

		if not present[presetName] and isListed(record) and preset then
			local entry = defaults(preset, record);
			entry.preset = preset.PresetName;
			entry.module = preset.ModuleName;
			entry.class = preset.ClassName;
			entry.price = preset:GetGoldValue(0, 1, 1);
			entry.description = preset.Description;
			overwrite(entry, record);
			table.insert(kept, entry);
		end
	end

	for i = 1, math.max(#entries, #kept) do
		entries[i] = kept[i];
	end
end

--Modules that aren't factions yield artifacts by default: their obtainable actors and devices, and their payloads as bombs.
function Listings.derivedArtifacts()
	local data = { artifacts = {}, bombs = {} };

	for module in PresetMan.Modules do
		if module.FileName ~= "VoidWanderers.rte" and not module.IsFaction then
			for entity in module.Presets do
				if IsMOSRotating(entity) then
					local preset = ToMOSRotating(entity);

					if (preset.Buyable and preset.RandomWeight ~= 0) or preset:HasObjectInGroup("Artifact") then
						local isDevice = preset.ClassName == "HDFirearm" or preset.ClassName == "TDExplosive" or preset.ClassName == "HeldDevice";

						if isDevice and preset:HasObjectInGroup("Payloads") then
							data.bombs[preset:GetModuleAndPresetName()] = { unlockData = preset:GetGoldValue(0, 1, 1) * 10 };
						elseif isDevice or preset.ClassName == "AHuman" or preset.ClassName == "ACrab" then
							data.artifacts[preset:GetModuleAndPresetName()] = true;
						end
					end
				end
			end
		end
	end

	return data;
end

--Every device and actor preset, by module and preset name, and of each kind apart, since a device and an actor may share a name.
function Listings.presets()
	local presets = { byName = {}, order = {}, devices = {}, actors = {} };

	for module in PresetMan.Modules do
		for entity in module.Presets do
			if IsHeldDevice(entity) or IsActor(entity) then
				local presetName = entity:GetModuleAndPresetName();
				local kind = IsActor(entity) and presets.actors or presets.devices;
				kind[presetName] = kind[presetName] or ToMOSRotating(entity);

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

	for _, id in ipairs(registry.factionIds) do
		local faction = registry.factions[id];

		local function listedByFaction(record)
			if record.listed == false then
				return false;
			end

			for _, recordFaction in ipairs(record.factions or {}) do
				if recordFaction == id then
					return true;
				end
			end

			return nil;
		end

		Listings.applyToEntries(faction.items, { "price", "description", "unlockData", "type", "power" }, records.rosters, presets.devices, listedByFaction, function(preset, record)
			local unlockData = record.unlockData or preset:GetGoldValue(0, 1, 1) * 18;
			return { unlockData = unlockData, type = Listings.weaponTypeOf(activity, preset), power = math.ceil((unlockData + 1) / 250) };
		end, converter(constants.WeaponTypes), faction.definedIn ~= nil);

		Listings.applyToEntries(faction.actors, { "price", "description", "unlockData", "type", "power", "offset" }, records.rosters, presets.actors, listedByFaction, function(preset, record)
			local unlockData = record.unlockData or preset:GetGoldValue(0, 1, 1) * 14;
			return {
				unlockData = unlockData,
				type = Listings.actorTypeOf(activity, preset),
				power = math.ceil((unlockData + 1) / 400),
				offset = preset.ClassName == "ACrab" and Vector(0, 12) or Vector(),
			};
		end, converter(constants.ActorTypes), faction.definedIn ~= nil);
	end

	Listings.applyToEntries(registry.bombs, { "price", "description", "unlockData", "factions" }, records.bombs, presets.devices, listedByPresence, function()
		return { factions = {}, unlockData = 0 };
	end, converter({}));

	Listings.applyToEntries(registry.blackMarket, { "price", "description", "type" }, records.blackMarket, presets.devices, listedByPresence, function(preset)
		return { type = Listings.weaponTypeOf(activity, preset) };
	end, converter(constants.WeaponTypes));

	Listings.applyToEntries(registry.artifactItems, { "price", "description" }, records.artifacts, presets.devices, listedByPresence, function()
		return {};
	end, converter({}));

	Listings.applyToEntries(registry.artifactActors, { "price", "description" }, records.artifacts, presets.actors, listedByPresence, function()
		return {};
	end, converter({}));

	Listings.applyToEntries(registry.quantum, { "price" }, records.quantum, presets.devices, listedByPresence, function()
		return {};
	end, converter({}));
end

return Listings;
