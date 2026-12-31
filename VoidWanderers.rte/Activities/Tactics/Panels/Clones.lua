local ClonesPanel = { name = "Clones Control Panel" };

function ClonesPanel:Create()
	local activity = self.activity;

	self.pos = activity.vessel:systemCenters(activity, self.name)[1];
	self.deployPos = activity.vessel:systemCenters(activity, "Clones Deploy")[1];
	self.inputPos = activity.vessel:systemCenters(activity, "Clones Input")[1];

	self.modes = {
		SELL = 0,
		CLONES = 1,
		INVENTORY = 2,
		STORAGE = 3,
		REFIT = 4
	};
	self.mode = self.modes.CLONES;

	self.inputDelay = 3;
	self.inputRange = 35;

	self.messageTimer = Timer();
	self.messageTimer:SetSimTimeLimitS(3);

	self.selectedClone = 1;
	self.inventorySelectedItem = 1;
	self.storageSelectedItem = 1;
	self.selectedRefit = 1;

	self.linesPerPage = 10;
	self.modeTexts = {};
	self.modeHelpTexts = {};

	local texts = {};
	texts[self.modes.SELL] = "DISCARD";
	texts[self.modes.CLONES] = "CLONES";
	texts[self.modes.INVENTORY] = "INVENTORY";
	texts[self.modes.STORAGE] = "STORAGE";
	texts[self.modes.REFIT] = "REFIT";
	self.modeTexts = texts;

	local texts = {};
	texts[self.modes.SELL] = "L/R/U/D - Select, FIRE - Discard, P/N - Inventory";
	texts[self.modes.CLONES] = "L/R/U/D - Select, FIRE - Deploy, P/N - Inventory";
	texts[self.modes.INVENTORY] = "L/R/U/D - Select, FIRE - Deposit";
	texts[self.modes.STORAGE] = "L/R/U/D - Select, FIRE - Withdraw";
	texts[self.modes.REFIT] = "L/R/U/D - Select, FIRE - Buy and fit";
	self.modeHelpTexts = texts;

	activity.clones = activity.storage.getClonesArray(activity);
end

function ClonesPanel:DrawIdle(screen)
	local activity = self.activity;
	activity.drawing.drawPanelIcon(screen, self.pos, "VoidWanderers.rte/Actors/ControlPanels/Clones/Icon.png");

	local text = "Capacity: " .. activity.storage.countUsedClonesInArray(activity.clones) .. "/" .. activity.playerVessel.clonesCapacity;
	activity.drawing.drawString(text, self.pos + Vector(0, -40), 100, 11, nil, nil, 1, nil, nil, screen);
end

