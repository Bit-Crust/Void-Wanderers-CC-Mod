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
			panelActor.Team = CF.PlayerTeam;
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

	self.tradeStar = CF.IsLocationHasAttribute(activity.GS["Location"], CF.LocationAttributeTypes.TRADESTAR);
	self.blackMarket = CF.IsLocationHasAttribute(activity.GS["Location"], CF.LocationAttributeTypes.BLACKMARKET);

	if self.tradeStar then
		self.items, self.filters = CF.GetItemShopArray(activity.GS, true);
	end

	if self.blackMarket then
		self.items, self.filters = CF.GetItemBlackMarketArray(activity.GS, true);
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

			local cont = act:GetController();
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

			if activity.HoldTimer[player + 1]:IsPastSimMS(CF.KeyRepeatDelay) then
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

			local menuPalette = CF.MenuNormalIdle;
				
			local highBarLeftText = "";
			local highBarCenterText = self.modeTexts[mode];
			local highBarRightText = "";
			local highBarPalette = CF.MenuNormalIdle;

			local lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Buy";
			local lowBarPalette = CF.MenuNormalIdle;
				
			local linesPerPage = 12;
			local topOfPage = -68;

			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 70, menuPalette);

			if self.tradeStar then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_ItemShop_Description.png";
				PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(91, 0), path, 0, false, false);
			elseif self.blackMarket then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_ItemBlackMarket_Description.png";
				PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(91, 0), path, 0, false, false);
			end

			local index = self.filters[mode][itemSelected];
			local item = self.items[index];
			local isBomb = item and item.Type == CF.WeaponTypes.BOMB;
			local category, usage, capacity;

			if isBomb or mode == self.modes.BOMB then
				category = "Bombs storage: ";
				usage = CF.CountUsedBombsInArray(activity.Bombs);
				capacity = tonumber(activity.GS["PlayerVesselBombStorage"]);
			else
				category = "Items storage: ";
				usage = CF.CountUsedStorageInArray(activity.StorageItems);
				capacity = tonumber(activity.GS["PlayerVesselStorageCapacity"]);
			end

			if activity.firePressState[player] == activity.pressStates.FRESH then
				local index = self.filters[mode][itemSelected];
				local item = self.items[index];

				if item then
					if item.Price <= CF.GetPlayerGold(activity.GS, 0) then
						if usage < capacity then
							if item.Type == CF.WeaponTypes.BOMB then
								CF.PutBombToStorageArray(activity.Bombs, item.Preset, item.Class, item.Module);
								CF.SetBombsArray(activity.GS, activity.Bombs);
							else
								CF.PutItemToStorageArray(activity.StorageItems, item.Preset, item.Class, item.Module);
								CF.SetStorageArray(activity.GS, activity.StorageItems);
								activity.StorageItems, activity.StorageFilters = CF.GetStorageArray(activity.GS, true);
							end

							CF.ChangePlayerGold(activity.GS, -item.Price);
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
			CF.DrawString(category, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0);
			CF.DrawString(usage .. " / " .. capacity, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
			lineOffset = lineOffset + 22;
			
			local itemsPerPage = self.itemsPerPage;
			local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

			-- Draw items list
			for i = listStart, listStart + itemsPerPage - 1 do
				local item = self.items[self.filters[mode][i]];
				
				if item then
					local prefix = i == itemSelected and "> " or "";
					CF.DrawString(prefix .. item.Preset, pos + Vector(-138, lineOffset), 90, 11, nil, nil, 0);
					CF.DrawString("\198 " .. CF.FormatLargeQuantity(item.Price) .. " oz", pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
				end
			end

			if item then
				local preset = PresetMan:GetPreset(item.Class or "HDFirearm", item.Preset, item.Module);
				
				if not preset then
					preset = PresetMan:GetPreset("Attachable", "Skeleton Head", "Uzira.rte");
				end

				local displayPreset = ToMOSprite(preset);
				local sellCoeff = blackMarket and math.sqrt(CF.SellPriceCoeff) or CF.SellPriceCoeff;
				local description, manufacturer, price;
				local f, i = CF.FindItemInFactions(item.Preset, item.Class or "HDFirearm");

				if f and i then
					description = CF.ItmDescriptions[f][i];
					manufacturer = CF.FactionNames[f];
					price = math.floor(CF.ItmPrices[f][i] * sellCoeff);
				else
					description = displayPreset.Description;
					manufacturer = "Unknown";
					price = math.floor(CF.UnknownItemPrice * sellCoeff);
				end

				local lineOffset = topOfPage;

				if displayPreset then
					lineOffset = lineOffset + 22;
					local drawPos = pos + Vector(90, lineOffset);
					local palette = discarding and CF.MenuDeniedMouseOver or CF.MenuSelectIdle;
					CF.DrawMenuBox(Activity.PLAYER_NONE, drawPos.X - 87, drawPos.Y - 22, drawPos.X + 88, drawPos.Y + 23, palette);
					PrimitiveMan:DrawBitmapPrimitive(drawPos, displayPreset, 0, 0);

					if manufacturer ~= nil then
						local text = "Manufacturer: " .. manufacturer;
						CF.DrawString(text, pos + Vector(6, topOfPage + 1), 175, 11, true, nil);
					end

					lineOffset = lineOffset + 22;
				end

				if discarding then
					if selling then
						if price ~= nil then
							local text = "Market Value: " .. price .. " oz";
							CF.DrawString(text, pos + Vector(92, lineOffset + 3), 175, 11, true, nil, 1);
							lineOffset = lineOffset + 11;
						end
					end
				end

				-- Print description
				local text = description or "--Description Unavailable--";
				text = CF.SplitStringToFitWidth(text, 165, false)
				CF.DrawString(text, pos + Vector(92, (lineOffset - topOfPage) / 2), 175, 88, nil, nil, 1, 1);
			end

			if self.messageText then
				if tonumber(activity.GS["Time"]) <= self.messageTime + self.messagePeriod then
					lowBarPalette = CF.MenuDeniedIdle;
					lowBarCenterText = self.messageText;
				end
			end

			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 77 - 7, pos.X + 180, pos.Y - 77 + 6, highBarPalette);
			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 78 - 7, pos.X + 180, pos.Y + 78 + 6, lowBarPalette);

			CF.DrawString(highBarLeftText, pos + Vector(-138, -77), 316, 11, nil, nil, 0, 1);
			CF.DrawString(highBarCenterText, pos + Vector(20, -77), 316, 11, nil, nil, 1, 1);
			CF.DrawString(highBarRightText, pos + Vector(178, -77), 316, 11, nil, nil, 2, 1);

			CF.DrawString(lowBarCenterText, pos + Vector(20, 78), 316, 11, nil, nil, 1, 1);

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
