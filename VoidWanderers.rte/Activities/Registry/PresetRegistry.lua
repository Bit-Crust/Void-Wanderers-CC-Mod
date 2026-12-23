local PresetRegistry = {};

function PresetRegistry.load(activity)
	local classes = dofile("VoidWanderers.rte/Activities/Registry/Classes.lua");
	local registry = setmetatable({
		activity = activity,
		classes = classes,
		derivation = dofile("VoidWanderers.rte/Activities/Registry/Derivation.lua"),
		presets = {},
		moduleOrder = {},
		sceneModules = {},
		factionOffers = {},
		marketOffers = {},
		removedItems = {},
		discardedItems = {},
		music = {},
	}, { __index = PresetRegistry });

	activity.registry = registry;
	activity.legacyCF.store = activity.legacyCF.createStore(activity);

	for _, className in ipairs(classes.order) do
		registry.presets[className] = {};
	end

	--Void Wanderers comes first, as the game's own modules do in the game's.
	local modules = { PresetMan:GetDataModule(PresetMan:GetModuleID("VoidWanderers.rte")) };

	for module in PresetMan.Modules do
		if module.FileName ~= "VoidWanderers.rte" then
			table.insert(modules, module);
		end
	end

	for i, module in ipairs(modules) do
		registry.moduleOrder[module.FileName] = i;
	end

	registry:findEntities();

	activity.legacyCF.runContent(activity, function()
		for _, module in ipairs(modules) do
			registry:readModule(module);
		end
	end);

	activity.legacyCF.define(activity);
	registry.derivation.defineFactions(registry, modules);
	registry.derivation.defineCatalogs(registry, modules);
	registry:finishAll();
	activity.legacyCF.project(activity);
end

function PresetRegistry.report(origin, message)
	print("ERROR: Void Wanderers definition at " .. origin .. ": " .. message);
end

--Every actor and device preset by module and preset name, each kind apart, since a device and an actor may share a name. Of two
--devices of one name but different classes, one that can be bought is meant before one that can't. A scene
--is found by its bare name in the earliest module that has one so named.
function PresetRegistry:findEntities()
	self.entities = { Actor = {}, Device = {} };

	for module in PresetMan.Modules do
		for entity in module.Presets do
			local kind = IsActor(entity) and "Actor" or IsHeldDevice(entity) and "Device";
			local name = kind and entity:GetModuleAndPresetName();

			if kind then
				entity = ToMOSRotating(entity);
				local other = self.entities[kind][name];

				if not other or entity.Buyable and not other.Buyable then
					self.entities[kind][name] = entity;
				end
			end
		end

		for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", PresetMan:GetModuleID(module.FileName)) do
			self.sceneModules[module.FileName .. "/" .. scene.PresetName] = module.FileName;
			self.sceneModules[scene.PresetName] = self.sceneModules[scene.PresetName] or module.FileName;
		end
	end
end

function PresetRegistry:describe(kind, name)
	local preset = self.entities[kind][name];
	return preset and { kind = kind, preset = preset.PresetName, module = preset.ModuleName, class = preset.ClassName };
end

function PresetRegistry:entity(description)
	return self.entities[description.kind][description.module .. "/" .. description.preset];
end
-----------------------------------------------------------------------
-- Reading. A module has its own index, or else Void Wanderers' support for it. Each of its scenes may have a file for its location.
-----------------------------------------------------------------------
function PresetRegistry:readModule(module)
	local activity = self.activity;
	local name = module.FileName:gsub("%.rte$", "");
	local ownIndex = module.FileName .. "/Support/VoidWanderers/Index.lua";
	local supportIndex = "VoidWanderers.rte/Support/" .. name .. "/Index.lua";
	local factionFile = module.FileName .. "/FactionFiles/" .. name .. ".lua";

	if LuaMan:FileExists(ownIndex) then
		print("Void Wanderers index " .. ownIndex);
		self:readFile(ownIndex, module.FileName);
	else
		if LuaMan:FileExists(factionFile) then
			print("Loading native faction file: " .. module.FriendlyName);
			dofile(factionFile);
		end

		if LuaMan:FileExists(supportIndex) then
			print("Void Wanderers index " .. supportIndex);
			self:readFile(supportIndex, module.FileName);
		end
	end

	activity.legacyCF.claim(activity, module.FileName);

	for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", PresetMan:GetModuleID(module.FileName)) do
		local path = activity.locations.supportPath(activity, module.FileName, scene.PresetName);

		if LuaMan:FileExists(path) then
			self:readFile(path, module.FileName);
		end
	end
end

