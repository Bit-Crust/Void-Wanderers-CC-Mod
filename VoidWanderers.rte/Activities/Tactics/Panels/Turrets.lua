--One for each turret mount of the vessel, moved about until fire is pressed, and then choosing the turret it is to have.
local TurretsPanel = { presetName = "Turret Control Panel" };

function TurretsPanel:Create()
	self.linesPerPage = 4;
	self.iconRadius = 18;
	self.moveStep = 8;
	self.moveInterval = 50;
	self.selectedTurrets = {};
end

function TurretsPanel:Positions()
	local vessel = self.activity.vessel;
	local positions = {};

	for mount = 1, vessel.turrets do
		positions[mount] = vessel:turretMountPosition(self.activity, mount);
	end

	return positions;
end

function TurretsPanel:DrawIcon(screen, mount, suffix)
	local vessel = self.activity.vessel;
	local prefix = vessel:turretMount(mount).turret and "" or "Empty";
	local path = "VoidWanderers.rte/Actors/ControlPanels/Turrets/" .. prefix .. suffix .. ".png";

	self.activity.drawing.drawPanelIcon(screen, vessel:turretMountPosition(self.activity, mount), path, self.iconRadius);
end

function TurretsPanel:DrawIdle(screen, mount)
	self:DrawIcon(screen, mount, "Icon");
end

function TurretsPanel:Direction(player, interval)
	local controller = self.activity:GetPlayerController(player);
	local holdTimer = self.activity.holdTimer[player + 1];
	local isRepeating = holdTimer:IsPastSimMS(interval);

	local function isGiven(press, hold)
		return (controller:IsState(press) or isRepeating and controller:IsState(hold)) and 1 or 0;
	end

	local x = isGiven(Controller.PRESS_RIGHT, Controller.HOLD_RIGHT) - isGiven(Controller.PRESS_LEFT, Controller.HOLD_LEFT);
	local y = isGiven(Controller.PRESS_DOWN, Controller.HOLD_DOWN) - isGiven(Controller.PRESS_UP, Controller.HOLD_UP);

	if isRepeating or x ~= 0 or y ~= 0 then
		holdTimer:Reset();
	end

	return x, y;
end

function TurretsPanel:UpdateMove(player, mount)
	local activity = self.activity;
	local vessel = activity.vessel;
	local screen = activity:ScreenOfPlayer(player);
	local turret = vessel:turretMount(mount).turret;
	local x, y = self:Direction(player, self.moveInterval);
	local pos = vessel:turretMountPosition(activity, mount) + Vector(x, y) * self.moveStep;

	if vessel.base:IsInside(pos) then
		vessel:moveTurretMount(mount, pos);
	end

	self:DrawIcon(screen, mount, "MoveIcon");

	if turret then
		activity.drawing.drawString(turret.Preset, vessel:turretMountPosition(activity, mount) + Vector(0, -30), 120, 11, nil, nil, 1, nil, nil, screen);
	end

	if activity.firePressState[player] == activity.pressStates.FRESH then
		self.selectedTurrets[mount] = 1;
	end
end

function TurretsPanel:UpdateChoice(player, mount)
	local activity = self.activity;
	local drawing = activity.drawing;
	local vessel = activity.vessel;
	local screen = activity:ScreenOfPlayer(player);
	local pos = vessel:turretMountPosition(activity, mount);
	local choices = {};

	for _, turret in ipairs(vessel.storedTurrets) do
		table.insert(choices, turret);
	end

	if vessel:turretMount(mount).turret then
		table.insert(choices, { Preset = "Remove turret" });
	end

	local _, step = self:Direction(player, activity.constants.KeyRepeatDelay);
	local selected = #choices > 0 and (math.min(self.selectedTurrets[mount], #choices) - 1 + step) % #choices + 1 or 1;
	local choice = choices[selected];
	self.selectedTurrets[mount] = selected;

	if choice and activity.firePressState[player] == activity.pressStates.FRESH then
		vessel:mountTurret(activity, mount, choice.Count and choice or nil);
	end

	local turret = vessel:turretMount(mount).turret;
	local title = "Active: " .. (turret and turret.Preset or "NONE");

	if activity.sceneTimer:AlternateSim(1000) then
		title = "Storage: " .. activity.storage.sumCountsInArray(vessel.storedTurrets) .. " / " .. vessel.turretStorage;
	end

	drawing.drawMenuBox(screen, pos.X - 70, pos.Y - 34, pos.X + 70, pos.Y + 34);
	drawing.drawString(title, pos + Vector(-66, -31), 132, 11, nil, nil, 0, nil, nil, screen);

	local listStart = selected - (selected - 1) % self.linesPerPage;

	for i = listStart, math.min(#choices, listStart + self.linesPerPage - 1) do
		local top = -14 + (i - listStart) * 11;
		drawing.drawString((i == selected and "> " or "") .. choices[i].Preset, pos + Vector(-66, top), 112, 11, nil, nil, 0, nil, nil, screen);

		if choices[i].Count then
			drawing.drawString(tostring(choices[i].Count), pos + Vector(66, top), 20, 11, nil, nil, 2, nil, nil, screen);
		end
	end
end

function TurretsPanel:Update()
	if not self.isOn then
		return;
	end

	for mount = 1, #self.actors do
		local user = self:User(mount);

		self:DrawIdleToOthers(mount);

		if not user then
			self.selectedTurrets[mount] = nil;
		elseif self.selectedTurrets[mount] then
			self:UpdateChoice(user, mount);
		else
			self:UpdateMove(user, mount);
		end
	end
end

return TurretsPanel;
