local Records = {};

--Each kind's records by id, in the order first supplied. A record's fields are those of the earliest supplier to give them.
--A table's ids are taken in sorted order, since the order of a table's keys isn't the same from one run to the next.
function Records.gather(supplied, kind)
	local records = { byId = {}, ids = {} };

	for _, data in ipairs(supplied) do
		local entries = type(data[kind]) == "table" and data[kind] or {};
		local ids = {};

		for id in pairs(entries) do
			table.insert(ids, id);
		end

		table.sort(ids);

		for _, id in ipairs(ids) do
			local record = records.byId[id];

			if not record then
				record = {};
				records.byId[id] = record;
				table.insert(records.ids, id);
			end

			for field, value in pairs(type(entries[id]) == "table" and entries[id] or {}) do
				if record[field] == nil then
					record[field] = value;
				end
			end
		end
	end

	return records;
end

function Records.buildMusic(activity, supplied)
	local music = {};

	for typeName, musicType in pairs(activity.constants.MusicTypes) do
		music[musicType] = {};

		for _, data in ipairs(supplied) do
			for _, song in ipairs(type(data.music) == "table" and data.music[typeName] or {}) do
				if PresetMan:GetPreset("DynamicSong", song, -1) then
					table.insert(music[musicType], song);
				else
					print("ERROR: Void Wanderers music " .. song .. " isn't a DynamicSong, so it was skipped.");
				end
			end
		end
	end

	activity.registry.music = music;
end

--The names of those presets that are loaded, as "Module.rte/Preset". A name without a module is kept, for the engine to find.
function Records.loaded(presets, names)
	local list = {};

	for _, name in ipairs(names or {}) do
		if presets.byName[name] or not name:find("/") then
			table.insert(list, name);
		end
	end

	return list;
end

function Records.buildPirateBands(activity, supplied, presets)
	local gathered = Records.gather(supplied, "pirateBands");
	local bands = {};

	for _, organization in ipairs(gathered.ids) do
		local band = gathered.byId[organization];
		band.organization = organization;
		band.actors = Records.loaded(presets, band.actors);
		band.items = Records.loaded(presets, band.items);
		band.thrown = Records.loaded(presets, band.thrown);
		band.messages = band.messages or {};

		if #band.actors > 0 then
			table.insert(bands, band);
		end
	end

	activity.registry.pirateBands = bands;
end

--An encounter's script may give an isEligible(activity) function; one supplied with the encounter comes first.
function Records.buildEncounters(activity, supplied)
	local gathered = Records.gather(supplied, "encounters");
	activity.registry.encounterIds = {};
	activity.registry.encounters = {};

	for _, id in ipairs(gathered.ids) do
		local encounter = gathered.byId[id];
		encounter.id = id;

		if encounter.script and LuaMan:FileExists(encounter.script) then
			encounter.isEligible = encounter.isEligible or dofile(encounter.script).isEligible;
			table.insert(activity.registry.encounterIds, id);
			activity.registry.encounters[id] = encounter;
		else
			print("ERROR: Void Wanderers encounter " .. id .. " has no script " .. tostring(encounter.script) .. ", so it was skipped.");
		end
	end
end

--The kinds of points a scene may have. A scene may have several sets of each group.
function Records.buildPointGroups(activity, supplied)
	local gathered = Records.gather(supplied, "pointGroups");
	activity.registry.pointGroupIds = gathered.ids;
	activity.registry.pointGroups = gathered.byId;

	for _, id in ipairs(gathered.ids) do
		local group = gathered.byId[id];
		group.id = id;
		group.pointTypes = group.pointTypes or {};
	end
end

--What a location can be. Each mission is for one kind of location. A kind that is adrift is on no planet, so only an encounter leads to it.
function Records.buildLocationKinds(activity, supplied)
	local gathered = Records.gather(supplied, "locationKinds");
	activity.registry.locationKindIds = gathered.ids;
	activity.registry.locationKinds = gathered.byId;

	for _, id in ipairs(gathered.ids) do
		local kind = gathered.byId[id];
		kind.id = id;
		kind.name = kind.name or id;
		kind.adrift = kind.adrift == true;
		kind.classed = kind.classed == true;
		kind.requires = kind.requires or {};
		kind.allows = kind.allows or {};

		local missing = Records.missingRequirement(activity, kind);

		if missing then
			print("ERROR: Void Wanderers kind of location " .. id .. " requires unknown points " .. missing .. ", so it was made to require none.");
			kind.requires = {};
		end
	end
end

--The requirements of a mission or of a kind of location are the point groups it uses, each with the point types a set must have to be picked.
function Records.missingRequirement(activity, record)
	for groupName, pointTypes in pairs(record.requires) do
		local group = activity.registry.pointGroups[groupName];

		if not group then
			return groupName;
		end

		for _, name in ipairs(pointTypes) do
			local found = false;

			for _, pointType in ipairs(group.pointTypes) do
				found = found or pointType.name == name;
			end

			if not found then
				return groupName .. " " .. name;
			end
		end
	end
end

