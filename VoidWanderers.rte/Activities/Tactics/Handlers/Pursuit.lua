local Pursuit = {};

-----------------------------------------------------------------------
--	What AI units know of where their enemies are. A hunter chases whom it sees, else goes to where one is at the moment if its team
--	has revealed the place, else searches anywhere, preferring what its team has yet to reveal, and chooses again once there. No AI
--	unit, hunter or not, goes on following an enemy that it has lost sight of.
-----------------------------------------------------------------------
function Pursuit:Initialize(activity)
	self.activity = activity;
	self.trails = {};
	self.timer = Timer();
	self.timer:SetSimTimeLimitS(activity.constants.PursuitInterval);
end

--The team hunted may be NOTEAM, for every team but the hunter's own.
function Pursuit:Hunt(actor, team)
	if not self:IsHunting(actor) then
		actor:ClearAIWaypoints();

		if actor.AIMode ~= Actor.AIMODE_GOTO then
			actor.AIMode = Actor.AIMODE_SENTRY;
		end
	end

	actor:SetNumberValue("VW_HuntedTeam", team);
end

function Pursuit:CallOff(actor)
	actor:RemoveNumberValue("VW_HuntedTeam");
	actor:ClearAIWaypoints();
	actor.AIMode = Actor.AIMODE_SENTRY;
end

--A hunter given another mode has been given something else to do.
function Pursuit:IsHunting(actor)
	return actor:NumberValueExists("VW_HuntedTeam") and (actor.AIMode == Actor.AIMODE_GOTO or actor.AIMode == Actor.AIMODE_SENTRY);
end

--Humans stay in GOTO after arriving.
function Pursuit:IsIdle(actor)
	local hasArrived = actor.AIMode == Actor.AIMODE_GOTO
		and actor:GetWaypointListSize() == 0
		and actor.MovePathSize == 0
		and not actor.IsWaitingOnNewMovePath;

	return not actor.MOMoveTarget and (hasArrived or actor.AIMode == Actor.AIMODE_SENTRY);
end

function Pursuit:Sees(actor, target)
	local range = actor.AimDistance + FrameMan.PlayerScreenWidth * 0.51;
	local isSeen = false;

	for _, point in ipairs{ target.Pos, target.EyePos } do
		local sight = SceneMan:ShortestDistance(actor.EyePos, point, SceneMan.SceneWrapsX);

		isSeen = isSeen or sight:MagnitudeIsLessThan(range)
			and not SceneMan:CastStrengthRay(actor.EyePos, sight, 6, Vector(), 8, rte.grassID, SceneMan.SceneWrapsX);
	end

	return isSeen;
end

function Pursuit:SearchPoint(team)
	local vessel = self.activity.vessel;
	local revealedPoint = nil;

	for i = 1, 40 do
		local point = vessel and vessel.base:GetRandomPoint()
			or Vector(math.random(0, SceneMan.SceneWidth - 1), math.random(0, SceneMan.SceneHeight - 1));

		if SceneMan:GetTerrMatter(point.X, point.Y) == rte.airID then
			point = SceneMan:MovePointToGround(point, 20, 3);

			if SceneMan:IsUnseen(point.X, point.Y, team) then
				return point;
			end

			revealedPoint = point;
		end
	end

	return revealedPoint;
end

