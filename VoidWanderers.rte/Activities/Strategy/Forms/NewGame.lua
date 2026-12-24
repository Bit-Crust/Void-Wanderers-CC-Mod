local NewGameForm = {};

--Display actors stand in their element, wherever it is scrolled to, and are added to the scene when first drawn there.
function NewGameForm:spawnDisplayActor(activity, faction, element, offset)
	local actor = activity.spawning.spawnRandomInfantry(activity, Activity.NOTEAM, nil, faction, Actor.AIMODE_SENTRY);

	if actor then
		local function recursiveDisableScriptsAndEmissions(mosRotating)
			for attachable in mosRotating.Attachables do
				recursiveDisableScriptsAndEmissions(attachable);
			end

			if IsAEmitter(mosRotating) then
				ToAEmitter(mosRotating):EnableEmission(false);
			end

			mosRotating:EnableOrDisableAllScripts(false);
		end

		recursiveDisableScriptsAndEmissions(actor);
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
		table.insert(self.displayActors, { id = actor.UniqueID, element = element, offset = offset, actorToAdd = actor });

		if actor.Height > self.factionTileHeight then
			actor.Scale = self.factionTileHeight / actor.Height;
		end
	end

	return actor;
end

local function startButtonOnClick(element, form, activity)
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

	activity:startCampaign(cpu, form.difficultySlider.Value, form.playerSkillSlider.Value, form.cpuSkillSlider.Value);
	activity.fogOfWarEnabled = form.fogOfWarEnabled;
	activity.hardcoreId = form.isHardcore and activity.saveSlots.unusedHardcoreId(activity) or nil;
	activity.sceneToLaunch = activity.playerVessel:sceneName(activity);
	activity.modeToLaunch = "Tactics";
end

local function backButtonOnClick(element, form, activity)
	activity.formToLoad = "Start.lua";
end

local function hardcoreButtonOnClick(element, form, activity)
	form.isHardcore = not form.isHardcore;
	element.Text = form.isHardcore and "Hardcore: ON" or "Hardcore: OFF";
	element.Palettes = form.isHardcore and activity.drawing.menuHighlightPalette or activity.drawing.menuNormalPalette;

	local soundContainer = form.isHardcore and form.addSoundContainer or form.removeSoundContainer;
	soundContainer:Play();
end

local function fogOfWarButtonOnClick(element, form, activity)
	form.fogOfWarEnabled = not form.fogOfWarEnabled;
	element.Text = form.fogOfWarEnabled and "Fog of war: ON" or "Fog of war: OFF";
	element.Palettes = form.fogOfWarEnabled and activity.drawing.menuHighlightPalette or activity.drawing.menuNormalPalette;

	local soundContainer = form.fogOfWarEnabled and form.addSoundContainer or form.removeSoundContainer;
	soundContainer:Play();
end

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
		slot.Metadata.actor = form:spawnDisplayActor(activity, faction, slot, Vector());

		form.selectedParticipants[relevantIndex] = factionIndex;
		form.factionButtons[factionIndex].Palettes = relevantIndex == 1 and activity.drawing.menuPlatePlayerPalette or activity.drawing.menuPlateTakenPalette;

		form.addSoundContainer:Play();
	else
		local slotMeta = form.participantSlots[relevantIndex].Metadata;
		local actor = slotMeta.actor;

		if actor ~= nil then
			actor.ToDelete = true;

			slotMeta.actor = nil;
		end
		
		form.selectedParticipants[relevantIndex] = 0;
		form.factionButtons[factionIndex].Palettes = activity.drawing.menuPlatePalette;

		form.removeSoundContainer:Play();
	end

	form:placeSlots(activity);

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
		form.phaseLabel.Text = "START NEW GAME\nALL FACTIONS SELECTED, REARRANGE OR START";
	elseif playerSelected then
		form.phaseLabel.Text = "START NEW GAME\nSELECT CPU " .. (firstHole - 1) .. " FACTION";
	else
		form.phaseLabel.Text = "START NEW GAME\nSELECT PLAYER FACTION";
	end

	form.startButton.Visible = validParticipants >= 5 and playerSelected;
end

