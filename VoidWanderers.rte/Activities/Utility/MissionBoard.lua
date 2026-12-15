local MissionBoard = {};

function MissionBoard.saveMissionReport(activity, rep)
	for i = 1, activity.constants.MaxMissionReportLines do
		activity.GS["MissionReport" .. i] = nil;
	end

	for i = 1, #rep do
		activity.GS["MissionReport" .. i] = rep[i];
	end
end

function MissionBoard.calculateReward(activity, base, diff)
	return math.floor(base * (1 + (diff - 1) / (activity.constants.MaxDifficulty - 1) * 2));
end

function MissionBoard.normalizeDifficulty(activity, difficulty)
	return math.floor(math.min(activity.constants.MaxDifficulty, math.max(1, difficulty)));
end

function MissionBoard.contractAt(activity, location)
	for i = 1, activity.constants.MaxMissions do
		if location ~= nil and activity.GS["Mission" .. i .. "Location"] == location then
			return i;
		end
	end
end

function MissionBoard.getFullMissionDifficulty(activity, location, missionID)
	if not activity.GS["Mission" .. missionID .. "Difficulty"] then
		error("No mission at ID " .. tostring(missionID), 2);
	end

	local locationDifficulty = activity.locations.getLocationSecurity(activity, location) / 10;
	local missionDifficulty = tonumber(activity.GS["Mission" .. missionID .. "Difficulty"]);
	return MissionBoard.normalizeDifficulty(activity, locationDifficulty + missionDifficulty - 1);
end

function MissionBoard.generateRandomMissions(activity)
	local missions = {};
	local cpus = tonumber(activity.GS["ActiveCPUs"]);
	local maxMissions = math.max(activity.constants.MaxMissions, math.floor(cpus / 4));
	local usedLocations = {};

	for i = 1, maxMissions do
		local contractor;
		local candidateContractors = {};
		local sum = 0;

		for id = 1, cpus do
			local rep = tonumber(activity.GS["Participant" .. id .. "Reputation"]);
			local weight = 1 / math.max(1, 1 - rep / 1000);
			sum = sum + weight;
			table.insert(candidateContractors, {sum, id});
		end

		local pick = math.random() * sum;

		for id = 1, #candidateContractors do
			if pick <= candidateContractors[id][1] then
				contractor = candidateContractors[id][2];
				break;
			end
		end

		local target;
		local candidateTargets = {};
		sum = 0;

		for id = 1, cpus do
			if id ~= contractor then
				local rep = tonumber(activity.GS["Participant" .. id .. "Reputation"]);
				local weight = 1 / math.max(1, 1 + rep / 1000);
				sum = sum + weight;
				table.insert(candidateTargets, {sum, id});
			end
		end

		pick = math.random() * sum;

		for id = 1, #candidateTargets do
			if pick <= candidateTargets[id][1] then
				target = candidateTargets[id][2];
				break;
			end
		end

		local reputation = tonumber(activity.GS["Participant" .. contractor .. "Reputation"]);
		local illReputation = tonumber(activity.GS["Participant" .. target .. "Reputation"]);
		local validMissionTypes = {};

		for _, missionType in ipairs(activity.registry.missionIds) do
			if activity.registry.missions[missionType].contract and activity.registry.missions[missionType].minReputation <= reputation then
				local missionTypeCandidate = {};
				missionTypeCandidate.MissionID = missionType;
				missionTypeCandidate.Scenes = {};

				for _, locationName in pairs(activity.registry.locationIds) do
					local locationProhibited = false;

					for _, prohibitedLocation in pairs(usedLocations) do
						if locationName == prohibitedLocation then
							locationProhibited = true;
							break;
						end
					end

					if
						not locationProhibited
						and activity.registry.locations[locationName].playable ~= false
						and activity.GS.Location ~= locationName
						and activity.registry.planets[activity.registry.locations[locationName].planet]
					then
						for _, allowedType in pairs(activity.registry.locations[locationName].missions) do
							if missionType == allowedType then
								table.insert(missionTypeCandidate.Scenes, locationName);
								break;
							end
						end
					end
				end

				if #missionTypeCandidate.Scenes > 0 then
					table.insert(validMissionTypes, missionTypeCandidate);
				end
			end
		end

		if #validMissionTypes == 0 then
			break;
		end

		local randomMissionType = validMissionTypes[math.random(#validMissionTypes)];

		local typeScenes = randomMissionType.Scenes;
		local randomMissionScene = typeScenes[math.random(#typeScenes)];

		local mission = {};
		mission.SourcePlayer = contractor;
		mission.TargetPlayer = target;
		mission.Type = randomMissionType.MissionID;
		mission.Location = randomMissionScene;
		mission.Difficulty = tonumber(activity.GS["MissionDifficultyBonus"]) + math.random(-1, 1) + math.max(math.abs(reputation), math.abs(illReputation)) / activity.constants.ReputationPerDifficulty;
		missions[i] = mission;
		table.insert(usedLocations, mission.Location);
	end

	for i = 1, maxMissions do
		local mission = missions[i] or {};
		activity.GS["Mission" .. i .. "SourcePlayer"] = mission.SourcePlayer;
		activity.GS["Mission" .. i .. "TargetPlayer"] = mission.TargetPlayer;
		activity.GS["Mission" .. i .. "Type"] = mission.Type;
		activity.GS["Mission" .. i .. "Location"] = mission.Location;
		activity.GS["Mission" .. i .. "Difficulty"] = mission.Difficulty;
	end
end

return MissionBoard;
