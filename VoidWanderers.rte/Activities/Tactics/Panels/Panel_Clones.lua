local ClonesPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ClonesPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ClonesPanel:Create()
	local activity = self.activity;
	local x, y;

	x = tonumber(activity.SceneConfig["ClonesControlPanelX"]);
	y = tonumber(activity.SceneConfig["ClonesControlPanelY"]);

	if x ~= nil and y ~= nil then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end

	x = tonumber(activity.SceneConfig["ClonesDeployX"])
	y = tonumber(activity.SceneConfig["ClonesDeployY"]);

	if x ~= nil and y ~= nil then
		self.deployPos = Vector(x, y);
	else
		self.deployPos = nil;
	end

	x = tonumber(activity.SceneConfig["ClonesInputX"]);
	y = tonumber(activity.SceneConfig["ClonesInputY"]);

	if x ~= nil and y ~= nil then
		self.inputPos = Vector(x, y);
	else
		self.inputPos = nil;
	end

	if self.pos ~= nil then

		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Clones Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		if not panelActor then
			panelActor = CreateActor("Clones Control Panel");
			panelActor.Pos = self.pos;
			panelActor.Team = activity.constants.PlayerTeam;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	-- Init variables
	self.modes = {
		SELL = 0,
		CLONES = 1,
		INVENTORY = 2,
		STORAGE = 3
	};
	self.mode = self.modes.CLONES;

	self.inputDelay = 3;
	self.inputRange = 35;

	self.messageTime = -1;
	self.messagePeriod = 3;
	self.messageText = "";

	self.selectedClone = 1;
	self.inventorySelectedItem = 1;
	self.storageSelectedItem = 1;

	self.linesPerPage = 10;
	self.modeTexts = {};
	self.modeHelpTexts = {};

	local texts = {};
	texts[self.modes.SELL] = "DISCARD";
	texts[self.modes.CLONES] = "CLONES";
	texts[self.modes.INVENTORY] = "INVENTORY";
	texts[self.modes.STORAGE] = "STORAGE";
	self.modeTexts = texts;

	local texts = {};
	texts[self.modes.SELL] = "L/R/U/D - Select, FIRE - Discard, P/N - Inventory";
	texts[self.modes.CLONES] = "L/R/U/D - Select, FIRE - Deploy, P/N - Inventory";
	texts[self.modes.INVENTORY] = "L/R/U/D - Select, FIRE - Deposit";
	texts[self.modes.STORAGE] = "L/R/U/D - Select, FIRE - Withdraw";
	self.modeHelpTexts = texts;

	activity.Clones = activity.storage.getClonesArray(activity)
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ClonesPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Clones Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ClonesPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local showIdle = true;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local act = activity:GetControlledActor(player);

		if act and MovableMan:IsActor(act) and act.PresetName == "Clones Control Panel" then
			showIdle = false;

			local pos = Vector(act.Pos.X, act.Pos.Y);
			local mode = self.mode;

			-- Process direct input
			local cont = activity:GetPlayerController(player);
			
			local up = false;
			local down = false;
			local left = false;
			local right = false;

			local prev = false;
			local next = false;

			if cont:IsState(Controller.PRESS_UP) then
				activity.HoldTimer[player + 1]:Reset();
				up = true;
			end

			if cont:IsState(Controller.PRESS_DOWN) then
				activity.HoldTimer[player + 1]:Reset();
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

			if activity.HoldTimer[player + 1]:IsPastSimMS(activity.constants.KeyRepeatDelay) then
				activity.HoldTimer[player + 1]:Reset();

				if cont:IsState(Controller.HOLD_UP) then
					up = true;
				end

				if cont:IsState(Controller.HOLD_DOWN) then
					down = true;
				end
			end

			-- Find bounds for panel modes useable
			local leftBound = self.modes.SELL;
			local rightBound = self.modes.STORAGE;

			if activity.GS["Mode"] == "Assault" then
				leftBound = self.modes.CLONES;
			end

			if #activity.Clones <= 0 then
				rightBound = self.modes.CLONES;
			end

			-- Process mode switching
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

			-- Set up default panel displays and UI info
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

			local isBlackMarket = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.BLACKMARKET);
			local isTradeStar = activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.TRADESTAR);
			local isSelling = isTradeStar or isBlackMarket;

			-- Sell mode ui effects
			if isDiscarding then
				menuPalette = activity.drawing.menuDeniedIdle;
				highBarPalette = activity.drawing.menuDeniedIdle;
				lowBarPalette = activity.drawing.menuDeniedIdle;
			end

			activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X + 0, pos.Y + 70, menuPalette);
			activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X + 1, pos.Y - 70, pos.X + 140, pos.Y + 70, menuPalette);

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
					cloneSelected = #activity.Clones;
				end

				if cloneSelected > #activity.Clones then
					cloneSelected = 1;
				end

				local cloneValues = {};
				local cloneInventoryValues = {};
				local cloneIndividualValues = {};
				local sellCoeff = isBlackMarket and math.sqrt(activity.constants.SellPriceCoeff) or activity.constants.SellPriceCoeff;

				if isSelling then
					for i = 1, #activity.Clones do
						local clone = activity.Clones[i];
						local faction, index = activity.factions.findActorInFactions(activity, clone.Preset, clone.Class or "AHuman");
						local factionValues = activity.registry.ActPrices[faction] or {};
						local value = factionValues[index] or activity.constants.UnknownActorPrice;
						value = value * (1 + (clone.Prestige or 0) + (clone.XP or 0) / 1000);
						table.insert(cloneIndividualValues, math.floor(value * sellCoeff));
						local itemValues = {};

						for i = 1, #clone.Items do
							local item = clone.Items[i];
							local faction, index = activity.factions.findItemInFactions(activity, item.Preset, item.Class or "HDFirearm");
							local factionValues = activity.registry.ItmPrices[faction] or {};
							local price = factionValues[index] or activity.constants.UnknownItemPrice;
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

						table.remove(activity.Clones, cloneSelected);
						table.remove(cloneValues, cloneSelected);
						table.remove(cloneInventoryValues, cloneSelected);

						-- Update game state data
						activity.storage.setClonesArray(activity, activity.Clones);

						if cloneSelected > #activity.Clones then
							cloneSelected = #activity.Clones;
						end
					end
				end

				-- Print clone storage capacity
				highBarRightText = "Life support usage: " .. activity.units.countActors(activity.constants.PlayerTeam) .. "/" .. activity.GS["PlayerVesselLifeSupport"];

				local clone = activity.Clones[cloneSelected];

				local lineOffset = topOfPage;
				local text = "Capacity: ";
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0);
				local text = activity.storage.countUsedClonesInArray(activity.Clones) .. "/" .. activity.GS["PlayerVesselClonesCapacity"];
				activity.drawing.drawString(text, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
				lineOffset = lineOffset + 22;

				-- Draw clones list
				local listStart = cloneSelected - (cloneSelected - 1) % itemsPerPage;

				for i = listStart, listStart + itemsPerPage - 1 do
					local clone = activity.Clones[i];

					if clone then
						local name = activity.Clones[i].Name ~= "" and activity.Clones[i].Name or activity.Clones[i].Preset;
						local prefix = i == cloneSelected and "> " or "";
						activity.drawing.drawString(prefix .. name, pos + Vector(-138, lineOffset), 135, 11);
						
						if isSelling then
							local prefix = "\198 " .. tostring(cloneValues[i]) .. " oz";
							activity.drawing.drawString(prefix, pos + Vector(-2, lineOffset), 135, 11, false, nil, 2);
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
					local rank = 0;

					if xp > 0 then
						local showRank = #activity.units.ranks;

						for rank = 1, #activity.units.ranks do
							if xp < activity.units.ranks[rank] then
								showRank = rank - 1;
								break;
							end
						end

						rank = showRank;
					end

					if rank ~= 0 or prestige ~= 0 then
						activity.drawing.drawRankIcon(Activity.PLAYER_NONE, pos + Vector(9, lineOffset + 9), rank, prestige);
					end

					local text;
					text = name;
					activity.drawing.drawString(text, pos + Vector(94, lineOffset), 135, 11, nil, nil, 1);
					lineOffset = lineOffset + 16;
					text = "Inventory: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
					text = "Rank: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = tostring(rank);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
					text = "Prestige: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = tostring(prestige);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					local bodyCenter = pos + Vector(26, -40);
					local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanTorsoSymbol.png";
					PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter, path, 0, false, false);

					if head then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanHeadSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(0, -18), path, 0, false, false);
					end

					if fgArm then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanFGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(-12, -5), path, 0, false, false);
					end

					if bgArm then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanBGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(12, -5), path, 0, false, false);
					end

					if fgLeg then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanFGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(-5, 14), path, 0, false, false);
					end

					if bgLeg then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanBGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(5, 14), path, 0, false, false);
					end

					local listings = cloneInventoryValues[cloneSelected];
					if #clone.Items > 0 then
						local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

						for i = listStart, listStart + itemsPerPage - 1 do
							local item = clone.Items[i];

							if item then
								activity.drawing.drawString(item.Preset, pos + Vector(4, lineOffset), 135, 11, true, nil, 0);
							
								if isSelling then
									activity.drawing.drawString("\213 " .. listings[i] .. " oz", pos + Vector(138, lineOffset), 135, 11, true, nil, 2);
								end

								lineOffset = lineOffset + 8;
							end
						end
					else
						activity.drawing.drawString("-- NO ITEMS --", pos + Vector(70, (lineOffset - topOfPage) / 2), 135, 11, true, nil, 1, 1);
					end

					self.inventorySelectedItem = itemSelected;
				else
					activity.drawing.drawString("-- NO CLONES --", pos + Vector(70, 0), 135, 11, nil, nil, 1, 1);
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
					cloneSelected = #activity.Clones;
				end

				if cloneSelected > #activity.Clones then
					cloneSelected = 1;
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					if #activity.Clones ~= 0 then
						if activity.units.countActors(activity.constants.PlayerTeam) < tonumber(activity.GS["PlayerVesselLifeSupport"]) then
							local clone = activity.Clones[cloneSelected];

							local limbData = {};

							for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
								limbData[limbName] = clone[limbName];
							end

							local actor = activity.spawning.makeActor(activity,
								clone.Class,
								clone.Preset,
								clone.Module,
								clone.XP,
								clone.Identity,
								clone.Player,
								clone.Prestige,
								clone.Name,
								limbData
							);

							if actor ~= nil then
								actor.Team = activity.constants.PlayerTeam;
								actor.AIMode = Actor.AIMODE_SENTRY;

								for i = 1, #clone.Items do
									local item = clone.Items[i];
									local item = activity.spawning.makeItem(item.Class, item.Preset, item.Module);

									if item ~= nil then
										if item:HasScript(activity.constants.ModuleName .. "/Devices/Prosthetics/Limb.lua") and activity.units.attemptReplaceLimb(actor, item) then
											DeleteEntity(item);
										else
											actor:AddInventoryItem(item);
										end
									else
										self.messageTime = tonumber(activity.GS["Time"]);
										self.messageText = "Can't create item. Very bad.";
									end
								end

								if IsAHuman(actor) and ToAHuman(actor).Head == nil then
									actor.DeathSound = nil;
									actor.Status = Actor.DEAD;
								end

								actor.Pos = self.deployPos or self.pos;
								actor.RestThreshold = -1;
								MovableMan:AddActor(actor);
								activity.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
								table.remove(activity.Clones, cloneSelected);
								activity.storage.setClonesArray(activity, activity.Clones);

								if cloneSelected < 1 then
									cloneSelected = #activity.Clones;
								end

								if cloneSelected > #activity.Clones then
									cloneSelected = 1;
								end
							else
								self.messageTime = tonumber(activity.GS["Time"]);
								self.messageText = "Actor could not be created. Very bad.";
							end
						else
							self.messageTime = tonumber(activity.GS["Time"]);
							self.messageText = "Too many units. Upgrade life support.";
						end
					else
						self.messageTime = tonumber(activity.GS["Time"]);
						self.messageText = "Clone storage is empty.";
					end
				end

				-- Change panel text to show life support capacity
				highBarRightText = "Life support usage: " .. activity.units.countActors(activity.constants.PlayerTeam) .. "/" .. activity.GS["PlayerVesselLifeSupport"];

				local clone = activity.Clones[cloneSelected];

				local clonesPerPage = self.linesPerPage;
				local listStart = cloneSelected - (cloneSelected - 1) % clonesPerPage;
				
				local lineOffset = topOfPage;
				local text = "Capacity: ";
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0);
				local text = activity.storage.countUsedClonesInArray(activity.Clones) .. "/" .. activity.GS["PlayerVesselClonesCapacity"];
				activity.drawing.drawString(text, pos + Vector(-2, lineOffset), 135, 11, nil, nil, 2);
				lineOffset = lineOffset + 22;

				-- Draw clones list
				for i = listStart, listStart + clonesPerPage - 1 do
					local clone = activity.Clones[i];

					if clone then
						local name = activity.Clones[i].Name ~= "" and activity.Clones[i].Name or activity.Clones[i].Preset;
						local prefix = i == cloneSelected and "> " or "";
						activity.drawing.drawString(prefix .. name, pos + Vector(-138, lineOffset), 135, 11);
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
					local rank = 0;

					if xp > 0 then
						local showRank = #activity.units.ranks;

						for rank = 1, #activity.units.ranks do
							if xp < activity.units.ranks[rank] then
								showRank = rank - 1;
								break;
							end
						end

						rank = showRank;
					end

					if rank ~= 0 or prestige ~= 0 then
						activity.drawing.drawRankIcon(Activity.PLAYER_NONE, pos + Vector(9, lineOffset + 9), rank, prestige);
					end

					local text;
					text = name;
					activity.drawing.drawString(text, pos + Vector(94, lineOffset), 135, 11, nil, nil, 1);
					lineOffset = lineOffset + 16;
					text = "Inventory: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
					text = "Rank: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = tostring(rank);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 11;
					text = "Prestige: ";
					activity.drawing.drawString(text, pos + Vector(50, lineOffset), 135, 11, nil, nil, 0);
					text = tostring(prestige);
					activity.drawing.drawString(text, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					local bodyCenter = pos + Vector(26, -40);
					local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanTorsoSymbol.png";
					PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter, path, 0, false, false);

					if head then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanHeadSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(0, -18), path, 0, false, false);
					end

					if fgArm then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanFGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(-12, -5), path, 0, false, false);
					end

					if bgArm then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanBGArmSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(12, -5), path, 0, false, false);
					end

					if fgLeg then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanFGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(-5, 14), path, 0, false, false);
					end

					if bgLeg then
						local path = "Mods/VoidWanderers.rte/GUIs/Generic/HumanBGLegSymbol.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, bodyCenter + Vector(5, 14), path, 0, false, false);
					end

					if #clone.Items > 0 then
						local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;

						for i = listStart, listStart + itemsPerPage - 1 do
							local item = clone.Items[i];

							if item then
								activity.drawing.drawString(clone.Items[i].Preset, pos + Vector(4, lineOffset), 135, 11, true, nil, 0);
								lineOffset = lineOffset + 8;
							end
						end
					else
						activity.drawing.drawString("-- NO ITEMS --", pos + Vector(70, (lineOffset - topOfPage) / 2), 135, 11, true, nil, 1, 1);
					end

					self.inventorySelectedItem = itemSelected;
				else
					activity.drawing.drawString("-- NO CLONES --", pos + Vector(70, 0), 135, 11, nil, nil, 1, 1);
				end

				self.selectedClone = cloneSelected;
			elseif isBrowsingInventory then
				local itemSelected = self.inventorySelectedItem;
				local clone = activity.Clones[self.selectedClone];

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
					local storageFull = activity.storage.countUsedStorageInArray(activity.StorageItems) >= tonumber(activity.GS.PlayerVesselStorageCapacity);

					if not storageFull then
						if #clone.Items > 0 then
							activity.storage.putItemToStorageArray(activity.StorageItems, item.Preset, item.Class, item.Module);
							activity.storage.setStorageArray(activity, activity.StorageItems);

							activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);
							table.remove(clone.Items, itemSelected);
							activity.storage.setClonesArray(activity, activity.Clones);

							itemSelected = math.min(#clone.Items, itemSelected);
						else
							self.messageText = "Clone has no items!";
							self.messageTime = tonumber(activity.GS["Time"]);
						end
					else
						self.messageText = "Item storage full!";
						self.messageTime = tonumber(activity.GS["Time"]);
					end
				end

				local lineOffset = topOfPage;

				local name = clone.Name ~= "" and clone.Name or clone.Preset;
				local text = name .. ": " .. #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11);
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.linesPerPage;
				local listStart = itemSelected - (itemSelected - 1) % itemsPerPage;
				
				for i = listStart, listStart + itemsPerPage - 1 do
					local item = clone.Items[i];

					if item then
						local prefix = self.inventorySelectedItem == i and "> " or "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;
					end
				end

				local lineOffset = topOfPage;

				local text = "Storage: " .. activity.storage.countUsedStorageInArray(activity.StorageItems) .. "/" .. tonumber(activity.GS.PlayerVesselStorageCapacity);
				activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11);
				lineOffset = lineOffset + 22;
				
				local itemsPerPage = self.linesPerPage;
				local liststart = self.storageSelectedItem - (self.storageSelectedItem - 1) % itemsPerPage;

				for i = liststart, liststart + itemsPerPage - 1 do
					local item = activity.StorageItems[i];

					if item then
						activity.drawing.drawString(item.Preset, pos + Vector(4, lineOffset), 135, 11, nil, nil, 0)
						activity.drawing.drawString(tostring(item.Count), pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
						lineOffset = lineOffset + 11;
					end
				end

				self.inventorySelectedItem = itemSelected;
			elseif isBrowsingStorage then
				local itemSelected = self.storageSelectedItem;
				local clone = activity.Clones[self.selectedClone];

				if up then
					itemSelected = itemSelected - 1;
				end

				if down then
					itemSelected = itemSelected + 1;
				end

				if itemSelected > #activity.StorageItems then
					itemSelected = 1;
				end

				if itemSelected < 1 then
					itemSelected = #activity.StorageItems;
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					local fullInventory = #clone.Items >= activity.constants.MaxStoredActorInventory;

					if #activity.StorageItems > 0 then
						if not fullInventory then
							local item = activity.StorageItems[itemSelected];
							item.Count = item.Count - 1;

							local newItem = {};
							newItem.Preset = item.Preset;
							newItem.Class = item.Class;
							newItem.Module = item.Module;
							table.insert(clone.Items, newItem);

							activity.storage.setClonesArray(activity, activity.Clones);
							activity.storage.setStorageArray(activity, activity.StorageItems);

							if item.Count == 0 then
								activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);
							end

							itemSelected = math.min(#activity.StorageItems, itemSelected);
						else
							self.messageText = "Clone has no inventory space left.";
							self.messageTime = tonumber(activity.GS["Time"]);
						end
					else
						self.messageText = "No items in storage.";
						self.messageTime = tonumber(activity.GS["Time"]);
					end
				end

				local lineOffset = topOfPage;

				local name = clone.Name ~= "" and clone.Name or clone.Preset;

				local text = name .. ": " .. #clone.Items .. "/" .. activity.constants.MaxStoredActorInventory;
				activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11);
				lineOffset = lineOffset + 22;

				local itemsPerPage = self.linesPerPage;
				local listStart = self.inventorySelectedItem - (self.inventorySelectedItem - 1) % itemsPerPage;
				
				for i = listStart, listStart + itemsPerPage - 1 do
					local item = clone.Items[i];

					if item then
						local prefix = "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;
					end
				end

				local lineOffset = topOfPage;

				local text = "Storage: " .. activity.storage.countUsedStorageInArray(activity.StorageItems) .. "/" .. tonumber(activity.GS.PlayerVesselStorageCapacity);
				activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11);
				lineOffset = lineOffset + 22;
				
				local itemsPerPage = self.linesPerPage;
				local liststart = self.storageSelectedItem - (self.storageSelectedItem - 1) % itemsPerPage;

				-- Draw items list
				for i = liststart, liststart + itemsPerPage - 1 do
					local item = activity.StorageItems[i];

					if item then
						local prefix = self.storageSelectedItem == i and "> " or "";
						local text = prefix .. item.Preset;
						activity.drawing.drawString(text, pos + Vector(4, lineOffset), 135, 11, nil, nil, 0)
						activity.drawing.drawString(tostring(item.Count), pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
						lineOffset = lineOffset + 11;
					end
				end

				self.storageSelectedItem = itemSelected;
			end

			if self.messageText then
				if tonumber(activity.GS["Time"]) <= self.messageTime + self.messagePeriod then
					lowBarPalette = activity.drawing.menuDeniedIdle;
					lowBarCenterText = self.messageText;
				end
			end
			
			activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 84, pos.X + 140, pos.Y - 71, highBarPalette);
			activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 71, pos.X + 140, pos.Y + 84, lowBarPalette);

			activity.drawing.drawString(highBarLeftText, pos + Vector(-138, -77), 276, 11, nil, nil, 0, 1);
			activity.drawing.drawString(highBarCenterText, pos + Vector(0, -77), 276, 11, nil, nil, 1, 1);
			activity.drawing.drawString(highBarRightText, pos + Vector(138, -77), 276, 11, nil, nil, 2, 1);

			activity.drawing.drawString(lowBarCenterText, pos + Vector(0, 78), 276, 11, nil, nil, 1, 1);

			self.mode = mode;
		end
	end
	
	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Clones.png";
		PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(player, pos, path, 0, false, false) });

		local text = "Capacity: " .. activity.storage.countUsedClonesInArray(activity.Clones) .. "/" .. activity.GS["PlayerVesselClonesCapacity"];
		activity.drawing.drawString(text, pos + Vector(0, -40), 100, 11, nil, nil, 1);
	end

	-- Process clones input
	if
		self.inputPos ~= nil
		and panelActor ~= nil
		and activity.GS["Mode"] == "Vessel"
		and not activity.RandomEncounterAttackLaunched
	then
		local count = activity.storage.countUsedClonesInArray(activity.Clones)
		local toResetTimer = true
		
		if count < tonumber(activity.GS["PlayerVesselClonesCapacity"]) then
			local foundActor = false

			-- Search for body and put it in storage
			for actor in MovableMan:GetMOsInRadius(self.inputPos, self.inputRange, Activity.NOTEAM, true) do
				if IsActor(actor) and actor.Team == activity.constants.PlayerTeam then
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

					if not moving and actor.PresetName ~= "Clones Control Panel" and not activity.units.isAnyBrain(actor) then
						toResetTimer = false

						if actorDead then
							actor.Vel = actor.Vel * 0.95 + Vector(0, -0.01) - (actor.Pos - self.inputPos) / 200
						end

						if self.lastDetectedBodyTime ~= nil then
							-- Put clone to storage
							if
								tonumber(activity.GS["Time"]) >= self.lastDetectedBodyTime + self.inputDelay
								and activity.storage.countUsedClonesInArray(activity.Clones)
									< tonumber(activity.GS["PlayerVesselClonesCapacity"])
							then
								local c = #activity.Clones + 1;

								local clone = {};
								clone.Preset = actor.PresetName;
								clone.Class = actor.ClassName;
								clone.Module = actor.ModuleName;
								clone.XP = actor:GetNumberValue("VW_XP");
								clone.Identity = actor:GetNumberValue("Identity");
								clone.Player = actor:GetNumberValue("VW_BrainOfPlayer");
								clone.Prestige = actor:GetNumberValue("VW_Prestige");
								clone.Name = actor:GetStringValue("VW_Name");

								for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
									clone[limbName] = activity.units.getLimbData(actor, limbName);
								end

								-- Store inventory
								local inv, cls, mdl = activity.units.getInventory(activity, actor)

								clone.Items = {}

								for i = 1, #inv do
									-- First store items in clone storage
									if i <= activity.constants.MaxStoredActorInventory then
										clone.Items[i] = {}
										clone.Items[i].Preset = inv[i]
										clone.Items[i].Class = cls[i]
										clone.Items[i].Module = mdl[i]
									else
										-- Try to store other items in items storage
										-- If we have free space add items to storage, spawn nearby otherwise
										if
											activity.storage.countUsedStorageInArray(activity.StorageItems)
											< tonumber(activity.GS["PlayerVesselStorageCapacity"])
										then
											-- Put item to storage array
											activity.storage.putItemToStorageArray(activity.StorageItems, inv[i], cls[i], mdl[i])

											-- Store everything
											activity.storage.setStorageArray(activity, activity.StorageItems)

											-- Refresh storage items array and filters
											activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true)
										else
											local itm = activity.spawning.makeItem(cls[i], inv[i], mdl[i])
											if itm ~= nil then
												itm.Pos = self.inputPos
												MovableMan:AddItem(itm)
											end
										end
									end
								end

								table.insert(activity.Clones, clone);

								if actor:IsPlayerControlled() then
									activity:SwitchToActor(panelActor, controller.Player, activity.constants.PlayerTeam);
								end

								if actor.GoldCarried > 0 then
									activity.economy.changePlayerGold(activity, actor.GoldCarried);
								end

								actor.ToDelete = true;

								-- Store everything
								activity.storage.setClonesArray(activity, activity.Clones);

								-- Refresh storage items array and filters
								activity.Clones = activity.storage.getClonesArray(activity);

								self.lastDetectedBodyTime = nil;
							end

							foundActor = actor;
						else
							self.lastDetectedBodyTime = tonumber(activity.GS["Time"]);
						end
					end
				end
			end

			if showIdle then
				if foundActor and self.lastDetectedBodyTime ~= nil then
					local text = "Store in " .. self.lastDetectedBodyTime + self.inputDelay - tonumber(activity.GS["Time"]);
					activity:AddObjectivePoint(text, foundActor.EyePos + Vector(0, -10), activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
				end
			end
		else
			toResetTimer = true;
		end

		if toResetTimer then
			self.lastDetectedBodyTime = nil;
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
return ClonesPanel;
