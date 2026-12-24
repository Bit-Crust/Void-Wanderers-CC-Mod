local mission = {};

-----------------------------------------------------------------------
--	Location script of hostile vessels; the enemy is the location's inhabitants.
--	Objective:	Kill the vessel's commanders, a brain for each player on the
--				Commander points in order, all weaker than the first.
--	Points:		Garrison<n>: Commander, unit points.
--				Systems<n>: Clones Deploy for reinforcements, else there are none.
--	Events:		From the start 3-16 brainhunting units arrive 1-2 at a time at Clones Deploy.
--				After 10-30 seconds every enemy but the commanders hunts the player. The
--				first commander may carry a blueprint, destroyed once reinforcements are spent.
--				On the last one's death enemies die, gib or go berserk. Rewards reputation only.
-----------------------------------------------------------------------
function mission:create(activity)
	print("BOARDING CREATE");

	self.advanceMissions = false;
	self.missionContractor = activity.gameState["LocationInhabitants"];

	local difficulty = self.difficulty;
	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", self.missionContractor, Activity.TEAM_2, 0.52 + difficulty * 0.08);

	local commanderPosts = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "Commander");

	self.commanderHandles = activity.missionHandler:SpawnCommanders(self.missionContractor, commanderPosts, math.floor((difficulty + math.random()) * 10), Actor.AIMODE_SENTRY);

	local brainHasIntel = math.random(activity.constants.MaxDifficulty) <= difficulty;

	if brainHasIntel then
		self.commanderHandles[1]():AddInventoryItem(activity.spawning.createBluePrint(activity, self.missionContractor));
	end

	self.cloneSpawn = activity.vessel:systemCenters(activity, "Clones Deploy")[1];

	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(20);
	self.reinforcementsRemaining = math.floor(1 + 2.5 * difficulty);

	self.counterAttackTimer = Timer();
	self.counterAttackTimer:SetSimTimeLimitS(34 - 4 * difficulty);
	self.counterAttackEnacted = false;

	self.evidenceDestroyed = false;

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local livingHandles = {};

		for _, handle in ipairs(self.commanderHandles) do
			local commander = handle();

			if not handle.dead and not (commander and commander.Health <= 0) then
				table.insert(livingHandles, handle);

				if commander and not SceneMan:IsUnseen(commander.Pos.X, commander.Pos.Y, Activity.TEAM_1) then
					activity:AddObjectivePoint("KILL", commander.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
				end
			end
		end

		self.status = #livingHandles > 1 and "COMMANDERS ALIVE: " .. #livingHandles or "COMMANDER ALIVE";

		if self.reinforcementsTimer:IsPastSimTimeLimit() then
			self.reinforcementsTimer:Reset();

			if self.reinforcementsRemaining == 0 and not self.evidenceDestroyed then
				self.evidenceDestroyed = true;

				local commander = self.commanderHandles[1]:actor();

				if commander and commander:HasObject("Blueprint") then
					commander:RemoveInventoryItem("Blueprint");
				end
			end

			if self.reinforcementsRemaining > 0 and self.cloneSpawn then
				local count = math.min(math.random(2), self.reinforcementsRemaining);
				self.reinforcementsRemaining = self.reinforcementsRemaining - count;

				for i = 1, count do
					local actor = activity.spawning.makeUnit(activity, self.missionContractor);

					if actor then
						actor.Pos = self.cloneSpawn;
						actor.Team = Activity.TEAM_2;
						actor.AIMode = Actor.AIMODE_BRAINHUNT;
						MovableMan:AddActor(actor);
					end
				end
			end
		end

		if not self.counterAttackEnacted and self.counterAttackTimer:IsPastSimTimeLimit() then
			self.counterAttackEnacted = true;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) then
					activity.units.huntForActors(actor, Activity.TEAM_1);
				end
			end
		end

		if #livingHandles == 0 then
			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 then
					if math.random() * actor.MaxHealth * 1.5 > actor.Health then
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

			local reward = activity.missionBoard.calculateReward(activity, activity.constants.ReputationPerDifficulty * 0.5, self.difficulty);
			self.reputationReward = math.floor(reward * (0.9 + 0.2 * math.random()));
			self.stage = activity.constants.MissionStages.COMPLETED;
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 then
				if actor.AIMode == Actor.AIMODE_SENTRY then
					actor.AIMode = Actor.AIMODE_PATROL;
				end

				actor.Health = actor.Health - 0.1;

				local controller = actor:GetController();
				controller:SetState(Controller.WEAPON_FIRE, not controller:IsState(Controller.WEAPON_FIRE));
			end
		end
	end
end

return mission;
