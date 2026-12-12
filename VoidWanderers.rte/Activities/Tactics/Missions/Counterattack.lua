local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Kill enemy brain unit
--	Set used: 	Enemy, Assassinate
--	Events: 	Depending on mission difficulty AI might send dropships with up to 2 actors and
--	 			launch one counterattack when it will try to kill player actors with
--				half of it's actors. Initial spawn rate varies based on mission difficulty.
--				After commander's death units go nuts for a few moments
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("COUNTERATTACK CREATE");

	-- Mission difficulty settings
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

	-- Use generic enemy set
	self.cloneSpawn = Vector(0, 0);
	local x = tonumber(activity.SceneConfig["ClonesInputX"]);
	local y = tonumber(activity.SceneConfig["ClonesInputY"]);
	if x and y then
		self.cloneSpawn = Vector(x, y);
	end

	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	activity.missionHandler:DeployGenericMissionEnemies(
		set,
		"Enemy",
		self.missionContractor,
		activity.constants.CPUTeam,
		self.spawnRate
	);

	-- Spawn commander
	local cmndrpts = activity.missionPoints.getPointsArray(activity.Pts, "Assassinate", set, "Commander");
	local cpos = cmndrpts[math.random(#cmndrpts)];

	local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
	local brain = activity.spawning.makeRPGBrain(activity, faction, true, math.floor((diff + math.random()) * 10));

	if brain then
		brain.Team = Activity.TEAM_2;
		brain.Pos = cpos;
		brain.AIMode = Actor.AIMODE_SENTRY;
		MovableMan:AddActor(brain);
		if math.random(activity.constants.MaxDifficulty) <= self.difficulty then
			brain:AddInventoryItem(activity.spawning.createBluePrint(activity, faction));
		end
		self.brain = MOHandle(brain);
	end
	
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = activity.constants.CPUTeam;
		end
	end

	self.reinforcementsTriggered = true;
	self.reinforcementsLast = tonumber(activity.GS["Time"]);
	self.counterAttackTriggered = false;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;

		local brain = self.brain and self.brain:actor();

		-- Start checking for victory only when all units were spawned
		if brain then
			if not SceneMan:IsUnseen(brain.Pos.X, brain.Pos.Y, activity.constants.PlayerTeam) then
				activity:AddObjectivePoint("KILL", brain.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
			end
			if
				self.reinforcementsTriggered
				and self.reinforcements == 0
				and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
			then
				self.reinforcements = -1;
				if brain:HasObject("Blueprint") then
					brain:RemoveInventoryItem("Blueprint");
					print("The enemy has destroyed the evidence!");
				end
			end
		else
			for actor in MovableMan.Actors do
				if actor.Team == activity.constants.CPUTeam then
					-- Kill some of the actors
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
						-- The rest will scatter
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

		-- Trigger reinforcements
		for actor in MovableMan.Actors do
			if actor.Team == activity.constants.CPUTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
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

		self.missionStatus = "COMMANDER ALIVE";

		-- Send reinforcements if available
		if
			self.reinforcementsTriggered
			and self.cloneSpawn
			and self.reinforcements > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
		then
			if MovableMan:GetMOIDCount() < activity.constants.MOIDLimit then
				self.reinforcementsLast = tonumber(activity.GS["Time"]);

				local count = math.min(math.random(2), self.reinforcements);
				for i = 1, count do
					self.reinforcements = self.reinforcements - 1;
					local actor = activity.spawning.makeUnit(activity, self.missionContractor);
					
					if actor then
						actor.Team = activity.constants.CPUTeam;
						actor.Pos = self.cloneSpawn;
						actor.AIMode = Actor.AIMODE_BRAINHUNT;
						MovableMan:AddActor(actor);
					end
				end
			end
		end

		-- Trigger 'counterattack' and send every actor to attack player troops!
		if
			not self.counterAttackTriggered
			and self.counterAttackDelay > 0
			and tonumber(activity.GS["Time"]) >= self.missionStartTime + self.counterAttackDelay
		then
			self.counterAttackTriggered = true;

			local count = 0;

			for actor in MovableMan.Actors do
				if actor.Team == activity.constants.CPUTeam and not activity.units.isAnyBrain(actor) then
					activity.units.huntForActors(actor, activity.constants.PlayerTeam);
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
			if actor.Team == activity.constants.CPUTeam then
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
	end --]]--
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.brain = self.brain and self.brain.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.brain = self.brain and MOHandle(self.brain);
end

return mission;