--What a file defines belongs to the module it supports, whoever supplies the file. It sees the game's globals, each class as a
--function that reads an object of it, and IncludeFile.
function PresetRegistry:readFile(path, moduleName)
	local chunk, message = loadfile(path);

	if chunk then
		local environment = {
			IncludeFile = function(includedPath)
				self:readFile(includedPath, moduleName);
			end,
		};

		for className in pairs(self.classes.classes) do
			environment[className] = function(properties)
				--Multiplayer takes debug.getinfo away, but an error still names the line of its caller.
				local _, position = pcall(error, "", 3);
				return self:read(className, properties, moduleName, path .. ":" .. position:match(":(%d+):"));
			end;
		end

		local isRead;
		setfenv(chunk, setmetatable(environment, { __index = _G, __newindex = _G }));
		isRead, message = pcall(chunk);

		if isRead then
			return;
		end
	end

	print("ERROR: Void Wanderers support " .. path .. " could not be read past this: " .. tostring(message));
end

function PresetRegistry.nameOf(types, value)
	for name, typeValue in pairs(types) do
		if typeValue == value and name ~= "ANY" then
			return name;
		end
	end
end

function PresetRegistry.typeOf(value)
	if type(value) == "table" and value.ClassName then
		return value.ClassName;
	end

	return type(value) == "userdata" and value.ClassName or type(value);
end

--The value a property holds once read, or else what is wrong with it.
function PresetRegistry:readValue(name, expected, value)
	local constants = self.activity.constants[expected];
	local class = self.classes.classes[expected];

	if constants then
		if constants[value] == nil then
			return nil, name .. " can't be " .. tostring(value) .. ".";
		end

		return constants[value];
	end

	local isName = self.entities[expected] or class and not class.isPart or expected == "FilePath" or expected == "DynamicSong";
	local expectedType = isName and "string" or expected;

	if PresetRegistry.typeOf(value) ~= expectedType then
		return nil, name .. " must be of type " .. expectedType .. ", not " .. PresetRegistry.typeOf(value) .. ".";
	elseif expected == "FilePath" and not LuaMan:FileExists(value) then
		return nil, name .. " is " .. value .. ", which doesn't exist.";
	elseif expected == "DynamicSong" and not PresetMan:GetPreset("DynamicSong", value, -1) then
		return nil, name .. " is " .. value .. ", which isn't a DynamicSong.";
	end

	return value;
end

--Reads an object from its properties in order. An object of a class that isn't a part is a preset, and is defined by its reading.
function PresetRegistry:read(className, properties, moduleName, origin)
	local class = self.classes.classes[className];
	local object = { ClassName = className, ModuleName = moduleName, origin = origin, lineage = { moduleName } };
	local isDefinition = false;

	local function reject(message)
		PresetRegistry.report(origin, message);
		object.isBroken = true;
	end

	for name in pairs(class.properties) do
		if name:sub(1, 3) == "Add" then
			object[name:sub(4) .. "s"] = {};
		end
	end

	if type(properties) ~= "table" then
		reject(className .. " must be given a list of properties.");
		properties = {};
	end

	for _, property in ipairs(properties) do
		local name, value;

		if type(property) == "table" then
			name, value = next(property);
		end

		local expected = class.properties[name or ""];

		if name == nil or next(property, name) ~= nil then
			reject(className .. " has a property that isn't one name and its value.");
		elseif not expected then
			reject(className .. " has no property " .. tostring(name) .. ".");
		elseif type(value) == "table" and value.isBroken then
			local part = self.classes.classes[value.ClassName];
			object.isBroken = object.isBroken or not part.isOptional;
		else
			local message;
			value, message = self:readValue(name, expected, value);

			if message then
				reject(message);
			elseif name == "PresetName" then
				object.PresetName = value ~= "None" and value or nil;
				isDefinition = object.PresetName ~= nil;
			elseif name == "CopyOf" then
				if value ~= "None" then
					local original = self:find(className, value, object.lineage);

					if original then
						self:copy(object, original);
						isDefinition = false;
					else
						reject(className .. " " .. value .. " has not been read, so it can't be copied.");
					end
				end
			elseif name:sub(1, 3) == "Add" then
				table.insert(object[name:sub(4) .. "s"], value);
			else
				object[name] = value;
			end
		end
	end

	if class.isPart then
		if className == "Offer" and (object.Actor and 1 or 0) + (object.Device and 1 or 0) + (object.Bomb and 1 or 0) ~= 1 then
			reject("Offer must be of one Actor, Device or Bomb.");
		end
	elseif not object.isBroken then
		if isDefinition then
			self:define(object);
		else
			reject(className .. " must have a PresetName of its own.");
		end
	end

	return object;
