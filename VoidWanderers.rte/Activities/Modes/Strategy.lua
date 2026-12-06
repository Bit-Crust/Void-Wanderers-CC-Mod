local strategy = {};
-----------------------------------------------------------------------
-- Start
-----------------------------------------------------------------------
function strategy.start(self, isNewGame)
	print "Start Strategy Screen";

	self.AllowsUserSaving = false;

	self.screens = { SCREEN_NONE = -1, SCREEN_ONE = 0, SCREEN_TWO = 1, SCREEN_THREE = 2, SCREEN_FOUR = 3, MAXSCREENCOUNT = 4 };
	self.menuNavigationSchemes = { KEYBOARD = 0, MOUSE = 1, GAMEPAD = 2 };

	self.menuNavigationScheme = self.menuNavigationSchemes.KEYBOARD;
	self.menuNavigatingPlayer = Activity.PLAYER_NONE;

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			self.menuNavigatingPlayer = player;
			local cont = self:GetPlayerController(player);

			if cont:IsMouseControlled() then
				self.menuNavigationScheme = self.menuNavigationSchemes.MOUSE;
			elseif cont:IsGamepadControlled() then
				self.menuNavigationScheme = self.menuNavigationSchemes.GAMEPAD;
			end

			break;
		end
	end

	local document = {};
	self.document = document;

	document.center = Vector(SceneMan.Scene.Width / 4, SceneMan.Scene.Height / 2);
	document.resolution = Vector(FrameMan.PlayerScreenWidth, FrameMan.PlayerScreenHeight);

	document.mouse = Vector();
	document.scroll = document.center * 1;
	document.cursor = document.mouse + document.scroll; 

	document.scrollingScreen = { X = false, Y = false };
	document.screen = Box(-document.resolution.X / 2, -document.resolution.Y / 2, document.resolution.X / 2, document.resolution.Y / 2);
	document.bound = Box(document.center.X, document.center.Y, document.center.X, document.center.Y);

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		self:SetPlayerBrain(nil, player);
		self:SetPlayerHadBrain(player, false);
		FrameMan:ClearScreenText(player);
	end

	document.camOffset = {
		[0] = document.center,
		[1] = document.center + Vector(document.center.X * 2, -document.center.Y / 2),
		[2] = document.center + Vector(document.center.X * 2, 0),
		[3] = document.center + Vector(document.center.X * 2, document.center.Y / 2),
	};

	document.mouseFirePressed = false;
	document.hoverOverIndex = nil;
	document.pressHoldIndex = nil;
	document.pressStartIndex = nil;
