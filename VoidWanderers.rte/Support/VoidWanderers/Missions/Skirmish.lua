local mission = {};

-----------------------------------------------------------------------
--	Runs at a site deployed to without a contract.
--	Points:		Deployment<n>: Ambient Enemy, Enemy LZ.
--	Events:		Ambient Enemy points are seeded alternately for teams 3 and 4, each a random
--				participant. Periodically a dropship of either lands at an Enemy LZ while it
--				has fewer than 5 active units. From difficulty 2, periodically a dropship of
--				3 units of the angriest participant as team 2 lands, which may carry prints.
--				After 90 seconds each team's active units go after the nearest units of
--				another: 2 after 1, 3 after 4, 4 after 3, falling back to lower teams.
-----------------------------------------------------------------------
function mission:create(activity)
	print("SKIRMISH CREATE");

	self.defaultHostilities = { Activity.TEAM_1, Activity.TEAM_4, Activity.TEAM_3 };

	local pointSetIndex = self.pointSets.Deployment;
	local ambientEnemyLocations = activity.missionPoints.getPointsArray(activity.pts, "Deployment", pointSetIndex, "Ambient Enemy");
	self.enemyLandingZones = activity.missionPoints.getPointsArray(activity.pts, "Deployment", pointSetIndex, "Enemy LZ");
	local ambientEnemyQuantity = math.ceil(activity.constants.AmbientEnemyRate * #ambientEnemyLocations);
	local ambientEnemyPositions = activity.selection.randomSampleOfList(ambientEnemyLocations, ambientEnemyQuantity);

	local team1Player = 1;
		
	local activeCPUs = tonumber(activity.gameState["ActiveCPUs"]);
	local team2Player = activity.factions.getAngriestPlayer(activity);
	local team3Player = math.random(2, activeCPUs);
	local team4Player = math.random(2, activeCPUs - 1);
	
	if team4Player >= team3Player then
		team4Player = team4Player + 1;
	end

	self.teamParticipants = { team2Player, team3Player, team4Player };
	
	for i = Activity.TEAM_2, Activity.MAXTEAMCOUNT - 1 do
		local teamParticipant = self.teamParticipants[i];
		local faction = activity.factions.getPlayerFaction(activity, teamParticipant);
		local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, self.difficulty);
		activity.spawning.createAIUnitPresets(activity, teamParticipant, techLevel);
	end

	for i = 1, #ambientEnemyPositions do
		local preset = math.random(activity.constants.PresetTypes.ENGINEER);
		local team = (i % 2 == 0) and Activity.TEAM_3 or Activity.TEAM_4;
		local player = (i % 2 == 0) and team3Player or team4Player;
		local aimode = Actor.AIMODE_GOLDDIG;
		local pos = ambientEnemyPositions[i];

		if preset ~= activity.constants.PresetTypes.ENGINEER then
			aimode = math.random() < 0.7 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
		end

		activity.missionHandler:SpawnViaTable{ Preset=preset, Team=team, Player=player, AIMode=aimode, Pos=pos };

		if math.random() < activity.constants.AmbientEnemyDoubleSpawn then
			activity.missionHandler:SpawnViaTable{ Preset=activity.constants.PresetTypes.ENGINEER, Team=team, Player=player, AIMode=Actor.AIMODE_GOLDDIG, Pos=pos };
		end
	end

	for actor in MovableMan.Actors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.NOTEAM;

			if math.random() < 0.50 then
				for attachable in actor.Attachables do
					actor:RemoveAttachable(attachable, false, false);
				end
				
				actor.BodyHitSound = nil;
				actor.AlarmSound = nil;
				actor.PainSound = nil;
				actor.DeathSound = nil;
				actor.GibSound = nil;
				actor:GibThis();
			end
		end
	end

	self.dropShipCount = 0;
	self.missionNextDropShip = tonumber(activity.gameState["Time"]) + activity.constants.AmbientReinforcementsInterval;
	self.missionNextIntervention = tonumber(activity.gameState["Time"]) + activity.constants.AmbientReinforcementsInterval * 2.5;

	print("TEAM 1: " .. activity.factions.getPlayerFaction(activity, team1Player));
	print("TEAM 2: " .. activity.factions.getPlayerFaction(activity, team2Player));
	print("TEAM 3: " .. activity.factions.getPlayerFaction(activity, team3Player));
	print("TEAM 4: " .. activity.factions.getPlayerFaction(activity, team4Player));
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
		if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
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
		end
		
		if actor.Team ~= Activity.TEAM_1 and actor.ClassName == "ACDropShip" then
			activity:AddObjectivePoint(
				"INCOMING\nDROP SHIP",
				actor.Pos + Vector(0, -50),
				Activity.TEAM_1,
				GameActivity.ARROWDOWN
			);
		end
	end

	if tonumber(activity.gameState["Time"]) > self.missionNextDropShip
		and #self.enemyLandingZones > 0 
	then
		local team = math.random() < 0.5 and Activity.TEAM_3 or Activity.TEAM_4;

		if #activeUnits[team] < 5 then
			self.missionNextDropShip = tonumber(activity.gameState["Time"]) + activity.constants.AmbientReinforcementsInterval + math.random(15);
			self.dropShipCount = self.dropShipCount + 1;
			local count = math.random(math.ceil(math.max(1, math.min(activity.constants.MaxDifficulty, self.difficulty / 2))));
			local f = activity.factions.getPlayerFaction(activity, self.teamParticipants[team]);
			local ship = activity.spawning.makeActor(activity, activity.registry.presets.Faction[f].Craft.class, activity.registry.presets.Faction[f].Craft.preset, activity.registry.presets.Faction[f].Craft.module);

			if ship then
				for i = 1, count do
					local actor = activity.spawning.makeUnit(activity, self.teamParticipants[team]);

					if actor then
						actor.Team = team;
						actor.AIMode = math.random() < 0.5 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
						ship:AddInventoryItem(actor);
					end
				end

				ship.Team = team;
				ship.Pos = Vector(self.enemyLandingZones[math.random(#self.enemyLandingZones)].X, -10);
				ship.AIMode = Actor.AIMODE_DELIVER;
				MovableMan:AddActor(ship);
			end
		end
	end

	if
		self.difficulty >= 2
		and self.teamParticipants[Activity.TEAM_2] ~= nil
		and tonumber(activity.gameState["Time"]) > self.missionNextIntervention
		and #self.enemyLandingZones > 0
	then
		self.missionNextIntervention = tonumber(activity.gameState["Time"]) + activity.constants.AmbientReinforcementsInterval + math.random(30);
		local team = Activity.TEAM_2;
		local count = 3;
		local f = activity.factions.getPlayerFaction(activity, self.teamParticipants[team]);
		local ship = activity.spawning.makeActor(activity, activity.registry.presets.Faction[f].Craft.class, activity.registry.presets.Faction[f].Craft.preset, activity.registry.presets.Faction[f].Craft.module);

		if ship then
			for i = 1, count do
				local actor = activity.spawning.makeUnit(activity, self.teamParticipants[team]);

				if actor then
					actor.Team = team;
					
					if math.random(100) <= self.difficulty then
						actor:AddInventoryItem(
							CreateHeldDevice((math.random() < 0.25 and "Black" or "Blue") .. "print", "VoidWanderers.rte")
						);
					end

					ship:AddInventoryItem(actor);
				end
			end

			ship.Team = team;
			ship.Pos = Vector(self.enemyLandingZones[math.random(#self.enemyLandingZones)].X, -10);
			ship.AIMode = Actor.AIMODE_DELIVER;
			MovableMan:AddActor(ship);
		end
	end

	if tonumber(activity.gameState["Time"]) > self.missionStartTime + 90 then
		local targets = {};

		for team = Activity.TEAM_2, Activity.MAXTEAMCOUNT - 1 do
			targets[team] = self.defaultHostilities[team];

			while targets[team] >= Activity.TEAM_1 and (team == targets[team] or totalUnits[targets[team]] <= 0) do 
				targets[team] = targets[team] - 1;
			end
		end

		for team = Activity.NOTEAM, Activity.MAXTEAMCOUNT - 1 do
			if team > Activity.TEAM_1 and #activeUnits[team] > 0 and totalUnits[targets[team]] > 0 then
				local targetGroup = (#activeUnits[targets[team]] > 0 and activeUnits[targets[team]]
					or (#miningUnits[targets[team]] > 0 and miningUnits[targets[team]] or sentryUnits[targets[team]]));

				for _, actor in ipairs(activeUnits[team]) do
					local assignable = true;
					local unassignables = activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, self.teamParticipants[team])].UnassignableUnits;

					if unassignables then
						for i = 1, #unassignables do
							if actor.PresetName == unassignables[i] then
								assignable = false;
							end
						end
					end

					if assignable then
						local distance = 1750;
						local target;

						for i = 1, #targetGroup do
							local d = SceneMan:ShortestDistance(actor.Pos, targetGroup[i].Pos, true).Magnitude;
							if d < distance then
								distance = d;
								target = targetGroup[i];
							end
						end

						if distance > 150 and target ~= nil then
							actor.AIMode = Actor.AIMODE_GOTO;
							actor:ClearAIWaypoints();
							actor:AddAISceneWaypoint(target.Pos);
						end
					end
				end
			end
		end
	end
end

return mission;
