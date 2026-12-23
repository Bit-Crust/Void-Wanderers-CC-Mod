local Definitions = {};

--What each class of object can be given. A property named Add and something can be given any number of times.
Definitions.classes = {
	Faction = {
		PresetName = "string",
		Description = "string",
		Playable = "boolean",
		Nature = "FactionNatureTypes",
		Brain = "string",
		Craft = "string",
		BrainHuntRatio = "number",
		AddPreferredBrainWeapon = "WeaponTypes",
	},
	Catalog = {
		PresetName = "string",
		Faction = "string",
		AddOffer = "Offer",
	},
	Offer = {
		Actor = "string",
		Device = "string",
		Price = "number",
		Description = "string",
		MinReputation = "number",
		Type = "string",
		Power = "number",
		Offset = "Vector",
	},
};

function Definitions.create(activity, onFactionDefined)
	return setmetatable({ activity = activity, onFactionDefined = onFactionDefined, factions = {}, catalogs = {} }, { __index = Definitions });
end

function Definitions.report(origin, message)
	print("ERROR: Void Wanderers definition at " .. origin .. ": " .. message);
end

--What a support file sees: the game's globals, a constructor for each class, and IncludeFile.
function Definitions:environment(moduleName, includeFile)
	local environment = { IncludeFile = includeFile };

	for className in pairs(Definitions.classes) do
		environment[className] = function(properties)
			local caller = debug.getinfo(2, "Sl");
			return self:construct(className, properties, moduleName, caller.source:gsub("^@", "") .. ":" .. caller.currentline);
		end;
	end

	return setmetatable(environment, { __index = _G, __newindex = _G });
end

function Definitions.classOf(value)
	if type(value) == "table" and value.className then
		return value.className;
	end

	return type(value) == "userdata" and value.ClassName or type(value);
end

--An object with anything wrong in it is left out whole, rather than read as something its author didn't write.
function Definitions:construct(className, properties, moduleName, origin)
	local constants = self.activity.constants;
	local object = { className = className, module = moduleName, origin = origin };

	local function reject(message)
		Definitions.report(origin, message);
		object.isBroken = true;
	end

	if type(properties) ~= "table" then
		reject(className .. " must be given a list of properties.");
		properties = {};
	end

	for _, property in ipairs(properties) do
		local name = type(property) == "table" and property[1];
		local value = type(property) == "table" and property[2];
		local expected = Definitions.classes[className][name or ""];

		if type(property) ~= "table" then
			reject(className .. " has " .. tostring(property) .. " where a property should be.");
		elseif not expected then
			reject(className .. " has no property " .. tostring(name) .. ".");
		elseif #property ~= 2 then
			reject(name .. " must have one value.");
		elseif constants[expected] and constants[expected][value] == nil then
			reject(name .. " can't be " .. tostring(value) .. ".");
		elseif not constants[expected] and Definitions.classOf(value) ~= expected then
			reject(name .. " must be of type " .. expected .. ", not " .. Definitions.classOf(value) .. ".");
		elseif name:sub(1, 3) == "Add" then
			object[name] = object[name] or {};

			if type(value) ~= "table" or not value.isBroken then
				table.insert(object[name], value);
			end
		else
			object[name] = value;
		end
	end

	if object.isBroken then
		return object;
	elseif className == "Offer" then
		if (object.Actor == nil) == (object.Device == nil) then
			reject("Offer must be of either an Actor or a Device.");
		end
	elseif not object.PresetName then
		reject(className .. " must have a PresetName.");
	elseif className == "Catalog" and not object.Faction then
		reject("Catalog " .. object.PresetName .. " must have a Faction.");
	else
		self:define(object);
	end

	return object;
end

--A definition replaces any earlier one of the same class and name in the same module, in its place.
function Definitions:define(definition)
	local definitions = definition.className == "Faction" and self.factions or self.catalogs;
	local position = #definitions + 1;
	definition.id = definition.PresetName;

	for i, other in ipairs(definitions) do
		if other.PresetName == definition.PresetName then
			if other.module == definition.module then
				position = i;
				definition.id = other.id;
				break;
			end

			definition.id = definition.module .. "/" .. definition.PresetName;
		end
	end

	definitions[position] = definition;

	if definition.className == "Faction" then
		self.onFactionDefined(definition.id);
	end
end

--A reference is a name, with or without its module, that is looked up only once every module has been read.
function Definitions.split(reference)
	local moduleName, name = reference:match("^([^/]+%.rte)/(.+)$");

	if not moduleName then
		return nil, reference;
	end

	local id = PresetMan:GetModuleID(moduleName);
	return id ~= -1 and PresetMan:GetDataModule(id).FileName or moduleName, name;
