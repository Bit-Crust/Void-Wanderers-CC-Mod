local Orders = {};

function Orders:Initialize(activity)
	self.activity = activity;

	--The first is whatever suits what is pointed at.
	self.list = {
		{},
		{ Name = "SENTRY", Mode = Actor.AIMODE_SENTRY },
		{ Name = "PATROL", Mode = Actor.AIMODE_PATROL },
		{ Name = "GOLD DIG", Mode = Actor.AIMODE_GOLDDIG },
		{ Name = "BRAIN HUNT", Mode = Actor.AIMODE_BRAINHUNT },
	};

	self.modeNames = {
		[Actor.AIMODE_GOTO] = "GO TO",
		[Actor.AIMODE_SQUAD] = "SQUAD",
		[Actor.AIMODE_SENTRY] = "SENTRY",
		[Actor.AIMODE_PATROL] = "PATROL",
		[Actor.AIMODE_GOLDDIG] = "GOLD DIG",
		[Actor.AIMODE_BRAINHUNT] = "BRAIN HUNT",
	};

	self.tapSize = 10;
	self.reach = 20;
	self.doubleTapTime = 350;
	self.ownColor = 117;
	self.allyColor = 5;

	self.pending = {};
	self.players = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.players[player + 1] = { selectedIDs = {}, order = 1, tapTimer = Timer() };
	end
end

function Orders:FindActor(uniqueID)
	local object = MovableMan:FindObjectByUniqueID(uniqueID);

	return object and MovableMan:IsActor(object) and ToActor(object) or nil;
end

function Orders:IsSoldier(actor)
	return (IsAHuman(actor) or IsACrab(actor)) and not actor:IsDead();
end

function Orders:IsSeen(actor)
	return not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1);
end

function Orders:IsCommandable(actor, player)
	return self:IsSoldier(actor)
		and actor.Team == Activity.TEAM_1
		and (actor.PlayerControllable or self.activity.units.isAlly(actor) and not self.activity.command:Refusal(actor))
		and not actor:IsPlayerControlled()
		and not self.activity:IsOtherPlayerBrain(actor, player);
end

--Allies reveal nothing around them, so one sent into the dark stays selected but can't be picked there.
function Orders:IsSelectable(actor, player)
	return self:IsCommandable(actor, player) and (not self.activity.units.isAlly(actor) or self:IsSeen(actor));
end

function Orders:SelectedUnits(player)
	local units = {};

	for _, uniqueID in ipairs(self.players[player + 1].selectedIDs) do
		local unit = self:FindActor(uniqueID);

		if unit and self:IsCommandable(unit, player) then
			table.insert(units, unit);
		end
	end

	return units;
end

--Brains are not swept up with the rest, and are only selected when pointed at.
function Orders:SelectAll(player)
	local units = self.activity.units;
	local state = self.players[player + 1];
	state.selectedIDs = {};

	for actor in MovableMan.Actors do
		if self:IsSelectable(actor, player) and not units.isAnyBrain(actor) and not units.isAlly(actor) then
			table.insert(state.selectedIDs, actor.UniqueID);
		end
	end
end

function Orders:SelectWithin(player, corner, span)
	local state = self.players[player + 1];
	local selected = {};
	state.selectedIDs = {};

	for _, uniqueID in ipairs(state.adding and state.previousIDs or {}) do
		table.insert(state.selectedIDs, uniqueID);
		selected[uniqueID] = true;
	end

	for actor in MovableMan.Actors do
		if self:IsSelectable(actor, player) and not self.activity.units.isAnyBrain(actor) and not selected[actor.UniqueID] then
			local offset = SceneMan:ShortestDistance(corner, actor.Pos, true);

			if offset.X >= math.min(0, span.X) and offset.X <= math.max(0, span.X) and offset.Y >= math.min(0, span.Y) and offset.Y <= math.max(0, span.Y) then
				table.insert(state.selectedIDs, actor.UniqueID);
			end
		end
	end
end

--Returns the closest soldier in reach of the position that can be selected, and the closest that can be seen at all.
function Orders:SoldiersAt(player, pos)
	local selectable, selectableDistance, soldier, soldierDistance;

	for actor in MovableMan.Actors do
		if self:IsSoldier(actor) then
			local distance = SceneMan:ShortestDistance(pos, actor.Pos, true).Magnitude;

			if distance < math.max(self.reach, actor.IndividualRadius) then
				if (not selectable or distance < selectableDistance) and self:IsSelectable(actor, player) then
					selectable = actor;
					selectableDistance = distance;
				end

				if (not soldier or distance < soldierDistance) and self:IsSeen(actor) then
					soldier = actor;
					soldierDistance = distance;
				end
			end
		end
	end

	return selectable, soldier;