function NewGameForm:Load(document, activity)
	local ui = {};

	self.addSoundContainer = CreateSoundContainer("Confirm", "Base.rte");
	self.removeSoundContainer = CreateSoundContainer("Error", "Base.rte");

	self.isHardcore = false;
	self.fogOfWarEnabled = activity:GetFogOfWarEnabled();
	self.displayActors = {};
	self.playableFactions = {};
	self.factionsStatic = {};

	for _, faction in ipairs(activity.registry.presets.Faction) do
		if faction.StaticInvolvement then
			table.insert(self.factionsStatic, faction.id);
		elseif faction.Playable then
			table.insert(self.playableFactions, faction.id);
		end
	end

	self.playableFactionCount = #self.playableFactions;
	self.selectedParticipants = {};

	for i = 1, self.playableFactionCount do
		self.selectedParticipants[i] = 0;
	end
	
	self.factionButtons = {};
	self.participantSlots = {};
	self.participantCaptions = {};

	self.factionTileWidth = 60;
	self.factionTileHeight = 70;
	self.captionHeight = 14;
	self.slotHeight = self.factionTileHeight + self.captionHeight;
	self.minimumSlotCount = 9;

	local blockWidth = self.factionTileWidth * 10;
	local descriptionWidth = math.min(document.resolution.X - 20, blockWidth);
	local descriptionLineCount = 1;

	for i, faction in ipairs(self.playableFactions) do
		local preset = activity.registry.presets.Faction[faction];
		local description = activity.drawing.splitStringToFitWidth(preset.Description, descriptionWidth);
		local _, breaks = description:gsub("\n", "");
		descriptionLineCount = math.max(descriptionLineCount, breaks + 1);

		local factionButton = {
			Type = activity.drawing.elementTypes.BUTTON,
			Palettes = activity.drawing.menuPlatePalette,
			OnClick = factionButtonOnClick,
			Metadata = {
				index = i,
				factionId = faction,
				name = string.upper(preset.FriendlyName),
				description = description,
			},
		};

		table.insert(self.factionButtons, factionButton);
		self:spawnDisplayActor(activity, faction, factionButton, Vector());

		table.insert(self.participantSlots, {
			Type = activity.drawing.elementTypes.LABEL,
			Backdrop = true,
			Palettes = activity.drawing.menuPlatePalette,
			Metadata = {
				actor = nil,
			},
		});

		table.insert(self.participantCaptions, {
			Type = activity.drawing.elementTypes.LABEL,
			Text = i == 1 and "PLAYER" or ("FACTION " .. (i - 1)),
			Centered = true,
		});
	end

	self.phaseLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Text = "START NEW GAME\nSELECT PLAYER FACTION",
		Centered = true,
	};

	self.startButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Text = "Start",
		Visible = false,
		OnClick = startButtonOnClick,
	};

	activity.mode.addBar(activity, ui, {
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "Back",
			OnClick = backButtonOnClick,
		},
		self.phaseLabel,
		self.startButton,
	});

	local difficultyLevels = {
		{ maximum = Activity.CAKEDIFFICULTY, name = "Cake" },
		{ maximum = Activity.EASYDIFFICULTY, name = "Easy" },
		{ maximum = Activity.MEDIUMDIFFICULTY, name = "Medium" },
		{ maximum = Activity.HARDDIFFICULTY, name = "Hard" },
		{ maximum = Activity.NUTSDIFFICULTY, name = "Nuts" },
		{ maximum = Activity.MAXDIFFICULTY, name = "Nuts!" },
	};

	local skillLevels = {
		{ maximum = Activity.INFERIORSKILL - 1, name = "Inferior" },
		{ maximum = Activity.AVERAGESKILL - 1, name = "Average" },
		{ maximum = Activity.GOODSKILL - 1, name = "Good" },
		{ maximum = Activity.UNFAIRSKILL, name = "Unfair" },
	};

	self.difficultySlider = {
		Type = activity.drawing.elementTypes.SLIDER,
		Text = "DIFFICULTY",
		Value = activity.Difficulty,
		Minimum = Activity.MINDIFFICULTY,
		Maximum = Activity.MAXDIFFICULTY,
		Levels = difficultyLevels,
	};

	self.playerSkillSlider = {
		Type = activity.drawing.elementTypes.SLIDER,
		Text = "PLAYER AI SKILL",
		Value = activity:GetTeamAISkill(Activity.TEAM_1),
		Minimum = Activity.MINSKILL,
		Maximum = Activity.UNFAIRSKILL,
		Levels = skillLevels,
	};

	self.cpuSkillSlider = {
		Type = activity.drawing.elementTypes.SLIDER,
		Text = "ENEMY AI SKILL",
		Value = activity:GetTeamAISkill(Activity.TEAM_2),
		Minimum = Activity.MINSKILL,
		Maximum = Activity.UNFAIRSKILL,
		Levels = skillLevels,
	};

	self.fogOfWarButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Text = self.fogOfWarEnabled and "Fog of war: ON" or "Fog of war: OFF",
		Palettes = self.fogOfWarEnabled and activity.drawing.menuHighlightPalette or activity.drawing.menuNormalPalette,
		OnClick = fogOfWarButtonOnClick,
	};

	local hardcoreButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Text = "Hardcore: OFF",
		Hint = "HARDCORE\nThe game is kept in one save only, which is saved over each time. If all players' brains die, it is deleted for good.",
		OnClick = hardcoreButtonOnClick,
	};

	activity.mode.addBar(activity, ui, { self.difficultySlider, self.playerSkillSlider, self.cpuSkillSlider, self.fogOfWarButton, hardcoreButton }, true);

	local lineHeight = 11;
	local nameTop = document.headerHeight - document.resolution.Y / 2;
	local descriptionHeight = descriptionLineCount * lineHeight;
	local heightBesideDescription = document.resolution.Y - document.headerHeight - document.footerHeight - lineHeight - 8;
	local hasRoomForDescription = heightBesideDescription - descriptionHeight >= self.slotHeight;

	self.factionNameLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Pinned = true,
		RelPos = Vector(0, nameTop + lineHeight / 2),
		Text = "",
		Centered = true,
		Width = descriptionWidth,
		Height = lineHeight,
	};

	--Text that isn't centered is drawn from its position, rather than around it.
	self.factionDescriptionLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Pinned = true,
		RelPos = Vector(-descriptionWidth / 2, nameTop + lineHeight + 2),
		Text = "",
		Visible = hasRoomForDescription,
		Width = descriptionWidth,
		Height = descriptionHeight,
	};

	table.insert(ui, self.factionNameLabel);
	table.insert(ui, self.factionDescriptionLabel);
	document.headerHeight = document.headerHeight + lineHeight + (hasRoomForDescription and descriptionHeight or 0) + 8;

	--The factions are a block of ten columns, widened only where the screen is too short for it.
	local slotsMargin = 8;
	local availableHeight = document.resolution.Y - document.headerHeight - document.footerHeight - self.slotHeight - slotsMargin;
	local maxColumns = math.floor(document.resolution.X / self.factionTileWidth);
	self.columns = math.min(10, maxColumns);

	while self.columns < maxColumns and math.ceil(self.playableFactionCount / self.columns) * self.factionTileHeight > availableHeight do
		self.columns = self.columns + 1;
	end

	self.slotsTop = activity.mode.addGrid(activity, ui, self.factionButtons, 0, self.factionTileWidth, self.factionTileWidth, self.factionTileHeight, self.columns) + slotsMargin;

	for i, slot in ipairs(self.participantSlots) do
		table.insert(ui, slot);
		table.insert(ui, self.participantCaptions[i]);
	end

	self:placeSlots(activity);

	return ui;