end

function Definitions.presetName(presetsOfKind, reference, object)
	local moduleName, name = Definitions.split(reference);

	if moduleName then
		if presetsOfKind[moduleName .. "/" .. name] then
			return moduleName .. "/" .. name;
		elseif PresetMan:GetModuleID(moduleName) == -1 then
			return nil;
		end
	else
		if presetsOfKind[object.module .. "/" .. name] then
			return object.module .. "/" .. name;
		end

		for module in PresetMan.Modules do
			if presetsOfKind[module.FileName .. "/" .. name] then
				return module.FileName .. "/" .. name;
			end
		end
	end

	Definitions.report(object.origin, reference .. " doesn't exist.");
end

function Definitions:factionOf(catalog)
	local moduleName, name = Definitions.split(catalog.Faction);
	local found = nil;

	for _, faction in ipairs(self.factions) do
		if faction.PresetName == name then
			if faction.module == (moduleName or catalog.module) then
				return faction;
			elseif not moduleName then
				found = found or faction;
			end
		end
	end

	return found;
end

--The record of a defined faction. With no catalog of its own module's it is given none, so that its roster is derived.
function Definitions:recordOf(faction, presets)
	local record = {
		name = faction.PresetName,
		description = faction.Description,
		playable = faction.Playable,
		nature = faction.Nature,
		brainHuntRatio = faction.BrainHuntRatio,
		preferredBrainInventory = faction.AddPreferredBrainWeapon,
		modules = { "Base.rte" },
	};

	if faction.module ~= "Base.rte" then
		table.insert(record.modules, faction.module);
	end

	for field, reference in pairs({ brain = faction.Brain, craft = faction.Craft }) do
		local presetName = Definitions.presetName(presets.actors, reference, faction);
		record[field] = presetName and { presetName, price = 500 };
	end

	for _, catalog in ipairs(self.catalogs) do
		if catalog.module == faction.module and self:factionOf(catalog) == faction then
			record.items = {};
			record.actors = {};
		end
	end

	return record;
end

--A faction is supplied by its own module's catalogs, then by others' in load order. What it already offers stands.
function Definitions:supply(activity, presets, listings, factionRecords)
	local registry = activity.registry;

	for _, isOwn in ipairs({ true, false }) do
		for _, catalog in ipairs(self.catalogs) do
			local definition = self:factionOf(catalog);
			local moduleName, name = Definitions.split(catalog.Faction);
			local faction = registry.factions[definition and definition.id or name];

			if faction and not definition and moduleName then
				local isOfModule = false;

				for _, factionModule in ipairs(faction.modules) do
					isOfModule = isOfModule or factionModule == moduleName;
				end

				faction = isOfModule and faction or nil;
			end

			if isOwn == (definition ~= nil and definition.module == catalog.module) then
				if faction then
					for _, offer in ipairs(catalog.AddOffer or {}) do
						Definitions.addOffer(activity, faction, catalog, offer, presets, listings, factionRecords);
					end
				else
					print("Void Wanderers catalog " .. catalog.PresetName .. " supplies nobody: there is no faction " .. catalog.Faction .. ".");
				end
			end
		end
	end
end

function Definitions.addOffer(activity, faction, catalog, offer, presets, listings, factionRecords)
	local presetsOfKind = offer.Actor and presets.actors or presets.devices;
	local types = offer.Actor and activity.constants.ActorTypes or activity.constants.WeaponTypes;
	local presetName = Definitions.presetName(presetsOfKind, offer.Actor or offer.Device, offer);

	if not presetName then
		return;
	elseif offer.Type and not types[offer.Type] then
		Definitions.report(offer.origin, "Type can't be " .. offer.Type .. ".");
		return;
	end

	for _, entry in ipairs(offer.Actor and faction.actors or faction.items) do
		if entry.module .. "/" .. entry.preset == presetName then
			print("Void Wanderers catalog " .. catalog.PresetName .. " offers " .. presetName .. ", which " .. faction.id .. " already offers, so it was passed over.");
			return;
		end
	end

	factionRecords[offer.Actor and "addActor" or "addItem"](activity, faction, presetsOfKind[presetName], {
		price = offer.Price,
		description = offer.Description,
		unlockData = offer.MinReputation,
		type = offer.Type,
		power = offer.Power,
		offset = offer.Offset,
	}, listings);
end

return Definitions;