function ClonesPanel:Update()
	local activity = self.activity;

	local showIdle = true;

	if self.isOn then
		self:DrawIdleToOthers(1);
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:User(1) == player then
			local screen = activity:ScreenOfPlayer(player);
			showIdle = false;

			local pos = self.pos;
			local mode = self.mode;

			local cont = activity:GetPlayerController(player);
			
			local up = false;
			local down = false;
			local left = false;
			local right = false;

			local prev = false;
			local next = false;

			if cont:IsState(Controller.PRESS_UP) then
				activity.holdTimer[player + 1]:Reset();
				up = true;
			end

			if cont:IsState(Controller.PRESS_DOWN) then
				activity.holdTimer[player + 1]:Reset();
				down = true;
			end

			if cont:IsState(Controller.PRESS_LEFT) then
				left = true;
			end

			if cont:IsState(Controller.PRESS_RIGHT) then
				right = true;
			end

			if cont:IsState(Controller.WEAPON_CHANGE_PREV) then
				prev = true;
			end

			if cont:IsState(Controller.WEAPON_CHANGE_NEXT) then
				next = true;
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

			local leftBound = self.modes.SELL;
			local isBlackMarket = activity.locations.isOfKind(activity, activity.location, "Black Market");
			local isTradeStar = activity.locations.isOfKind(activity, activity.location, "Trade Star");
			local isSelling = isTradeStar or isBlackMarket;
			local rightBound = isTradeStar and self.modes.REFIT or self.modes.STORAGE;

			if #activity.clones <= 0 then
				rightBound = self.modes.CLONES;
			end

			if left then
				mode = mode - 1;
			end

			if right then
				mode = mode + 1;
			end

			if mode <= leftBound - 1 then
				mode = leftBound;
			end

			if mode >= rightBound + 1 then
				mode = rightBound;
			end

			local menuPalette = activity.drawing.menuNormalIdle;
				
			local highBarLeftText = self.modeTexts[mode];
			local highBarCenterText = "";
			local highBarRightText = "";
			local highBarPalette = activity.drawing.menuNormalIdle;

			local lowBarCenterText = self.modeHelpTexts[mode];
			local lowBarPalette = activity.drawing.menuNormalIdle;
				
			local linesPerPage = 12;
			local topOfPage = -68;

			local isDiscarding = mode == self.modes.SELL;
			local isBrowsingClones = mode == self.modes.CLONES;
			local isBrowsingInventory = mode == self.modes.INVENTORY;
			local isBrowsingStorage = mode == self.modes.STORAGE;
			local isBrowsingRefits = mode == self.modes.REFIT;

			if isDiscarding then
				menuPalette = activity.drawing.menuDangerIdle;
				highBarPalette = activity.drawing.menuDangerIdle;
				lowBarPalette = activity.drawing.menuDangerIdle;
			end

			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y - 70, pos.X + 0, pos.Y + 70, menuPalette);
			activity.drawing.drawMenuBox(screen, pos.X + 1, pos.Y - 70, pos.X + 140, pos.Y + 70, menuPalette);

			if isDiscarding then
				local itemsPerPage = self.linesPerPage;
				local cloneSelected = self.selectedClone;

				if up then
					cloneSelected = cloneSelected - 1;
				end

				if down then
					cloneSelected = cloneSelected + 1;
				end

				if cloneSelected < 1 then
					cloneSelected = #activity.clones;
				end

				if cloneSelected > #activity.clones then
					cloneSelected = 1;
				end

				local cloneValues = {};
				local cloneInventoryValues = {};
				local cloneIndividualValues = {};
				local sellCoeff = isBlackMarket and math.sqrt(activity.constants.SellPriceCoeff) or activity.constants.SellPriceCoeff;

				if isSelling then
					for i = 1, #activity.clones do
						local clone = activity.clones[i];
						local faction, index = activity.factions.findActorInFactions(activity, clone.Preset, clone.Class or "AHuman");
						local factionActor = activity.registry.presets.Faction[faction] and activity.registry.factionOffers[faction].Actor[index];
						local value = factionActor and factionActor.Price or activity.constants.UnknownActorPrice;
						value = value * (1 + (clone.Prestige or 0) + (clone.XP or 0) / 1000);
						table.insert(cloneIndividualValues, math.floor(value * sellCoeff));
						local itemValues = {};

						for i = 1, #clone.Items do
							local item = clone.Items[i];
							local faction, index = activity.factions.findItemInFactions(activity, item.Preset, item.Class or "HDFirearm");
							local factionItem = activity.registry.presets.Faction[faction] and activity.registry.factionOffers[faction].Device[index];
							local price = factionItem and factionItem.Price or activity.constants.UnknownItemPrice;
							value = value + price;
							table.insert(itemValues, math.floor(price * sellCoeff));
						end

						table.insert(cloneInventoryValues, itemValues);
						table.insert(cloneValues, math.floor(value * sellCoeff));
					end
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					if cloneSelected ~= 0 then
						if isSelling then
							activity.economy.changePlayerGold(activity, cloneValues[cloneSelected]);
						end

						activity.storage.discardClone(activity, activity.clones[cloneSelected].UniqueID);
						table.remove(activity.clones, cloneSelected);
						table.remove(cloneValues, cloneSelected);
						table.remove(cloneInventoryValues, cloneSelected);

						if cloneSelected > #activity.clones then
							cloneSelected = #activity.clones;
						end
					end
				end

				highBarRightText = "Life support usage: " .. activity.units.countActors(Activity.TEAM_1) .. "/" .. activity.playerVessel.lifeSupport;

				local clone = activity.clones[cloneSelected];

				local lineOffset = topOfPage;
				local text = "Capacity: ";
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
				local text = activity.storage.countUsedClonesInArray(activity.clones) .. "/" .. activity.playerVessel.clonesCapacity;
				activity.drawing.drawString(text, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
				lineOffset = lineOffset + 22;

				local listStart = cloneSelected - (cloneSelected - 1) % itemsPerPage;

				for i = listStart, listStart + itemsPerPage - 1 do
					local clone = activity.clones[i];

					if clone then
						local name = activity.clones[i].Name ~= "" and activity.clones[i].Name or activity.clones[i].Preset;
						local prefix = i == cloneSelected and "> " or "";
						activity.drawing.drawString(prefix .. name, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
						
						if isSelling then
							local prefix = "\198 " .. tostring(cloneValues[i]) .. " oz";
							activity.drawing.drawString(prefix, pos + Vector(-2, lineOffset), 135, 11, false, nil, 2, nil, nil, screen);
						end

						lineOffset = lineOffset + 11;
					end
				end

				local lineOffset = topOfPage;

				if clone then
					local itemSelected = self.inventorySelectedItem;

					if prev then
						itemSelected = itemSelected - 10;
					end

					if next then
						itemSelected = itemSelected + 10;
					end

					if itemSelected < 1 then
						itemSelected = #clone.Items;
					end

					if itemSelected > #clone.Items then
						itemSelected = 1;
					end

					local head = clone.Head ~= "Null";
					local fgArm = clone.FGArm ~= "Null";
					local bgArm = clone.BGArm ~= "Null";
					local fgLeg = clone.FGLeg ~= "Null";
					local bgLeg = clone.BGLeg ~= "Null";
					local xp = tonumber(clone.XP) or 0;
					local prestige = tonumber(clone.Prestige) or 0;
					local name = clone.Name ~= "" and clone.Name or clone.Preset;
					local veterancy = activity.units.getVeterancyFromXP(xp);

					if veterancy ~= 0 or prestige ~= 0 then
						activity.drawing.drawBadge(screen, pos + Vector(9, lineOffset + 9), veterancy, prestige);
					end

					local text;
					text = name;
					activity.drawing.drawString(text, pos + Vector(94, lineOffset), 135, 11, nil, nil, 1, nil, nil, screen);
					lineOffset = lineOffset + 16;
					text = "Inventory: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 11;
					text = "Veterancy: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = tostring(veterancy);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 11;
					text = "Prestige: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = tostring(prestige);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 16;

					local bodyCenter = pos + Vector(26, -40);
					local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanTorsoSymbol.png";
					PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter, path, 0, false, false);

					if head then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanHeadSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(0, -18), path, 0, false, false);
					end

					if fgArm then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanFGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(-12, -5), path, 0, false, false);
					end

					if bgArm then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanBGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(12, -5), path, 0, false, false);
					end

					if fgLeg then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanFGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(-5, 14), path, 0, false, false);
					end

					if bgLeg then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanBGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(5, 14), path, 0, false, false);
					end

					local listings = cloneInventoryValues[cloneSelected];
					if #clone.Items > 0 then
						local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

						for i = listStart, listStart + itemsPerPage - 1 do
							local item = clone.Items[i];

							if item then
								activity.drawing.drawString(item.Preset, pos + Vector(4, lineOffset), 135, 11, true, nil, 0, nil, nil, screen);
							
								if isSelling then
									activity.drawing.drawString("\213 " .. listings[i] .. " oz", pos + Vector(138, lineOffset), 135, 11, true, nil, 2, nil, nil, screen);
								end

								lineOffset = lineOffset + 8;
							end
						end
					else
						activity.drawing.drawString("-- NO ITEMS --", pos + Vector(70, (lineOffset - topOfPage) / 2), 135, 11, true, nil, 1, 1, nil, screen);
					end

					self.inventorySelectedItem = itemSelected;
				else
					activity.drawing.drawString("-- NO CLONES --", pos + Vector(70, 0), 135, 11, nil, nil, 1, 1, nil, screen);
				end

				self.selectedClone = cloneSelected;
			elseif isBrowsingClones then
				local itemsPerPage = self.linesPerPage;
				local cloneSelected = self.selectedClone;

				if up then
					cloneSelected = cloneSelected - 1;
				end

				if down then
					cloneSelected = cloneSelected + 1;
				end

				if cloneSelected < 1 then
					cloneSelected = #activity.clones;
				end

				if cloneSelected > #activity.clones then
					cloneSelected = 1;
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					if #activity.clones ~= 0 then
						if activity.units.countActors(Activity.TEAM_1) < activity.playerVessel.lifeSupport then
							local object = activity.storage.takeClone(activity, activity.clones[cloneSelected].UniqueID);

							if object then
								local actor = ToActor(object);
								actor:RemoveWounds(actor.WoundCount);
								actor.Health = actor.MaxHealth;
								actor.Status = Actor.STABLE;

								if IsAHuman(actor) then
									local human = ToAHuman(actor);
									local limbScript = "VoidWanderers.rte/Devices/Prosthetics/Limb.lua";
									local fitted = {};

									if human.EquippedItem and human.EquippedItem:HasScript(limbScript) then
										human:UnequipFGArm();
									end

									if human.EquippedBGItem and human.EquippedBGItem:HasScript(limbScript) then
										human:UnequipBGArm();
									end

									for item in human.Inventory do
										if IsHeldDevice(item) and item:HasScript(limbScript) and activity.units.attemptReplaceLimb(human, ToHeldDevice(item)) then
											table.insert(fitted, item);
										end
									end

									for _, item in ipairs(fitted) do
										human:RemoveInventoryItem(item.ModuleName, item.PresetName);
									end

									human:EquipFirearm(true);
								end

								if actor:NumberValueExists("VW_PreEquippedItemsPending") then
									actor:RemoveNumberValue("VW_PreEquippedItemsPending");
									activity.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
								end

								actor.Team = Activity.TEAM_1;
								actor.Pos = self.deployPos or self.pos;
								actor.RestThreshold = -1;
								activity:putIntoScene(object);
								table.remove(activity.clones, cloneSelected);

								if cloneSelected < 1 then
									cloneSelected = #activity.clones;
								end

								if cloneSelected > #activity.clones then
									cloneSelected = 1;
								end
							else
								self.messageTimer:Reset();
								self.messageText = "Clone could not be found. Very bad.";
							end
						else
							self.messageTimer:Reset();
							self.messageText = "Too many units. Upgrade life support.";
						end
					else
						self.messageTimer:Reset();
						self.messageText = "Clone storage is empty.";
					end
				end

				highBarRightText = "Life support usage: " .. activity.units.countActors(Activity.TEAM_1) .. "/" .. activity.playerVessel.lifeSupport;

				local clone = activity.clones[cloneSelected];

				local clonesPerPage = self.linesPerPage;
				local listStart = cloneSelected - (cloneSelected - 1) % clonesPerPage;
				
				local lineOffset = topOfPage;
				local text = "Capacity: ";
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
				local text = activity.storage.countUsedClonesInArray(activity.clones) .. "/" .. activity.playerVessel.clonesCapacity;
				activity.drawing.drawString(text, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
				lineOffset = lineOffset + 22;

				for i = listStart, listStart + clonesPerPage - 1 do
					local clone = activity.clones[i];

					if clone then
						local name = activity.clones[i].Name ~= "" and activity.clones[i].Name or activity.clones[i].Preset;
						local prefix = i == cloneSelected and "> " or "";
						activity.drawing.drawString(prefix .. name, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end
				
				local lineOffset = topOfPage;

				if clone then
					local itemSelected = self.inventorySelectedItem;

					if prev then
						itemSelected = itemSelected - 10;
					end

					if next then
						itemSelected = itemSelected + 10;
					end

					if itemSelected < 1 then
						itemSelected = #clone.Items;
					end

					if itemSelected > #clone.Items then
						itemSelected = 1;
					end

					local head = clone.Head ~= "Null";
					local fgArm = clone.FGArm ~= "Null";
					local bgArm = clone.BGArm ~= "Null";
					local fgLeg = clone.FGLeg ~= "Null";
					local bgLeg = clone.BGLeg ~= "Null";
					local xp = tonumber(clone.XP) or 0;
					local prestige = tonumber(clone.Prestige) or 0;
					local name = clone.Name ~= "" and clone.Name or clone.Preset;
					local veterancy = activity.units.getVeterancyFromXP(xp);

					if veterancy ~= 0 or prestige ~= 0 then
						activity.drawing.drawBadge(screen, pos + Vector(9, lineOffset + 9), veterancy, prestige);
					end

					local text;
					text = name;
					activity.drawing.drawString(text, pos + Vector(94, lineOffset), 135, 11, nil, nil, 1, nil, nil, screen);
					lineOffset = lineOffset + 16;
					text = "Inventory: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 11;
					text = "Veterancy: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = tostring(veterancy);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 11;
					text = "Prestige: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
					text = tostring(prestige);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
					lineOffset = lineOffset + 16;

					local bodyCenter = pos + Vector(26, -40);
					local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanTorsoSymbol.png";
					PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter, path, 0, false, false);

					if head then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanHeadSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(0, -18), path, 0, false, false);
					end

					if fgArm then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanFGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(-12, -5), path, 0, false, false);
					end

					if bgArm then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanBGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(12, -5), path, 0, false, false);
					end

					if fgLeg then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanFGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(-5, 14), path, 0, false, false);
					end

					if bgLeg then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Clones/HumanBGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(screen, bodyCenter + Vector(5, 14), path, 0, false, false);
					end

					if #clone.Items > 0 then
						local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

						for i = listStart, listStart + itemsPerPage - 1 do
							local item = clone.Items[i];

							if item then
								activity.drawing.drawString(clone.Items[i].Preset, pos + Vector(4, lineOffset), 135, 11, true, nil, 0, nil, nil, screen);
								lineOffset = lineOffset + 8;
							end
						end
					else
						activity.drawing.drawString("-- NO ITEMS --", pos + Vector(70, (lineOffset - topOfPage) / 2), 135, 11, true, nil, 1, 1, nil, screen);
					end

					self.inventorySelectedItem = itemSelected;
				else
					activity.drawing.drawString("-- NO CLONES --", pos + Vector(70, 0), 135, 11, nil, nil, 1, 1, nil, screen);
				end

				self.selectedClone = cloneSelected;
			elseif isBrowsingInventory then
				local itemSelected = self.inventorySelectedItem;
				local clone = activity.clones[self.selectedClone];

				if up then
					itemSelected = itemSelected - 1;
				end

				if down then
					itemSelected = itemSelected + 1;
				end

				if itemSelected < 1 then
					itemSelected = #clone.Items;
				end

				if itemSelected > #clone.Items then
					itemSelected = 1;
				end

				local item = clone.Items[itemSelected];
				
				if activity.firePressState[player] == activity.pressStates.FRESH then
					local storageFull = activity.storage.countUsedStorageInArray(activity.storageItems) >= activity.playerVessel.storageCapacity;

					if not storageFull then
						if #clone.Items > 0 then
							activity.storage.storeItem(activity, activity.storage.takeCloneItem(activity, clone.UniqueID, item.Preset, item.Module));
							activity.storageItems, activity.storageFilters = activity.storage.getStorageArray(activity, true);
							table.remove(clone.Items, itemSelected);

							itemSelected = math.min(#clone.Items, itemSelected);
						else
							self.messageText = "Clone has no items!";
							self.messageTimer:Reset();
						end
					else
						self.messageText = "Item storage full!";
						self.messageTimer:Reset();
					end
				end

				local lineOffset = topOfPage;

				local name = clone.Name ~= "" and clone.Name or clone.Preset;
				local text = name .. ": " .. #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.linesPerPage;
				local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;
				
				for i = listStart, listStart + itemsPerPage - 1 do
					local item = clone.Items[i];

					if item then
						local prefix = self.inventorySelectedItem == i and "> " or "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end

				local lineOffset = topOfPage;

				local text = "Storage: " .. activity.storage.countUsedStorageInArray(activity.storageItems) .. "/" .. activity.playerVessel.storageCapacity;
				activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
				lineOffset = lineOffset + 22;
				
				local itemsPerPage = self.linesPerPage;
				local liststart = self.storageSelectedItem - (self.storageSelectedItem - 1) % itemsPerPage;

				for i = liststart, liststart + itemsPerPage - 1 do
					local item = activity.storageItems[i];

					if item then
						activity.drawing.drawString(item.Preset, pos + Vector(4, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
						activity.drawing.drawString(tostring(item.Count), pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end

				self.inventorySelectedItem = itemSelected;
			elseif isBrowsingStorage then
				local itemSelected = self.storageSelectedItem;
				local clone = activity.clones[self.selectedClone];

				if up then
					itemSelected = itemSelected - 1;
				end

				if down then
					itemSelected = itemSelected + 1;
				end

				if itemSelected > #activity.storageItems then
					itemSelected = 1;
				end

				if itemSelected < 1 then
					itemSelected = #activity.storageItems;
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					local fullInventory = #clone.Items >= activity.constants.MaxStoredActorInventory;

					if #activity.storageItems > 0 then
						if not fullInventory then
							local item = activity.storageItems[itemSelected];
							item.Count = item.Count - 1;

							local newItem = {};
							newItem.Preset = item.Preset;
							newItem.Class = item.Class;
							newItem.Module = item.Module;
							table.insert(clone.Items, newItem);

							local cloneActor = activity.storage.findClone(activity, clone.UniqueID);
							local object = cloneActor and activity.storage.takeItem(activity, item.Preset, item.Module);

							if object then
								cloneActor:AddInventoryItem(object);
							end

							if item.Count == 0 then
								activity.storageItems, activity.storageFilters = activity.storage.getStorageArray(activity, true);
							end

							itemSelected = math.min(#activity.storageItems, itemSelected);
						else
							self.messageText = "Clone has no inventory space left.";
							self.messageTimer:Reset();
						end
					else
						self.messageText = "No items in storage.";
						self.messageTimer:Reset();
					end
				end

				local lineOffset = topOfPage;

				local name = clone.Name ~= "" and clone.Name or clone.Preset;

				local text = name .. ": " .. #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.linesPerPage;
				local listStart = self.inventorySelectedItem - (self.inventorySelectedItem - 1) % itemsPerPage;
				
				for i = listStart, listStart + itemsPerPage - 1 do
					local item = clone.Items[i];

					if item then
						local prefix = "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end

				local lineOffset = topOfPage;

				local text = "Storage: " .. activity.storage.countUsedStorageInArray(activity.storageItems) .. "/" .. activity.playerVessel.storageCapacity;
				activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
				lineOffset = lineOffset + 22;
				
				local itemsPerPage = self.linesPerPage;
				local liststart = self.storageSelectedItem - (self.storageSelectedItem - 1) % itemsPerPage;

				for i = liststart, liststart + itemsPerPage - 1 do
					local item = activity.storageItems[i];

					if item then
						local prefix = self.storageSelectedItem == i and "> " or "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11, nil, nil, 0, nil, nil, screen);
						activity.drawing.drawString(tostring(item.Count), pos + Vector(138, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end

				self.storageSelectedItem = itemSelected;
			elseif isBrowsingRefits then
				local clone = activity.clones[self.selectedClone];
				local refitSelected = self.selectedRefit;

				if self.refitCloneID ~= clone.UniqueID then
					self.refits = activity.storage.getCloneRefits(activity, clone.UniqueID);
					self.refitCloneID = clone.UniqueID;
				end

				local refits = self.refits or {};

				if up then
					refitSelected = refitSelected - 1;
				end

				if down then
					refitSelected = refitSelected + 1;
				end

				if refitSelected < 1 then
					refitSelected = math.max(1, #refits);
				end

				if refitSelected > #refits then
					refitSelected = 1;
				end

				local refit = refits[refitSelected];

				if refit and activity.firePressState[player] == activity.pressStates.FRESH then
					local storageFull = activity.storage.countUsedStorageInArray(activity.storageItems) >= activity.playerVessel.storageCapacity;

					if refit.armorID and storageFull then
						self.messageText = "Item storage full!";
						self.messageTimer:Reset();
					elseif refit.price <= activity.economy.getPlayerGold(activity, 0) then
						activity.storage.storeItem(activity, activity.refits.fit(activity, activity.storage.findClone(activity, clone.UniqueID), refit));
						activity.storageItems, activity.storageFilters = activity.storage.getStorageArray(activity, true);
						activity.economy.changePlayerGold(activity, -refit.price);
						activity.clones = activity.storage.getClonesArray(activity);
						self.refits = activity.storage.getCloneRefits(activity, clone.UniqueID);
						refits = self.refits or {};
						refitSelected = math.max(1, math.min(#refits, refitSelected));
						refit = refits[refitSelected];
					else
						self.messageText = "Insufficient funds for purchase.";
						self.messageTimer:Reset();
					end
				end

				local lineOffset = topOfPage;
				local name = clone.Name ~= "" and clone.Name or clone.Preset;
				activity.drawing.drawString(name, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil, screen);
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.linesPerPage;
				local listStart = refitSelected - (refitSelected - 1) % itemsPerPage;

				for i = listStart, listStart + itemsPerPage - 1 do
					local listed = refits[i];

					if listed then
						local prefix = i == refitSelected and "> " or "";
						activity.drawing.drawString(prefix .. listed.name, pos + Vector(-138, lineOffset), 100, 11, nil, nil, nil, nil, nil, screen);
						activity.drawing.drawString("\198 " .. listed.price .. " oz", pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2, nil, nil, screen);
						lineOffset = lineOffset + 11;
					end
				end

				if refit then
					local text = refit.part.PresetName .. "\nMissing";
					local partPos = pos + Vector(70, -35);

					if refit.replaced then
						text = refit.part.PresetName .. "\nReplaces " .. refit.replaced.PresetName .. (refit.armorID and ", which is put in storage" or "");
						partPos = pos + Vector(105, -35);
						activity.drawing.drawReplaced(screen, pos + Vector(35, -35), refit.replaced);
						activity.drawing.drawString(">", pos + Vector(70, -35), 20, 11, nil, nil, 1, 1, nil, screen);
					end

					PrimitiveMan:DrawBitmapPrimitive(screen, partPos, refit.part, 0, 0, false, false);
					activity.drawing.drawString(activity.drawing.splitStringToFitWidth(text, 130, false), pos + Vector(70, 10), 135, 66, nil, nil, 1, nil, nil, screen);
				else
					local text = self.refits and "-- NOTHING TO REFIT --" or "-- NO PARTS SOLD HERE --";
					activity.drawing.drawString(text, pos + Vector(70, 0), 135, 11, true, nil, 1, 1, nil, screen);
				end

				self.selectedRefit = refitSelected;
			end

			if not isBrowsingRefits then
				self.refitCloneID = nil;
			end

			if self.messageText and not self.messageTimer:IsPastSimTimeLimit() then
				lowBarPalette = activity.drawing.menuDangerIdle;
				lowBarCenterText = self.messageText;
			end
			
			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y - 84, pos.X + 140, pos.Y - 71, highBarPalette);
			activity.drawing.drawMenuBox(screen, pos.X - 141, pos.Y + 71, pos.X + 140, pos.Y + 84, lowBarPalette);

			activity.drawing.drawString(highBarLeftText, pos + Vector(-138, -77), 276, 11, nil, nil, 0, 1, nil, screen);
			activity.drawing.drawString(highBarCenterText, pos + Vector(0, -77), 276, 11, nil, nil, 1, 1, nil, screen);
			activity.drawing.drawString(highBarRightText, pos + Vector(138, -77), 276, 11, nil, nil, 2, 1, nil, screen);

			activity.drawing.drawString(lowBarCenterText, pos + Vector(0, 78), 276, 11, nil, nil, 1, 1, nil, screen);

			self.mode = mode;
		end
	end

	if showIdle then
		self.refitCloneID = nil;
	end

	if
		self.inputPos ~= nil
		and self.isOn
		and not activity.isOnMission
		and not activity.randomEncounterAttackLaunched
	then
		local count = activity.storage.countUsedClonesInArray(activity.clones);
		local foundActor = nil;

		if count < activity.playerVessel.clonesCapacity then
			for actor in MovableMan:GetMOsInRadius(self.inputPos, self.inputRange, Activity.NOTEAM, true) do
				if IsActor(actor) and actor.Team == Activity.TEAM_1 then
					actor = ToActor(actor);
					local controller = actor:GetController();
					local moving = controller:IsState(Controller.MOVE_LEFT)
						or controller:IsState(Controller.MOVE_RIGHT)
						or controller:IsState(Controller.BODY_JUMP)
						or controller:IsState(Controller.BODY_CROUCH);

					local actorDead = actor.Status == Actor.DEAD;
					if actorDead then
						if IsACrab(actor) then
							local crab = ToACrab(actor);

							if crab.Jetpack then 
								crab.Jetpack:EnableEmission(false);
							end
						elseif IsAHuman(actor) then
							local human = ToAHuman(actor);

							if human.Jetpack then 
								human.Jetpack:EnableEmission(false);
							end
						end

						moving = false;
					end

					if not moving and not activity.units.isBrain(actor) then
						if actorDead then
							actor.Vel = actor.Vel * 0.95 + Vector(0, -0.01) - (actor.Pos - self.inputPos) / 200;
						end

						if not foundActor or actor.UniqueID == self.inputID then
							foundActor = actor;
						end
					end
				end
			end
		end

		if foundActor then
			if not self.inputTimer or foundActor.UniqueID ~= self.inputID then
				self.inputID = foundActor.UniqueID;
				self.inputTimer = Timer();
				self.inputTimer:SetSimTimeLimitS(self.inputDelay);
			end

			if self.inputTimer:IsPastSimTimeLimit() then
				if foundActor:IsPlayerControlled() then
					self:GiveTo(foundActor:GetController().Player);
				end

				if foundActor.GoldCarried > 0 then
					activity.economy.changePlayerGold(activity, foundActor.GoldCarried);
					foundActor.GoldCarried = 0;
				end

				local stored = activity:takeOutOfScene(foundActor);

				if MovableMan:ValidMO(foundActor) then
					foundActor.ToDelete = true;
				end

				local storedID = stored.UniqueID;
				activity.storage.storeClone(activity, stored);

				local presets, classes, modules = activity.units.getInventory(activity, activity.storage.findClone(activity, storedID));

				for i = activity.constants.MaxStoredActorInventory + 1, #presets do
					local item = activity.storage.takeCloneItem(activity, storedID, presets[i], modules[i]);

					if item then
						if activity.storage.countUsedStorageInArray(activity.storageItems) < activity.playerVessel.storageCapacity then
							activity.storage.putItemToStorageArray(activity.storageItems, presets[i], classes[i], modules[i]);
							activity.storage.storeItem(activity, item);
						else
							item.Pos = self.inputPos;
							MovableMan:AddMO(item);
						end
					end
				end

				activity.storageItems, activity.storageFilters = activity.storage.getStorageArray(activity, true);
				activity.clones = activity.storage.getClonesArray(activity);

				self.inputTimer = nil;
			elseif showIdle then
				local text = "Store in " .. math.ceil(self.inputTimer:LeftTillSimTimeLimitS());
				activity:AddObjectivePoint(text, foundActor.EyePos + Vector(0, -10), Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		else
			self.inputTimer = nil;
		end
	end
end

return ClonesPanel;
