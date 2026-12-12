local MissionPoints = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionPoints.readPtsData(activity, sceneName, sceneConfig)
	local points = {};

	for i = 1, activity.registry.GenericMissionCount do
		points[activity.registry.Mission[i]] = {};
	end

	for i = 1, #activity.registry.LocationMissions[sceneName] do
		points[activity.registry.LocationMissions[sceneName][i]] = {};
	end

	-- Load level data
	for k1, v1 in pairs(points) do
		local msntype = k1;

		--print (msntype)

		for k2 = 1, activity.registry.MissionMaxSets[msntype] do -- Enum sets
			local setnum = k2;

			--print ("  "..setnum)

			for k3 = 1, #activity.registry.MissionRequiredData[msntype] do -- Enum Point types
				local pttype = activity.registry.MissionRequiredData[msntype][k3].Name;

				--print ("    "..pttype)

				--print (k3)
				--print (msntype)
				--print (pttype)

				for k4 = 1, activity.registry.MissionRequiredData[msntype][k3].Max do -- Enum points
					local id = msntype .. tostring(setnum) .. pttype .. tostring(k4);

					local x = sceneConfig[id .. "X"];
					local y = sceneConfig[id .. "Y"];

					if x ~= nil and y ~= nil then
						if points[msntype] == nil then
							points[msntype] = {};
						end
						if points[msntype][setnum] == nil then
							points[msntype][setnum] = {};
						end
						if points[msntype][setnum][pttype] == nil then
							points[msntype][setnum][pttype] = {};
						end
						if points[msntype][setnum][pttype][k4] == nil then
							points[msntype][setnum][pttype][k4] = {};
						end

						points[msntype][setnum][pttype][k4] = Vector(tonumber(x), tonumber(y));
					end
				end
			end
		end
	end

	return points;
end
-----------------------------------------------------------------------
--	Returns available points set for specified mission from points array
-----------------------------------------------------------------------
function MissionPoints.getRandomMissionPointsSet(points, missionType)
	local sets = {};

	for k, v in pairs(points[missionType]) do
		sets[#sets + 1] = k;
	end
	-- TODO: Sometimes only first set works, fix this!
	local set = sets[math.random(#sets)] or sets[1];

	return set;
end
-----------------------------------------------------------------------
--	Returns int indexed array of vectors with available points of specified
--	mission type, points set and points type
-----------------------------------------------------------------------
function MissionPoints.getPointsArray(points, missionType, setIndex, pointsType)
	local vectors = {};

	--print (missionType)
	--print (setIndex)
	--print (pointsType)

	if
		points[missionType]
	and points[missionType][setIndex]
	and points[missionType][setIndex][pointsType]
	then
		for k, v in pairs(points[missionType][setIndex][pointsType]) do
			vectors[#vectors + 1] = v;
		end
	else
		print('Mission points "' .. tostring(missionType) .. ", " .. tostring(setIndex) .. ", " .. tostring(pointsType) .. '" not found.');
	end

	return vectors;
end

return MissionPoints;
