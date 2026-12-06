local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Destroy all clone vats
--	Set used: 	Deploy, Zombies
--	Events: 	AI might call in reinforcemtnes. If AI device is damaged then all nearby units are switched in
--				brainhunt mode
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("DESTROY CREATE")
	
	-- Mission difficulty settings
	local diff = self.difficulty

	if diff == 1 then
		self.deviceCount = 3
		self.spawnRate = 0.50
		self.reinforcements = 0
		self.interval = 0
	elseif diff == 2 then
		self.deviceCount = 4
		self.spawnRate = 0.60
		self.reinforcements = 0
		self.interval = 0
	elseif diff == 3 then
		self.deviceCount = 5
		self.spawnRate = 0.70
		self.reinforcements = 0
		self.interval = 0
	elseif diff == 4 then
		self.deviceCount = 6
		self.spawnRate = 0.80
		self.reinforcements = 1
		self.interval = 30
	elseif diff == 5 then
		self.deviceCount = 7
		self.spawnRate = 0.90
		self.reinforcements = 2
		self.interval = 30
	elseif diff == 6 then
		self.deviceCount = 8
		self.spawnRate = 1
		self.reinforcements = 3
		self.interval = 30
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = CF.CPUTeam;
		end
	end

	-- Spawn enemies
	local enmset = CF.GetRandomMissionPointsSet(activity.Pts, "Deploy")
	local enm = CF.GetPointsArray(activity.Pts, "Deploy", enmset, "AmbientEnemy")
	local enmpos = CF.RandomSampleOfList(enm, math.floor(self.spawnRate * #enm))
	self.enemyLandingZones = CF.GetPointsArray(activity.Pts, "Deploy", enmset, "EnemyLZ")

	for i = 1, #enmpos do
		local pre = math.random(CF.PresetTypes.ENGINEER)
		local nw = {}
		nw["Preset"] = pre
		nw["Team"] = CF.CPUTeam
		nw["Player"] = self.missionTarget
		nw["AIMode"] = Actor.AIMODE_SENTRY
		nw["Pos"] = enmpos[i]

		activity.missionHandler:SpawnViaTable(nw)
	end

	local amount = math.ceil(CF.AmbientEnemyRate * #enm)
	--print ("Crates: "..amount)
	local enmpos = CF.RandomSampleOfList(enm, amount)

	-- Select set
	local set = CF.GetRandomMissionPointsSet(activity.Pts, "Zombies")

	-- Get LZs
	local missionDevicePos = CF.GetPointsArray(activity.Pts, "Zombies", set, "Vat")
	missionDevicePos = CF.RandomSampleOfList(missionDevicePos, self.deviceCount)

	self.devices = {}
	self.alertsTrigged = {}

	-- Spawn vats
	for i = 1, self.deviceCount do
		--self.devices[i] = CreateActor("Factory Actor", activity.ModuleName)
		--self.devices[i].Pos = missionDevicePos[i] + Vector(0,42)
		local device = CreateActor("Computer Actor", activity.ModuleName);
		device.Pos = missionDevicePos[i] + Vector(0, 30);
		device.Team = CF.CPUTeam;
		MovableMan:AddActor(device);
		self.devices[i] = MOHandle(device);
		self.alertsTrigged[i] = false
	end

	self.reinforcementsTriggered = false
	self.reinforcementsLast = 0

	self.alertRange = 450
	self.alertTriggered = false
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == CF.MissionStages.ACTIVE then
		local vats = 0

		-- Count vats
		for i = 1, self.deviceCount do
			local device = self.devices[i] and self.devices[i]:actor();

			if device then
				vats = vats + 1

				if not SceneMan:IsUnseen(device.Pos.X, device.Pos.Y, CF.PlayerTeam) then
					activity:AddObjectivePoint(
						"DESTROY",
						device.Pos + Vector(0, -10),
						CF.PlayerTeam,
						GameActivity.ARROWDOWN
					)
				end

				if device.Health < 100 and self.alertsTrigged[i] == false then
					self.alertsTrigged[i] = true
					if not self.reinforcementsTriggered then
						self.reinforcementsTriggered = true
						self.reinforcementsLast = tonumber(activity.GS["Time"])
					end

					for actor in MovableMan.Actors do
						if
							actor.Team == CF.CPUTeam
							and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
							and CF.Dist(device.Pos, actor.Pos) < self.alertRange
						then
							CF.HuntForActors(actor, CF.PlayerTeam)
						end
					end
				end
			else
				self.devices[i] = nil
			end
		end

		if self.alertTriggered == false and vats == 1 then
			self.alertTriggered = true

			for actor in MovableMan.Actors do
				if actor.Team == CF.CPUTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
					CF.HuntForActors(actor)
				end
			end
		end

		self.missionStatus = "DEVICES: " .. vats

		if
			self.reinforcementsTriggered
			and #self.enemyLandingZones > 0
			and self.reinforcements > 0
			and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
		then
			if MovableMan:GetMOIDCount() < CF.MOIDLimit then
				self.reinforcementsLast = tonumber(activity.GS["Time"])
				self.reinforcements = self.reinforcements - 1

				local count = 3
				local f = CF.GetPlayerFaction(activity.GS, self.missionTarget)
				local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
				if ship then
					for i = 1, count do
						local actor = CF.MakeUnit(activity.GS, self.missionTarget);
						if actor then
							actor.Team = CF.CPUTeam;
							ship:AddInventoryItem(actor);
						end
					end
					ship.Team = CF.CPUTeam
					ship.Pos = Vector(self.enemyLandingZones[math.random(#self.enemyLandingZones)].X, -10)
					ship.AIMode = Actor.AIMODE_DELIVER
					MovableMan:AddActor(ship)
				end
			end
		end

		-- Check wining conditions
		if vats == 0 then
			activity.missionHandler:GiveMissionRewards()
			self.stage = CF.MissionStages.COMPLETED

			-- Remember when we started showing misison status messageaaa
			self.statusShowStart = tonumber(activity.GS["Time"])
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
	end
	--]]--
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.devices = {};

	for i, device in pairs(self.devices) do
		saved.devices[i] = device.tag;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	for i, tag in pairs(self.devices) do
		self.devices[i] = MOHandle(tag);
	end
end

return mission;
