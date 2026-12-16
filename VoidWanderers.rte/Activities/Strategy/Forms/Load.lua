local LoadForm = {};

local function saveOnClick(element, form, activity)
	local saved = element.Metadata.saved;

	if saved.isEmpty or saved.isOthers then
		return;
	end

	if saved.isDangerous and not element.Metadata.confirming then
		element.Metadata.confirming = true;
		element.Text = "MAY CRASH THE GAME\nCLICK AGAIN TO LOAD";
		return;
	end

	if saved.isLegacy then
		activity.GS = saved.gameState;
		activity:updateGameState();
		activity.sceneToLaunch = activity.GS["Scene"];
		activity.modeToLaunch = "Tactics";
	else
		VoidWanderersSaveSlotChoice = element.Metadata.slotChoice;
		activity.saveToLoad = { name = saved.name };
	end
end

local function backButtonOnClick(element, form, activity)
	activity.formToLoad = "Start.lua";
end

function LoadForm:Load(document, activity)
	local ui = {};

	local saveSlotWidth = 180;
	local saveSlotHeight = 70;
	local columns = math.min(4, activity.constants.MaxSaveGames);
	local rows = math.ceil(activity.constants.MaxSaveGames / columns);
	local columnsInLastRow = activity.constants.MaxSaveGames % columns;
	local xTile = 1;
	local yTile = 1;

	for i = 1, activity.constants.MaxSaveGames do
		local saved = activity.saveSlots.read(activity, i);

		local columnsThisRow = columns;

		if i > activity.constants.MaxSaveGames - columnsInLastRow then
			columnsThisRow = columnsInLastRow;
		end

		local offset = Vector(
			xTile * (saveSlotWidth - 2) - (saveSlotWidth / 2 - 1) - columnsThisRow * (saveSlotWidth / 2 - 1), 
			yTile * (saveSlotHeight - 2) - (saveSlotHeight / 2 - 1) - rows * (saveSlotHeight / 2 - 1)
		);

		table.insert(ui, {
			Type = activity.drawing.elementTypes.BUTTON,
			Pos = document.center + offset,
			Text = saved.text,
			Width = saveSlotWidth - 4,
			Height = saveSlotHeight - 4,
			Backdrop = true,
			Palettes = saved.palettes,
			OnClick = saveOnClick,
			Metadata = {
				saved = saved,
			},
		});

		xTile = xTile + 1;

		if xTile > columns then
			xTile = 1;
			yTile = yTile + 1;
		end
	end
	
	--A pending save outlives only a save that was interrupted; resuming it with a slot choice of none has it removed.
	local pending = activity.saveSlots.readPending(activity);

	if pending then
		pending.text = "RECOVER SAVE\n" .. pending.text;

		table.insert(ui, {
			Type = activity.drawing.elementTypes.BUTTON,
			Pos = document.center + Vector(-document.resolution.X / 2 + saveSlotWidth / 2 + 20, -document.resolution.Y / 2 + saveSlotHeight / 2 + 12),
			Text = pending.text,
			Width = saveSlotWidth - 4,
			Height = saveSlotHeight - 4,
			Backdrop = true,
			Palettes = pending.palettes,
			OnClick = saveOnClick,
			Metadata = {
				saved = pending,
				slotChoice = {},
			},
		});
	end

	table.insert(ui, {
		Type = activity.drawing.elementTypes.LABEL,
		Pos = document.center + Vector(0, -document.resolution.Y / 2 + 33),
		Centered = 1,
		Text = "LOAD GAME",
		Width = 800,
		Height = 100,
	});
	
	table.insert(ui, {
		Type = activity.drawing.elementTypes.BUTTON,
		Pos = document.center + Vector(document.resolution.X / 2 - 70 - 20, -document.resolution.Y / 2 + 12 + 20),
		Text = "Back",
		Width = 140,
		Height = 40,
		OnClick = backButtonOnClick,
	});
	
	document.scrollingScreen = { X = false, Y = false };
	document.bound.Corner = document.center * 1;
	document.bound.Height = 0;
	document.bound.Width = 0;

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