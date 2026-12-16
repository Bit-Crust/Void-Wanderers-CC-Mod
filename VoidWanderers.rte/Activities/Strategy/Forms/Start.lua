local StartForm = {};

local function newGameButtonOnClick(element, form, activity)
	activity.formToLoad = "NewGame.lua";
end

local function loadGameButtonOnClick(element, form, activity)
	activity.formToLoad = "Load.lua";
end

function StartForm:Load(document, activity)
	local ui = {};

	activity.mode.addGrid(activity, ui, {
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "New game",
			OnClick = newGameButtonOnClick,
		},
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "Load game",
			OnClick = loadGameButtonOnClick,
		},
	}, 0, 140, 140, 40, 1);

	AudioMan:ClearMusicQueue();
	AudioMan:PlayMusic("Base.rte/Music/Hubnester/ccmenu.ogg", -1, -1);

	return ui;
end

function StartForm:Click()
end

function StartForm:Update()
end

function StartForm:Draw()
end

function StartForm:Close()
end

return StartForm;