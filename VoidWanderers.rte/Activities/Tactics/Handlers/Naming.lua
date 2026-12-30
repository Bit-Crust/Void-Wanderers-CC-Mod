local Naming = {};

function Naming:Initialize(activity)
	self.activity = activity;
	self.handle = nil;
	self.player = nil;
	self.text = "";
end

function Naming:Begin(actor, player)
	self.handle = MOHandle(actor);
	self.player = player;
	self.text = "";
end

function Naming:IsNaming(actor)
	local named = self.handle and self.handle:actor();

	return named ~= nil and named.UniqueID == actor.UniqueID;
end

function Naming:Finish(actor)
	if self.text == "" then
		actor:RemoveStringValue("VW_Name");
	else
		actor:SetStringValue("VW_Name", self.text);
	end

	actor:FlashWhite(100);
	self.handle = nil;
end

function Naming:Type(actor)
	if UInputMan:HasTextInput() then
		self.text = self.text .. UInputMan:GetTextInput();
	end

	if UInputMan:KeyPressed(Key.DELETE) then
		self.text = "";
	elseif UInputMan:KeyPressed(Key.BACKSPACE) then
		self.text = self.text:sub(1, -2);
	end

	if UInputMan:KeyPressed(Key.RETURN) then
		self:Finish(actor);
	end
end

--The unit being named is held still and watched by whoever names it.
function Naming:Update()
	local activity = self.activity;
	local actor = self.handle and self.handle:actor();

	if actor then
		local screen = activity:ScreenOfPlayer(self.player);
		local controlled = activity:GetControlledActor(self.player);

		CameraMan:SetScrollTarget(actor.AboveHUDPos + actor.Vel * rte.PxTravelledPerFrame + Vector(1, 22), 1, screen);

		if controlled then
			local controller = controlled:GetController();

			for state = 0, Controller.CONTROLSTATECOUNT - 1 do
				controller:SetState(state, false);
			end
		end

		if controlled and controlled.UniqueID == actor.UniqueID then
			self:Type(actor);
		else
			activity:SwitchToActor(actor, self.player, actor.Team);
		end

		FrameMan:ClearScreenText(screen);
		FrameMan:SetScreenText("> NAME YOUR UNIT <\n" .. self.text, screen, 0, 1, true);
	else
		self.handle = nil;
	end
end

return Naming;
