local mission = {};

-----------------------------------------------------------------------
--	Location script of hostile vessels; the enemy is the location's inhabitants.
--	Objective:	Kill the vessel's commanders, an RPG brain for each player on the
--				Commander points in order, all weaker than the first.
--	Points:		Garrison<n>: Commander, unit points.
--				Systems<n>: Clones Input for reinforcements, else there are none.
--	Events:		From the start 3-16 brainhunting units arrive 1-2 at a time at Clones Input.
--				After 10-30 seconds every enemy but the commanders hunts the player. The
--				first commander may carry a blueprint, destroyed once reinforcements are spent.
--				On the last one's death enemies die, gib or go berserk. Rewards reputation only.
-----------------------------------------------------------------------
function mission:create(activity)
	print("COUNTERATTACK CREATE");

	self.advanceMissions = false;
	self.missionContractor = activity.GS["LocationInhabitants"];
	local diff = self.difficulty;
	
	if diff == 1 then
		self.spawnRate = 0.60;
		self.reinforcements = 3;
		self.interval = 20;
		self.counterAttackDelay = 30;
	elseif diff == 2 then
		self.spawnRate = 0.60;
		self.reinforcements = 5;
		self.interval = 20;
		self.counterAttackDelay = 25;
	elseif diff == 3 then
		self.spawnRate = 0.70;
		self.reinforcements = 7;
		self.interval = 20;
		self.counterAttackDelay = 20;
	elseif diff == 4 then
		self.spawnRate = 0.80;
		self.reinforcements = 10;
		self.interval = 20;
		self.counterAttackDelay = 16;
	elseif diff == 5 then
		self.spawnRate = 0.90;
		self.reinforcements = 13;
		self.interval = 20;
		self.counterAttackDelay = 12;
	elseif diff == 6 then
		self.spawnRate = 1;
		self.reinforcements = 16;
		self.interval = 20;
		self.counterAttackDelay = 10;
	end

	self.cloneSpawn = activity.sceneAreas.centers(activity.sceneData, "Systems 1 Clones Input")[1];

	local set = self.pointSets.Garrison;

	activity.missionHandler:DeployGenericMissionEnemies(
		set,
		"Garrison",
		self.missionContractor,
		Activity.TEAM_2,
		self.spawnRate
	);

	local cmndrpts = activity.missionPoints.getPointsArray(activity.Pts, "Garrison", set, "Commander");
	self.commanders = activity.missionHandler:SpawnCommanders(self.missionContractor, cmndrpts, math.floor((diff + math.random()) * 10), Actor.AIMODE_SENTRY);

	if #self.commanders > 0 and math.random(activity.constants.MaxDifficulty) <= self.difficulty then
		self.commanders[1]():AddInventoryItem(activity.spawning.createBluePrint(activity, self.missionContractor));
	end
	
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end

	self.reinforcementsTriggered = true;
	self.reinforcementsLast = tonumber(activity.GS["Time"]);
	self.counterAttackTriggered = false;
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;

		activity.missionHandler:RemoveDeadCommanders(self.commanders);

		if #self.commanders > 0 then
			for _, handle in ipairs(self.commanders) do
				local commander = handle:actor();

				if commander and not SceneMan:IsUnseen(commander.Pos.X, commander.Pos.Y, Activity.TEAM_1) then
					activity:AddObjectivePoint("KILL", commander.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
				end
			end

			if
				self.reinforcementsTriggered
				and self.reinforcements == 0
				and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
			then
				self.reinforcements = -1;
				local commander = self.commanders[1]:actor();

				if commander and commander:HasObject("Blueprint") then
					commander:RemoveInventoryItem("Blueprint");
					print("The enemy has destroyed the evidence!");
				end
			end
		else
			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 then
					if math.random() * actor.MaxHealth * 1.5 > actor.Health then
						if math.random() < 0.5 then
							if math.random() < 0.5 and IsAHuman(actor) and ToAHuman(actor).Head then
								ToAHuman(actor).Head:GibThis();
							else
								actor:GibThis();
							end
						else
							actor.Health = 0;
						end
					else
						activity.units.huntForActors(actor, Activity.NOTEAM);
					end
				end
			end

			self.reputationReward = activity.missionBoard.calculateReward(activity,
				activity.constants.ReputationPerDifficulty * 0.5,
				self.difficulty
			) * (0.9 + 0.2 * math.random());

			self.goldReward = 0;
			activity.missionHandler:GiveMissionRewards(true);
			self.stage = activity.constants.MissionStages.COMPLETED;

			self.statusShowStart = tonumber(activity.GS["Time"]);
			self.missionEndTime = tonumber(activity.GS["Time"]);
		end

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				if
					not self.reinforcementsTriggered
					and (
						self.counterAttackTriggered
						or (
							actor.Status == Actor.STABLE
							and actor.WoundCount > 0
							and actor.Health > 0
							and math.random(100) > actor.Health
						)
					)
				then
					self.reinforcementsTriggered = true;
					print("The enemy has been alerted!");
					activity.soundHandler:MakeAlertSound(1);

					self.reinforcementsLast = tonumber(activity.GS["Time"]);
				end
			end
		end

		self.missionStatus = #self.commanders > 1 and "COMMANDERS ALIVE: " .. #self.commanders or "COMMANDER ALIVE";

		if
			self.reinforcementsTriggered
			and self.cloneSpawn
			and self.reinforcements > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
		then
			self.reinforcementsLast = tonumber(activity.GS["Time"]);

			local count = math.min(math.random(2), self.reinforcements);
			for i = 1, count do
				self.reinforcements = self.reinforcements - 1;
				local actor = activity.spawning.makeUnit(activity, self.missionContractor);
				
				if actor then
					actor.Team = Activity.TEAM_2;
					actor.Pos = self.cloneSpawn;
					actor.AIMode = Actor.AIMODE_BRAINHUNT;
					MovableMan:AddActor(actor);
				end
			end
		end

		if
			not self.counterAttackTriggered
			and self.counterAttackDelay > 0
			and tonumber(activity.GS["Time"]) >= self.missionStartTime + self.counterAttackDelay
		then
			self.counterAttackTriggered = true;

			local count = 0;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and not activity.units.isAnyBrain(actor) then
					activity.units.huntForActors(actor, Activity.TEAM_1);
				end
			end
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		self.missionStatus = "MISSION COMPLETED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.VICTORY);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player);
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true);
			end
		end

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 then
				if actor.AIMode == Actor.AIMODE_SENTRY then
					actor.AIMode = Actor.AIMODE_PATROL;
				end

				actor.Health = actor.Health - 0.1;

				local cont = actor:GetController();

				if cont then
					cont:SetState(Controller.WEAPON_FIRE, not cont:IsState(Controller.WEAPON_FIRE));
				end
			end
		end
	end
end

function mission:save(activity, saved)
	saved.commanders = {};

	for i, commander in ipairs(self.commanders) do
		saved.commanders[i] = commander.tag;
	end
end

function mission:hydrate(activity)
	for i, tag in ipairs(self.commanders) do
		self.commanders[i] = MOHandle(tag);
	end
end

return mission;
