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

--A generic mission is a set of points other missions are fought over, and has no script of its own.
function Records.buildMissions(activity, supplied)
	local gathered = Records.gather(supplied, "missions");
	activity.registry.missionIds = {};
	activity.registry.missions = {};

	for _, id in ipairs(gathered.ids) do
		local mission = gathered.byId[id];
		mission.id = id;
		mission.name = mission.name or id;
		mission.minReputation = mission.minReputation or 0;
		mission.briefing = mission.briefing or "";
		mission.goldRewardPerDifficulty = mission.goldRewardPerDifficulty or 0;
		mission.reputationRewardPerDifficulty = mission.reputationRewardPerDifficulty or 0;
		mission.maxSets = mission.maxSets or 1;
		mission.pointTypes = mission.pointTypes or {};

		if mission.generic or (mission.script and LuaMan:FileExists(mission.script)) then
			table.insert(activity.registry.missionIds, id);
			activity.registry.missions[id] = mission;
		else
			print("ERROR: Void Wanderers mission " .. id .. " has no script " .. tostring(mission.script) .. ", so it was skipped.");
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

--A location's attributes are given by name, and are kept as LocationAttributeTypes.
function Records.buildLocations(activity, supplied)
	local gathered = Records.gather(supplied, "locations");
	local attributeTypes = activity.constants.LocationAttributeTypes;
	activity.registry.locationIds = gathered.ids;
	activity.registry.locations = gathered.byId;

	for _, id in ipairs(gathered.ids) do
		local location = gathered.byId[id];
		local attributes = {};

		for _, attribute in ipairs(location.attributes or {}) do
			if attributeTypes[attribute] then
				table.insert(attributes, attributeTypes[attribute]);
			else
				print("ERROR: Void Wanderers location " .. id .. " has an unknown attribute " .. tostring(attribute) .. ".");
			end
		end

		location.id = id;
		location.name = location.name or id;
		location.position = location.position or Vector();
		location.description = location.description or "";
		location.security = location.security or 0;
		location.goldPresent = location.goldPresent == true;
		location.scenes = location.scenes or {};
		location.missions = location.missions or {};
		location.attributes = attributes;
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
