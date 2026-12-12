local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Kill all CF.CPUTeam enemies inside the Enemy::Base box set
--	Set used: 	Enemy
--	Events: 	Depending on mission difficulty AI might send dropships with up to 2 actors and
--	 			launch one counterattack when it will try to kill player actors with
--				1/3 of it's actors. Initial spawn rate varies based on mission difficulty
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("ASSAULT CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;

	if diff == 1 then
		self.spawnRate = 0.20;
		self.reinforcements = 0; 
		self.interval = 45;
		self.counterAttackDelay = 0;
	elseif diff == 2 then
		self.spawnRate = 0.35;
		self.reinforcements = 0;
		self.interval = 45;
		self.counterAttackDelay = 300;
	elseif diff == 3 then
		self.spawnRate = 0.50;
		self.reinforcements = 1;
		self.interval = 45;
		self.counterAttackDelay = 260;
	elseif diff == 4 then
		self.spawnRate = 0.65;
		self.reinforcements = 2;
		self.interval = 45;
		self.counterAttackDelay = 190;
	elseif diff == 5 then
		self.spawnRate = 0.80;
		self.reinforcements = 3;
		self.interval = 40;
		self.counterAttackDelay = 130;
	elseif diff == 6 then
		self.spawnRate = 0.90;
		self.reinforcements = 4;
		self.interval = 35;
		self.counterAttackDelay = 90;
	end
	
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = activity.constants.CPUTeam;
		end
	end

	-- Use generic enemy set
	local target = self.missionTarget;
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	-- Get enemies placed
	activity.missionHandler:DeployGenericMissionEnemies(set, "Enemy", target, activity.constants.CPUTeam, self.spawnRate);

	-- Get LZs
	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Enemy", set, "LZ");

	-- Get base
	self.baseSet = set;
	self.missionBase = activity.missionHandler:ObtainBaseBoxes("Enemy", self.baseSet);

	-- Deploy mines
	local rate = math.min(-tonumber(activity.GS["Participant" .. target .. "Reputation"]) / (activity.constants.MaxDifficulty * activity.constants.ReputationPerDifficulty), 1) - 0.75;
	activity.missionHandler:DeployInfantryMines(activity.constants.CPUTeam, rate);
	
	self.craft = nil;
	self.craftCheckTime = tonumber(activity.GS["Time"]);

	self.reinforcementsTriggered = false;
	self.reinforcementsLast = 0;
	self.reinforcementsFirst = 0;
	self.counterAttackTriggered = false;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;
		
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == activity.constants.CPUTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				local inside = false;
				count = count + 1;

				for i = 1, #self.missionBase do
					if self.missionBase[i]:IsWithinBox(actor.Pos) then
						inside = true;
						break;
					end
				end

				if not self.reinforcementsTriggered then
					if actor.Health > 0 and math.random(100) > actor.Health then
						self.reinforcementsTriggered = true;
						self.reinforcementsLast = tonumber(activity.GS["Time"]);
						self.reinforcementsFirst = tonumber(activity.GS["Time"]);
					end
				elseif self.counterAttackTriggered then
					if count % 3 == 0 then
						activity.units.huntForActors(actor, activity.constants.PlayerTeam);
					end
				end
			end
		end end

		self.missionStatus = "Enemies left: " .. tostring(count);

		-- Start checking for victory only when all units were spawned
		if count == 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;

			-- Remember when we started showing misison status message
			self.statusShowStart = tonumber(activity.GS["Time"]);
			self.missionEndTime = tonumber(activity.GS["Time"]);
		end

		-- Send reinforcements if available
		if self.reinforcementsTriggered and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval then
			if #self.landingZones > 0 and self.reinforcements > 0 then
				local count = math.random(2);
				local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
				local ship = activity.spawning.makeActor(activity, activity.registry.CraftClasses[faction], activity.registry.CraftPresets[faction], activity.registry.CraftModules[faction]);

				if ship then
					for i = 1, count do
						local actor = activity.spawning.makeUnit(activity, self.missionTarget);

						if actor then
							actor.Team = activity.constants.CPUTeam;
							actor.AIMode = math.random() < 0.5 and Actor.AIMODE_PATROL or Actor.AIMODE_BRAINHUNT;
							ship:AddInventoryItem(actor);
						end
					end

					if ship.Inventory() then
						ship.Team = activity.constants.CPUTeam;
						ship.Pos = Vector(self.landingZones[math.random(#self.landingZones)].X, -20);
						ship.Vel = Vector(0, 3);
						ship.AIMode = Actor.AIMODE_DELIVER;
						MovableMan:AddActor(ship);

						if self.reinforcementsLast == self.reinforcementsFirst then
							activity.soundHandler:StartMusic(activity.constants.MusicTypes.MISSION_INTENSE);
						end

						self.reinforcements = self.reinforcements - 1;
					end
				end
			end

			self.reinforcementsLast = tonumber(activity.GS["Time"]);
		end

		-- Trigger 'counterattack', send every third actor to attack player troops
		if
			self.reinforcementsTriggered
			and not self.counterAttackTriggered
			and self.counterAttackDelay > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsFirst + self.counterAttackDelay
		then
			self.reinforcementsTriggered = true;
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
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.missionBase = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.missionBase = activity.missionHandler:ObtainBaseBoxes("Enemy", self.baseSet);
end

return mission;
