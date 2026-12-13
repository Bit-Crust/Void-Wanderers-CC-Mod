local SceneEditorForm = {};

local function addButton(document, activity, text, relPos, width, onClick, data)
	local element = {
		Type = activity.drawing.elementTypes.BUTTON,
		RelPos = relPos,
		Pos = document.scroll + relPos,
		Text = text,
		Width = width,
		Height = 20,
		Visible = true,
		OnClick = onClick,
		Metadata = { data = data },
	};

	table.insert(document.ui, element);
end

local function menuOrigin(document, width)
	return Vector(-document.resolution.X / 2 + 20 + width / 2, -document.resolution.Y / 2 + 20);
end

local function setMenuShown(form, document, shown)
	form.menuShown = shown;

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
	end

	for _, element in ipairs(document.ui) do
		element.Visible = shown;
		element.Pos = document.scroll + element.RelPos;
	end
end

local function placementPosition(form, document)
	local cursor = document.cursor;

	if form.snapToGrid then
		local size = form.gridSize;
		return Vector(math.floor(cursor.X / size + 0.5) * size, math.floor(cursor.Y / size + 0.5) * size);
	end

	return Vector(math.floor(cursor.X), math.floor(cursor.Y));
end

local function pointOnClick(element, form, activity)
	form.selectedPoint = element.Metadata.data;
end

local function pointTypeOnClick(element, form, activity)
	local document = activity.document;

	for i = #document.ui, form.lastPointTypeElement + 1, -1 do
		table.remove(document.ui, i);
	end

	form.selectedPointType = element.Metadata.data;
	form.selectedPoint = 1;

	local width = 90;
	local origin = menuOrigin(document, width) + Vector(252 + 161, 0);

	for i = 1, activity.registry.missions[form.selectedType].pointTypes[form.selectedPointType].max do
		addButton(document, activity, tostring(i), origin + Vector(0, i * 20), width, pointOnClick, i);
	end
end

local function setOnClick(element, form, activity)
	form.selectedSet = element.Metadata.data;
end

local function missionTypeOnClick(element, form, activity)
	local document = activity.document;
	local registry = activity.registry;

	for i = #document.ui, form.lastTypeElement + 1, -1 do
		table.remove(document.ui, i);
	end

	form.selectedType = element.Metadata.data;
	form.selectedSet = 1;
	form.selectedPointType = nil;
	form.selectedPoint = nil;

	local setWidth = 90;
	local setOrigin = menuOrigin(document, setWidth) + Vector(161, 0);

	for i = 1, registry.missions[form.selectedType].maxSets do
		addButton(document, activity, "SET " .. i, setOrigin + Vector(0, i * 20), setWidth, setOnClick, i);
	end

	local typeWidth = 160;
	local typeOrigin = menuOrigin(document, typeWidth) + Vector(252, 0);

	for i, pointType in ipairs(registry.missions[form.selectedType].pointTypes) do
		addButton(document, activity, pointType.name, typeOrigin + Vector(0, i * 20), typeWidth, pointTypeOnClick, i);
	end

	form.lastPointTypeElement = #document.ui;
end

local function saveOnClick(element, form, activity)
	local registry = activity.registry;
	local sceneAreas = activity.sceneAreas;

	for missionType, sets in pairs(form.points) do
		for set, pointTypes in pairs(sets) do
			for pointType, points in pairs(pointTypes) do
				local requiredData = registry.missions[missionType].pointTypes[pointType];
				local boxes = {};

				for i = 1, requiredData.max do
					if requiredData.type ~= "Box" and points[i] then
						table.insert(boxes, sceneAreas.pointBox(points[i]));
					elseif i % 2 == 1 and points[i] and points[i + 1] then
						table.insert(boxes, sceneAreas.cornerBox(points[i], points[i + 1]));
					end
				end

				form.areas[sceneAreas.missionAreaName(missionType, set, requiredData.name)] = #boxes > 0 and boxes or nil;
			end
		end
	end

	sceneAreas.writeFile(form.supportPath, form.areas);
	form.saved = true;
