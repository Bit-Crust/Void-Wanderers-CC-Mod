local mission = {};

-----------------------------------------------------------------------
-----------------------------------------------------------------------

-----------------------------------------------------------------------
function mission:create(activity)
	print("ABANDONED VESSEL FACTION CREATE");

	self.advanceMissions = false;

	-- Spawn random wandering enemies
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Deploy");

	local enm = activity.missionPoints.getPointsArray(activity.Pts, "Deploy", set, "AmbientEnemy");
	local amount = math.ceil(activity.constants.AmbientEnemyRate * #enm);
	local enmpos = activity.selection.randomSampleOfList(enm, amount);

	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Deploy", set, "EnemyLZ");

	self.selectedFaction = activity.factions.getPlayerFaction(activity, math.random(tonumber(activity.GS["ActiveCPUs"])));
	
	local difficulty = self.difficulty;

	-- Create fake player for this random faction
	self.fakePlayer = activity.constants.MaxCPUPlayers + 1;
	activity.GS["Participant" .. self.fakePlayer .. "Faction"] = self.selectedFaction;
	activity.spawning.createAIUnitPresets(activity,
		self.fakePlayer,
		activity.factions.getTechLevelFromDifficulty(activity, activity.factions.getPlayerFaction(activity, self.fakePlayer), difficulty)
	);

	for i = 1, #enmpos do
		local plr, tm;

		local pre = math.random(activity.constants.PresetTypes.ENGINEER);
		local nw = {};
		nw.Preset = pre;

		if math.random() < 1/7 then
			tm = Activity.TEAM_1;
			nw.Ally = 1;
		elseif math.random() < 3/7 then
			tm = Activity.TEAM_4;
		elseif math.random() < 5/7 then
			tm = Activity.TEAM_3;
		else
			tm = Activity.TEAM_2;
		end

		nw.Team = tm;
		nw.Player = self.fakePlayer;
		local rand = math.random();
		if tm == Activity.TEAM_2 and rand < 0.5 then
			if rand < 0.1 then
				nw.AIMode = Actor.AIMODE_BRAINHUNT;
			else
				nw.AIMode = Actor.AIMODE_PATROL;
			end
		else
			nw.AIMode = Actor.AIMODE_SENTRY;
		end
		nw.Pos = enmpos[i];

		activity.missionHandler:SpawnViaTable(nw);
		
		-- Spawn another engineer
		if math.random() < activity.constants.AmbientEnemyDoubleSpawn then
			local pre = activity.constants.PresetTypes.HEAVY2;

			local nw = {};
			nw.Preset = pre;
			nw.Team = tm;
			nw.Ally = tm == Activity.TEAM_1;
			nw.Player = self.fakePlayer;
			nw.AIMode = Actor.AIMODE_SENTRY;
			nw.Pos = enmpos[i];

			activity.missionHandler:SpawnViaTable(nw);
		end
	end

	for actor in MovableMan.Actors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.NOTEAM;

			if math.random() < 0.33 then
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

	activity.missionHandler:InitExplorationPoints();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
