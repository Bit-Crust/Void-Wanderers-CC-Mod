local SceneSelectForm = {};

local function sceneButtonOnClick(element, form, activity)
	local scene = element.Metadata.scene;

	if not scene then
		return;
	end

	activity.sceneToLaunch = scene;
	activity.formToLoad = "LocationEditor.lua";
end

--Whether a scene is a location, and whether it has the points its missions need.
local function describeScene(activity, missionPoints, scene, module)
	local registry = activity.registry;
	local drawing = activity.drawing;
	local location = registry.presets.Location[activity.locations.idOfScene(activity, module, scene.PresetName)];
	local areas = activity.sceneAreas.read(activity, ToScene(scene), module);

	if not location then
		return {
			glyph = "\219",
			palettes = drawing.menuHighlightPalette,
			hint = scene.PresetName .. "\nNot a location" .. (next(areas) and ", though it has points" or ""),
		};
	end

	local points = missionPoints.readPtsData(activity, areas);
	local names = {};
	local problems = {};
	local kind = registry.presets.LocationKind[location.Kind];
	local lacking = missionPoints.unmetRequirements(points, kind);

	if #lacking > 0 then
		table.insert(problems, "\n" .. kind.FriendlyName .. " needs points for " .. table.concat(lacking, "; "));
	end

	for _, missionId in ipairs(location.Missions) do
		local mission = registry.presets.Mission[missionId];
		local unmet = mission and missionPoints.unmetRequirements(points, mission) or { "a mission definition" };
		table.insert(names, mission and mission.FriendlyName or missionId);

		if #unmet > 0 then
			table.insert(problems, "\n" .. names[#names] .. " needs " .. (mission and "points for " or "") .. table.concat(unmet, "; "));
		end
	end

	return {
		glyph = #problems > 0 and "\197" or "\194",
		palettes = #problems > 0 and drawing.menuWarningPalette or drawing.menuNormalPalette,
		hint = scene.PresetName .. "\n" .. kind.FriendlyName .. ". " .. activity.locations.describeAccess(activity, location) .. "\nMissions: " .. (#names > 0 and table.concat(names, ", ") or "none") .. table.concat(problems),
	};
end

function SceneSelectForm:Load(document, activity)
	local ui = {};
	local drawing = activity.drawing;
	local missionPoints = dofile("VoidWanderers.rte/Activities/Utility/MissionPoints.lua");

	local headingHeight = 30;
	local y = 0;

	local sections = {};
	local sectionsByModule = {};

	for moduleID = 0, PresetMan:GetTotalModuleCount() - 1 do
		local module = PresetMan:GetDataModule(moduleID).FileName;
		local section = { module = module, scenes = {}, loaded = {} };

		--The engine registers the scene of a saved game as a preset of this module.
		if module ~= "UserSavedGames.rte" then
			for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", moduleID) do
				table.insert(section.scenes, scene.PresetName);
				section.loaded[scene.PresetName] = describeScene(activity, missionPoints, scene, module);
			end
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
			RelPos = Vector(0, y + headingHeight / 2),
			Centered = true,
			Text = section.module,
			Width = document.resolution.X,
			Height = headingHeight,
		});

		local buttons = {};

		for _, scene in ipairs(section.scenes) do
			local loaded = section.loaded[scene];
			local description = loaded or { glyph = "\217", palettes = drawing.menuDangerPalette, hint = scene .. "\nThis scene's module isn't loaded" };

			table.insert(buttons, {
				Type = drawing.elementTypes.BUTTON,
				Text = description.glyph .. " " .. scene,
				Palettes = description.palettes,
				Hint = description.hint,
				OnClick = sceneButtonOnClick,
				Metadata = {
					scene = loaded and section.module .. "/" .. scene,
				},
			});
		end

		y = activity.mode.addGrid(activity, ui, buttons, y + headingHeight, 140, 160, 20);
	end

	return ui;
end

function SceneSelectForm:Click()
end

function SceneSelectForm:Update()
end

function SceneSelectForm:Draw()
end

function SceneSelectForm:Close()
end

return SceneSelectForm;
