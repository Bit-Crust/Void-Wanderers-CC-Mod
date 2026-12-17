local FreeCam = {};

--The pages after the first two are those of the scene, and whoever has no unit to control is shown the unitless one.
function FreeCam:Initialize(activity, pageNames, unitlessPage)
	self.activity = activity;

	self.pageNames = pageNames;
	self.pages = {};

	for page, name in ipairs(pageNames) do
		self.pages[name] = page;
	end

	self.unitlessPage = self.pages[unitlessPage];
	self.mountRadius = 18;

	self.orders = dofile("VoidWanderers.rte/Activities/Tactics/Orders.lua");
	self.orders:Initialize(activity);

	self.players = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.players[player + 1] = { page = self.pages.UNITS };
		activity:SetViewState(Activity.NORMAL, player);
	end
end

function FreeCam:OpenPage(player, page)
	local activity = self.activity;
	local state = self.players[player + 1];

	if state.page == self.pages.UNITS then
		local controlled = activity:GetControlledActor(player);

		state.pos = CameraMan:GetScrollTarget(activity:ScreenOfPlayer(player));
		state.unitID = MovableMan:IsActor(controlled) and controlled.UniqueID or nil;

		--A player observing without a brain keeps their controlled actor even once it is deleted, and the engine then reads it
		--(GameActivity::Update). One who has lost their brain is made to let go of it, so for an update they are said to have.
		--TODO: For the next release, a controlled actor should be let go of when it is deleted, whatever the view state.
		if controlled and not activity:PlayerHadBrain(player) then
			activity:SetPlayerHadBrain(player, true);
			state.lettingGo = true;
		end

		activity:SetObservationTarget(state.pos, player);
		activity:SetViewState(Activity.OBSERVE, player);
		FrameMan:ClearScreenText(activity:ScreenOfPlayer(player));
	end

	state.page = page;
	state.returnPressTime = nil;
	state.drag = nil;
	self.orders:CancelBox(player);
end

--Takes back the latest of what the player has begun on the page, and returns whether there was anything.
function FreeCam:BackOut(player)
	local state = self.players[player + 1];

	if state.page == self.pages.ORDERS then
		return self.orders:BackOut(player);
	elseif state.drag then
		state.drag = nil;
		return true;
	end

	return false;
end

--The unit last held, or else any that no other player holds. One whose player is choosing another is in the AI's hands but still theirs.
function FreeCam:FindUnit(player)
	local activity = self.activity;
	local held = {};
	local unit = nil;

	for other = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local controlled = activity:GetControlledActor(other);

		if other ~= player and MovableMan:IsActor(controlled) then
			held[controlled.UniqueID] = true;
		end
	end

	--Units added this update are not among the actors yet, as at the start of a mission.
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.Team == Activity.TEAM_1 and actor.PlayerControllable and not actor:IsDead() and not held[actor.UniqueID] and not activity:IsOtherPlayerBrain(actor, player) then
			if actor.UniqueID == self.players[player + 1].unitID then
				return actor;
			end

			unit = unit or actor;
		end
	end end

	return unit;
end

--Whoever has no brain in the scene needs an actor to control, or the engine picks one and leaves the actor selection.
function FreeCam:TakeUnit(player)
	local unit = self:FindUnit(player);

	--The engine refuses, with an error sound, to switch to a unit under control, even the player's own.
	if unit and not unit:IsPlayerControlled() then
		self.activity:SwitchToActor(unit, player, Activity.TEAM_1);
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
			local unit = MovableMan:IsActor(controlled) and controlled or self:TakeUnit(player);

			if unit then
				watched = unit;
			else
				table.insert(unitless, player);
			end
		end
	end

	for _, player in ipairs(unitless) do
		self:OpenPage(player, self.unitlessPage);

		if watched then
			activity:SetObservationTarget(watched.Pos, player);
		end
	end
end

function FreeCam:OpenUnits(player)
	local activity = self.activity;
	local state = self.players[player + 1];
	local unit = self:TakeUnit(player);

	if unit then
		--The unit would otherwise act on the same press that turned the page.
		unit:SetControllerMode(Controller.CIM_AI, Activity.PLAYER_NONE);
		activity:SetActorSelectCursor(state.pos, player);
		activity:SetViewState(Activity.ACTORSELECT, player);
		state.page = self.pages.UNITS;
	end

	return unit ~= nil;