function Records.buildMissions(activity, supplied)
	local gathered = Records.gather(supplied, "missions");
	activity.registry.missionIds = {};
	activity.registry.missions = {};

	for _, id in ipairs(gathered.ids) do
		local mission = gathered.byId[id];
		mission.id = id;
		mission.name = mission.name or id;
		mission.locationKind = mission.locationKind or activity.constants.DefaultLocationKind;
		mission.contract = mission.contract ~= false;
		mission.minReputation = mission.minReputation or 0;
		mission.briefing = mission.briefing or "";
		mission.goldRewardPerDifficulty = mission.goldRewardPerDifficulty or 0;
		mission.reputationRewardPerDifficulty = mission.reputationRewardPerDifficulty or 0;
		mission.requires = mission.requires or {};

		local missing = Records.missingRequirement(activity, mission);

		if not mission.script or not LuaMan:FileExists(mission.script) then
			print("ERROR: Void Wanderers mission " .. id .. " has no script " .. tostring(mission.script) .. ", so it was skipped.");
		elseif not activity.registry.locationKinds[mission.locationKind] then
			print("ERROR: Void Wanderers mission " .. id .. " is for an unknown kind of location " .. tostring(mission.locationKind) .. ", so it was skipped.");
		elseif mission.contract and activity.registry.locationKinds[mission.locationKind].adrift then
			print("ERROR: Void Wanderers mission " .. id .. " is a contract for a " .. mission.locationKind .. ", which no ship can fly to, so it was skipped.");
		elseif missing then
			print("ERROR: Void Wanderers mission " .. id .. " requires unknown points " .. missing .. ", so it was skipped.");
		else
			table.insert(activity.registry.missionIds, id);
			activity.registry.missions[id] = mission;
		end
	end
end

function Records.buildPlanets(activity, supplied)
	local gathered = Records.gather(supplied, "planets");
	activity.registry.planetIds = gathered.ids;
	activity.registry.planets = gathered.byId;

	for _, id in ipairs(gathered.ids) do
		local planet = gathered.byId[id];
		planet.id = id;
		planet.name = planet.name or id;
		planet.position = planet.position or Vector();
		planet.scale = planet.scale or 1;
	end
end

function Records.completeLocation(activity, id, location)
	local registry = activity.registry;
	location.kind = location.kind or activity.constants.DefaultLocationKind;

	if not registry.locationKinds[location.kind] then
		print("ERROR: Void Wanderers location " .. id .. " is of an unknown kind " .. tostring(location.kind) .. ", so it was made a " .. activity.constants.DefaultLocationKind .. ".");
		location.kind = activity.constants.DefaultLocationKind;
	end

	local missions = {};

	for _, missionId in ipairs(location.missions or {}) do
		local mission = registry.missions[missionId];

		if mission and mission.locationKind ~= location.kind then
			print("ERROR: Void Wanderers location " .. id .. " has a mission " .. missionId .. " that isn't for a " .. location.kind .. ".");
		else
			table.insert(missions, missionId);
		end
	end

	location.id = id;
	location.name = location.name or id:match("[^/]+$");
	location.position = location.position or Vector();
	location.description = location.description or "";
	location.missions = missions;
	location.bombable = location.bombable ~= false;

	local kind = registry.locationKinds[location.kind];

	--What is adrift has no gravity to drop bombs by, and is nowhere that anyone contests.
	if kind.adrift then
		location.planet = nil;
		location.position = Vector();
		location.bombable = false;
		location.security = nil;
	else
		location.security = location.security or 0;
	end

	if kind.classed then
		local known = false;

		for _, class in ipairs(activity.constants.VesselClasses) do
			known = known or class == location.class;
		end

		if not known then
			print("ERROR: Void Wanderers location " .. id .. " is of an unknown class " .. tostring(location.class) .. ", so it was made a " .. activity.constants.VesselClasses[1] .. ".");
			location.class = activity.constants.VesselClasses[1];
		end
	else
		location.class = nil;
	end

	if location.playable ~= false and not activity.registry.sceneModules[id] then
		print("ERROR: Void Wanderers location " .. id .. " is not the name of any scene, so no team can be deployed there.");
		location.playable = false;
	end
end

--A scene's own location file replaces any index's entry for it.
function Records.buildLocations(activity, supplied, sceneLocations)
	local gathered = Records.gather(supplied, "locations");
	activity.registry.locationIds = gathered.ids;
	activity.registry.locations = gathered.byId;

	for _, location in pairs(gathered.byId) do
		location.inIndex = true;
	end

	for _, sceneLocation in ipairs(sceneLocations) do
		local indexed = gathered.byId[sceneLocation.id];

		if indexed then
			sceneLocation.record.inIndex = true;
		else
			table.insert(gathered.ids, sceneLocation.id);
		end

		gathered.byId[sceneLocation.id] = sceneLocation.record;
	end

	for _, id in ipairs(gathered.ids) do
		Records.completeLocation(activity, id, gathered.byId[id]);
	end
end

Records.vesselStats = { "clonesCapacity", "storageCapacity", "lifeSupport", "communication", "speed", "turrets", "turretStorage", "bombBays", "bombStorage" };

function Records.buildVessels(activity, supplied)
	local gathered = Records.gather(supplied, "vessels");
	activity.registry.vesselIds = gathered.ids;
	activity.registry.vessels = gathered.byId;

	for _, id in ipairs(gathered.ids) do
		local vessel = gathered.byId[id];
		vessel.id = id;
		vessel.name = vessel.name or id;
		vessel.price = vessel.price or 0;

		for _, stat in ipairs(Records.vesselStats) do
			vessel[stat] = { start = vessel[stat] and vessel[stat].start or 0, max = vessel[stat] and vessel[stat].max or 0 };
		end
	end
end

return Records;