end

function Orders:Leader(unit)
	local order = self.pending[unit.UniqueID];

	if order then
		return order.mode == Actor.AIMODE_SQUAD and self:FindActor(order.targetID) or nil;
	end

	local leader = unit.AIMode == Actor.AIMODE_SQUAD and MovableMan:GetMOFromID(unit:GetAIMOWaypointID());

	return leader and MovableMan:IsActor(leader) and ToActor(leader) or nil;
end

--Returns whoever is at the head of the unit's squad, itself if nobody else.
function Orders:Head(unit)
	local passed = {};
	local head = unit;
	local leader = self:Leader(unit);

	while leader and not passed[leader.UniqueID] do
		passed[leader.UniqueID] = true;
		head = leader;
		leader = self:Leader(leader);
	end

	return head;
end

--Squads and loners, the player's own before allied ones.
function Orders:Groups(player)
	local groups = {};
	local groupsByHead = {};

	for actor in MovableMan.Actors do
		if self:IsSelectable(actor, player) then
			local headID = self:Head(actor).UniqueID;
			local group = groupsByHead[headID];

			if not group then
				group = { headID = headID, ids = {}, pos = Vector(actor.Pos.X, actor.Pos.Y), isOwn = false };
				groupsByHead[headID] = group;
				table.insert(groups, group);
			end

			if actor.UniqueID == headID then
				group.pos = Vector(actor.Pos.X, actor.Pos.Y);
			end

			group.isOwn = group.isOwn or not self.activity.units.isAlly(actor);
			table.insert(group.ids, actor.UniqueID);
		end
	end

	table.sort(groups, function(a, b)
		if a.isOwn ~= b.isOwn then
			return a.isOwn;
		end

		return a.headID < b.headID;
	end);

	return groups;
end

