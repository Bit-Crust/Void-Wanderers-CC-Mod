local SceneEditorForm = {};

local function addButton(document, activity, text, relPos, width, height, onClick, data, palettes, selection)
	local element = {
		Type = activity.drawing.elementTypes.BUTTON,
		RelPos = relPos,
		Pos = document.scroll + relPos,
		Text = text,
		Width = width,
		Height = height,
		Visible = true,
		OnClick = onClick,
		Metadata = { data = data, selection = selection },
		Palettes = palettes,
	};

	table.insert(document.ui, element);
end

local function addLabel(document, activity, text, relPos, width, height, backdrop)
	table.insert(document.ui, {
		Type = activity.drawing.elementTypes.LABEL,
		RelPos = relPos,
		Pos = document.scroll + relPos,
		Text = text,
		Width = width,
		Height = height,
		Visible = true,
		Centered = true,
		Backdrop = backdrop,
		Metadata = {},
	});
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

local function clearElementsAfter(document, last)
	for i = #document.ui, last + 1, -1 do
		table.remove(document.ui, i);
	end
end

local function pointOnClick(element, form, activity)
	form.selectedPoint = element.Metadata.data;
end

local function pointTypeOnClick(element, form, activity)
	local document = activity.document;

	clearElementsAfter(document, form.lastPointTypeElement);

	form.selectedPointType = element.Metadata.data;
	form.selectedPoint = 1;

	local width = 20;
	local height = 20;
	local dimensions = Vector(width, height);
	local resolution = document.resolution / 2;
	local bottomRight = resolution - dimensions / 2 - Vector(20 + 140 + 40 + 70, 20);
	local bottomLeft = bottomRight:GetXFlipped(true);

	for i = 1, activity.registry.pointGroups[form.selectedGroup].pointTypes[form.selectedPointType].max do
		addButton(document, activity, tostring(i), bottomLeft - Vector(0, 30 + i * height), width, height, pointOnClick, i, nil, "selectedPoint");
	end
end

local function setOnClick(element, form, activity)
	form.selectedSet = element.Metadata.data;
end

local function groupOnClick(element, form, activity)
	local document = activity.document;
	local registry = activity.registry;

	clearElementsAfter(document, form.lastGroupElement);

	form.selectedGroup = element.Metadata.data;
	form.selectedSet = 1;
	form.selectedPointType = nil;
	form.selectedPoint = nil;

	local width = 40;
	local height = 20;
	local dimensions = Vector(width, height);
	local resolution = document.resolution / 2;
	local bottomRight = resolution - dimensions / 2 - Vector(20 + 140, 20);
	local bottomLeft = bottomRight:GetXFlipped(true);

	for i = 1, registry.pointGroups[form.selectedGroup].maxSets do
		addButton(document, activity, "SET " .. i, bottomLeft - Vector(0, 30 + i * height), width, height, setOnClick, i, nil, "selectedSet");
	end

	local width = 70;
	local height = 20;
	local dimensions = Vector(width, height);
	local resolution = document.resolution / 2;
	local bottomRight = resolution - dimensions / 2 - Vector(20 + 140 + 40, 20);
	local bottomLeft = bottomRight:GetXFlipped(true);

	for i, pointType in ipairs(registry.pointGroups[form.selectedGroup].pointTypes) do
		addButton(document, activity, pointType.name, bottomLeft - Vector(0, 30 + i * height), width, height, pointTypeOnClick, i, nil, "selectedPointType");
	end

	form.lastPointTypeElement = #document.ui;
end

--Only the point groups that the location's missions require are shown. The points of others are kept as they are.
local function gatherShownGroups(form, activity)
	local registry = activity.registry;
	form.requiredBy = {};
	form.shownGroups = {};

	for _, groupName in ipairs(registry.pointGroupIds) do
		local names = {};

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

	local width = 140;
	local height = 20;
	local bottomLeft = Vector(-document.resolution.X / 2 + 20 + width / 2, document.resolution.Y / 2 - 40);

	for i, groupName in ipairs(form.shownGroups) do
		addButton(document, activity, groupName, bottomLeft - Vector(0, 20 + i * height), width, height, groupOnClick, groupName);
	end

	form.lastGroupElement = #document.ui;
	form.lastPointTypeElement = #document.ui;
