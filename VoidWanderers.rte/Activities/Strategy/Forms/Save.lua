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

--Blended text is drawn with the mask color of its bitmap, which is twice as wide as the text itself.
local function scrambleText(element)
	local lines = {};

	for i = 1, math.floor((element.Height - 6) / FrameMan:CalculateTextHeight(" ", 0, false)) do
		local line = "";
		local byte = math.random(255);

		while byte ~= 10 and FrameMan:CalculateTextWidth(line .. string.char(byte), false) * 2 <= element.Width - 6 do
			line = line .. string.char(byte);
			byte = math.random(255);
		end

		lines[i] = line;
	end

	element.Metadata.scrambled = table.concat(lines, "\n");
	element.Metadata.scrambleTimer:SetRealTimeLimitMS(math.random(200, 1500));
	element.Metadata.scrambleTimer:Reset();
end

local function scrambledSlotOnDraw(element, form, activity)
	if not element.Metadata.scrambled or element.Metadata.scrambleTimer:IsPastRealTimeLimit() then
		scrambleText(element);
	end

	activity.drawing.drawButton(element);

	local position = element.Pos - Vector(0, element.Height / 2 - 3);
	PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, 50, { TextPrimitive(Activity.PLAYER_NONE, position.Rounded, element.Metadata.scrambled, false, 1, 0) });
end

--A hardcore game already in a slot has no other to be saved to.
function SaveForm:Load(document, activity)
	local ui = {};

	local slots = {};
	local hardcoreSlot = activity.hardcoreId and activity.saveSlots.hardcoreSlot(activity);

	for i = 1, activity.constants.MaxSaveGames do
		if hardcoreSlot and i ~= hardcoreSlot then
			table.insert(slots, {
				Type = activity.drawing.elementTypes.BUTTON,
				Palettes = activity.drawing.menuDangerPalette,
				OnDraw = scrambledSlotOnDraw,
				Metadata = {
					scrambleTimer = Timer(),
				},
			});
		else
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