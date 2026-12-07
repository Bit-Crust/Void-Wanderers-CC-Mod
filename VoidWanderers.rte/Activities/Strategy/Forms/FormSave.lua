local SaveForm = {};
-----------------------------------------------------------------------
--	
-----------------------------------------------------------------------
local function saveSlotOnClick(element, form, activity)
	activity.storage.writeItemStoreBackup(activity);
	activity.dataFiles.writeDataFile(activity.GS, "Mods/VoidWanderers.rte/CampaignData/savegame" .. element.Metadata.slotId .. ".dat");
	activity.sceneToLaunch = activity.GS["Scene"];
	activity.modeToLaunch = "Tactics";
end
-----------------------------------------------------------------------
--	
-----------------------------------------------------------------------
local function backButtonOnClick(element, form, activity)
	activity.sceneToLaunch = activity.GS["Scene"];
	activity.modeToLaunch = "Tactics";
end
-----------------------------------------------------------------------
--	Load event. Put all UI element initializations here.
-----------------------------------------------------------------------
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
		local text = "EMPTY";
		local gameState = activity.dataFiles.readDataFile("Mods/VoidWanderers.rte/CampaignData/savegame" .. i .. ".dat");
		
		if gameState then
			local isbroken = false;
			local reason = "";

			if not gameState["PlayerGold"] then
				isbroken = true;
			end

			-- Check that all used factions are installed
			for j = 1, activity.constants.MaxCPUPlayers do
				if gameState["Participant" .. j .. "Active"] == "True" then
					local f = gameState["Participant" .. j .. "Faction"];

					if f == nil then
						isbroken = true;
						break;
					else
						if activity.registry.FactionNames[f] == nil then
							isbroken = true;
							reason = "NO " .. f;
						elseif activity.registry.FactionPlayable[f] == false then
							isbroken = true;
							reason = f .. " NOT PLAYABLE";
						end
					end
				end
			end

			if not isbroken then
				text = activity.registry.FactionNames[gameState["PlayerFaction"]];
			else
				text = "Broken slot #" .. i .. "";
			end
			
			text = text .. "\n" .. reason;
			text = text .. "\n" .. activity.registry.PlanetName[gameState["Planet"] or ""] or "N/A";
			text = text .. "\n" .. activity.formatting.convertTimeToString(tonumber(gameState.Time) or 0);
			text = text .. "\n" .. "\198 " .. (gameState["PlayerGold"] or "NaN") .. " oz";
		end

		local columnsThisRow = columns;

		if i > activity.constants.MaxSaveGames - columnsInLastRow then
			columnsThisRow = columnsInLastRow;
		end
		
		local offset = Vector(xtile * 178 - 89 - columnsThisRow * 89, ytile * 68 - 34 - rows * 34);

		table.insert(ui, {
			Type = activity.drawing.elementTypes.BUTTON,
			Pos = document.center + offset,
			Text = text,
			Width = saveSlotWidth - 4,
			Height = saveSlotHeight - 4,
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
-----------------------------------------------------------------------
-- When a click occurs anywhere without catching in an element
-----------------------------------------------------------------------
function SaveForm:Click()
	--print("Default form click handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SaveForm:Update()
	--print("Default form update handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SaveForm:Draw()
	--print("Default form draw handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SaveForm:Close()
	--print("Default form close handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return SaveForm;