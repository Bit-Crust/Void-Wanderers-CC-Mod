local MissionPoints = {};

function MissionPoints.readPtsData(activity, sceneName, sceneData)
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
				local name = activity.sceneAreas.missionAreaName(msntype, set, requiredData.Name);
				local vectors = requiredData.Type == "Box" and activity.sceneAreas.corners(sceneData, name) or activity.sceneAreas.centers(sceneData, name);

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