function Orders:StepGroup(player, direction)
	local groups = self:Groups(player);

	if #groups == 0 then
		return;
	end

	local first = self:SelectedUnits(player)[1];
	local headID = first and self:Head(first).UniqueID;
	local index = direction > 0 and 0 or 1;

	for i, group in ipairs(groups) do
		if group.headID == headID then
			index = i;
		end
	end

	local group = groups[(index - 1 + direction) % #groups + 1];
	self.players[player + 1].selectedIDs = group.ids;
	self.activity:SetObservationTarget(group.pos, player);
end

--The AI takes up an order only when it finds the unit's mode changed, so one given to a unit already in that mode, as in sending it
--somewhere else, goes unheeded. Every unit is left without a mode until its AI has been updated, and is given the order after.
--TODO: For the next release, the AI should start over when its unit's waypoints are cleared.
function Orders:Give(unit, mode, target, pos)
	unit.AIMode = Actor.AIMODE_NONE;

	self.pending[unit.UniqueID] = {
		mode = mode,
		targetID = target and target.UniqueID,
		pos = pos and Vector(pos.X, pos.Y),
		updates = SettingsMan.AIUpdateInterval * 2,
	};
end

function Orders:Update()
	for uniqueID, order in pairs(self.pending) do
		local unit = self:FindActor(uniqueID);
		order.updates = order.updates - 1;

		if not unit then
			self.pending[uniqueID] = nil;
		elseif order.updates <= 0 and not unit.IsWaitingOnNewMovePath then
			local target = order.targetID and self:FindActor(order.targetID);

			unit:ClearAIWaypoints();
			unit.AIMode = order.mode;

			if target then
				unit:AddAIMOWaypoint(target);
				unit:UpdateMovePath();
			elseif order.pos then
				--The AI asks for the path itself; with the waypoint already taken off for it, it would think it had arrived.
				unit:AddAISceneWaypoint(order.pos);
			elseif order.targetID then
				unit.AIMode = Actor.AIMODE_SENTRY;
			end

			self.pending[uniqueID] = nil;
		end
	end
end

--Units whose leader is sent along with them keep following.
function Orders:Send(units, target, pos)
	local sentIDs = {};

	for _, unit in ipairs(units) do
		sentIDs[unit.UniqueID] = true;
	end

	for _, unit in ipairs(units) do
		local leader = self:Leader(unit);

		if not leader or not sentIDs[leader.UniqueID] then
			self:Give(unit, Actor.AIMODE_GOTO, target, pos);
		end
	end
end

function Orders:FormSquad(units, leader)
	local following = {};

	for _, unit in ipairs(units) do
		following[unit.UniqueID] = unit.UniqueID ~= leader.UniqueID;
	end

	--A leader who follows any of the units, however indirectly, would have the squad going in circles.
	local passed = {};
	local ahead = self:Leader(leader);

	while ahead and not passed[ahead.UniqueID] do
		if following[ahead.UniqueID] then
			self:Give(leader, Actor.AIMODE_SENTRY);
			break;
		end

		passed[ahead.UniqueID] = true;
		ahead = self:Leader(ahead);
	end

	for _, unit in ipairs(units) do
		if following[unit.UniqueID] then
			self:Give(unit, Actor.AIMODE_SQUAD, leader);
		end
	end
end

--Returns the name of the order the units would be given at the position, its mode and whom it concerns.
function Orders:OrderAt(player, units, pos)
	local order = self.list[self.players[player + 1].order];

	if order.Mode then
		return order.Name, order.Mode;
	end

	local _, soldier = self:SoldiersAt(player, pos);

	if not soldier then
		return "GO", Actor.AIMODE_GOTO;
	elseif soldier.Team ~= Activity.TEAM_1 then
		return "PURSUE", Actor.AIMODE_GOTO, soldier;
	elseif #units == 1 and units[1].UniqueID == soldier.UniqueID then
		return "SENTRY", Actor.AIMODE_SENTRY;
	end

	return "FOLLOW", Actor.AIMODE_SQUAD, soldier;
end

function Orders:Order(player, units, pos)
	local _, mode, target = self:OrderAt(player, units, pos);

	if mode == Actor.AIMODE_GOTO then
		self:Send(units, target, not target and pos or nil);
	elseif mode == Actor.AIMODE_SQUAD then
		self:FormSquad(units, target);
	else
		for _, unit in ipairs(units) do
			self:Give(unit, mode);
		end
	end

	for _, unit in ipairs(units) do
		unit:FlashWhite(50);
	end

	self.players[player + 1].order = 1;
end

--The rest of the unit's squad, or else all on the screen that are of its kind and side.
function Orders:SelectAlike(player, unit)
	local isAlly = self.activity.units.isAlly(unit);
	local screen = self.activity:ScreenOfPlayer(player);
	local reach = Vector(FrameMan.PlayerScreenWidth * 0.5, FrameMan.PlayerScreenHeight * 0.5);
	local center = CameraMan:GetOffset(screen) + reach;
	local headID = self:Head(unit).UniqueID;
	local squadIDs = {};
	local alikeIDs = {};

	for actor in MovableMan.Actors do
		if self:IsSelectable(actor, player) then
			local offset = SceneMan:ShortestDistance(center, actor.Pos, true);

			if self:Head(actor).UniqueID == headID then
				table.insert(squadIDs, actor.UniqueID);
			end

			if
				actor:GetModuleAndPresetName() == unit:GetModuleAndPresetName()
				and self.activity.units.isAlly(actor) == isAlly
				and math.abs(offset.X) <= reach.X
				and math.abs(offset.Y) <= reach.Y
			then
				table.insert(alikeIDs, actor.UniqueID);
			end
		end
	end

	self.players[player + 1].selectedIDs = #squadIDs > 1 and squadIDs or alikeIDs;
end

function Orders:Tap(player, pos)
	local state = self.players[player + 1];
	local unit = self:SoldiersAt(player, pos);
	local uniqueID = unit and unit.UniqueID;

	if state.adding then
		if unit then
			local selectedIDs = {};
			local wasSelected = false;

			for _, selectedID in ipairs(state.selectedIDs) do
				if selectedID == uniqueID then
					wasSelected = true;
				else
					table.insert(selectedIDs, selectedID);
				end
			end

			if not wasSelected then
				table.insert(selectedIDs, uniqueID);
			end

			state.selectedIDs = selectedIDs;
		end
	elseif unit and state.tappedID == uniqueID and state.tapTimer.ElapsedRealTimeMS < self.doubleTapTime then
		self:SelectAlike(player, unit);
		uniqueID = nil;
	else
		state.selectedIDs = { uniqueID };
	end

	state.tappedID = not state.adding and uniqueID or nil;
	state.tapTimer:Reset();
end

function Orders:CancelBox(player)
	self.players[player + 1].corner = nil;
end

--Takes back the latest of what the player has begun, and returns whether there was anything.
function Orders:BackOut(player)
	local state = self.players[player + 1];

	if state.corner then
		state.selectedIDs = state.previousIDs;
		state.corner = nil;
	elseif state.order > 1 then
		state.order = 1;
	elseif #self:SelectedUnits(player) > 0 then
		state.selectedIDs = {};
	else
		return false;
	end

	return true;
end

--Returns the lines to show.
function Orders:UpdatePage(player, pos, controller)
	local state = self.players[player + 1];
	local screen = self.activity:ScreenOfPlayer(player);
	local isHoldingStep = controller:IsState(Controller.ACTOR_NEXT_PREP) or controller:IsState(Controller.ACTOR_PREV_PREP);
	local step = controller:IsState(Controller.ACTOR_NEXT) and 1 or controller:IsState(Controller.ACTOR_PREV) and -1 or 0;

	--The step comes on release, also of a key that was held for adding.
	if step ~= 0 and not state.usedHold and not state.corner then
		self:StepGroup(player, step);
	end

	if not isHoldingStep then
		state.usedHold = false;
	end

	if controller:IsState(Controller.WEAPON_PICKUP) then
		state.order = state.order % #self.list + 1;
	elseif controller:IsState(Controller.WEAPON_DROP) then
		state.order = (state.order - 2) % #self.list + 1;
	end

	--The controller reports no WEAPON_FIRE while Next or Prev is held, nor for a moment after.
	if controller:IsState(Controller.PRESS_PRIMARY) and not state.corner then
		state.corner = Vector(pos.X, pos.Y);
		state.isBox = false;
		state.adding = isHoldingStep;
		state.usedHold = isHoldingStep;
		state.previousIDs = state.selectedIDs;
	end

	if state.corner then
		local span = SceneMan:ShortestDistance(state.corner, pos, true);
		state.isBox = state.isBox or span.Largest > self.tapSize;

		if state.isBox then
			self:SelectWithin(player, state.corner, span);
			PrimitiveMan:DrawBoxPrimitive(screen, state.corner, state.corner + span, self.ownColor);
		end

		if not controller:IsState(Controller.PRIMARY_ACTION) then
			if not state.isBox then
				self:Tap(player, state.corner);
			end

			state.corner = nil;
		end
	elseif controller:IsState(Controller.WEAPON_RELOAD) then
		local units = self:SelectedUnits(player);

		if #units > 0 then
			self:Order(player, units, pos);
		else
			self:SelectAll(player);
		end
	end

	local units = self:SelectedUnits(player);
	self:Draw(screen, units);

	if not state.corner then
		self:DrawHint(player, screen, units, pos);
	end

	if #units == 0 then
		return {
			"NO UNITS SELECTED",
			"Fire - Select, hold for a box",
			"Reload - Select all",
			"Next / Prev Unit - Step through squads",
		};
	end

	local allies = 0;

	for _, unit in ipairs(units) do
		allies = allies + (self.activity.units.isAlly(unit) and 1 or 0);
	end

	return {
		#units .. " UNIT" .. (#units > 1 and "S" or "") .. " SELECTED" .. (allies > 0 and ", " .. allies .. " ALLIED" or ""),
		"< " .. self:OrderAt(player, units, pos) .. " >",
		"Reload - Give order",
		"Pick up / Drop - Change order",
		"Hold Next Unit and Fire - Add or remove",
	};
end

--Says what a press would do where the player points.
function Orders:DrawHint(player, screen, units, pos)
	local selectable, soldier = self:SoldiersAt(player, pos);
	local hint = nil;

	if #units > 0 then
		hint = self:OrderAt(player, units, pos);
	elseif selectable then
		hint = "SELECT";
	elseif soldier and soldier.Team == Activity.TEAM_1 and self.activity.units.isAlly(soldier) then
		hint = self.activity.command:Refusal(soldier);
	end

	if hint then
		PrimitiveMan:DrawTextPrimitive(screen, pos + Vector(0, 9), hint, true, 1);
	end
end

function Orders:Draw(screen, units)
	for _, unit in ipairs(units) do
		local pending = self.pending[unit.UniqueID];
		local leader = self:Leader(unit);
		local mode = pending and pending.mode or unit.AIMode;
		local color = self.activity.units.isAlly(unit) and self.allyColor or self.ownColor;
		local destination = leader and leader.Pos;

		if not leader and mode == Actor.AIMODE_GOTO then
			local target = pending and pending.targetID and self:FindActor(pending.targetID);
			destination = target and target.Pos or pending and pending.pos or not pending and unit:GetLastAIWaypoint();
		end

		PrimitiveMan:DrawCirclePrimitive(screen, unit.Pos, unit.IndividualRadius, color);

		if destination then
			PrimitiveMan:DrawLinePrimitive(screen, unit.Pos, unit.Pos + SceneMan:ShortestDistance(unit.Pos, destination, true), color);

			if not leader then
				PrimitiveMan:DrawCirclePrimitive(screen, destination, 3, color);
			end
		end

		if self.modeNames[mode] then
			PrimitiveMan:DrawTextPrimitive(screen, unit.Pos + Vector(0, unit.IndividualRadius + 2), self.modeNames[mode], true, 1);
		end
	end
end

return Orders;
