local mission = {};

-----------------------------------------------------------------------
--	Objective:	Destroy 3 or more data relays.
--	Points:		Deployment<n>: Ambient Enemy for the target's units, Enemy LZ.
--				Devices<n>: Device for the relays, of which there are never more.
--	Events:		A damaged relay sends enemies within 450 hunting the player and, from
--				difficulty 4, starts dropships of 3 units to Enemy LZs. With one relay
--				left every enemy hunts.
-----------------------------------------------------------------------
function mission:create(activity)
	print("DESTROY CREATE");

	local difficulty = self.difficulty;
	local deploymentIndex = self.pointSets["Deployment"];

	local enemyPosts = activity.missionPoints.getPointsArray(activity.pts, "Deployment", deploymentIndex, "Ambient Enemy");
	enemyPosts = activity.selection.randomSampleOfList(enemyPosts, math.floor(activity.scaling.approach((3 + 2 * difficulty) / 10, 1) * #enemyPosts));

	for _, post in ipairs(enemyPosts) do
		activity.missionHandler:SpawnViaTable{
			Preset = math.random(activity.constants.PresetTypes.ENGINEER),
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_SENTRY,
			Pos = post,
		};
	end

	local relayPosts = activity.missionPoints.getPointsArray(activity.pts, "Devices", self.pointSets["Devices"], "Device");
	relayPosts = activity.selection.randomSampleOfList(relayPosts, math.ceil(activity.scaling.approach(2 + difficulty, #relayPosts)));

	self.relays = {};

	for _, post in ipairs(relayPosts) do
		local relay = CreateActor("Computer Actor", activity.ModuleName);
		relay.Pos = post + Vector(0, 30);
		relay.Team = Activity.TEAM_2;
		MovableMan:AddActor(relay);
		table.insert(self.relays, { handle = MOHandle(relay), alarmRaised = false });
	end

	self.alarmRange = 450;
	self.lastStandEnacted = false;

	self.landingZones = activity.missionPoints.getPointsArray(activity.pts, "Deployment", deploymentIndex, "Enemy LZ");

	self.retaliationInitiated = false;
	self.reinforcementsTimer = Timer();
	self.reinforcementsTimer:SetSimTimeLimitS(30);
	self.reinforcementsRemaining = #self.landingZones > 0 and math.max(0, difficulty - 3) or 0;

	for actor in MovableMan.AddedActors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.TEAM_2;
		end
	end
end

function mission:update(activity)
	for i = #self.relays, 1, -1 do
		if not self.relays[i].handle:actor() then
			table.remove(self.relays, i);
		end
	end

	for _, relay in ipairs(self.relays) do
		local device = relay.handle:actor();

		if device.Health < 100 and not relay.alarmRaised then
			relay.alarmRaised = true;

			if not self.retaliationInitiated then
				self.retaliationInitiated = true;
				self.reinforcementsTimer:Reset();
			end

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and (IsAHuman(actor) or IsACrab(actor)) then
					local distance = SceneMan:ShortestDistance(device.Pos, actor.Pos, SceneMan.SceneWrapsX);

					if distance:MagnitudeIsLessThan(self.alarmRange) and activity.pursuit:IsIdle(actor) then
						activity.pursuit:Hunt(actor, Activity.TEAM_1);
					end
				end
			end
		end
	end

	if #self.relays == 1 and not self.lastStandEnacted then
		self.lastStandEnacted = true;

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 and (IsAHuman(actor) or IsACrab(actor)) and activity.pursuit:IsIdle(actor) then
				activity.pursuit:Hunt(actor, Activity.NOTEAM);
			end
		end
	end

	if self.retaliationInitiated and self.reinforcementsRemaining > 0 and self.reinforcementsTimer:IsPastSimTimeLimit() then
		self.reinforcementsTimer:Reset();
		self.reinforcementsRemaining = self.reinforcementsRemaining - 1;

		local landingZone = self.landingZones[math.random(#self.landingZones)];
		local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
		local craftEntry = activity.registry.presets.Faction[faction].Craft;
		local craft = activity.spawning.makeActor(activity, craftEntry.class, craftEntry.preset, craftEntry.module);

		if craft then
			for i = 1, 3 do
				local actor = activity.spawning.makeUnit(activity, self.missionTarget);

				if actor then
					actor.Team = Activity.TEAM_2;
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
	self.status = "DEVICES: " .. #self.relays;

	for _, relay in ipairs(self.relays) do
		local device = relay.handle:actor();

		if not SceneMan:IsUnseen(device.Pos.X, device.Pos.Y, Activity.TEAM_1) then
			activity:AddObjectivePoint("DESTROY", device.Pos + Vector(0, -10), Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	if #self.relays == 0 then
		return activity.constants.MissionStages.COMPLETED;
	end
end

return mission;
