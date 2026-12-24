local mission = {};

-----------------------------------------------------------------------
--	Objective:	Get the contractor's commander, a brain on a random Commander point,
--				into orbit aboard a craft. Fails if they die.
--	Points:		Garrison<n>: Commander, unit points for the contractor's allied garrison, LZ.
--				Deployment<n>: Beam Target, the commander's first destination.
--	Events:		Given open sky, a contractor craft comes for the commander, and another if it is
--				lost. The player's commander reaching them hands them over and quickens the
--				enemy. Dropships of 2-3 of the target's units land at Garrison LZs one per
--				interval without end, hunting the commander, except while enough enemies are
--				alive. On the commander's death allies die, gib or go berserk.
-----------------------------------------------------------------------
function mission:create(activity)
	print("EVACUATE CREATE");

	self.status = "COMMANDER ALIVE";

	local difficulty = self.difficulty;
	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", self.missionContractor, Activity.TEAM_1, 0.2 + difficulty * 0.05);

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "LZ");

	local commanderPosts = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "Commander");
	local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
	local commander = activity.spawning.makeCommander(activity, faction, false, math.floor((difficulty + math.random()) * 2));
	commander.Pos = commanderPosts[math.random(#commanderPosts)];
	commander.Team = Activity.TEAM_1;
	activity.units.setAlly(commander, true, self.missionContractor);
	commander:SetStringValue("VW_Name", activity.units.generateRandomName());
	--It stays in the engine's "Brains" group, which is what enemies hunting brains look for. The engine gives any such brain of
	--a player's team to a player on loading, but tactics.start gives each their own back, and an ally cannot be controlled.

	local pistols = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.PISTOL, activity.constants.ReputationPerDifficulty * difficulty);

	if pistols then
		local itemEntry = activity.registry.factionOffers[pistols[1].Faction].Device[pistols[1].Item];
		local pistol = activity.spawning.makeItem(itemEntry.class, itemEntry.preset, itemEntry.module);

		if pistol then
			commander:AddInventoryItem(pistol);
		end
	end

	commander:AddAISceneWaypoint(activity.landingZone:FindUnitPoint());
	commander.AIMode = Actor.AIMODE_GOTO;
	MovableMan:AddActor(commander);
	self.commanderHandle = MOHandle(commander);

	self.enemyTimer = Timer();
	self.enemyTimer:SetSimTimeLimitS(52 - 4 * difficulty);
	self.enemyLimit = 6 + 2 * difficulty;

	self.evacuationCraftTimer = Timer();
	self.evacuationCraftTimer:SetSimTimeLimitS(10);
	self.evacuationCraftHandle = nil;
	self.evacuationAccomplished = false;

	-- tragically, again, the base boxes are generally not generous enough to enclose the doors
	--local base = activity.sceneAreas.area(activity.sceneData, activity.sceneAreas.pointAreaName("Garrison", garrisonIndex, "Base"));

	for actor in MovableMan.AddedActors do
		local insideBase = true; -- base:IsInside(actor.Pos);

		if actor.ClassName == "ADoor" and insideBase then
			actor.Team = Activity.TEAM_1;
		end
	end
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		-- a commander just taken aboard can't be reached until the hatch closes, but is not dead.
		local commander = self.commanderHandle();
		local commanderIsDead = self.commanderHandle.dead or (commander and commander.Health <= 0);
		local commanderOnFoot = not commanderIsDead and self.commanderHandle:actor();
		local craft = self.evacuationCraftHandle and self.evacuationCraftHandle:actor();

		if commanderOnFoot and activity.units.isAlly(commander) then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local savior = activity:PlayerActive(player) and activity:PlayerHuman(player) and activity:GetControlledActor(player);

				if savior and activity.units.isCommander(savior) then
					local distance = SceneMan:ShortestDistance(savior.Pos, commander.Pos, SceneMan.SceneWrapsX);

					if distance:MagnitudeIsLessThan(1 + commander.IndividualRadius + savior.IndividualRadius) then
						self.enemyTimer:SetSimTimeLimitS(self.enemyTimer:GetSimTimeLimitS() * 2 / 3);

						commander:ClearAIWaypoints();
						commander.AIMode = Actor.AIMODE_SENTRY;
						activity.units.setAlly(commander, false);
						activity:SwitchToActor(commander, player, savior.Team);
						break;
					end
				end
			end
		end

		if self.enemyTimer:IsPastSimTimeLimit() then
			self.enemyTimer:Reset();

			local quarry = commanderOnFoot or craft;
			local enemyCount = 0;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) then
					enemyCount = enemyCount + 1;

					if quarry and actor.AIMode ~= Actor.AIMODE_GOTO then
						activity.units.hunt(actor, { quarry });
					end
				end
			end

			if enemyCount < self.enemyLimit then
				local count = math.random(2, 3);
				local landingZone = self.landingZones[math.random(#self.landingZones)];
				local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
				local craftEntry = activity.registry.presets.Faction[faction].Craft;
				local dropship = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

				if dropship then
					for i = 1, count do
						local actor = activity.spawning.makeUnit(activity, self.missionTarget);

						if actor then
							actor.Team = Activity.TEAM_2;

							if quarry then
								actor:AddAISceneWaypoint(quarry.Pos);
								actor.AIMode = Actor.AIMODE_GOTO;
							end

							if i == 3 and math.random() < 0.5 then
								actor:AddInventoryItem(CreateTDExplosive("Timed Explosive"));
							end

							dropship:AddInventoryItem(actor);
						end
					end

					dropship.Pos = Vector(landingZone.X, -10);
					dropship.Team = Activity.TEAM_2;
					dropship.AIMode = Actor.AIMODE_DELIVER;
					MovableMan:AddActor(dropship);
				end
			end
		end

		if craft then
			self.evacuationCraftTimer:Reset();
		elseif commanderOnFoot and self.evacuationCraftTimer:IsPastSimTimeLimit() then
			local clearOverhead = 0 > SceneMan:CastObstacleRay(commander.Pos, Vector(0, -commander.Pos.Y), Vector(), Vector(), commander.ID, commander.Team, rte.airID, 10);

			if clearOverhead then
				local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
				local craftEntry = activity.registry.presets.Faction[faction].Craft;
				craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module) or CreateACDropShip("Dropship MK1", "Base.rte");
				craft.Pos = Vector(commander.Pos.X, -10);
				craft.Team = commander.Team;
				craft.AIMode = Actor.AIMODE_STAY;
				MovableMan:AddActor(craft);
				activity.units.setAlly(craft, true, self.missionContractor);
				self.evacuationCraftHandle = MOHandle(craft);

				if activity.units.isAlly(commander) then
					commander:ClearAIWaypoints();
					commander:AddAIMOWaypoint(craft);
					commander.AIMode = Actor.AIMODE_GOTO;
				end
			end
		end

		if craft and craft:HasObjectInGroup(self.commanderHandle.tag) then
			craft.AIMode = Actor.AIMODE_RETURN;

			if craft.Status == Actor.STABLE then
				craft:CloseHatch();
			end

			activity:AddObjectivePoint("EVACUATE", craft.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWUP);
		elseif craft and commanderOnFoot then
			if activity.units.isAlly(commander) and commander.AIMode ~= Actor.AIMODE_GOTO then
				commander:ClearAIWaypoints();
				commander:AddAIMOWaypoint(craft);
				commander.AIMode = Actor.AIMODE_GOTO;
			end

			activity.units.openHatchFor(craft, commander);
			activity:AddObjectivePoint("BOARD SHIP", commander.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWUP);
		elseif commanderOnFoot then
			activity:AddObjectivePoint("EVACUATE", commander.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
		end

		if self.evacuationAccomplished then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;
			self.statusShowStart = tonumber(activity.gameState["Time"]);
			self.missionEndTime = tonumber(activity.gameState["Time"]);
		elseif commanderIsDead then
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
						activity.units.huntForActors(actor, Activity.NOTEAM);
					end
				end
			end

			self.stage = activity.constants.MissionStages.FAILED;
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
	end
end

function mission:craftEnteredOrbit(activity, orbitedCraft)
	if orbitedCraft:HasObjectInGroup(self.commanderHandle.tag) then
		self.evacuationAccomplished = true;
	end
end

return mission;
