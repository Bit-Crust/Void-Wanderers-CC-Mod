local StartForm = {};

local function newGameButtonOnClick(element, form, activity)
	activity.formToLoad = "FormNewGame.lua";
end

local function loadGameButtonOnClick(element, form, activity)
	activity.formToLoad = "FormLoad.lua";
end

function StartForm:Load(document, activity)
	local ui = {};
	
	table.insert(ui, {
		Type = activity.drawing.elementTypes.BUTTON,
		Pos = document.center + Vector(0, -20),
		Text = "New game",
		Width = 140,
		Height = 40,
		OnClick = newGameButtonOnClick,
	});

	table.insert(ui, {
		Type = activity.drawing.elementTypes.BUTTON,
		Pos = document.center + Vector(0, 20),
		Text = "Load game",
		Width = 140,
		Height = 40,
		OnClick = loadGameButtonOnClick,
	});
	
	document.scrollingScreen = { X = false, Y = false };
	document.bound.Corner = document.center * 1;
	document.bound.Height = 0;
	document.bound.Width = 0;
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