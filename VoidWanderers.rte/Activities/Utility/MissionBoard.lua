local MissionBoard = {};

function MissionBoard.saveMissionReport(activity, rep)
	activity.missionReport = {};

	for i = 1, #rep do
		activity.missionReport[i] = rep[i];
	end
end

function MissionBoard.calculateReward(activity, base, diff)
	return math.floor(base * (1 + (diff - 1) / (activity.constants.MaxDifficulty - 1) * 2));
end

function MissionBoard.normalizeDifficulty(activity, difficulty)
	return math.floor(math.min(activity.constants.MaxDifficulty, math.max(1, difficulty)));
end

function MissionBoard.contractAt(activity, location)
	for _, contract in ipairs(activity.contracts) do
		if contract.location == location then
			return contract;
		end
	end

	return nil;
end

function MissionBoard.getFullMissionDifficulty(activity, contract)
	local locationDifficulty = activity.locations.getLocationSecurity(activity, contract.location) / 10;
	return MissionBoard.normalizeDifficulty(activity, locationDifficulty + contract.difficulty - 1);
end

function MissionBoard.generateRandomMissions(activity)
	local contracts = {};
	local cpus = #activity.participants;
	local maxMissions = math.max(activity.constants.MaxMissions, math.floor(cpus / 4));
	local usedLocations = {};

	for i = 1, maxMissions do
		local contractor;
		local candidateContractors = {};
		local sum = 0;

		for id = 1, cpus do
			local rep = activity.participants[id].reputation;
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
				local rep = activity.participants[id].reputation;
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

		local reputation = activity.participants[contractor].reputation;
		local illReputation = activity.participants[target].reputation;
		local validMissionTypes = {};

		for _, missionPreset in ipairs(activity.registry.presets.Mission) do
			if missionPreset.Contract and missionPreset.MinReputation <= reputation then
				local missionTypeCandidate = {};
				missionTypeCandidate.MissionID = missionPreset.id;
				missionTypeCandidate.Scenes = {};

				for _, location in ipairs(activity.registry.presets.Location) do
					local locationProhibited = false;

					for _, prohibitedLocation in pairs(usedLocations) do
						if location.id == prohibitedLocation then
							locationProhibited = true;
							break;
						end
					end

					if
						not locationProhibited
						and location.Playable
						and activity.location ~= location.id
						and activity.registry.presets.Planet[location.Planet]
					then
						for _, allowedType in ipairs(location.Missions) do
							if missionPreset.id == allowedType then
								table.insert(missionTypeCandidate.Scenes, location.id);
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

		table.insert(contracts, {
			contractor = contractor,
			target = target,
			mission = randomMissionType.MissionID,
			location = randomMissionScene,
			difficulty = activity.contractDifficultyBonus + math.random(-1, 1) + math.max(math.abs(reputation), math.abs(illReputation)) / activity.constants.ReputationPerDifficulty,
		});
		table.insert(usedLocations, randomMissionScene);
	end

	activity.contracts = contracts;
end

return MissionBoard;
