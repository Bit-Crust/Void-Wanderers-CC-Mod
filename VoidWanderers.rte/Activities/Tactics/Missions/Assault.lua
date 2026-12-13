local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill every enemy AHuman and ACrab on the scene.
--	Points:		Enemy<n>: unit points, LZ.
--	Events:		Infantry mines scale with the target's hostility. Once any enemy is hurt,
--				0-4 dropships of 1-2 units land at Enemy LZs one per interval. From difficulty
--				2, a delay after the first is hurt every third enemy hunts the player.
-----------------------------------------------------------------------
function mission:create(activity)
	print("ASSAULT CREATE");
	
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
			actor.Team = Activity.TEAM_2;
		end
	end

	local target = self.missionTarget;
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	activity.missionHandler:DeployGenericMissionEnemies(set, "Enemy", target, Activity.TEAM_2, self.spawnRate);

	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Enemy", set, "LZ");

	local rate = math.min(-tonumber(activity.GS["Participant" .. target .. "Reputation"]) / (activity.constants.MaxDifficulty * activity.constants.ReputationPerDifficulty), 1) - 0.75;
	activity.missionHandler:DeployInfantryMines(Activity.TEAM_2, rate);
	
	self.craft = nil;
	self.craftCheckTime = tonumber(activity.GS["Time"]);

	self.reinforcementsTriggered = false;
	self.reinforcementsLast = 0;
	self.reinforcementsFirst = 0;
	self.counterAttackTriggered = false;
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;
		
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == Activity.TEAM_2 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				count = count + 1;

				if not self.reinforcementsTriggered and actor.Health > 0 and math.random(100) > actor.Health then
					self.reinforcementsTriggered = true;
					self.reinforcementsLast = tonumber(activity.GS["Time"]);
					self.reinforcementsFirst = tonumber(activity.GS["Time"]);
				end
			end
		end end

		self.missionStatus = "Enemies left: " .. tostring(count);

		if count == 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;

			self.statusShowStart = tonumber(activity.GS["Time"]);
			self.missionEndTime = tonumber(activity.GS["Time"]);
		end

		if self.reinforcementsTriggered and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval then
			if #self.landingZones > 0 and self.reinforcements > 0 then
				local count = math.random(2);
				local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
				local ship = activity.spawning.makeActor(activity, activity.registry.factions[faction].craft.class, activity.registry.factions[faction].craft.preset, activity.registry.factions[faction].craft.module);

				if ship then
					for i = 1, count do
						local actor = activity.spawning.makeUnit(activity, self.missionTarget);

						if actor then
							actor.Team = Activity.TEAM_2;
							actor.AIMode = math.random() < 0.5 and Actor.AIMODE_PATROL or Actor.AIMODE_BRAINHUNT;
							ship:AddInventoryItem(actor);
						end
					end

					if ship.Inventory() then
						ship.Team = Activity.TEAM_2;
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

		if
			self.reinforcementsTriggered
			and not self.counterAttackTriggered
			and self.counterAttackDelay > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsFirst + self.counterAttackDelay
		then
			self.counterAttackTriggered = true;
			local count = 0;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
					count = count + 1;

					if count % 3 == 0 then
						activity.units.huntForActors(actor, Activity.TEAM_1);
					end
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
	end
end

return mission;