end

function FreeCam:Close(player)
	if self:TakeUnit(player) then
		self.players[player + 1].page = self.pages.UNITS;
		self.activity:SetViewState(Activity.NORMAL, player);
	end
end

function FreeCam:TurnPage(player, direction)
	local state = self.players[player + 1];
	local page = (state.page - 1 + direction) % #self.pageNames + 1;

	if page == self.pages.UNITS then
		if self.activity.units.isPlayerAlive(self.activity, player) and self:OpenUnits(player) then
			return;
		end

		page = (page - 1 + direction) % #self.pageNames + 1;
	end

	self:OpenPage(player, page);
end

--Returns the lines to show, or nothing once the team has returned.
function FreeCam:UpdateReturn(player, state, controller, survey)
	local activity = self.activity;
	local lines = {};

	if survey.canReturn and controller:IsState(Controller.WEAPON_FIRE) then
		local time = tonumber(activity.GS["Time"]);
		state.returnPressTime = state.returnPressTime or time;
		local remaining = state.returnPressTime + activity.constants.TeamReturnDelay - time;

		if remaining <= 0 then
			activity.bombing:Unload();
			activity.landingZone:Return(survey);
			return nil;
		end

		table.insert(lines, "RETURN IN T-" .. remaining);
	else
		state.returnPressTime = nil;

		if survey.canReturn then
			table.insert(lines, "HOLD FIRE TO RETURN");
		end
	end

	if #survey.unsafeUnits > 0 and not survey.isSafe then
		if survey.unsafeBrains > 0 then
			table.insert(lines, "CAN'T ABANDON BRAIN");
		else
			table.insert(lines, "AND ABANDON " .. #survey.unsafeUnits .. " UNIT" .. (#survey.unsafeUnits > 1 and "S" or ""));
		end
	end

	if activity.mission.missionStatus and activity.mission.missionStatus ~= "" then
		table.insert(lines, activity.mission.missionStatus);
	end

	return lines, survey.isSafe and activity.drawing.menuNormalIdle or activity.drawing.menuDangerIdle;
end

function FreeCam:DrawTarget(screen, x, range)
	local bombing = self.activity.bombing;

	for i = -2, 2 do
		local ground = bombing:Ground(x + range / 4 * i);
		local height = i == 0 and 40 or 20;
		PrimitiveMan:DrawLinePrimitive(screen, ground + Vector(0, -height), ground, i == 0 and 117 or 13, 2);
	end
end

function FreeCam:Lines(text)
	local lines = {};

	for line in text:gmatch("[^\n]+") do
		table.insert(lines, line);
	end

	return lines;
end

function FreeCam:UpdateBombs(player, state, controller)
	local activity = self.activity;
	local bombing = activity.bombing;

	if not bombing:IsPossible() then
		return { "NO BOMBING AT THIS LOCATION" }, activity.drawing.menuDangerIdle;
	elseif bombing:Capacity() == 0 then
		return { "THE SHIP HAS NO BOMB BAYS" }, activity.drawing.menuDangerIdle;
	elseif bombing.strike then
		return self:Lines(bombing:Status());
	end

	local items = bombing:Stock();
	table.insert(items, { Preset = "Launch strike" });

	state.bombItem = math.min(state.bombItem or 1, #items);

	if controller:IsState(Controller.WEAPON_RELOAD) then
		state.bombItem = state.bombItem % #items + 1;
	end

	if activity.firePressState[player] == activity.pressStates.FRESH then
		if state.bombItem < #items then
			bombing:Load(items[state.bombItem]);
		elseif #bombing.payload > 0 then
			bombing:Launch(state.pos.X);
			return self:Lines(bombing:Status());
		end
	end

	self:DrawTarget(activity:ScreenOfPlayer(player), state.pos.X, bombing:Range(state.pos.X));

	local lines = { "PAYLOAD: " .. #bombing.payload .. " / " .. bombing:Capacity() };
	local listStart = state.bombItem - (state.bombItem - 1) % 4;

	for i = listStart, math.min(#items, listStart + 3) do
		local item = items[i];
		table.insert(lines, (i == state.bombItem and "> " or "") .. item.Preset .. (item.Count and " x" .. item.Count or ""));
	end

	table.insert(lines, "Reload - Next, Fire - Select");

	return lines;
end

function FreeCam:UpdateTurrets(player, state, controller)
	local activity = self.activity;
	local vessel = activity.vessel;
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);
	local screen = activity:ScreenOfPlayer(player);

	if count == 0 then
		return { "THE SHIP HAS NO TURRET MOUNTS" }, activity.drawing.menuDangerIdle;
	elseif vessel:turretsManned(activity) then
		return { "THE TURRETS ARE MANNED" }, activity.drawing.menuDangerIdle;
	end

	local mounts = {};
	local pointed = nil;
	local pointedDistance = self.mountRadius;

	for mount = 1, count do
		mounts[mount] = vessel:turretMount(activity, mount);
		local distance = SceneMan:ShortestDistance(state.pos, mounts[mount], true).Magnitude;

		if distance < pointedDistance then
			pointed = mount;
			pointedDistance = distance;
		end
	end

	local choices = {};

	for _, turret in ipairs(activity.Turrets) do
		table.insert(choices, turret);
	end

	table.insert(choices, { Preset = "Remove turret" });

	state.turretChoice = math.min(state.turretChoice or 1, #choices);

	if controller:IsState(Controller.WEAPON_RELOAD) then
		state.turretChoice = state.turretChoice % #choices + 1;
	end

	if controller:IsState(Controller.PRESS_PRIMARY) and pointed and not state.drag then
		state.drag = { mount = pointed, from = Vector(state.pos.X, state.pos.Y) };
	end

	local drag = state.drag;

	if drag then
		drag.moved = drag.moved or SceneMan:ShortestDistance(drag.from, state.pos, true).Largest > self.orders.tapSize;

		if not controller:IsState(Controller.PRIMARY_ACTION) then
			if not drag.moved then
				local choice = choices[state.turretChoice];
				vessel:mountTurret(activity, drag.mount, choice.Count and choice or nil);
			elseif vessel.interior:IsInside(state.pos) then
				vessel:moveTurretMount(activity, drag.mount, state.pos);
				mounts[drag.mount] = vessel:turretMount(activity, drag.mount);
			end

			state.drag = nil;
		end
	end

	local moving = state.drag and state.drag.moved and state.drag.mount;

	for mount, pos in ipairs(mounts) do
		local empty = activity.GS["DeployedTurret" .. mount .. "Preset"] == nil;
		local icon = (empty and "Empty" or "") .. (mount == moving and "Move" or "") .. "Icon.png";

		activity.drawing.drawPanelIcon(screen, mount == moving and state.pos or pos, "VoidWanderers.rte/GUIs/TurretMounts/" .. icon, self.mountRadius);
	end

	if pointed and not moving then
		PrimitiveMan:DrawTextPrimitive(screen, state.pos + Vector(0, 9), activity.GS["DeployedTurret" .. pointed .. "Preset"] or "EMPTY MOUNT", true, 1);
	end

	local lines = { "STORAGE: " .. activity.storage.sumCountsInArray(activity.Turrets) .. " / " .. activity.GS["PlayerVesselTurretStorage"] };
	local listStart = state.turretChoice - (state.turretChoice - 1) % 4;

	for i = listStart, math.min(#choices, listStart + 3) do
		local choice = choices[i];
		table.insert(lines, (i == state.turretChoice and "> " or "") .. choice.Preset .. (choice.Count and " x" .. choice.Count or ""));
	end

	table.insert(lines, "Reload - Next, Fire on a mount - Install");
	table.insert(lines, "Hold Fire on a mount - Move it");

	return lines;
end

--Returns the lines to show, or nothing once the away team has been beamed down.
function FreeCam:UpdateDeploy(player, survey)
	local activity = self.activity;
	local lines = { "AWAY TEAM: " .. #survey.units .. (survey.brains == 0 and " / " .. survey.limit or ""), survey.status };

	if survey.canDeploy then
		if activity.firePressState[player] == activity.pressStates.FRESH then
			activity.vessel:beamDown(activity, survey);
			return nil;
		end

		table.insert(lines, "Fire - Deploy");
	end

	return lines, survey.canDeploy and activity.drawing.menuNormalIdle or activity.drawing.menuDangerIdle;
end

function FreeCam:Draw(player, lines, palette)
	local activity = self.activity;
	local state = self.players[player + 1];
	local screen = activity:ScreenOfPlayer(player);
	local pos = CameraMan:GetOffset(screen) + Vector(FrameMan.PlayerScreenWidth * 0.5, FrameMan.PlayerScreenHeight - 30);

	activity.drawing.drawMenuBox(screen, pos.X - 145, pos.Y - 10, pos.X + 145, pos.Y + 10);

	for page, name in ipairs(self.pageNames) do
		local text = page == state.page and "> " .. name .. " <" or name;
		activity.drawing.drawString(text, pos + Vector((page - (#self.pageNames + 1) / 2) * 70, 0), 70, 11, false, 11, 1, 1, 0, screen);
	end

	if lines and #lines > 0 then
		local top = pos.Y - 14 - #lines * 11 - 8;
		activity.drawing.drawMenuBox(screen, pos.X - 145, top, pos.X + 145, pos.Y - 14, palette);

		for i, line in ipairs(lines) do
			activity.drawing.drawString(line, Vector(pos.X, top + 4 + (i - 1) * 11), 280, 11, false, 11, 1, 0, 0, screen);
		end
	end

	if state.page ~= self.pages.UNITS then
		PrimitiveMan:DrawCirclePrimitive(screen, state.pos, 7, 117);
	end
end

function FreeCam:Update()
	local activity = self.activity;
	local survey = nil;
	local beamSurvey = nil;
	local bombsOpen = false;

	self.orders:Update();

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity:PlayerActive(player) and activity:PlayerHuman(player) then
			local state = self.players[player + 1];
			local alive = activity.units.isPlayerAlive(activity, player);

			if state.lettingGo then
				state.lettingGo = nil;
				activity:SetPlayerHadBrain(player, false);
				activity:GetBanner(GUIBanner.RED, player):ClearText();
			end

			if state.page ~= self.pages.UNITS then
				local viewState = activity:GetViewState(player);

				if viewState == Activity.DEATHWATCH then
					activity:SetObservationTarget(state.pos, player);
					activity:SetViewState(Activity.OBSERVE, player);
				elseif viewState ~= Activity.OBSERVE then
					state.page = self.pages.UNITS;
				else
					state.pos = CameraMan:GetScrollTarget(activity:ScreenOfPlayer(player));
				end
			elseif not alive or not activity:GetPlayerBrain(player) and not activity:GetControlledActor(player) and not self:FindUnit(player) then
				self:OpenPage(player, self.unitlessPage);
			end

			local naming = activity.namingActor and activity.namingPlayer == player;

			if not naming and (state.page ~= self.pages.UNITS or activity:GetViewState(player) == Activity.ACTORSELECT) then
				local controller = activity:GetPlayerController(player);
				local lines, palette;

				if controller:IsState(Controller.WEAPON_CHANGE_NEXT) then
					self:TurnPage(player, 1);
				elseif controller:IsState(Controller.WEAPON_CHANGE_PREV) then
					self:TurnPage(player, -1);
				elseif
					state.page ~= self.pages.UNITS
					and controller:IsState(Controller.PRESS_SECONDARY)
					and not self:BackOut(player)
					and alive
				then
					self:Close(player);
				elseif state.page == self.pages.ORDERS then
					lines = self.orders:UpdatePage(player, state.pos, controller);
				elseif state.page == self.pages.RETURN then
					if not survey then
						survey = activity.landingZone:Survey();
						activity.landingZone:Highlight(survey);
					end

					lines, palette = self:UpdateReturn(player, state, controller, survey);

					if not lines then
						return;
					end
				elseif state.page == self.pages.BOMBS then
					lines, palette = self:UpdateBombs(player, state, controller);
				elseif state.page == self.pages.TURRETS then
					lines, palette = self:UpdateTurrets(player, state, controller);
				elseif state.page == self.pages.DEPLOY then
					if not beamSurvey then
						beamSurvey = activity.vessel:surveyBeam(activity);
						activity.vessel:highlightBeam(activity, beamSurvey);
					end

					lines, palette = self:UpdateDeploy(player, beamSurvey);

					if not lines then
						return;
					end
				end

				bombsOpen = bombsOpen or state.page == self.pages.BOMBS;

				if activity:GetViewState(player) ~= Activity.NORMAL then
					self:Draw(player, lines, palette);
				end
			end
		end
	end

	if activity.bombing and not bombsOpen then
		activity.bombing:Unload();
	end
end

return FreeCam;
