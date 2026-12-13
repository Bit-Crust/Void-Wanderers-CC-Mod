local SceneSelectForm = {};

local function sceneButtonOnClick(element, form, activity)
	local scene = element.Metadata.scene;

	if not scene then
		return;
	end

	activity.editedLocation = element.Metadata.location;
	activity.sceneToLaunch = scene;
	activity.formToLoad = "FormSceneEditor.lua";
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
	local registry = activity.registry;
	local drawing = activity.drawing;

	local buttonWidth = 140;
	local buttonHeight = 40;
	local headingHeight = 30;
	local columns = 5;
	local y = document.center.Y - document.resolution.Y / 2 + buttonHeight;

	local sceneLocations = {};

	for _, location in ipairs(registry.locationIds) do
		for _, scene in ipairs(registry.locations[location].scenes) do
			sceneLocations[scene] = sceneLocations[scene] or location;
		end
	end

	local sections = {};
	local sectionsByModule = {};

	for moduleID = 0, PresetMan:GetTotalModuleCount() - 1 do
		local module = PresetMan:GetDataModule(moduleID).FileName;
		local section = { module = module, scenes = {}, loaded = {}, data = {} };

		for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", moduleID) do
			table.insert(section.scenes, scene.PresetName);
			section.loaded[scene.PresetName] = true;
			section.data[scene.PresetName] = next(activity.sceneAreas.read(activity, ToScene(scene), module)) ~= nil;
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
					section = { module = module, scenes = {}, loaded = {}, data = {} };
					table.insert(sections, section);
					sectionsByModule[module] = section;
				end

				section.data[scene] = true;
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

			table.insert(ui, {
				Type = drawing.elementTypes.BUTTON,
				Pos = Vector(document.center.X + (column - (columns + 1) / 2) * buttonWidth, y + row * buttonHeight),
				Text = scene,
				Width = buttonWidth,
				Height = buttonHeight,
				Palettes = not section.loaded[scene] and drawing.menuDeniedPalette or not section.data[scene] and drawing.menuSelectPalette or drawing.menuNormalPalette,
				OnClick = sceneButtonOnClick,
				Metadata = {
					scene = section.loaded[scene] and section.module .. "/" .. scene,
					location = sceneLocations[scene],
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

function SceneSelectForm:Draw()
end

function SceneSelectForm:Close()
end

return SceneSelectForm;
