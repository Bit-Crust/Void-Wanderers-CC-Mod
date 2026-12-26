local FreeCam = {};

function FreeCam:Initialize(activity)
	self.activity = activity;

	--The engine opens its actor selection after as long a hold (GameActivity::Update).
	self.holdTime = 250;
	self.tapSize = 10;
	self.mountRadius = 18;
	self.panelRadius = 24;
	self.zoneRadius = 60;
	self.placeColor = 50;
	self.pointedColor = 117;

	self.panelNames = {
		{ key = "ship", name = "SHIP PANEL" },
		{ key = "storage", name = "STORAGE PANEL" },
		{ key = "clones", name = "CLONES PANEL" },
		{ key = "itemShop", name = "ITEM SHOP" },
		{ key = "cloneShop", name = "CLONE SHOP" },
	};

	self.orders = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Orders.lua");
	self.orders:Initialize(activity);

	self.players = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.players[player + 1] = { isOpen = false, holdTimer = Timer(), turretChoice = 1, bombChoice = 1 };
		activity:SetViewState(Activity.NORMAL, player);
	end
end

function FreeCam:Open(player)
	local activity = self.activity;
	local state = self.players[player + 1];
	local controlled = activity:GetControlledActor(player);
	local pos = CameraMan:GetScrollTarget(activity:ScreenOfPlayer(player));

	state.pos = Vector(pos.X, pos.Y);
	state.unitID = MovableMan:IsActor(controlled) and controlled.UniqueID or nil;

	--A player observing without a brain keeps their controlled actor even once it is deleted, and the engine then reads it
	--(GameActivity::Update). One who has lost their brain is made to let go of it, so for an update they are said to have.
	--TODO: For the next release, a controlled actor should be let go of when it is deleted, whatever the view state.
	if controlled and not activity:PlayerHadBrain(player) then
		activity:SetPlayerHadBrain(player, true);
		state.lettingGo = true;
	end

	--The engine's actor selection leaves its ring around whoever it had marked.
	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_1 and actor.PieMenu then
			actor.PieMenu:SetAnimationModeToNormal();
		end
	end

	activity:SetObservationTarget(state.pos, player);
	activity:SetViewState(Activity.OBSERVE, player);
	FrameMan:ClearScreenText(activity:ScreenOfPlayer(player));

	state.isOpen = true;
	state.panel = nil;
	state.returnsToUnit = false;
	state.isHolding = false;
	--Whatever hold led here is spent.
	state.usedHold = true;
	state.steppedKey = nil;
	state.press = nil;
	self.orders:Clear(player);
end

--Who is at a panel, if anyone. Only one player can be.
function FreeCam:PanelUser(key)
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local state = self.players[player + 1];

		if state.isOpen and state.panel == key then
			return player;
		end
	end

	return nil;
end

--Whoever comes to a panel straight from a unit goes straight back to one. One already in use is only gone to.
function FreeCam:OpenPanel(player, key)
	local state = self.players[player + 1];
	local isFree = not self:PanelUser(key);

	if not state.isOpen then
		self:Open(player);
		state.returnsToUnit = isFree;
	end

	local pos = self.activity.panels[key].pos;

	state.panel = isFree and key or nil;
	state.press = nil;
	state.awaitsRelease = true;
	state.pos = Vector(pos.X, pos.Y);
	self.activity:SetObservationTarget(state.pos, player);
end

function FreeCam:ClosePanel(player)
	local state = self.players[player + 1];

	state.steppedKey = state.panel;
	state.panel = nil;

	if state.returnsToUnit then
		self:Close(player);
	end
end

--Takes back the latest of what the player has begun, and returns whether there was anything.
function FreeCam:BackOut(player)
	local state = self.players[player + 1];
	local press = state.press;

	if press then
		if press.moved and not press.mount then
			self.orders:Select(player, press.previousIDs);
		end

		state.press = nil;
		return true;
	end

	return self.orders:BackOut(player);
end

