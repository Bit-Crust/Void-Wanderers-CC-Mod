local NewGameForm = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function NewGameForm:spawnDisplayActor(activity, faction, pos)
	local actor = activity.spawning.spawnRandomInfantry(activity, Activity.NOTEAM, pos, faction, Actor.AIMODE_SENTRY);

	if actor then
		local function recursiveDisableScripts(mosRotating)
			for attachable in mosRotating.Attachables do
				recursiveDisableScripts(attachable);
			end

			mosRotating:EnableOrDisableAllScripts(false);
		end

		recursiveDisableScripts(actor);
		actor:SetControllerMode(Controller.CIM_DISABLED, -1);
		actor.ToSettle = true;
		actor.HUDVisible = false;
		actor.IgnoreTerrain = true;
		actor.IgnoresActorHits = true;
		actor.HFlipped = false;
		actor.SimUpdatesBetweenScriptedUpdates = 0;
		actor.HitsMOs = false;
		actor.GetsHitByMOs = false;
		actor.PlayerControllable = false;
		actor:ClearForces();

		if actor.Height > self.factionTileHeight then
			actor.Scale = self.factionTileHeight / actor.Height;
		end
	end

	return actor;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
local function okButtonOnClick(element, form, activity)
	local cpu = {};
	
	for index = 1, form.playableFactionCount do
		local factionInSlot = form.selectedParticipants[index];

		if factionInSlot ~= 0 then
			table.insert(cpu, form.playableFactions[factionInSlot]);
		end
	end
	
	for index = 1, #form.factionsStatic do
		table.insert(cpu, form.factionsStatic[index]);
	end

	activity.GS = activity:makeFreshGameState(cpu[1], cpu);
	activity.sceneToLaunch = activity.GS["Scene"];
	activity.modeToLaunch = "Tactics";
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
local function backButtonOnClick(element, form, activity)
	activity.formToLoad = "FormStart.lua";
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
local function factionButtonOnClick(element, form, activity)
	local meta = element.Metadata;
	local faction = meta.factionId;
	local factionIndex = meta.index;

	local removing = false;
	local relevantIndex = 0;
	
	for index = 1, form.playableFactionCount do
		local factionInSlot = form.selectedParticipants[index];
		
		if factionInSlot == 0 then
			if relevantIndex == 0 then
				relevantIndex = index;
			end
		else
			if factionInSlot == factionIndex then
				removing = true;
				relevantIndex = index;
				break;
			end
		end
	end

	if not removing then
		local slot = form.participantSlots[relevantIndex];
		slot.Metadata.actor = form:spawnDisplayActor(activity, faction, slot.Pos);

		form.selectedParticipants[relevantIndex] = factionIndex;
		form.factionButtons[factionIndex].Palettes = activity.drawing.menuDeniedPalette;

		form.addSoundContainer:Play();
	else
		local slotMeta = form.participantSlots[relevantIndex].Metadata;
		local actor = slotMeta.actor;

		if actor ~= nil then
			actor.ToDelete = true;

			slotMeta.actor = nil;
		end
		
		form.selectedParticipants[relevantIndex] = 0;
		form.factionButtons[factionIndex].Palettes = activity.drawing.menuNormalPalette;

		form.removeSoundContainer:Play();
	end
	
	local validParticipants = 0;
	local firstHole = 0;

	for index = 1, form.playableFactionCount do
		if form.selectedParticipants[index] == 0 then
			if firstHole == 0 then
				firstHole = index;
			end
		else
			validParticipants = validParticipants + 1;
		end
	end

	local playerSelected = firstHole ~= 1;

	if firstHole == 0 then
		form.phaseLabel.Text = "ALL FACTIONS SELECTED, REARRANGE OR CONTINUE";
	elseif playerSelected then
		form.phaseLabel.Text = "SELECT CPU " .. (firstHole - 1) .. " FACTION";
	else
		form.phaseLabel.Text = "SELECT PLAYER FACTION";
	end

	form.okButton.Visible = validParticipants >= 5 and playerSelected;
