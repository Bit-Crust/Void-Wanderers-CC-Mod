local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Kill all enemy miners and shoot down all incoming dropships
--	Set used: 	Enemy
--	Events: 	After a while AI will send some dropships to replace dead miners
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("DROPSHIPS CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;
	
	if diff == 1 then
		self.spawnRate = 0.20;
		self.enemyDropShips = 2;
		self.interval = 26;
		self.enemyBudget = 1000;
		self.targetGold = 5000;
	elseif diff == 2 then
		self.spawnRate = 0.40;
		self.enemyDropShips = 3;
		self.interval = 26;
		self.enemyBudget = 1500;
		self.targetGold = 5500;
	elseif diff == 3 then
		self.spawnRate = 0.60;
		self.enemyDropShips = 4;
		self.interval = 26;
		self.enemyBudget = 2000;
		self.targetGold = 6000;
	elseif diff == 4 then
		self.spawnRate = 0.80;
		self.enemyDropShips = 5;
		self.interval = 24;
		self.enemyBudget = 2500;
		self.targetGold = 6500;
	elseif diff == 5 then
		self.spawnRate = 1;
		self.enemyDropShips = 5;
		self.interval = 24;
		self.enemyBudget = 3000;
		self.targetGold = 7000;
	elseif diff == 6 then
		self.spawnRate = 1;
		self.enemyDropShips = 6;
		self.interval = 22;
		self.enemyBudget = 3500;
		self.targetGold = 7500;
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = activity.constants.CPUTeam;
		end
	end

	self.reinforcementsLast = tonumber(activity.GS["Time"]);
	self.nextGoldWarning = self.enemyBudget + (self.targetGold - self.enemyBudget) * 0.20;
	self.lastFailWarning = 0;

	activity:SetTeamFunds(self.enemyBudget, activity.constants.CPUTeam);

	-- Use random sets
	local minerSet = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Mine");
	local enemySet = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	-- Get LZs
	self.minerLandingZones = activity.missionPoints.getPointsArray(activity.Pts, "Mine", minerSet, "MinerLZ");

	local count = nil;

	-- Get miner locations
	local miners = activity.missionPoints.getPointsArray(activity.Pts, "Mine", minerSet, "Miners");
	count = math.max(1, math.ceil(#miners * self.spawnRate * 2));
	miners = activity.selection.randomSampleOfList(miners, count);

	-- Get security locations
	local security = activity.missionPoints.getPointsArray(activity.Pts, "Mine", minerSet, "MinerSentries");
	count = math.max(1, math.ceil(#security * self.spawnRate));
	security = activity.selection.randomSampleOfList(security, count);

	-- Get sniper locations
	local snipers = activity.missionPoints.getPointsArray(activity.Pts, "Enemy", enemySet, "Sniper");
	count = math.max(1, math.ceil(#snipers * self.spawnRate / 2));
	snipers = activity.selection.randomSampleOfList(snipers, count);

	-- Spawn miners
	for i = 1, #miners do
		activity.missionHandler:SpawnViaTable{
			Preset = activity.constants.PresetTypes.ENGINEER,
			Team = activity.constants.CPUTeam,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_GOLDDIG,
			Pos = miners[i],
		};
	end

	-- Spawn security
	for i = 1, #security do
		activity.missionHandler:SpawnViaTable{
			Preset = math.random(activity.constants.PresetTypes.HEAVY2),
			Team = activity.constants.CPUTeam,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_SENTRY,
			Pos = security[i],
		};
	end
		
	-- Spawn snipers
	for i = 1, #snipers do
		activity.missionHandler:SpawnViaTable{
			Preset = activity.constants.PresetTypes.SNIPER,
			Team = activity.constants.CPUTeam,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_SENTRY,
			Pos = snipers[i],
		};
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local minerCount = 0;
		local shipCount = 0;
		local enemyFunds = activity:GetTeamFunds(activity.constants.CPUTeam);

		if enemyFunds > 0 then
			-- Show gold warnings from time to time
			if enemyFunds > self.nextGoldWarning then
				self.nextGoldWarning = self.nextGoldWarning + self.targetGold * 0.20;
				self.lastFailWarning = tonumber(activity.GS["Time"]) + 5;
			end

			-- Always show last warning
			if enemyFunds > self.targetGold * 0.95 then
				self.lastFailWarning = tonumber(activity.GS["Time"]) + 5;
			end

			if tonumber(activity.GS["Time"]) < self.lastFailWarning then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					FrameMan:ClearScreenText(player);
					local text = "STOP ENEMY MINING OPERATION\n"
							.. self.targetGold - math.ceil(enemyFunds)
							.. "oz OF GOLD LEFT TO MINE";
					FrameMan:SetScreenText(text, player, 0, 1000, true);
				end
			end

			-- Mission failed
			if enemyFunds >= self.targetGold then
				self.stage = activity.constants.MissionStages.FAILED;
				self.statusShowStart = tonumber(activity.GS["Time"]);
			end
		end

		for actor in MovableMan.Actors do
			if actor.Team == activity.constants.CPUTeam then
				if actor:HasObjectInGroup("Tools - Diggers") then
					minerCount = minerCount + 1;

					if actor.AIMode ~= Actor.AIMODE_GOLDDIG then
						actor.AIMode = Actor.AIMODE_GOLDDIG;
					end

					if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, activity.constants.PlayerTeam) then
						activity:AddObjectivePoint("KILL", actor.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
					end
				end

				if actor.ClassName == "ACDropShip" or actor.ClassName == "ACRocket" then
					if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, activity.constants.PlayerTeam) then
						activity:AddObjectivePoint("TAKE DOWN\nDROP SHIP", actor.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
					end

					shipCount = shipCount + 1;
				end
			end
		end

		if self.enemyDropShips > 0 then
			self.missionStatus = "DROP SHIPS: " .. self.enemyDropShips;
		else
			self.missionStatus = "MINERS REMAINING: " .. minerCount;
		end

		if (self.enemyDropShips == 0 or enemyFunds < 0) and minerCount + shipCount == 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;
			self.statusShowStart = tonumber(activity.GS["Time"]);
		end

		-- Send reinforcements if available
		if
			#self.minerLandingZones > 0
			and self.enemyDropShips > 0
			and minerCount < 3
			and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
		then
			self.reinforcementsLast = tonumber(activity.GS["Time"]);
			self.enemyDropShips = self.enemyDropShips - 1;

			local presets = {};
			presets[1] = activity.constants.PresetTypes.ENGINEER;
			presets[2] = math.random(activity.constants.PresetTypes.SHOTGUN);
			presets[3] = math.random(activity.constants.PresetTypes.HEAVY2);

			local modes = {};
			modes[1] = Actor.AIMODE_GOLDDIG;
			modes[2] = Actor.AIMODE_SENTRY;
			modes[3] = Actor.AIMODE_PATROL;

			local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
			local ship = activity.spawning.makeActor(activity, activity.registry.CraftClasses[f], activity.registry.CraftPresets[f], activity.registry.CraftModules[f]);

			if ship then
				local unitCount = enemyFunds
							> (self.enemyBudget + self.enemyBudget) * 0.5
						and 2
					or 1;

				for i = 1, unitCount do
					local pre = math.random(#presets);
					local actor = activity.spawning.makeUnitWithPreset(activity, self.missionTarget, presets[pre]);

					if actor then
						actor.Team = activity.constants.CPUTeam;
						actor.AIMode = modes[pre];
						ship:AddInventoryItem(actor);
					end
				end

				ship.Team = activity.constants.CPUTeam;
				ship.Pos = Vector(self.minerLandingZones[math.random(#self.minerLandingZones)].X, -10);
				ship.AIMode = Actor.AIMODE_DELIVER;
				activity:SetTeamFunds(enemyFunds - ship:GetTotalValue(0, 1), activity.constants.CPUTeam);
				MovableMan:AddActor(ship);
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
	elseif self.stage == activity.constants.MissionStages.FAILED then
		self.missionStatus = "MISSION FAILED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.DEFEAT);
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