function FreeCam:HeldByOthers(player)
	local activity = self.activity;
	local held = {};

	for other = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local controlled = activity:GetControlledActor(other);

		if other ~= player and MovableMan:IsActor(controlled) then
			held[controlled.UniqueID] = true;
		end
	end

	return held;
end

--One whose player is choosing another is in the AI's hands but still theirs.
function FreeCam:IsTakeable(actor, player, held)
	return actor.Team == Activity.TEAM_1
		and actor:IsControllable()
		and actor.PlayerControllable
		and not actor:IsDead()
		and not held[actor.UniqueID]
		and not self.activity:IsOtherPlayerBrain(actor, player);
end

--The unit last held, or else any that no other player holds.
function FreeCam:FindUnit(player)
	local held = self:HeldByOthers(player);
	local unit = nil;

	--Units added this update are not among the actors yet, as at the start of a mission.
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if self:IsTakeable(actor, player, held) then
			if actor.UniqueID == self.players[player + 1].unitID then
				return actor;
			end

			unit = unit or actor;
		end
	end end

	return unit;
end

--As in the engine's actor selection, however far.
function FreeCam:NearestUnit(player, pos)
	local held = self:HeldByOthers(player);
	local unit, unitDistance;

	for actor in MovableMan.Actors do
		if self:IsTakeable(actor, player, held) then
			local distance = SceneMan:ShortestDistance(pos, actor.Pos, true).Magnitude;

			if not unit or distance < unitDistance then
				unit = actor;
				unitDistance = distance;
			end
		end
	end

	return unit;
end

--Whoever has no brain in the scene needs an actor to control, or the engine picks one and leaves the actor selection.
function FreeCam:Take(player, unit)
	local state = self.players[player + 1];

	--The engine refuses, with an error sound, to switch to a unit under control, even the player's own.
	if not unit:IsPlayerControlled() then
		self.activity:SwitchToActor(unit, player, Activity.TEAM_1);
	end

	self.activity:SetViewState(Activity.NORMAL, player);
	state.isOpen = false;
	state.press = nil;
end

function FreeCam:Close(player)
	local unit = self:FindUnit(player);

	if unit then
		self:Take(player, unit);
	end

	return unit;
end

--The engine's update comes before the activity's and tries the whole team for each player it finds without a unit, sounding an
--error for every one already taken. Units are handed out before its first update, and whoever is left without one observes.
function FreeCam:AssignUnits()
	local activity = self.activity;
	local unitless = {};
	local watched = nil;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity.units.isPlayerAlive(activity, player) then
			local controlled = activity:GetControlledActor(player);
			local unit = MovableMan:IsActor(controlled) and controlled or self:Close(player);

			if unit then
				watched = unit;
			else
				table.insert(unitless, player);
			end
		end
	end

	for _, player in ipairs(unitless) do
		self:Open(player);

		if watched then
			activity:SetObservationTarget(watched.Pos, player);
		end
	end
end

--What the scene has that is used where it stands.
function FreeCam:Places(player)
	local activity = self.activity;
	local vessel = activity.vessel;

	if activity.isOnMission then
		return { { key = "zone", name = "LANDING ZONE", pos = activity.landingZone.center, area = activity.landingZone.area, isZone = true } };
	end

	local places = { { key = "deck", name = "LANDING DECK", pos = vessel.beamArea:GetCenterPoint(), area = vessel.beamArea, isDeck = true } };

	if not vessel:turretsManned() then
		for mount = 1, vessel.turrets do
			local turret = vessel:turretMount(mount).turret;

			table.insert(places, {
				key = "mount" .. mount,
				name = turret and turret.Preset or "EMPTY MOUNT",
				pos = vessel:turretMountPosition(activity, mount),
				radius = self.mountRadius,
				mount = mount,
			});
		end
	end

	if not activity.units.isPlayerAlive(activity, player) then
		return places;
	end

	for _, panelName in ipairs(self.panelNames) do
		local panel = activity.panels[panelName.key];
		local user = self:PanelUser(panelName.key);

		if panel.isOn and (not user or user == player) then
			table.insert(places, { key = panelName.key, name = panelName.name, pos = panel.pos, radius = self.panelRadius, panel = panel });
		end
	end

	return places;
