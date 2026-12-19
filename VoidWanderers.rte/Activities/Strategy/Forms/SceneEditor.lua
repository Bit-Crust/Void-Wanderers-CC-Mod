local SceneEditorForm = {};

local function addButton(document, activity, text, relPos, width, height, onClick, data, palettes, selection)
	table.insert(document.ui, {
		Type = activity.drawing.elementTypes.BUTTON,
		RelPos = relPos,
		Text = text,
		Width = width,
		Height = height,
		Visible = true,
		OnClick = onClick,
		Hint = text and activity.drawing.getStringPixelWidth(text) > width - 6 and text or nil,
		Metadata = { data = data, selection = selection },
		Palettes = palettes,
	});
end

--The space left at either side of the screen by what is so wide, if any.
local function marginAround(document, width)
	return math.max(0, math.min(math.floor((document.resolution.X - width) / 2), 20));
end

local function setMenuShown(form, document, shown)
	form.menuShown = shown;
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

--A position wrapped into the scene, where what is placed in it is kept, and where the engine draws what is at one position right.
local function inScene(position)
	local wrapped = position * 1;
	SceneMan:WrapPosition(wrapped);
	return wrapped;
end

local function placementPosition(form, document)
	local cursor = inScene(document.cursor);

	if form.snapToGrid then
		local size = form.gridSize;
		return inScene(Vector(math.floor(cursor.X / size + 0.5) * size, math.floor(cursor.Y / size + 0.5) * size));
	end

	return Vector(math.floor(cursor.X), math.floor(cursor.Y));
end

local function clearElementsAfter(document, last)
	for i = #document.ui, last + 1, -1 do
		table.remove(document.ui, i);
	end
end

local function selectedPoints(form)
	return form.points[form.selectedGroup][form.selectedSet][form.selectedPointType];
end

local function pointTypeOnClick(element, form, activity)
	form.selectedPointType = element.Metadata.data;
	form.selectedPoint = #selectedPoints(form);
end

local function addSet(form, activity, groupName)
	local set = {};

	for pointType in ipairs(activity.registry.pointGroups[groupName].pointTypes) do
		set[pointType] = {};
	end

	table.insert(form.points[groupName], set);
end

local showGroup;

