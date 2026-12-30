local mission = {};

-----------------------------------------------------------------------
--	Objective:	Once the target's 2 or more dropships are spent, kill its every digger-carrying
--				unit and craft. Fails if the target's funds reach 4000 more than they start with.
--	Points:		Mining<m>: Miner, Miner Sentry, Miner LZ.
--				Garrison<n>: Sniper, where m and n are drawn independently.
--	Events:		While fewer than 3 diggers remain, a dropship of 1-2 units bought from the
--				target's funds lands at a Miner LZ once per interval.
-----------------------------------------------------------------------
function mission:create(activity)
	print("DROPSHIPS CREATE");

	local difficulty = self.difficulty;
	local miningIndex = self.pointSets["Mining"];
	local garrisonIndex = self.pointSets["Garrison"];
	local spawnRate = activity.scaling.approach(difficulty / 5, 1);

	local minerPosts = activity.missionPoints.getPointsArray(activity.pts, "Mining", miningIndex, "Miner");
	minerPosts = activity.selection.randomSampleOfList(minerPosts, math.max(1, math.ceil(#minerPosts * spawnRate * 2)));

	for _, post in ipairs(minerPosts) do
		activity.missionHandler:SpawnViaTable{
			Preset = activity.constants.PresetTypes.ENGINEER,
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_GOLDDIG,
			Pos = post,
		};
	end

	local sentryPosts = activity.missionPoints.getPointsArray(activity.pts, "Mining", miningIndex, "Miner Sentry");
	sentryPosts = activity.selection.randomSampleOfList(sentryPosts, math.max(1, math.ceil(#sentryPosts * spawnRate)));

	for _, post in ipairs(sentryPosts) do
		activity.missionHandler:SpawnViaTable{
			Preset = math.random(activity.constants.PresetTypes.HEAVY2),
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_SENTRY,
			Pos = post,
		};
	end

	local sniperPosts = activity.missionPoints.getPointsArray(activity.pts, "Garrison", garrisonIndex, "Sniper");
	sniperPosts = activity.selection.randomSampleOfList(sniperPosts, math.max(1, math.ceil(#sniperPosts * spawnRate / 2)));

	for _, post in ipairs(sniperPosts) do
		activity.missionHandler:SpawnViaTable{
			Preset = activity.constants.PresetTypes.SNIPER,
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_SENTRY,
			Pos = post,
		};
	end

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Mining", miningIndex, "Miner LZ");

	self.dropshipsTimer = Timer();
	self.dropshipsTimer:SetSimTimeLimitS(28 - activity.scaling.approach(difficulty, 18));
	self.dropshipsRemaining = 1 + math.ceil(0.8 * difficulty);

	self.startingFunds = 500 + 500 * difficulty;
	self.targetFunds = 4500 + 500 * difficulty;
	activity:SetTeamFunds(self.startingFunds, Activity.TEAM_2);

	self.nextWarningFunds = self.startingFunds + (self.targetFunds - self.startingFunds) * 0.2;
	self.warningTimer = nil;

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end
end

function mission:update(activity)
	local enemyFunds = activity:GetTeamFunds(Activity.TEAM_2);
	local minerCount = 0;
	local craftCount = 0;

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_2 then
			if actor:HasObjectInGroup("Tools - Diggers") then
				minerCount = minerCount + 1;

				if not IsACraft(actor) then
					actor.AIMode = Actor.AIMODE_GOLDDIG;
				end
			end

			if IsACraft(actor) then
				craftCount = craftCount + 1;
			end
		end
	end

	self.enemyFunds = enemyFunds;
	self.minerCount = minerCount;
	self.enemyIsSpent = self.dropshipsRemaining == 0 or enemyFunds < 0;
	self.operationIsDisrupted = self.enemyIsSpent and minerCount == 0 and craftCount == 0;

	if minerCount < 3 and not self.enemyIsSpent and self.dropshipsTimer:IsPastSimTimeLimit() then
		self.dropshipsTimer:Reset();
		self.dropshipsRemaining = self.dropshipsRemaining - 1;

		local roles = {
			{ preset = activity.constants.PresetTypes.ENGINEER, aiMode = Actor.AIMODE_GOLDDIG },
			{ preset = math.random(activity.constants.PresetTypes.SHOTGUN), aiMode = Actor.AIMODE_SENTRY },
			{ preset = math.random(activity.constants.PresetTypes.HEAVY2), aiMode = Actor.AIMODE_PATROL },
		};
		local count = enemyFunds > (self.startingFunds + self.targetFunds) * 0.5 and 2 or 1;
		local landingZone = self.landingZones[math.random(#self.landingZones)];
		local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
		local craftEntry = activity.registry.presets.Faction[faction].Craft;
		local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

		if craft then
			for i = 1, count do
				local role = roles[math.random(#roles)];
				local actor = activity.spawning.makeUnitWithPreset(activity, self.missionTarget, role.preset);

				if actor then
					actor.Team = Activity.TEAM_2;
					actor.AIMode = role.aiMode;
					craft:AddInventoryItem(actor);
				end
			end

			craft.Pos = Vector(landingZone.X, -10);
			craft.Team = Activity.TEAM_2;
			craft.AIMode = Actor.AIMODE_DELIVER;
			activity:SetTeamFunds(enemyFunds - craft:GetTotalValue(0, 1), Activity.TEAM_2);
			MovableMan:AddActor(craft);
		end
	end
end

function mission:objective(activity)
	self.status = self.dropshipsRemaining > 0 and "DROP SHIPS: " .. self.dropshipsRemaining or "MINERS REMAINING: " .. self.minerCount;

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_2 and not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1) then
			if actor:HasObjectInGroup("Tools - Diggers") then
				activity:AddObjectivePoint("KILL", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
			end

			if IsACraft(actor) then
				activity:AddObjectivePoint("TAKE DOWN\nDROP SHIP", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		end
	end

	if self.enemyFunds > self.nextWarningFunds or self.enemyFunds > self.targetFunds * 0.95 then
		self.warningTimer = Timer();
		self.warningTimer:SetSimTimeLimitS(5);
	end

	if self.enemyFunds > self.nextWarningFunds then
		self.nextWarningFunds = self.nextWarningFunds + self.targetFunds * 0.2;
	end

	if self.warningTimer and not self.warningTimer:IsPastSimTimeLimit() then
		local fundsLeft = self.targetFunds - math.ceil(self.enemyFunds);
		activity.drawing.showScreenText("STOP ENEMY MINING OPERATION\n" .. fundsLeft .. "oz OF GOLD LEFT TO MINE");
	end

	if self.operationIsDisrupted then
		return activity.constants.MissionStages.COMPLETED;
	elseif self.enemyFunds >= self.targetFunds then
		return activity.constants.MissionStages.FAILED;
	end
end

return mission;
