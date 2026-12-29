--Where bombs are to fall, moved along the ground by whoever asked for them, who may stay to watch.
local BombsPanel = { presetName = "Bomb Control Panel" };

function BombsPanel:Create()
	self.moveStep = 15;

	--A strike is not saved, so one asked for when the game was is called off.
	local left = self:Find(1);

	if left then
		left.ToDelete = true;
	end
end

function BombsPanel:Aim(player, x)
	self.pos = self.pos or self.activity.bombing:Ground(x);
	self.isLaunched = false;
	self:Open();
	self:GiveTo(player);
end

function BombsPanel:UpdateTarget(player)
	local activity = self.activity;
	local bombing = activity.bombing;
	local controller = activity:GetPlayerController(player);
	local holdTimer = activity.holdTimer[player + 1];
	local isRepeating = holdTimer:IsPastSimMS(activity.constants.KeyRepeatDelay);
	local step = 0;

	if controller:IsState(Controller.PRESS_LEFT) or isRepeating and controller:IsState(Controller.HOLD_LEFT) then
		step = step - self.moveStep;
	end

	if controller:IsState(Controller.PRESS_RIGHT) or isRepeating and controller:IsState(Controller.HOLD_RIGHT) then
		step = step + self.moveStep;
	end

	if isRepeating or step ~= 0 then
		holdTimer:Reset();
	end

	self.pos = bombing:Ground(self.pos.X + step);

	local range = bombing:Range(self.pos.X);

	for i = -2, 2 do
		activity:AddObjectivePoint(i == 0 and "SELECT TARGET" or "", bombing:Ground(self.pos.X + range / 4 * i), Activity.TEAM_1, GameActivity.ARROWDOWN);
	end

	if activity.firePressState[player] == activity.pressStates.FRESH then
		bombing:Launch(self.pos.X);
		self.isLaunched = true;
	end
end

function BombsPanel:Update()
	if not self.isOn then
		return;
	end

	local isOver = not self:Holder(1);

	if self.isLaunched then
		isOver = not self.activity.bombing.strike;
	end

	if isOver then
		self:Close();
		return;
	end

	local user = self:User(1);

	if user and not self.isLaunched then
		self:UpdateTarget(user);
	end

	self:Open();
end

return BombsPanel;
