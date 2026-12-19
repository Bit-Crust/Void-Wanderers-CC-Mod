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
	activity.GS["Hardcore"] = form.isHardcore and activity.saveSlots.unusedHardcoreId(activity) or nil;
	activity.sceneToLaunch = activity.GS["Scene"];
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
		slot.Metadata.actor = form:spawnDisplayActor(activity, faction, slot, form.participantActorOffset);

		form.selectedParticipants[relevantIndex] = factionIndex;
		form.factionButtons[factionIndex].Palettes = activity.drawing.menuDangerPalette;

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

function NewGameForm:Load(document, activity)
	local ui = {};

	self.addSoundContainer = CreateSoundContainer("Confirm", "Base.rte");
	self.removeSoundContainer = CreateSoundContainer("Error", "Base.rte");

	self.isHardcore = false;
	self.displayActors = {};
	self.playableFactions = {};
	self.factionsStatic = {};

	for _, faction in ipairs(activity.registry.factionIds) do
		if activity.registry.factions[faction].staticInvolvement then
			table.insert(self.factionsStatic, faction);
		elseif activity.registry.factions[faction].playable then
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

	self.factionTileHeight = 70;
	local factionTileWidth = 60;
	local participantLabelHeight = 14;
	local participantSlotHeight = self.factionTileHeight + participantLabelHeight;
	self.participantActorOffset = Vector(0, participantLabelHeight / 2);

	for i, faction in ipairs(self.playableFactions) do
		local record = activity.registry.factions[faction];

		local factionButton = {
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "",
			Backdrop = false,
			Palettes = activity.drawing.menuNormalPalette,
			Hint = string.upper(record.name) .. "\n" .. record.description,
			OnClick = factionButtonOnClick,
			Metadata = {
				index = i,
				factionId = faction,
			},
		};

		table.insert(self.factionButtons, factionButton);
		self:spawnDisplayActor(activity, faction, factionButton, Vector());

		table.insert(self.participantSlots, {
			Type = activity.drawing.elementTypes.LABEL,
			Metadata = {
				actor = nil,
			},
		});
	end

	local factionsEnd = activity.mode.addGrid(activity, ui, self.factionButtons, 0, factionTileWidth, factionTileWidth, self.factionTileHeight);
	activity.mode.addGrid(activity, ui, self.participantSlots, factionsEnd + 10, factionTileWidth, factionTileWidth, participantSlotHeight);

	for i, slot in ipairs(self.participantSlots) do
		table.insert(ui, {
			Type = activity.drawing.elementTypes.LABEL,
			RelPos = slot.RelPos - Vector(0, self.factionTileHeight / 2),
			Text = i == 1 and "PLAYER" or ("FACTION " .. i),
			Centered = true,
			Width = factionTileWidth,
			Height = participantLabelHeight,
			Backdrop = true,
			Palettes = i == 1 and activity.drawing.menuHighlightPalette or activity.drawing.menuNormalPalette,
			State = i == 1 and activity.drawing.elementStates.IDLE or activity.drawing.elementStates.MOUSE_OVER,
		});
	end

	self.phaseLabel = {
		Type = activity.drawing.elementTypes.LABEL,
		Text = "SELECT PLAYER FACTION",
		Centered = true,
	};

	self.okButton = {
		Type = activity.drawing.elementTypes.BUTTON,
		Text = "OK",
		Visible = false,
		OnClick = okButtonOnClick,
	};

	activity.mode.addBar(activity, ui, {
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "Back",
			OnClick = backButtonOnClick,
		},
		self.phaseLabel,
		self.okButton,
		{
			Type = activity.drawing.elementTypes.BUTTON,
			Text = "Hardcore: OFF",
			Hint = "HARDCORE\nThe game is kept in one save only, which is saved over each time. If all players' brains die, it is deleted for good.",
			OnClick = hardcoreButtonOnClick,
		},
	});

	return ui;
end

function NewGameForm:Click()
end

function NewGameForm:Update()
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