end
-----------------------------------------------------------------------
-- Update
-----------------------------------------------------------------------
function strategy.update(self)
	local document = self.document;
	self:ClearObjectivePoints();
	local navigator = self.menuNavigatingPlayer;
	local cont = self:GetPlayerController(navigator);

	if cont:IsMouseControlled() then
		self.menuNavigationScheme = self.menuNavigationSchemes.MOUSE;
	elseif cont:IsGamepadControlled() then
		self.menuNavigationScheme = self.menuNavigationSchemes.GAMEPAD;
	else
		self.menuNavigationScheme = self.menuNavigationSchemes.KEYBOARD;
	end

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		local screen = self:ScreenOfPlayer(player);
		FrameMan:ClearScreenText(screen);

		if screen ~= self.screens.SCREEN_NONE then
			if screen == self.screens.SCREEN_ONE then
				CameraMan:SetOffset(document.scroll - document.resolution / 2, screen);
				CameraMan:SetScrollTarget(document.scroll, 1, screen);
			else
				CameraMan:SetOffset(document.camOffset[screen] - document.resolution / 2, screen);
				CameraMan:SetScrollTarget(document.camOffset[screen], 1, screen);
			end
		end
	end

	local prevMouse = document.mouse * 1;

	if self.menuNavigationScheme == self.menuNavigationSchemes.MOUSE then
		document.mouse = document.mouse + UInputMan:GetMouseMovement(navigator);

		if document.scrollingScreen.Y and not UInputMan.FlagLShiftState then
			local scrollOffset = Vector(0, -UInputMan:MouseWheelMoved() * 10);
			document.scroll = document.scroll + scrollOffset;
		elseif document.scrollingScreen.X and UInputMan.FlagLShiftState then
			local scrollOffset = Vector(-UInputMan:MouseWheelMoved() * 10, 0);
			document.scroll = document.scroll + scrollOffset;
		end
	elseif self.menuNavigationScheme == self.menuNavigationSchemes.KEYBOARD then
		if cont:IsState(Controller.MOVE_LEFT) then
			document.mouse = document.mouse + Vector(-5, 0);
		end

		if cont:IsState(Controller.MOVE_RIGHT) then
			document.mouse = document.mouse + Vector(5, 0);
		end

		if cont:IsState(Controller.MOVE_UP) then
			document.mouse = document.mouse + Vector(0, -5);
		end

		if cont:IsState(Controller.MOVE_DOWN) then
			document.mouse = document.mouse + Vector(0, 5);
		end
	elseif self.menuNavigationScheme == self.menuNavigationSchemes.GAMEPAD then
		document.mouse = document.mouse + cont.AnalogMove * 5;
	end

	local screenPull = document.mouse - document.screen:GetWithinBox(document.mouse);
	document.mouse = document.mouse - screenPull;
	document.scroll = document.bound:GetWithinBox(document.scroll + screenPull);
	document.cursor = document.mouse + document.scroll;

	local hoverOverIndex = 0;
	
	for i = 1, #document.ui do
		local element = document.ui[i];

		if element.Type == self.drawing.elementTypes.BUTTON and element.Visible ~= false then
			local mouseOffset = document.cursor - element.Pos;
			local withinX = math.abs(mouseOffset.X) < element.Width / 2;
			local withinY = math.abs(mouseOffset.Y) < element.Height / 2;

			if withinX and withinY then
				hoverOverIndex = i;
				break;
			end
		end
	end

	local pressHoldIndex = document.pressHoldIndex;
	local pressStartIndex = document.pressStartIndex;
	local pressEndIndex = document.pressEndIndex;

	if self.menuNavigationScheme == self.menuNavigationSchemes.MOUSE then
		if UInputMan:MouseButtonPressed(MouseButtons.MOUSE_LEFT, navigator, 0) then
			pressStartIndex = hoverOverIndex;
		end

		if UInputMan:MouseButtonReleased(MouseButtons.MOUSE_LEFT, navigator, 0) then
			pressEndIndex = hoverOverIndex;
		end

		if UInputMan:MouseButtonHeld(MouseButtons.MOUSE_LEFT, navigator, 0) then
			pressHoldIndex = hoverOverIndex;
			hoverOverIndex = nil;
		else
			pressHoldIndex = nil;
		end
	else
		if cont:IsState(Controller.WEAPON_FIRE) then
			if not document.mouseFirePressed then
				pressStartIndex = hoverOverIndex;
			end

			hoverOverIndex = nil;
			document.mouseFirePressed = true;
		else
			if document.mouseFirePressed then
				pressEndIndex = hoverOverIndex;
			end

			document.mouseFirePressed = false;
		end
	end
	
	for i = 1, #document.ui do
		local element = document.ui[i];

		if element.Type == self.drawing.elementTypes.BUTTON then
			element.State = self.drawing.elementStates.IDLE;
		end
	end

	if pressStartIndex then
		local element = document.ui[pressStartIndex];
		
		if element ~= nil then
			if element.Type == self.drawing.elementTypes.BUTTON then
				element.State = self.drawing.elementStates.PRESSED;
			end
		end
	end

	if hoverOverIndex then
		local element = document.ui[hoverOverIndex];

		if element ~= nil then
			if element.Type == self.drawing.elementTypes.BUTTON then
				element.State = self.drawing.elementStates.MOUSE_OVER;
			end

			local elementOnHover = element.OnHover;
		
			if elementOnHover ~= nil then
				elementOnHover(element, self.form, self);
			end
		end
	end

	if pressStartIndex ~= nil and pressEndIndex ~= nil then
		local dontpass = false;
		
		if pressStartIndex == pressEndIndex then
			local clickedElement = document.ui[pressEndIndex];

			if clickedElement ~= nil then
				local elementOnClick = clickedElement.OnClick;

				if elementOnClick ~= nil then
					dontpass = true;
					elementOnClick(clickedElement, self.form, self);
				end
			end
		end

		if not dontpass then
			self.form:Click(document, self);
		end

		pressStartIndex = nil;
		pressEndIndex = nil;
	end

	document.hoverOverIndex = hoverOverIndex;
	document.pressHoldIndex = pressHoldIndex;
	document.pressStartIndex = pressStartIndex;

	for i = 1, #document.ui do
		local element = document.ui[i];
		
		if element.Type == self.drawing.elementTypes.BUTTON then
			self.drawing.drawButton(element);
		elseif element.Type == self.drawing.elementTypes.LABEL then
			self.drawing.drawLabel(element);
		end
	end
	
	self.form:Update(document, self);

	self.form:Draw(document, self);

	PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, document.cursor + Vector(5, 5), "Mods/VoidWanderers.rte/GUIs/Generic/Cursor.png", 0);
end
-----------------------------------------------------------------------
-- 
-----------------------------------------------------------------------
function strategy.close(self)
	print "Close Strategy Screen";
	self.form:Close(self.document, self);
	self.form = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return strategy;
