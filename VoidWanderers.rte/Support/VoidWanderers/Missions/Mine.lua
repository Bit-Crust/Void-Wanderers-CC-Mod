local mission = {};

-----------------------------------------------------------------------
--	Objective:	Have 2-7 allied diggers alive once 120 seconds or more have passed since the
--				start. Fails if allied dropships run out short of that.
--	Points:		Mining<n>: Miner for the first allied engineers, Miner LZ.
--	Events:		While short of diggers, up to 5-6 allied dropships of 1-2 diggers land at
--				Miner LZs. Dropships of the target's units land at Miner LZs without end,
--				worthless after completion. Every enemy hunts the player.
-----------------------------------------------------------------------
function mission:create(activity)
	print("MINE CREATE");

	local difficulty = self.difficulty;
	local miningIndex = self.pointSets["Mining"];

	local minerPosts = activity.missionPoints.getPointsArray(activity.pts, "Mining", miningIndex, "Miner");
	minerPosts = activity.selection.randomSampleOfList(minerPosts, math.ceil(activity.scaling.approach(difficulty / 2, #minerPosts)));

	for _, post in ipairs(minerPosts) do
		activity.missionHandler:SpawnViaTable{
			Preset = activity.constants.PresetTypes.ENGINEER,
			Team = Activity.TEAM_1,
			Player = self.missionContractor,
			AIMode = Actor.AIMODE_GOLDDIG,
			Pos = post,
			Ally = true,
		};
	end

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Mining", miningIndex, "Miner LZ");

	if #self.landingZones == 0 then
		self.landingZones = minerPosts;
	end

	self.minersNeeded = 2 + math.floor(activity.scaling.approach(0.6 * difficulty, 6));
	self.holdTimer = Timer();
	self.holdTimer:SetSimTimeLimitS(96 + 24 * difficulty);

	self.enemyInterval = 37 - activity.scaling.approach(2 * difficulty, 29);
	self.enemyTimer = Timer();
	self.enemyTimer:SetSimTimeLimitS(self.enemyInterval);
	self.enemyDropshipsReady = 1 + math.floor(activity.scaling.approach(difficulty / 3.5, 4));
	self.enemyDropshipCapacity = 2 + math.floor(activity.scaling.approach(difficulty / 4, 3));

	self.allyInterval = math.ceil(self.enemyInterval * 0.5);
	self.allyTimer = Timer();
	self.allyTimer:SetSimTimeLimitS(self.allyInterval);
	self.allyDropshipsRemaining = 6 - math.floor(activity.scaling.approach(difficulty / 5, 2));
	self.allyWarningTimer = nil;

	activity:SetTeamFunds(0, Activity.TEAM_2);

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_1;
		end
	end
end

function mission:update(activity)
	local minerCount = 0;

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_1 and activity.units.isAlly(actor) and actor:HasObjectInGroup("Tools - Diggers") then
			minerCount = minerCount + 1;

			if not IsACraft(actor) then
				actor.AIMode = Actor.AIMODE_GOLDDIG;
			end
		elseif actor.Team == Activity.TEAM_2 and (IsAHuman(actor) or IsACrab(actor)) and activity.pursuit:IsIdle(actor) then
			activity.pursuit:Hunt(actor, Activity.TEAM_1);
		end
	end

	local enoughMiners = minerCount >= self.minersNeeded;

	self.minerCount = minerCount;
	self.alliesAreSpent = self.allyDropshipsRemaining == 0;

	if enoughMiners then
		self.allyTimer:Reset();
	elseif not self.alliesAreSpent and self.allyTimer:IsPastSimTimeLimit() then
		self.allyTimer:Reset();

		if self.allyDropshipsRemaining < 3 then
			self.allyWarningTimer = Timer();
			self.allyWarningTimer:SetSimTimeLimitS(10);
		end

		local landingZone = self.landingZones[math.random(#self.landingZones)];
		local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
		local craftEntry = activity.registry.presets.Faction[faction].Craft;
		local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

		if craft then
			self.allyDropshipsRemaining = self.allyDropshipsRemaining - 1;

			local miner = activity.spawning.makeUnitWithPreset(activity, self.missionContractor, activity.constants.PresetTypes.ENGINEER);

			if miner then
				miner.Team = Activity.TEAM_1;
				miner.AIMode = Actor.AIMODE_GOLDDIG;
				activity.units.setAlly(miner, true, self.missionContractor);
				craft:AddInventoryItem(miner);
			end

			if math.random() < 0.5 then
				local recruit = activity.spawning.spawnRandomInfantry(activity, Activity.TEAM_1, nil, faction, Actor.AIMODE_GOLDDIG);

				if recruit then
					recruit:AddInventoryItem(CreateHDFirearm("Heavy Digger", "Base.rte"));
					activity.units.setAlly(recruit, true, self.missionContractor);
					craft:AddInventoryItem(recruit);
				end
			end

			craft.Pos = Vector(landingZone.X, -10);
			craft.Team = Activity.TEAM_1;
			craft.AIMode = Actor.AIMODE_DELIVER;
			craft:SetGoldValue(0);
			activity.units.setAlly(craft, true, self.missionContractor);
			MovableMan:AddActor(craft);
		end
	end

	-- Always send enemy reinforcements to prevent player from digging out the whole map with free miners
	if self.enemyTimer:IsPastSimTimeLimit() then
		self.enemyTimer:SetSimTimeLimitS(math.max(self.enemyInterval - minerCount, self.allyInterval));
		self.enemyTimer:Reset();

		if self.enemyDropshipsReady > 0 then
			local isActive = self.stage == activity.constants.MissionStages.ACTIVE;
			local count = isActive and math.random(math.ceil(self.enemyDropshipCapacity * 0.5), self.enemyDropshipCapacity) or 2;
			local landingZone = self.landingZones[math.random(#self.landingZones)];
			local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
			local craftEntry = activity.registry.presets.Faction[faction].Craft;
			local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

			if craft then
				self.enemyDropshipsReady = self.enemyDropshipsReady - 1;

				for i = 1, count do
					local actor = activity.spawning.makeUnitWithPreset(activity, self.missionTarget, math.random(activity.constants.PresetTypes.HEAVY2));

					if actor then
						actor.Team = Activity.TEAM_2;
						actor.AIMode = Actor.AIMODE_SENTRY;

						if not isActive then
							actor:SetGoldValue(0);
						end

						craft:AddInventoryItem(actor);
					end
				end

				if not isActive then
					craft:SetGoldValue(0);
				end

				craft.Pos = Vector(landingZone.X, -10);
				craft.Team = Activity.TEAM_2;
				craft.AIMode = Actor.AIMODE_DELIVER;
				MovableMan:AddActor(craft);
			end
		else
			-- Don't stop at zero dropships, just delay the enemy whenever they lose one
			self.enemyDropshipsReady = self.enemyDropshipsReady + 1;
		end
	end
end

function mission:objective(activity)
	local enoughMiners = self.minerCount >= self.minersNeeded;

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_1 and activity.units.isAlly(actor) and actor:HasObjectInGroup("Tools - Diggers") then
			activity:AddObjectivePoint("PROTECT", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	if enoughMiners then
		self.status = "HOLD FOR " .. math.max(0, math.ceil(self.holdTimer:LeftTillSimTimeLimitS())) .. " SECONDS";
	elseif not self.alliesAreSpent and self.allyTimer:AlternateSim(1000) then
		self.status = "MINERS ARRIVE IN T-" .. math.max(0, math.ceil(self.allyTimer:LeftTillSimTimeLimitS()));
	else
		self.status = "MINERS: " .. self.minerCount .. "/" .. self.minersNeeded;
	end

	if self.allyDropshipsRemaining > 0 and self.allyWarningTimer and not self.allyWarningTimer:IsPastSimTimeLimit() then
		local plural = self.allyDropshipsRemaining > 1 and "S" or "";
		activity.drawing.showScreenText("ONLY " .. self.allyDropshipsRemaining .. " ALLY DROP SHIP" .. plural .. " LEFT!");
	end

	if enoughMiners and self.holdTimer:IsPastSimTimeLimit() then
		self.enemyInterval = math.floor(self.enemyInterval * 1.5);

		for actor in MovableMan.Actors do
			if activity.units.isAlly(actor) and actor.GoldCarried > 0 then
				activity.economy.changePlayerGold(activity, actor.GoldCarried);
				actor.GoldCarried = 0;
			end
		end

		return activity.constants.MissionStages.COMPLETED;
	elseif not enoughMiners and self.alliesAreSpent then
		return activity.constants.MissionStages.FAILED;
	end
end

return mission;
