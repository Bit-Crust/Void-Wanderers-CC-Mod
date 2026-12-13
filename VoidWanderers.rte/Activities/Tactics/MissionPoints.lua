local MissionPoints = {};

function MissionPoints.readPtsData(activity, sceneName, sceneData)
	local points = {};

	for _, missionType in ipairs(activity.registry.missionIds) do
		if activity.registry.missions[missionType].generic then
			points[missionType] = {};
		end
	end

	for _, missionType in ipairs(activity.registry.locations[sceneName].missions) do
		points[missionType] = {};
	end

	for msntype in pairs(points) do
		for set = 1, activity.registry.missions[msntype].maxSets do
			for _, requiredData in ipairs(activity.registry.missions[msntype].pointTypes) do
				local name = activity.sceneAreas.missionAreaName(msntype, set, requiredData.name);
				local vectors = requiredData.type == "Box" and activity.sceneAreas.corners(sceneData, name) or activity.sceneAreas.centers(sceneData, name);

				if #vectors > 0 then
					points[msntype][set] = points[msntype][set] or {};
					points[msntype][set][requiredData.name] = vectors;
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
