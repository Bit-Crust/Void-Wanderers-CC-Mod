local Locations = {};

function Locations.isLocationHasAttribute(activity, location, attribute)
	for _, locationAttribute in ipairs(activity.registry.locations[location] and activity.registry.locations[location].attributes or {}) do
		if locationAttribute == attribute then
			return true;
		end
	end

	return false;
end

function Locations.getLocationSecurity(activity, location)
	local securityLevel = 0;

	if location then
		if activity.GS["Security_" .. location] ~= nil then
			securityLevel = tonumber(activity.GS["Security_" .. location]);
		else
			securityLevel = (activity.registry.locations[location] and activity.registry.locations[location].security);
		end
	end

	return securityLevel;
end

function Locations.setLocationSecurity(activity, location, securityLevel)
	activity.GS["Security_" .. location] = securityLevel;
end

--A location is a scene, and its id is what the scene is loaded by: its preset name, qualified only if another module's scene of that name is found first.
function Locations.idOfScene(activity, moduleName, sceneName)
	return activity.registry.sceneModules[sceneName] == moduleName and sceneName or moduleName .. "/" .. sceneName;
end

function Locations.supportPath(activity, moduleName, sceneName)
	return activity.sceneAreas.supportDirectory(moduleName) .. sceneName .. ".lua";
end

function Locations.quote(value)
	return (("%q"):format(value):gsub("\\\n", "\\n"));
end

function Locations.quoteList(values)
	local quoted = {};

	for _, value in ipairs(values) do
		table.insert(quoted, Locations.quote(value));
	end

	return #quoted > 0 and "{ " .. table.concat(quoted, ", ") .. " }" or "{}";
end

--Fields at their defaults are left out.
function Locations.format(activity, id, location)
	local lines = { "return {" };
	local attributes = {};

	local function add(field, value)
		table.insert(lines, "\t" .. field .. " = " .. value .. ",");
	end

	for _, attribute in ipairs(location.attributes or {}) do
		for name, value in pairs(activity.constants.LocationAttributeTypes) do
			if value == attribute then
				table.insert(attributes, name);
			end
		end
	end

	if location.name and location.name ~= "" and location.name ~= id:match("[^/]+$") then
		add("name", Locations.quote(location.name));
	end

	add("planet", Locations.quote(location.planet or ""));
	add("position", "Vector(" .. location.position.X .. ", " .. location.position.Y .. ")");

	if location.description and location.description ~= "" then
		add("description", Locations.quote(location.description));
	end

	if location.security and location.security ~= 0 then
		add("security", tostring(location.security));
	end

	if location.goldPresent then
		add("goldPresent", "true");
	end

	if location.playable == false then
		add("playable", "false");
	end

	add("missions", Locations.quoteList(location.missions or {}));

	if #attributes > 0 then
		add("attributes", Locations.quoteList(attributes));
	end

	if location.scripts then
		table.insert(lines, "\tscripts = {");

		for _, script in ipairs(location.scripts) do
			table.insert(lines, "\t\t" .. Locations.quote(script) .. ",");
		end

		table.insert(lines, "\t},");
	end

	if location.sceneScript then
		add("sceneScript", Locations.quote(location.sceneScript));
	end

	table.insert(lines, "};");
	return lines;
end

function Locations.writeFile(activity, path, id, location)
	LuaMan:DirectoryCreate(path:match("^(.*/)"), true);
	local file = LuaMan:FileOpen(path, "w");

	for _, line in ipairs(Locations.format(activity, id, location)) do
		LuaMan:FileWriteLine(file, line .. "\n");
	end

	LuaMan:FileClose(file);
end

return Locations;
