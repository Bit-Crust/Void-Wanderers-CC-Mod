--Takes players to panels and back. Panels are not actors, so whenever one is nearer to the cursor of the engine's actor selection
--than any unit is, the player is made to observe, in which the engine selects nothing, until a unit is nearer or they let go.
local PanelAccess = {};

function PanelAccess:Initialize(activity)
	self.activity = activity;

	--The engine opens its actor selection after as long a hold, and moves an observing view this much faster than its cursor
	--(GameActivity::Update).
	self.holdTime = 250;
	self.observingSpeed = 1.2;
	self.seamMargin = 200;
	self.cursorColor = 117;
	self.outlineRadius = 27;

	self.modes = { AWAY = 0, POINTING = 1, USING = 2 };
	self.players = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.players[player + 1] = { mode = self.modes.AWAY, holdTimer = Timer() };
	end
end

function PanelAccess:IsHolding(player, panel, number)
	local state = self.players[player + 1];

	return state.panel == panel and state.number == number;
end

function PanelAccess:IsUsing(player, panel, number)
	return self:IsHolding(player, panel, number)
		and self.players[player + 1].mode == self.modes.USING
		and self.activity:GetViewState(player) == Activity.OBSERVE;
end

function PanelAccess:IsBusy(player)
	return self.players[player + 1].mode ~= self.modes.AWAY;
end

function PanelAccess:Forget(player)
	local state = self.players[player + 1];
	state.mode = self.modes.AWAY;
	state.panel = nil;
	state.number = nil;
end

function PanelAccess:Observe(player, pos)
	local activity = self.activity;
	local state = self.players[player + 1];
	local controlled = activity:GetControlledActor(player);

	if MovableMan:IsActor(controlled) then
		state.unit = MOHandle(controlled);
	end

	--A player observing without a brain keeps their controlled actor even once it is deleted, and the engine then reads it
	--(GameActivity::Update). One who has lost their brain is made to let go of it, so for an update they are said to have.
	--TODO: For the next release, a controlled actor should be let go of when it is deleted, whatever the view state.
	if controlled and not activity:PlayerHadBrain(player) then
		activity:SetPlayerHadBrain(player, true);
		state.isLettingGo = true;
	end

	activity:SetObservationTarget(pos, player);
	activity:SetViewState(Activity.OBSERVE, player);
end

function PanelAccess:Use(player, panel, number)
	local activity = self.activity;
	local state = self.players[player + 1];

	self:Observe(player, panel:Positions()[number]);
	FrameMan:ClearScreenText(activity:ScreenOfPlayer(player));

	state.mode = self.modes.USING;
	state.panel = panel;
	state.number = number;
	--Whatever was held to get here is not meant for the panel.
	state.awaitsRelease = true;
	activity.firePressState[player] = activity.pressStates.STALE;
	activity.holdTimer[player + 1]:Reset();
end

function PanelAccess:TakeUnit(player, unit)
	local isTaken = unit ~= nil and self.activity:SwitchToActor(unit, player, Activity.TEAM_1);

	if isTaken then
		FrameMan:ClearScreenText(self.activity:ScreenOfPlayer(player));
		self:Forget(player);
	end

	return isTaken;
end

function PanelAccess:IsFree(player, unit)
	return unit.Team == Activity.TEAM_1
		and unit:IsControllable()
		and unit.PlayerControllable
		and not unit:IsDead()
		and not unit:IsPlayerControlled()
		and not self.activity:IsOtherPlayerBrain(unit, player);
end

--Goes back to the unit the player came from, or else to the nearest. Whoever has none stays, or watches the landing zone.
function PanelAccess:Leave(player, pos)
	local activity = self.activity;
	local state = self.players[player + 1];
	local unit = state.unit and state.unit:actor();

	if not self:TakeUnit(player, unit and self:IsFree(player, unit) and unit or self:NearestUnit(player, pos)) and activity.isOnMission then
		activity.panels.lz:GiveTo(player);
	end
end

