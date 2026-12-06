local CloneShopPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function CloneShopPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function CloneShopPanel:Create()
	local activity = self.activity;

	-- CloneShop Control Panel
	local x, y;

	x = tonumber(activity.SceneConfig["CloneShopControlPanelX"]);
	y = tonumber(activity.SceneConfig["CloneShopControlPanelY"]);

	if x ~= nil and y ~= nil then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end

	if self.pos ~= nil then

		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Clone Shop Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		if not panelActor then
			panelActor = CreateActor("Clone Shop Control Panel");
			panelActor.Pos = self.pos;
			panelActor.Team = CF.PlayerTeam;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	-- Init variables
	self.itemsPerPage = 10;
	self.modes = { EVERYTHING = -1, LIGHT = 0, HEAVY = 1, ARMOR = 2, TURRET = 3 };

	local texts = {};
	texts[self.modes.EVERYTHING] = "All bodies";
	texts[self.modes.LIGHT] = "Light bodies";
	texts[self.modes.HEAVY] = "Heavy bodies";
	texts[self.modes.ARMOR] = "Armored bodies";
	texts[self.modes.TURRET] = "Turrets";
	self.modeTexts = texts;

	self.messageTime = -1;
	self.messagePeriod = 3;
	self.messageText = "";

	self.mode = self.modes.EVERYTHING;
	self.selectedClone = 1;

	self.tradeStar = CF.IsLocationHasAttribute(activity.GS["Location"], CF.LocationAttributeTypes.TRADESTAR);
	self.blackMarket = CF.IsLocationHasAttribute(activity.GS["Location"], CF.LocationAttributeTypes.BLACKMARKET);

	if self.tradeStar then
		self.items, self.filters = CF.GetCloneShopArray(activity.GS, true);
	end

	if self.blackMarket then
		self.items, self.filters = CF.GetCloneBlackMarketArray(activity.GS, true);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function CloneShopPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Clone Shop Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function CloneShopPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local showIdle = true;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local act = activity:GetControlledActor(player);

		if act and MovableMan:IsActor(act) and act.PresetName == "Clone Shop Control Panel" then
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

			local itemSelected = self.selectedClone;
			local mode = self.mode;

			if cont:IsState(Controller.PRESS_LEFT) then
				mode = mode - 1;
				itemSelected = 1;
			end

			if cont:IsState(Controller.PRESS_RIGHT) then
				mode = mode + 1;
				itemSelected = 1;
			end

			if mode > self.modes.TURRET then
				mode = self.modes.EVERYTHING;
			end

			if mode < self.modes.EVERYTHING then
				mode = self.modes.TURRET;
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

			self.selectedClone = itemSelected;

			local menuPalette = CF.MenuNormalIdle;
				
			local highBarLeftText = "";
			local highBarCenterText = self.modeTexts[mode];
			local highBarRightText = "";
			local highBarPalette = CF.MenuNormalIdle;

			local lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Buy";
			local lowBarPalette = CF.MenuNormalIdle;
				
			local linesPerPage = 12;
			local topOfPage = -68;

			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 71, menuPalette);

			if self.tradeStar then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_CloneShop_Description.png";
				PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(90, 0), path, 0, false, false) });
			elseif self.blackMarket then
				local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_CloneBlackMarket_Description.png";
				PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(90, 0), path, 0, false, false) });
			end

			local index = self.filters[mode][itemSelected];
			local clone = self.items[index];
			local isTurret = clone and clone.Type == CF.ActorTypes.TURRET;
			local category, usage, capacity;

			if isTurret or mode == self.modes.TURRET then
				category = "Turrets: ";
				usage = CF.CountUsedTurretsInArray(activity.Turrets);
				capacity = tonumber(activity.GS["PlayerVesselTurretStorage"]);
			else
				category = "Capacity: ";
				usage = CF.CountUsedClonesInArray(activity.Clones);
				capacity = tonumber(activity.GS["PlayerVesselClonesCapacity"]);
			end

			if activity.firePressState[player] == activity.pressStates.FRESH then
				if clone then
					if clone.Price <= CF.GetPlayerGold(activity.GS, 0) then
						if usage < capacity then
							if isTurret then
								CF.PutTurretToStorageArray(activity.Turrets, clone.Preset, clone.Class, clone.Module);
								CF.SetTurretsArray(activity.GS, activity.Turrets);
							else
								local unit = {};
								unit.Preset = clone.Preset;
								unit.Class = clone.Class;
								unit.Module = clone.Module;
								unit.Items = {};
								table.insert(activity.Clones, unit);

								CF.SetClonesArray(activity.GS, activity.Clones);
							end

							CF.ChangePlayerGold(activity.GS, -clone.Price);
						else
							self.messageTime = tonumber(activity.GS["Time"]);
							self.messageText = "No space within clone storage.";
						end
					else
						self.messageTime = tonumber(activity.GS["Time"]);
						self.messageText = "Can not afford.";
					end
				else
					self.messageTime = tonumber(activity.GS["Time"]);
					self.messageText = "No clones for purchase.";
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
				local clone = self.items[self.filters[mode][i]];
				
				if clone then
					local prefix = i == itemSelected and "> " or "";
					CF.DrawString(prefix .. clone.Preset, pos + Vector(-138, lineOffset), 90, 11, nil, nil, 0);
					CF.DrawString("\198 " .. CF.FormatLargeQuantity(clone.Price) .. " oz", pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
				end
			end

			local lineOffset = topOfPage;

			if clone then
				-- Print item name
				local text = clone.Preset;
				CF.DrawString(text, pos + Vector(90, lineOffset), 175, 11, false, nil, 1);
				lineOffset = lineOffset + 14;

				-- Print manufacturer
				local text = "Manufacturer: " .. (CF.FactionNames[clone.Faction] or "Unknown");
				CF.DrawString(text, pos + Vector(90, lineOffset), 175, 11, true, nil, 1);
				lineOffset = lineOffset + 8;

				-- Print description
				local text = CF.SplitStringToFitWidth(clone.Description, 155, false);
				CF.DrawString(text, pos + Vector(12, lineOffset), 155, 110, nil, nil, 0, 0);
			end

			if self.messageText then
				if tonumber(activity.GS["Time"]) <= self.messageTime + self.messagePeriod then
					lowBarPalette = CF.MenuDeniedIdle;
					lowBarCenterText = self.messageText;
				end
			end

			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 77 - 7, pos.X + 181, pos.Y - 77 + 7, highBarPalette);
			CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 78 - 7, pos.X + 181, pos.Y + 78 + 7, lowBarPalette);

			CF.DrawString(highBarLeftText, pos + Vector(-138, -77), 316, 11, nil, nil, 0, 1);
			CF.DrawString(highBarCenterText, pos + Vector(20, -77), 316, 11, nil, nil, 1, 1);
			CF.DrawString(highBarRightText, pos + Vector(178, -77), 316, 11, nil, nil, 2, 1);

			CF.DrawString(lowBarCenterText, pos + Vector(20, 78), 316, 11, nil, nil, 1, 1);
		end
	end
	
	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_CloneShop.png";
		PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(player, pos, path, 0, false, false) });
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
return CloneShopPanel;
