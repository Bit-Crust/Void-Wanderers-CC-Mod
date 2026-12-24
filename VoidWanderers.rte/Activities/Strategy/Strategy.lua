local strategy = {};

function strategy.start(self)
	print "Start Strategy Screen";

	self.AllowsUserSaving = false;
	self:SetTeamFunds(0, Activity.TEAM_1);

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

	document.center = Vector(SceneMan.Scene.Width / 2, SceneMan.Scene.Height / 2);
	document.resolution = Vector(FrameMan.PlayerScreenWidth, FrameMan.PlayerScreenHeight);

	document.mouse = Vector();
	document.scroll = document.center * 1;
	document.cursor = document.mouse + document.scroll; 

	document.screen = Box(-document.resolution.X / 2, -document.resolution.Y / 2, document.resolution.X / 2, document.resolution.Y / 2);
	document.barHeight = 40;
	document.barButtonWidth = 140;
	document.hintPadding = 10;

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		self:SetPlayerBrain(nil, player);
		self:SetPlayerHadBrain(player, false);
		self:SetViewState(Activity.NORMAL, player);
		FrameMan:ClearScreenText(player);
	end

	document.pressSound = CreateSoundContainer("Button Press", "VoidWanderers.rte");
	document.mouseFirePressed = false;
	document.hoverOverIndex = nil;
	document.pressHoldIndex = nil;
	document.pressStartIndex = nil;
end

function strategy.openForm(self, name)
	local document = self.document;

	if self.form then
		self.form:Close(document, self);
	end

	document.scroll = document.center * 1;
	document.bound = Box(document.center.X, document.center.Y, document.center.X, document.center.Y);
	document.contentScroll = 0;
	document.headerHeight = 0;
	document.footerHeight = 0;
	document.risesFromFooter = false;

	self.form = dofile(self.formPath .. name);
	document.ui = self.form:Load(document, self);
end

