local mission = {};

-----------------------------------------------------------------------
--	Location script of abandoned vessels.
--	Points:		Firefight<n>: Team 1, Team 2, Waypoint 1, Waypoint 2.
--				Exploration<n>: Explore.
--	Events:		Two random participants fight from their Team points; every second unit
--				walks its group's waypoints. A group may have a brain. The group of a
--				participant with 500 reputation, the better of the two, is allied.
-----------------------------------------------------------------------
-- To-do: try to diminish the amount of allies this missino spawns cus god damn does it bloat the ship when you rescue them
function mission:create(activity)
	print("ABANDONED VESSEL FIREFIGHT CREATE");

	self.advanceMissions = false;

	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Firefight");
	
	self.difficulty = activity.missionBoard.normalizeDifficulty(activity, math.random(1, 3) + 3);

	local participant1 = math.random(tonumber(activity.GS["ActiveCPUs"]));
	local participant2 = math.random(tonumber(activity.GS["ActiveCPUs"]) - 1);
	
	if participant1 <= participant2 then
		participant2 = participant2 + 1;
	end

	self.groupFactions = {};
	self.groupFactions[1] = activity.factions.getPlayerFaction(activity, participant1);
	self.groupFactions[2] = activity.factions.getPlayerFaction(activity, participant2);

	activity.spawning.createAIUnitPresets(activity, participant1, activity.factions.getTechLevelFromDifficulty(activity, self.groupFactions[1], self.difficulty));
	activity.spawning.createAIUnitPresets(activity, participant2, activity.factions.getTechLevelFromDifficulty(activity, self.groupFactions[2], self.difficulty));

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

	self.groupBrains = {};

	for group = 1, 2 do
		local groupHasBrain = math.random() <= self.difficulty / activity.constants.MaxDifficulty / 2;
		local team = self.allyPlayer[group] and Activity.TEAM_1 or group;
		local unitCount = 0;

		local groupUnitSpawns = activity.missionPoints.getPointsArray(activity.Pts, "Firefight", set, "Team " .. group);
		groupUnitSpawns = activity.selection.randomSampleOfList(groupUnitSpawns, #groupUnitSpawns * self.difficulty / activity.constants.MaxDifficulty);

		local waypoints = activity.missionPoints.getPointsArray(activity.Pts, "Firefight", set, "Waypoint " .. group);

		for i = 1, #groupUnitSpawns do
			if not self.groupBrains[group] and groupHasBrain then
				local brain = activity.spawning.makeBrain(activity, self.groupFactions[group], true);
				brain.Team = team;
				brain.AIMode = Actor.AIMODE_SENTRY;
				brain.Pos = groupUnitSpawns[i];
				brain:SetStringValue("VW_Name", activity.units.generateRandomName());

				if self.allyPlayer[group] then
					activity.units.setAlly(brain, true);
				end

				MovableMan:AddActor(brain);
				self.groupBrains[group] = MOHandle(brain);
			else
				local actor = activity.spawning.makeUnitWithPreset(activity, self.groupParticipants[group], math.random(activity.constants.PresetTypes.HEAVY2));
				actor.Team = team;
				actor.Pos = groupUnitSpawns[i];
				unitCount = unitCount + 1;

				if unitCount % 2 == 0 and #waypoints > 0 then
					actor.AIMode = Actor.AIMODE_GOTO;

					for _, waypoint in ipairs(waypoints) do
						actor:AddAISceneWaypoint(waypoint);
					end
				else
					actor.AIMode = math.random() < 0.5 and Actor.AIMODE_SENTRY or Actor.AIMODE_PATROL;
				end

				if self.allyPlayer[group] then
					activity.units.setAlly(actor, true);
				end
				
				MovableMan:AddActor(actor);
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

	self.showObjectiveTime = -100;

	if self.allyPlayer[1] or self.allyPlayer[2] then
		self.showObjectiveTime = tonumber(activity.GS["Time"]) + 10;
	end

	activity.missionHandler:InitExplorationPoints();
end

function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();

	if tonumber(activity.GS["Time"]) < self.showObjectiveTime then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			FrameMan:ClearScreenText(player);
			FrameMan:SetScreenText("TRY TO SAVE AS MANY ALLIED UNITS AS POSSIBLE!", player, 0, 1000, true);
		end
	end
end

function mission:save(activity, saved)
	saved.groupBrains = {};

	for i, brain in pairs(self.groupBrains) do
		saved.groupBrains[i] = brain.tag;
	end

	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end

function mission:hydrate(activity)
	for i, tag in pairs(self.groupBrains) do
		self.groupBrains[i] = MOHandle(tag);
	end

	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
