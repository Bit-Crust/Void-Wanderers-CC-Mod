local SaveForm = {};

--A save that fails to load leaves the game as it was stowed on the way here, which it goes back to.
local function resumeFromPending(activity, choice)
	VoidWanderersSaveSlotChoice = choice;
	activity.saveToLoad = {
		name = activity.saveSlots.pendingName,
		onFailure = function()
			activity.sceneToLaunch = activity.playerVessel:sceneName(activity);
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

	local slots = {};

	for i = 1, activity.constants.MaxSaveGames do
		local saved = activity.saveSlots.read(activity, i);

		table.insert(slots, {
			Type = activity.drawing.elementTypes.BUTTON,
			Text = saved.text,
			Palettes = saved.palettes,
			OnClick = saveSlotOnClick,
			Metadata = {
				slotId = i,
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
			Text = "SAVE GAME",
			Centered = true,
		},
		{
			Type = activity.drawing.elementTypes.LABEL,
		},
	});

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