--Elements pinned to the screen, sharing its width.
function strategy.addBar(self, ui, elements, isFooter)
	local document = self.document;
	local cellWidth = math.floor(document.resolution.X / #elements);
	local y = (document.resolution.Y - document.barHeight) / 2;

	for i, element in ipairs(elements) do
		local isPressable = self.drawing.pressableTypes[element.Type];
		element.Pinned = true;
		element.RelPos = Vector((i - (#elements + 1) / 2) * cellWidth, isFooter and y or -y);
		element.Width = isPressable and math.min(cellWidth, document.barButtonWidth) or cellWidth;
		element.Height = isPressable and document.barHeight - 10 or document.barHeight;
		table.insert(ui, element);
	end

	document[isFooter and "footerHeight" or "headerHeight"] = document.barHeight;
end

--Without the menu the camera is free over the whole scene, so the editor can look around it.
function strategy.setMenuShown(self, shown)
	local document = self.document;
	document.footerHeight = shown and document.barHeight or 0;

	if shown then
		document.bound.Corner = document.scroll * 1;
		document.bound.Width = 0;
		document.bound.Height = 0;
	else
		local scene = SceneMan.Scene;
		local half = document.resolution / 2;
		document.bound.Corner = Vector(math.min(half.X, scene.Width / 2), math.min(half.Y, scene.Height / 2));
		document.bound.Width = math.max(scene.Width - document.resolution.X, 0);
		document.bound.Height = math.max(scene.Height - document.resolution.Y, 0);

		--Along a wrapping axis the view is unbounded; the scroll is wrapped back into the scene each update.
		if SceneMan.SceneWrapsX then
			document.bound.Corner = Vector(-math.huge, document.bound.Corner.Y);
			document.bound.Width = math.huge;
		end

		if SceneMan.SceneWrapsY then
			document.bound.Corner = Vector(document.bound.Corner.X, -math.huge);
			document.bound.Height = math.huge;
		end
	end

	for _, element in ipairs(document.ui) do
		element.Visible = shown;
	end
end

--Elements in as many columns as the screen has room for, from the given height down. Returns the height at which they end.
function strategy.addGrid(self, ui, elements, top, minWidth, maxWidth, height, maxColumns)
	for _, element in ipairs(elements) do
		table.insert(ui, element);
	end

	return strategy.placeGrid(self, elements, top, minWidth, maxWidth, height, maxColumns);
end

function strategy.placeGrid(self, elements, top, minWidth, maxWidth, height, maxColumns)
	local available = self.document.resolution.X;
	local columns = math.max(1, math.min(math.floor(available / minWidth), maxColumns or math.huge));
	local width = math.min(math.floor(available / columns), maxWidth);

	for i, element in ipairs(elements) do
		local row = math.floor((i - 1) / columns);
		local column = (i - 1) % columns;
		local columnsThisRow = math.min(columns, #elements - row * columns);
		element.RelPos = Vector((column - (columnsThisRow - 1) / 2) * width, top + (row + 0.5) * height);
		element.Width = width;
		element.Height = height;
	end

	return top + math.ceil(#elements / columns) * height;
end

--The camera can't leave the scene, which may be smaller than a menu is, so it is the elements that move, under a still camera.
--Those not pinned go between the header and the footer: down from the header, or centered if there is room, or else up from the footer.
function strategy.placeElements(document)
	local top = document.headerHeight - document.resolution.Y / 2;
	local bottom = document.resolution.Y / 2 - document.footerHeight;
	local direction = document.risesFromFooter and -1 or 1;
	local height = 0;

	for _, element in ipairs(document.ui) do
		if not element.Pinned and element.Visible ~= false then
			height = math.max(height, element.RelPos.Y * direction + element.Height / 2);
		end
	end

	local overflow = math.max(height - (bottom - top), 0);
	document.contentScroll = math.max(0, math.min(document.contentScroll * direction, overflow)) * direction;
	document.overflows = overflow > 0;
	document.contentTop = top;
	document.contentBottom = bottom;

	local origin = top;

	if document.risesFromFooter then
		origin = bottom;
	elseif overflow == 0 then
		origin = (top + bottom - height) / 2;
	end

	local offset = Vector(0, math.floor(origin - document.contentScroll));

	for _, element in ipairs(document.ui) do
		local position = element.Pinned and element.RelPos or element.RelPos + offset;
		element.Pos = document.scroll + position;
		element.OnScreen = element.Pinned or position.Y + element.Height / 2 > top and position.Y - element.Height / 2 < bottom;
	end
end

function strategy.drawElements(self, arePinned)
	for _, element in ipairs(self.document.ui) do
		if element.OnScreen and element.Visible ~= false and (element.Pinned or false) == arePinned then
			if element.OnDraw then
				element.OnDraw(element, self.form, self);
			elseif element.Type == self.drawing.elementTypes.BUTTON then
				self.drawing.drawButton(element);
			elseif element.Type == self.drawing.elementTypes.LABEL then
				self.drawing.drawLabel(element);
			elseif element.Type == self.drawing.elementTypes.SLIDER then
				self.drawing.drawSlider(element);
			elseif element.Type == self.drawing.elementTypes.TOGGLE then
				self.drawing.drawToggle(element);
			end
		end
	end
end

--Primitives can't be clipped, so elements that scroll are covered where they leave the screen's content.
function strategy.drawBars(self)
	local document = self.document;
	local half = document.resolution / 2;
	local color = self.drawing.menuNormalIdle[1];

	if document.headerHeight > 0 then
		PrimitiveMan:DrawBoxFillPrimitive(document.scroll - half, document.scroll + Vector(half.X, document.contentTop - 1), color);
	end

	if document.footerHeight > 0 then
		PrimitiveMan:DrawBoxFillPrimitive(document.scroll + Vector(-half.X, document.contentBottom), document.scroll + half, color);
	end
end

--A hint takes the top or the bottom of the screen, whichever the cursor is not in.
function strategy.drawHint(self, hint)
	local document = self.document;
	local drawing = self.drawing;
	local size = document.resolution * 1;
	local text = drawing.splitStringToFitWidth(hint, size.X - document.hintPadding * 2);
	local _, breaks = text:gsub("\n", "");
	size.Y = (breaks + 1) * 11 + document.hintPadding * 2;
	local corner = document.scroll - document.resolution / 2;

	corner.Y = corner.Y + document.resolution.Y - document.footerHeight - size.Y;

	PrimitiveMan:DrawBoxFillPrimitive(corner, corner + size, drawing.menuNormalIdle[1]);
	drawing.drawString(text, corner + Vector(size.X / 2, document.hintPadding - 4), nil, nil, nil, nil, 1);
end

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

		if screen >= 0 then
			CameraMan:SetOffset(document.scroll - document.resolution / 2, screen);
			CameraMan:SetScrollTarget(document.scroll, 1, screen);
		end
	end

	if self.menuNavigationScheme == self.menuNavigationSchemes.MOUSE then
		document.mouse = document.mouse + UInputMan:GetMouseMovement(navigator);

		document.contentScroll = document.contentScroll - UInputMan:MouseWheelMoved() * 10;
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
	SceneMan:WrapPosition(document.scroll);
	document.contentScroll = document.contentScroll + screenPull.Y;
	--The cursor is where the screen shows it, as the elements are, which along an axis the scene wraps may be past its edge.
	document.cursor = document.mouse + document.scroll;

	local hoverOverIndex = 0;
	local isOverContent = document.contentTop and document.mouse.Y >= document.contentTop and document.mouse.Y < document.contentBottom;

	for i = 1, #document.ui do
		local element = document.ui[i];

		if self.drawing.pressableTypes[element.Type] and element.OnScreen and element.Visible ~= false and (element.Pinned or isOverContent) then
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

		if self.drawing.pressableTypes[element.Type] then
			element.State = self.drawing.elementStates.IDLE;
		end
	end

	if pressStartIndex then
		local element = document.ui[pressStartIndex];
		
		if element ~= nil then
			if self.drawing.pressableTypes[element.Type] then
				element.State = self.drawing.elementStates.PRESSED;

				if pressStartIndex ~= document.pressStartIndex then
					document.pressSound:Play();
				end
			end

			if element.Type == self.drawing.elementTypes.SLIDER then
				local progress = (document.cursor.X - element.Pos.X) / (element.Width - self.drawing.sliderMargin * 2) + 0.5;
				progress = math.max(0, math.min(progress, 1));
				element.Value = math.floor(element.Minimum + progress * (element.Maximum - element.Minimum) + 0.5);
			end
		end
	end

	if hoverOverIndex then
		local element = document.ui[hoverOverIndex];

		if element ~= nil then
			if self.drawing.pressableTypes[element.Type] then
				element.State = self.drawing.elementStates.MOUSE_OVER;
			end
		end
	end

	if pressStartIndex ~= nil and pressEndIndex ~= nil then
		local dontpass = false;
		
		if pressStartIndex == pressEndIndex then
			local clickedElement = document.ui[pressEndIndex];

			if clickedElement ~= nil then
				local elementOnClick = clickedElement.OnClick;

				if clickedElement.Type == self.drawing.elementTypes.TOGGLE then
					dontpass = true;
					clickedElement.Value = not clickedElement.Value;
				end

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

	self.form:Update(document, self);
	strategy.placeElements(document);
	self.form:Draw(document, self);
	strategy.drawElements(self, false);

	if document.overflows then
		strategy.drawBars(self);
	end

	strategy.drawElements(self, true);

	local hovered = document.ui[hoverOverIndex];

	if hovered and hovered.Hint then
		strategy.drawHint(self, hovered.Hint);
	end

	PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, document.cursor + Vector(5, 5), "Base.rte/GUIs/Skins/Cursor.png", 0);
end

function strategy.close(self)
	print "Close Strategy Screen";
	self.form:Close(self.document, self);
	self.form = nil;
end

return strategy;
