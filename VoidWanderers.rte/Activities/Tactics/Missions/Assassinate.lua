local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill the target's commander, an RPG brain on a random Commander point.
--				Fails if it reaches orbit aboard a craft.
--	Points:		Enemy<n>: unit points, LZ.
--				Assassinate<n>: Commander, where n is the set drawn from Enemy.
--	Events:		Infantry mines scale with the target's hostility. The commander may carry
--				a blueprint of the contractor or the target. Once a wounded enemy is alerted,
--				0-5 dropships of 2-3 units land at Enemy LZs one per interval; when they are
--				spent the blueprint is destroyed and, given open sky, a craft comes for the
--				commander. From difficulty 2, after a delay every second enemy hunts the
--				player. On the commander's death enemies die, gib or go berserk.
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

	local pointSetIndex = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Enemy");

	activity.missionHandler:DeployGenericMissionEnemies(pointSetIndex, "Enemy", self.missionTarget, Activity.TEAM_2, self.spawnRate);
	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Enemy", pointSetIndex, "LZ");
	activity.missionHandler:DeployInfantryMines(Activity.TEAM_2, math.min(-tonumber(activity.GS["Participant" .. self.missionTarget .. "Reputation"]) / (activity.constants.MaxDifficulty * activity.constants.ReputationPerDifficulty), 1) - 0.5);

	local cmndrpts = activity.missionPoints.getPointsArray(activity.Pts, "Assassinate", pointSetIndex, "Commander");
	local cpos = cmndrpts[math.random(#cmndrpts)];

	local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
	local brain = activity.spawning.makeRPGBrain(activity, faction, true, math.floor((diff + math.random()) * 12));

	if brain then
		brain.Team = Activity.TEAM_2;
		brain.Pos = cpos;
		brain.AIMode = Actor.AIMODE_SENTRY;
		MovableMan:AddActor(brain);
		self.brainHasIntel = math.random(activity.constants.MaxDifficulty) <= diff;

		if self.brainHasIntel then
			self.intelIsOurs = math.random(0, 1) == 0;
			brain:AddInventoryItem(activity.spawning.createBluePrint(activity, self.intelIsOurs and self.missionContractor or self.missionTarget));
		end

		self.brain = MOHandle(brain);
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
		FrameMan:ClearScreenText(Activity.PLAYER_1);
		local count = 0;

		--A brain aboard a craft is not among MovableMan's actors.
		local brain = self.brain and self.brain();
		brain = brain and not brain:IsDead() and brain or nil;
		local craft = self.craft and self.craft:actor();

		if brain then
			if craft then
				if craft:HasObjectInGroup(self.brain.tag) then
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
				else
					activity:AddObjectivePoint(
						"KILL",
						brain.AboveHUDPos,
						Activity.TEAM_1,
						GameActivity.ARROWDOWN
					);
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
			elseif brain.ClassName ~= "ACDropShip" and brain.ClassName ~= "ACRocket" then
				if not SceneMan:IsUnseen(brain.Pos.X, brain.Pos.Y, Activity.TEAM_1) then
					activity:AddObjectivePoint(
						"KILL",
						brain.AboveHUDPos,
						Activity.TEAM_1,
						GameActivity.ARROWDOWN
					);
				end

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

						brain.AIMode = Actor.AIMODE_GOTO;
						brain:ClearMovePath();
						brain:AddAIMOWaypoint(craft);
						brain:UpdateMovePath();
					end
				end
			end
		end

		if self.brainHasIntel and tonumber(activity.GS["Time"]) < self.missionStartTime + 5 then
			local message = "The enemy has some of " .. (self.intelIsOurs and "our" or "their") .. " classified information, see if you can't retrieve it.";
			FrameMan:SetScreenText(message, Activity.PLAYER_1, 0, 1000, true);
		end

		if not brain then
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
					print("The enemy has been alerted!");
					activity.soundHandler:MakeAlertSound(1);

					self.reinforcementsLast = tonumber(activity.GS["Time"]);
				end
			end
		end

		self.missionStatus = "COMMANDER ALIVE";

		if self.reinforcementsTriggered then
			if tonumber(activity.GS["Time"]) >= self.reinforcementsLast + self.interval then
				self.reinforcementsLast = tonumber(activity.GS["Time"]);
				if
					self.reinforcements > 0
					and #self.landingZones > 0
				then
					self.reinforcements = self.reinforcements - 1;

					local count = math.random(2, 3);
					local f = activity.factions.getPlayerFaction(activity, self.missionTarget);
					local ship = activity.spawning.makeActor(activity, activity.registry.factions[f].craft.class, activity.registry.factions[f].craft.preset, activity.registry.factions[f].craft.module);
					if ship then
						for i = 1, count do
							local actor = activity.spawning.makeUnit(activity, self.missionTarget);
							if actor then
								actor.Team = Activity.TEAM_2;
								ship:AddInventoryItem(actor);
							end
						end
						ship.Team = Activity.TEAM_2;
						ship.Pos = Vector(self.landingZones[math.random(#self.landingZones)].X, -10);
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
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player);
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true);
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
	if self.brain and orbitedCraft:HasObjectInGroup(self.brain.tag) then
		self.evacuated = true;
	end
end

function mission:save(activity, saved)
	saved.brain = self.brain and self.brain.tag;
	saved.craft = self.craft and self.craft.tag;
end

function mission:hydrate(activity)
	self.brain = self.brain and MOHandle(self.brain);
	self.craft = self.craft and MOHandle(self.craft);
end

return mission;