--The engine goes through units from left to right, and around from the last to the first (MovableMan::GetNextTeamActor), but only
--from an actor. Next is a direction of 1, and previous of -1.
function PanelAccess:AdjacentUnit(player, pos, direction)
	local adjacent = nil;
	local shortest = math.huge;

	for actor in MovableMan.Actors do
		local distance = (actor.Pos.X - pos.X) * direction % SceneMan.SceneWidth;

		if distance < shortest and self:IsFree(player, actor) then
			adjacent = actor;
			shortest = distance;
		end
	end

	return adjacent;
end

--As the engine's actor selection finds it.
function PanelAccess:NearestUnit(player, pos)
	local distance = Vector();
	local unit = MovableMan:GetClosestTeamActor(Activity.TEAM_1, player, pos, SceneMan.SceneWidth, distance, true, nil);

	return unit, unit and distance.Magnitude or math.huge;
end

--A panel another player is at can't be gone to, unless it is for any number of them.
function PanelAccess:NearestPanel(player, pos, limit)
	local nearest = nil;
	local nearestNumber = nil;

	for _, panel in pairs(self.activity.panels) do
		if panel.isOn then
			for number, panelPos in ipairs(panel:Positions()) do
				local distance = SceneMan:ShortestDistance(pos, panelPos, true).Magnitude;
				local holder = panel:Holder(number);

				if distance < limit and (panel.isShared or not holder or holder == player) then
					nearest = panel;
					nearestNumber = number;
					limit = distance;
				end
			end
		end
	end

	return nearest, nearestNumber;
end

--The engine's actor selection may have the cursor nearest to a panel.
function PanelAccess:UpdateSelection(player)
	local pos = CameraMan:GetScrollTarget(self.activity:ScreenOfPlayer(player));
	local unit, distance = self:NearestUnit(player, pos);

	if self:NearestPanel(player, pos, distance) then
		local state = self.players[player + 1];

		--The engine leaves its ring around the unit it had marked.
		if unit and unit.PieMenu then
			unit.PieMenu:SetAnimationModeToNormal();
		end

		state.pos = Vector(pos.X, pos.Y);
		state.mode = self.modes.POINTING;
		self:Observe(player, state.pos);
	end
end

--Whoever has no brain in the scene needs an actor to control, or the engine picks one and leaves the actor selection.
function PanelAccess:ReturnToSelection(player, unit)
	local activity = self.activity;
	local state = self.players[player + 1];

	if MovableMan:IsActor(activity:GetControlledActor(player)) or activity:SwitchToActor(unit, player, Activity.TEAM_1) then
		activity:SetActorSelectCursor(state.pos, player);
		activity:SetViewState(Activity.ACTORSELECT, player);
		state.mode = self.modes.AWAY;
	end
end

function PanelAccess:UpdatePointing(player, controller)
	local activity = self.activity;
	local state = self.players[player + 1];
	local screen = activity:ScreenOfPlayer(player);

	state.pos = state.pos + SceneMan:ShortestDistance(state.pos, CameraMan:GetScrollTarget(screen), true) / self.observingSpeed;
	SceneMan:ForceBounds(state.pos);
	activity:SetObservationTarget(state.pos, player);

	local unit, distance = self:NearestUnit(player, state.pos);
	local panel, number = self:NearestPanel(player, state.pos, distance);
	local isChosen = controller:IsState(Controller.ACTOR_NEXT)
		or controller:IsState(Controller.ACTOR_PREV)
		or controller:IsState(Controller.PRESS_PRIMARY)
		or controller:IsState(Controller.PRESS_FACEBUTTON);

	if controller:IsState(Controller.PRESS_SECONDARY) then
		if state.panel and state.panel.isOn then
			self:Use(player, state.panel, state.number);
		else
			self:Leave(player, state.pos);
		end
	elseif isChosen and panel then
		self:Use(player, panel, number);
	elseif isChosen then
		self:TakeUnit(player, unit);
	elseif not panel and unit then
		self:ReturnToSelection(player, unit);
	else
		local radius = activity.CursorTimer:AlternateReal(150) and 6 or 8;
		local corner = Vector(self.outlineRadius, self.outlineRadius);

		if panel then
			local panelPos = panel:Positions()[number];
			PrimitiveMan:DrawBoxPrimitive(screen, panelPos - corner, panelPos + corner, self.cursorColor);
		end

		PrimitiveMan:DrawCirclePrimitive(screen, state.pos, radius, self.cursorColor);
		FrameMan:SetScreenText(panel and panel.name or "", screen, 0, 1, false);
	end