end
-----------------------------------------------------------------------
--	Load event. Put all UI element initialiations here.
-----------------------------------------------------------------------
function NewGameForm:Load(document, activity)
	local ui = {};

	self.addSoundContainer = CreateSoundContainer("Confirm", "Base.rte");
	self.removeSoundContainer = CreateSoundContainer("Error", "Base.rte");

	self.playableFactions = {};
	self.factionsStatic = {};

	for i = 1, #activity.registry.Factions do
		local faction = activity.registry.Factions[i];	

		if activity.registry.FactionStaticInvolvement[faction] then
			table.insert(self.factionsStatic, faction);
		elseif activity.registry.FactionPlayable[faction] then
			table.insert(self.playableFactions, faction);
		end
	end

	self.playableFactionCount = #self.playableFactions;
	self.selectedParticipants = {};

	for i = 1, self.playableFactionCount do
		self.selectedParticipants[i] = 0;
	end
	
	self.factionButtons = {};
	self.participantSlots = {};
	self.participantLabels = {};
	
	local factionTileWidth = 60;
	local factionTileHeight = 70;
	self.factionTileHeight = factionTileHeight;
	local participantsTileHeight = 83;
	local columns = math.floor(FrameMan.PlayerScreenWidth / (factionTileWidth + 1));
	local rows = math.ceil(self.playableFactionCount / columns);
	local columnsInLastRow = self.playableFactionCount % columns;
	local xTile = 0;
	local yTile = 0;
	local maxDescriptionLines = 0;

	for i = 1, self.playableFactionCount do
		local faction = self.playableFactions[i];
		local columnsThisRow = columns;

		if i > self.playableFactionCount - columnsInLastRow then
			columnsThisRow = columnsInLastRow;
		end

		local factionSlotOffset = document.center + Vector(
			xTile * (factionTileWidth) + (factionTileWidth / 2) - columnsThisRow * (factionTileWidth / 2), 
			-40 - (factionTileHeight / 2) - yTile * (factionTileHeight)
		);

		local participantSlotOffset = document.center + Vector(
			xTile * (factionTileWidth) + (factionTileWidth / 2) - columnsThisRow * (factionTileWidth / 2), 
			40 + (participantsTileHeight / 2) + yTile * (participantsTileHeight)
		);

		local textContent = activity.registry.FactionDescriptions[faction];
		maxDescriptionLines = math.max(maxDescriptionLines, activity.drawing.getStringPixelWidth(textContent, nil, true) / (document.resolution.X - 40));

		self:spawnDisplayActor(activity, faction, factionSlotOffset);

		local factionButton = {
			Type = activity.drawing.elementTypes.BUTTON,
			Pos = factionSlotOffset,
			Text = "",
			Width = factionTileWidth,
			Height = factionTileHeight,
			Backdrop = false,
			Palettes = activity.drawing.menuNormalPalette,
			OnClick = factionButtonOnClick,
			Metadata = {
				index = i,
				factionId = faction,
				factionName = activity.registry.FactionNames[faction],
				description = activity.drawing.splitStringToFitWidth(textContent, document.resolution.X - 40, true),
			},
		};

		table.insert(self.factionButtons, factionButton);
		table.insert(ui, factionButton);

		local participantSlot = {
			Type = activity.drawing.elementTypes.LABEL,
			Pos = participantSlotOffset + Vector(0, 7),
			Text = "",
			Width = factionTileWidth,
			Height = factionTileHeight,
			Backdrop = false,
			Metadata = {
				actor = nil,
			},
		};

		table.insert(self.participantSlots, participantSlot);
		table.insert(ui, participantSlot);

		local participantLabel = {
			Type = activity.drawing.elementTypes.LABEL,
			Pos = participantSlotOffset + Vector(0, -34),
			Text = i == 1 and "PLAYER" or ("FACTION " .. i),
			Centered = true,
			Width = factionTileWidth,
			Height = 14,
			Backdrop = true,
			Palettes = i == 1 and activity.drawing.menuSelectPalette or activity.drawing.menuNormalPalette,
			State = i == 1 and activity.drawing.elementStates.IDLE or activity.drawing.elementStates.MOUSE_OVER,
		};
		
		table.insert(self.participantLabels, participantLabel);
		table.insert(ui, participantLabel);

		xTile = xTile + 1;

		if (xTile >= columns) then
			xTile = 0;
			yTile = yTile + 1;
		end
	end

	local maxDescriptionHeight = math.ceil(maxDescriptionLines) * 11;
	local vertOffset = Vector(0, 0);

	local okButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Pos = document.center + vertOffset,
		Text = "OK",
		Width = 140,
		Height = 40,
		Visible = false,
		OnClick = okButtonOnClick,
	};

	table.insert(ui, okButton);
	self.okButton = okButton;

	local factionInfoBackdrop = {
		Type = activity.drawing.elementTypes.LABEL,
		Preset = nil,
		Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8 + 40),
		Text = "",
		Centered = true,
		Width = document.resolution.X + 8,
		Height = maxDescriptionHeight + 80,
		Backdrop = true,
	};

	table.insert(ui, factionInfoBackdrop);
	self.factionInfoBackdrop = factionInfoBackdrop;

	vertOffset.Y = -(40 + rows * factionTileHeight + 22);

	local phaseLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Preset = nil,
		Pos = document.center + vertOffset,
		Text = "SELECT STARTING FACTION",
		Centered = true,
		Width = 800,
		Height = 11,
	};
	
	table.insert(ui, phaseLabel);
	self.phaseLabel = phaseLabel;

	vertOffset.Y = vertOffset.Y - (maxDescriptionHeight / 2 + 22);

	local factionDescriptionLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Preset = nil,
		Pos = document.center + vertOffset,
		Text = "",
		SmallFont = true,
		Centered = true,
		Width = document.resolution.X - 40,
		Height = 100,
	};

	table.insert(ui, factionDescriptionLabel);
	self.factionDescriptionLabel = factionDescriptionLabel;

	vertOffset.Y = vertOffset.Y - (maxDescriptionHeight / 2 + 22);

	local factionNameLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Preset = nil,
		Pos = document.center + vertOffset,
		Text = "",
		Centered = true,
		Width = 400,
		Height = 100,
	};

	table.insert(ui, factionNameLabel);
	self.factionNameLabel = factionNameLabel;

	vertOffset.Y = vertOffset.Y - 22;

	local headerLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Preset = nil,
		Pos = document.scroll - Vector(0, document.resolution.Y / 2 - 8),
		Text = "START NEW GAME",
		Centered = true,
		Width = document.resolution.X,
		Height = 16,
	};

	table.insert(ui, headerLabel);
	self.headerLabel = headerLabel;

	vertOffset.X = document.resolution.X / 2 - 70 - 20;

	local backButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Pos = document.center + vertOffset,
		Text = "Back",
		Width = activity.drawing.getStringPixelWidth("Back", nil, false) + 6,
		Height = 14,
		Visible = true,
		OnClick = backButtonOnClick,
	};

	table.insert(ui, backButton);
	self.backButton = backButton;

	vertOffset.Y = vertOffset.Y - 40 + document.resolution.Y / 2;

	document.scrollingScreen = { X = false, Y = true };
	document.bound.Corner = document.center + Vector(0, vertOffset.Y);
	document.bound.Height = 40 + rows * participantsTileHeight + 20 - document.resolution.Y / 2 - vertOffset.Y;
	document.bound.Width = 0;

	return ui;