end

--A copy has everything its original does. Names without a module that came with it are still looked for where the original was.
function PresetRegistry:copy(object, original)
	for name in pairs(self.classes.classes[object.ClassName].properties) do
		local listName = name:sub(1, 3) == "Add" and name:sub(4) .. "s";

		if listName then
			object[listName] = { unpack(original[listName]) };
		else
			object[name] = original[name];
		end
	end

	object.lineage = { object.ModuleName, unpack(original.lineage) };
end

--Presets are kept in the order of their modules. A definition replaces any of the same class and name in the same module, in its place.
function PresetRegistry:define(object)
	local presets = self.presets[object.ClassName];
	local position = #presets + 1;

	for i, other in ipairs(presets) do
		if other.ModuleName == object.ModuleName and other.PresetName == object.PresetName then
			presets[i] = object;

			if other.id then
				presets[other.id] = nil;
			end

			return;
		elseif self.moduleOrder[other.ModuleName] > self.moduleOrder[object.ModuleName] then
			position = math.min(position, i);
		end
	end

	table.insert(presets, position, object);
end

function PresetRegistry:remove(object)
	local presets = self.presets[object.ClassName];

	for i = #presets, 1, -1 do
		if presets[i] == object then
			table.remove(presets, i);
		end
	end

	if object.id and presets[object.id] == object then
		presets[object.id] = nil;
	end
end
-----------------------------------------------------------------------
-- Finding presets by name, which is done once every module has been read.
-----------------------------------------------------------------------
function PresetRegistry.split(name)
	local moduleName, presetName = name:match("^([^/]+%.rte)/(.+)$");

	if not moduleName then
		return nil, name;
	end

	local id = PresetMan:GetModuleID(moduleName);
	return id ~= -1 and PresetMan:GetDataModule(id).FileName or moduleName, presetName;
end

--A name without a module is looked for in the modules of the lineage, and then in all of them in order.
function PresetRegistry:find(className, name, lineage)
	local moduleName, presetName = PresetRegistry.split(name);
	local found, foundRank = nil, math.huge;

	for i, preset in ipairs(self.presets[className]) do
		if preset.PresetName == presetName and (not moduleName or preset.ModuleName == moduleName) then
			local rank = #lineage + i;

			for j = #lineage, 1, -1 do
				rank = preset.ModuleName == lineage[j] and j or rank;
			end

			if rank < foundRank then
				found, foundRank = preset, rank;
			end
		end
	end

	return found;
end

--As in the game, a name that its module lacks is then looked for in the game's own modules.
function PresetRegistry:findEntity(kind, name, lineage)
	local moduleName, presetName = PresetRegistry.split(name);

	if moduleName then
		local found = self:describe(kind, moduleName .. "/" .. presetName);
		local isLoaded = PresetMan:GetModuleID(moduleName) ~= -1;

		for module in PresetMan.Modules do
			if found or not isLoaded or PresetMan:GetModuleID(module.FileName) >= self.activity.constants.OfficialModuleCount then
				break;
			end

			found = self:describe(kind, module.FileName .. "/" .. presetName);
		end

		return found;
	end

	for _, lineageModule in ipairs(lineage) do
		if self.entities[kind][lineageModule .. "/" .. presetName] then
			return self:describe(kind, lineageModule .. "/" .. presetName);
		end
	end

	for module in PresetMan.Modules do
		if self.entities[kind][module.FileName .. "/" .. presetName] then
			return self:describe(kind, module.FileName .. "/" .. presetName);
		end
	end
end

--A preset of Void Wanderers' is known by its id from here on, and one of the game's by its description. A name that nothing has
--is an error, unless it is of a module that isn't loaded.
function PresetRegistry:resolve(object, expected, name)
	local found;

	if self.entities[expected] then
		found = type(name) == "table" and name or self:findEntity(expected, name, object.lineage);
	else
		local preset = self:find(expected, name, object.lineage);
		found = preset and preset.id;
	end

	local moduleName = not found and PresetRegistry.split(name);

	if not found and (not moduleName or PresetMan:GetModuleID(moduleName) ~= -1) then
		PresetRegistry.report(object.origin, expected .. " " .. name .. " doesn't exist.");
	end

	return found;
