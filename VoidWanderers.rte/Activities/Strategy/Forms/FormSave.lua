local SaveForm = {};

--A save that fails to load leaves the game stowed in the GS on the way here, which it goes back to.
local function resumeFromPending(activity, choice)
	VoidWanderersSaveSlotChoice = choice;
	activity.saveToLoad = {
		name = activity.saveSlots.pendingName,
		onFailure = function()
			activity.sceneToLaunch = activity.GS["Scene"];
			activity.modeToLaunch = "Tactics";
		end,
	};
end

local function saveSlotOnClick(element, form, activity)
	resumeFromPending(activity, { slot = element.Metadata.slotId });
end

local function backButtonOnClick(element, form, activity)
	resumeFromPending(activity, {});
end

function SaveForm:Load(document, activity)
	local ui = {};

	local saveSlotWidth = 180;
	local saveSlotHeight = 70;
	local columns = math.min(4, activity.constants.MaxSaveGames);
	local rows = math.floor(activity.constants.MaxSaveGames / columns);
	local columnsInLastRow = activity.constants.MaxSaveGames % columns;
	local xtile = 1;
	local ytile = 1;

	for i = 1, activity.constants.MaxSaveGames do
		local saved = activity.saveSlots.read(activity, i);

		local columnsThisRow = columns;

		if i > activity.constants.MaxSaveGames - columnsInLastRow then
			columnsThisRow = columnsInLastRow;
		end
		
		local offset = Vector(xtile * 178 - 89 - columnsThisRow * 89, ytile * 68 - 34 - rows * 34);

		table.insert(ui, {
			Type = activity.drawing.elementTypes.BUTTON,
			Pos = document.center + offset,
			Text = saved.text,
			Width = saveSlotWidth - 4,
			Height = saveSlotHeight - 4,
			Palettes = saved.palettes,
			OnClick = saveSlotOnClick,
			Metadata = {
				slotId = #ui + 1,
			}
		});

		xtile = xtile + 1;

		if xtile > columns then
			xtile = 1;
			ytile = ytile + 1;
		end
	end
	
	table.insert(ui, {
		Type = activity.drawing.elementTypes.LABEL,
		Pos = document.center + Vector(0, -document.resolution.Y / 2 + 33),
		Text = "SAVE GAME",
		Centered = 1,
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
	AudioMan:ClearMusicQueue();
	AudioMan:PlayMusic("Base.rte/Music/Hubnester/ccmenu.ogg", -1, -1);
	
	return ui;
end

function SaveForm:Click()
end

function SaveForm:Update()
end

function SaveForm:Draw()
end

function SaveForm:Close()
end

return SaveForm;