end

--A mount or panel is covered by a unit that is closer; the landing deck and zone lie behind everything.
function FreeCam:PlaceAt(places, pos, unit)
	local pointed = nil;
	local pointedDistance = unit and SceneMan:ShortestDistance(pos, unit.Pos, true).Magnitude or math.huge;

	for _, place in ipairs(places) do
		local distance = SceneMan:ShortestDistance(pos, place.pos, true).Magnitude;

		if place.radius and distance < place.radius and distance < pointedDistance then
			pointed = place;
			pointedDistance = distance;
		end
	end

	return pointed or self:AreaAt(places, pos);
end

function FreeCam:AreaAt(places, pos)
	for _, place in ipairs(places) do
		if place.area and (place.area:IsInside(pos) or place.isZone and SceneMan:ShortestDistance(pos, place.pos, true).Magnitude < self.zoneRadius) then
			return place;
		end
	end

	return nil;
end

function FreeCam:Step(player, places, direction)
	local state = self.players[player + 1];
	local stops = self.orders:Groups(player);

	for _, place in ipairs(places) do
		table.insert(stops, { key = place.key, ids = {}, pos = place.pos });
	end

	local first = self.orders:SelectedUnits(player)[1];
	local key = state.panel or first and self.orders:Head(first).UniqueID or state.steppedKey;
	local index = direction > 0 and 0 or 1;

	for i, stop in ipairs(stops) do
		if stop.key == key then
			index = i;
		end
	end

	local stop = stops[(index - 1 + direction) % #stops + 1];

	self.orders:Select(player, stop.ids);
	self.activity:SetObservationTarget(stop.pos, player);
	state.steppedKey = stop.key;
	state.panel = nil;
	state.returnsToUnit = false;
end

--The unit that would be taken were Next or Prev let go of now.
function FreeCam:UnitToTake(player, state)
	if
		state.isHolding
		and not state.usedHold
		and not state.press
		and state.holdTimer:IsPastSimMS(self.holdTime)
		and self.activity.units.isPlayerAlive(self.activity, player)
	then
		return self:NearestUnit(player, state.pos);
	end

	return nil;
end

--A press of Next or Prev steps, and a hold takes the nearest unit once let go of, as in the engine's actor selection.
function FreeCam:UpdateHold(player, state, controller, places)
	if controller:IsState(Controller.ACTOR_NEXT_PREP) or controller:IsState(Controller.ACTOR_PREV_PREP) then
		state.isHolding = true;
		--Pressing the other as well calls off the taking.
		state.usedHold = state.usedHold or controller:IsState(Controller.ACTOR_BRAIN);
		return;
	end

	local step = controller:IsState(Controller.ACTOR_NEXT) and 1 or controller:IsState(Controller.ACTOR_PREV) and -1 or 0;

	if step ~= 0 and not state.usedHold and not state.press then
		local unit = self:UnitToTake(player, state);

		if unit then
			self:Take(player, unit);
		elseif not state.holdTimer:IsPastSimMS(self.holdTime) then
			self:Step(player, places, step);
		end
	end

	state.isHolding = false;
	state.usedHold = false;
	state.holdTimer:Reset();
end

function FreeCam:TurretChoices()
	local choices = {};

	for _, turret in ipairs(self.activity.playerVessel.storedTurrets) do
		table.insert(choices, turret);
	end

	table.insert(choices, { Preset = "Remove turret" });

	return choices;
end

--Bombs are for open ground, and only while no units are selected that would be sent there.
function FreeCam:IsBombing(place, soldier, units)
	local bombing = self.activity.bombing;

	return self.activity.isOnMission
		and not place
		and not soldier
		and #units == 0
		and not bombing.strike
		and bombing:IsPossible()
		and bombing:Capacity() > 0;
end

--What holding Fire would do, by name, and the function that does it, which returns whether the team has left the scene.
function FreeCam:Commitment(state, place, isBombing)
	local activity = self.activity;

	if place and place.isDeck then
		local survey = self:SurveyBeam();

		if survey.canDeploy then
			return "DEPLOY", function()
				activity.vessel:beamDown(activity, survey);
				return true;
			end;
		end
	elseif place and place.isZone then
		local survey = self:SurveyReturn();

		if survey.canReturn then
			return "RETURN", function()
				activity.bombing:Unload();
				activity.landingZone:Return(survey);
				return true;
			end;
		end
	elseif isBombing and #activity.bombing.payload > 0 then
		return "BOMB", function()
			activity.bombing:Launch(state.pos.X);
			return false;
		end;
	end

	return nil;
end

function FreeCam:SurveyBeam()
	local activity = self.activity;

	if not self.beamSurvey then
		self.beamSurvey = activity.vessel:surveyBeam(activity);
		activity.vessel:highlightBeam(activity, self.beamSurvey);
	end

	return self.beamSurvey;
end

function FreeCam:SurveyReturn()
	local landingZone = self.activity.landingZone;

	if not self.returnSurvey then
		self.returnSurvey = landingZone:Survey();
		landingZone:Highlight(self.returnSurvey);
	end

	return self.returnSurvey;
end

--A press selects or uses what is pointed at, a drag boxes units in or moves a mount, and a hold commits the team. Once the hold has
--shown itself the press is no longer a drag, and is called off by leaving what it was begun on.
--Returns whether the team has left the scene.
function FreeCam:UpdatePress(player, state, controller, place, commitName, commit)
	local activity = self.activity;
	local vessel = activity.vessel;

	--The controller reports no WEAPON_FIRE while Next or Prev is held, nor for a moment after.
	if controller:IsState(Controller.PRESS_PRIMARY) and not state.press then
		state.usedHold = state.isHolding;
		state.press = {
			from = Vector(state.pos.X, state.pos.Y),
			timer = Timer(),
			adding = state.isHolding,
			mount = place and place.mount,
			panel = place and place.panel and place.key,
			previousIDs = self.orders:SelectedIDs(player),
		};
	end

	local press = state.press;

	if not press then
		return false;
	end

	if press.commitName and press.commitName ~= commitName then
		state.press = nil;
		return false;
	end

	local span = SceneMan:ShortestDistance(press.from, state.pos, true);
	press.moved = press.moved or not press.commitName and span.Largest > self.tapSize;

	if press.moved and not press.mount then
		self.orders:SelectWithin(player, press.from, span, press.adding and press.previousIDs or {});
		PrimitiveMan:DrawBoxPrimitive(activity:ScreenOfPlayer(player), press.from, press.from + span, self.pointedColor);
	end

	if not press.moved and not press.adding and press.timer:IsPastSimMS(self.holdTime) then
		press.commitName = commitName;
	end

	if press.commitName and press.timer:IsPastSimMS(activity.constants.TeamReturnDelay * 1000) then
		state.press = nil;
		return commit();
	elseif controller:IsState(Controller.PRIMARY_ACTION) then
		return false;
	end

	state.press = nil;

	if press.mount then
		if press.moved then
			if vessel.base:IsInside(state.pos) then
				vessel:moveTurretMount(press.mount, state.pos);
			end
		else
			local choice = self:TurretChoices()[state.turretChoice];
			vessel:mountTurret(activity, press.mount, choice.Count and choice or nil);
		end
	elseif press.panel and not press.moved then
		if place and place.key == press.panel then
			self:OpenPanel(player, press.panel);
		end
	elseif not press.moved and not press.commitName then
		self.orders:Tap(player, press.from, press.adding);
	end

	return false;
end

--Changing weapons changes whatever is to be given to what is pointed at: a turret, an order or a bomb.
function FreeCam:UpdateChoices(player, state, controller, place, units, isBombing)
	local bombing = self.activity.bombing;
	local change = controller:IsState(Controller.WEAPON_CHANGE_NEXT) and 1 or controller:IsState(Controller.WEAPON_CHANGE_PREV) and -1 or 0;

	if place and place.mount then
		state.turretChoice = (state.turretChoice - 1 + change) % #self:TurretChoices() + 1;
	elseif #units > 0 then
		self.orders:ChangeOrder(player, change);
	elseif isBombing then
		local stock = bombing:Stock();

		if #stock > 0 then
			state.bombChoice = (math.min(state.bombChoice, #stock) - 1 + change) % #stock + 1;

			if controller:IsState(Controller.WEAPON_PICKUP) then
				bombing:Load(stock[state.bombChoice]);
			end
		end

		if controller:IsState(Controller.WEAPON_DROP) then
			bombing:TakeOut();
		end
	end

	if controller:IsState(Controller.WEAPON_RELOAD) then
		if #units > 0 then
			self.orders:Order(player, units, state.pos);
		else
			self.orders:SelectAll(player);
		end
	end
end

function FreeCam:DrawTarget(screen, x, range)
	local bombing = self.activity.bombing;

	for i = -2, 2 do
		local ground = bombing:Ground(x + range / 4 * i);
		local height = i == 0 and 40 or 20;
		PrimitiveMan:DrawLinePrimitive(screen, ground + Vector(0, -height), ground, i == 0 and 117 or 13, 2);
	end
end

--The choices around the one made, a few at a time.
function FreeCam:ListLines(lines, choices, choice)
	local listStart = choice - (choice - 1) % 4;

	for i = listStart, math.min(#choices, listStart + 3) do
		table.insert(lines, (i == choice and "> " or "") .. choices[i].Preset .. (choices[i].Count and " x" .. choices[i].Count or ""));
	end
end

--Says what each control would do where the player points.
function FreeCam:Hints(player, state, place, units, selectable, soldier, commitName, isBombing)
	local activity = self.activity;
	local hints = {};

	if self:UnitToTake(player, state) then
		return { "LET GO - TAKE CONTROL" };
	end

	--The landing deck and zone are named by the arrows over them.
	if place and place.radius then
		table.insert(hints, place.name);
	end

	if place and place.mount then
		local choice = self:TurretChoices()[state.turretChoice];

		if not choice.Count then
			table.insert(hints, "FIRE - REMOVE TURRET");
		elseif choice.Count > 0 then
			table.insert(hints, "FIRE - MOUNT " .. choice.Preset);
		end

		table.insert(hints, "DRAG - MOVE");
	elseif place and place.panel then
		table.insert(hints, "FIRE - USE");
	elseif selectable then
		table.insert(hints, "FIRE - SELECT");
	elseif soldier and soldier.Team == Activity.TEAM_1 and activity.units.isAlly(soldier) then
		table.insert(hints, activity.command:Refusal(soldier));
	end

	if commitName then
		table.insert(hints, "HOLD FIRE - " .. commitName);
	end

	if #units > 0 then
		table.insert(hints, "RELOAD - " .. self.orders:OrderAt(player, units, state.pos));
	elseif isBombing and #activity.bombing.payload < activity.bombing:Capacity() and #activity.bombing:Stock() > 0 then
		table.insert(hints, "PICK UP - LOAD BOMB");
	end

	return hints;
end

function FreeCam:DeckLines(lines)
	local survey = self:SurveyBeam();

	table.insert(lines, "AWAY TEAM: " .. survey.living .. (survey.brains == 0 and " / " .. survey.limit or ""));
	table.insert(lines, survey.status);

	return survey.canDeploy;
end

function FreeCam:ZoneLines(lines)
	local survey = self:SurveyReturn();

	if #survey.unsafeUnits > 0 and not survey.isSafe then
		if survey.unsafeBrains > 0 then
			table.insert(lines, "CAN'T ABANDON BRAIN");
		else
			table.insert(lines, "RETURNING ABANDONS " .. #survey.unsafeUnits .. " UNIT" .. (#survey.unsafeUnits > 1 and "S" or ""));
		end
	elseif survey.isSafe then
		table.insert(lines, "THE TEAM CAN RETURN SAFELY");
	else
		table.insert(lines, "HOSTILES REMAIN, ITEMS WOULD BE LEFT BEHIND");
	end

	return survey.isSafe;
end

--Returns the lines to show about what is pointed at and selected, and their palette.
function FreeCam:Lines(player, state, place, units, isBombing)
	local activity = self.activity;
	local bombing = activity.bombing;
	local lines = {};
	local isFine = true;

	if activity.mission and activity.mission.status and activity.mission.status ~= "" then
		table.insert(lines, activity.mission.status);
	end

	if bombing and bombing.strike then
		for line in bombing:Status():gmatch("[^\n]+") do
			table.insert(lines, line);
		end
	end

	if place and place.mount then
		table.insert(lines, "TURRETS IN STORAGE: " .. activity.storage.sumCountsInArray(activity.playerVessel.storedTurrets) .. " / " .. activity.playerVessel.turretStorage);
		self:ListLines(lines, self:TurretChoices(), state.turretChoice);
		table.insert(lines, "Change weapon - Change turret");
	elseif place and place.isDeck then
		isFine = self:DeckLines(lines);
	elseif place and place.isZone then
		isFine = self:ZoneLines(lines);
	end

	if #units > 0 then
		local allies = 0;

		for _, unit in ipairs(units) do
			allies = allies + (activity.units.isAlly(unit) and 1 or 0);
		end

		table.insert(lines, #units .. " UNIT" .. (#units > 1 and "S" or "") .. " SELECTED" .. (allies > 0 and ", " .. allies .. " ALLIED" or ""));

		if not place or not place.mount then
			table.insert(lines, "< " .. self.orders:OrderAt(player, units, state.pos) .. " >");
			table.insert(lines, "Change weapon - Change order");
		end

		table.insert(lines, "Hold Next / Prev Unit and Fire - Add or remove");
	elseif isBombing and (#bombing.payload > 0 or #bombing:Stock() > 0) then
		table.insert(lines, "BOMBS LOADED: " .. #bombing.payload .. " / " .. bombing:Capacity());
		self:ListLines(lines, bombing:Stock(), state.bombChoice);
		table.insert(lines, "Change weapon - Change bomb");
		table.insert(lines, "Pick up / Drop - Load or take one out");
	elseif not place then
		table.insert(lines, "Fire - Select, drag for a box");
		table.insert(lines, "Reload - Select all");
		table.insert(lines, "Next / Prev Unit - Step through squads and places");
		table.insert(lines, "Hold Next / Prev Unit - Control nearest unit");

		if activity.units.isPlayerAlive(activity, player) then
			table.insert(lines, "Pie menu - Back to your unit");
		end
	end

	return lines, isFine and activity.drawing.menuNormalIdle or activity.drawing.menuDangerIdle;
end

function FreeCam:DrawPlaces(screen, state, places, pointed)
	local activity = self.activity;
	local moving = state.press and state.press.moved and state.press.mount or false;

	for _, place in ipairs(places) do
		local color = place == pointed and self.pointedColor or self.placeColor;
		if place.mount then
			local isEmpty = activity.vessel:turretMount(place.mount).turret == nil;
			local icon = (isEmpty and "Empty" or "") .. (place.mount == moving and "Move" or "") .. "Icon.png";
			activity.drawing.drawPanelIcon(screen, place.mount == moving and state.pos or place.pos, "VoidWanderers.rte/GUIs/TurretMounts/" .. icon, self.mountRadius);
		elseif place.panel then
			place.panel:DrawIdle(screen);
		elseif place.area then
			for box in place.area.Boxes do
				PrimitiveMan:DrawBoxPrimitive(screen, box.Corner, box.Corner + Vector(box.Width, box.Height), color);
			end
		end

		--The one pointed at is named along with what can be done there.
		if place ~= pointed and place.mount ~= moving then
			PrimitiveMan:DrawTextPrimitive(screen, place.pos + Vector(0, (place.radius or 0) + 2), place.name, true, 1);
		end
	end
end

function FreeCam:DrawLines(screen, lines, palette)
	local drawing = self.activity.drawing;
	local pos = CameraMan:GetOffset(screen) + Vector(FrameMan.PlayerScreenWidth * 0.5, FrameMan.PlayerScreenHeight - 20);
	local top = pos.Y - #lines * 11 - 8;

	if #lines > 0 then
		drawing.drawMenuBox(screen, pos.X - 145, top, pos.X + 145, pos.Y, palette);

		for i, line in ipairs(lines) do
			drawing.drawString(line, Vector(pos.X, top + 4 + (i - 1) * 11), 280, 11, false, 11, 1, 0, 0, screen);
		end
	end
end

function FreeCam:Draw(player, state, place, lines, palette, hints)
	local activity = self.activity;
	local screen = activity:ScreenOfPlayer(player);
	local press = state.press;
	local taken = self:UnitToTake(player, state);

	PrimitiveMan:DrawCirclePrimitive(screen, state.pos, 7, self.pointedColor);

	if taken then
		PrimitiveMan:DrawLinePrimitive(screen, state.pos, state.pos + SceneMan:ShortestDistance(state.pos, taken.Pos, true), self.pointedColor);
		PrimitiveMan:DrawCirclePrimitive(screen, taken.Pos, taken.IndividualRadius, self.pointedColor);
	end

	if press and press.commitName then
		local progress = math.min(1, press.timer.ElapsedSimTimeMS / (activity.constants.TeamReturnDelay * 1000));
		PrimitiveMan:DrawArcPrimitive(screen, state.pos, 0, 360 * progress, 12, self.pointedColor, 3);
	end

	if not press or press.commitName then
		local top = place and place.radius and place.pos + Vector(0, place.radius + 2) or state.pos + Vector(0, 16);

		for i, hint in ipairs(hints) do
			PrimitiveMan:DrawTextPrimitive(screen, top + Vector(0, (i - 1) * 9), hint, true, 1);
		end
	end

	self:DrawLines(screen, lines, palette);
end

--The view is held on the panel, which reads the player's controller itself.
function FreeCam:UpdatePanel(player, state, controller, places)
	local activity = self.activity;
	local screen = activity:ScreenOfPlayer(player);
	local isUsable = false;

	for _, place in ipairs(places) do
		isUsable = isUsable or place.key == state.panel;
	end

	if not isUsable or controller:IsState(Controller.PRESS_SECONDARY) then
		self:ClosePanel(player);
		return;
	end

	--The controller reports no WEAPON_FIRE while a pie menu is open, so a press made in one would seem a fresh one here.
	if controller:IsState(Controller.PRIMARY_ACTION) and state.awaitsRelease then
		activity.firePressState[player] = activity.pressStates.STALE;
	else
		state.awaitsRelease = false;
	end

	--The engine has already moved both by the player's input.
	local pos = activity.panels[state.panel].pos;
	state.pos = Vector(pos.X, pos.Y);
	activity:SetObservationTarget(state.pos, player);
	CameraMan:SetScrollTarget(state.pos, 0.1, screen);

	if self:UnitToTake(player, state) then
		self:Draw(player, state, nil, {}, nil, self:Hints(player, state));
	else
		PrimitiveMan:DrawTextPrimitive(screen, state.pos + Vector(0, 88), "PIE MENU - BACK", true, 1);
	end
end

--Returns whether the team has left the scene.
function FreeCam:UpdateView(player, state, controller)
	local activity = self.activity;
	local orders = self.orders;
	local screen = activity:ScreenOfPlayer(player);
	local places = self:Places(player);

	self:UpdateHold(player, state, controller, places);

	if state.isOpen and state.panel then
		self:UpdatePanel(player, state, controller, places);
		return false;
	end

	if state.isOpen and controller:IsState(Controller.PRESS_SECONDARY) and not self:BackOut(player) and activity.units.isPlayerAlive(activity, player) then
		self:Close(player);
	end

	if not state.isOpen then
		return false;
	end

	local selectable, soldier = orders:SoldiersAt(player, state.pos);
	local place;

	--A hold minds nothing it passes over within what it was begun on.
	if state.press and state.press.commitName then
		selectable, soldier = nil, nil;
		place = self:AreaAt(places, state.pos);
	else
		place = self:PlaceAt(places, state.pos, selectable);
	end

	local units = orders:SelectedUnits(player);
	local isBombing = self:IsBombing(place, soldier, units);
	local commitName, commit = self:Commitment(state, place, isBombing);

	if self:UpdatePress(player, state, controller, place, commitName, commit) then
		return true;
	elseif not state.isOpen or state.panel then
		return false;
	end

	if not state.press then
		self:UpdateChoices(player, state, controller, place, units, isBombing);
	end

	units = orders:SelectedUnits(player);
	isBombing = self:IsBombing(place, soldier, units);

	self:DrawPlaces(screen, state, places, place);
	orders:Draw(screen, units);

	if isBombing and #activity.bombing.payload > 0 then
		self:DrawTarget(screen, state.pos.X, activity.bombing:Range(state.pos.X));
	end

	local lines, palette = self:Lines(player, state, place, units, isBombing);
	self:Draw(player, state, place, lines, palette, self:Hints(player, state, place, units, selectable, soldier, commitName, isBombing));

	return false;
end

function FreeCam:Update()
	local activity = self.activity;
	local anyOpen = false;

	self.beamSurvey = nil;
	self.returnSurvey = nil;
	self.orders:Update();

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity:PlayerActive(player) and activity:PlayerHuman(player) then
			local state = self.players[player + 1];
			local viewState = activity:GetViewState(player);
			local isNaming = activity.namingActor and activity.namingPlayer == player;
			local controller = activity:GetPlayerController(player);

			if state.lettingGo then
				state.lettingGo = nil;
				activity:SetPlayerHadBrain(player, false);
				activity:GetBanner(GUIBanner.RED, player):ClearText();
			end

			if state.isOpen then
				if viewState == Activity.DEATHWATCH then
					activity:SetObservationTarget(state.pos, player);
					activity:SetViewState(Activity.OBSERVE, player);
				elseif viewState ~= Activity.OBSERVE then
					state.isOpen = false;
				else
					local pos = CameraMan:GetScrollTarget(activity:ScreenOfPlayer(player));
					state.pos = Vector(pos.X, pos.Y);
				end
			elseif
				not activity.units.isPlayerAlive(activity, player)
				or not activity:GetPlayerBrain(player) and not activity:GetControlledActor(player) and not self:FindUnit(player)
			then
				self:Open(player);
			elseif viewState == Activity.ACTORSELECT and not isNaming then
				--The engine takes the nearest unit once Next or Prev is let go of. Pressing the other as well, which it reports as the
				--shortcut to the brain, has it keep the selection open with neither held, and the view takes that over.
				if
					controller:IsState(Controller.ACTOR_BRAIN)
					or not controller:IsState(Controller.ACTOR_NEXT_PREP) and not controller:IsState(Controller.ACTOR_PREV_PREP)
				then
					self:Open(player);
				else
					self:DrawLines(activity:ScreenOfPlayer(player), {
						"Let go - Control nearest unit",
						"Press the other too - Free camera",
					}, activity.drawing.menuNormalIdle);
				end
			end

			if state.isOpen and not isNaming then
				if self:UpdateView(player, state, controller) then
					return;
				end

				anyOpen = anyOpen or state.isOpen;
			end
		end
	end

	if activity.bombing and not anyOpen then
		activity.bombing:Unload();
	end
end

return FreeCam;