end
-----------------------------------------------------------------------
-- When a click occurs anywhere without catching in an element
-----------------------------------------------------------------------
function NewGameForm:Click()
	--print("Default form click handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function NewGameForm:Update(document, activity)
	local hoverIndex = document.hoverOverIndex;

	self.factionDescriptionLabel.Text = "";
	self.factionNameLabel.Text = "";

	-- Update positions to track screen scroll
	self.headerLabel.Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8);
	self.backButton.Pos = document.scroll + Vector(document.resolution.X / 2 - 40 - self.backButton.Width / 2 - 1, -document.resolution.Y / 2 + 8);
	self.factionInfoBackdrop.Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8 + 40);
	self.factionNameLabel.Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8 + 16);
	self.factionDescriptionLabel.Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8 + 30);
	self.phaseLabel.Pos = document.scroll + Vector(0, -document.resolution.Y / 2 + 8 + self.factionInfoBackdrop.Height);

	if hoverIndex ~= 0 then
		local button = document.ui[hoverIndex];

		if not button or button.Type ~= activity.drawing.elementTypes.BUTTON then
			return;
		end

		local meta = button.Metadata;

		if not meta or not meta.description or not meta.factionName then
			return;
		end

		self.factionDescriptionLabel.Text = meta.description;
		self.factionNameLabel.Text = string.upper(meta.factionName);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function NewGameForm:Draw()
	--print("Default form draw handling.");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function NewGameForm:Close()
	for _, set in pairs{MovableMan.Actors, MovableMan.AddedActors} do
		for actor in set do
			actor.ToDelete = true;
		end
	end
	for _, set in pairs{MovableMan.Particles, MovableMan.AddedParticles} do
		for particle in set do
			particle.ToDelete = true;
		end
	end
	for _, set in pairs{MovableMan.Items, MovableMan.AddedItems} do
		for item in set do
			item.ToDelete = true;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return NewGameForm;