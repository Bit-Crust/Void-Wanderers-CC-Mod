local mission = {};

-----------------------------------------------------------------------
function mission:create(activity)
	print("EVACUATE CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;
	
	if diff == 1 then
		self.spawnRate = 0.25;
		self.spawnUnitCount = 1;
		self.enemyDropShips = 1;
		self.interval = 24;
	elseif diff == 2 then
		self.spawnRate = 0.30;
		self.spawnUnitCount = 2;
		self.enemyDropShips = 1;
		self.interval = 22;
	elseif diff == 3 then
		self.spawnRate = 0.35;
		self.spawnUnitCount = 3;
		self.enemyDropShips = 1;
		self.interval = 20;
	elseif diff == 4 then
		self.spawnRate = 0.40;
		self.spawnUnitCount = 3;
		self.enemyDropShips = 1;
		self.interval = 18;
	elseif diff == 5 then
		self.spawnRate = 0.45;
		self.spawnUnitCount = 3;
		self.enemyDropShips = 2;
		self.interval = 17;
	elseif diff == 6 then
		self.spawnRate = 0.50;
		self.spawnUnitCount = 4;
		self.enemyDropShips = 2;
		self.interval = 16;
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

	activity.missionHandler:DeployGenericMissionEnemies(
		set,
		"Enemy",
		self.missionContractor,
		activity.constants.PlayerTeam,
		self.spawnRate
	);

	-- Spawn commander
	local cmndrpts = activity.missionPoints.getPointsArray(activity.Pts, "Assassinate", set, "Commander");
	local cpos = cmndrpts[math.random(#cmndrpts)];

	local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
	local brain = activity.spawning.makeBrain(activity, faction, false);

	if brain then
		brain.Pos = cpos;
		brain.Team = activity.constants.PlayerTeam;
		MovableMan:AddActor(brain);
		activity.units.setAlly(brain, true);
		brain:AddToGroup("MissionBrain");
		brain:RemoveFromGroup("Brains");

		local weaps = activity.factions.makeListOfMostPowerfulWeapons(activity,
			faction,
			activity.constants.WeaponTypes.PISTOL,
			activity.constants.ReputationPerDifficulty * self.difficulty
		);
		if weaps then
			local f = weaps[1]["Faction"];
			local weapon = activity.spawning.makeItem(
				activity.registry.ItmClasses[f][weaps[1]["Item"]],
				activity.registry.ItmPresets[f][weaps[1]["Item"]],
				activity.registry.ItmModules[f][weaps[1]["Item"]]
			);
			if weapon then
				brain:AddInventoryItem(weapon);
			end
		end

		brain.AIMode = Actor.AIMODE_GOTO;
		local lzs = activity.selection.randomSampleOfList(
			activity.missionPoints.getPointsArray(activity.Pts, "Deploy", activity.MissionDeploySet, "PlayerLZ"),
			Activity.MAXPLAYERCOUNT
		);
		brain:AddAISceneWaypoint(lzs[math.random(#lzs)]);
		self.brain = MOHandle(brain);
	else
		error("Can't create brain");
	end

	self.craftCheckTime = tonumber(activity.GS["Time"]) + 10;
	self.reinforcementsNext = tonumber(activity.GS["Time"]);
	self.craft = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;

		local brain = self.brain and self.brain:actor();
		local craft = self.craft and self.craft:actor();

		if brain and brain:HasObjectInGroup("MissionBrain") then
			if craft then
				if craft:HasObjectInGroup("MissionBrain") then
					craft.AIMode = Actor.AIMODE_RETURN;
					activity:AddObjectivePoint(
						"EVACUATE",
						brain.AboveHUDPos,
						activity.constants.PlayerTeam,
						GameActivity.ARROWUP
					);
					if
						craft.InventorySize > 1
						and not craft:Inventory():HasObjectInGroup("MissionBrain")
					then
						craft:OpenHatch();
					elseif craft.Status == Actor.STABLE then
						craft:CloseHatch();
					end
				else
					activity:AddObjectivePoint(
						"BOARD SHIP",
						brain.AboveHUDPos,
						activity.constants.PlayerTeam,
						GameActivity.ARROWUP
					);
					if activity.units.isAlly(brain) and brain.AIMode ~= Actor.AIMODE_GOTO then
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
			elseif brain.ClassName ~= "ACDropShip" and brain.ClassName ~= "ACRocket" then -- Maybe this check isn't needed?
				activity:AddObjectivePoint("EVACUATE", brain.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
				if self.craft then
					-- Craft is defined but not an actor - that means it has been destroyed, so delay the next one
					self.craftCheckTime = tonumber(activity.GS["Time"]) + 10;
				end
				self.craft = nil;
				if self.craftCheckTime < tonumber(activity.GS["Time"]) then
					self.craftCheckTime = tonumber(activity.GS["Time"]) + 2;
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
						local f = activity.factions.getPlayerFaction(activity, self.missionContractor);
						craft = activity.spawning.makeActor(activity, activity.registry.CraftClasses[f], activity.registry.CraftPresets[f], activity.registry.CraftModules[f])
							or CreateACDropShip("Dropship MK1", "Base.rte");
						craft.Pos = Vector(brain.Pos.X, -10);
						craft.Team = brain.Team;
						craft.AIMode = Actor.AIMODE_STAY;
						MovableMan:AddActor(craft);
						self.craft = MOHandle(craft);
						activity.units.setAlly(craft, true);

						brain.AIMode = Actor.AIMODE_SENTRY;
						-- Stop following the brain, let it board the ship in peace
						if activity.units.isAlly(brain) then
							for actor in MovableMan.Actors do
								if
									activity.units.isAlly(actor)
									and actor.MOMoveTarget
									and actor.MOMoveTarget.ID == brain.ID
								then
									actor.AIMode = Actor.AIMODE_SENTRY;
								end
							end
						end
					end
				end
			end
			if activity.units.isAlly(brain) then
				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if activity:PlayerActive(player) and activity:PlayerHuman(player) then
						local savior = activity:GetControlledActor(player); -- or MovableMan:GetClosestTeamActor(brain.Team, player, brain.Pos, 20 + brain.IndividualRadius, Vector(), brain)
						if
							savior
							and SceneMan:ShortestDistance(savior.Pos, brain.Pos, true).Magnitude < 1 + brain.IndividualRadius + savior.IndividualRadius
							and activity.units.isCommander(savior)
						then
							print("Sir, we must hurry! The enemy are increasing their reinforcements...");
							self.interval = math.ceil(self.interval * 0.66);
							self.reinforcementsNext = self.reinforcementsNext
								- self.interval;
							brain.AIMode = Actor.AIMODE_SENTRY;
							activity.units.setAlly(brain, false);
							activity:SwitchToActor(brain, player, savior.Team);
							break;
						end
					end
				end
			end
		else
			for actor in MovableMan.Actors do
				if actor:HasObjectInGroup("MissionBrain") then
					self.brain = MOHandle(actor);
					brain = actor;
					break;
				end
			end
		end
		if not brain then
			if self.evacuated then
				activity.missionHandler:GiveMissionRewards();
				self.stage = activity.constants.MissionStages.COMPLETED;
			else
				for actor in MovableMan.Actors do
					if activity.units.isAlly(actor) then
						if actor.ClassName == "ACDropShip" then
							actor.Health = 0;
						elseif math.random() * actor.MaxHealth * 1.5 > actor.Health then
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
							-- The rest will scatter
							activity.units.huntForActors(actor, Activity.NOTEAM);
						end
					end
				end
				self.stage = activity.constants.MissionStages.FAILED;
			end
			self.brain = nil;
			-- Remember when we started showing misison status message
			self.statusShowStart = tonumber(activity.GS["Time"]);
			self.missionEndTime = tonumber(activity.GS["Time"]);
		else
			self.missionStatus = "COMMANDER ALIVE";

			if tonumber(activity.GS["Time"]) >= self.reinforcementsNext then
				local actorCount = { [activity.constants.PlayerTeam] = 0, [activity.constants.CPUTeam] = 0 };
				for actor in MovableMan.Actors do
					if actor.ID ~= brain.ID then
						if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
							if actor.Team == activity.constants.CPUTeam then
								actorCount[activity.constants.CPUTeam] = actorCount[activity.constants.CPUTeam] + 1;
								if actor.AIMode ~= Actor.AIMODE_GOTO then
									activity.units.hunt(actor, { brain });
								end
							elseif actor.Team == activity.constants.PlayerTeam then
								actorCount[activity.constants.PlayerTeam] = actorCount[activity.constants.PlayerTeam] + 1;
								if
									self.craft == nil
									and activity.units.isAlly(actor)
									and actor.AIMode ~= Actor.AIMODE_GOTO
									and SceneMan
										:ShortestDistance(actor.Pos, brain.Pos, true)
										:MagnitudeIsLessThan(50)
								then
									activity.units.hunt(actor, { brain });
								end
							end
						elseif actor.ClassName == "ACDropShip" or actor.ClassName == "ACRocket" then
							if actor.Team == activity.constants.CPUTeam then
								actorCount[activity.constants.CPUTeam] = actorCount[activity.constants.CPUTeam] + actor.InventorySize;
							elseif actor.Team == activity.constants.PlayerTeam then
								actorCount[activity.constants.PlayerTeam] = actorCount[activity.constants.PlayerTeam] + actor.InventorySize;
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
						);
						local f = activity.factions.getPlayerFaction(activity, self.missionTarget);

						local ship = activity.spawning.makeActor(activity, activity.registry.CraftClasses[f], activity.registry.CraftPresets[f], activity.registry.CraftModules[f]);
						if ship then
							for i = 1, count do
								local actor = activity.spawning.makeUnit(activity, self.missionTarget);

								if actor then
									actor.Team = activity.constants.CPUTeam;

									if actor.AIMode == Actor.AIMODE_BRAINHUNT then
										activity.units.hunt(actor, { brain });
									end

									if i == self.spawnUnitCount and math.random() < 0.5 then
										actor:AddInventoryItem(CreateTDExplosive("Timed Explosive"));
									end

									actorCount[activity.constants.CPUTeam] = actorCount[activity.constants.CPUTeam] + 1;
									ship:AddInventoryItem(actor);
								end
							end
							ship.Team = activity.constants.CPUTeam;
							ship.Pos = Vector(self.landingZones[math.random(#self.landingZones)].X, -10);
							ship.AIMode = Actor.AIMODE_DELIVER;
							MovableMan:AddActor(ship);

							self.enemyDropShips = self.enemyDropShips - 1;
						end
					else
						-- Don't stop at zero dropships, just delay the enemy whenever they lose one
						self.enemyDropShips = self.enemyDropShips + 1;
					end
				end
				self.reinforcementsNext = tonumber(activity.GS["Time"])
					+ self.interval
					+ math.ceil(actorCount[activity.constants.CPUTeam] / math.sqrt(math.max(actorCount[activity.constants.PlayerTeam], 1)));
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
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:craftEnteredOrbit(activity, orbitedCraft)
	if orbitedCraft:HasObjectInGroup("MissionBrain") then
		self.evacuated = true;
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