end

--There is always a slot to fill next, for as long as there are factions to fill it with.
function NewGameForm:placeSlots(activity)
	local lastFilled = 0;

	for i, factionIndex in ipairs(self.selectedParticipants) do
		if factionIndex ~= 0 then
			lastFilled = i;
		end
	end

	local slotCount = math.min(math.max(self.minimumSlotCount, lastFilled + 1), self.playableFactionCount);
	local shownSlots = {};

	for i, slot in ipairs(self.participantSlots) do
		slot.Visible = i <= slotCount;
		self.participantCaptions[i].Visible = slot.Visible;
		slot.RelPos = Vector();

		if slot.Visible then
			table.insert(shownSlots, slot);
		end
	end

	activity.mode.placeGrid(activity, shownSlots, self.slotsTop, self.factionTileWidth, self.factionTileWidth, self.slotHeight, self.columns);

	for i, slot in ipairs(self.participantSlots) do
		local caption = self.participantCaptions[i];
		caption.RelPos = slot.RelPos - Vector(0, self.factionTileHeight / 2);
		caption.Width = self.factionTileWidth;
		caption.Height = self.captionHeight;

		slot.RelPos = slot.RelPos + Vector(0, self.captionHeight / 2);
		slot.Width = self.factionTileWidth;
		slot.Height = self.factionTileHeight;
	end
end

function NewGameForm:Click()
end

function NewGameForm:Update(document)
	local hoverOverIndex = document.hoverOverIndex;

	--Nothing is hovered over while a press is held.
	if not hoverOverIndex then
		return;
	end

	local hovered = document.ui[hoverOverIndex];
	local meta = hovered and hovered.Metadata;
	self.factionNameLabel.Text = meta and meta.name or "";
	self.factionDescriptionLabel.Text = meta and meta.description or "";
end

function NewGameForm:Draw(document)
	local sceneHeight = SceneMan.Scene.Height;

	for _, display in ipairs(self.displayActors) do
		local actor = display.actorToAdd or MovableMan:FindObjectByUniqueID(display.id);

		--The engine deletes whatever is 1000 pixels out of the scene, so what is scrolled that far waits nearer, still out of sight.
		if actor then
			local position = display.element.Pos + display.offset;
			actor.Pos = Vector(position.X, math.max(-500, math.min(position.Y, sceneHeight + 500)));
		end

		--Adding places an actor's parts around its position, and they aren't updated again before it is first drawn.
		if display.actorToAdd then
			MovableMan:AddActor(display.actorToAdd);
			display.actorToAdd = nil;
		end
	end
end

function NewGameForm:Close()
	--A new game's scene has purged these by now, and a kept reference would accept whatever object took their memory.
	for _, display in ipairs(self.displayActors) do
		local actor = MovableMan:FindObjectByUniqueID(display.id);

		if actor then
			actor.ToDelete = true;
		end
	end
end

return NewGameForm;