local function newSetOnClick(element, form, activity)
	addSet(form, activity, form.selectedGroup);
	showGroup(form, activity, #form.points[form.selectedGroup]);
end

local function setOnClick(element, form, activity)
	form.selectedSet = element.Metadata.data;
	form.selectedPoint = form.selectedPointType and #selectedPoints(form);
end

--The sets after it move down in number. A group always has a set, if only an empty one.
local function removeSet(form, activity, set)
	local groupName = form.selectedGroup;
	local sets = form.points[groupName];
	form.history:change(form.points);
	table.remove(sets, set);

	if #sets == 0 then
		addSet(form, activity, groupName);
	end

	showGroup(form, activity, form.selectedSet > set and form.selectedSet - 1 or math.min(form.selectedSet, #sets));
end

showGroup = function(form, activity, selectedSet)
	local document = activity.document;
	local registry = activity.registry;

	clearElementsAfter(document, form.lastGroupElement);

	form.selectedSet = selectedSet;
	form.selectedPoint = form.selectedPointType and #selectedPoints(form);

	local width = 40;
	local height = form.rowHeight;
	local left = form.groupsRight;
	local available = document.resolution.X / 2 - left;

	--A new set is saved once it has points.
	local rows = #form.points[form.selectedGroup] + 1;
	local columns = math.min(math.ceil(rows / form.setsPerColumn), math.floor((available - form.minPointTypeWidth) / width));
	local setsPerColumn = math.ceil(rows / columns);

	for i = 1, rows do
		local position = Vector(left + (math.floor((i - 1) / setsPerColumn) + 0.5) * width, -((i - 1) % setsPerColumn + 0.5) * height);
		local isNew = i == rows;
		addButton(document, activity, isNew and "NEW" or "SET " .. i, position, width, height, isNew and newSetOnClick or setOnClick, i, nil, not isNew and "selectedSet" or nil);

		if not isNew then
			document.ui[#document.ui].Hint = "SET " .. i .. "\nMiddle click to remove it. The sets after it move down in number.";
		end
	end

	left = left + columns * width;
	width = math.min(form.pointTypeWidth, document.resolution.X / 2 - left);

	for i, pointType in ipairs(registry.pointGroups[form.selectedGroup].pointTypes) do
		addButton(document, activity, pointType.name, Vector(left + width / 2, -(i - 0.5) * height), width, height, pointTypeOnClick, i, nil, "selectedPointType");
	end
end

local function groupOnClick(element, form, activity)
	form.selectedGroup = element.Metadata.data;
	form.selectedPointType = nil;
	showGroup(form, activity, 1);
end

--Only the point groups that the location's kind and its missions require are shown. The points of others are kept as they are.
local function gatherShownGroups(form, activity)
	local registry = activity.registry;
	form.requiredBy = {};
	form.shownGroups = {};

	for _, groupName in ipairs(registry.pointGroupIds) do
		local names = {};

		if form.location and registry.locationKinds[form.location.kind].requires[groupName] then
			table.insert(names, registry.locationKinds[form.location.kind].name);
		end

		for _, missionId in ipairs(form.location and form.location.missions or {}) do
			if registry.missions[missionId] and registry.missions[missionId].requires[groupName] then
				table.insert(names, registry.missions[missionId].name);
			end
		end

		if #names > 0 then
			form.requiredBy[groupName] = names;
			table.insert(form.shownGroups, groupName);
		end
	end

	if not form.requiredBy[form.selectedGroup] then
		form.selectedGroup = nil;
		form.selectedPointType = nil;
		form.selectedPoint = nil;
	end
end

local function showPointsPage(form, activity)
	local document = activity.document;
	clearElementsAfter(document, form.lastCommonElement);

	local width = math.min(140, math.floor(document.resolution.X * 0.4));
	local left = -document.resolution.X / 2 + marginAround(document, width + 40 + form.pointTypeWidth);
	form.groupsRight = left + width;

	for i, groupName in ipairs(form.shownGroups) do
		addButton(document, activity, groupName, Vector(left + width / 2, -(i - 0.5) * form.rowHeight), width, form.rowHeight, groupOnClick, groupName);
	end

	form.lastGroupElement = #document.ui;
end

local function gatherAreas(form, activity)
	local registry = activity.registry;
	local sceneAreas = activity.sceneAreas;
	local areas = {};

	for name, boxes in pairs(form.otherAreas) do
		areas[name] = boxes;
	end

	for groupName, sets in pairs(form.points) do
		for set, pointTypes in pairs(sets) do
			for pointType, points in pairs(pointTypes) do
				local requiredData = registry.pointGroups[groupName].pointTypes[pointType];
				local boxes = {};

				for i, point in ipairs(points) do
					boxes[i] = requiredData.type == "Box" and point or sceneAreas.pointBox(SceneMan.Scene, point);
				end

				areas[sceneAreas.pointAreaName(groupName, set, requiredData.name)] = #boxes > 0 and boxes or nil;
			end
		end
	end

	return areas;
end

local function saveOnClick(element, form, activity)
	activity.sceneAreas.writeFile(form.supportPath, gatherAreas(form, activity));
	form.history:markSaved();
	form.savedPaths = { form.supportPath };
end

local function backButtonOnClick(element, form, activity)
	if not form.history:isSaved() and not element.Metadata.confirming then
		element.Metadata.confirming = true;
		element.Text = "\217 LEAVE?";
		element.Hint = "Some changes are unsaved. Click again to leave without them.";
		element.Palettes = activity.drawing.menuDangerPalette;
		return;
	end

	activity.formToLoad = "LocationEditor.lua";
end

local function showOthersOnClick(element, form, activity)
	form.showOthers = not form.showOthers;
	element.Palettes = form.showOthers and activity.drawing.menuHighlightPalette or nil;
end

local function snapToGridOnClick(element, form, activity)
	form.snapToGrid = not form.snapToGrid;
	element.Palettes = form.snapToGrid and activity.drawing.menuHighlightPalette or nil;
end

function SceneEditorForm:Load(document, activity)
	local registry = activity.registry;

	self.showOthers = true;
	self.snapToGrid = true;
	self.gridSize = 12;
	self.pointTypeWidth = 150;
	self.minPointTypeWidth = 80;
	self.rowHeight = 20;
	self.grabRadius = 6;
	self.setsPerColumn = 16;
	self.flowSpeed = 0.03;
	self.flowSpacing = 16;
	self.flowChevronSize = 4;
	self.markerColors = { green = 147, red = 13, yellow = 120, blue = 5 };

	--Everything the scene has is saved, its own areas too, so that the file can be pasted whole into its definition.
	self.supportPath = activity.sceneAreas.supportPath(SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);
	local areas = activity.sceneAreas.read(activity, SceneMan.Scene, SceneMan.Scene.ModuleName);
	self.carriesOwn = next(activity.sceneAreas.ofScene(SceneMan.Scene)) ~= nil;
	self.savedPaths = {};
	self.flowTimer = Timer();

	--The location as saved decides which points the scene has.
	self.location = registry.locations[activity.locations.idOfScene(activity, SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName)];
	self.points = {};

	for _, groupName in ipairs(registry.pointGroupIds) do
		self.points[groupName] = {};

		local sets = activity.sceneAreas.setsOf(areas, groupName);

		for set = 1, sets[#sets] or 1 do
			addSet(self, activity, groupName);

			for pointType, requiredData in ipairs(registry.pointGroups[groupName].pointTypes) do
				local name = activity.sceneAreas.pointAreaName(groupName, set, requiredData.name);
				self.points[groupName][set][pointType] = requiredData.type == "Box" and { unpack(areas[name] or {}) } or activity.sceneAreas.centers(areas, name);
				areas[name] = nil;
			end
		end
	end

	self.otherAreas = areas;

	--Only the lists are copied: a point is replaced when it is moved, never changed.
	self.copyPoints = function(points)
		local copy = {};

		for groupName, sets in pairs(points) do
			copy[groupName] = {};

			for set, pointTypes in ipairs(sets) do
				copy[groupName][set] = {};

				for pointType, list in ipairs(pointTypes) do
					copy[groupName][set][pointType] = { unpack(list) };
				end
			end
		end

		return copy;
	end;

	self.history = dofile("VoidWanderers.rte/Activities/Strategy/EditHistory.lua").new(self.copyPoints);

	document.ui = {};
	document.risesFromFooter = true;
	document.mouse = Vector();
	document.scroll = Vector(SceneMan.Scene.Width / 2, SceneMan.Scene.Height / 2);

	local function barButton(text, onClick, palettes)
		return { Type = activity.drawing.elementTypes.BUTTON, Text = text, OnClick = onClick, Palettes = palettes, Metadata = {} };
	end

	activity.mode.addBar(activity, document.ui, {
		barButton("SAVE", saveOnClick),
		barButton("Show others", showOthersOnClick, activity.drawing.menuHighlightPalette),
		barButton("Snap to grid " .. self.gridSize .. "px", snapToGridOnClick, activity.drawing.menuHighlightPalette),
		barButton("BACK", backButtonOnClick),
	}, true);

	self.lastCommonElement = #document.ui;
	gatherShownGroups(self, activity);
	showPointsPage(self, activity);
	setMenuShown(self, document, not self.location);
	document.scroll = document.bound:GetWithinBox(document.scroll);

	return document.ui;
end

function SceneEditorForm:Click(document, activity)
end

--The corners go around the box, so that the one across from the first is the third. Those of a box crossing the seam of a wrapping scene run past its far edge.
local function cornersOfBox(box)
	local right = box.x + box.width;
	local bottom = box.y + box.height;
	return { Vector(box.x, box.y), Vector(right, box.y), Vector(right, bottom), Vector(box.x, bottom) };
end

--The engine misplaces a primitive at a negative position, and draws one again a scene's width away only toward the half of the scene the screen is in, so a line is drawn in pieces within the scene.
--TODO: For the next release, a primitive should be drawn wherever the screen shows its position, also left of a negative screen offset, which the development engine's tiling misses.
local function drawLine(from, to, color)
	local width = SceneMan.Scene.Width;

	if SceneMan.SceneWrapsX then
		local shift = Vector(math.floor(math.min(from.X, to.X) / width) * width, 0);
		from, to = from - shift, to - shift;

		if math.max(from.X, to.X) > width then
			local seam = Vector(width, from.Y + (to.Y - from.Y) * (width - from.X) / (to.X - from.X));
			drawLine(from, seam, color);
			drawLine(seam, to, color);
			return;
		end
	end

	PrimitiveMan:DrawLinePrimitive(from, to, color);
end

--The index of the point under the cursor, and, for a box held by a corner, that corner and the one across from it.
function SceneEditorForm:FindGrabbed(document, isBox, points)
	local nearest = self.grabRadius;
	local index, anchor, held;

	for i, point in ipairs(points) do
		local corners = isBox and cornersOfBox(point) or { point };

		for j, corner in ipairs(corners) do
			local distance = SceneMan:ShortestDistance(corner, document.cursor, true).Magnitude;

			if distance < nearest then
				nearest = distance;
				index = i;
				anchor = isBox and corners[(j + 1) % 4 + 1] or nil;
				held = isBox and corner or nil;
			end
		end
	end

	return index, anchor, held;
end

--A press takes hold of the point or the corner under it, or else of a new one, which then follows the cursor until it is let go.
function SceneEditorForm:UpdatePlacing(document, activity)
	--The press start index is 0 for as long as a press that began on no element is held.
	local held = not self.menuShown and self.selectedPointType and document.pressStartIndex == 0;
	local dragging = self.dragging;

	if not held then
		local box = dragging and dragging.isBox and dragging.points[dragging.index];

		if box and (box.width == 0 or box.height == 0) then
			self.history:change(self.points, dragging);
			table.remove(dragging.points, dragging.index);
		end

		self.dragging = nil;
		return;
	end

	local position = placementPosition(self, document);

	if not dragging then
		local requiredData = activity.registry.pointGroups[self.selectedGroup].pointTypes[self.selectedPointType];
		local points = selectedPoints(self);
		dragging = { points = points, isBox = requiredData.type == "Box", from = position };
		dragging.index, dragging.anchor, dragging.held = self:FindGrabbed(document, dragging.isBox, points);

		if not dragging.index then
			dragging.index = requiredData.single and 1 or requiredData.ordered and self.selectedPoint + 1 or #points + 1;
			dragging.anchor = position;
			dragging.held = position;

			if not dragging.isBox then
				self.history:change(self.points, dragging);

				if requiredData.single then
					points[1] = position;
				else
					table.insert(points, dragging.index, position);
				end
			end
		end

		self.selectedPoint = not dragging.isBox and dragging.index or self.selectedPoint;
		self.dragging = dragging;
	end

	--Nothing is moved until the cursor is, so that a press alone doesn't snap an old point to the grid.
	if position.X ~= dragging.from.X or position.Y ~= dragging.from.Y then
		dragging.moved = true;
	end

	if dragging.moved then
		self.history:change(self.points, dragging);

		if dragging.isBox then
			--The held corner goes on with the cursor across the seam of a wrapping scene, so that the box may be as wide as the scene.
			dragging.held = dragging.held + SceneMan:ShortestDistance(dragging.held, position, true);
			local anchor, held = dragging.anchor, dragging.held;
			local first = Vector(math.min(anchor.X, held.X), math.min(anchor.Y, held.Y));
			local second = Vector(math.max(anchor.X, held.X), math.max(anchor.Y, held.Y));
			dragging.points[dragging.index] = activity.sceneAreas.cornerBox(SceneMan.Scene, first, second);
		else
			dragging.points[dragging.index] = position;
		end
	end
end

--A box is removed by a corner, or else by its inside, the smallest first.
function SceneEditorForm:RemoveUnderCursor(document, activity)
	local isBox = activity.registry.pointGroups[self.selectedGroup].pointTypes[self.selectedPointType].type == "Box";
	local points = selectedPoints(self);
	local index = self:FindGrabbed(document, isBox, points);
	local smallest = math.huge;

	if isBox and not index then
		for i, box in ipairs(points) do
			local area = Area();
			area:AddBox(Box(Vector(box.x, box.y), box.width, box.height));

			if box.width * box.height < smallest and area:IsInside(inScene(document.cursor)) then
				smallest = box.width * box.height;
				index = i;
			end
		end
	end

	if index then
		self.history:change(self.points);
		table.remove(points, index);
		self.selectedPoint = math.min(self.selectedPoint, #points);
	end
end

function SceneEditorForm:StepHistory(document, activity, isForward)
	local stepped, points = self.history:step(self.points, isForward);

	if not stepped then
		return;
	end

	self.points = points;

	if self.selectedGroup then
		showGroup(self, activity, math.min(self.selectedSet, #points[self.selectedGroup]));
		setMenuShown(self, document, self.menuShown);
	end
end

function SceneEditorForm:Update(document, activity)
	if UInputMan:KeyPressed(Key.SPACE) then
		setMenuShown(self, document, not self.menuShown);
	end

	self:UpdatePlacing(document, activity);
	local controller = activity:GetPlayerController(activity.menuNavigatingPlayer);
	local isRedoing = controller:IsState(Controller.WEAPON_PICKUP);

	if not self.dragging and (isRedoing or controller:IsState(Controller.WEAPON_DROP)) then
		self:StepHistory(document, activity, isRedoing);
		return;
	end

	local removing = UInputMan:MouseButtonPressed(MouseButtons.MOUSE_MIDDLE, activity.menuNavigatingPlayer) or UInputMan:KeyPressed(Key.DELETE);
	local hovered = document.ui[document.hoverOverIndex or 0];

	if removing and hovered and hovered.OnClick == setOnClick then
		removeSet(self, activity, hovered.Metadata.data);
	end

	if not self.selectedPointType or self.dragging or self.menuShown then
		return;
	end

	local wheel = UInputMan:MouseWheelMoved();

	if wheel ~= 0 then
		self.selectedPoint = math.max(0, math.min(self.selectedPoint + (wheel < 0 and 1 or -1), #selectedPoints(self)));
	end

	if removing then
		self:RemoveUnderCursor(document, activity);
	end
end

--Chevrons run along the line from one point to the next.
function SceneEditorForm:DrawFlow(from, to, color)
	local path = SceneMan:ShortestDistance(from, to, true);
	local length = path.Magnitude;

	if length < 1 then
		return;
	end

	local forward = path / length;
	local side = Vector(-forward.Y, forward.X) * self.flowChevronSize;
	drawLine(from, from + path, color);

	for distance = self.flowTimer.ElapsedRealTimeMS * self.flowSpeed % self.flowSpacing, length, self.flowSpacing do
		local tip = from + forward * distance;
		local back = tip - forward * self.flowChevronSize;
		drawLine(back + side, tip, color);
		drawLine(back - side, tip, color);
	end
end

--Only points whose order matters have numbers, and only those that are gone along have arrows. A set's number is given where it isn't the selected one.
function SceneEditorForm:DrawPoints(activity, requiredData, points, selected, color, set)
	local drawing = activity.drawing;

	for i, point in ipairs(points) do
		local label = requiredData.name .. (requiredData.ordered and " #" .. i or "") .. (set and " (set " .. set .. ")" or "");
		local position = point;

		if requiredData.type == "Box" then
			local corners = cornersOfBox(point);
			position = (corners[1] + corners[3]) / 2;

			for j, corner in ipairs(corners) do
				drawLine(corner, corners[j % 4 + 1], color);
			end

			for _, corner in ipairs(selected and corners or {}) do
				PrimitiveMan:DrawCircleFillPrimitive(inScene(corner), 2, color);
			end
		else
			PrimitiveMan:DrawCircleFillPrimitive(point, 2, color);
		end

		if requiredData.path and i > 1 then
			self:DrawFlow(points[i - 1], point, color);
		end

		if selected and requiredData.type ~= "Box" then
			local isNext = requiredData.ordered and i == self.selectedPoint;
			activity:AddObjectivePoint(label, point + Vector(0, isNext and 15 or -15), Activity.TEAM_1, isNext and GameActivity.ARROWUP or GameActivity.ARROWDOWN);
		else
			drawing.drawString(label, inScene(position + Vector(-drawing.getStringPixelWidth(label) / 2, requiredData.type == "Box" and -5 or -20)), 150, 20);
		end
	end
end

function SceneEditorForm:Draw(document, activity)
	local registry = activity.registry;
	local drawing = activity.drawing;
	local colors = self.markerColors;

	for _, element in ipairs(document.ui) do
		local selection = element.Metadata.selection;

		if selection then
			element.Palettes = self[selection] == element.Metadata.data and drawing.menuHighlightPalette or nil;
		end
	end

	if not self.menuShown then
		local position = placementPosition(self, document);
		drawing.drawString(position.X .. "-" .. position.Y, document.cursor + Vector(12, 12), 100, 100);

		if self.snapToGrid then
			PrimitiveMan:DrawCircleFillPrimitive(position, 1, colors.yellow);
		end
	end

	if self.selectedGroup then
		for _, groupName in ipairs(self.shownGroups) do
			if groupName == self.selectedGroup or self.showOthers then
				local sets = self.points[groupName];

				for set, pointTypes in ipairs(sets) do
					local inSelectedSet = groupName == self.selectedGroup and set == self.selectedSet;

					if inSelectedSet or self.showOthers then
						for pointType, points in ipairs(pointTypes) do
							local selected = inSelectedSet and pointType == self.selectedPointType;
							local color = selected and colors.yellow or inSelectedSet and colors.green or colors.blue;
							self:DrawPoints(activity, registry.pointGroups[groupName].pointTypes[pointType], points, selected, color, not inSelectedSet and #sets > 1 and set);
						end
					end
				end
			end
		end
	end

	local status = SceneMan.Scene.PresetName .. "\n";

	for _, path in ipairs(self.savedPaths) do
		status = status .. "Saved to " .. path .. "\n";

		if self.carriesOwn and path == self.supportPath then
			status = status .. "The scene's own areas take priority over those in this file.\n";
			status = status .. "Replace them in the scene's INI with the saved ones, then restart the game.\n";
		end
	end

	if self.selectedGroup then
		status = status .. (#self.requiredBy[self.selectedGroup] > 0 and "Required by: " .. table.concat(self.requiredBy[self.selectedGroup], ", ") or "Optional here") .. "\n";
		status = status .. self.selectedGroup .. " - Set " .. self.selectedSet;
	end

	if #self.shownGroups == 0 then
		status = status .. "Neither the kind of this scene nor its missions need any points";
	end

	if self.selectedPointType then
		local requiredData = registry.pointGroups[self.selectedGroup].pointTypes[self.selectedPointType];
		status = status .. " - " .. requiredData.name .. "\n";

		if self.menuShown then
			status = status .. "Press Space to place";
		elseif requiredData.type == "Box" then
			status = status .. (requiredData.single and "Drag to draw it, or a corner to resize it" or "Drag to draw a box, or a corner to resize one") .. ". Middle click to remove";
		elseif requiredData.ordered then
			status = status .. "Click to add after " .. (self.selectedPoint == 0 and "none" or "#" .. self.selectedPoint) .. ", wheel to change that. Drag to move, middle click to remove";
		else
			status = status .. (requiredData.single and "Click to place it" or "Click to add one") .. ". Drag to move, middle click to remove";
		end
	end

	self:ShowStatus(document, activity, status);
end

--The engine draws the status, wrapped to the screen and 12 pixels from its top, and the menu keeps clear of it.
function SceneEditorForm:ShowStatus(document, activity, status)
	status = status:gsub("\n$", "");

	if self.history:canStep(false) or self.history:canStep(true) then
		status = status .. "\nDrop Device to undo, Pick Up Device to redo";
	end

	activity.drawing.showScreenText(status, false);
	document.headerHeight = self.menuShown and 16 + FrameMan:CalculateTextHeight(activity.drawing.splitStringToFitWidth(status, document.resolution.X), document.resolution.X, false) or 0;
end

function SceneEditorForm:Close()
end

return SceneEditorForm;
