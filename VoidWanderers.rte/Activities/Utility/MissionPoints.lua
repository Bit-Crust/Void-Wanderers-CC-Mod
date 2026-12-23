local MissionPoints = {};

function MissionPoints.readPtsData(activity, sceneData)
	local points = {};

	for _, pointSetKind in ipairs(activity.registry.presets.PointSetKind) do
		local groupName = pointSetKind.id;
		points[groupName] = {};

		for _, set in ipairs(activity.sceneAreas.setsOf(sceneData, groupName)) do
			for _, pointType in ipairs(pointSetKind.PointTypes) do
				local name = activity.sceneAreas.pointAreaName(groupName, set, pointType.Name);
				local vectors = pointType.IsBox and activity.sceneAreas.corners(sceneData, name) or activity.sceneAreas.centers(sceneData, name);

				if #vectors > 0 then
					points[groupName][set] = points[groupName][set] or {};
					points[groupName][set][pointType.Name] = vectors;
				end
			end
		end
	end

	return points;
end

function MissionPoints.completeSets(points, groupName, requiredPointTypes)
	local sets = {};

	for set, pointTypes in pairs(points[groupName]) do
		local complete = true;

		for _, pointType in ipairs(requiredPointTypes or {}) do
			complete = complete and pointTypes[pointType] ~= nil;
		end

		if complete then
			table.insert(sets, set);
		end
	end

	return sets;
end

--What a mission or a kind of location requires of the sets of a kind, if anything.
function MissionPoints.requirementOf(preset, pointSetKind)
	for _, requirement in ipairs(preset.Requirements) do
		if requirement.PointSetKind == pointSetKind then
			return requirement;
		end
	end
end

--Lists the kinds of point set a mission or a kind of location requires for which the scene has no complete set, each with its required point types.
function MissionPoints.unmetRequirements(points, preset)
	local unmet = {};

	for _, requirement in ipairs(preset.Requirements) do
		local pointTypes = requirement.PointTypes;

		if #MissionPoints.completeSets(points, requirement.PointSetKind, pointTypes) == 0 then
			table.insert(unmet, requirement.PointSetKind .. (#pointTypes > 0 and " (" .. table.concat(pointTypes, ", ") .. ")" or ""));
		end
	end

	table.sort(unmet);
	return unmet;
end

function MissionPoints.getRandomMissionPointsSet(points, groupName, requiredPointTypes)
	local sets = MissionPoints.completeSets(points, groupName, requiredPointTypes);

	if #sets == 0 then
		print("ERROR: Void Wanderers scene " .. SceneMan.Scene.PresetName .. " has no usable " .. groupName .. " set. Required point types: " .. table.concat(requiredPointTypes or {}, ", "));
		return nil;
	end

	return sets[math.random(#sets)];
end

function MissionPoints.getPointsArray(points, groupName, setIndex, pointsType)
	local vectors = {};

	if
		points[groupName]
	and points[groupName][setIndex]
	and points[groupName][setIndex][pointsType]
	then
		for _, vector in ipairs(points[groupName][setIndex][pointsType]) do
			table.insert(vectors, vector);
		end
	else
		print('Mission points "' .. tostring(groupName) .. ", " .. tostring(setIndex) .. ", " .. tostring(pointsType) .. '" not found.');
	end

	return vectors;
end

return MissionPoints;
