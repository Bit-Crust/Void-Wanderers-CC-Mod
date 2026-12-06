local mission = {};

-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- To-do: try to diminish the amount of allies this missino spawns cus god damn does it bloat the ship when you rescue them
-----------------------------------------------------------------------
function mission:create(activity)
	print("ABANDONED VESSEL FIREFIGHT CREATE");

	self.advanceMissions = false;

	local set = CF.GetRandomMissionPointsSet(activity.Pts, "Firefight");
	
	self.difficulty = CF.NormalizeDifficulty(math.random(1, 3) + 3);

	local participant1 = math.random(tonumber(activity.GS["ActiveCPUs"]));
	local participant2 = math.random(tonumber(activity.GS["ActiveCPUs"]) - 1);
	
	if participant1 <= participant2 then
		participant2 = participant2 + 1;
	end

	self.groupFactions = {};
	self.groupFactions[1] = CF.GetPlayerFaction(activity.GS, participant1);
	self.groupFactions[2] = CF.GetPlayerFaction(activity.GS, participant2);

	CF.CreateAIUnitPresets(activity.GS, participant1, CF.GetTechLevelFromDifficulty(self.groupFactions[1], self.difficulty));
	CF.CreateAIUnitPresets(activity.GS, participant2, CF.GetTechLevelFromDifficulty(self.groupFactions[2], self.difficulty));

	self.groupParticipants = {};
	self.groupParticipants[1] = participant1;
	self.groupParticipants[2] = participant2;
	
	self.allyPlayer = {};
	self.allyPlayer[1] = false;
	self.allyPlayer[2] = false;

	local p1Rep = tonumber(activity.GS["Participant" .. participant1 .. "Reputation"]);
	local p2Rep = tonumber(activity.GS["Participant" .. participant2 .. "Reputation"]);

	if p1Rep >=	 p2Rep then
		if p1Rep >= 500 then
			self.allyPlayer[1] = true;
		end
	elseif p2Rep >= 500 then
		self.allyPlayer[2] = true;
	end

	self.groupUnitSpawns = {};
	self.groupWaypoints = {};
	self.groupTeams = {};
	self.groupBrains = {};
	self.groupUnits = {};

	for group = 1, 2 do
		local groupHasBrain = math.random() <= self.difficulty / CF.MaxDifficulty / 2;
		self.groupUnits[group] = {};
		self.groupTeams[group] = self.allyPlayer[group] and CF.PlayerTeam or group;

		local groupUnitSpawns = CF.GetPointsArray(activity.Pts, "Firefight", set, "Team " .. group);
		self.groupUnitSpawns[group] = groupUnitSpawns;
		groupUnitSpawns = CF.RandomSampleOfList(groupUnitSpawns, #groupUnitSpawns * self.difficulty / CF.MaxDifficulty);

		self.groupWaypoints[group] = CF.GetPointsArray(activity.Pts, "Firefight", set, "Waypoint " .. group);

		for i = 1, #groupUnitSpawns do
			local participant = self.groupParticipants[group];
			local team = self.groupTeams[group];

			if not self.groupBrains[group] and groupHasBrain then
				local brain = CF.MakeBrain(self.groupFactions[group], true);
				brain.Team = team;
				brain.AIMode = Actor.AIMODE_SENTRY;
				brain.Pos = groupUnitSpawns[i];
				brain:SetStringValue("VW_Name", CF.GenerateRandomName());

				if self.allyPlayer[group] then
					CF.SetAlly(brain, true);
				end

				MovableMan:AddActor(brain);
				self.groupBrains[group] = MOHandle(brain);
			else
				local actor = CF.MakeUnitWithPreset(activity.GS, self.groupParticipants[group], math.random(CF.PresetTypes.HEAVY2));
				actor.Team = team;
				actor.AIMode = math.random() < 0.5 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
				actor.Pos = groupUnitSpawns[i];

				if self.allyPlayer[group] then
					CF.SetAlly(actor, true);
				end
				
				MovableMan:AddActor(actor);
				table.insert(self.groupUnits[group], MOHandle(actor));
			end
		end
	end

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.NOTEAM;

			if math.random() < 0.25 then
				for attachable in actor.Attachables do
					actor:RemoveAttachable(attachable, false, false);
				end
				
				actor.BodyHitSound = nil;
				actor.AlarmSound = nil;
				actor.PainSound = nil;
				actor.DeathSound = nil;
				actor.GibSound = nil;
				-- Ensures no EXP is mistakenly given
				MovableMan:AddParticle(MovableMan:RemoveActor(actor));
				actor:GibThis();
			end
		end
	end end

	self.firefightEnded = false;
	self.showObjectiveTime = -100;

	if self.allyPlayer[1] or self.allyPlayer[2] then
		self.showObjectiveTime = tonumber(activity.GS["Time"]) + 10;
	end

	activity.missionHandler:InitExplorationPoints();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();
	local groupTeams = self.groupTeams;

	for group = 1, 2 do
		local units = self.groupUnits[group];
		local team = groupTeams[group];
		local waypoints = self.groupWaypoints[group];

		local actors = {};

		for i = #units, 1, -1 do
			local actor = units[i]:actor();

			if actor then
				table.insert(actors, 1, actor);
			else
				table.remove(units, i);
			end
		end

		for i, actor in ipairs(actors) do
			if actor.Team == team and (team ~= Activity.TEAM_1 or CF.IsAlly(actor)) then
				if waypoints and i % 2 == 0 then
					actor.AIMode = Actor.AIMODE_GOTO;
					actor:ClearAIWaypoints();

					for i = 1, #waypoints do
						actor:AddAISceneWaypoint(waypoints[i]);
					end
				else
					--CF.HuntForActors(actor, groupTeams[#groupTeams + 1 - group]);
				end
			end
		end
	end

	--[[
	for t = 1, 2 do
		local l = #self.groupWaypoints[t];

		for j = 1, l do
			CF.DrawString(tostring(t), self.groupWaypoints[t][j], 100, 100);
		end
	end
	--]]

	if tonumber(activity.GS["Time"]) < self.showObjectiveTime then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			FrameMan:ClearScreenText(player);
			FrameMan:SetScreenText("TRY TO SAVE AS MANY ALLIED UNITS AS POSSIBLE!", player, 0, 1000, true);
		end
	end

	-- Count units and switch modes accordingly
	if false and not self.firefightEnded then
		local count = {};

		for t = 1, 2 do
			count[t] = 0;
		end

		for actor in MovableMan.Actors do
			for t = 1, 2 do
				if actor.Team == self.groupTeams[t] and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
					count[t] = count[t] + 1;
				end
			end
		end

		-- Check if we need to stop firefight due to one team termination
		for t = 1, 2 do
			if count[t] == 0 then
				self.firefightEnded = true;
				
				for actor in MovableMan.Actors do
					if CF.IsAlly(actor) then
						actor.AIMode = math.random() < 0.5 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
					elseif actor.Team ~= CF.PlayerTeam then
						actor.AIMode = math.random() < 0.5 and Actor.AIMODE_BRAINHUNT or Actor.AIMODE_PATROL;
					end
				end

				break;
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.groupBrains = {};

	for i, brain in pairs(self.groupBrains) do
		saved.groupBrains[i] = brain.tag;
	end

	saved.groupUnits = {};

	for group, units in pairs(self.groupUnits) do
		saved.groupUnits[group] = {};

		for i, unit in ipairs(units) do
			saved.groupUnits[group][i] = unit.tag;
		end
	end

	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	for i, tag in pairs(self.groupBrains) do
		self.groupBrains[i] = MOHandle(tag);
	end

	for _, units in pairs(self.groupUnits) do
		for i, tag in ipairs(units) do
			units[i] = MOHandle(tag);
		end
	end

	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
