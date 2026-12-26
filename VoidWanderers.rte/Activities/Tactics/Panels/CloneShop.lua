local CloneShopPanel = {};

function CloneShopPanel:Initialize(activity)
	self.activity = activity;
end

function CloneShopPanel:Create()
	local activity = self.activity;

	self.pos = activity.vessel:systemCenters(activity, "Clone Shop Control Panel")[1];
	self.deployPos = activity.vessel:systemCenters(activity, "Clone Shop Deploy")[1];

	self.isOn = self.pos ~= nil;

	self.itemsPerPage = 10;
	self.modes = { EVERYTHING = -1, LIGHT = 0, HEAVY = 1, ARMOR = 2, TURRET = 3 };

	local texts = {};
	texts[self.modes.EVERYTHING] = "All bodies";
	texts[self.modes.LIGHT] = "Light bodies";
	texts[self.modes.HEAVY] = "Heavy bodies";
	texts[self.modes.ARMOR] = "Armored bodies";
	texts[self.modes.TURRET] = "Turrets";
	self.modeTexts = texts;

	self.messageText = nil;
	self.messageTimer = Timer();
	self.messageTimer:SetSimTimeLimitS(3);

	self.mode = self.modes.EVERYTHING;
	self.selectedClone = 1;

	self.tradeStar = activity.locations.isOfKind(activity, activity.location, "Trade Star");
	self.blackMarket = activity.locations.isOfKind(activity, activity.location, "Black Market");

	if self.tradeStar then
		self.items, self.filters = activity.storage.getCloneShopArray(activity, true);
	end

	if self.blackMarket then
		self.items, self.filters = activity.storage.getCloneBlackMarketArray(activity, true);
	end
end

function CloneShopPanel:DrawIdle(screen)
	self.activity.drawing.drawPanelIcon(screen, self.pos, "VoidWanderers.rte/Actors/ControlPanels/CloneShop/Icon.png");
end

