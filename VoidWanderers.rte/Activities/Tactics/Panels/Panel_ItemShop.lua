local ItemShopPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ItemShopPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ItemShopPanel:Create()
	local activity = self.activity;
	local x, y;

	x = tonumber(activity.SceneConfig["ItemShopControlPanelX"]);
	y = tonumber(activity.SceneConfig["ItemShopControlPanelY"]);

	if x ~= nil and y ~= nil then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end

	if self.pos ~= nil then

		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Item Shop Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		if not panelActor then
			panelActor = CreateActor("Item Shop Control Panel");
			panelActor.Pos = self.pos;
			panelActor.Team = activity.constants.PlayerTeam;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	-- Init variables
	self.itemsPerPage = 10;
	self.modes = {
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
		BOMB = 9,
	};

	local texts = {};
	texts[self.modes.EVERYTHING] = "All items";
	texts[self.modes.PISTOL] = "Secondary";
	texts[self.modes.RIFLE] = "Primary";
	texts[self.modes.SHOTGUN] = "Shotguns";
	texts[self.modes.SNIPER] = "Sniper rifles";
	texts[self.modes.HEAVY] = "Heavy weapons";
	texts[self.modes.SHIELD] = "Shields";
	texts[self.modes.DIGGER] = "Tools - Diggers";
	texts[self.modes.GRENADE] = "Explosives";
	texts[self.modes.TOOL] = "Tools";
	texts[self.modes.BOMB] = "Bombs";
	self.modeTexts = texts;

	self.messageTime = -1;
	self.messagePeriod = 3;
	self.messageText = "";

	self.mode = self.modes.EVERYTHING;
	self.selectedItem = 1;

	self.tradeStar = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.TRADESTAR);
	self.blackMarket = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.BLACKMARKET);

	if self.tradeStar then
		self.items, self.filters = activity.storage.getItemShopArray(activity, true);
	end

	if self.blackMarket then
		self.items, self.filters = activity.storage.getItemBlackMarketArray(activity, true);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ItemShopPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Item Shop Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ItemShopPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local showIdle = true;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local act = activity:GetControlledActor(player);

		if act and MovableMan:IsActor(act) and act.PresetName == "Item Shop Control Panel" then
			showIdle = false;
			local pos = act.Pos;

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
				mode = mode - 1;
				itemSelected = 1;
			end

			if cont:IsState(Controller.PRESS_RIGHT) then
				mode = mode + 1;
				itemSelected = 1;
			end

			if mode > self.modes.BOMB then
				mode = self.modes.EVERYTHING;
			end

			if mode < self.modes.EVERYTHING then
				mode = self.modes.BOMB;
			end

			self.mode = mode;

			if up then
				itemSelected = itemSelected - 1;
			end

			if down then
				itemSelected = itemSelected + 1;
			end

			if itemSelected < 1 then
				itemSelected = #self.filters[mode];
			end

			if itemSelected > #self.filters[mode] then
				itemSelected = 1;
			end

			local menuPalette = activity.drawing.menuNormalIdle;
				
			local highBarLeftText = "";
			local highBarCenterText = self.modeTexts[mode];
			local highBarRightText = "";
			local highBarPalette = activity.drawing.menuNormalIdle;

			local lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Buy";
			local lowBarPalette = activity.drawing.menuNormalIdle;
				
			local linesPerPage = 12;
			local topOfPage = -68;

			activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 70, menuPalette);

			if self.tradeStar then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_ItemShop_Description.png";
				PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(91, 0), path, 0, false, false);
			elseif self.blackMarket then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_ItemBlackMarket_Description.png";
				PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(91, 0), path, 0, false, false);
			end

			local index = self.filters[mode][itemSelected];
			local item = self.items[index];
			local isBomb = item and item.Type == activity.constants.WeaponTypes.BOMB;
			local category, usage, capacity;

			if isBomb or mode == self.modes.BOMB then
				category = "Bombs storage: ";
				usage = activity.storage.countUsedBombsInArray(activity.Bombs);
				capacity = tonumber(activity.GS["PlayerVesselBombStorage"]);
			else
				category = "Items storage: ";
				usage = activity.storage.countUsedStorageInArray(activity.StorageItems);
				capacity = tonumber(activity.GS["PlayerVesselStorageCapacity"]);
			end

			if activity.firePressState[player] == activity.pressStates.FRESH then
				local index = self.filters[mode][itemSelected];
				local item = self.items[index];

				if item then
					if item.Price <= activity.economy.getPlayerGold(activity, 0) then
						if usage < capacity then
							if item.Type == activity.constants.WeaponTypes.BOMB then
								activity.storage.putBombToStorageArray(activity.Bombs, item.Preset, item.Class, item.Module);
								activity.storage.setBombsArray(activity, activity.Bombs);
							else
								activity.storage.putItemToStorageArray(activity.StorageItems, item.Preset, item.Class, item.Module);
								activity.storage.setStorageArray(activity, activity.StorageItems);
								activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);
							end

							activity.economy.changePlayerGold(activity, -item.Price);
						else
							self.messageTime = tonumber(activity.GS["Time"]);
							self.messageText = "No space within item storage.";
						end
					else
						self.messageTime = tonumber(activity.GS["Time"]);
						self.messageText = "Insufficient funds for purchase.";
					end
				else
					self.messageTime = tonumber(activity.GS["Time"]);
					self.messageText = "No items for purchase.";
				end
			end

			local lineOffset = topOfPage;

			-- Print capacity
			activity.drawing.drawString(category, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0);
			activity.drawing.drawString(usage .. " / " .. capacity, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
			lineOffset = lineOffset + 22;
			
			local itemsPerPage = self.itemsPerPage;
			local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

			-- Draw items list
			for i = listStart, listStart + itemsPerPage - 1 do
				local item = self.items[self.filters[mode][i]];
				
				if item then
					local prefix = i == itemSelected and "> " or "";
					activity.drawing.drawString(prefix .. item.Preset, pos + Vector(-138, lineOffset), 90, 11, nil, nil, 0);
					activity.drawing.drawString("\198 " .. activity.formatting.formatLargeQuantity(item.Price) .. " oz", pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
				end
			end

			if item then
				local preset = PresetMan:GetPreset(item.Class or "HDFirearm", item.Preset, item.Module);
				
				if not preset then
					preset = PresetMan:GetPreset("Attachable", "Skeleton Head", "Uzira.rte");
				end

				local displayPreset = ToMOSprite(preset);
				local sellCoeff = blackMarket and math.sqrt(activity.constants.SellPriceCoeff) or activity.constants.SellPriceCoeff;
				local description, manufacturer, price;
				local f, i = activity.factions.findItemInFactions(activity, item.Preset, item.Class or "HDFirearm");

				if f and i then
					description = activity.registry.ItmDescriptions[f][i];
					manufacturer = activity.registry.FactionNames[f];
					price = math.floor(activity.registry.ItmPrices[f][i] * sellCoeff);
				else
					description = displayPreset.Description;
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
							local text = "Market Value: " .. price .. " oz";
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
		end
	end

	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_ItemShop.png";
		PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(player, pos, path, 0, false, false) });
	end

	if panelActor then
		panelActor.Health = 100
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return ItemShopPanel;
