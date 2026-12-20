local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill the target's commanders, an RPG brain for each player on the
--				Commander points in order, all weaker than the first. Fails if one reaches orbit
--				aboard a craft.
--	Points:		Garrison<n>: Commander, unit points, LZ.
--	Events:		Infantry mines scale with the target's hostility. The first commander may carry
--				a blueprint of the contractor or the target. Once a wounded enemy is alerted,
--				0-5 dropships of 2-3 units land at Garrison LZs one per interval, each unit going by coin flips to the first alarm, the first
--				commander, the LZ and a random spot, in turn; when they are
--				spent the blueprint is destroyed and, given open sky, a craft comes for the
--				highest-ranking commander left. From difficulty 2, after a delay every second enemy hunts the
--				player. On the last commander's death enemies die, gib or go berserk.
-----------------------------------------------------------------------
function mission:create(activity)
	print("ASSASSINATE CREATE");

	local diff = self.difficulty;

	if diff == 1 then
		self.spawnRate = 0.30;
		self.reinforcements = 0;
		self.interval = 10;
		self.counterAttackDelay = 0;
	elseif diff == 2 then
		self.spawnRate = 0.40;
		self.reinforcements = 1;
		self.interval = 30;
		self.counterAttackDelay = 340;
	elseif diff == 3 then
		self.spawnRate = 0.50;
		self.reinforcements = 2;
		self.interval = 28;
		self.counterAttackDelay = 300;
	elseif diff == 4 then
		self.spawnRate = 0.60;
		self.reinforcements = 3;
		self.interval = 26;
		self.counterAttackDelay = 260;
	elseif diff == 5 then
		self.spawnRate = 0.70;
		self.reinforcements = 4;
		self.interval = 24;
		self.counterAttackDelay = 220;
	elseif diff == 6 then
		self.spawnRate = 0.80;
		self.reinforcements = 5;
		self.interval = 22;
		self.counterAttackDelay = 180;
	end

	local pointSetIndex = self.pointSets.Garrison;

	activity.missionHandler:DeployGenericMissionEnemies(pointSetIndex, "Garrison", self.missionTarget, Activity.TEAM_2, self.spawnRate);
	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Garrison", pointSetIndex, "LZ");
	activity.missionHandler:DeployInfantryMines(Activity.TEAM_2, math.min(-tonumber(activity.GS["Participant" .. self.missionTarget .. "Reputation"]) / (activity.constants.MaxDifficulty * activity.constants.ReputationPerDifficulty), 1) - 0.5);

	local cmndrpts = activity.missionPoints.getPointsArray(activity.Pts, "Garrison", pointSetIndex, "Commander");
	self.commanders = activity.missionHandler:SpawnCommanders(self.missionTarget, cmndrpts, math.floor((diff + math.random()) * 12), Actor.AIMODE_SENTRY);

	if #self.commanders > 0 then
		self.brainHasIntel = math.random(activity.constants.MaxDifficulty) <= diff;

		if self.brainHasIntel then
			self.intelIsOurs = math.random(0, 1) == 0;
			self.commanders[1]():AddInventoryItem(activity.spawning.createBluePrint(activity, self.intelIsOurs and self.missionContractor or self.missionTarget));
		end
	end

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end

	self.craft = nil;
	self.craftCheckTime = tonumber(activity.GS["Time"]);

	self.reinforcementsTriggered = false;
	self.reinforcementsLast = 0;
	self.counterAttackTriggered = false;
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;

		activity.missionHandler:RemoveDeadCommanders(self.commanders);

		local craft = self.craft and self.craft:actor();
		local brain = self.commanders[1] and self.commanders[1]:actor();
		local commanderAboard = false;

		for i, handle in ipairs(self.commanders) do
			local commander = handle:actor();

			if craft and craft:HasObjectInGroup(handle.tag) then
				commanderAboard = true;
			elseif commander and (craft and i == 1 or not SceneMan:IsUnseen(commander.Pos.X, commander.Pos.Y, Activity.TEAM_1)) then
				activity:AddObjectivePoint(
					"KILL",
					commander.AboveHUDPos,
					Activity.TEAM_1,
					GameActivity.ARROWDOWN
				);
			end
		end

		if #self.commanders > 0 then
			if craft then
				if commanderAboard then
					if craft.Status == Actor.STABLE then
						craft:CloseHatch();
					end
					craft.AIMode = Actor.AIMODE_RETURN;
					activity:AddObjectivePoint(
						"DESTROY!",
						craft.AboveHUDPos,
						Activity.TEAM_1,
						GameActivity.ARROWDOWN
					);
				elseif brain then
					if self.craftPassenger ~= self.commanders[1].tag then
						self.craftPassenger = self.commanders[1].tag;
						brain.AIMode = Actor.AIMODE_GOTO;
						brain:ClearMovePath();
						brain:AddAIMOWaypoint(craft);
						brain:UpdateMovePath();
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
						craft:OpenHatch();
					end
				end
			elseif brain then
				if
					self.reinforcementsTriggered
					and tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval
				then
					if self.reinforcements == 0 then
						self.reinforcements = -1;

						if brain:HasObject("Blueprint") then
							brain:RemoveInventoryItem("Blueprint");
							print("The enemy has destroyed the evidence!");
						end

						if brain.AIMode ~= Actor.AIMODE_GOTO and activity.units.countActors(Activity.TEAM_2) == 0 then
							print("The enemy is making a run for it!");
							brain.AIMode = Actor.AIMODE_GOTO;
							brain:ClearMovePath();
							brain:AddAISceneWaypoint(
								SceneMan:MovePointToGround(Vector(brain.Pos.X, 0), 0, 10)
									- Vector(0, brain.Radius)
							);
							brain:UpdateMovePath();
						end
					end
				end

				if
					not self.craft
					and self.reinforcements < 0
					and self.craftCheckTime < tonumber(activity.GS["Time"])
				then
					self.craftCheckTime = tonumber(activity.GS["Time"]) + 3;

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
						local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
						craft = activity.spawning.makeActor(activity, activity.registry.factions[f].craft.class, activity.registry.factions[f].craft.preset, activity.registry.factions[f].craft.module);
						craft.Pos = Vector(brain.Pos.X, -10);
						craft.Team = brain.Team;
						craft.AIMode = Actor.AIMODE_STAY;
						MovableMan:AddActor(craft);
						self.craft = MOHandle(craft);
					end
				end
			end
		end

		if self.brainHasIntel and tonumber(activity.GS["Time"]) < self.missionStartTime + 5 then
			local message = "The enemy has some of " .. (self.intelIsOurs and "our" or "their") .. " classified information, see if you can't retrieve it.";
			activity.drawing.showScreenText(message);
		end

		if self.evacuated or #self.commanders == 0 then
			if self.evacuated then
				self.stage = activity.constants.MissionStages.FAILED;
			else
				self.stage = activity.constants.MissionStages.COMPLETED;
				activity.missionHandler:GiveMissionRewards();

				for actor in MovableMan.Actors do
					if actor.Team == Activity.TEAM_2 then
						if math.random(actor.MaxHealth * 1.5) > actor.Health then
							if math.random() < 0.5 then
								if math.random() < 0.5 and IsAHuman(actor) and ToAHuman(actor).Head then
									ToAHuman(actor).Head:GibThis();
								else
									actor:GibThis();
								end
							else
								actor.Health = 0;
							end
						else
							activity.units.huntForActors(actor, Activity.NOTEAM);
						end
					end
				end
			end

			self.statusShowStart = tonumber(activity.GS["Time"]);
			self.missionEndTime = tonumber(activity.GS["Time"]);
		end

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				if
					not self.reinforcementsTriggered
					and actor.Status == Actor.STABLE
					and actor.Health > 0
					and actor.WoundCount > 0
					and math.random(100) > actor.Health
				then
					self.reinforcementsTriggered = true;
					self.alarmPos = Vector(actor.Pos.X, actor.Pos.Y);
					print("The enemy has been alerted!");
					activity.soundHandler:MakeAlertSound(1);

					self.reinforcementsLast = tonumber(activity.GS["Time"]);
				end
			end
		end

		self.missionStatus = #self.commanders > 1 and "COMMANDERS ALIVE: " .. #self.commanders or "COMMANDER ALIVE";

		if self.reinforcementsTriggered then
			if tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval then
				self.reinforcementsLast = tonumber(activity.GS["Time"]);
				if
					self.reinforcements > 0
					and #self.landingZones > 0
				then
					self.reinforcements = self.reinforcements - 1;

					local count = math.random(2, 3);
					local landingZone = self.landingZones[math.random(#self.landingZones)];
					local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
					local ship = activity.spawning.makeActor(activity, activity.registry.factions[f].craft.class, activity.registry.factions[f].craft.preset, activity.registry.factions[f].craft.module);
					if ship then
						for i = 1, count do
							local actor = activity.spawning.makeUnit(activity, self.missionTarget);
							if actor then
								actor.Team = Activity.TEAM_2;

								local waypoints = {};

								if self.alarmPos and math.random() < 0.5 then
									table.insert(waypoints, self.alarmPos);
								end

								if brain and math.random() < 0.5 then
									table.insert(waypoints, brain.Pos);
								end

								if math.random() < 0.5 then
									table.insert(waypoints, landingZone);
								end

								if math.random() < 0.5 then
									table.insert(waypoints, SceneMan:MovePointToGround(Vector(math.random(0, SceneMan.SceneWidth - 1), 0), 0, 10));
								end

								if #waypoints > 0 then
									actor.AIMode = Actor.AIMODE_GOTO;

									for _, waypoint in ipairs(waypoints) do
										actor:AddAISceneWaypoint(waypoint);
									end
								end

								ship:AddInventoryItem(actor);
							end
						end
						ship.Team = Activity.TEAM_2;
						ship.Pos = Vector(landingZone.X, -10);
						ship.AIMode = Actor.AIMODE_DELIVER;
						MovableMan:AddActor(ship);
					end
				end
			end
		end

		if
			not self.counterAttackTriggered
			and self.counterAttackDelay > 0
			and tonumber(activity.GS["Time"]) >= self.missionStartTime + self.counterAttackDelay
		then
			self.counterAttackTriggered = true;
			print("COUNTERATTACK!");
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.MISSION_INTENSE);

			local count = 0;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and not activity.units.isAnyBrain(actor) then
					count = count + 1;

					if count % 2 == 0 then
						activity.units.huntForActors(actor, Activity.TEAM_1);
					end
				end
			end
		end
	elseif self.stage == activity.constants.MissionStages.FAILED then
		self.missionStatus = "MISSION FAILED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.DEFEAT);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			activity.drawing.showScreenText(self.missionStatus);
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		self.missionStatus = "MISSION COMPLETED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.VICTORY);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			activity.drawing.showScreenText(self.missionStatus);
		end

		if tonumber(activity.GS["Time"]) < self.missionEndTime + 25 then
			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and math.random() < 0.1 then
					actor:GetController():SetState(Controller.WEAPON_FIRE, true);
					if actor.AIMode == Actor.AIMODE_SENTRY then
						actor.AIMode = Actor.AIMODE_PATROL;
					end
				end
			end
		end
	end
end

function mission:craftEnteredOrbit(activity, orbitedCraft)
	for _, commander in ipairs(self.commanders) do
		if orbitedCraft:HasObjectInGroup(commander.tag) then
			self.evacuated = true;
		end
	end
end

function mission:save(activity, saved)
	saved.commanders = {};

	for i, commander in ipairs(self.commanders) do
		saved.commanders[i] = commander.tag;
	end

	saved.craft = self.craft and self.craft.tag;
end

function mission:hydrate(activity)
	for i, tag in ipairs(self.commanders) do
		self.commanders[i] = MOHandle(tag);
	end

	self.craft = self.craft and MOHandle(self.craft);
end

return mission;
