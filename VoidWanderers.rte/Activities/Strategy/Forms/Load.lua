local LoadForm = {};

local function saveOnClick(element, form, activity)
	local saved = element.Metadata.saved;

	if saved.isEmpty then
		return;
	end

	if saved.isDangerous and not element.Metadata.confirming then
		element.Metadata.confirming = true;
		element.Text = "MAY CRASH THE GAME\nCLICK AGAIN TO LOAD";
		return;
	end

	if saved.isLegacy then
		activity.saveSalvage.resume(activity, saved.salvaged);
		activity.sceneToLaunch = activity.playerVessel:sceneName(activity);
		activity.modeToLaunch = "Tactics";
	else
		VoidWanderersSaveSlotChoice = element.Metadata.slotChoice;
		--TODO: For the next release, a loaded game's layers should last as long as its scene preset. They are gone once it has loaded, so
		--placing the scene again for other players (prepareSeating) aborts the game; it is loaded with the players it was saved with.
		activity.saveToLoad = { name = saved.name };
	end
end

local function backButtonOnClick(element, form, activity)
	activity.formToLoad = "Start.lua";
end

function LoadForm:Load(document, activity)
	local ui = {};

	local slots = {};

	-- In case a game previously crashed after the save but before assigning it to a slot:
	-- the pending save is displayed if present.
	local pending = activity.saveSlots.readPending(activity);

	if pending then
		table.insert(slots, {
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "RECOVER SAVE\n" .. pending.text,
			Palettes = pending.palettes,
			OnClick = saveOnClick,
			Metadata = {
				saved = pending,
				slotChoice = {},
			},
		});
	end

	for i = 1, activity.constants.MaxSaveGames do
		local saved = activity.saveSlots.read(activity, i);

		table.insert(slots, {
			Type = activity.drawing.elementTypes.BUTTON,
			Text = saved.text,
			Palettes = saved.palettes,
			OnClick = saveOnClick,
			Metadata = {
				saved = saved,
			},
		});
	end

	activity.mode.addGrid(activity, ui, slots, 0, 150, 180, 70, 4);

	activity.mode.addBar(activity, ui, {
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "Back",
			OnClick = backButtonOnClick,
		},
		{
			Type = activity.drawing.elementTypes.LABEL,
			Text = "LOAD GAME",
			Centered = true,
		},
		{
			Type = activity.drawing.elementTypes.LABEL,
		},
	});

	return ui;
end

function LoadForm:Click()
end

function LoadForm:Update()
end

function LoadForm:Draw()
end

function LoadForm:Close()
end

return LoadForm;