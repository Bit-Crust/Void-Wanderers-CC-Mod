local Locations = {};

function Locations.isOfKind(activity, location, kind)
	return activity.registry.presets.Location[location] ~= nil and activity.registry.presets.Location[location].Kind == kind;
end

function Locations.positionOf(activity, locationId)
	local location = activity.registry.presets.Location[locationId];
	return location and location.Position or Vector();
end

--The missions of a location that are run when a team deploys there without a contract.
function Locations.uncontractedMissions(activity, location)
	local missions = {};

	for _, id in ipairs(location.Missions) do
		if activity.registry.presets.Mission[id] and not activity.registry.presets.Mission[id].Contract then
			table.insert(missions, id);
		end
	end

	return missions;
end

function Locations.canDeploy(activity, locationId)
	local location = activity.registry.presets.Location[locationId];

	return location ~= nil
		and location.Playable
		and (activity.missionBoard.contractAt(activity, locationId) ~= nil or #Locations.uncontractedMissions(activity, location) > 0);
end

--How a team comes to be at a location, which follows from its kind and its missions.
function Locations.describeAccess(activity, location)
	if not location then
		return "This scene is not a location";
	elseif #location.Missions == 0 then
		return "No team can deploy here: no missions are chosen";
	elseif activity.registry.presets.LocationKind[location.Kind].Adrift then
		return "Found only by an encounter";
	elseif not activity.registry.presets.Planet[location.Planet] then
		return "Out of reach: it is on no planet that is loaded";
	end

	return #Locations.uncontractedMissions(activity, location) > 0 and "Open at any time" or "Open only while a contract is offered here";
end

function Locations.deployableOfKind(activity, kind)
	local locations = {};

	for _, location in ipairs(activity.registry.presets.Location) do
		if location.Kind == kind and Locations.canDeploy(activity, location.id) then
			table.insert(locations, location.id);
		end
	end

	return locations;
end

function Locations.getLocationSecurity(activity, locationId)
	local securityLevel = 0;

	if locationId then
		local location = activity.registry.presets.Location[locationId];
		securityLevel = activity.locationSecurity[locationId] or location and location.Security or 0;
	end

	return securityLevel;
end

--What is adrift has no security of its own. The encounter that leads to it decides how hard it is.
function Locations.difficultyAt(activity, locationId)
	local location = activity.registry.presets.Location[locationId];
	local adrift = location and activity.registry.presets.LocationKind[location.Kind].Adrift;

	return activity.missionBoard.normalizeDifficulty(adrift and activity.locationDifficulty or not adrift and Locations.getLocationSecurity(activity, locationId) / activity.constants.SecurityPerDifficulty or 1);
end

function Locations.setLocationSecurity(activity, location, securityLevel)
	activity.locationSecurity[location] = securityLevel;
end

--A location is a scene, and its id is what the scene is loaded by: its preset name, qualified only if another module's scene of that name is found first.
function Locations.idOfScene(activity, moduleName, sceneName)
	return activity.registry.sceneModules[sceneName] == moduleName and sceneName or moduleName .. "/" .. sceneName;
end

function Locations.supportPath(activity, moduleName, sceneName)
	return activity.sceneAreas.supportDirectory(moduleName) .. sceneName .. ".lua";
end

--The properties that define a location. Those at their defaults are left out.
function Locations.properties(activity, presetName, location)
	local properties = { { PresetName = presetName } };

	if location.FriendlyName ~= "" and location.FriendlyName ~= presetName then
		table.insert(properties, { FriendlyName = location.FriendlyName });
	end

	for _, name in ipairs({ "Kind", "Class", "Planet" }) do
		if location[name] then
			table.insert(properties, { [name] = location[name] });
		end
	end

	if location.Planet then
		table.insert(properties, { Position = location.Position });
	end

	if location.Description ~= "" then
		table.insert(properties, { Description = location.Description });
	end

	if location.Security and location.Security ~= 0 then
		table.insert(properties, { Security = location.Security });
	end

	if location.Playable == false then
		table.insert(properties, { Playable = false });
	end

	if not location.Bombable and not activity.registry.presets.LocationKind[location.Kind].Adrift then
		table.insert(properties, { Bombable = false });
	end

	if location.SceneScriptPath then
		table.insert(properties, { SceneScriptPath = location.SceneScriptPath });
	end

	for _, mission in ipairs(location.Missions) do
		table.insert(properties, { AddMission = mission });
	end

	for _, garrison in ipairs(location.Garrisons or {}) do
		table.insert(properties, { AddGarrison = garrison });
	end

	return properties;
end

function Locations.formatValue(value)
	if type(value) == "string" then
		return (("%q"):format(value):gsub("\\\n", "\\n"));
	elseif type(value) == "userdata" then
		return "Vector(" .. value.X .. ", " .. value.Y .. ")";
	elseif type(value) == "table" then
		return ("Garrison { { Set = %d }, { Rooms = %g }, { Posts = %d } }"):format(value.Set, value.Rooms, value.Posts);
	end

	return tostring(value);
end

function Locations.writeFile(path, properties)
	LuaMan:DirectoryCreate(path:match("^(.*/)"), true);
	local file = LuaMan:FileOpen(path, "w");
	LuaMan:FileWriteLine(file, "Location {\n");

	for _, property in ipairs(properties) do
		local name, value = next(property);
		LuaMan:FileWriteLine(file, "\t{ " .. name .. " = " .. Locations.formatValue(value) .. " },\n");
	end

	LuaMan:FileWriteLine(file, "};\n");
	LuaMan:FileClose(file);
end

return Locations;