function Pursuit:ChooseDestination(actor, enemies)
	local known = {};
	local brains = {};
	local closest = nil;
	local closestDistance = math.huge;

	for _, enemy in ipairs(enemies) do
		if not SceneMan:IsUnseen(enemy.Pos.X, enemy.Pos.Y, actor.Team) then
			local distance = SceneMan:ShortestDistance(actor.Pos, enemy.Pos, SceneMan.SceneWrapsX).Magnitude;
			table.insert(known, enemy);

			if self.activity.units.isBrain(enemy) then
				table.insert(brains, enemy);
			end

			if distance < closestDistance then
				closest = enemy;
				closestDistance = distance;
			end
		end
	end

	if #brains > 0 and math.random(3) == 1 then
		return brains[math.random(#brains)].Pos;
	elseif closest and math.random() * SceneMan.SceneWidth * 0.3 > closestDistance then
		return closest.Pos;
	elseif #known > 0 then
		return known[math.random(#known)].Pos;
	end

	return self:SearchPoint(actor.Team);
end

function Pursuit:Direct(actor, units)
	local constants = self.activity.constants;
	local isHunting = self:IsHunting(actor);
	local huntedTeam = actor:GetNumberValue("VW_HuntedTeam");
	local isIdle = self:IsIdle(actor);
	local trail = self.trails[actor.UniqueID] or { lostTimer = Timer(), travelTimer = Timer() };
	local followed = MovableMan:ValidMO(actor.MOMoveTarget) and actor.MOMoveTarget;
	local enemies = {};
	local chased = nil;
	local spotted = nil;
	local spottedDistance = math.huge;

	for _, unit in ipairs(units) do
		if unit.Team ~= actor.Team then
			if followed and followed.UniqueID == unit.UniqueID then
				chased = unit;
			end

			if isHunting and (huntedTeam == Activity.NOTEAM or huntedTeam == unit.Team) then
				table.insert(enemies, unit);
			end
		end
	end

	if chased and self:Sees(actor, chased) then
		spotted = chased;
	else
		for _, enemy in ipairs(enemies) do
			local distance = SceneMan:ShortestDistance(actor.Pos, enemy.Pos, SceneMan.SceneWrapsX).Magnitude;

			if distance < spottedDistance and self:Sees(actor, enemy) then
				spotted = enemy;
				spottedDistance = distance;
			end
		end
	end

	--The AI takes up a chase by itself only on seeing its target.
	local isFreshChase = chased and (chased.UniqueID ~= trail.quarryID or not trail.lastSeenPos);
	local seen = spotted or isFreshChase and chased;

	if seen then
		trail.quarryID = seen.UniqueID;
		trail.lastSeenPos = Vector(seen.Pos.X, seen.Pos.Y);
		trail.lostTimer:Reset();
	end

	local isLost = not seen and trail.lostTimer:IsPastSimMS(constants.PursuitLostTime * 1000);

	--The AI takes up a new mode only by seeing it changed, so a unit that has arrived, and stopped, spends a turn in SENTRY before it
	--is sent on, and one underway is redirected without a change, which would cost it its attack.
	if isHunting and isIdle and actor.AIMode == Actor.AIMODE_GOTO then
		actor.AIMode = Actor.AIMODE_SENTRY;
	elseif isHunting and spotted and not (chased and chased.UniqueID == spotted.UniqueID) then
		actor:ClearAIWaypoints();
		actor.MOMoveTarget = spotted;
		actor.AIMode = Actor.AIMODE_GOTO;
	elseif chased and isLost and isHunting then
		actor:ClearAIWaypoints();
		actor:AddAISceneWaypoint(trail.lastSeenPos);
		actor.AIMode = Actor.AIMODE_GOTO;
		trail.lastSeenPos = nil;
		trail.travelTimer:Reset();
	elseif chased and isLost then
		actor.MOMoveTarget = nil;
		actor:ClearMovePath();
	elseif isHunting and isIdle and (isLost or not trail.lastSeenPos) then
		local destination = trail.lastSeenPos or self:ChooseDestination(actor, enemies);

		if destination then
			actor:ClearAIWaypoints();
			actor:AddAISceneWaypoint(destination);
			actor.AIMode = Actor.AIMODE_GOTO;
			trail.lastSeenPos = nil;
			trail.travelTimer:Reset();
		end
	elseif isHunting and not chased and isLost and trail.travelTimer:IsPastSimMS(constants.PursuitTravelTime * 1000) then
		actor:ClearAIWaypoints();
		actor.AIMode = Actor.AIMODE_SENTRY;
	end

	return trail;
end

function Pursuit:Update()
	if self.timer:IsPastSimTimeLimit() then
		self.timer:Reset();

		local units = {};
		local trails = {};

		for actor in MovableMan.Actors do
			if (IsAHuman(actor) or IsACrab(actor)) and actor.Health > 0 then
				table.insert(units, actor);
			end
		end

		for _, actor in ipairs(units) do
			local isCrew = actor.Team == Activity.TEAM_1 and not self.activity.units.isAlly(actor);

			if not isCrew and not actor:IsPlayerControlled() then
				trails[actor.UniqueID] = self:Direct(actor, units);
			end
		end

		self.trails = trails;
	end
end

return Pursuit;
