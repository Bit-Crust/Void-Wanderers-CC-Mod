local LZPanel = { presetName = "LZ Control Panel" };

--A team may lose every unit, so each of its players has a panel to be left with, unless they are out of the game by then.
function LZPanel:Create()
	local activity = self.activity;
	local count = activity.hardcoreId and activity.areBrainsOnMission and 1 or activity.units.countLivingPlayers(activity);
	local spacing = 60;

	self.modes = { RETURN = 0, BOMB = 1 };
	self.linesPerPage = 3;
	self.positions = {};
	self.states = {};

	for number = 1, count do
		local pos = activity.landingZone.center + Vector((number - (count + 1) / 2) * spacing, 0);
		SceneMan:WrapPosition(pos);
		self.positions[number] = pos;
	end

	--A scene resumed by fewer players still has the panels of those who left.
	for number = count + 1, Activity.MAXPLAYERCOUNT do
		local panel = self:Find(number);

		if panel then
			panel.ToDelete = true;
		end
	end
end

function LZPanel:Positions()
	return self.positions;
end

function LZPanel:DrawIdle(screen, number)
	self.activity.drawing.drawPanelIcon(screen, self.positions[number], "VoidWanderers.rte/Actors/ControlPanels/LZ/Icon.png");
end

function LZPanel:CanBomb()
	local bombing = self.activity.bombing;

	return bombing:IsPossible() and bombing:Capacity() > 0 and not bombing.strike and not self.activity.panels.bombs.isOn;
end

--Returns whether the team has left the scene.
function LZPanel:UpdateReturn(player, state, pos, survey)
	local activity = self.activity;
	local drawing = activity.drawing;
	local screen = activity:ScreenOfPlayer(player);
	local fire = activity.firePressState[player];
	local lines = {};

	if fire == activity.pressStates.NOT_PRESSED or not survey.canReturn then
		state.returnTimer = nil;
	elseif fire == activity.pressStates.FRESH then
		state.returnTimer = Timer();
		state.returnTimer:SetSimTimeLimitS(activity.constants.TeamReturnDelay);
	end

	if state.returnTimer and state.returnTimer:IsPastSimTimeLimit() then
		activity.bombing:Unload();
		activity.landingZone:Return(survey);
		return true;
	end

	if survey.canReturn then
		table.insert(lines, state.returnTimer and "RETURN IN T-" .. math.ceil(state.returnTimer:LeftTillSimTimeLimitS()) or "HOLD DOWN FIRE TO RETURN");
	end

	if #survey.unsafeUnits > 0 and not survey.isSafe then
		if survey.unsafeBrains > 0 then
			table.insert(lines, "CAN'T ABANDON BRAIN");
		else
			table.insert(lines, "AND ABANDON " .. #survey.unsafeUnits .. " UNIT" .. (#survey.unsafeUnits > 1 and "S" or ""));
		end
	end

	if activity.mission.status and activity.mission.status ~= "" then
		table.insert(lines, activity.mission.status);
	end

	drawing.drawMenuBox(screen, pos.X - 80, pos.Y - 24, pos.X + 80, pos.Y + 24, survey.isSafe and drawing.menuNormalIdle or drawing.menuDangerIdle);
	drawing.drawString(table.concat(lines, "\n"), pos, 140, 44, nil, nil, 1, 1, nil, screen);

	return false;
end

function LZPanel:UpdateBomb(player, state, pos)
	local activity = self.activity;
	local bombing = activity.bombing;
	local drawing = activity.drawing;
	local screen = activity:ScreenOfPlayer(player);
	local controller = activity:GetPlayerController(player);
	local choices = bombing:Stock();

	table.insert(choices, { Preset = "Request orbital strike" });

	local step = (controller:IsState(Controller.PRESS_DOWN) and 1 or 0) - (controller:IsState(Controller.PRESS_UP) and 1 or 0);
	state.choice = math.max(1, math.min(#choices, state.choice + step));

	if controller:IsState(Controller.WEAPON_DROP) then
		bombing:TakeOut();
	elseif activity.firePressState[player] == activity.pressStates.FRESH then
		local choice = choices[state.choice];

		if choice.Count then
			bombing:Load(choice);
		elseif #bombing.payload > 0 then
			state.mode = self.modes.RETURN;
			activity.panels.bombs:Aim(player, pos.X);
			return;
		end
	end

	drawing.drawMenuBox(screen, pos.X - 80, pos.Y - 24, pos.X + 80, pos.Y + 24);
	drawing.drawMenuBox(screen, pos.X - 80, pos.Y + 25, pos.X + 80, pos.Y + 38);
	drawing.drawString("PAYLOAD: " .. #bombing.payload .. " / " .. bombing:Capacity(), pos + Vector(0, -23), 155, 11, nil, nil, 1, 0, nil, screen);
	drawing.drawString("U/D - Select, FIRE - Load, DROP - Take out", pos + Vector(0, 32), 158, 11, true, nil, 1, 1, nil, screen);

	local listStart = state.choice - (state.choice - 1) % self.linesPerPage;

	for i = listStart, math.min(#choices, listStart + self.linesPerPage - 1) do
		local top = -12 + (i - listStart) * 11;
		drawing.drawString((i == state.choice and "> " or "") .. choices[i].Preset, pos + Vector(-68, top), 116, 11, nil, nil, 0, nil, nil, screen);

		if choices[i].Count then
			drawing.drawString(tostring(choices[i].Count), pos + Vector(68, top), 20, 11, nil, nil, 2, nil, nil, screen);
		end
	end
end

--Returns whether the team has left the scene.
function LZPanel:Update()
	local activity = self.activity;
	local survey = nil;
	local anyHeld = false;

	for number, pos in ipairs(self.positions) do
		local user = self:User(number);

		self:DrawIdleToOthers(number);

		if self:Holder(number) then
			anyHeld = true;
		else
			self.states[number] = nil;
		end

		if user then
			local state = self.states[number] or { mode = self.modes.RETURN, choice = 1 };
			local controller = activity:GetPlayerController(user);
			local screen = activity:ScreenOfPlayer(user);
			self.states[number] = state;

			if not self:CanBomb() then
				state.mode = self.modes.RETURN;
			elseif controller:IsState(Controller.PRESS_LEFT) or controller:IsState(Controller.PRESS_RIGHT) then
				state.mode = state.mode == self.modes.RETURN and self.modes.BOMB or self.modes.RETURN;
				state.returnTimer = nil;
			end

			if self:CanBomb() then
				PrimitiveMan:DrawTriangleFillPrimitive(screen, pos + Vector(-87, 0), pos + Vector(-83, 4), pos + Vector(-83, -4), 118);
				PrimitiveMan:DrawTriangleFillPrimitive(screen, pos + Vector(87, 0), pos + Vector(83, 4), pos + Vector(83, -4), 118);
			end

			if state.mode == self.modes.BOMB then
				self:UpdateBomb(user, state, pos);
			else
				if not survey then
					survey = activity.landingZone:Survey();
					activity.landingZone:Highlight(survey);
				end

				if self:UpdateReturn(user, state, pos, survey) then
					return true;
				end
			end
		end
	end

	if not anyHeld and not activity.panels.bombs.isOn then
		activity.bombing:Unload();
	end

	return false;
end

return LZPanel;
