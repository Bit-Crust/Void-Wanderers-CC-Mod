local SceneSelectForm = {};

local function sceneButtonOnClick(element, form, activity)
	local scene = element.Metadata.scene;

	if not scene then
		return;
	end

	activity.sceneToLaunch = scene;
	activity.formToLoad = "FormSceneEditor.lua";
end

local function sceneButtonOnHover(element, form, activity)
	form.hint = element.Metadata.hint;
end

--Whether a scene is a location, and whether it has the points its missions need.
local function describeScene(activity, missionPoints, scene, module)
	local registry = activity.registry;
	local drawing = activity.drawing;
	local location = registry.locations[activity.locations.idOfScene(activity, module, scene.PresetName)];
	local areas = activity.sceneAreas.read(activity, ToScene(scene), module);

	if not location then
		return {
			glyph = "\219",
			palettes = drawing.menuSelectPalette,
			hint = scene.PresetName .. "\nNot a location" .. (next(areas) and ", though it has points" or ""),
		};
	end

	local points = missionPoints.readPtsData(activity, areas);
	local names = {};
	local problems = {};
	local kind = registry.locationKinds[location.kind];
	local lacking = missionPoints.unmetRequirements(points, kind);

	if #lacking > 0 then
		table.insert(problems, "\n" .. kind.name .. " needs points for " .. table.concat(lacking, "; "));
	end

	for _, missionId in ipairs(location.missions) do
		local mission = registry.missions[missionId];
		local unmet = mission and missionPoints.unmetRequirements(points, mission) or { "a mission declaration" };
		table.insert(names, mission and mission.name or missionId);

		if #unmet > 0 then
			table.insert(problems, "\n" .. names[#names] .. " needs " .. (mission and "points for " or "") .. table.concat(unmet, "; "));
		end
	end

	return {
		glyph = #problems > 0 and "\197" or "\194",
		palettes = #problems > 0 and drawing.menuWarningPalette or drawing.menuNormalPalette,
		hint = scene.PresetName .. "\n" .. registry.locationKinds[location.kind].name .. ". " .. activity.locations.describeAccess(activity, location) .. "\nMissions: " .. (#names > 0 and table.concat(names, ", ") or "none") .. table.concat(problems),
	};
end

local function placeElements(form, document)
	local top = document.center.Y - document.resolution.Y / 2;
	local bottom = top + document.resolution.Y;

	for i, element in ipairs(form.elements) do
		element.Pos = form.basePositions[i] - Vector(0, form.scroll);
		element.Visible = element.Pos.Y + element.Height / 2 > top and element.Pos.Y - element.Height / 2 < bottom;
	end
end

function SceneSelectForm:Load(document, activity)
	local ui = {};
	local drawing = activity.drawing;
	local missionPoints = dofile("VoidWanderers.rte/Activities/Tactics/MissionPoints.lua");

	local buttonWidth = 140;
	local buttonHeight = 20;
	local headingHeight = 30;
	local columns = math.floor(document.resolution.X / buttonWidth);
	local y = document.center.Y - document.resolution.Y / 2 + buttonHeight;

	local sections = {};
	local sectionsByModule = {};

	for moduleID = 0, PresetMan:GetTotalModuleCount() - 1 do
		local module = PresetMan:GetDataModule(moduleID).FileName;
		local section = { module = module, scenes = {}, loaded = {} };

		for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", moduleID) do
			table.insert(section.scenes, scene.PresetName);
			section.loaded[scene.PresetName] = describeScene(activity, missionPoints, scene, module);
		end

		if #section.scenes > 0 then
			table.insert(sections, section);
			sectionsByModule[module] = section;
		end
	end

	--TODO: For the next release, LuaMan's directory and file listings should resolve module paths like its other file functions do.
	local supportModules = {};

	for directory in LuaMan:GetDirectoryList(PresetMan:GetFullModulePath("VoidWanderers.rte/Support/")) do
		table.insert(supportModules, directory .. ".rte");
	end

	table.sort(supportModules);

	for _, module in ipairs(supportModules) do
		local section = sectionsByModule[module];

		for file in LuaMan:GetFileList(PresetMan:GetFullModulePath(activity.sceneAreas.supportDirectory(module))) do
			local scene = file:match("^(.+)%.ini$");

			if scene and not (section and section.loaded[scene]) then
				if not section then
					section = { module = module, scenes = {}, loaded = {} };
					table.insert(sections, section);
					sectionsByModule[module] = section;
				end

				table.insert(section.scenes, scene);
			end
		end
	end

	for _, section in ipairs(sections) do
		table.sort(section.scenes);

		table.insert(ui, {
			Type = drawing.elementTypes.LABEL,
			Pos = Vector(document.center.X, y - (buttonHeight - headingHeight) / 2),
			Centered = 1,
			Text = section.module,
			Width = columns * buttonWidth,
			Height = headingHeight,
		});

		y = y + headingHeight;

		for i, scene in ipairs(section.scenes) do
			local column = (i - 1) % columns + 1;
			local row = math.floor((i - 1) / columns);
			local loaded = section.loaded[scene];
			local description = loaded or { glyph = "\217", palettes = drawing.menuDeniedPalette, hint = scene .. "\nThis scene's module isn't loaded" };

			table.insert(ui, {
				Type = drawing.elementTypes.BUTTON,
				Pos = Vector(document.center.X + (column - (columns + 1) / 2) * buttonWidth, y + row * buttonHeight),
				Text = description.glyph .. " " .. scene,
				Width = buttonWidth,
				Height = buttonHeight,
				Palettes = description.palettes,
				OnHover = sceneButtonOnHover,
				OnClick = sceneButtonOnClick,
				Metadata = {
					scene = loaded and section.module .. "/" .. scene,
					hint = description.hint,
				},
			});
		end

		y = y + math.ceil(#section.scenes / columns) * buttonHeight;
	end

	--The camera can't leave the scene, which is shorter than the list can be, so the elements move under a still camera instead.
	--Strategy's scroll is still let to move each frame and is taken back in Update, so wheel and edge pull both carry over.
	document.scrollingScreen = { X = false, Y = true };
	document.bound.Corner = document.center - Vector(0, document.resolution.Y);
	document.bound.Width = 0;
	document.bound.Height = document.resolution.Y * 2;
	document.scroll = document.center * 1;

	self.elements = ui;
	self.basePositions = {};

	for i, element in ipairs(ui) do
		self.basePositions[i] = element.Pos;
	end

	self.scroll = 0;
	self.maxScroll = math.max(y - document.center.Y - document.resolution.Y / 2, 0);
	placeElements(self, document);

	return ui;
end

function SceneSelectForm:Click()
end

function SceneSelectForm:Update(document, activity)
	self.scroll = math.max(0, math.min(self.scroll + document.scroll.Y - document.center.Y, self.maxScroll));
	document.scroll = document.center * 1;
	document.cursor = document.mouse + document.scroll;
	placeElements(self, document);
end

function SceneSelectForm:Draw(document, activity)
	if self.hint then
		local _, breaks = self.hint:gsub("\n", "");
		local width = document.resolution.X;
		local height = 20 + (breaks + 1) * 11;
		local corner = document.center + Vector(-width / 2, document.resolution.Y / 2 - height);

		if document.mouse.Y > 0 then
			corner.Y = document.center.Y - document.resolution.Y / 2;
		end

		PrimitiveMan:DrawBoxFillPrimitive(corner, corner + Vector(width, height), activity.drawing.menuNormalIdle[1]);
		activity.drawing.drawString(self.hint, corner + Vector(width / 2, 6), width - 40, height, nil, nil, 1);
		self.hint = nil;
	end
end

function SceneSelectForm:Close()
end

return SceneSelectForm;
