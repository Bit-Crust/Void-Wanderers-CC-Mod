local mission = {};

-----------------------------------------------------------------------
--	Objective:	Have 2-5 allied diggers alive once 120-240 seconds have passed since the
--				start. Fails if allied dropships run out short of that.
--	Points:		Mine<m>: Miners for the first allied engineers, MinerLZ.
--	Events:		While short of diggers, up to 5-6 allied dropships of 1-2 diggers land at
--				MinerLZs. Dropships of the target's units land at MinerLZs without end,
--				worthless after completion. Every enemy hunts the player.
-----------------------------------------------------------------------
function mission:create(activity)
	print("MINE CREATE");

	local diff = self.difficulty;

	if diff == 1 then
		self.allyReinforcementsCount = 6;
		self.enemyDropshipUnitCount = 2;
		self.enemyDropShips = 1;
		self.interval = 35;
		self.initialMiners = 1;
		self.minersNeeded = 2;
		self.timeToHold = 120;
	elseif diff == 2 then
		self.allyReinforcementsCount = 6;
		self.enemyDropshipUnitCount = 2;
		self.enemyDropShips = 1;
		self.interval = 33;
		self.initialMiners = 1;
		self.minersNeeded = 3;
		self.timeToHold = 140;
	elseif diff == 3 then
		self.allyReinforcementsCount = 6;
		self.enemyDropshipUnitCount = 2;
		self.enemyDropShips = 1;
		self.interval = 31;
		self.initialMiners = 1;
		self.minersNeeded = 3;
		self.timeToHold = 160;
	elseif diff == 4 then
		self.allyReinforcementsCount = 6;
		self.enemyDropshipUnitCount = 2;
		self.enemyDropShips = 2;
		self.interval = 29;
		self.initialMiners = 2;
		self.minersNeeded = 4;
		self.timeToHold = 180;
	elseif diff == 5 then
		self.allyReinforcementsCount = 5;
		self.enemyDropshipUnitCount = 3;
		self.enemyDropShips = 2;
		self.interval = 27;
		self.initialMiners = 2;
		self.minersNeeded = 4;
		self.timeToHold = 210;
	elseif diff == 6 then
		self.allyReinforcementsCount = 5;
		self.enemyDropshipUnitCount = 3;
		self.enemyDropShips = 2;
		self.interval = 25;
		self.initialMiners = 3;
		self.minersNeeded = 5;
		self.timeToHold = 240;
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_1;
		end
	end

	self.allySpawnInterval = math.ceil(self.interval * 0.5);
	self.reinforcementsLast = tonumber(activity.GS["Time"]) + self.interval;
	self.backupLast = tonumber(activity.GS["Time"]) - 1;

	local minerSet = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Mine");

	local miners = activity.missionPoints.getPointsArray(activity.Pts, "Mine", minerSet, "Miners");
	if #miners == 0 then
		miners = { SceneMan:MovePointToGround(Vector(math.random(SceneMan.SceneWidth), 0), 0, 5) };
	end
	miners = activity.selection.randomSampleOfList(miners, self.initialMiners);

	self.minerLandingZones = activity.missionPoints.getPointsArray(activity.Pts, "Mine", minerSet, "MinerLZ");
	if #self.minerLandingZones == 0 then
		self.minerLandingZones = miners;
	end

	for i = 1, #miners do
		local nw = {};
		nw["Preset"] = activity.constants.PresetTypes.ENGINEER;
		nw["Team"] = Activity.TEAM_1;
		nw["Player"] = self.missionContractor;
		nw["AIMode"] = Actor.AIMODE_GOLDDIG;
		nw["Pos"] = miners[i];
		nw["Ally"] = 1; -- Allies don't need comm-points to operate and don't get transfered to ship
		
		activity.missionHandler:SpawnViaTable(nw);
	end

	self.enoughMiners = false;
	self.dropshipWarningStart = 0;

	activity:SetTeamFunds(0, Activity.TEAM_2);
end

