local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Survive a few waves of incoming dropships while keeping at least one actor inside
--				the base box
--	Set used: 	Enemy
--	Events: 	AI will send a few dropships with troops depending on mission difficulty.
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("DEFEND CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;
	
	if diff == 1 then
		self.spawnRate = 0.40;
		self.enemyDropShips = 3;
		self.interval = 28;
		self.troopCount = 2;
	elseif diff == 2 then
		self.spawnRate = 0.40;
		self.enemyDropShips = 3;
		self.interval = 26;
		self.troopCount = 2;
	elseif diff == 3 then
		self.spawnRate = 0.35;
		self.enemyDropShips = 4;
		self.interval = 24;
		self.troopCount = 2;
	elseif diff == 4 then
		self.spawnRate = 0.35;
		self.enemyDropShips = 4;
		self.interval = 22;
		self.troopCount = 3;
	elseif diff == 5 then
		self.spawnRate = 0.30;
		self.enemyDropShips = 4;
		self.interval = 21;
		self.troopCount = 3;
	elseif diff == 6 then
		self.spawnRate = 0.30;
		self.enemyDropShips = 5;
		self.interval = 20;
		self.troopCount = 3;
	end
	
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = activity.constants.PlayerTeam;
		end
	end

	-- Use generic enemy set
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	-- Get LZs
	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Enemy", set, "LZ");

	-- Get base
	self.baseSet = set;
	self.missionBase = activity.missionHandler:ObtainBaseBoxes("Enemy", self.baseSet);

	activity.missionHandler:DeployGenericMissionEnemies(set, "Enemy", self.missionContractor, activity.constants.PlayerTeam, self.spawnRate);

	self.reinforcementsTriggered = false;
	self.reinforcementsNext = tonumber(activity.GS["Time"]) + math.ceil(self.interval * 0.5);

	self.baseEffectTimer = Timer();
	self.baseEffectTimer:Reset();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local friends = 0;
		local enemies = 0;
		
		local actorList = {};
		for actor in MovableMan.Actors do
			table.insert(actorList, actor);
		end
		for actor in MovableMan.AddedActors do
			table.insert(actorList, actor);
		end
		for _, actor in ipairs(actorList) do
			if IsAHuman(actor) or IsACrab(actor) or IsACraft(actor) then
				if actor.Team == activity.constants.PlayerTeam then
					local inside = false;

					for i = 1, #self.missionBase do
						if self.missionBase[i]:IsWithinBox(actor.Pos) then
							friends = friends + 1;
							inside = true;
							break;
						end
					end

					if inside and tonumber(activity.GS["Time"]) % 5 == 0 then
						activity:AddObjectivePoint("HOLD POSITION", actor.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
					end
				elseif actor.Team == activity.constants.CPUTeam then
					enemies = enemies + 1;
					activity.units.huntForActors(actor, activity.constants.PlayerTeam);
				end
			end
		end

		-- As soon as there's at least one defender ready - start assault
		if friends > 0 and self.reinforcementsTriggered == false then
			self.reinforcementsTriggered = true;
			self.reinforcementsNext = tonumber(activity.GS["Time"]) + 10;
		end

		if not self.reinforcementsTriggered or friends < 2 then
			-- If nobody was spawned at the base then show player where to go and what to defend
			for i = 1, #self.missionBase do
				activity:AddObjectivePoint("DEFEND BASE", self.missionBase[i].Center, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
			end

			if self.baseEffectTimer:IsPastSimMS(25) then
				-- Create particle
				for i = 1, #self.missionBase do
					local p = CreateMOSParticle("Tiny Static Blue Glow", activity.ModuleName);
					p.Pos = self.missionBase[i]:GetRandomPoint();
					MovableMan:AddParticle(p);
				end
				self.baseEffectTimer:Reset();
			end
		end --]]--

		self.missionStatus = "Dropships: " .. math.ceil(self.enemyDropShips);

		-- Start checking for defeat only when all units were spawned
		if friends == 0 and self.reinforcementsTriggered then
			self.stage = activity.constants.MissionStages.FAILED;
			self.statusShowStart = tonumber(activity.GS["Time"]);
		end

		-- Check for victory
		if enemies == 0 and self.enemyDropShips <= 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;
			self.statusShowStart = tonumber(activity.GS["Time"]);
		end

		-- Send reinforcements if available
		if
			self.reinforcementsTriggered
			and #self.landingZones > 0
			and self.enemyDropShips > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsNext
		then
			if MovableMan:GetMOIDCount() < activity.constants.MOIDLimit then
				local count = math.random(
					math.ceil(self.troopCount * 0.5),
					self.troopCount
				);
				local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
				local ship = activity.spawning.makeActor(activity, activity.registry.CraftClasses[f], activity.registry.CraftPresets[f], activity.registry.CraftModules[f]);
				if ship then
					for i = 1, count do
						local actor = activity.spawning.makeUnit(activity, self.missionTarget);
						if actor then
							actor.Team = activity.constants.CPUTeam;
							actor.AIMode = Actor.AIMODE_SENTRY;
							ship:AddInventoryItem(actor);
						end
					end
					ship.Team = activity.constants.CPUTeam;
					ship.Pos = Vector(self.landingZones[math.random(#self.landingZones)].X, -10);
					ship.AIMode = Actor.AIMODE_DELIVER;
					MovableMan:AddActor(ship);
				end
				-- Remove one and a half drop ships on every spawn so that the enemy eventually runs out
				self.enemyDropShips = self.enemyDropShips - 1.5;
			end
			self.reinforcementsNext = tonumber(activity.GS["Time"])
				+ self.interval
				+ math.ceil(enemies / math.sqrt(math.max(friends, 1)));
		end
	elseif self.stage == activity.constants.MissionStages.FAILED then
		self.missionStatus = "MISSION FAILED";
		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.DEFEAT);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local screen = activity:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen);
				FrameMan:SetScreenText(self.missionStatus, screen, 0, 1000, true);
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
				local screen = activity:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen);
				FrameMan:SetScreenText(self.missionStatus, screen, 0, 1000, true);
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
