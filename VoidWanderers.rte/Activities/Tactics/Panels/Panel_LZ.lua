local LZPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function LZPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function LZPanel:Create()
	local activity = self.activity;
	local brainsAbsent = activity.GS["BrainsOnMission"] == "False";

	-- Find suitable LZs
	local lzs = activity.missionPoints.getPointsArray(activity.Pts, "Deploy", activity.MissionDeploySet, "PlayerLZ");
	self.positions = activity.selection.randomSampleOfList(lzs, Activity.MAXPLAYERCOUNT);

	self.actors = {};
	self.pressTimes = {};

	self.itemsPerPage = 3;

	self.modes = { RETURN = 0, BOMB = 1 };
	self.selectedModes = {};
	self.selectedItem = 1;

	local tick = 0;

	for actor in MovableMan.AddedActors do
		if actor.PresetName == "LZ Control Panel" then
			if brainsAbsent then
				self.actors[tick + 1] = MOHandle(actor);
				self.positions[tick + 1] = actor.Pos;
				activity:SetPlayerBrain(actor, tick);
				tick = tick + 1;
			else
				self.actors[1] = MOHandle(actor);
				self.positions[1] = actor.Pos;
				break;
			end
		end
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if not self.actors[player + 1] then
			if (brainsAbsent and activity:PlayerActive(player) and activity:PlayerHuman(player)) or (not brainsAbsent and player == Activity.PLAYER_1) then
				local panelActor = CreateActor("LZ Control Panel");

				if panelActor ~= nil then
					panelActor.Pos = self.positions[player + 1];
					panelActor.Team = activity.constants.PlayerTeam;
					MovableMan:AddActor(panelActor);
					panelActor:SetNumberValue("VW_PanelNumber", player + 1);
					self.actors[player + 1] = MOHandle(panelActor);

					if brainsAbsent then
						activity:SetPlayerBrain(panelActor, player);
						activity:SwitchToActor(panelActor, player, activity.constants.PlayerTeam);
					end
				end
			end
		end

		self.selectedModes[player + 1] = self.modes.RETURN;
	end
	
	local zoneLeft = Vector(math.min(self.positions[1].X, self.positions[4].X), math.min(self.positions[1].Y, self.positions[4].Y));
	local zoneRight = Vector(math.max(self.positions[1].X, self.positions[4].X), math.max(self.positions[1].Y, self.positions[4].Y));
	local screenDim = Vector(FrameMan.PlayerScreenWidth, FrameMan.PlayerScreenHeight);
	self.box = Box(zoneLeft + screenDim * -0.5, zoneRight + screenDim * 0.5);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function LZPanel:IsInProximity(pos)
	local isWithinProximity = false;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self.positions[player + 1] then
			local dist = SceneMan:ShortestDistance(self.positions[player + 1], pos, true);
			local isInProximityX = math.abs(dist.X) < FrameMan.PlayerScreenWidth * 0.5;
			local isInProximityY = math.abs(dist.Y) < FrameMan.PlayerScreenHeight * 0.5;
			local isUnobstructed = SceneMan:CastStrengthSumRay(self.positions[player + 1], pos, 10, rte.grassID) < 500;

			isWithinProximity = isWithinProximity or (isInProximityX and isInProximityY and isUnobstructed);
		end
	end

	return isWithinProximity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function LZPanel:Destroy()
	for _, handle in pairs(self.actors or {}) do
		local panelActor = handle:actor();

		if panelActor then
			panelActor.ToDelete = true;
		end
	end

	self.actors = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function LZPanel:Update()
	local activity = self.activity;
	local bombs = activity.panels.bombs;

	if self.actors == nil or activity.ActivityState == Activity.OVER then
		return;
	end

	bombs:Update();

	local controlled = { false, false, false, false };

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local act = activity:GetControlledActor(player);
		
		if act and MovableMan:IsActor(act) and act.PresetName == "LZ Control Panel" then
			controlled[act:GetNumberValue("VW_PanelNumber")] = true;
		end
	end
	
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local panelActor = self.actors[player + 1] and self.actors[player + 1]:actor();

		if (not controlled[player + 1]) and panelActor then
			PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, panelActor.Pos, "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_LZ.png", 0, false, false) });
		end
	end
	
	local anypanelselected = false;
	local totalGoldCarried = 0;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local act = activity:GetControlledActor(player);

		if act and MovableMan:IsActor(act) and act.PresetName == "LZ Control Panel" then
			local cont = activity:GetPlayerController(player);
			local pos = act.Pos;
			local selectedpanel = 1;
			anypanelselected = true;

			if cont:IsState(Controller.PRESS_LEFT) then
				self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
					- 1;

				if self.selectedModes[selectedpanel] < self.modes.RETURN then
					self.selectedModes[selectedpanel] = self.modes.BOMB;
				end

				if self.selectedModes[selectedpanel] == self.modes.BOMB then
					if
						bombs.inBombMode
						or activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.NOBOMBS)
					then
						self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
							- 1;
					end
				end
			end

			if cont:IsState(Controller.PRESS_RIGHT) then
				self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
					+ 1;

				if self.selectedModes[selectedpanel] == self.modes.BOMB then
					if
						bombs.inBombMode
						or activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.NOBOMBS)
					then
						self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
							+ 1;
					end
				end

				if self.selectedModes[selectedpanel] > self.modes.BOMB then
					self.selectedModes[selectedpanel] = self.modes.RETURN;
				end
			end

			if self.selectedModes[selectedpanel] == self.modes.RETURN then
				local safeUnits = {};
				local unsafeUnits = {};
				local enemyPos = {};
				local brainUnsafe = 0;
				local isSafe = false;

				for actor in MovableMan.Actors do
					if
						(actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
						and actor.Team ~= Activity.NOTEAM
					then
						if actor.Team ~= activity.constants.PlayerTeam then
							enemyPos[#enemyPos + 1] = actor.Pos;
						elseif not activity.units.isAlly(actor) and actor.PresetName ~= "LZ Control Panel" then
							if self:IsInProximity(actor.Pos) then
								safeUnits[#safeUnits + 1] = actor;
							else
								unsafeUnits[#unsafeUnits + 1] = actor;
								if activity.units.isAnyBrain(actor) then
									brainUnsafe = brainUnsafe + 1;
								end
							end
						end
					end
				end

				for actor in MovableMan:GetMOsInBox(self.box, Activity.NOTEAM, true) do
					if
						(actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
						and actor.Team == activity.constants.PlayerTeam
						and ToActor(actor):IsDead()
						and not activity.units.isAlly(ToActor(actor))
						and self:IsInProximity(actor.Pos)
					then
						safeUnits[#safeUnits + 1] = ToActor(actor);
					end
				end

				local items = {};

				for item in MovableMan.Items do
					if
						self:IsInProximity(item.Pos)
						and IsHeldDevice(item)
						and not ToHeldDevice(item).UnPickupable
					then
						items[#items + 1] = item;
					end
				end

				local friends = #safeUnits + #unsafeUnits;

				if #enemyPos == 0 or friends / 4 > #enemyPos then
					isSafe = true;
				end

				for returningUnits = 1, #safeUnits do
					local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
					part.Pos = safeUnits[returningUnits].Pos
						+ Vector(0, safeUnits[returningUnits].IndividualRadius * 0.5)
						+ Vector(safeUnits[returningUnits].IndividualRadius * RangeRand(0, 1.25), 0):RadRotate(
							RangeRand(-math.pi, math.pi)
						);
					MovableMan:AddParticle(part);
					if math.floor(safeUnits[returningUnits].Age / TimerMan.DeltaTimeMS) % 60 == 0 then
						safeUnits[returningUnits]:FlashWhite(50);
					end
				end

				if isSafe then
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 80, pos.Y - 24, pos.X + 80, pos.Y + 24, activity.drawing.menuNormalIdle);
					local storageCapacity = tonumber(activity.GS["PlayerVesselStorageCapacity"])
						- activity.storage.countUsedStorageInArray(activity.storage.getStorageArray(activity, false));

					for returningUnits = 1, #items do
						if returningUnits <= storageCapacity then
							local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
							part.Pos = items[returningUnits].Pos
								+ Vector(items[returningUnits].Radius * math.random(), 0):RadRotate(RangeRand(-math.pi, math.pi));
							MovableMan:AddParticle(part);
						else
							break;
						end
					end

					for returningUnits = 1, #unsafeUnits do
						local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
						part.Pos = unsafeUnits[returningUnits].Pos
							+ Vector(0, unsafeUnits[returningUnits].IndividualRadius)
							+ Vector(unsafeUnits[returningUnits].IndividualRadius * RangeRand(0, 1.25), 0):RadRotate(
								RangeRand(-math.pi, math.pi)
							);
						MovableMan:AddParticle(part);
						if math.floor(unsafeUnits[returningUnits].Age / TimerMan.DeltaTimeMS) % 60 == 0 then
							unsafeUnits[returningUnits]:FlashWhite(50);
						end
					end
				else
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 80, pos.Y - 24, pos.X + 80, pos.Y + 24, activity.drawing.menuDeniedIdle);
					if tonumber(activity.GS["Time"]) % 2 == 0 then
						for returningUnits = 1, #enemyPos do
							activity:AddObjectivePoint("HOSTILE", enemyPos[returningUnits] + Vector(0, -30), activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
						end
					else
						for returningUnits = 1, #unsafeUnits do
							activity:AddObjectivePoint("ABANDONED", unsafeUnits[returningUnits].Pos + Vector(0, -40), activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
						end
					end
				end

				local text = "";

				if brainUnsafe <= 0 or isSafe then
					if cont:IsState(Controller.WEAPON_FIRE) then
						if self.pressTimes[player + 1] == nil then
							self.pressTimes[player + 1] = tonumber(activity.GS["Time"]);
						end

						text = text .. "RETURN IN T-" .. tostring(self.pressTimes[player + 1] + activity.constants.TeamReturnDelay - tonumber(activity.GS["Time"]));

						if self.pressTimes[player + 1] + activity.constants.TeamReturnDelay <= tonumber(activity.GS["Time"]) then
							local actors = {};

							for actor in MovableMan.Actors do
								if
									actor.Team == activity.constants.PlayerTeam
									and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
									and actor.PresetName ~= "LZ Control Panel"
									and not activity.units.isAlly(actor)
									and (isSafe or self:IsInProximity(actor.Pos))
								then
									table.insert(actors, actor);
								end
							end

							for actor in MovableMan:GetMOsInBox(self.box, Activity.NOTEAM, true) do
								if
									(actor.Team == activity.constants.PlayerTeam and (not actor:NumberValueExists("VW_CarryingTeam") or actor:GetNumberValue("VW_CarryingTeam") == activity.constants.PlayerTeam))
									and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
									and ToActor(actor):IsDead()
									and not activity.units.isAlly(ToActor(actor))
									and self:IsInProximity(actor.Pos)
								then
									table.insert(actors, ToActor(actor));
								end
							end
		
							local totalGoldCarried = 0;

							for _, actor in pairs(actors) do
								if actor.GoldCarried > 0 then
									totalGoldCarried = totalGoldCarried + actor.GoldCarried;
									actor.GoldCarried = 0;
								end
							end

							if isSafe then
								local storage = activity.storage.getStorageArray(activity, false);
								local items = {};

								for item in MovableMan.Items do
									if
										self:IsInProximity(item.Pos)
										and IsHeldDevice(item)
										and not ToHeldDevice(item).UnPickupable
									then
										items[#items + 1] = item;
									end
								end

								for _, item in pairs(items) do
									if activity.storage.countUsedStorageInArray(storage) < tonumber(activity.GS["PlayerVesselStorageCapacity"]) then
										activity.storage.putItemToStorageArray(storage, item.PresetName, item.ClassName, item.ModuleName);
										activity.storage.storeSceneItem(activity, item);
									else
										break;
									end
								end

								if #items > 0 then
									activity.reportData[#activity.reportData + 1] = tostring(#items) .. " item" .. (#items > 1 and "s" or "") .. " collected";
								end
							end

							if totalGoldCarried > 0 then
								activity.reportData[#activity.reportData + 1] = totalGoldCarried .. " oz of gold collected.";
								activity.economy.changePlayerGold(activity, totalGoldCarried);
							end

							-- Dump mission report to config to be saved
							activity.missionBoard.saveMissionReport(activity, activity.reportData);
							local scene = activity.registry.VesselScene[activity.GS["PlayerVessel"]];

							-- Set new operating mode
							activity.GS["Mode"] = "Vessel";
							activity.GS["Scene"] = scene;
							
							activity.sceneToLaunch = activity.GS["Scene"];
							activity.modeToLaunch = "Tactics";
							activity.deploymentToSerialize = actors;
							activity.onboardToSerialize = nil;

							
							if activity.mission.stage and activity.mission.stage ~= activity.constants.MissionStages.COMPLETED then
								activity.missionHandler:GiveMissionPenalties();
							end

							if activity.mission.advanceMissions then
								activity.missionBoard.generateRandomMissions(activity);
							end

							if (tonumber(activity.GS["MissionDeployedTroops"]) or 0) > #actors then
								local s = "";
								local lost = (tonumber(activity.GS["MissionDeployedTroops"]) or 0) - #actors;

								if #actors == 0 then
									activity.reportData[#activity.reportData + 1] = "ALL UNITS LOST";
								elseif lost > 1 then
									activity.reportData[#activity.reportData + 1] = lost .. " UNITS LOST";
								else
									activity.reportData[#activity.reportData + 1] = "1 UNIT LOST";
								end
							elseif (tonumber(activity.GS["MissionDeployedTroops"]) or 0) < #actors then
								local s = "";
								local recruited = #actors - (tonumber(activity.GS["MissionDeployedTroops"]) or 0);

								if recruited > 1 then
									activity.reportData[#activity.reportData + 1] = recruited .. " UNITS GAINED";
								else
									activity.reportData[#activity.reportData + 1] = "1 UNIT GAINED";
								end
							else
								activity.reportData[#activity.reportData + 1] = "NO CASUALTIES";
							end


							-- Wrap it up
							if activity.ambience and activity.ambience.destroy then
								activity.ambience:destroy(self);
							end

							if activity.mission.destroy then
								activity.mission:destroy(self);
							end

							-- Clean everything
							activity.mission = nil;
							activity.ambience = nil;

							print(collectgarbage('count'));
							collectgarbage("collect");
							print(collectgarbage('count'));
						end
					else
						text = text .. "HOLD FIRE TO RETURN";
						self.pressTimes[player + 1] = nil;
					end

					text = text .. "\n";
				end

				if #unsafeUnits > 0 and not isSafe then
					if brainUnsafe > 0 then
						text = text .. "CAN'T ABANDON BRAIN";
					else
						text = text .. "AND ABANDON " .. #unsafeUnits .. " UNIT" .. (#unsafeUnits > 1 and "S" or "");
					end
					text = text .. "\n";
				end

				if activity.mission and activity.mission.missionStatus then
					text = text .. activity.mission.missionStatus;
				end
				
				activity.drawing.drawString(text, pos, 155, 44, nil, nil, 1, 1);
			elseif self.selectedModes[selectedpanel] == self.modes.BOMB then
				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 80, pos.Y - 24, pos.X + 80, pos.Y + 24, activity.drawing.menuNormalIdle);

				local selectedItem = self.selectedItem;

				local bombStock = activity.storage.getBombsArray(activity);
				local bomb = {};
				bomb.Class = "";
				bomb.Preset = "Request orbital strike";
				bomb.Count = 0;
				table.insert(bombStock, bomb);

				bombs.inBombMode = true;

				if cont:IsState(Controller.PRESS_UP) then
					if selectedItem > 1 then
						selectedItem = selectedItem - 1;
					end
				end

				if cont:IsState(Controller.PRESS_DOWN) then
					if selectedItem < #bombStock then
						selectedItem = selectedItem + 1;
					end
				end

				if cont:IsState(Controller.PRESS_LEFT) then
					bombs.inBombMode = false;
					self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
						- 1;

					if self.selectedModes[selectedpanel] < self.modes.RETURN then
						self.selectedModes[selectedpanel] = self.modes.BOMB;
					end
				end

				if cont:IsState(Controller.PRESS_RIGHT) then
					bombs.inBombMode = false;
					self.selectedModes[selectedpanel] = self.selectedModes[selectedpanel]
						+ 1;

					if self.selectedModes[selectedpanel] > self.modes.BOMB then
						self.selectedModes[selectedpanel] = self.modes.RETURN;
					end
				end

				if activity.firePressState[player] == activity.pressStates.FRESH then
					local selectedBomb = bombStock[selectedItem];

					if selectedBomb ~= nil then
						if selectedBomb.Preset == "Request orbital strike" and #bombs.payload > 0 then
							self.selectedModes[selectedpanel] = self.modes.RETURN;
							bombs:Create();
							local bombsActor = bombs.actor and bombs.actor:actor();

							if bombsActor then
								bombStock[#bombStock] = nil;

								if bombs.lastKnownPosition == nil then
									bombsActor.Pos = Vector(pos.X, 0);
								else
									bombsActor.Pos = bombs.lastKnownPosition;
								end

								activity:SwitchToActor(bombsActor, player, activity.constants.PlayerTeam);
								return;
							end
						else
							if selectedBomb.Count > 0 and #bombs.payload < tonumber(activity.GS["PlayerVesselBombBays"]) * activity.constants.BombsPerBay then
								bombStock[selectedItem].Count = bombStock[selectedItem].Count - 1;

								local payload = {};
								payload.Preset = selectedBomb.Preset;
								payload.Class = selectedBomb.Class;
								payload.Module = selectedBomb.Module;
								table.insert(bombs.payload, payload);
							end
						end
					end
				end

				local itemsPerPage = self.itemsPerPage;
				local listStart = selectedItem - (selectedItem - 1) % itemsPerPage;
				local text = "PAYLOAD: " .. #bombs.payload .. " / " .. activity.GS["PlayerVesselBombBays"] * activity.constants.BombsPerBay;
				local lineOffset = -25;
				activity.drawing.drawString(text, pos + Vector(0, lineOffset), 155, 44, nil, nil, 1, 0);
				lineOffset = lineOffset + 11;

				for returningUnits = listStart, listStart + itemsPerPage - 1 do
					local bomb = bombStock[returningUnits];

					if bomb then
						text = (returningUnits == selectedItem and "> " or "") .. bomb.Preset;
						activity.drawing.drawString(text, pos + Vector(-70, lineOffset), 155, 11, nil, nil, 0);
						text = (returningUnits == #bombStock and "" or tostring(bomb.Count));
						activity.drawing.drawString(text, pos + Vector(70, lineOffset), 155, 11, nil, nil, 2);
						lineOffset = lineOffset + 11;
					end
				end

				self.selectedItem = selectedItem;
				table.remove(bombStock, #bombStock);
				activity.storage.setBombsArray(activity, bombStock);
			end

			PrimitiveMan:DrawTriangleFillPrimitive(Activity.PLAYER_NONE, pos + Vector(-77, 0), pos + Vector(-73, 4), pos + Vector(-73, -4), 118);
			PrimitiveMan:DrawTriangleFillPrimitive(Activity.PLAYER_NONE, pos + Vector(77, 0), pos + Vector(73, 4), pos + Vector(73, -4), 118);
		end
	end

	-- Reset panel states when they are not selected
	if not anypanelselected and bombs.actor == nil then
		bombs.inBombMode = false;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			self.selectedModes[player + 1] = self.modes.RETURN;
		end

		self.selectedItem = 1;

		if #bombs.payload > 0 then
			local bombStock = activity.storage.getBombsArray(activity);

			for returningUnits, payload in ipairs(bombs.payload) do
				local found = false;

				for j, bomb in pairs(bombStock) do
					if payload.Preset == bomb.Preset and payload.Class == bomb.Class and payload.Module == bomb.Module then
						bombStock[j].Count = bombStock[j].Count + 1;
						found = true;
						break;
					end
				end

				if not found then
					payload.Count = 1;
					table.insert(bombStock, payload);
				end
			end

			bombs.payload = {};
			activity.storage.setBombsArray(activity, bombStock);
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return LZPanel;