end

local function showGenericOnClick(element, form, activity)
	form.showGeneric = not form.showGeneric;
end

local function snapToGridOnClick(element, form, activity)
	form.snapToGrid = not form.snapToGrid;
end

function SceneEditorForm:Load(document, activity)
	local registry = activity.registry;
	local location = activity.editedLocation;

	self.showGeneric = true;
	self.snapToGrid = true;
	self.gridSize = 12;
	self.markerColors = { green = 147, red = 13, yellow = 120, blue = 5 };

	self.missionTypes = {};

	for _, missionType in ipairs(registry.missionIds) do
		if registry.missions[missionType].generic then
			table.insert(self.missionTypes, missionType);
		end
	end

	if location then
		for _, missionType in ipairs(registry.locations[location].missions) do
			table.insert(self.missionTypes, missionType);
		end
	end

	--Everything the scene has is saved, its own areas too, so that the file can be pasted whole into its definition.
	self.supportPath = activity.sceneAreas.supportPath(SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);
	self.areas = activity.sceneAreas.read(activity, SceneMan.Scene, SceneMan.Scene.ModuleName);
	self.carriesOwn = next(activity.sceneAreas.ofScene(SceneMan.Scene)) ~= nil;
	self.saved = false;
	self.points = {};

	for _, missionType in ipairs(self.missionTypes) do
		self.points[missionType] = {};

		for set = 1, registry.missions[missionType].maxSets do
			self.points[missionType][set] = {};

			for pointType, requiredData in ipairs(registry.missions[missionType].pointTypes) do
				local name = activity.sceneAreas.missionAreaName(missionType, set, requiredData.name);
				local vectors = requiredData.type == "Box" and activity.sceneAreas.corners(self.areas, name) or activity.sceneAreas.centers(self.areas, name);
				local points = {};
				self.points[missionType][set][pointType] = points;

				for i = 1, math.min(#vectors, requiredData.max) do
					points[i] = vectors[i];
				end
			end
		end
	end

	document.ui = {};
	document.scrollingScreen = { X = false, Y = false };
	document.mouse = Vector();
	document.scroll = Vector(SceneMan.Scene.Width / 2, SceneMan.Scene.Height / 2);

	local width = 160;
	local origin = menuOrigin(document, width);
	addButton(document, activity, "SAVE", origin, width, saveOnClick);
	addButton(document, activity, "Show Generic", origin + Vector(161, 0), width, showGenericOnClick);
	addButton(document, activity, "Snap to grid 12px", origin + Vector(321, 0), width, snapToGridOnClick);

	for i, missionType in ipairs(self.missionTypes) do
		addButton(document, activity, missionType, origin + Vector(0, i * 20), width, missionTypeOnClick, missionType);
	end

	self.lastTypeElement = #document.ui;

	setMenuShown(self, document, false);
	document.scroll = document.bound:GetWithinBox(document.scroll);

	return document.ui;
end

function SceneEditorForm:Click(document, activity)
	if self.menuShown or not self.selectedPointType then
		return;
	end

	self.points[self.selectedType][self.selectedSet][self.selectedPointType][self.selectedPoint] = placementPosition(self, document);
end

function SceneEditorForm:Update(document, activity)
	if UInputMan:KeyPressed(Key.SPACE) then
		setMenuShown(self, document, not self.menuShown);
	end

	if not self.selectedPointType then
		return;
	end

	local max = activity.registry.missions[self.selectedType].pointTypes[self.selectedPointType].max;
	local wheel = UInputMan:MouseWheelMoved();

	if wheel > 0 then
		self.selectedPoint = (self.selectedPoint - 2) % max + 1;
	elseif wheel < 0 then
		self.selectedPoint = self.selectedPoint % max + 1;
	end

	for i = 1, math.min(max, 9) do
		if UInputMan:KeyPressed(Key.K_1 + i - 1) then
			self.selectedPoint = i;
		end
	end

	if UInputMan:MouseButtonPressed(MouseButtons.MOUSE_MIDDLE, activity.menuNavigatingPlayer, 0) then
		for _, points in pairs(self.points[self.selectedType][self.selectedSet]) do
			for i, point in pairs(points) do
				if SceneMan:ShortestDistance(point, document.cursor, true).Magnitude < 5 then
					points[i] = nil;
				end
			end
		end
	end
end

function SceneEditorForm:Draw(document, activity)
	local registry = activity.registry;
	local drawing = activity.drawing;
	local colors = self.markerColors;

	if not self.menuShown then
		local position = placementPosition(self, document);
		drawing.drawString(position.X .. "-" .. position.Y, document.cursor + Vector(-14, 40), 100, 100);

		if self.snapToGrid then
			PrimitiveMan:DrawCircleFillPrimitive(position, 1, colors.yellow);
		end
	end

	if self.selectedType then
		for pointType, points in pairs(self.points[self.selectedType][self.selectedSet]) do
			local requiredData = registry.missions[self.selectedType].pointTypes[pointType];

			for i, point in pairs(points) do
				local label = requiredData.name .. "-" .. i;
				drawing.drawString(label, point + Vector(-drawing.getStringPixelWidth(label) / 2, -10), 150, 20);

				if requiredData.type == "Box" then
					local pair = i % 2 == 0 and i - 1 or i + 1;
					local other = points[pair];
					PrimitiveMan:DrawCircleFillPrimitive(point, 2, other and colors.green or colors.red);

					if other and i % 2 == 1 then
						local corner = other * 1;

						--Boxes may cross the seam of a wrapping scene.
						if corner.X < point.X then
							corner.X = corner.X + SceneMan.Scene.Width;
						end

						PrimitiveMan:DrawBoxPrimitive(point, corner, colors.yellow);
						PrimitiveMan:DrawLinePrimitive(point, corner, colors.yellow);
						PrimitiveMan:DrawLinePrimitive(Vector(corner.X, point.Y), Vector(point.X, corner.Y), colors.yellow);
					end
				else
					PrimitiveMan:DrawCircleFillPrimitive(point, 2, colors.green);

					if self.selectedPointType == pointType then
						local arrow = self.selectedPoint == i and GameActivity.ARROWDOWN or GameActivity.ARROWUP;
						local offset = self.selectedPoint == i and Vector(0, -15) or Vector(0, 15);
						activity:AddObjectivePoint(label, point + offset, Activity.TEAM_1, arrow);
					end
				end
			end
		end

		if self.showGeneric then
			for _, missionType in ipairs(self.missionTypes) do
				if registry.missions[missionType].generic and missionType ~= self.selectedType then
					for pointType, points in pairs(self.points[missionType][self.selectedSet] or {}) do
						local name = registry.missions[missionType].pointTypes[pointType].name;

						for j, point in pairs(points) do
							local label = name .. "-" .. j;
							drawing.drawString(label, point + Vector(-drawing.getStringPixelWidth(label) / 2, -10), 150, 20);
							PrimitiveMan:DrawCircleFillPrimitive(point, 2, colors.blue);
						end
					end
				end
			end
		end
	end

	local status = SceneMan.Scene.PresetName .. "\n";

	if self.saved then
		status = status .. "Saved to " .. self.supportPath .. (self.carriesOwn and ", but the scene's own areas come first" or "") .. "\n";
	end

	if self.selectedType then
		status = status .. self.selectedType .. " - S " .. self.selectedSet;
	end

	if self.selectedPointType then
		status = status .. " - " .. registry.missions[self.selectedType].pointTypes[self.selectedPointType].name .. " - " .. self.selectedPoint;
	end

	FrameMan:SetScreenText(status, activity:ScreenOfPlayer(activity.menuNavigatingPlayer), 0, 1000, false);
end

function SceneEditorForm:Close()
end

return SceneEditorForm;
