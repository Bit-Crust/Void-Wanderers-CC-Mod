local mission = {};

-----------------------------------------------------------------------
--	Location script of abandoned vessels.
--	Points:		Deployment<n>: Ambient Enemy.
--				Vessel<n>: Explore.
--	Events:		A mutiny: Ambient Enemy points are seeded with one random participant's units
--				split among all four teams, the team 1 share allied and employed by nobody.
--				Zero to four officers each hold a point with their own. The better the
--				players' reputation, the likelier an officer is on team 1 and the likelier
--				the leaderless rest are not. Officers against the players are all on team 2.
-----------------------------------------------------------------------
function mission:create(activity)
	print("STRAGGLERS CREATE");

	self.advanceMissions = false;

	local set = self.pointSets.Deployment;

	local enm = activity.missionPoints.getPointsArray(activity.Pts, "Deployment", set, "Ambient Enemy");
	local amount = math.ceil(activity.constants.AmbientEnemyRate * #enm);
	local enmpos = activity.selection.randomSampleOfList(enm, amount);

	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Deployment", set, "Enemy LZ");

	local participant = math.random(tonumber(activity.GS["ActiveCPUs"]));
	local standing = (tonumber(activity.GS["Participant" .. participant .. "Reputation"]) or 0) / -activity.constants.ReputationHuntThreshold;
	local officerSympathy = math.min(math.max(0.5 + standing * 0.45, 0.05), 0.95);
	local officerCount = math.random(0, 4);

	self.selectedFaction = activity.factions.getPlayerFaction(activity, participant);
	
	local difficulty = self.difficulty;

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

		if i <= officerCount then
			tm = math.random() < officerSympathy and Activity.TEAM_1 or Activity.TEAM_2;
		elseif math.random() < (1 - officerSympathy) * 2/7 then
			tm = Activity.TEAM_1;
		elseif math.random() < 3/7 then
			tm = Activity.TEAM_4;
		elseif math.random() < 5/7 then
			tm = Activity.TEAM_3;
		else
			tm = Activity.TEAM_2;
		end

		nw.Team = tm;
		nw.Ally = tm == Activity.TEAM_1;
		nw.Employer = 0;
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

		if i <= officerCount then
			nw.AIMode = Actor.AIMODE_SENTRY;
			nw.Name = activity.units.generateRandomName();
		end

		local actor = activity.missionHandler:SpawnViaTable(nw);

		if i <= officerCount then
			activity.experienceHandler:SetVeterancy(actor, 0, math.random(3));
		end

		if i <= officerCount or math.random() < activity.constants.AmbientEnemyDoubleSpawn then
			local pre = activity.constants.PresetTypes.HEAVY2;

			local nw = {};
			nw.Preset = pre;
			nw.Team = tm;
			nw.Ally = tm == Activity.TEAM_1;
			nw.Employer = 0;
			nw.Player = self.fakePlayer;
			nw.AIMode = Actor.AIMODE_SENTRY;
			nw.Pos = enmpos[i];

			activity.missionHandler:SpawnViaTable(nw);
		end
	end

	activity.missionHandler:WreckDoors(0.33);
	activity.missionHandler:InitExplorationPoints();
end

function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();
end

function mission:save(activity, saved)
	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end

function mission:hydrate(activity)
	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
