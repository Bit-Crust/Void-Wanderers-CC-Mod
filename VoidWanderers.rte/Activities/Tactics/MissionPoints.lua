local MissionPoints = {};

function MissionPoints.readPtsData(activity, sceneName, sceneConfig)
	local points = {};

	for i = 1, activity.registry.GenericMissionCount do
		points[activity.registry.Mission[i]] = {};
	end

	for i = 1, #activity.registry.LocationMissions[sceneName] do
		points[activity.registry.LocationMissions[sceneName][i]] = {};
	end

	for msntype in pairs(points) do
		for set = 1, activity.registry.MissionMaxSets[msntype] do
			for _, requiredData in ipairs(activity.registry.MissionRequiredData[msntype]) do
				local slotsPerEntry = requiredData.Type == "Box" and 2 or 1;
				local vectors = {};

				for entry = 1, requiredData.Max, slotsPerEntry do
					local entryVectors = {};

					for slot = entry, entry + slotsPerEntry - 1 do
						local id = msntype .. set .. requiredData.Name .. slot;
						local x = tonumber(sceneConfig[id .. "X"]);
						local y = tonumber(sceneConfig[id .. "Y"]);

						if x and y then
							table.insert(entryVectors, Vector(x, y));
						end
					end

					if #entryVectors == slotsPerEntry then
						for _, vector in ipairs(entryVectors) do
							table.insert(vectors, vector);
						end
					end
				end

				if #vectors > 0 then
					points[msntype][set] = points[msntype][set] or {};
					points[msntype][set][requiredData.Name] = vectors;
				end
			end
		end
	end

	return points;
end

function MissionPoints.getRandomMissionPointsSet(points, missionType)
	local sets = {};

	for k, v in pairs(points[missionType]) do
		sets[#sets + 1] = k;
	end
	-- TODO: Sometimes only first set works, fix this!
	return #sets > 0 and sets[math.random(#sets)] or nil;
end

function MissionPoints.getPointsArray(points, missionType, setIndex, pointsType)
	local vectors = {};

	if
		points[missionType]
	and points[missionType][setIndex]
	and points[missionType][setIndex][pointsType]
	then
		for _, vector in ipairs(points[missionType][setIndex][pointsType]) do
			table.insert(vectors, vector);
		end
	else
		print('Mission points "' .. tostring(missionType) .. ", " .. tostring(setIndex) .. ", " .. tostring(pointsType) .. '" not found.');
	end

	return vectors;
end

return MissionPoints;
