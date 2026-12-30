local mission = {};

-----------------------------------------------------------------------
--	Runs at a site deployed to without a contract.
--	Points:		Deployment<n>: Ambient Enemy, Enemy LZ.
--	Events:		Ambient Enemy points are seeded alternately for teams 3 and 4, each a random
--				participant. Periodically a dropship of either lands at an Enemy LZ while it
--				has fewer than 5 active units. From difficulty 2, if any participant is hostile,
--				periodically a dropship of 3 units of the angriest lands as team 2, which may
--				carry prints.
--				After 90 seconds each team's active units go after the nearest units of
--				another: 2 after 1, 3 after 4, 4 after 3, falling back to lower teams.
-----------------------------------------------------------------------
function mission:create(activity)
	print("SKIRMISH CREATE");

	local deploymentIndex = self.pointSets["Deployment"];
	local activeCPUs = #activity.participants;
	local team2Player = activity.factions.getAngriestPlayer(activity);
	local team3Player = math.random(2, activeCPUs);
	local team4Player = math.random(2, activeCPUs - 1);

	if team4Player >= team3Player then
		team4Player = team4Player + 1;
	end

	self.teamParticipants = { team2Player, team3Player, team4Player };
	self.defaultHostilities = { Activity.TEAM_1, Activity.TEAM_4, Activity.TEAM_3 };

	for _, participant in pairs(self.teamParticipants) do
		local faction = activity.factions.getPlayerFaction(activity, participant);
		local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, self.difficulty);
		activity.spawning.createAIUnitPresets(activity, participant, techLevel);
	end

	local ambientPosts = activity.missionPoints.getPointsArray(activity.pts, "Deployment", deploymentIndex, "Ambient Enemy");
	ambientPosts = activity.selection.randomSampleOfList(ambientPosts, math.ceil(activity.constants.AmbientEnemyRate * #ambientPosts));

	for i, post in ipairs(ambientPosts) do
		local team = i % 2 == 0 and Activity.TEAM_3 or Activity.TEAM_4;
		local participant = self.teamParticipants[team];
		local preset = math.random(activity.constants.PresetTypes.ENGINEER);
		local aiMode = Actor.AIMODE_GOLDDIG;

		if preset ~= activity.constants.PresetTypes.ENGINEER then
			aiMode = math.random() < 0.7 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
		end

		activity.missionHandler:SpawnViaTable{ Preset = preset, Team = team, Player = participant, AIMode = aiMode, Pos = post };

		if math.random() < activity.constants.AmbientEnemyDoubleSpawn then
			activity.missionHandler:SpawnViaTable{ Preset = activity.constants.PresetTypes.ENGINEER, Team = team, Player = participant, AIMode = Actor.AIMODE_GOLDDIG, Pos = post };
		end
	end

	activity.missionHandler:WreckDoors(0.5);

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Deployment", deploymentIndex, "Enemy LZ");

	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(activity.constants.AmbientReinforcementsInterval);

	self.interventionTimer = Timer();
	self.interventionTimer:SetSimTimeLimitS(activity.constants.AmbientReinforcementsInterval * 2.5);

	self.hostilitiesTimer = Timer();
	self.hostilitiesTimer:SetSimTimeLimitS(90);
end

function mission:update(activity)
	local totalUnits = {};
	local activeUnits = {};
	local sentryUnits = {};
	local miningUnits = {};

	for team = Activity.NOTEAM, Activity.MAXTEAMCOUNT - 1 do
		totalUnits[team] = 0;
		activeUnits[team] = {};
		sentryUnits[team] = {};
		miningUnits[team] = {};
	end

	for actor in MovableMan.Actors do
		if IsAHuman(actor) or IsACrab(actor) then
			totalUnits[actor.Team] = totalUnits[actor.Team] + 1;

			if actor:HasObjectInGroup("Tools - Diggers") then
				if actor.Team ~= Activity.TEAM_1 then
					actor.AIMode = Actor.AIMODE_GOLDDIG;
				end

				table.insert(miningUnits[actor.Team], actor);
			elseif actor.AIMode == Actor.AIMODE_SENTRY then
				table.insert(sentryUnits[actor.Team], actor);
			else
				table.insert(activeUnits[actor.Team], actor);
			end
		elseif actor.Team ~= Activity.TEAM_1 and actor.ClassName == "ACDropShip" then
			activity:AddObjectivePoint("INCOMING\nDROP SHIP", actor.Pos + Vector(0, -50), Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	if self.reinforcementsTimer:IsPastSimTimeLimit() then
		local team = math.random() < 0.5 and Activity.TEAM_3 or Activity.TEAM_4;

		if #activeUnits[team] < 5 then
			self.reinforcementsTimer:SetSimTimeLimitS(activity.constants.AmbientReinforcementsInterval + math.random(15));
			self.reinforcementsTimer:Reset();

			local count = math.random(math.ceil(activity.scaling.approach(self.difficulty / 2, 5)));
			local landingZone = self.landingZones[math.random(#self.landingZones)];
			local faction = activity.factions.getPlayerFaction(activity, self.teamParticipants[team]);
			local craftEntry = activity.registry.presets.Faction[faction].Craft;
			local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

			if craft then
				for i = 1, count do
					local actor = activity.spawning.makeUnit(activity, self.teamParticipants[team]);

					if actor then
						actor.Team = team;
						actor.AIMode = math.random() < 0.5 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
						craft:AddInventoryItem(actor);
					end
				end

				craft.Pos = Vector(landingZone.X, -10);
				craft.Team = team;
				craft.AIMode = Actor.AIMODE_DELIVER;
				MovableMan:AddActor(craft);
			end
		end
	end

	if self.teamParticipants[Activity.TEAM_2] and self.difficulty >= 2 and self.interventionTimer:IsPastSimTimeLimit() then
		self.interventionTimer:SetSimTimeLimitS(activity.constants.AmbientReinforcementsInterval + math.random(30));
		self.interventionTimer:Reset();

		local landingZone = self.landingZones[math.random(#self.landingZones)];
		local faction = activity.factions.getPlayerFaction(activity, self.teamParticipants[Activity.TEAM_2]);
		local craftEntry = activity.registry.presets.Faction[faction].Craft;
		local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

		if craft then
			for i = 1, 3 do
				local actor = activity.spawning.makeUnit(activity, self.teamParticipants[Activity.TEAM_2]);

				if actor then
					actor.Team = Activity.TEAM_2;

					if math.random(100) <= self.difficulty then
						local participant = self.teamParticipants[Activity.TEAM_2];
						local print = math.random() < 0.25 and activity.spawning.createBlackPrint(activity) or activity.spawning.createBluePrint(activity, participant);
						actor:AddInventoryItem(print);
					end

					craft:AddInventoryItem(actor);
				end
			end

			craft.Pos = Vector(landingZone.X, -10);
			craft.Team = Activity.TEAM_2;
			craft.AIMode = Actor.AIMODE_DELIVER;
			MovableMan:AddActor(craft);
		end
	end

	if self.hostilitiesTimer:IsPastSimTimeLimit() then
		local enemyTeams = {};

		for team in pairs(self.teamParticipants) do
			local enemyTeam = self.defaultHostilities[team];

			while enemyTeam >= Activity.TEAM_1 and (enemyTeam == team or totalUnits[enemyTeam] == 0) do
				enemyTeam = enemyTeam - 1;
			end

			enemyTeams[team] = enemyTeam;
		end

		for team, enemyTeam in pairs(enemyTeams) do
			local targets = sentryUnits[enemyTeam];

			if #activeUnits[enemyTeam] > 0 then
				targets = activeUnits[enemyTeam];
			elseif #miningUnits[enemyTeam] > 0 then
				targets = miningUnits[enemyTeam];
			end

			local faction = activity.factions.getPlayerFaction(activity, self.teamParticipants[team]);
			local isUnassignable = {};

			for _, presetName in ipairs(activity.registry.presets.Faction[faction].UnassignableUnits or {}) do
				isUnassignable[presetName] = true;
			end

			for _, actor in ipairs(activeUnits[team]) do
				if not isUnassignable[actor.PresetName] then
					local closestTarget;
					local closestDistance = 1750;

					for _, target in ipairs(targets) do
						local distance = SceneMan:ShortestDistance(actor.Pos, target.Pos, SceneMan.SceneWrapsX).Magnitude;

						if distance < closestDistance then
							closestTarget = target;
							closestDistance = distance;
						end
					end

					if closestTarget and closestDistance > 150 then
						actor.AIMode = Actor.AIMODE_GOTO;
						actor:ClearAIWaypoints();
						actor:AddAISceneWaypoint(closestTarget.Pos);
					end
				end
			end
		end
	end
end

return mission;
