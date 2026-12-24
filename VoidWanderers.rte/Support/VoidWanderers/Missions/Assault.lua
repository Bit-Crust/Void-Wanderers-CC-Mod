local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill every enemy AHuman and ACrab on the scene.
--	Points:		Garrison<n>: unit points, LZ.
--	Events:		Once a wounded enemy raises the alarm, 1-6 dropships of 2-3 units land at
--				Garrison LZs one per interval, each unit going by coin flips to the alarm, the
--				LZ and a random spot, in turn. After a longer delay about half the enemies hunt
--				the player.
-----------------------------------------------------------------------
function mission:create(activity)
	print("ASSAULT CREATE");
	
	local difficulty = self.difficulty;

	-- infantry mines are a terrible mechanic as implemented
	--local mineRate = math.max(0, -0.5 + difficulty / 6);
	--activity.missionHandler:DeployInfantryMines(Activity.TEAM_2, mineRate);

	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", self.missionTarget, Activity.TEAM_2, 0.22 + difficulty * 0.13);
	
	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "LZ");
	
	self.retaliationInitiated = false;

	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(108 - 12 * difficulty);
	self.reinforcementsRemaining = difficulty;

	self.counterAttackTimer = Timer();
	self.counterAttackTimer:SetSimTimeLimitS(540 - 60 * difficulty);
	self.counterAttackEnacted = false;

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
		local count = 0;
		
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) then
				count = count + 1;

				if 
					not self.retaliationInitiated 
					and actor.Status == Actor.STABLE
					and actor.Health > 0
					and actor.WoundCount > 0
					and math.random(100) > actor.Health
				then
					self.retaliationInitiated = true;
					self.alarmPos = Vector(actor.Pos.X, actor.Pos.Y);
					self.reinforcementsTimer:Reset();
					self.counterAttackTimer:Reset();
				end
			end
		end end

		if self.retaliationInitiated then
			if self.reinforcementsTimer:IsPastSimTimeLimit() then
				self.reinforcementsTimer:Reset();

				if self.reinforcementsRemaining > 0 then
					self.reinforcementsRemaining = self.reinforcementsRemaining - 1;

					local count = math.random(2, 3);
					local landingZone = self.landingZones[math.random(#self.landingZones)];
					local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
					local ship = activity.spawning.makeActor(activity, activity.registry.presets.Faction[faction].Craft.class, activity.registry.presets.Faction[faction].Craft.preset, activity.registry.presets.Faction[faction].Craft.module);

					if ship then
						for i = 1, count do
							local actor = activity.spawning.makeUnit(activity, self.missionTarget);

							if actor then
								actor.Team = Activity.TEAM_2;

								local waypoints = {};

								if self.alarmPos and math.random() < 0.5 then
									table.insert(waypoints, self.alarmPos);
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

						ship.Pos = Vector(landingZone.X, -20);
						ship.Team = Activity.TEAM_2;
						ship.AIMode = Actor.AIMODE_DELIVER;
						MovableMan:AddActor(ship);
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

		self.status = "Enemies left: " .. tostring(count);

		if count == 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;
			self.statusShowStart = tonumber(activity.gameState["Time"]);
			self.missionEndTime = tonumber(activity.gameState["Time"]);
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
	end
end

return mission;
