local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Kill all enemies to protect friendly miners, deploy mining operation
--				and protect incoming friendly miners from incoming enemy troops
--	Set used: 	Enemy
--	Events: 	After a while AI will send some dropships to replace dead miners
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("MINE CREATE")

	-- Mission difficulty settings
	local diff = self.difficulty

	if diff == 1 then
		self.allyReinforcementsCount = 6
		self.enemyDropshipUnitCount = 2
		self.enemyDropShips = 1
		self.interval = 35
		self.initialMiners = 1
		self.minersNeeded = 2
		self.timeToHold = 120
	elseif diff == 2 then
		self.allyReinforcementsCount = 6
		self.enemyDropshipUnitCount = 2
		self.enemyDropShips = 1
		self.interval = 33
		self.initialMiners = 1
		self.minersNeeded = 3
		self.timeToHold = 140
	elseif diff == 3 then
		self.allyReinforcementsCount = 6
		self.enemyDropshipUnitCount = 2
		self.enemyDropShips = 1
		self.interval = 31
		self.initialMiners = 1
		self.minersNeeded = 3
		self.timeToHold = 160
	elseif diff == 4 then
		self.allyReinforcementsCount = 6
		self.enemyDropshipUnitCount = 2
		self.enemyDropShips = 2
		self.interval = 29
		self.initialMiners = 2
		self.minersNeeded = 4
		self.timeToHold = 180
	elseif diff == 5 then
		self.allyReinforcementsCount = 5
		self.enemyDropshipUnitCount = 3
		self.enemyDropShips = 2
		self.interval = 27
		self.initialMiners = 2
		self.minersNeeded = 4
		self.timeToHold = 210
	elseif diff == 6 then
		self.allyReinforcementsCount = 5
		self.enemyDropshipUnitCount = 3
		self.enemyDropShips = 2
		self.interval = 25
		self.initialMiners = 3
		self.minersNeeded = 5
		self.timeToHold = 240
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = CF.PlayerTeam;
		end
	end

	self.allySpawnInterval = math.ceil(self.interval * 0.5)
	self.reinforcementsLast = tonumber(activity.GS["Time"]) + self.interval
	self.backupLast = tonumber(activity.GS["Time"]) - 1

	-- Use generic enemy set
	local minerSet = CF.GetRandomMissionPointsSet(activity.Pts, "Mine")

	-- Git miners
	local miners = CF.GetPointsArray(activity.Pts, "Mine", minerSet, "Miners")
	if #miners == 0 then
		miners = { SceneMan:MovePointToGround(Vector(math.random(SceneMan.SceneWidth), 0), 0, 5) }
	end
	miners = CF.RandomSampleOfList(miners, self.initialMiners)

	-- Get LZs
	self.minerLandingZones = CF.GetPointsArray(activity.Pts, "Mine", minerSet, "MinerLZ")
	if #self.minerLandingZones == 0 then
		self.minerLandingZones = { miners }
	end

	-- Spawn miners
	for i = 1, #miners do
		local nw = {}
		nw["Preset"] = CF.PresetTypes.ENGINEER
		nw["Team"] = CF.PlayerTeam
		nw["Player"] = self.missionContractor
		nw["AIMode"] = Actor.AIMODE_GOLDDIG
		nw["Pos"] = miners[i]
		nw["Ally"] = 1 -- Allies don't need comm-points to operate and don't get transfered to ship
		
		activity.missionHandler:SpawnViaTable(nw)
	end

	self.enoughMiners = false
	self.dropshipWarningStart = 0

	activity:SetTeamFunds(0, CF.CPUTeam)
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	local friends = 0
	if self.stage == CF.MissionStages.ACTIVE then
		local enemies = 0

		for actor in MovableMan.Actors do
			if actor.Team == CF.PlayerTeam then
				if actor:HasObjectInGroup("Tools - Diggers") and CF.IsAlly(actor) then
					friends = friends + 1

					activity:AddObjectivePoint("PROTECT", actor.AboveHUDPos, CF.PlayerTeam, GameActivity.ARROWDOWN)
					if actor.AIMode ~= Actor.AIMODE_GOLDDIG and not (actor.ClassName == "ACDropShip" or actor.ClassName == "ACRocket") then
						actor.AIMode = Actor.AIMODE_GOLDDIG
					end
				end

				-- Don't let the player take over allied crafts
				if
					(actor.ClassName == "ACDropShip" or actor.ClassName == "ACRocket") and actor:IsPlayerControlled()
				then
					local cont = actor:GetController()
					actor = ToACraft(actor)
					if actor:IsInventoryEmpty() then
						actor:CloseHatch()
						actor.Vel.Y = math.min(actor.Vel.Y, -activity.gravityPerFrame.Y - 1)
					else
						actor.Vel.Y = math.max(actor.Vel.Y, activity.gravityPerFrame.Y + 1)
					end
				end
			elseif actor.Team == CF.CPUTeam then
				enemies = enemies + 1
				if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
					CF.HuntForActors(actor, CF.PlayerTeam)
				end
			end
		end

		-- If we don't have enough miners then show where you can find diggers
		--[[if friends <= self.minersNeeded then
			for item in MovableMan.Items do
				if item:IsInGroup("Tools - Diggers") then
					activity:AddObjectivePoint("GRAB", item + Vector(0,-30), CF.PlayerTeam, GameActivity.ARROWDOWN)				
				end
			end
		end--]]
		--

		self.missionStatus = "MINERS: " .. friends .. "/" .. self.minersNeeded

		if
			tonumber(activity.GS["Time"]) % 2 == 0
			and self.allyReinforcementsCount > 0
			and friends < self.minersNeeded
			and tonumber(activity.GS["Time"]) < self.backupLast + self.allySpawnInterval
		then
			self.missionStatus = "MINERS ARRIVE IN T-"
				.. self.backupLast + self.allySpawnInterval - tonumber(activity.GS["Time"])
		end

		if friends >= self.minersNeeded then
			if self.enoughMiners == false then
				self.enoughMiners = true
			end

			self.missionStatus = "HOLD FOR "
				.. self.missionStartTime + self.timeToHold - tonumber(activity.GS["Time"])
				.. " TICKS"
		else
			self.enoughMiners = false
		end

		if
			self.enoughMiners
			and tonumber(activity.GS["Time"]) >= self.missionStartTime + self.timeToHold
		then
			activity.missionHandler:GiveMissionRewards()
			self.stage = CF.MissionStages.COMPLETED
			self.statusShowStart = tonumber(activity.GS["Time"])

			self.interval = math.floor(self.interval * 1.5)

			for actor in MovableMan.Actors do
				if CF.IsAlly(actor) and actor.GoldCarried > 0 then
					CF.ChangePlayerGold(activity.GS, actor.GoldCarried)
					actor.GoldCarried = 0
				end
			end
		elseif
			self.allyReinforcementsCount == 0 and friends < self.minersNeeded
		then
			self.stage = CF.MissionStages.FAILED
			self.statusShowStart = tonumber(activity.GS["Time"])

			for actor in MovableMan.Actors do
				if CF.IsAlly(actor) then
					actor.Health = 0
				end
			end
		end

		if tonumber(activity.GS["Time"]) < self.dropshipWarningStart + 10 then
			if self.allyReinforcementsCount > 0 then
				local s = self.allyReinforcementsCount > 1 and "S" or ""
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					FrameMan:ClearScreenText(player)
					FrameMan:SetScreenText(
						"ONLY " .. self.allyReinforcementsCount .. " ALLY DROP SHIP" .. s .. " LEFT!",
						player,
						0,
						1000,
						true
					)
				end
			end
		end

		if self.enoughMiners then
			self.backupLast = tonumber(activity.GS["Time"])
		end

		-- Send player reinforcements
		if
			not self.enoughMiners
			and #self.minerLandingZones > 0
			and tonumber(activity.GS["Time"]) >= self.backupLast + self.allySpawnInterval
			and self.allyReinforcementsCount > 0
		then
			self.backupLast = tonumber(activity.GS["Time"])

			if self.allyReinforcementsCount < 3 then
				self.dropshipWarningStart = tonumber(activity.GS["Time"])
			end

			local f = CF.GetPlayerFaction(activity.GS, self.missionContractor)
			local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
			if ship then
				for i = 1, math.random(2) do
					local actor
					if i == 1 then
						actor = CF.MakeUnitWithPreset(activity.GS, self.missionContractor, CF.PresetTypes.ENGINEER)
						actor.Team = CF.PlayerTeam;
						actor.AIMode = Actor.AIMODE_GOLDDIG;
					else
						actor = CF.SpawnRandomInfantry(CF.PlayerTeam, nil, f, Actor.AIMODE_GOLDDIG)
						if actor then
							actor:AddInventoryItem(CreateHDFirearm("Heavy Digger", "Base.rte"))
						end
					end
					if actor then
						CF.SetAlly(actor, true)
						ship:AddInventoryItem(actor)
					end
				end
				CF.SetAlly(ship, true)
				ship.Team = CF.PlayerTeam
				ship.Pos = Vector(self.minerLandingZones[math.random(#self.minerLandingZones)].X, -10)
				ship:SetGoldValue(0)
				ship.AIMode = Actor.AIMODE_DELIVER
				MovableMan:AddActor(ship)
				self.allyReinforcementsCount = self.allyReinforcementsCount
					- 1
			end
		end
	elseif self.stage == CF.MissionStages.COMPLETED then
		self.missionStatus = "MISSION COMPLETED"
		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(CF.MusicTypes.VICTORY)
			self.endMusicPlayed = true
		end
		if tonumber(activity.GS["Time"]) < self.statusShowStart + CF.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player)
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true)
			end
		end
	elseif self.stage == CF.MissionStages.FAILED then
		self.missionStatus = "MISSION FAILED"
		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(CF.MusicTypes.DEFEAT)
			self.endMusicPlayed = true
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + CF.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player)
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true)
			end
		end
	end

	-- Always send enemy reinforcements to prevent player from digging out the whole map with free miners
	if
		#self.minerLandingZones > 0
		and tonumber(activity.GS["Time"]) >= self.reinforcementsLast
	then
		if self.enemyDropShips > 0 then
			local f = CF.GetPlayerFaction(activity.GS, self.missionTarget)
			local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
			if ship then
				local count
				if self.stage == CF.MissionStages.ACTIVE then
					count = math.random(
						math.ceil(self.enemyDropshipUnitCount * 0.5),
						self.enemyDropshipUnitCount
					)
				else
					count = 2
					ship:SetGoldValue(0)
				end
				for i = 1, count do
					local actor = CF.MakeUnitWithPreset(activity.GS, self.missionTarget, math.random(CF.PresetTypes.HEAVY2));

					if actor then
						actor.Team = CF.CPUTeam;
						actor.AIMode = Actor.AIMODE_SENTRY;

						if self.stage ~= CF.MissionStages.ACTIVE then
							actor:SetGoldValue(0);
						end

						ship:AddInventoryItem(actor)
					end
				end
				ship.Team = CF.CPUTeam
				ship.Pos = Vector(self.minerLandingZones[math.random(#self.minerLandingZones)].X, -10)
				ship.AIMode = Actor.AIMODE_DELIVER
				MovableMan:AddActor(ship)
				
				self.enemyDropShips = self.enemyDropShips - 1
			end
		else
			-- Don't stop at zero dropships, just delay the enemy whenever they lose one
			self.enemyDropShips = self.enemyDropShips + 1
		end
		self.reinforcementsLast = tonumber(activity.GS["Time"])
			+ math.max(self.interval - friends, self.allySpawnInterval)
	end
end

return mission;