end

local function gatherAreas(form, activity)
	local registry = activity.registry;
	local sceneAreas = activity.sceneAreas;

	for groupName, sets in pairs(form.points) do
		for set, pointTypes in pairs(sets) do
			for pointType, points in pairs(pointTypes) do
				local requiredData = registry.pointGroups[groupName].pointTypes[pointType];
				local boxes = {};

				for i = 1, requiredData.max do
					if requiredData.type ~= "Box" and points[i] then
						table.insert(boxes, sceneAreas.pointBox(points[i]));
					elseif i % 2 == 1 and points[i] and points[i + 1] then
						table.insert(boxes, sceneAreas.cornerBox(points[i], points[i + 1]));
					end
				end

				form.areas[sceneAreas.pointAreaName(groupName, set, requiredData.name)] = #boxes > 0 and boxes or nil;
			end
		end
	end
end

local showLocationPage;

local function changeLocation(form, activity)
	form.locationDirty = true;
	gatherShownGroups(form, activity);
	showLocationPage(form, activity);
end

--What a location has by its kind, before anything is chosen.
local function fieldsOfKind(activity, kind)
	local registry = activity.registry;
	local adrift = registry.locationKinds[kind].adrift;

	return {
		planet = not adrift and (registry.planets["CC-11Y"] and "CC-11Y" or registry.planetIds[1]) or nil,
		position = Vector(),
		goldPresent = false,
		bombable = not adrift,
		class = registry.locationKinds[kind].classed and activity.constants.VesselClasses[1] or nil,
		missions = {},
	};
end

local function declareOnClick(element, form, activity)
	if not form.location then
		form.location = fieldsOfKind(activity, activity.constants.DefaultLocationKind);
		form.location.kind = activity.constants.DefaultLocationKind;
		form.location.name = SceneMan.Scene.PresetName;
		form.location.description = SceneMan.Scene.Description;
		form.location.security = 0;
	elseif not form.location.inIndex then
		form.location = nil;
	end

	form.typing = nil;
	changeLocation(form, activity);
end

local function typeOnClick(element, form, activity)
	local field = element.Metadata.data;
	form.typing = form.typing ~= field and field or nil;
	showLocationPage(form, activity);
end

