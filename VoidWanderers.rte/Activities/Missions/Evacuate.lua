local mission = {};

-----------------------------------------------------------------------
function mission:create(activity)
	print("EVACUATE CREATE")
	
	-- Mission difficulty settings
	local diff = self.difficulty
	
	if diff == 1 then
		self.spawnRate = 0.25
		self.spawnUnitCount = 1
		self.enemyDropShips = 1
		self.interval = 24
	elseif diff == 2 then
		self.spawnRate = 0.30
		self.spawnUnitCount = 2
		self.enemyDropShips = 1
		self.interval = 22
	elseif diff == 3 then
		self.spawnRate = 0.35
		self.spawnUnitCount = 3
		self.enemyDropShips = 1
		self.interval = 20
	elseif diff == 4 then
		self.spawnRate = 0.40
		self.spawnUnitCount = 3
		self.enemyDropShips = 1
		self.interval = 18
	elseif diff == 5 then
		self.spawnRate = 0.45
		self.spawnUnitCount = 3
		self.enemyDropShips = 2
		self.interval = 17
	elseif diff == 6 then
		self.spawnRate = 0.50
		self.spawnUnitCount = 4
		self.enemyDropShips = 2
		self.interval = 16
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = CF.PlayerTeam;
		end
	end

	-- Use generic enemy set
	local set = CF.GetRandomMissionPointsSet(activity.Pts, "Enemy")
		
	-- Get LZs
	self.landingZones = CF.GetPointsArray(activity.Pts, "Enemy", set, "LZ")

	activity.missionHandler:DeployGenericMissionEnemies(
		set,
		"Enemy",
		self.missionContractor,
		CF.PlayerTeam,
		self.spawnRate
	)

	-- Spawn commander
	local cmndrpts = CF.GetPointsArray(activity.Pts, "Assassinate", set, "Commander")
	local cpos = cmndrpts[math.random(#cmndrpts)]

	local faction = CF.GetPlayerFaction(activity.GS, self.missionContractor);
	local brain = CF.MakeBrain(faction, false);

	if brain then
		brain.Pos = cpos;
		brain.Team = CF.PlayerTeam;
		MovableMan:AddActor(brain);
		CF.SetAlly(brain, true);
		brain:AddToGroup("MissionBrain")
		brain:RemoveFromGroup("Brains")

		local weaps = CF.MakeListOfMostPowerfulWeapons(
			faction,
			CF.WeaponTypes.PISTOL,
			CF.ReputationPerDifficulty * self.difficulty
		)
		if weaps then
			local f = weaps[1]["Faction"]
			local weapon = CF.MakeItem(
				CF.ItmClasses[f][weaps[1]["Item"]],
				CF.ItmPresets[f][weaps[1]["Item"]],
				CF.ItmModules[f][weaps[1]["Item"]]
			)
			if weapon then
				brain:AddInventoryItem(weapon)
			end
		end

		brain.AIMode = Actor.AIMODE_GOTO
		local lzs = CF.RandomSampleOfList(
			CF.GetPointsArray(activity.Pts, "Deploy", activity.MissionDeploySet, "PlayerLZ"),
			Activity.MAXPLAYERCOUNT
		)
		brain:AddAISceneWaypoint(lzs[math.random(#lzs)])
		self.brain = MOHandle(brain);
	else
		error("Can't create brain")
	end

	self.craftCheckTime = tonumber(activity.GS["Time"]) + 10
	self.reinforcementsNext = tonumber(activity.GS["Time"])
	self.craft = nil
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == CF.MissionStages.ACTIVE then
		local count = 0

		local brain = self.brain and self.brain:actor();
		local craft = self.craft and self.craft:actor();

		if brain and brain:HasObjectInGroup("MissionBrain") then
			if craft then
				if craft:HasObjectInGroup("MissionBrain") then
					craft.AIMode = Actor.AIMODE_RETURN
					activity:AddObjectivePoint(
						"EVACUATE",
						brain.AboveHUDPos,
						CF.PlayerTeam,
						GameActivity.ARROWUP
					)
					if
						craft.InventorySize > 1
						and not craft:Inventory():HasObjectInGroup("MissionBrain")
					then
						craft:OpenHatch()
					elseif craft.Status == Actor.STABLE then
						craft:CloseHatch()
					end
				else
					activity:AddObjectivePoint(
						"BOARD SHIP",
						brain.AboveHUDPos,
						CF.PlayerTeam,
						GameActivity.ARROWUP
					)
					if CF.IsAlly(brain) and brain.AIMode ~= Actor.AIMODE_GOTO then
						brain.AIMode = Actor.AIMODE_GOTO
						brain:ClearMovePath()
						brain:AddAIMOWaypoint(craft)
						brain:UpdateMovePath()
					end
					if
						craft.HatchState == ACraft.CLOSED
						and SceneMan
							:ShortestDistance(
								craft.Pos + Vector(0, craft.Radius * 0.5),
								brain.Pos,
								SceneMan.SceneWrapsX
							)
							:MagnitudeIsLessThan(craft.Radius + brain.Radius)
					then
						craft:OpenHatch()
					end
				end
			elseif brain.ClassName ~= "ACDropShip" and brain.ClassName ~= "ACRocket" then -- Maybe this check isn't needed?
				activity:AddObjectivePoint("EVACUATE", brain.AboveHUDPos, CF.PlayerTeam, GameActivity.ARROWDOWN)
				if self.craft then
					-- Craft is defined but not an actor - that means it has been destroyed, so delay the next one
					self.craftCheckTime = tonumber(activity.GS["Time"]) + 10
				end
				self.craft = nil
				if self.craftCheckTime < tonumber(activity.GS["Time"]) then
					self.craftCheckTime = tonumber(activity.GS["Time"]) + 2
					if
						SceneMan:CastObstacleRay(
							brain.Pos,
							Vector(0, -brain.Pos.Y),
							Vector(),
							Vector(),
							brain.ID,
							brain.Team,
							rte.airID,
							10
						) < 0
					then
						local f = CF.GetPlayerFaction(activity.GS, self.missionContractor)
						craft = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
							or CreateACDropShip("Dropship MK1", "Base.rte")
						craft.Pos = Vector(brain.Pos.X, -10)
						craft.Team = brain.Team
						craft.AIMode = Actor.AIMODE_STAY
						MovableMan:AddActor(craft)
						self.craft = MOHandle(craft);
						CF.SetAlly(craft, true)

						brain.AIMode = Actor.AIMODE_SENTRY
						-- Stop following the brain, let it board the ship in peace
						if CF.IsAlly(brain) then
							for actor in MovableMan.Actors do
								if
									CF.IsAlly(actor)
									and actor.MOMoveTarget
									and actor.MOMoveTarget.ID == brain.ID
								then
									actor.AIMode = Actor.AIMODE_SENTRY
								end
							end
						end
					end
				end
			end
			if CF.IsAlly(brain) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if activity:PlayerActive(player) and activity:PlayerHuman(player) then
						local savior = activity:GetControlledActor(player) -- or MovableMan:GetClosestTeamActor(brain.Team, player, brain.Pos, 20 + brain.IndividualRadius, Vector(), brain)
						if
							savior
							and CF.Dist(savior.Pos, brain.Pos) < 1 + brain.IndividualRadius + savior.IndividualRadius
							and CF.IsCommander(savior)
						then
							print("Sir, we must hurry! The enemy are increasing their reinforcements...")
							self.interval = math.ceil(self.interval * 0.66)
							self.reinforcementsNext = self.reinforcementsNext
								- self.interval
							brain.AIMode = Actor.AIMODE_SENTRY
							CF.SetAlly(brain, false)
							activity:SwitchToActor(brain, player, savior.Team)
							break
						end
					end
				end
			end
		else
			for actor in MovableMan.Actors do
				if actor:HasObjectInGroup("MissionBrain") then
					self.brain = MOHandle(actor);
					brain = actor;
					break
				end
			end
		end
		if not brain then
			if self.evacuated then
				activity.missionHandler:GiveMissionRewards()
				self.stage = CF.MissionStages.COMPLETED
			else
				for actor in MovableMan.Actors do
					if CF.IsAlly(actor) then
						if actor.ClassName == "ACDropShip" then
							actor.Health = 0
						elseif math.random() * actor.MaxHealth * 1.5 > actor.Health then
							if math.random() < 0.5 then
								if math.random() < 0.5 and IsAHuman(actor) and ToAHuman(actor).Head then
									ToAHuman(actor).Head:GibThis()
								else
									actor:GibThis()
								end
							else
								actor.Health = 0
							end
						else
							-- The rest will scatter
							CF.HuntForActors(actor, Activity.NOTEAM)
						end
					end
				end
				self.stage = CF.MissionStages.FAILED
			end
			self.brain = nil
			-- Remember when we started showing misison status message
			self.statusShowStart = tonumber(activity.GS["Time"])
			self.missionEndTime = tonumber(activity.GS["Time"])
		else
			self.missionStatus = "COMMANDER ALIVE"

			if tonumber(activity.GS["Time"]) >= self.reinforcementsNext then
				local actorCount = { [CF.PlayerTeam] = 0, [CF.CPUTeam] = 0 }
				for actor in MovableMan.Actors do
					if actor.ID ~= brain.ID then
						if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
							if actor.Team == CF.CPUTeam then
								actorCount[CF.CPUTeam] = actorCount[CF.CPUTeam] + 1
								if actor.AIMode ~= Actor.AIMODE_GOTO then
									CF.Hunt(actor, { brain })
								end
							elseif actor.Team == CF.PlayerTeam then
								actorCount[CF.PlayerTeam] = actorCount[CF.PlayerTeam] + 1
								if
									self.craft == nil
									and CF.IsAlly(actor)
									and actor.AIMode ~= Actor.AIMODE_GOTO
									and SceneMan
										:ShortestDistance(actor.Pos, brain.Pos, true)
										:MagnitudeIsLessThan(50)
								then
									CF.Hunt(actor, { brain })
								end
							end
						elseif actor.ClassName == "ACDropShip" or actor.ClassName == "ACRocket" then
							if actor.Team == CF.CPUTeam then
								actorCount[CF.CPUTeam] = actorCount[CF.CPUTeam] + actor.InventorySize
							elseif actor.Team == CF.PlayerTeam then
								actorCount[CF.PlayerTeam] = actorCount[CF.PlayerTeam] + actor.InventorySize
							end
						end
					end
				end
				if #self.landingZones > 0 then
					if self.enemyDropShips > 0 then
						local count = math.ceil(
							RangeRand(
								self.spawnUnitCount / 2,
								self.spawnUnitCount
							)
						)
						local f = CF.GetPlayerFaction(activity.GS, self.missionTarget)

						local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
						if ship then
							for i = 1, count do
								local actor = CF.MakeUnit(activity.GS, self.missionTarget);

								if actor then
									actor.Team = CF.CPUTeam;

									if actor.AIMode == Actor.AIMODE_BRAINHUNT then
										CF.Hunt(actor, { brain });
									end

									if i == self.spawnUnitCount and math.random() < 0.5 then
										actor:AddInventoryItem(CreateTDExplosive("Timed Explosive"));
									end

									actorCount[CF.CPUTeam] = actorCount[CF.CPUTeam] + 1;
									ship:AddInventoryItem(actor);
								end
							end
							ship.Team = CF.CPUTeam
							ship.Pos = Vector(self.landingZones[math.random(#self.landingZones)].X, -10)
							ship.AIMode = Actor.AIMODE_DELIVER
							MovableMan:AddActor(ship)

							self.enemyDropShips = self.enemyDropShips - 1
						end
					else
						-- Don't stop at zero dropships, just delay the enemy whenever they lose one
						self.enemyDropShips = self.enemyDropShips + 1
					end
				end
				self.reinforcementsNext = tonumber(activity.GS["Time"])
					+ self.interval
					+ math.ceil(actorCount[CF.CPUTeam] / math.sqrt(math.max(actorCount[CF.PlayerTeam], 1)))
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
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:craftEnteredOrbit(activity, orbitedCraft)
	if orbitedCraft:HasObjectInGroup("MissionBrain") then
		self.evacuated = true
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.brain = self.brain and self.brain.tag;
	saved.craft = self.craft and self.craft.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.brain = self.brain and MOHandle(self.brain);
	self.craft = self.craft and MOHandle(self.craft);
end

return mission;
