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
function mission.create(self)
	print("ASSASSINATE CREATE");

	-- Mission difficulty settings
	local diff = self.missionData["difficulty"];

	if diff == 1 then
		self.missionData["spawnRate"] = 0.30;
		self.missionData["reinforcements"] = 0;
		self.missionData["interval"] = 10;
		self.missionData["counterAttackDelay"] = 0;
	elseif diff == 2 then
		self.missionData["spawnRate"] = 0.40;
		self.missionData["reinforcements"] = 1;
		self.missionData["interval"] = 30;
		self.missionData["counterAttackDelay"] = 340;
	elseif diff == 3 then
		self.missionData["spawnRate"] = 0.50;
		self.missionData["reinforcements"] = 2;
		self.missionData["interval"] = 28;
		self.missionData["counterAttackDelay"] = 300;
	elseif diff == 4 then
		self.missionData["spawnRate"] = 0.60;
		self.missionData["reinforcements"] = 3;
		self.missionData["interval"] = 26;
		self.missionData["counterAttackDelay"] = 260;
	elseif diff == 5 then
		self.missionData["spawnRate"] = 0.70;
		self.missionData["reinforcements"] = 4;
		self.missionData["interval"] = 24;
		self.missionData["counterAttackDelay"] = 220;
	elseif diff == 6 then
		self.missionData["spawnRate"] = 0.80;
		self.missionData["reinforcements"] = 5;
		self.missionData["interval"] = 22;
		self.missionData["counterAttackDelay"] = 180;
	end

	local pointSetIndex = CF.GetRandomMissionPointsSet(self.Pts, "Enemy");

	-- Use generic enemy set
	self:DeployGenericMissionEnemies(pointSetIndex, "Enemy", self.missionData["missionTarget"], CF.CPUTeam, self.missionData["spawnRate"]);
	-- Get LZs
	self.missionData["landingZones"] = CF.GetPointsArray(self.Pts, "Enemy", pointSetIndex, "LZ");
	-- Get base
	self:ObtainBaseBoxes("Enemy", pointSetIndex);
	-- Deploy mines
	self:DeployInfantryMines(CF.CPUTeam, math.min(-tonumber(self.GS["Participant" .. self.missionData["missionTarget"] .. "Reputation"]) / (CF.MaxDifficulty * CF.ReputationPerDifficulty), 1) - 0.5);

	-- Spawn commander
	local cmndrpts = CF.GetPointsArray(self.Pts, "Assassinate", pointSetIndex, "Commander");
	local cpos = cmndrpts[math.random(#cmndrpts)];

	local faction = CF.GetPlayerFaction(self.GS, self.missionData["missionTarget"]);
	local brain = CF.MakeRPGBrain(faction, true, math.floor((diff + math.random()) * 12));

	if brain then
		brain.Team = CF.CPUTeam;
		brain.Pos = cpos;
		brain.AIMode = Actor.AIMODE_SENTRY;
		MovableMan:AddActor(brain);
		self.missionData["brainHasIntel"] = math.random(CF.MaxDifficulty) <= diff;

		if self.missionData["brainHasIntel"] then
			self.missionData["intelIsOurs"] = math.random(0, 1) == 0;
			brain:AddInventoryItem(CF.CreateBluePrint(self.GS, self.missionData["intelIsOurs"] and self.missionData["missionContractor"] or self.missionData["missionTarget"]));
		end

		self.missionData["brain"] = MOHandle(brain);
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = CF.CPUTeam;
		end
	end

	self.missionData["craft"] = nil;
	self.missionData["craftCheckTime"] = tonumber(self.GS["Time"]);

	self.missionData["reinforcementsTriggered"] = false;
	self.missionData["reinforcementsLast"] = 0;
	self.missionData["counterAttackTriggered"] = false;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission.update(self)
	if self.missionData["stage"] == CF.MissionStages.ACTIVE then
		FrameMan:ClearScreenText(Activity.PLAYER_1);
		local count = 0;

		--A brain aboard a craft is not among MovableMan's actors.
		local brain = self.missionData["brain"] and self.missionData["brain"]();
		brain = brain and not brain:IsDead() and brain or nil;
		local craft = self.missionData["craft"] and self.missionData["craft"]:actor();

		-- Start checking for victory only when all units were spawned
		if brain then
			if craft then
				if craft:HasObjectInGroup(self.missionData["brain"].tag) then
					if craft.Status == Actor.STABLE then
						craft:CloseHatch()
					end
					craft.AIMode = Actor.AIMODE_RETURN
					self:AddObjectivePoint(
						"DESTROY!",
						craft.AboveHUDPos,
						CF.PlayerTeam,
						GameActivity.ARROWDOWN
					)
				else
					self:AddObjectivePoint(
						"KILL",
						brain.AboveHUDPos,
						CF.PlayerTeam,
						GameActivity.ARROWDOWN
					)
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
			elseif brain.ClassName ~= "ACDropShip" and brain.ClassName ~= "ACRocket" then
				if not SceneMan:IsUnseen(brain.Pos.X, brain.Pos.Y, CF.PlayerTeam) then
					self:AddObjectivePoint(
						"KILL",
						brain.AboveHUDPos,
						CF.PlayerTeam,
						GameActivity.ARROWDOWN
					)
				end

				if
					self.missionData["reinforcementsTriggered"]
					and tonumber(self.GS["Time"]) >= self.missionData["reinforcementsLast"] + self.missionData["interval"]
				then
					if self.missionData["reinforcements"] == 0 then
						self.missionData["reinforcements"] = -1

						if brain:HasObject("Blueprint") then
							brain:RemoveInventoryItem("Blueprint")
							print("The enemy has destroyed the evidence!")
						end

						if brain.AIMode ~= Actor.AIMODE_GOTO and CF.CountActors(CF.CPUTeam) == 0 then
							print("The enemy is making a run for it!")
							brain.AIMode = Actor.AIMODE_GOTO
							brain:ClearMovePath()
							brain:AddAISceneWaypoint(
								SceneMan:MovePointToGround(Vector(brain.Pos.X, 0), 0, 10)
									- Vector(0, brain.Radius)
							)
							brain:UpdateMovePath()
						end
					end
				end

				if
					not self.missionData["craft"]
					and self.missionData["reinforcements"] < 0
					and self.missionData["craftCheckTime"] < tonumber(self.GS["Time"])
				then
					self.missionData["craftCheckTime"] = tonumber(self.GS["Time"]) + 3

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
						local f = CF.GetPlayerFaction(self.GS, self.missionData["missionTarget"])
						craft = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
						craft.Pos = Vector(brain.Pos.X, -10)
						craft.Team = brain.Team
						craft.AIMode = Actor.AIMODE_STAY
						MovableMan:AddActor(craft)
						self.missionData["craft"] = MOHandle(craft);

						brain.AIMode = Actor.AIMODE_GOTO
						brain:ClearMovePath()
						brain:AddAIMOWaypoint(craft)
						brain:UpdateMovePath()
					end
				end
			end
		end

		if self.missionData["brainHasIntel"] and tonumber(self.GS["Time"]) < self.missionData["missionStartTime"] + 5 then
			local message = "The enemy has some of " .. (self.missionData["intelIsOurs"] and "our" or "their") .. " classified information, see if you can't retrieve it.";
			FrameMan:SetScreenText(message, Activity.PLAYER_1, 0, 1000, true);
		end

		if not brain then
			if self.missionData["evacuated"] then
				self.missionData["stage"] = CF.MissionStages.FAILED
			else
				self.missionData["stage"] = CF.MissionStages.COMPLETED
				self:GiveMissionRewards()

				for actor in MovableMan.Actors do
					if actor.Team == CF.CPUTeam then
						if math.random(actor.MaxHealth * 1.5) > actor.Health then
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
							CF.HuntForActors(actor, Activity.NOTEAM)
						end
					end
				end
			end

			self.missionData["statusShowStart"] = tonumber(self.GS["Time"])
			self.missionData["missionEndTime"] = tonumber(self.GS["Time"])
		end

		-- Trigger reinforcements
		for actor in MovableMan.Actors do
			if actor.Team == CF.CPUTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				if
					not self.missionData["reinforcementsTriggered"]
					and actor.Status == Actor.STABLE
					and actor.Health > 0
					and actor.WoundCount > 0
					and math.random(100) > actor.Health
				then
					self.missionData["reinforcementsTriggered"] = true
					print("The enemy has been alerted!")
					self:MakeAlertSound(1)

					self.missionData["reinforcementsLast"] = tonumber(self.GS["Time"])
				end
			end
		end

		self.missionData["missionStatus"] = "COMMANDER ALIVE"

		-- Send reinforcements if available
		if self.missionData["reinforcementsTriggered"] then
			if tonumber(self.GS["Time"]) >= self.missionData["reinforcementsLast"] + self.missionData["interval"] then
				self.missionData["reinforcementsLast"] = tonumber(self.GS["Time"])
				if
					self.missionData["reinforcements"] > 0
					and #self.missionData["landingZones"] > 0
				then
					self.missionData["reinforcements"] = self.missionData["reinforcements"] - 1

					local count = math.random(2, 3)
					local f = CF.GetPlayerFaction(self.GS, self.missionData["missionTarget"])
					local ship = CF.MakeActor(CF.CraftClasses[f], CF.CraftPresets[f], CF.CraftModules[f])
					if ship then
						for i = 1, count do
							local actor = CF.MakeUnit(self.GS, self.missionData["missionTarget"])
							if actor then
								actor.Team = CF.CPUTeam;
								ship:AddInventoryItem(actor)
							end
						end
						ship.Team = CF.CPUTeam
						ship.Pos = Vector(self.missionData["landingZones"][math.random(#self.missionData["landingZones"])].X, -10)
						ship.AIMode = Actor.AIMODE_DELIVER
						MovableMan:AddActor(ship)
					end
				end
			end
			--[[
			if tonumber(self.GS["Time"]) < self.missionData["reinforcementsLast"] + self.missionData["interval"] and tonumber(self.GS["Time"]) % 3 == 0 then
				self:MakeAlertSound()
			end
			]]
			--
		end

		-- Trigger 'counterattack', send every second actor to attack player troops
		if
			not self.missionData["counterAttackTriggered"]
			and self.missionData["counterAttackDelay"] > 0
			and tonumber(self.GS["Time"]) >= self.missionData["missionStartTime"] + self.missionData["counterAttackDelay"]
		then
			self.missionData["counterAttackTriggered"] = true
			print("COUNTERATTACK!")
			self:StartMusic(CF.MusicTypes.MISSION_INTENSE)

			local count = 0

			for actor in MovableMan.Actors do
				if actor.Team == CF.CPUTeam and not CF.IsBrain(actor) then
					count = count + 1

					if count % 2 == 0 then
						CF.HuntForActors(actor, CF.PlayerTeam)
					end
				end
			end
		end
	elseif self.missionData["stage"] == CF.MissionStages.FAILED then
		self.missionData["missionStatus"] = "MISSION FAILED"

		if not self.missionData["endMusicPlayed"] then
			self:StartMusic(CF.MusicTypes.DEFEAT)
			self.missionData["endMusicPlayed"] = true
		end

		if tonumber(self.GS["Time"]) < self.missionData["statusShowStart"] + CF.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player)
				FrameMan:SetScreenText(self.missionData["missionStatus"], player, 0, 1000, true)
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
				FrameMan:ClearScreenText(player)
				FrameMan:SetScreenText(self.missionData["missionStatus"], player, 0, 1000, true)
			end
		end

		if tonumber(self.GS["Time"]) < self.missionData["missionEndTime"] + 25 then
			for actor in MovableMan.Actors do
				if actor.Team == CF.CPUTeam and math.random() < 0.1 then
					actor:GetController():SetState(Controller.WEAPON_FIRE, true)
					if actor.AIMode == Actor.AIMODE_SENTRY then
						actor.AIMode = Actor.AIMODE_PATROL
					end
				end
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission.craftEnteredOrbit(self, orbitedCraft)
	if self.missionData["brain"] and orbitedCraft:HasObjectInGroup(self.missionData["brain"].tag) then
		self.missionData["evacuated"] = true;
	end
end

return mission;