local function following(list, value)
	local current = 0;

	for i, entry in ipairs(list) do
		if entry == value then
			current = i;
		end
	end

	return list[current % #list + 1];
end

local function planetOnClick(element, form, activity)
	form.location.planet = following(activity.registry.planetIds, form.location.planet);
	changeLocation(form, activity);
end

local function classOnClick(element, form, activity)
	form.location.class = following(activity.constants.VesselClasses, form.location.class);
	changeLocation(form, activity);
end

--What was chosen for a kind is kept while other kinds are looked at.
local function kindOnClick(element, form, activity)
	local location = form.location;
	local chosen = {};

	for _, field in ipairs(form.kindFields) do
		chosen[field] = location[field];
	end

	form.chosenByKind[location.kind] = chosen;
	location.kind = following(form.sceneKinds, location.kind);
	chosen = form.chosenByKind[location.kind] or fieldsOfKind(activity, location.kind);

	for _, field in ipairs(form.kindFields) do
		location[field] = chosen[field];
	end

	changeLocation(form, activity);
end

local function securityOnClick(element, form, activity)
	form.location.security = math.max(0, math.min(form.location.security + element.Metadata.data, 100));
	changeLocation(form, activity);
end

local function goldOnClick(element, form, activity)
	form.location.goldPresent = not form.location.goldPresent;
	changeLocation(form, activity);
end

local function bombingOnClick(element, form, activity)
	form.location.bombable = not form.location.bombable;
	changeLocation(form, activity);
end

local function missionOnClick(element, form, activity)
	local missions = form.location.missions;
	local present = false;

	for i = #missions, 1, -1 do
		if missions[i] == element.Metadata.data then
			table.remove(missions, i);
			present = true;
		end
	end

	if not present then
		table.insert(missions, element.Metadata.data);
	end

	changeLocation(form, activity);
end

local function hintOnHover(element, form, activity)
	form.hint = element.Metadata.hint;
end

showLocationPage = function(form, activity)
	local document = activity.document;
	local registry = activity.registry;
	local drawing = activity.drawing;
	local location = form.location;
	clearElementsAfter(document, form.lastCommonElement);

	local width = 200;
	local height = 20;
	local left = -document.resolution.X / 2 + 20 + width / 2;
	local bottom = document.resolution.Y / 2 - 90;

	local declareText = not location and "MAKE THIS SCENE A LOCATION" or location.inIndex and "LOCATION SET BY INDEX FILE" or "REMOVE THIS LOCATION";
	addButton(document, activity, declareText, Vector(left, bottom), width, height, declareOnClick, nil, location and drawing.menuDeniedPalette);

	if not location then
		return;
	end

	local function typed(field)
		return (location[field] or "") .. (form.typing == field and "_" or "");
	end

	addButton(document, activity, nil, Vector(left, bottom - 80), width, 120, typeOnClick, "description", form.typing == "description" and drawing.menuSelectPalette);
	addLabel(document, activity, typed("description"), Vector(left, bottom - 80), width - form.textPadding * 2, 120 - form.textPadding * 2);

	local kind = registry.locationKinds[location.kind];
	local row = bottom - 160;

	local function addField(text, onClick, hint, typedField)
		addButton(document, activity, text, Vector(left, row), width, height, onClick, typedField, typedField and form.typing == typedField and drawing.menuSelectPalette);
		document.ui[#document.ui].OnHover = hint and hintOnHover;
		document.ui[#document.ui].Metadata.hint = hint;
		row = row - height;
	end

	if not kind.adrift then
		addField("Gold: " .. (location.goldPresent and "yes" or "no"), goldOnClick);
		addField("Bombing: " .. (location.bombable and "yes" or "no"), bombingOnClick, "Whether a team here can call in its ship's bombs.");
	end

	addButton(document, activity, "-", Vector(left - 90, row), 20, height, securityOnClick, -5);
	addLabel(document, activity, "Security: " .. location.security, Vector(left, row), width - 40, height, true);
	addButton(document, activity, "+", Vector(left + 90, row), 20, height, securityOnClick, 5);
	row = row - height;

	if not kind.adrift then
		local planet = registry.planets[location.planet];
		addField("Planet: " .. (planet and planet.name or "none"), planetOnClick, "Ships in orbit of this planet can fly here. A module's index file can declare planets of its own.");
	end

	if kind.classed then
		addField("Class: " .. location.class, classOnClick, "The size of the vessel. The larger the ambush, the larger the vessel it comes from.");
	end

	addField("Kind: " .. kind.name, kindOnClick, "The kind of location decides the missions it can have.");
	addField("Name: " .. typed("name"), typeOnClick, nil, "name");

	gatherAreas(form, activity);
	local points = form.missionPoints.readPtsData(activity, form.areas);
	width = 240;
	local right = document.resolution.X / 2 - 20 - width / 2;

	local missionIds = {};

	for _, id in ipairs(registry.missionIds) do
		if registry.missions[id].locationKind == location.kind then
			table.insert(missionIds, id);
		end
	end

	for i, id in ipairs(missionIds) do
		local mission = registry.missions[id];
		local unmet = form.missionPoints.unmetRequirements(points, mission);
		local offered = false;

		for _, offeredId in ipairs(location.missions) do
			offered = offered or offeredId == id;
		end

		local groups = {};

		for j, requirement in ipairs(unmet) do
			groups[j] = requirement:match("^%S+");
		end

		local palettes = offered and (#unmet > 0 and drawing.menuWarningPalette or drawing.menuSelectPalette) or nil;
		addButton(document, activity, mission.name .. (mission.contract and "" or " (no contract)") .. (#unmet > 0 and " needs " .. table.concat(groups, ", ") or ""), Vector(right, bottom - (#missionIds - i) * height), width, height, missionOnClick, id, palettes);
		local element = document.ui[#document.ui];
		element.OnHover = hintOnHover;
		element.Metadata.hint = (mission.contract and "Contract: " or "Without a contract: ") .. mission.briefing .. "\n" .. mission.name .. (offered and " can happen here" or " can't happen here") .. (#unmet > 0 and ". The scene still needs points for " .. table.concat(unmet, "; ") .. "." or ". The scene has all the points it needs.");
	end
end

local function pageOnClick(element, form, activity)
	form.typing = nil;
	form.page = form.page == "points" and "location" or "points";
	element.Text = form.page == "points" and "LOCATION" or "POINTS";

	if form.page == "points" then
		showPointsPage(form, activity);
	else
		showLocationPage(form, activity);
	end
end

local function saveOnClick(element, form, activity)
	local registry = activity.registry;
	form.typing = nil;
	form.savedPaths = {};

	--When only the location was changed, the points are not written out: they may be on the scene itself, with no file of their own.
	if form.pointsDirty or not form.locationDirty then
		gatherAreas(form, activity);
		activity.sceneAreas.writeFile(form.supportPath, form.areas);
		form.pointsDirty = false;
		table.insert(form.savedPaths, form.supportPath);
	end

	if form.locationDirty then
		if form.location then
			activity.locations.writeFile(activity, form.locationPath, form.locationId, form.location);
			table.insert(form.savedPaths, form.locationPath);

			if not registry.locations[form.locationId] then
				table.insert(registry.locationIds, form.locationId);
			end

			local saved = form.copyLocation(form.location);
			saved.name = saved.name ~= "" and saved.name or form.locationId:match("[^/]+$");
			registry.locations[form.locationId] = saved;
		else
			if LuaMan:FileExists(form.locationPath) then
				LuaMan:FileRemove(form.locationPath);
				table.insert(form.savedPaths, form.locationPath .. " (removed)");
			end

			registry.locations[form.locationId] = nil;

			for i = #registry.locationIds, 1, -1 do
				if registry.locationIds[i] == form.locationId then
					table.remove(registry.locationIds, i);
				end
			end
		end

		form.locationDirty = false;
	end

	if form.page == "location" then
		showLocationPage(form, activity);
	end
end

local function backButtonOnClick(element, form, activity)
	if (form.pointsDirty or form.locationDirty) and not element.Metadata.confirming then
		element.Metadata.confirming = true;
		element.Text = "\217 UNSAVED CHANGES\nCLICK AGAIN TO LEAVE";
		element.Palettes = activity.drawing.menuDeniedPalette;
		return;
	end

	activity.sceneToLaunch = "Void Wanderers";
	activity.formToLoad = "FormSceneSelect.lua";
end

local function showOthersOnClick(element, form, activity)
	form.showOthers = not form.showOthers;
	element.Palettes = form.showOthers and activity.drawing.menuSelectPalette or nil;
end

local function snapToGridOnClick(element, form, activity)
	form.snapToGrid = not form.snapToGrid;
	element.Palettes = form.snapToGrid and activity.drawing.menuSelectPalette or nil;
end

function SceneEditorForm:Load(document, activity)
	local registry = activity.registry;

	self.showOthers = true;
	self.snapToGrid = true;
	self.gridSize = 12;
	self.mapRadius = 70;
	self.mapPadding = 10;
	self.textPadding = 8;
	self.flowSpeed = 0.03;
	self.flowSpacing = 16;
	self.flowChevronSize = 4;
	self.markerColors = { green = 147, red = 13, yellow = 120, blue = 5 };

	--Everything the scene has is saved, its own areas too, so that the file can be pasted whole into its definition.
	self.supportPath = activity.sceneAreas.supportPath(SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);
	self.areas = activity.sceneAreas.read(activity, SceneMan.Scene, SceneMan.Scene.ModuleName);
	self.carriesOwn = next(activity.sceneAreas.ofScene(SceneMan.Scene)) ~= nil;
	self.savedPaths = {};
	self.pointsDirty = false;
	self.locationDirty = false;
	self.missionPoints = dofile("VoidWanderers.rte/Activities/Tactics/MissionPoints.lua");
	self.flowTimer = Timer();
	self.backspaceTimer = Timer();

	self.locationId = activity.locations.idOfScene(activity, SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);
	self.locationPath = activity.locations.supportPath(activity, SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);

	--The copy is edited so that nothing is changed until it is saved.
	self.copyLocation = function(location)
		local copy = {};

		for field, value in pairs(location) do
			copy[field] = value;
		end

		copy.position = location.position * 1;
		copy.missions = { unpack(location.missions) };
		return copy;
	end;

	self.location = registry.locations[self.locationId] and self.copyLocation(registry.locations[self.locationId]);
	self.points = {};

	for _, groupName in ipairs(registry.pointGroupIds) do
		self.points[groupName] = {};

		for set = 1, registry.pointGroups[groupName].maxSets do
			self.points[groupName][set] = {};

			for pointType, requiredData in ipairs(registry.pointGroups[groupName].pointTypes) do
				local name = activity.sceneAreas.pointAreaName(groupName, set, requiredData.name);
				local vectors = requiredData.type == "Box" and activity.sceneAreas.corners(self.areas, name) or activity.sceneAreas.centers(self.areas, name);
				local points = {};
				self.points[groupName][set][pointType] = points;

				for i = 1, math.min(#vectors, requiredData.max) do
					points[i] = vectors[i];
				end
			end
		end
	end

	--A scene can be of any kind that some mission is for. The others are stations, which have no scene.
	self.sceneKinds = {};
	self.chosenByKind = {};
	self.kindFields = { "planet", "position", "goldPresent", "bombable", "class", "missions" };

	for _, kind in ipairs(registry.locationKindIds) do
		for _, mission in ipairs(registry.missionIds) do
			if registry.missions[mission].locationKind == kind then
				table.insert(self.sceneKinds, kind);
				break;
			end
		end
	end

	document.ui = {};
	document.scrollingScreen = { X = false, Y = false };
	document.mouse = Vector();
	document.scroll = Vector(SceneMan.Scene.Width / 2, SceneMan.Scene.Height / 2);

	local width = 140;
	local height = 40;
	local dimensions = Vector(width, height);
	local resolution = document.resolution / 2;
	local bottomRight = resolution - dimensions / 2 - Vector(20, 20);
	local bottomLeft = bottomRight:GetXFlipped(true);

	addButton(document, activity, "SAVE", bottomLeft, width, height, saveOnClick);

	-- toggle buttons
	addButton(document, activity, "Show other groups", Vector(-width, bottomRight.Y), width, height, showOthersOnClick, nil, activity.drawing.menuSelectPalette);
	addButton(document, activity, "Snap to grid " .. self.gridSize .. "px", Vector(0, bottomRight.Y), width, height, snapToGridOnClick, nil, activity.drawing.menuSelectPalette);
	addButton(document, activity, self.location and "LOCATION" or "POINTS", Vector(width, bottomRight.Y), width, height, pageOnClick);
	addButton(document, activity, "BACK", bottomRight, width, height, backButtonOnClick);

	self.lastCommonElement = #document.ui;
	gatherShownGroups(self, activity);

	--A scene has points to place only once it has missions, so one that isn't a location starts with becoming one.
	if self.location then
		self.page = "points";
		showPointsPage(self, activity);
	else
		self.page = "location";
		showLocationPage(self, activity);
	end

	setMenuShown(self, document, not self.location);
	document.scroll = document.bound:GetWithinBox(document.scroll);

	return document.ui;
end

function SceneEditorForm:Click(document, activity)
	if self.menuShown or not self.selectedPointType then
		return;
	end

	self.points[self.selectedGroup][self.selectedSet][self.selectedPointType][self.selectedPoint] = placementPosition(self, document);
	self.pointsDirty = true;
end

function SceneEditorForm:MapCenter(document)
	return document.scroll + Vector(0, -20);
end

function SceneEditorForm:UpdateMapDrag(document)
	--The press start index is 0 for as long as a press that began on no element is held.
	if not self.menuShown or self.page ~= "location" or not self.location or not self.location.planet or document.pressStartIndex ~= 0 then
		self.draggingMap = nil;
		return;
	end

	local radius = self.mapRadius;
	local position = document.cursor - self:MapCenter(document);

	if self.draggingMap == nil then
		self.draggingMap = math.abs(position.X) <= radius and math.abs(position.Y) <= radius;
	end

	if self.draggingMap then
		self.location.position = Vector(
			math.max(-radius, math.min(math.floor(position.X + 0.5), radius)),
			math.max(-radius, math.min(math.floor(position.Y + 0.5), radius))
		);
		self.locationDirty = true;
	end
end

function SceneEditorForm:UpdateTyping(activity)
	local old = self.location[self.typing] or "";
	local new = old;

	if UInputMan:HasTextInput() then
		new = new .. UInputMan:GetTextInput();
	end

	if UInputMan:KeyPressed(Key.BACKSPACE) then
		new = new:sub(1, -2);
		self.backspaceTimer:Reset();
	elseif UInputMan:KeyHeld(Key.BACKSPACE) and self.backspaceTimer:IsPastRealMS(400) then
		new = new:sub(1, -2);
	end

	if UInputMan:KeyPressed(Key.RETURN) then
		self.typing = nil;
		showLocationPage(self, activity);
	elseif new ~= old then
		self.location[self.typing] = new;
		changeLocation(self, activity);
	end
end

function SceneEditorForm:Update(document, activity)
	self:UpdateMapDrag(document);

	if self.typing then
		self:UpdateTyping(activity);
		return;
	end

	if UInputMan:KeyPressed(Key.SPACE) then
		setMenuShown(self, document, not self.menuShown);
	end

	if not self.selectedPointType then
		return;
	end

	local max = activity.registry.pointGroups[self.selectedGroup].pointTypes[self.selectedPointType].max;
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

	if UInputMan:MouseButtonPressed(MouseButtons.MOUSE_MIDDLE, activity.menuNavigatingPlayer) then
		for _, points in pairs(self.points[self.selectedGroup][self.selectedSet]) do
			for i, point in pairs(points) do
				if SceneMan:ShortestDistance(point, document.cursor, true).Magnitude < 5 then
					points[i] = nil;
					self.pointsDirty = true;
				end
			end
		end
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
	PrimitiveMan:DrawLinePrimitive(from, from + path, color);

	for distance = self.flowTimer.ElapsedRealTimeMS * self.flowSpeed % self.flowSpacing, length, self.flowSpacing do
		local tip = from + forward * distance;
		local back = tip - forward * self.flowChevronSize;
		PrimitiveMan:DrawLinePrimitive(back + side, tip, color);
		PrimitiveMan:DrawLinePrimitive(back - side, tip, color);
	end
end

--Points after a missing one are drawn in red, since saving would renumber them to close the gap.
function SceneEditorForm:DrawOrderedPoints(activity, requiredData, points, selected)
	local colors = self.markerColors;
	local alarmed = self.flowTimer.ElapsedRealTimeMS % 500 < 250;
	local previous = nil;
	local gap = nil;

	for i = 1, requiredData.max do
		local point = points[i];

		if not point then
			gap = gap or i;
		else
			local label = requiredData.name .. "-" .. i;

			if previous then
				self:DrawFlow(previous, point, gap and colors.red or colors.yellow);
			end

			if gap then
				activity:AddObjectivePoint(alarmed and "!! " .. label .. " !!\nPOINT " .. gap .. " IS MISSING" or label, point + Vector(0, -15), Activity.TEAM_1, GameActivity.ARROWDOWN);
				PrimitiveMan:DrawCirclePrimitive(point, alarmed and 10 or 6, colors.red);
			elseif selected then
				local isSelected = self.selectedPoint == i;
				activity:AddObjectivePoint(label, point + Vector(0, isSelected and -15 or 15), Activity.TEAM_1, isSelected and GameActivity.ARROWDOWN or GameActivity.ARROWUP);
			end

			previous = point;
		end
	end
end

function SceneEditorForm:DrawMap(document, activity)
	local registry = activity.registry;
	local colors = self.markerColors;
	local center = self:MapCenter(document);
	local radius = self.mapRadius;
	local planet = registry.planets[self.location.planet];
	local extent = radius + self.mapPadding;
	activity.drawing.drawMenuBox(nil, center.X - extent, center.Y - extent, center.X + extent, center.Y + extent);

	if planet and planet.glow then
		PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, center, planet.glow, 0, false, false);
	end

	for _, id in ipairs(registry.locationIds) do
		local location = registry.locations[id];

		if id ~= self.locationId and location.planet == self.location.planet then
			PrimitiveMan:DrawCircleFillPrimitive(center + location.position, 1, colors.blue);
		end
	end

	PrimitiveMan:DrawCircleFillPrimitive(center + self.location.position, 2, colors.yellow);
	PrimitiveMan:DrawCirclePrimitive(center + self.location.position, 5, colors.yellow);
	activity.drawing.drawString("Click or drag to move: " .. self.location.position.X .. ", " .. self.location.position.Y, center + Vector(0, extent + 3), radius * 4, 20, nil, nil, 1);
end

function SceneEditorForm:Draw(document, activity)
	local registry = activity.registry;
	local drawing = activity.drawing;
	local colors = self.markerColors;

	for _, element in ipairs(document.ui) do
		local selection = element.Metadata.selection;

		if selection then
			element.Palettes = self[selection] == element.Metadata.data and drawing.menuSelectPalette or nil;
		end
	end

	if not self.menuShown then
		local position = placementPosition(self, document);
		drawing.drawString(position.X .. "-" .. position.Y, document.cursor + Vector(12, 12), 100, 100);

		if self.snapToGrid then
			PrimitiveMan:DrawCircleFillPrimitive(position, 1, colors.yellow);
		end
	end

	if self.menuShown and self.page == "location" then
		if self.location and self.location.planet then
			self:DrawMap(document, activity);
		end
	elseif self.selectedGroup then
		for pointType, points in pairs(self.points[self.selectedGroup][self.selectedSet]) do
			local requiredData = registry.pointGroups[self.selectedGroup].pointTypes[pointType];

			if requiredData.ordered then
				self:DrawOrderedPoints(activity, requiredData, points, self.selectedPointType == pointType);
			end

			for i, point in pairs(points) do
				local label = requiredData.name .. "-" .. i;
				drawing.drawString(label, point + Vector(-drawing.getStringPixelWidth(label) / 2, -20), 150, 20);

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

					if self.selectedPointType == pointType and not requiredData.ordered then
						local arrow = self.selectedPoint == i and GameActivity.ARROWDOWN or GameActivity.ARROWUP;
						local offset = self.selectedPoint == i and Vector(0, -15) or Vector(0, 15);
						activity:AddObjectivePoint(label, point + offset, Activity.TEAM_1, arrow);
					end
				end
			end
		end

		if self.showOthers then
			for _, groupName in ipairs(self.shownGroups) do
				if groupName ~= self.selectedGroup then
					for pointType, points in pairs(self.points[groupName][self.selectedSet] or {}) do
						local name = registry.pointGroups[groupName].pointTypes[pointType].name;

						for j, point in pairs(points) do
							local label = name .. "-" .. j;
							drawing.drawString(label, point + Vector(-drawing.getStringPixelWidth(label) / 2, -20), 150, 20);
							PrimitiveMan:DrawCircleFillPrimitive(point, 2, colors.blue);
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

	if self.page == "location" and self.menuShown then
		status = status .. (self.hint or self.typing and "Type, then press Enter to finish" or activity.locations.describeAccess(activity, self.location));
		self.hint = nil;
		FrameMan:SetScreenText(status, activity:ScreenOfPlayer(activity.menuNavigatingPlayer), 0, 1000, false);
		return;
	end

	if self.selectedGroup then
		status = status .. "Required by: " .. table.concat(self.requiredBy[self.selectedGroup], ", ") .. "\n";
		status = status .. self.selectedGroup .. " - Set " .. self.selectedSet;
	end

	if #self.shownGroups == 0 then
		status = status .. "No missions are chosen for this scene, so it needs no points";
	end

	if self.selectedPointType then
		status = status .. " - " .. registry.pointGroups[self.selectedGroup].pointTypes[self.selectedPointType].name .. " - " .. self.selectedPoint;
	end

	FrameMan:SetScreenText(status, activity:ScreenOfPlayer(activity.menuNavigatingPlayer), 0, 1000, false);
end

function SceneEditorForm:Close()
end

return SceneEditorForm;
