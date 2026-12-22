local LocationEditorForm = {};

local function addButton(document, activity, text, relPos, width, height, onClick, data, palettes)
	table.insert(document.ui, {
		Type = activity.drawing.elementTypes.BUTTON,
		RelPos = relPos,
		Text = text,
		Width = width,
		Height = height,
		Visible = true,
		OnClick = onClick,
		Hint = text and activity.drawing.getStringPixelWidth(text) > width - 6 and text or nil,
		Metadata = { data = data },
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

local function clearElementsAfter(document, last)
	for i = #document.ui, last + 1, -1 do
		table.remove(document.ui, i);
	end
end

local showLocation;

--What a location has by its kind, before anything is chosen. The scene's own place on its planet is where it starts, kept on the map.
local function fieldsOfKind(form, activity, kind)
	local registry = activity.registry;
	local adrift = registry.locationKinds[kind].adrift;
	local radius = form.mapRadius;
	local sceneLocation = SceneMan.Scene.Location * (1 / 4);

	return {
		planet = not adrift and (registry.planets["CC-11Y"] and "CC-11Y" or registry.planetIds[1]) or nil,
		position = not adrift and Vector(math.max(-radius, math.min(math.floor(sceneLocation.X + 0.5), radius)), math.max(-radius, math.min(math.floor(sceneLocation.Y + 0.5), radius))) or Vector(),
		bombable = not adrift,
		security = not adrift and 0 or nil,
		class = registry.locationKinds[kind].classed and activity.constants.VesselClasses[1] or nil,
		missions = {},
	};
end

local function declareOnClick(element, form, activity)
	if form.location and form.location.inIndex then
		return;
	end

	form.history:change(form.location);

	if form.location then
		form.location = nil;
	else
		form.location = fieldsOfKind(form, activity, activity.constants.DefaultLocationKind);
		form.location.kind = activity.constants.DefaultLocationKind;
		form.location.name = SceneMan.Scene.PresetName;
		form.location.description = SceneMan.Scene.Description;
	end

	form.typing = nil;
	showLocation(form, activity);
end

local function typeOnClick(element, form, activity)
	local field = element.Metadata.data;
	form.typing = form.typing ~= field and field or nil;
	form.history:close();
	showLocation(form, activity);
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
	form.history:change(form.location);
	form.location.planet = following(activity.registry.planetIds, form.location.planet);
	showLocation(form, activity);
end

local function classOnClick(element, form, activity)
	form.history:change(form.location);
	form.location.class = following(activity.constants.VesselClasses, form.location.class);
	showLocation(form, activity);
end

--What was chosen for a kind is kept while other kinds are looked at.
local function kindOnClick(element, form, activity)
	local location = form.location;
	local chosen = {};
	form.history:change(location);

	for _, field in ipairs(form.kindFields) do
		chosen[field] = location[field];
	end

	form.chosenByKind[location.kind] = chosen;
	location.kind = following(form.sceneKinds, location.kind);
	chosen = form.chosenByKind[location.kind] or fieldsOfKind(form, activity, location.kind);

	for _, field in ipairs(form.kindFields) do
		location[field] = chosen[field];
	end

	showLocation(form, activity);
end

local function securityOnClick(element, form, activity)
	local security = math.max(0, math.min(form.location.security + element.Metadata.data, 100));

	if security ~= form.location.security then
		form.history:change(form.location);
		form.location.security = security;
		showLocation(form, activity);
	end
end

local function bombingOnClick(element, form, activity)
	form.history:change(form.location);
	form.location.bombable = not form.location.bombable;
	showLocation(form, activity);
end

local function missionOnClick(element, form, activity)
	local missions = form.location.missions;
	local present = false;
	form.history:change(form.location);

	for i = #missions, 1, -1 do
		if missions[i] == element.Metadata.data then
			table.remove(missions, i);
			present = true;
		end
	end

	if not present then
		table.insert(missions, element.Metadata.data);
	end

	showLocation(form, activity);
end

local function mapOnDraw(element, form, activity)
	form:DrawMap(element, activity);
end

showLocation = function(form, activity)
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

	local points = form.points;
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

local function saveOnClick(element, form, activity)
	local registry = activity.registry;
	form.typing = nil;
	form.savedPaths = {};

	if not form.history:isSaved() then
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

		form.history:markSaved();
	end

	showLocation(form, activity);
end

local function confirmLeaving(element, form, activity)
	if form.history:isSaved() or element.Metadata.confirming then
		return true;
	end

	element.Metadata.confirming = true;
	element.Text = "\217 LEAVE?";
	element.Hint = "Some changes are unsaved. Click again to leave without them.";
	element.Palettes = activity.drawing.menuDangerPalette;
	return false;
end

--The saved location decides which points the scene has, so it has none to place until there is one.
local function pointsOnClick(element, form, activity)
	if activity.registry.locations[form.locationId] and confirmLeaving(element, form, activity) then
		activity.formToLoad = "SceneEditor.lua";
	end
end

local function backButtonOnClick(element, form, activity)
	if confirmLeaving(element, form, activity) then
		activity.sceneToLaunch = "Void Wanderers";
		activity.formToLoad = "SceneSelect.lua";
	end
end

function LocationEditorForm:Load(document, activity)
	local registry = activity.registry;

	self.mapRadius = 70;
	self.mapPadding = 10;
	self.textPadding = 8;
	self.rowHeight = 20;
	self.markerColors = { yellow = 120, blue = 5 };
	self.savedPaths = {};
	self.menuShown = true;
	self.missionPoints = dofile("VoidWanderers.rte/Activities/Utility/MissionPoints.lua");
	self.backspaceTimer = Timer();

	self.locationId = activity.locations.idOfScene(activity, SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);
	self.locationPath = activity.locations.supportPath(activity, SceneMan.Scene.ModuleName, SceneMan.Scene.PresetName);

	--The copy is edited so that nothing is changed until it is saved.
	self.copyLocation = function(location)
		if not location then
			return nil;
		end

		local copy = {};

		for field, value in pairs(location) do
			copy[field] = value;
		end

		copy.position = location.position * 1;
		copy.missions = { unpack(location.missions) };
		return copy;
	end;

	self.location = self.copyLocation(registry.locations[self.locationId]);
	self.history = dofile("VoidWanderers.rte/Activities/Strategy/EditHistory.lua").new(self.copyLocation);

	--The points as a mission reads them, which are the scene's own areas before those saved for it.
	self.points = self.missionPoints.readPtsData(activity, activity.sceneAreas.read(activity, SceneMan.Scene, SceneMan.Scene.ModuleName));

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
	document.bound = Box(document.scroll, document.scroll);

	local function barButton(text, onClick, hint)
		return { Type = activity.drawing.elementTypes.BUTTON, Text = text, OnClick = onClick, Hint = hint, Metadata = {} };
	end

	activity.mode.addBar(activity, document.ui, {
		barButton("SAVE", saveOnClick),
		barButton("POINTS", pointsOnClick, "POINTS\nThe points the saved kind and missions need. A scene has them only once it is a saved location."),
		barButton("BACK", backButtonOnClick),
	}, true);

	self.lastCommonElement = #document.ui;
	showLocation(self, activity);
	activity.mode.setMenuShown(activity, true);

	return document.ui;
end

function LocationEditorForm:Click(document, activity)
end

function LocationEditorForm:MapCenter(element)
	return element.Pos - Vector(0, element.Height / 2 - self.mapRadius - self.mapPadding);
end

function LocationEditorForm:UpdateMapDrag(document)
	local held = document.ui[document.pressStartIndex or 0];

	if not held or held ~= self.map then
		self.draggingMap = nil;
		return;
	end

	local radius = self.mapRadius;
	local position = document.cursor - self:MapCenter(held);

	if self.draggingMap == nil then
		self.draggingMap = math.abs(position.X) <= radius and math.abs(position.Y) <= radius;
		self.history:close();
	end

	if self.draggingMap then
		local moved = Vector(
			math.max(-radius, math.min(math.floor(position.X + 0.5), radius)),
			math.max(-radius, math.min(math.floor(position.Y + 0.5), radius))
		);

		if moved.X ~= self.location.position.X or moved.Y ~= self.location.position.Y then
			self.history:change(self.location, "map");
			self.location.position = moved;
		end
	end
end

function LocationEditorForm:UpdateTyping(activity)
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
		showLocation(self, activity);
	elseif new ~= old then
		self.history:change(self.location, "typing");
		self.location[self.typing] = new;
		showLocation(self, activity);
	end
end

function LocationEditorForm:StepHistory(activity, isForward)
	local stepped, location = self.history:step(self.location, isForward);

	if stepped then
		self.location = location;
		showLocation(self, activity);
		activity.mode.setMenuShown(activity, self.menuShown);
	end
end

function LocationEditorForm:Update(document, activity)
	self:UpdateMapDrag(document);

	if self.typing then
		self:UpdateTyping(activity);
		return;
	end

	if UInputMan:KeyPressed(Key.SPACE) then
		self.menuShown = not self.menuShown;
		activity.mode.setMenuShown(activity, self.menuShown);
	end

	local controller = activity:GetPlayerController(activity.menuNavigatingPlayer);
	local isRedoing = controller:IsState(Controller.WEAPON_PICKUP);

	if not self.draggingMap and (isRedoing or controller:IsState(Controller.WEAPON_DROP)) then
		self:StepHistory(activity, isRedoing);
	end
end

function LocationEditorForm:DrawMap(element, activity)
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

function LocationEditorForm:Draw(document, activity)
	local status = SceneMan.Scene.PresetName .. "\n";

	for _, path in ipairs(self.savedPaths) do
		status = status .. "Saved to " .. path .. "\n";
	end

	self:ShowStatus(document, activity, status .. (self.typing and "Type, then press Enter to finish" or activity.locations.describeAccess(activity, self.location)));
end

--The engine draws the status, wrapped to the screen and 12 pixels from its top, and the menu keeps clear of it.
function LocationEditorForm:ShowStatus(document, activity, status)
	status = status:gsub("\n$", "");

	if not self.typing and (self.history:canStep(false) or self.history:canStep(true)) then
		status = status .. "\nDrop Device to undo, Pick Up Device to redo";
	end

	if not self.typing then
		status = status .. "\nPress Space to " .. (self.menuShown and "hide" or "show") .. " the menu";
	end

	activity.drawing.showScreenText(status, false);
	document.headerHeight = not self.menuShown and 0 or 16 + FrameMan:CalculateTextHeight(activity.drawing.splitStringToFitWidth(status, document.resolution.X), document.resolution.X, false);
end

function LocationEditorForm:Close()
end

return LocationEditorForm;