end
-----------------------------------------------------------------------
-- Finishing, once every preset has been defined.
-----------------------------------------------------------------------
--A preset is known by its name alone, unless an earlier module has one of that name. A location is known by what loads its scene.
function PresetRegistry:identify(object)
	local presets = self.presets[object.ClassName];
	local qualified = object.ModuleName .. "/" .. object.PresetName;
	local sceneModule = object.ClassName == "Location" and self.sceneModules[qualified] and self.sceneModules[object.PresetName];
	object.id = object.PresetName;

	if sceneModule and sceneModule ~= object.ModuleName or presets[object.id] and presets[object.id] ~= object then
		object.id = qualified;
	end

	presets[object.id] = object;
end

--Gives whether the object is whole. A name of a preset of Void Wanderers' that isn't found is kept, and is of nothing.
function PresetRegistry:finish(object)
	local class = self.classes.classes[object.ClassName];

	for name, value in pairs(class.defaults or {}) do
		if object[name] == nil then
			object[name] = value;
		end
	end

	for _, name in ipairs(class.required or {}) do
		if object[name] == nil then
			PresetRegistry.report(object.origin, object.ClassName .. " must have a " .. name .. ".");
			return false;
		end
	end

	for name, expected in pairs(class.properties) do
		local listName = name:sub(1, 3) == "Add" and name:sub(4) .. "s";
		local valueClass = self.classes.classes[expected];

		if valueClass and valueClass.isPart then
			local whole = {};

			for _, part in ipairs(object[listName]) do
				if self:finish(part) then
					table.insert(whole, part);
				elseif not valueClass.isOptional then
					return false;
				end
			end

			object[listName] = whole;
		elseif valueClass or self.entities[expected] then
			if listName then
				local found = {};

				for _, value in ipairs(object[listName]) do
					table.insert(found, self:resolve(object, expected, value) or valueClass and value or nil);
				end

				object[listName] = found;
			elseif object[name] ~= nil then
				object[name] = self:resolve(object, expected, object[name]) or valueClass and object[name] or nil;
			end
		end
	end

	if class.properties.FriendlyName then
		object.FriendlyName = object.FriendlyName or object.PresetName;
	end

	local finishClass = self.classes.finish[object.ClassName];
	local message = finishClass and finishClass(object, self);

	if message then
		PresetRegistry.report(object.origin, message);
	end

	return message == nil;
end

function PresetRegistry:finishAll()
	for _, className in ipairs(self.classes.order) do
		for _, preset in ipairs(self.presets[className]) do
			self:identify(preset);
		end
	end

	for _, className in ipairs(self.classes.order) do
		for _, preset in ipairs({ unpack(self.presets[className]) }) do
			if not self:finish(preset) then
				self:remove(preset);
			end
		end
	end

	for _, musicType in pairs(self.activity.constants.MusicTypes) do
		self.music[musicType] = {};
	end

	for _, soundtrack in ipairs(self.presets.Soundtrack) do
		for _, track in ipairs(soundtrack.Tracks) do
			table.insert(self.music[track.Type], track.Song);
		end
	end

	self:supplyOffers();
end

--A faction is supplied by its own module's catalogs first, then by others in order. What is already offered there stands.
function PresetRegistry:supplyOffers()
	for _, market in pairs(self.activity.constants.MarketTypes) do
		self.marketOffers[market] = { Actor = {}, Device = {}, Bomb = {} };
	end

	for _, faction in ipairs(self.presets.Faction) do
		self.factionOffers[faction.id] = { Actor = {}, Device = {}, Bomb = {} };
	end

	for _, isOwn in ipairs({ true, false }) do
		for _, catalog in ipairs(self.presets.Catalog) do
			local faction = self.presets.Faction[catalog.Faction];

			if isOwn == (faction ~= nil and faction.ModuleName == catalog.ModuleName) and (faction or catalog.Market) then
				for _, offer in ipairs(catalog.Offers) do
					self:supplyOffer(catalog, offer);
				end
			end
		end
	end
end

function PresetRegistry:supplyOffer(catalog, offer)
	local offers = (catalog.Market and self.marketOffers[catalog.Market] or self.factionOffers[catalog.Faction])[offer.kind];

	if catalog.Market and not self.activity.constants.MarketKinds[catalog.Market][offer.kind] then
		PresetRegistry.report(offer.origin, "Catalog " .. catalog.PresetName .. " can't offer its market a " .. offer.kind .. ".");
		return;
	end

	for _, other in ipairs(offers) do
		if other.module == offer.module and other.preset == offer.preset then
			return;
		end
	end

	table.insert(offers, offer);

	if #offer.RemovedItems > 0 then
		self.removedItems[offer.preset] = offer.RemovedItems;
	end

	if #offer.DiscardedItems > 0 then
		self.discardedItems[offer.preset] = offer.DiscardedItems;
	end
end

return PresetRegistry;
