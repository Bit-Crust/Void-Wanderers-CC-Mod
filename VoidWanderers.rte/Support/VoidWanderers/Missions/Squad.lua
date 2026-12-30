local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill the target's squad commander, a brain carrying a blueprint, and
--				any other enemy brain. There is a commander for each player, all weaker
--				than the first; the rest are of its squad until one has to succeed it.
--	Points:		Squad<n>: Commander, Trooper; troopers cycle through the points.
--	Events:		3-16 troopers escort the commander; stragglers brainhunt after 25 seconds.
--				With the player near, the commander holds and its squad brainhunts after 25
--				seconds, or with no squad left brainhunts itself. Without a brain every
--				enemy brainhunts.
-----------------------------------------------------------------------
function mission:create(activity)
	print("SQUAD CREATE");

	local difficulty = self.difficulty;
	local squadIndex = self.pointSets["Squad"];

	activity.missionHandler:WreckDoors(0.5);

	local commanderPosts = activity.missionPoints.getPointsArray(activity.pts, "Squad", squadIndex, "Commander");
	local commanderHandles = activity.missionHandler:SpawnCommanders(self.missionTarget, commanderPosts, math.floor((difficulty + math.random()) * 21), Actor.AIMODE_NONE);

	self.brainHandle = table.remove(commanderHandles, 1);

	local brain = self.brainHandle();
	brain:AddInventoryItem(activity.spawning.createBluePrint(activity, self.missionContractor));

	self.squad = {};

	for _, handle in ipairs(commanderHandles) do
		local commander = handle();
		commander.AIMode = Actor.AIMODE_GOTO;
		commander:AddAIMOWaypoint(brain);
		table.insert(self.squad, { handle = handle, strayTimer = Timer() });
	end

	local trooperPosts = activity.missionPoints.getPointsArray(activity.pts, "Squad", squadIndex, "Trooper");
	local presetTypes = activity.constants.PresetTypes;
	local trooperPresets = {
		presetTypes.INFANTRY1,
		presetTypes.INFANTRY2,
		presetTypes.SNIPER,
		presetTypes.SNIPER,
		presetTypes.HEAVY1,
		presetTypes.HEAVY2,
		presetTypes.SHOTGUN,
		presetTypes.SHOTGUN,
	};

	for i = 1, math.ceil(activity.scaling.approach(2 + difficulty, 16)) do
		local trooper = activity.missionHandler:SpawnViaTable{
			Preset = trooperPresets[math.random(#trooperPresets)],
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_GOTO,
			Pos = trooperPosts[(i - 1) % #trooperPosts + 1],
		};
		trooper:AddAIMOWaypoint(brain);
		table.insert(self.squad, { handle = MOHandle(trooper), strayTimer = Timer() });
	end

	self.squadRadius = 200;
	self.strayLimit = 25;
	self.holdRadius = 100 + math.sqrt(FrameMan.PlayerScreenHeight ^ 2 + FrameMan.PlayerScreenWidth ^ 2) * 0.5;

	self.assaultTimer = Timer();
	self.assaultTimer:SetSimTimeLimitS(0);

	self.killPromptTimer = Timer();
end

function mission:update(activity)
	local brain = self.brainHandle:actor();
	local brainIsDead = not brain or brain:IsDead();

	for i = #self.squad, 1, -1 do
		if not self.squad[i].handle:actor() then
			table.remove(self.squad, i);
		end
	end

	if brainIsDead then
		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 and activity.units.isBrain(actor) and not actor:IsDead() then
				self.brainHandle = MOHandle(actor);
				brain = actor;
				brain:ClearAIWaypoints();
				brainIsDead = false;
				break;
			end
		end

		if not brainIsDead then
			for i = #self.squad, 1, -1 do
				local member = self.squad[i];
				local actor = member.handle:actor();

				if member.handle.tag == self.brainHandle.tag then
					table.remove(self.squad, i);
				elseif actor.AIMode == Actor.AIMODE_GOTO then
					actor:ClearAIWaypoints();
					actor:AddAIMOWaypoint(brain);
					member.strayTimer:Reset();
				end
			end
		end
	end

	local playerIsNear = false;

	for actor in MovableMan.Actors do
		if not brainIsDead and actor.Team == Activity.TEAM_1 and (IsAHuman(actor) or IsACrab(actor)) then
			local distance = SceneMan:ShortestDistance(brain.Pos, actor.Pos, SceneMan.SceneWrapsX);
			playerIsNear = playerIsNear or distance:MagnitudeIsLessThan(self.holdRadius);
		end
	end

	if not brainIsDead and playerIsNear then
		if #self.squad == 0 then
			brain.AIMode = Actor.AIMODE_BRAINHUNT;
		elseif brain.AIMode ~= Actor.AIMODE_SENTRY then
			brain.AIMode = Actor.AIMODE_SENTRY;
			self.assaultTimer:SetSimTimeLimitS(25);
			self.assaultTimer:Reset();
		end

		if self.assaultTimer:IsPastSimTimeLimit() then
			for _, member in ipairs(self.squad) do
				member.handle:actor().AIMode = Actor.AIMODE_BRAINHUNT;
			end
		end
	end

	if not brainIsDead and not playerIsNear then
		local strayCount = 0;

		for i = #self.squad, 1, -1 do
			local member = self.squad[i];
			local actor = member.handle:actor();
			local distance = SceneMan:ShortestDistance(brain.Pos, actor.Pos, SceneMan.SceneWrapsX);

			if distance:MagnitudeIsLessThan(self.squadRadius) then
				member.strayTimer:Reset();
			else
				strayCount = strayCount + 1;

				if member.strayTimer:IsPastSimMS(self.strayLimit * 1000) then
					actor.AIMode = Actor.AIMODE_BRAINHUNT;
					table.remove(self.squad, i);
				elseif actor.AIMode ~= Actor.AIMODE_GOTO then
					actor.AIMode = Actor.AIMODE_GOTO;
					actor:ClearAIWaypoints();
					actor:AddAIMOWaypoint(brain);
				end
			end
		end

		brain.AIMode = strayCount > 1 and Actor.AIMODE_SENTRY or Actor.AIMODE_BRAINHUNT;
	end

	if brainIsDead and not self.lastStandEnacted then
		self.lastStandEnacted = true;

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 then
				actor.AIMode = Actor.AIMODE_BRAINHUNT;
			end
		end
	end

	self.brainIsDead = brainIsDead;
end

function mission:objective(activity)
	local enemyCount = 0;
	local showKillPrompt = self.killPromptTimer.ElapsedSimTimeS % 4 < 1;

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_2 and (IsAHuman(actor) or IsACrab(actor)) then
			enemyCount = enemyCount + 1;

			if showKillPrompt and not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1) then
				activity:AddObjectivePoint("KILL", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		end
	end

	self.status = "Enemies left: " .. enemyCount;

	if self.brainIsDead then
		return activity.constants.MissionStages.COMPLETED;
	end
end

return mission;