function CloneShopPanel:Update()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity.freeCam:PanelUser("cloneShop") == player then
			local screen = activity:ScreenOfPlayer(player);
			local pos = self.pos;

			local cont = activity:GetPlayerController(player);
			local up = false;
			local down = false;

			if cont:IsState(Controller.PRESS_UP) then
				activity.holdTimer[player + 1]:Reset();
				up = true;
			end

			if cont:IsState(Controller.PRESS_DOWN) then
				activity.holdTimer[player + 1]:Reset();
				down = true;
			end

			if activity.holdTimer[player + 1]:IsPastSimMS(activity.constants.KeyRepeatDelay) then
				activity.holdTimer[player + 1]:Reset();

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

			local menuPalette = activity.drawing.menuNormalIdle;
				
			local highBarLeftText = "";
			local highBarCenterText = self.modeTexts[mode];
			local highBarRightText = "";
			local highBarPalette = activity.drawing.menuNormalIdle;

			local lowBarCenterText = "L/R - Change filter, U/D - Select, FIRE - Buy";
			local lowBarPalette = activity.drawing.menuNormalIdle;
				
			local linesPerPage = 12;
			local topOfPage = -68;

			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 70, menuPalette);

			if self.tradeStar or self.blackMarket then
				activity.drawing.drawMenuBox(screen, pos.X + 1, pos.Y - 70, pos.X + 180, pos.Y + 70, menuPalette);
			end
			if self.tradeStar then
				local path = "VoidWanderers.rte/Actors/ControlPanels/CloneShop/Description.png";
				PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(screen, pos + Vector(90, 0), path, 0, false, false) });
			end

			local index = self.filters[mode][itemSelected];
			local clone = self.items[index];
			local isTurret = clone and clone.Type == activity.constants.ActorTypes.TURRET;
			local category, usage, capacity;
			local deliversAboard = activity.playerVessel.clonesCapacity == 0;

			if isTurret or mode == self.modes.TURRET then
				category = "Turrets: ";
				usage = activity.storage.sumCountsInArray(activity.playerVessel.storedTurrets);
				capacity = activity.playerVessel.turretStorage;
			elseif deliversAboard then
				category = "Crew: ";
				usage = activity.units.countActors(Activity.TEAM_1);
				capacity = activity.playerVessel.lifeSupport;
			else
				category = "Capacity: ";
				usage = activity.storage.countUsedClonesInArray(activity.clones);
				capacity = activity.playerVessel.clonesCapacity;
			end

			if activity.firePressState[player] == activity.pressStates.FRESH then
				if clone then
					if clone.Price <= activity.economy.getPlayerGold(activity, 0) then
						if usage < capacity then
							if isTurret then
								activity.storage.putTurretToStorageArray(activity.playerVessel.storedTurrets, clone.Preset, clone.Class, clone.Module);
							elseif deliversAboard then
								local actor = activity.storage.makeClone(activity, { Preset = clone.Preset, Class = clone.Class, Module = clone.Module, Items = {} });

								if actor then
									actor:RemoveNumberValue("VW_PreEquippedItemsPending");
									activity.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
									actor.Pos = self.deployPos or self.pos;
									activity:putIntoScene(actor);
								end
							else
								activity.storage.storeClone(activity, activity.storage.makeClone(activity, { Preset = clone.Preset, Class = clone.Class, Module = clone.Module, Items = {} }));
								activity.clones = activity.storage.getClonesArray(activity);
							end

							activity.economy.changePlayerGold(activity, -clone.Price);
						else
							self.messageTimer:Reset();
							self.messageText = deliversAboard and "Too many units. Upgrade life support." or "No space within clone storage.";
						end
					else
						self.messageTimer:Reset();
						self.messageText = "Can not afford.";
					end
				else
					self.messageTimer:Reset();
					self.messageText = "No clones for purchase.";
				end
			end

			local lineOffset = topOfPage;

			activity.drawing.drawString(category, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
			activity.drawing.drawString(usage .. " / " .. capacity, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
			lineOffset = lineOffset + 22;

			local itemsPerPage = self.itemsPerPage;
			local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

			for i = listStart, listStart + itemsPerPage - 1 do
				local clone = self.items[self.filters[mode][i]];
				
				if clone then
					local prefix = i == itemSelected and "> " or "";
					activity.drawing.drawString(prefix .. clone.Preset, pos + Vector(-138, lineOffset), 90, 11, nil, nil, 0, nil, nil, screen);
					activity.drawing.drawString("\198 " .. activity.formatting.formatLargeQuantity(clone.Price) .. " oz", pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 11;
				end
			end

			local lineOffset = topOfPage;

			if clone then
				local text = clone.Preset;
				activity.drawing.drawString(text, pos + Vector(90, lineOffset), 175, 11, false, nil, 1, nil, nil, screen);
				lineOffset = lineOffset + 14;

				local text = "Manufacturer: " .. (activity.registry.presets.Faction[clone.Faction] and activity.registry.presets.Faction[clone.Faction].FriendlyName or "Unknown");
				activity.drawing.drawString(text, pos + Vector(90, lineOffset), 175, 11, true, nil, 1, nil, nil, screen);
				lineOffset = lineOffset + 8;

				local text = activity.drawing.splitStringToFitWidth(clone.Description, 155, false);
				activity.drawing.drawString(text, pos + Vector(12, lineOffset), 155, 110, nil, nil, 0, 0, nil, screen);
			end

			if self.messageText and not self.messageTimer:IsPastSimTimeLimit() then
				lowBarPalette = activity.drawing.menuDangerIdle;
				lowBarCenterText = self.messageText;
			end

			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y - 77 - 7, pos.X + 180, pos.Y - 77 + 6, highBarPalette);
			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y + 78 - 7, pos.X + 180, pos.Y + 78 + 6, lowBarPalette);

			activity.drawing.drawString(highBarLeftText, pos + Vector(-138, -77), 316, 11, nil, nil, 0, 1, nil, screen);
			activity.drawing.drawString(highBarCenterText, pos + Vector(20, -77), 316, 11, nil, nil, 1, 1, nil, screen);
			activity.drawing.drawString(highBarRightText, pos + Vector(178, -77), 316, 11, nil, nil, 2, 1, nil, screen);

			activity.drawing.drawString(lowBarCenterText, pos + Vector(20, 78), 316, 11, nil, nil, 1, 1, nil, screen);
		end
	end
end

return CloneShopPanel;
