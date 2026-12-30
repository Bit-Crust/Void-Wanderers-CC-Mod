local mission = {};

-----------------------------------------------------------------------
--	Objective:	Keep a team 1 actor inside the Base boxes until the enemy's 2 or more dropships
--				are spent and its units are dead. Fails if the boxes are emptied after
--				being entered.
--	Points:		Garrison<n>: unit points for the contractor's allied garrison, Base, LZ.
--	Events:		Dropships of the target's units land at Garrison LZs from 10 seconds after the
--				boxes are first entered, slower the more enemies outnumber the defenders.
--				Every enemy hunts the player.
-----------------------------------------------------------------------
function mission:create(activity)
	print("DEFEND CREATE");

	local difficulty = self.difficulty;
	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", self.missionContractor, Activity.TEAM_1, 0.42 - activity.scaling.approach(0.02 * difficulty, 0.3));

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "LZ");
	self.base = activity.sceneAreas.area(activity.sceneData, activity.sceneAreas.pointAreaName("Garrison", garrisonIndex, "Base"));
	self.baseEntered = false;
	self.baseEffectTimer = Timer();
	self.holdPromptTimer = Timer();

	self.dropshipsTimer = Timer();
	self.dropshipsRemaining = 2 + math.floor(difficulty / 3);
	self.dropshipsInterval = 29 - activity.scaling.approach(1.5 * difficulty, 22);
	self.dropshipCapacity = 2 + math.floor(activity.scaling.approach(difficulty / 3.5, 3));

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_1;
		end
	end
end

function mission:update(activity)
	local defenderCount = 0;
	local enemyCount = 0;

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if IsAHuman(actor) or IsACrab(actor) or IsACraft(actor) then
			if actor.Team == Activity.TEAM_1 and self.base:IsInside(actor.Pos) then
				defenderCount = defenderCount + 1;
			elseif actor.Team == Activity.TEAM_2 then
				enemyCount = enemyCount + 1;

				if activity.pursuit:IsIdle(actor) then
					activity.pursuit:Hunt(actor, Activity.TEAM_1);
				end
			end
		end
	end end

	self.defenderCount = defenderCount;
	self.enemyIsSpent = enemyCount == 0 and self.dropshipsRemaining == 0;

	if defenderCount > 0 and not self.baseEntered then
		self.baseEntered = true;
		self.dropshipsTimer:SetSimTimeLimitS(10);
		self.dropshipsTimer:Reset();
	end

	if self.baseEntered and self.dropshipsRemaining > 0 and self.dropshipsTimer:IsPastSimTimeLimit() then
		self.dropshipsTimer:SetSimTimeLimitS(self.dropshipsInterval + math.ceil(enemyCount / math.sqrt(math.max(defenderCount, 1))));
		self.dropshipsTimer:Reset();
		self.dropshipsRemaining = self.dropshipsRemaining - 1;

		local count = math.random(math.ceil(self.dropshipCapacity * 0.5), self.dropshipCapacity);
		local landingZone = self.landingZones[math.random(#self.landingZones)];
		local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
		local craftEntry = activity.registry.presets.Faction[faction].Craft;
		local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

		if craft then
			for i = 1, count do
				local actor = activity.spawning.makeUnit(activity, self.missionTarget);

				if actor then
					actor.Team = Activity.TEAM_2;
					actor.AIMode = Actor.AIMODE_SENTRY;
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

function mission:objective(activity)
	self.status = "Dropships: " .. self.dropshipsRemaining;

	if self.holdPromptTimer.ElapsedSimTimeS % 5 < 1 then
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if (IsAHuman(actor) or IsACrab(actor) or IsACraft(actor)) and actor.Team == Activity.TEAM_1 and self.base:IsInside(actor.Pos) then
				activity:AddObjectivePoint("HOLD POSITION", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		end end
	end

	if not self.baseEntered or self.defenderCount < 2 then
		for box in self.base.Boxes do
			activity:AddObjectivePoint("DEFEND BASE", box.Center, Activity.TEAM_1, GameActivity.ARROWDOWN);
		end

		if self.baseEffectTimer:IsPastSimMS(25) then
			self.baseEffectTimer:Reset();

			for box in self.base.Boxes do
				local glow = CreateMOSParticle("Tiny Static Blue Glow", activity.ModuleName);
				local position = box:GetRandomPoint();
				SceneMan:WrapPosition(position);
				glow.Pos = position;
				MovableMan:AddParticle(glow);
			end
		end
	end

	if self.enemyIsSpent then
		return activity.constants.MissionStages.COMPLETED;
	elseif self.baseEntered and self.defenderCount == 0 then
		return activity.constants.MissionStages.FAILED;
	end
end

return mission;