end

function PanelAccess:UpdateUse(player, controller)
	local activity = self.activity;
	local state = self.players[player + 1];
	local pos = state.panel.isOn and state.panel:Positions()[state.number];
	local isHeld = controller:IsState(Controller.ACTOR_NEXT_PREP) or controller:IsState(Controller.ACTOR_PREV_PREP);
	local direction = controller:IsState(Controller.ACTOR_NEXT) and 1 or controller:IsState(Controller.ACTOR_PREV) and -1 or 0;
	local adjacent = pos and direction ~= 0 and not state.awaitsRelease and self:AdjacentUnit(player, pos, direction);

	if not isHeld or state.awaitsRelease then
		state.holdTimer:Reset();
	end

	if not pos then
		self:Leave(player, CameraMan:GetScrollTarget(activity:ScreenOfPlayer(player)));
	elseif controller:IsState(Controller.ACTOR_BRAIN) and MovableMan:IsActor(activity:GetPlayerBrain(player)) then
		self:TakeUnit(player, activity:GetPlayerBrain(player));
	elseif adjacent then
		self:TakeUnit(player, adjacent);
	else
		if state.holdTimer:IsPastRealMS(self.holdTime) then
			state.mode = self.modes.POINTING;
			state.pos = Vector(pos.X, pos.Y);
		end

		state.awaitsRelease = state.awaitsRelease and isHeld;

		--The engine has moved the view by the player's input before this, and will again. A scroll target taken over the seam of a
		--wrapping scene and back in one update throws the screen a scene's width away, so what the engine moves is kept off it.
		local target = Vector(pos.X, pos.Y);

		if SceneMan.SceneWrapsX and state.mode == self.modes.USING then
			target.X = math.max(self.seamMargin, math.min(SceneMan.SceneWidth - self.seamMargin, target.X));
		end

		activity:SetObservationTarget(target, player);
		CameraMan:SetScrollTarget(pos, 0.1, activity:ScreenOfPlayer(player));
	end
end

function PanelAccess:UpdateAway(player, controller, viewState)
	local activity = self.activity;
	local state = self.players[player + 1];

	if viewState == Activity.ACTORSELECT then
		self:UpdateSelection(player);
	elseif state.panel then
		--The engine's actor selection, begun at a panel, is over. If nothing came of it, the player is still at the panel.
		if state.panel.isOn and (viewState == Activity.DEATHWATCH or controller:IsState(Controller.PRESS_SECONDARY)) then
			self:Use(player, state.panel, state.number);
		else
			self:Forget(player);
		end
	elseif
		activity.isOnMission
		and viewState ~= Activity.OBSERVE
		and not activity:GetPlayerBrain(player)
		and not activity:GetControlledActor(player)
	then
		activity.panels.lz:GiveTo(player);
	end
end

function PanelAccess:Update()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local state = self.players[player + 1];
		local controller = activity:GetPlayerController(player);

		if state.isLettingGo then
			state.isLettingGo = false;
			activity:SetPlayerHadBrain(player, false);
			activity:GetBanner(GUIBanner.RED, player):ClearText();
		end

		if activity.units.isPlayerAlive(activity, player) then
			--The engine turns to the death of the unit the player left, though they are not with it.
			if self:IsBusy(player) and activity:GetViewState(player) == Activity.DEATHWATCH then
				activity:SetViewState(Activity.OBSERVE, player);
			end

			local viewState = activity:GetViewState(player);

			--Something else may have given the player a unit.
			if self:IsBusy(player) and viewState ~= Activity.OBSERVE then
				self:Forget(player);
			end

			if state.mode == self.modes.POINTING then
				self:UpdatePointing(player, controller);
			elseif state.mode == self.modes.USING then
				self:UpdateUse(player, controller);
			else
				self:UpdateAway(player, controller, viewState);
			end
		else
			self:Forget(player);
		end
	end
end

return PanelAccess;
