local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill the target's commanders, a brain for each player on the
--				Commander points in order, all weaker than the first. Fails if one reaches orbit
--				aboard a craft.
--	Points:		Garrison<n>: Commander, unit points, LZ.
--	Events:		The first commander may carry a blueprint of the contractor or the target. Once
--				a wounded enemy raises the alarm, 1-6 dropships of 2-3 units land at Garrison LZs
--				one per interval, each unit going by coin flips to the alarm, the highest-ranking
--				commander left, the LZ and a random spot, in turn. After a longer delay about half
--				the enemies hunt the player, and that commander makes for an LZ; given open sky, a
--				craft comes for them. On the last commander's death enemies die, gib or go berserk.
-----------------------------------------------------------------------
function mission:create(activity)
	print("ASSASSINATE CREATE");

	local difficulty = self.difficulty;

	-- infantry mines are a terrible mechanic as implemented
	--local mineRate = math.max(0, -0.5 + difficulty / 6);
	--activity.missionHandler:DeployInfantryMines(Activity.TEAM_2, mineRate);

	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", self.missionTarget, Activity.TEAM_2, 0.2 + difficulty * 0.1);
	
	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "LZ");
	
	local commanderPosts = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "Commander");
	
	self.commanderHandles = activity.missionHandler:SpawnCommanders(self.missionTarget, commanderPosts, math.floor((difficulty + math.random()) * 12), Actor.AIMODE_SENTRY);
	self.brainHandle = self.commanderHandles[1];

	self.retaliationInitiated = false;

	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(96 - 12 * difficulty);
	self.reinforcementsRemaining = difficulty;

	self.counterAttackTimer = Timer();
	self.counterAttackTimer:SetSimTimeLimitS(480 - 60 * difficulty);
	self.counterAttackEnacted = false;

	self.evacuationTriggered = false;
	self.evacuationCraftHandle = nil;
	self.evacuationAccomplished = false;

	local brainHasIntel = math.random(activity.constants.MaxDifficulty) < difficulty;

	if brainHasIntel then
		local intelIsOurs = math.random(0, 1) == 0;
		local intel = intelIsOurs and self.missionContractor or self.missionTarget;
		local blueprint = activity.spawning.createBluePrint(activity, intel);
		self.brainHandle():AddInventoryItem(blueprint);
	end

	-- tragically, again, the base boxes are generally not generous enough to enclose the doors
	--local base = activity.sceneAreas.area(activity.sceneData, activity.sceneAreas.pointAreaName("Garrison", garrisonIndex, "Base"));

	for actor in MovableMan.AddedActors do
		local insideBase = true; -- base:IsInside(actor.Pos);

		if actor.ClassName == "ADoor" and insideBase then
			actor.Team = Activity.TEAM_2;
		end
	end
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		if not self.retaliationInitiated then
			for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
				if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) then
					if
						actor.Status == Actor.STABLE
						and actor.Health > 0
						and actor.WoundCount > 0
						and math.random(100) > actor.Health
					then
						self.retaliationInitiated = true;
						self.alarmPos = Vector(actor.Pos.X, actor.Pos.Y);
						self.reinforcementsTimer:Reset();
						self.counterAttackTimer:Reset();
						break;
					end
				end
			end end
		end

		-- tragically, the brain can sometimes be completey unreachable but alive, which makes things really confusing.
		-- the single alternative to giving up is to create an MO and then check every single UniqueID counting downward until we find it.
		-- TODO: everything related to the MOHandle.
		local livingHandles = {};

		for _, handle in ipairs(self.commanderHandles) do
			local commander = handle();

			if not handle.dead and not (commander and commander.Health <= 0) then
				table.insert(livingHandles, handle);
			end
		end

		self.status = #livingHandles > 1 and "COMMANDERS ALIVE: " .. #livingHandles or "COMMANDER ALIVE";

		if #livingHandles > 0 and self.brainHandle.tag ~= livingHandles[1].tag then
			self.brainHandle = livingHandles[1];
			self.evacuationTriggered = false;
		end

		local brain = self.brainHandle();
		local brainIsDead = #livingHandles == 0;

		if self.retaliationInitiated then
			if self.reinforcementsTimer:IsPastSimTimeLimit() then
				self.reinforcementsTimer:Reset();

				if self.reinforcementsRemaining > 0 then
					self.reinforcementsRemaining = self.reinforcementsRemaining - 1;

					local count = math.random(2, 3);
					local landingZone = self.landingZones[math.random(#self.landingZones)];
					local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
					local craftEntry = activity.registry.presets.Faction[faction].Craft;
					local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

					if craft then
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

								craft:AddInventoryItem(actor);
							end
						end
						
						craft.Pos = Vector(landingZone.X, -10);
						craft.Team = Activity.TEAM_2;
						craft.AIMode = Actor.AIMODE_DELIVER;
						MovableMan:AddActor(craft);
					end
				end
			end

			if not self.counterAttackEnacted and self.counterAttackTimer:IsPastSimTimeLimit() then
				self.counterAttackEnacted = true;

				activity.soundHandler:StartMusic(activity.constants.MusicTypes.MISSION_INTENSE);

				for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
					if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) then
						if math.random(0, 1) == 1 then
							activity.units.huntForActors(actor, Activity.TEAM_1);
						end
					end
				end end
			end
		end

		local craft = self.evacuationCraftHandle and self.evacuationCraftHandle:actor();

		if not brainIsDead and brain and not self.evacuationTriggered and self.counterAttackEnacted then
			self.evacuationTriggered = true;

			brain:ClearAIWaypoints();

			if craft then
				brain:AddAIMOWaypoint(craft);
			else
				brain:AddAISceneWaypoint(self.landingZones[math.random(#self.landingZones)]);
			end

			brain.AIMode = Actor.AIMODE_GOTO;
		end

		if not brainIsDead and brain and not craft and self.evacuationTriggered then
			local clearOverhead = 0 > SceneMan:CastObstacleRay(brain.Pos, Vector(0, -brain.Pos.Y), Vector(), Vector(), brain.ID, brain.Team, rte.airID, 10);
			
			if clearOverhead then
				local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
				local craftEntry = activity.registry.presets.Faction[faction].Craft;
				craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);
				craft.Pos = Vector(brain.Pos.X, -10);
				craft.Team = brain.Team;
				craft.AIMode = Actor.AIMODE_STAY;
				MovableMan:AddActor(craft);
				self.evacuationCraftHandle = MOHandle(craft);
				
				brain:ClearAIWaypoints();
				brain:AddAIMOWaypoint(craft);
				brain.AIMode = Actor.AIMODE_GOTO;
			end
		end

		if craft then
			if craft:HasObjectInGroup(self.brainHandle.tag) then
				craft.AIMode = Actor.AIMODE_RETURN;

				if craft.Status == Actor.STABLE then
					craft:CloseHatch();
				end
			elseif brain and not brainIsDead then
				activity.units.openHatchFor(craft, brain);
			end
		end

		if self.evacuationAccomplished then
			self.stage = activity.constants.MissionStages.FAILED;
			self.statusShowStart = tonumber(activity.gameState["Time"]);
			self.missionEndTime = tonumber(activity.gameState["Time"]);
		elseif brainIsDead then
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

			self.stage = activity.constants.MissionStages.COMPLETED;
			activity.missionHandler:GiveMissionRewards();
			self.statusShowStart = tonumber(activity.gameState["Time"]);
			self.missionEndTime = tonumber(activity.gameState["Time"]);
		end
	elseif self.stage == activity.constants.MissionStages.FAILED then
		self.status = "MISSION FAILED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.DEFEAT);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.gameState["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			activity.drawing.showScreenText(self.status);
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		self.status = "MISSION COMPLETED";

		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.VICTORY);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.gameState["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			activity.drawing.showScreenText(self.status);
		end

		if tonumber(activity.gameState["Time"]) < self.missionEndTime + 25 then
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
	if orbitedCraft:HasObjectInGroup(self.brainHandle.tag) then
		self.evacuationAccomplished = true;
	end
end

return mission;
