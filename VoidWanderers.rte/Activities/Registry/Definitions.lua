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
	Vector = {
		X = "number",
		Y = "number",
	},
};

Definitions.definable = { AddFaction = "Faction", AddCatalog = "Catalog" };

--A file of definitions is a list of properties, as an INI file is. A property is its name, its value and, if the value is
--an object, that object's properties.
function Definitions.isPropertyList(data)
	return type(data) == "table" and type(data[1]) == "table";
end

function Definitions.create()
	return setmetatable({ factions = {}, catalogs = {} }, { __index = Definitions });
end

function Definitions.report(origin, message)
	print("ERROR: Void Wanderers definition in " .. origin .. ": " .. message);
end

--An object with anything wrong in it is left out whole, rather than read as something its author didn't write.
function Definitions.readObject(activity, className, property, origin)
	local class = Definitions.classes[className];
	local object = {};
	local isSound = true;

	local function reject(message)
		Definitions.report(origin, message);
		isSound = false;
	end

	for i = 3, #property do
		local inner = property[i];
		local name = type(inner) == "table" and inner[1];
		local value = type(inner) == "table" and inner[2];
		local expected = class[name or ""];

		if not expected then
			reject(className .. " has no property " .. tostring(name or inner) .. ".");
		elseif Definitions.classes[expected] then
			if value == expected then
				local first = type(inner[3]) == "table" and inner[3][2] or "";
				value = Definitions.readObject(activity, expected, inner, origin .. ", " .. name .. " " .. tostring(first));
			else
				reject(name .. " must be a " .. expected .. ", not " .. tostring(value) .. ".");
				value = nil;
			end
		elseif #inner > 2 then
			reject(name .. " is a value, so it can have no properties.");
		elseif activity.constants[expected] then
			if activity.constants[expected][value] == nil then
				reject(name .. " can't be " .. tostring(value) .. ".");
			end
		elseif type(value) ~= expected then
			reject(name .. " must be a " .. expected .. ", not " .. tostring(value) .. ".");
		end

		if expected and name:sub(1, 3) == "Add" then
			object[name] = object[name] or {};
			table.insert(object[name], value);
		elseif expected then
			object[name] = value;
		end
	end

	if className == "Vector" then
		object = Vector(object.X or 0, object.Y or 0);
	elseif className == "Offer" and (object.Actor == nil) == (object.Device == nil) then
		reject("Offer must be of either an Actor or a Device.");
	end

	return isSound and object or nil;
end

--Defines what a property of a module describes, over any definition of the same class and name in that module.
function Definitions:define(activity, module, path, property)
	local className = type(property) == "table" and Definitions.definable[property[1] or ""];

	if type(property) ~= "table" then
		Definitions.report(path, tostring(property) .. " is not a property.");
		return;
	elseif not className or property[2] ~= className then
		Definitions.report(path, "nothing is defined by " .. tostring(property[1]) .. " = " .. tostring(property[2]) .. ".");
		return;
	end

	local name = nil;

	for i = 3, #property do
		name = type(property[i]) == "table" and property[i][1] == "PresetName" and property[i][2] or name;
	end

	local definition = Definitions.readObject(activity, className, property, path .. ", " .. className .. " " .. tostring(name));

	if not definition then
		return;
	elseif not definition.PresetName or className == "Catalog" and not definition.Faction then
		Definitions.report(path, className .. " " .. tostring(name) .. " must have a " .. (definition.PresetName and "Faction" or "PresetName") .. ".");
		return;
	end

	definition.module = module;
	definition.path = path;

	local definitions = className == "Faction" and self.factions or self.catalogs;
	local position = #definitions + 1;
	definition.id = definition.PresetName;

	for i, other in ipairs(definitions) do
		if other.PresetName == definition.PresetName then
			if other.module == module then
				position = i;
				definition.id = other.id;
				break;
			end

			definition.id = module .. "/" .. definition.PresetName;
		end
	end

	definitions[position] = definition;
	return className == "Faction" and definition.id or nil;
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

function Definitions.presetName(presetsOfKind, reference, definition)
	local moduleName, name = Definitions.split(reference);

	if moduleName then
		if presetsOfKind[moduleName .. "/" .. name] then
			return moduleName .. "/" .. name;
		elseif PresetMan:GetModuleID(moduleName) == -1 then
			return nil;
		end
	else
		if presetsOfKind[definition.module .. "/" .. name] then
			return definition.module .. "/" .. name;
		end

		for module in PresetMan.Modules do
			if presetsOfKind[module.FileName .. "/" .. name] then
				return module.FileName .. "/" .. name;
			end
		end
	end

	Definitions.report(definition.path, definition.PresetName .. " names " .. reference .. ", which doesn't exist.");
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
	local presetName = Definitions.presetName(presetsOfKind, offer.Actor or offer.Device, catalog);

	if not presetName then
		return;
	elseif offer.Type and not types[offer.Type] then
		Definitions.report(catalog.path, catalog.PresetName .. " offers " .. presetName .. " as an unknown Type " .. offer.Type .. ".");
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
