local LegacyCF = {};

LegacyCF.renamedKeys = {
	FactionTypes = "FactionNatureTypes",
	Brains = "BrainPresets",
	Crafts = "CraftPresets",
	LocationAmbientScript = "LocationSceneScript",
};

LegacyCF.renamedSaveKeys = {
	sceneScriptData = "ambientData",
};

LegacyCF.movedScriptPaths = {
	["VoidWanderers.rte/Activities/Tactics/Ambience/Smokes.lua"] = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
	["VoidWanderers.rte/Activities/Tactics/Ambience/Space.lua"] = false,
	["VoidWanderers.rte/Activities/Tactics/Ambience/Generic.lua"] = false,
	["MirandaZoneReavers.rte/Support/Encounters/Reavers.lua"] = "MirandaZoneReavers.rte/Support/VoidWanderers/Encounters/Reavers.lua",
};
-----------------------------------------------------------------------
-- Faction files, extensions and the closures they leave behind address the constants and registry through a CF global,
-- so one stands in for them while the activity runs, and gives back whatever it displaced when it ends.
-----------------------------------------------------------------------
function LegacyCF.install(activity)
	local displaced = rawget(_G, "CF");
	local displacedMetatable = type(displaced) == "table" and getmetatable(displaced);

	if displacedMetatable and displacedMetatable.isVoidWanderersProxy then
		displaced = displacedMetatable.displaced;
	end

	rawset(_G, "CF", setmetatable({}, {
		isVoidWanderersProxy = true,
		displaced = displaced,
		__index = function(_, key)
			key = LegacyCF.renamedKeys[key] or key;
			local value = activity.constants[key];

			if value == nil then
				value = activity.registry[key];
			end

			return value;
		end,
		__newindex = function(_, key, value)
			key = LegacyCF.renamedKeys[key] or key;

			if activity.constants[key] ~= nil then
				activity.constants[key] = value;
			else
				activity.registry[key] = value;
			end
		end,
	}));
end

function LegacyCF.uninstall(activity)
	local proxy = rawget(_G, "CF");
	local metatable = type(proxy) == "table" and getmetatable(proxy);

	if metatable and metatable.isVoidWanderersProxy then
		rawset(_G, "CF", metatable.displaced);
	end
end
-----------------------------------------------------------------------
-- Older faction files write ad hoc CF_ prefixed globals, so those are routed onto CF while content loads, and only then,
-- because the metatable answers every missed global in the master state.
-----------------------------------------------------------------------
function LegacyCF.runContent(activity, load)
	local displaced = getmetatable(_G);
	local displacedIndex = displaced and displaced.__index;
	local displacedNewIndex = displaced and displaced.__newindex;
	local renamedKeys = LegacyCF.renamedKeys;

	setmetatable(_G, {
		__index = function(globals, key)
			if type(key) == "string" and key:sub(1, 3) == "CF_" then
				local legacyKey = key:sub(4, -1);
				return CF[renamedKeys[legacyKey] or legacyKey];
			elseif type(displacedIndex) == "function" then
				return displacedIndex(globals, key);
			elseif displacedIndex then
				return displacedIndex[key];
			end
		end,
		__newindex = function(globals, key, value)
			if type(key) == "string" and key:sub(1, 3) == "CF_" then
				local legacyKey = key:sub(4, -1);
				CF[renamedKeys[legacyKey] or legacyKey] = value;
			elseif type(displacedNewIndex) == "function" then
				displacedNewIndex(globals, key, value);
			elseif displacedNewIndex then
				displacedNewIndex[key] = value;
			else
				rawset(globals, key, value);
			end
		end,
	});

	local loaded, message = pcall(load);
	setmetatable(_G, displaced);

	if not loaded then
		error(message, 0);
	end
end

return LegacyCF;
