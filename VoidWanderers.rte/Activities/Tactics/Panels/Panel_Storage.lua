local StoragePanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function StoragePanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function StoragePanel:Create()
	local activity = self.activity;
	local x, y;
	x = tonumber(activity.SceneConfig["StorageControlPanelX"]);
	y = tonumber(activity.SceneConfig["StorageControlPanelY"]);

	if x and y then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end

	local left, top, right, bottom;
	left = tonumber(activity.SceneConfig["StorageInputLeft"]);
	top = tonumber(activity.SceneConfig["StorageInputTop"])
	right = tonumber(activity.SceneConfig["StorageInputRight"]);
	bottom = tonumber(activity.SceneConfig["StorageInputBottom"]);

	if left and top and right and bottom then
		self.inputBox = Box(left, top, right, bottom);
	else
		self.inputBox = nil;
	end

	if self.pos ~= nil then

		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Storage Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		--A panel saved before storage was kept in its inventory is empty, and the stored items are only in the backup.
		if panelActor and panelActor:IsInventoryEmpty() then
			activity.storage.restoreItemStoreBackup(activity, panelActor);
		end

		if not panelActor then
			panelActor = activity:takeFromOffScene(function(object)
				return object.PresetName == "Storage Control Panel";
			end) or activity.storage.makeStore(activity, "Storage Control Panel", activity.storage.restoreItemStoreBackup);

			panelActor.Pos = self.pos;
			panelActor.Team = activity.constants.PlayerTeam;
			MovableMan:AddMO(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	--[[Crate debug
	local crt = CreateMOSRotating("Case", activity.ModuleName)
	if crt then
		crt.Pos = self.pos
		MovableMan:AddParticle(crt)
	end

	local crt = CreateMOSRotating("Crate", activity.ModuleName)
	if crt then
		crt.Pos = self.pos + Vector(30,0)
		MovableMan:AddParticle(crt)
	end
	--]]

	-- Init variables
	self.itemsPerPage = 10
	self.inputRange = 150
	self.inputDelay = 3
	self.modes = {
		SELL = -3,
		UNKNOWN = -2,
		EVERYTHING = -1,
		PISTOL = 0,
		RIFLE = 1,
		SHOTGUN = 2,
		SNIPER = 3,
		HEAVY = 4,
		SHIELD = 5,
		DIGGER = 6,
		GRENADE = 7,
		TOOL = 8,
	}
	self.modeTexts = {}

	self.modeTexts[self.modes.SELL] = "SELL ITEMS"
	self.modeTexts[self.modes.UNKNOWN] = "Unknown items"
	self.modeTexts[self.modes.EVERYTHING] = "All items"
	self.modeTexts[self.modes.PISTOL] = "Secondary"
	self.modeTexts[self.modes.RIFLE] = "Primary"
	self.modeTexts[self.modes.SHOTGUN] = "Shotguns"
	self.modeTexts[self.modes.SNIPER] = "Sniper rifles"
	self.modeTexts[self.modes.HEAVY] = "Heavy weapons"
	self.modeTexts[self.modes.SHIELD] = "Shields"
	self.modeTexts[self.modes.DIGGER] = "Tools - Diggers"
	self.modeTexts[self.modes.GRENADE] = "Explosives"
	self.modeTexts[self.modes.TOOL] = "Tools"
	
	self.messageTime = -1;
	self.messagePeriod = 3;
	self.messageText = "";

	self.mode = self.modes.EVERYTHING;
	self.selectedItem = 1;

	activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true)
	activity.Bombs = activity.storage.getBombsArray(activity)
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function StoragePanel:Destroy()
	local panelActors = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Storage Control Panel" then
			table.insert(panelActors, actor);
		end
	end end

	for _, panelActor in ipairs(panelActors) do
		self.activity:holdOffScene(MovableMan:RemoveActor(panelActor));
	end

	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function StoragePanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local showIdle = true;

	if panelActor then
		local pos = self.pos;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local act = activity:GetControlledActor(player);

			if act and act.PresetName == "Storage Control Panel" then
				showIdle = false;

				local cont = activity:GetPlayerController(player);
				local up = false;
				local down = false;

				if cont:IsState(Controller.PRESS_UP) then
					activity.HoldTimer[player + 1]:Reset();
					up = true;
				end

				if cont:IsState(Controller.PRESS_DOWN) then
					activity.HoldTimer[player + 1]:Reset();
					down = true;
				end

				if activity.HoldTimer[player + 1]:IsPastSimMS(activity.constants.KeyRepeatDelay) then
					activity.HoldTimer[player + 1]:Reset();

					if cont:IsState(Controller.HOLD_UP) then
						up = true;
					end

					if cont:IsState(Controller.HOLD_DOWN) then
						down = true;
					end
				end

				local itemSelected = self.selectedItem;
				local mode = self.mode;

				if cont:IsState(Controller.PRESS_LEFT) then
					mode = mode - 1
					itemSelected = 1

					if mode == self.modes.SELL - 1 then
						mode = self.modes.TOOL
					end
				end

				if cont:IsState(Controller.PRESS_RIGHT) then
					mode = mode + 1
					itemSelected = 1

					if mode == self.modes.TOOL + 1 then
						mode = self.modes.SELL
					end
				end

				if up then
					if #activity.StorageFilters[mode] > 0 then
						itemSelected = itemSelected - 1;

						if itemSelected < 1 then
							itemSelected = #activity.StorageFilters[mode];
						end
					end
				end

				if down then
					if #activity.StorageFilters[mode] > 0 then
						itemSelected = itemSelected + 1

						if itemSelected > #activity.StorageFilters[mode] then
							itemSelected = 1
						end
					end
				end

				local menuPalette = activity.drawing.menuNormalIdle;
				
				local highBarLeftText = "";
				local highBarCenterText = "";
				local highBarRightText = "";
				local highBarPalette = activity.drawing.menuNormalIdle;

				local lowBarCenterText = "";
				local lowBarPalette = activity.drawing.menuNormalIdle;
				
				local linesPerPage = 12;
				local topOfPage = -68;
				
				lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Dispense";

				-- Sell mode UI shift
				local discarding = mode == self.modes.SELL;
				local blackMarket = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.BLACKMARKET);
				local tradeStar = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.TRADESTAR);
				local selling = tradeStar or blackMarket;
				if discarding then
					menuPalette = activity.drawing.menuDeniedIdle;
					highBarPalette = activity.drawing.menuDeniedIdle;
					lowBarPalette = activity.drawing.menuDeniedIdle;

					if selling then
						lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Sell";
						highBarLeftText = "SELL ITEMS";
						highBarRightText = activity.economy.getPlayerGold(activity, 0) .. " oz";
					else
						lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Dump";
						highBarLeftText = "DUMP ITEMS";
					end
				else
					highBarLeftText = self.modeTexts[mode];
				end

				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X + 0, pos.Y + 70, menuPalette);
				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X + 1, pos.Y - 70, pos.X + 180, pos.Y + 70, menuPalette);

				-- Because StorageFilters may change outside of this panel by other players always check for out-of-bounds
				if itemSelected > #activity.StorageFilters[mode] and #activity.StorageFilters[mode] > 0 then
					itemSelected = #activity.StorageFilters[mode]
				end

				-- Dispense/sell/dump items
				if activity.firePressState[player] == activity.pressStates.FRESH then
					local index = activity.StorageFilters[mode][itemSelected];
					local item = activity.StorageItems[index];

					if item then
						if not discarding then
							local foundActor = nil;

							for actor in MovableMan.Actors do
								local closeEnough = SceneMan:ShortestDistance(actor.Pos, self.inputBox.Center, true).Magnitude < self.inputRange;

								if closeEnough and actor.ClassName == "AHuman" then
									foundActor = actor;
									break;
								end
							end

							local object = activity.storage.takeItem(activity, item.Preset, item.Module);

							if object then
								if foundActor then
									foundActor:AddInventoryItem(object);
									foundActor:FlashWhite(100);
								else
									object.Pos = self.inputBox.Center;
									object.Vel = Vector();
									object.AngularVel = 0;
									MovableMan:AddMO(object);
								end
							end
						else
							if selling then
								local sellCoeff = blackMarket and math.sqrt(activity.constants.SellPriceCoeff) or activity.constants.SellPriceCoeff;
								local price;
								local f, i = activity.factions.findItemInFactions(activity, item.Preset, item.Class or "HDFirearm");

								if f and i then
									price = math.floor(activity.registry.ItmPrices[f][i] * sellCoeff);
								else
									price = math.floor(activity.constants.UnknownItemPrice * sellCoeff);
								end
								
								activity.economy.changePlayerGold(activity, price);
							end

							activity.storage.discardItem(activity, item.Preset, item.Module);
						end

						item.Count = item.Count - 1;

						if item.Count == 0 then
							activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);
						end
					else
						self.messageText = "No item to dispense.";
						self.messageTime = tonumber(activity.GS["Time"]);
					end
				end
				
				local lineOffset = topOfPage;

				local text = "Capacity: " .. activity.storage.countUsedStorageInArray(activity.StorageItems) .. "/" .. activity.GS["PlayerVesselStorageCapacity"];
				activity.drawing.drawString(text, pos + Vector(-138, topOfPage), 135, 11)
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.itemsPerPage
				local listStart = itemSelected - (itemSelected - 1) % itemsPerPage

				for i = listStart, listStart + itemsPerPage - 1 do
					if i <= #activity.StorageFilters[mode] then
						local index = activity.StorageFilters[mode][i]
						local loc = i - listStart
						local preset = activity.StorageItems[index].Preset;
						local count = tostring(activity.StorageItems[index].Count);
						local prefix = i == itemSelected and "> " or "";

						activity.drawing.drawString(count, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2)
						activity.drawing.drawString(prefix .. preset, pos + Vector(-138, lineOffset), 120, 11)
						lineOffset = lineOffset + 11;
					end
				end

				-- Get selected item info
				local index = activity.StorageFilters[mode][itemSelected];
				local item = activity.StorageItems[index];

				if item then
					-- Get item description
					local displayPreset = ToMOSprite(PresetMan:GetPreset(item.Class or "HDFirearm", item.Preset, item.Module));
					local sellCoeff = blackMarket and math.sqrt(activity.constants.SellPriceCoeff) or activity.constants.SellPriceCoeff;
					local description, manufacturer, price;
					local f, i = activity.factions.findItemInFactions(activity, item.Preset, item.Class or "HDFirearm");

					if f and i then
						description = activity.registry.ItmDescriptions[f][i];
						manufacturer = activity.registry.FactionNames[f];
						price = math.floor(activity.registry.ItmPrices[f][i] * sellCoeff);
					else
						description = displayPreset and displayPreset.Description ~= "" and displayPreset.Description or nil;
						manufacturer = "Unknown";
						price = math.floor(activity.constants.UnknownItemPrice * sellCoeff);
					end

					local lineOffset = topOfPage;

					if displayPreset then
						lineOffset = lineOffset + 22;
						local drawPos = pos + Vector(90, lineOffset);
						local palette = discarding and activity.drawing.menuDeniedMouseOver or activity.drawing.menuSelectIdle;
						activity.drawing.drawMenuBox(Activity.PLAYER_NONE, drawPos.X - 87, drawPos.Y - 22, drawPos.X + 88, drawPos.Y + 23, palette);
						PrimitiveMan:DrawBitmapPrimitive(drawPos, displayPreset, 0, 0);

						if manufacturer ~= nil then
							local text = "Manufacturer: " .. manufacturer;
							activity.drawing.drawString(text, pos + Vector(6, topOfPage + 1), 175, 11, true, nil);
						end

						lineOffset = lineOffset + 22;
					end

					if discarding then
						if selling then
							if price ~= nil then
								local text = "Market Value: \213 " .. price .. " oz";
								activity.drawing.drawString(text, pos + Vector(92, lineOffset + 3), 175, 11, true, nil, 1);
								lineOffset = lineOffset + 11;
							end
						end
					end

					-- Print description
					local text = description or "--Description Unavailable--";
					text = activity.drawing.splitStringToFitWidth(text, 165, false)
					activity.drawing.drawString(text, pos + Vector(92, (lineOffset - topOfPage) / 2), 175, 88, nil, nil, 1, 1);
				end

				if self.messageText then
					if tonumber(activity.GS["Time"]) <= self.messageTime + self.messagePeriod then
						lowBarPalette = activity.drawing.menuDeniedIdle;
						lowBarCenterText = self.messageText;
					end
				end

				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 77 - 7, pos.X + 180, pos.Y - 77 + 6, highBarPalette);
				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 78 - 7, pos.X + 180, pos.Y + 78 + 6, lowBarPalette);

				activity.drawing.drawString(highBarLeftText, pos + Vector(-138, -77), 316, 11, nil, nil, 0, 1);
				activity.drawing.drawString(highBarCenterText, pos + Vector(20, -77), 316, 11, nil, nil, 1, 1);
				activity.drawing.drawString(highBarRightText, pos + Vector(178, -77), 316, 11, nil, nil, 2, 1);

				activity.drawing.drawString(lowBarCenterText, pos + Vector(20, 78), 316, 11, nil, nil, 1, 1);

				self.selectedItem = itemSelected;
				self.mode = mode;
			end
		end
	end
	
	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Storage.png";
		PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(player, pos, path, 0, false, false) });

		local text = "Capacity: " .. activity.storage.countUsedStorageInArray(activity.StorageItems) .. " / " .. activity.GS["PlayerVesselStorageCapacity"];
		activity.drawing.drawString(text, pos + Vector(0, -40), 100, 11, nil, nil, 1);
	end

	-- Process weapons input
	if self.inputBox ~= nil and panelActor ~= nil then
		--PrimitiveMan:DrawBoxPrimitive(Activity.PLAYER_NONE, self.inputBox.Corner, self.inputBox.Corner + (self.inputBox.Center - self.inputBox.Corner) * 2, 5)
		local count = activity.storage.countUsedStorageInArray(activity.StorageItems);

		if count < tonumber(activity.GS["PlayerVesselStorageCapacity"]) then
			local foundItem = nil;

			for item in MovableMan.Items do
				if IsHeldDevice(item) and self.inputBox:IsWithinBox(item.Pos) and activity.vesselData["ship"]:IsInside(item.Pos) then
					item = ToHeldDevice(item);

					if IsHDFirearm(item) then
						item = ToHDFirearm(item);
					elseif IsTDExplosive(item) then
						item = ToTDExplosive(item);
					end

					local activated = item:IsActivated();

					if not item.UnPickupable and not activated then
						foundItem = item;
					end
				end
			end

			if foundItem then
				if not self.lastDetectedItemTime then
					self.lastDetectedItemTime = tonumber(activity.GS["Time"]);
				end
				
				local timeLeft = (self.lastDetectedItemTime + self.inputDelay - tonumber(activity.GS["Time"]));

				if showIdle then
					local text = "Store in " .. timeLeft;
					activity:AddObjectivePoint(text, foundItem.Pos + Vector(0, -40), activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
				end
				
				if timeLeft <= 0 then
					activity.storage.storeSceneItem(activity, foundItem);
					activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);
					self.lastDetectedItemTime = nil;
				end
			else
				self.lastDetectedItemTime = nil;
			end
		end
	end

	if panelActor then
		panelActor.Health = 100;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return StoragePanel;
