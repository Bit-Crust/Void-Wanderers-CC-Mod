local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Survive a few waves of incoming dropships while keeping at least one actor inside
--				the base box
--	Set used: 	Enemy
--	Events: 	AI will send a few dropships with troops depending on mission difficulty.
--
-----------------------------------------------------------------------
function mission.create(self)
	print("DEFEND CREATE");
	
	-- Mission difficulty settings
	local diff = self.missionData["difficulty"];
	
	if diff == 1 then
		self.missionData["spawnRate"] = 0.40;
		self.missionData["enemyDropShips"] = 3;
		self.missionData["interval"] = 28;
		self.missionData["troopCount"] = 2;
	elseif diff == 2 then
		self.missionData["spawnRate"] = 0.40;
		self.missionData["enemyDropShips"] = 3;
		self.missionData["interval"] = 26;
		self.missionData["troopCount"] = 2;
	elseif diff == 3 then
		self.missionData["spawnRate"] = 0.35;
		self.missionData["enemyDropShips"] = 4;
		self.missionData["interval"] = 24;
		self.missionData["troopCount"] = 2;
	elseif diff == 4 then
		self.missionData["spawnRate"] = 0.35;
		self.missionData["enemyDropShips"] = 4;
		self.missionData["interval"] = 22;
		self.missionData["troopCount"] = 3;
	elseif diff == 5 then
		self.missionData["spawnRate"] = 0.30;
		self.missionData["enemyDropShips"] = 4;
		self.missionData["interval"] = 21;
		self.missionData["troopCount"] = 3;
	elseif diff == 6 then
		self.missionData["spawnRate"] = 0.30;
		self.missionData["enemyDropShips"] = 5;
		self.missionData["interval"] = 20;
		self.missionData["troopCount"] = 3;
	end
	
	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = CF.PlayerTeam;
		end
	end

	-- Use generic enemy set
	local set = CF.GetRandomMissionPointsSet(self.Pts, "Enemy");

	-- Get LZs
	self.missionData["landingZones"] = CF.GetPointsArray(self.Pts, "Enemy", set, "LZ");

	-- Get base
	self:ObtainBaseBoxes("Enemy", set);

	self:DeployGenericMissionEnemies(set, "Enemy", self.missionData["missionContractor"], CF.PlayerTeam, self.missionData["spawnRate"]);

	self.missionData["reinforcementsTriggered"] = false;
	self.missionData["reinforcementsNext"] = tonumber(self.GS["Time"]) + math.ceil(self.missionData["interval"] * 0.5);

	self.missionData["baseEffectTimer"] = Timer();
	self.missionData["baseEffectTimer"]:Reset();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission.update(self)
	if self.missionData["stage"] == CF.MissionStages.ACTIVE then
		local friends = 0
		local enemies = 0
		
		local actorList = {}
		for actor in MovableMan.Actors do
			table.insert(actorList, actor)
		end
		for actor in MovableMan.AddedActors do
			table.insert(actorList, actor)
		end
		for _, actor in ipairs(actorList) do
			if IsAHuman(actor) or IsACrab(actor) or IsACraft(actor) then
				if actor.Team == CF.PlayerTeam then
					local inside = false

					for i = 1, #self.missionData["missionBase"] do
						if self.missionData["missionBase"][i]:IsWithinBox(actor.Pos) then
							friends = friends + 1
							inside = true
							break
						end
					end

					if inside and tonumber(self.GS["Time"]) % 5 == 0 then
						self:AddObjectivePoint("HOLD POSITION", actor.AboveHUDPos, CF.PlayerTeam, GameActivity.ARROWDOWN)
					end
				elseif actor.Team == CF.CPUTeam then
					enemies = enemies + 1
					CF.HuntForActors(actor, CF.PlayerTeam)
				end
			end
		end

		-- As soon as there's at least one defender ready - start assault
		if friends > 0 and self.missionData["reinforcementsTriggered"] == false then
			self.missionData["reinforcementsTriggered"] = true
			self.missionData["reinforcementsNext"] = tonumber(self.GS["Time"]) + 10
		end

		if not self.missionData["reinforcementsTriggered"] or friends < 2 then
			-- If nobody was spawned at the base then show player where to go and what to defend
			for i = 1, #self.missionData["missionBase"] do
				self:AddObjectivePoint("DEFEND BASE", self.missionData["missionBase"][i].Center, CF.PlayerTeam, GameActivity.ARROWDOWN)
			end

			if self.missionData["baseEffectTimer"]:IsPastSimMS(25) then
				-- Create particle
				for i = 1, #self.missionData["missionBase"] do
					local p = CreateMOSParticle("Tiny Static Blue Glow", self.ModuleName)
					p.Pos = self.missionData["missionBase"][i]:GetRandomPoint()
					MovableMan:AddParticle(p)
				end
				self.missionData["baseEffectTimer"]:Reset()
			end
		end --]]--

		self.missionData["missionStatus"] = "Dropships: " .. math.ceil(self.missionData["enemyDropShips"])

		-- Start checking for defeat only when all units were spawned
		if friends == 0 and self.missionData["reinforcementsTriggered"] then
			self.missionData["stage"] = CF.MissionStages.FAILED
			self.missionData["statusShowStart"] = tonumber(self.GS["Time"])
		end

		-- Check for victory
		if enemies == 0 and self.missionData["enemyDropShips"] <= 0 then
			self:GiveMissionRewards()
			self.missionData["stage"] = CF.MissionStages.COMPLETED
			self.missionData["statusShowStart"] = tonumber(self.GS["Time"])
		end

		-- Send reinforcements if available
		if
			self.missionData["reinforcementsTriggered"]
			and #self.missionData["landingZones"] > 0
			and self.missionData["enemyDropShips"] > 0
			and tonumber(self.GS["Time"]) >= self.missionData["reinforcementsNext"]
		then
			if MovableMan:GetMOIDCount() < CF.MOIDLimit then
				local count = math.random(
					math.ceil(self.missionData["troopCount"] * 0.5),
					self.missionData["troopCount"]
				)
				local f = CF.GetPlayerFaction(self.GS, self.missionData["missionTarget"])
				local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
				if ship then
					for i = 1, count do
						local actor = CF.MakeUnit(self.GS, self.missionData["missionTarget"]);
						if actor then
							actor.Team = CF.CPUTeam;
							actor.AIMode = Actor.AIMODE_SENTRY;
							ship:AddInventoryItem(actor);
						end
					end
					ship.Team = CF.CPUTeam
					ship.Pos = Vector(self.missionData["landingZones"][math.random(#self.missionData["landingZones"])].X, -10)
					ship.AIMode = Actor.AIMODE_DELIVER
					MovableMan:AddActor(ship)
				end
				-- Remove one and a half drop ships on every spawn so that the enemy eventually runs out
				self.missionData["enemyDropShips"] = self.missionData["enemyDropShips"] - 1.5
			end
			self.missionData["reinforcementsNext"] = tonumber(self.GS["Time"])
				+ self.missionData["interval"]
				+ math.ceil(enemies / math.sqrt(math.max(friends, 1)))
		end
	elseif self.missionData["stage"] == CF.MissionStages.FAILED then
		self.missionData["missionStatus"] = "MISSION FAILED"
		if not self.missionData["endMusicPlayed"] then
			self:StartMusic(CF.MusicTypes.DEFEAT)
			self.missionData["endMusicPlayed"] = true
		end

		if tonumber(self.GS["Time"]) < self.missionData["statusShowStart"] + CF.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local screen = self:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen)
				FrameMan:SetScreenText(self.missionData["missionStatus"], screen, 0, 1000, true)
			end
		end
	elseif self.missionData["stage"] == CF.MissionStages.COMPLETED then
		self.missionData["missionStatus"] = "MISSION COMPLETED"
		if not self.missionData["endMusicPlayed"] then
			self:StartMusic(CF.MusicTypes.VICTORY)
			self.missionData["endMusicPlayed"] = true
		end

		if tonumber(self.GS["Time"]) < self.missionData["statusShowStart"] + CF.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local screen = self:ScreenOfPlayer(player);
				FrameMan:ClearScreenText(screen)
				FrameMan:SetScreenText(self.missionData["missionStatus"], screen, 0, 1000, true)
			end
		end
	end
end

return mission;