function mission:update(activity)
	local friends = 0;
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local enemies = 0;

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_1 then
				if actor:HasObjectInGroup("Tools - Diggers") and activity.units.isAlly(actor) then
					friends = friends + 1;

					activity:AddObjectivePoint("PROTECT", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);

					if not IsACraft(actor) then
						actor.AIMode = Actor.AIMODE_GOLDDIG;
					end
				end
			elseif actor.Team == Activity.TEAM_2 then
				enemies = enemies + 1;
				if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
					activity.units.huntForActors(actor, Activity.TEAM_1);
				end
			end
		end

		self.missionStatus = "MINERS: " .. friends .. "/" .. self.minersNeeded;

		if
			tonumber(activity.GS["Time"]) % 2 == 0
			and self.allyReinforcementsCount > 0
			and friends < self.minersNeeded
			and tonumber(activity.GS["Time"]) < self.backupLast + self.allySpawnInterval
		then
			self.missionStatus = "MINERS ARRIVE IN T-"
				.. self.backupLast + self.allySpawnInterval - tonumber(activity.GS["Time"]);
		end

		if friends >= self.minersNeeded then
			if self.enoughMiners == false then
				self.enoughMiners = true;
			end

			self.missionStatus = "HOLD FOR "
				.. self.missionStartTime + self.timeToHold - tonumber(activity.GS["Time"])
				.. " TICKS";
		else
			self.enoughMiners = false;
		end

		if
			self.enoughMiners
			and tonumber(activity.GS["Time"]) >= self.missionStartTime + self.timeToHold
		then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;
			self.statusShowStart = tonumber(activity.GS["Time"]);

			self.interval = math.floor(self.interval * 1.5);

			for actor in MovableMan.Actors do
				if activity.units.isAlly(actor) and actor.GoldCarried > 0 then
					activity.economy.changePlayerGold(activity, actor.GoldCarried);
					actor.GoldCarried = 0;
				end
			end
		elseif
			self.allyReinforcementsCount == 0 and friends < self.minersNeeded
		then
			self.stage = activity.constants.MissionStages.FAILED;
			self.statusShowStart = tonumber(activity.GS["Time"]);

			for actor in MovableMan.Actors do
				if activity.units.isAlly(actor) then
					actor.Health = 0;
				end
			end
		end

		if tonumber(activity.GS["Time"]) < self.dropshipWarningStart + 10 then
			if self.allyReinforcementsCount > 0 then
				local s = self.allyReinforcementsCount > 1 and "S" or "";
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					FrameMan:ClearScreenText(player);
					FrameMan:SetScreenText(
						"ONLY " .. self.allyReinforcementsCount .. " ALLY DROP SHIP" .. s .. " LEFT!",
						player,
						0,
						1000,
						true
					);
				end
			end
		end

		if self.enoughMiners then
			self.backupLast = tonumber(activity.GS["Time"]);
		end

		if
			not self.enoughMiners
			and #self.minerLandingZones > 0
			and tonumber(activity.GS["Time"]) >= self.backupLast + self.allySpawnInterval
			and self.allyReinforcementsCount > 0
		then
			self.backupLast = tonumber(activity.GS["Time"]);

			if self.allyReinforcementsCount < 3 then
				self.dropshipWarningStart = tonumber(activity.GS["Time"]);
			end

			local f = activity.factions.getPlayerFaction(activity, self.missionContractor);
			local ship = activity.spawning.makeActor(activity, activity.registry.factions[f].craft.class, activity.registry.factions[f].craft.preset, activity.registry.factions[f].craft.module);
			if ship then
				for i = 1, math.random(2) do
					local actor;
					if i == 1 then
						actor = activity.spawning.makeUnitWithPreset(activity, self.missionContractor, activity.constants.PresetTypes.ENGINEER);
						actor.Team = Activity.TEAM_1;
						actor.AIMode = Actor.AIMODE_GOLDDIG;
					else
						actor = activity.spawning.spawnRandomInfantry(activity, Activity.TEAM_1, nil, f, Actor.AIMODE_GOLDDIG);
						if actor then
							actor:AddInventoryItem(CreateHDFirearm("Heavy Digger", "Base.rte"));
						end
					end
					if actor then
						activity.units.setAlly(actor, true);
						ship:AddInventoryItem(actor);
					end
				end
				activity.units.setAlly(ship, true);
				ship.Team = Activity.TEAM_1;
				ship.Pos = Vector(self.minerLandingZones[math.random(#self.minerLandingZones)].X, -10);
				ship:SetGoldValue(0);
				ship.AIMode = Actor.AIMODE_DELIVER;
				MovableMan:AddActor(ship);
				self.allyReinforcementsCount = self.allyReinforcementsCount
					- 1;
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

	-- Always send enemy reinforcements to prevent player from digging out the whole map with free miners
	if
		#self.minerLandingZones > 0
		and tonumber(activity.GS["Time"]) >= self.reinforcementsLast
	then
		if self.enemyDropShips > 0 then
			local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
			local ship = activity.spawning.makeActor(activity, activity.registry.factions[f].craft.class, activity.registry.factions[f].craft.preset, activity.registry.factions[f].craft.module);
			if ship then
				local count;
				if self.stage == activity.constants.MissionStages.ACTIVE then
					count = math.random(
						math.ceil(self.enemyDropshipUnitCount * 0.5),
						self.enemyDropshipUnitCount
					);
				else
					count = 2;
					ship:SetGoldValue(0);
				end
				for i = 1, count do
					local actor = activity.spawning.makeUnitWithPreset(activity, self.missionTarget, math.random(activity.constants.PresetTypes.HEAVY2));

					if actor then
						actor.Team = Activity.TEAM_2;
						actor.AIMode = Actor.AIMODE_SENTRY;

						if self.stage ~= activity.constants.MissionStages.ACTIVE then
							actor:SetGoldValue(0);
						end

						ship:AddInventoryItem(actor);
					end
				end
				ship.Team = Activity.TEAM_2;
				ship.Pos = Vector(self.minerLandingZones[math.random(#self.minerLandingZones)].X, -10);
				ship.AIMode = Actor.AIMODE_DELIVER;
				MovableMan:AddActor(ship);
				
				self.enemyDropShips = self.enemyDropShips - 1;
			end
		else
			-- Don't stop at zero dropships, just delay the enemy whenever they lose one
			self.enemyDropShips = self.enemyDropShips + 1;
		end
		self.reinforcementsLast = tonumber(activity.GS["Time"])
			+ math.max(self.interval - friends, self.allySpawnInterval);
	end
end

return mission;
