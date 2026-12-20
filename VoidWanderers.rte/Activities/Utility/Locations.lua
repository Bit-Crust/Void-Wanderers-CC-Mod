local Locations = {};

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

--How a team comes to be at a location, which follows from its kind and its missions.
function Locations.describeAccess(activity, record)
	if not record then
		return "This scene is not a location";
	elseif #record.missions == 0 then
		return "No team can deploy here: no missions are chosen";
	elseif activity.registry.locationKinds[record.kind].adrift then
		return "Found only by an encounter";
	elseif not activity.registry.planets[record.planet] then
		return "Out of reach: it is on no planet that is loaded";
	end

	return #Locations.uncontractedMissions(activity, record) > 0 and "Open at any time" or "Open only while a contract is offered here";
end

function Locations.deployableOfKind(activity, kind)
	local locations = {};

	for _, id in ipairs(activity.registry.locationIds) do
		if Locations.isOfKind(activity, id, kind) and Locations.canDeploy(activity, id) then
			table.insert(locations, id);
		end
	end

	return locations;
end

function Locations.getLocationSecurity(activity, locationId)
	local securityLevel = 0;

	if locationId then
		local savedSecurity = activity.GS["Security_" .. locationId];

		if savedSecurity ~= nil then
			securityLevel = tonumber(savedSecurity);
		else
			local location = activity.registry.locations[locationId];
			securityLevel = location and location.security or 0;
		end
	end

	return securityLevel;
end

--What is adrift has no security of its own. The encounter that leads to it decides how hard it is.
function Locations.difficultyAt(activity, location)
	local record = activity.registry.locations[location];
	local adrift = record and activity.registry.locationKinds[record.kind].adrift;

	return activity.missionBoard.normalizeDifficulty(activity, adrift and tonumber(activity.GS["LocationDifficulty"]) or not adrift and Locations.getLocationSecurity(activity, location) / 10 or 1);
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

	if location.class then
		add("class", Locations.quote(location.class));
	end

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

	if location.playable == false then
		add("playable", "false");
	end

	add("missions", Locations.quoteList(location.missions));

	if not location.bombable and not activity.registry.locationKinds[location.kind].adrift then
		add("bombable", "false");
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
