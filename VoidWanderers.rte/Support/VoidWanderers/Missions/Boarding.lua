local mission = {};

-----------------------------------------------------------------------
--	Location script of hostile vessels; the enemy is the location's inhabitants.
--	Objective:	Kill the vessel's commanders, a brain for each player on the
--				Commander points in order, all weaker than the first.
--	Points:		Garrison<n>: Commander, unit points.
--				Systems<n>: Clones Deploy for reinforcements, else there are none.
--	Events:		From the start 3-16 hunting units arrive 1-2 at a time at Clones Deploy.
--				After 10-30 seconds every enemy but the commanders hunts the player. The
--				first commander may carry a blueprint, destroyed once reinforcements are spent.
--				On the last one's death enemies die, gib or go berserk. Nobody has contracted
--				it, so it rewards experience, and the inhabitants capitulate, forgiving some
--				of their resentment but never coming to like the player for it.
-----------------------------------------------------------------------
function mission:create(activity)
	print("BOARDING CREATE");

	self.advanceMissions = false;

	local difficulty = self.difficulty;
	local garrisonIndex = self.pointSets["Garrison"];

	activity.missionHandler:DeployGenericMissionEnemies(garrisonIndex, "Garrison", activity.locationInhabitants, Activity.TEAM_2, 0.52 + difficulty * 0.08);

	local commanderPosts = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "Commander");

	self.commanderHandles = activity.missionHandler:SpawnCommanders(activity.locationInhabitants, commanderPosts, math.floor((difficulty + math.random()) * 10), Actor.AIMODE_SENTRY);

	local brainHasIntel = math.random(activity.constants.HighDifficulty) <= difficulty;

	if brainHasIntel then
		self.commanderHandles[1]():AddInventoryItem(activity.spawning.createBluePrint(activity, activity.locationInhabitants));
	end

	self.cloneSpawn = activity.vessel:systemCenters(activity, "Clones Deploy")[1];

	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(20);
	self.reinforcementsRemaining = math.floor(1 + 2.5 * difficulty);

	self.counterAttackTimer = Timer();
	self.counterAttackTimer:SetSimTimeLimitS(34 - activity.scaling.approach(5 * difficulty, 30));
	self.counterAttackEnacted = false;

	self.evidenceDestroyed = false;

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end
end

function mission:update(activity)
	local livingCommanders = 0;

	for _, handle in ipairs(self.commanderHandles) do
		local commander = handle();

		if not handle.dead and not (commander and commander.Health <= 0) then
			livingCommanders = livingCommanders + 1;
		end
	end

	self.livingCommanders = livingCommanders;

	if livingCommanders > 0 then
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
					local actor = activity.spawning.makeUnit(activity, activity.locationInhabitants);

					if actor then
						actor.Pos = self.cloneSpawn;
						actor.Team = Activity.TEAM_2;
						activity.pursuit:Hunt(actor, Activity.TEAM_1);
						MovableMan:AddActor(actor);
					end
				end
			end
		end

		if not self.counterAttackEnacted and self.counterAttackTimer:IsPastSimTimeLimit() then
			self.counterAttackEnacted = true;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and activity.units.isCommonUnit(actor) and activity.pursuit:IsIdle(actor) then
					activity.pursuit:Hunt(actor, Activity.TEAM_1);
				end
			end
		end
	elseif not self.routed then
		self.routed = true;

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
				elseif activity.pursuit:IsIdle(actor) then
					activity.pursuit:Hunt(actor, Activity.NOTEAM);
				end
			end
		end
	else
		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 then
				if actor.AIMode == Actor.AIMODE_SENTRY and not activity.pursuit:IsHunting(actor) then
					actor.AIMode = Actor.AIMODE_PATROL;
				end

				actor.Health = actor.Health - 0.1;

				local controller = actor:GetController();
				controller:SetState(Controller.WEAPON_FIRE, not controller:IsState(Controller.WEAPON_FIRE));
			end
		end
	end
end

function mission:objective(activity)
	self.status = self.livingCommanders > 1 and "COMMANDERS ALIVE: " .. self.livingCommanders or "COMMANDER ALIVE";

	for _, handle in ipairs(self.commanderHandles) do
		local commander = handle();

		if commander and commander.Health > 0 and not SceneMan:IsUnseen(commander.Pos.X, commander.Pos.Y, Activity.TEAM_1) then
			activity:AddObjectivePoint("KILL", commander.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	if self.livingCommanders == 0 then
		local reward = activity.missionBoard.calculateReward(activity, activity.constants.ReputationPerDifficulty * 0.25, self.difficulty);
		reward = math.floor(reward * (0.9 + 0.2 * math.random()));
		self.experienceReward = math.floor(reward / 8);

		local inhabitants = activity.participants[activity.locationInhabitants];
		local capitulation = math.min(reward, -inhabitants.reputation);

		if capitulation > 0 then
			inhabitants.reputation = inhabitants.reputation + capitulation;

			local faction = activity.registry.presets.Faction[inhabitants.faction];
			table.insert(activity.reportData, faction.FriendlyName .. " capitulates: +" .. capitulation .. " reputation");
		end

		return activity.constants.MissionStages.COMPLETED;
	end
end

return mission;
