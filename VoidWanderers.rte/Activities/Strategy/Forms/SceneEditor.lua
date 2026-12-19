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

local function addLabel(document, activity, text, relPos, width, height, backdrop)
	table.insert(document.ui, {
		Type = activity.drawing.elementTypes.LABEL,
		RelPos = relPos,
		Text = text,
		Width = width,
		Height = height,
		Visible = true,
		Centered = true,
		Backdrop = backdrop,
		Metadata = {},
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

--The sets after it move down in number, which leaves the last number without points. A group always has a set, if only an empty one.
local function removeSet(form, activity, set)
	local groupName = form.selectedGroup;
	local sets = form.points[groupName];

	for _, pointType in ipairs(activity.registry.pointGroups[groupName].pointTypes) do
		form.areas[activity.sceneAreas.pointAreaName(groupName, #sets, pointType.name)] = nil;
	end

	table.remove(sets, set);

	if #sets == 0 then
		addSet(form, activity, groupName);
	end

	form.pointsDirty = true;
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

	for groupName, sets in pairs(form.points) do
		for set, pointTypes in pairs(sets) do
			for pointType, points in pairs(pointTypes) do
				local requiredData = registry.pointGroups[groupName].pointTypes[pointType];
				local boxes = {};

				for i, point in ipairs(points) do
					boxes[i] = requiredData.type == "Box" and point or sceneAreas.pointBox(SceneMan.Scene, point);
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
		bombable = not adrift,
		security = not adrift and 0 or nil,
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

local function mapOnDraw(element, form, activity)
	form:DrawMap(element, activity);
end

showLocationPage = function(form, activity)
	local document = activity.document;
	local registry = activity.registry;
	local drawing = activity.drawing;
	local location = form.location;
	clearElementsAfter(document, form.lastCommonElement);

	--The map goes between the two columns where there is room for it, or else above the right one.
	local mapSize = (form.mapRadius + form.mapPadding) * 2;
	local isMapBetween = document.resolution.X >= 440 + mapSize;
	local margin = marginAround(document, isMapBetween and 440 + mapSize or 440);
	local available = document.resolution.X - margin * 2;
	local width = math.min(200, math.floor(available * 200 / 440));
	local height = form.rowHeight;
	local left = -document.resolution.X / 2 + margin + width / 2;
	local bottom = -height / 2;

	local declareText = not location and "MAKE THIS SCENE A LOCATION" or location.inIndex and "LOCATION SET BY INDEX FILE" or "REMOVE THIS LOCATION";
	addButton(document, activity, declareText, Vector(left, bottom), width, height, declareOnClick, nil, location and drawing.menuDangerPalette);

	if not location then
		return;
	end

	local function typed(field)
		return (location[field] or "") .. (form.typing == field and "_" or "");
	end

	addButton(document, activity, nil, Vector(left, bottom - 80), width, 120, typeOnClick, "description", form.typing == "description" and drawing.menuHighlightPalette);
	addLabel(document, activity, typed("description"), Vector(left, bottom - 80), width - form.textPadding * 2, 120 - form.textPadding * 2);

	local kind = registry.locationKinds[location.kind];
	local row = bottom - 160;

	local function addField(text, onClick, hint, typedField)
		addButton(document, activity, text, Vector(left, row), width, height, onClick, typedField, typedField and form.typing == typedField and drawing.menuHighlightPalette);
		document.ui[#document.ui].Hint = hint and text .. "\n" .. hint;
		row = row - height;
	end

	--Only a place on a planet can be contested or bombed.
	if not kind.adrift then
		addField("Bombing: " .. (location.bombable and "yes" or "no"), bombingOnClick, "Whether a team here can call in its ship's bombs.");

		addButton(document, activity, "-", Vector(left - width / 2 + 10, row), 20, height, securityOnClick, -5);
		addLabel(document, activity, "Security: " .. location.security, Vector(left, row), width - 40, height, true);
		addButton(document, activity, "+", Vector(left + width / 2 - 10, row), 20, height, securityOnClick, 5);
		row = row - height;

		local planet = registry.planets[location.planet];
		addField("Planet: " .. (planet and planet.name or "none"), planetOnClick, "Ships in orbit of this planet can fly here. A module's index file can declare planets of its own.");
	end

	if kind.classed then
		addField("Class: " .. location.class, classOnClick, "The size of the vessel.");
	end

	gatherAreas(form, activity);
	local points = form.missionPoints.readPtsData(activity, form.areas);
	local lacking = form.missionPoints.unmetRequirements(points, kind);
	addField("Kind: " .. kind.name, kindOnClick, "The kind of location decides the missions it can have." .. (#lacking > 0 and "\nThe scene still needs points for " .. table.concat(lacking, "; ") .. "." or ""));
	document.ui[#document.ui].Palettes = #lacking > 0 and drawing.menuWarningPalette or nil;
	addField("Name: " .. typed("name"), typeOnClick, nil, "name");

	local missionWidth = math.min(240, math.floor(available * 240 / 440));
	local right = document.resolution.X / 2 - margin - missionWidth / 2;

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

		local palettes = offered and (#unmet > 0 and drawing.menuWarningPalette or drawing.menuHighlightPalette) or nil;
		addButton(document, activity, mission.name .. (mission.contract and "" or " (no contract)") .. (#unmet > 0 and " needs " .. table.concat(groups, ", ") or ""), Vector(right, bottom - (#missionIds - i) * height), missionWidth, height, missionOnClick, id, palettes);
		local element = document.ui[#document.ui];
		element.Hint = (mission.contract and "Contract: " or "Without a contract: ") .. mission.briefing .. "\n" .. mission.name .. (offered and " can happen here" or " can't happen here") .. (#unmet > 0 and ". The scene still needs points for " .. table.concat(unmet, "; ") .. "." or ". The scene has all the points it needs.");
	end

	if location.planet then
		local captionHeight = 20;
		local mapHeight = mapSize + captionHeight;
		local x = isMapBetween and (width - missionWidth) / 2 or right;
		local y = isMapBetween and -math.max(mapHeight / 2, document.resolution.Y / 2 - document.barHeight) or -#missionIds * height - mapHeight / 2;

		form.map = {
			Type = drawing.elementTypes.BUTTON,
			RelPos = Vector(x, y),
			Width = mapSize,
			Height = mapHeight,
			Visible = true,
			OnDraw = mapOnDraw,
			Metadata = {},
		};

		table.insert(document.ui, form.map);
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
		element.Text = "\217 LEAVE?";
		element.Hint = "Some changes are unsaved. Click again to leave without them.";
		element.Palettes = activity.drawing.menuDangerPalette;
		return;
	end

	activity.sceneToLaunch = "Void Wanderers";
	activity.formToLoad = "SceneSelect.lua";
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
	self.mapRadius = 70;
	self.mapPadding = 10;
	self.textPadding = 8;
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

		local sets = activity.sceneAreas.setsOf(self.areas, groupName);

		for set = 1, sets[#sets] or 1 do
			addSet(self, activity, groupName);

			for pointType, requiredData in ipairs(registry.pointGroups[groupName].pointTypes) do
				local name = activity.sceneAreas.pointAreaName(groupName, set, requiredData.name);
				self.points[groupName][set][pointType] = requiredData.type == "Box" and { unpack(self.areas[name] or {}) } or activity.sceneAreas.centers(self.areas, name);
			end
		end
	end

	--A scene can be of any kind that some mission is for. The others are stations, which have no scene.
	self.sceneKinds = {};
	self.chosenByKind = {};
	self.kindFields = { "planet", "position", "bombable", "security", "class", "missions" };

	for _, kind in ipairs(registry.locationKindIds) do
		for _, mission in ipairs(registry.missionIds) do
			if registry.missions[mission].locationKind == kind then
				table.insert(self.sceneKinds, kind);
				break;
			end
		end
	end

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
		barButton(self.location and "LOCATION" or "POINTS", pageOnClick),
		barButton("BACK", backButtonOnClick),
	}, true);

	self.lastCommonElement = #document.ui;
	gatherShownGroups(self, activity);

	--A scene has points to place only once it has a kind, so one that isn't a location starts with becoming one.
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
				if requiredData.single then
					points[1] = position;
				else
					table.insert(points, dragging.index, position);
				end

				self.pointsDirty = true;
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

		self.pointsDirty = true;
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
		table.remove(points, index);
		self.selectedPoint = math.min(self.selectedPoint, #points);
		self.pointsDirty = true;
	end
end

function SceneEditorForm:MapCenter(element)
	return element.Pos - Vector(0, element.Height / 2 - self.mapRadius - self.mapPadding);
end

function SceneEditorForm:UpdateMapDrag(document)
	local held = document.ui[document.pressStartIndex or 0];

	if not held or held ~= self.map then
		self.draggingMap = nil;
		return;
	end

	local radius = self.mapRadius;
	local position = document.cursor - self:MapCenter(held);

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

	self:UpdatePlacing(document, activity);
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

function SceneEditorForm:DrawMap(element, activity)
	local registry = activity.registry;
	local colors = self.markerColors;
	local center = self:MapCenter(element);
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
	activity.drawing.drawString("Drag to move: " .. self.location.position.X .. ", " .. self.location.position.Y, center + Vector(0, extent + 3), element.Width, 20, nil, nil, 1);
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

	if self.selectedGroup and not (self.menuShown and self.page == "location") then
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

	if self.page == "location" and self.menuShown then
		self:ShowStatus(document, activity, status .. (self.typing and "Type, then press Enter to finish" or activity.locations.describeAccess(activity, self.location)));
		return;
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
	activity.drawing.showScreenText(status, false);
	document.headerHeight = self.menuShown and 16 + FrameMan:CalculateTextHeight(activity.drawing.splitStringToFitWidth(status, document.resolution.X), document.resolution.X, false) or 0;
end

function SceneEditorForm:Close()
end

return SceneEditorForm;
