local Locations = {};

function Locations.isLocationHasAttribute(activity, location, attribute)
	for _, locationAttribute in ipairs(activity.registry.locations[location] and activity.registry.locations[location].attributes or {}) do
		if locationAttribute == attribute then
			return true;
		end
	end

	return false;
end

function Locations.isOfKind(activity, location, kind)
	return activity.registry.locations[location] ~= nil and activity.registry.locations[location].kind == kind;
end

--The missions of a location's record, one of which is run when a team deploys there without a contract.
function Locations.uncontractedMissions(activity, record)
	local missions = {};

	for _, id in ipairs(record.missions) do
		if activity.registry.missions[id] and not activity.registry.missions[id].contract then
			table.insert(missions, id);
		end
	end

	return missions;
end

function Locations.canDeploy(activity, location)
	local record = activity.registry.locations[location];

	return record ~= nil
		and record.playable ~= false
		and (activity.missionBoard.contractAt(activity, location) ~= nil or #Locations.uncontractedMissions(activity, record) > 0);
end

--How a team comes to be at a location, which follows from its planet and its missions.
function Locations.describeAccess(activity, record)
	if not record then
		return "This scene is not a location";
	end

	local uncontracted = #Locations.uncontractedMissions(activity, record) > 0;

	if #record.missions == 0 then
		return "No team can deploy here: no missions are chosen";
	elseif record.planet then
		return uncontracted and "Open at any time" or "Open only while a contract is offered here";
	else
		return uncontracted and "Found only by an encounter" or "Out of reach: contracts are offered only on planets";
	end
end

--Locations that are on no planet, which only an encounter leads to.
function Locations.adrift(activity, kind)
	local locations = {};

	for _, id in ipairs(activity.registry.locationIds) do
		if Locations.isOfKind(activity, id, kind) and not activity.registry.locations[id].planet and Locations.canDeploy(activity, id) then
			table.insert(locations, id);
		end
	end

	return locations;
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

	local function add(field, value)
		table.insert(lines, "\t" .. field .. " = " .. value .. ",");
	end

	if location.name and location.name ~= "" and location.name ~= id:match("[^/]+$") then
		add("name", Locations.quote(location.name));
	end

	add("kind", Locations.quote(location.kind));

	if location.planet then
		add("planet", Locations.quote(location.planet));
		add("position", "Vector(" .. location.position.X .. ", " .. location.position.Y .. ")");
	end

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

	add("missions", Locations.quoteList(location.missions));

	if #location.attributes > 0 then
		add("attributes", Locations.quoteList(location.attributes));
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
