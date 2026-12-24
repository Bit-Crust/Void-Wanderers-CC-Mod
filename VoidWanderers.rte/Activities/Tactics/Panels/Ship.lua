local ShipPanel = {};

function ShipPanel:Initialize(activity)
	self.activity = activity;
end

function ShipPanel:Create()
	local activity = self.activity;

	self.pos = activity.vessel:systemCenters(activity, "Ship Control Panel")[1];
	
	self.presetName = "Ship Control Panel";
	if self.pos ~= nil then
		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Ship Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		if not panelActor then
			panelActor = CreateActor(self.presetName);
			panelActor.Pos = self.pos;
			panelActor.Team = Activity.TEAM_1;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	self.modes = {
		REPORT = 0,
		LOCATION = 1,
		PLANET = 2,
		MISSIONS = 3,
		REPUTATION = 4,
		BRAIN = 5,
		UPGRADE = 6,
		SHIPYARD = 7,
	};

	self.mode = self.modes.LOCATION;
	self.dialogDefaultTime = 15000;

	self.messagePeriod = 3;

	self.selectedLocation = 1;
	self.locationsPerPage = 10;

	self.selectedPlanet = 1;
	self.planetsPerPage = 10;

	self.selectedMission = 1;
	self.missionsPerPage = 6;

	self.selectedUpgrade = 1;

	self.selectedSkillUpgrade = 1;

	self.selectedShip = 1;
	
	self.reputationPage = 1;
	self.reputationsPerPage = 12;
end

function ShipPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Ship Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end

--What an encounter has to say, and what may be answered. It is the encounter's own, so it is saved and ends with it.
function ShipPanel:Transmit(encounter, message, options)
	encounter.transmission = { message = message, options = options, selected = 1, chosen = 0, timer = Timer() };
end

function ShipPanel:CallToBridge()
	local activity = self.activity;
	local bridgeEmpty = true;
	local playerCandidate = Activity.PLAYER_NONE;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor and MovableMan:IsActor(actor) then
			if actor.PresetName == "Ship Control Panel" then
				bridgeEmpty = false;
			elseif playerCandidate == Activity.PLAYER_NONE and activity:GetViewState(player) == Activity.NORMAL then
				playerCandidate = player;
			end
		end
	end

	local panelActor = self.actor and self.actor:actor();

	if playerCandidate ~= Activity.PLAYER_NONE and bridgeEmpty and panelActor then
		activity:SwitchToActor(panelActor, playerCandidate, Activity.TEAM_1);
	end

	self.mode = self.modes.REPORT;
end

function ShipPanel:SetRandomOrbitLocation()
	local activity = self.activity;
	local planetPanelWidth = 60;
	local randPos = Vector(planetPanelWidth * math.random(), 0):RadRotate(RangeRand(-math.pi, math.pi));

	activity.gameState["ShipX"] = math.floor(randPos.X);
	activity.gameState["ShipY"] = math.floor(randPos.Y);
end

function ShipPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local resetLists = true;
	local showIdle = true;

	if panelActor then
		local pos = self.pos;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local act = activity:GetControlledActor(player);

			if act and act.PresetName == self.presetName and activity:GetViewState(player) == Activity.NORMAL then
				resetLists = false;
				showIdle = false;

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
				
				if
					self.mode == self.modes.REPORT
					or self.mode == self.modes.REPUTATION
				then
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X + 141, pos.Y + 71, activity.drawing.menuNormalIdle);
				else
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 71, activity.drawing.menuNormalIdle);
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X + 0, pos.Y - 70, pos.X + 141, pos.Y + 71, activity.drawing.menuNormalIdle);
					if self.mode == self.modes.PLANET then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/GalaxyBackA.png";
						PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
					elseif self.mode == self.modes.LOCATION then
						local path = activity.registry.presets.Planet[activity.gameState["Planet"]].GlowPath;
						PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
					end
				end

				local highBarLeftText = "";
				local highBarCenterText = "";
				local highBarRightText = "";
				local highBarPalette = activity.drawing.menuNormalIdle;

				local lowBarCenterText = "";
				local lowBarPalette = activity.drawing.menuNormalIdle;
				
				local linesPerPage = 12;
				local topOfPage = -68;

				if self.mode == self.modes.REPORT then
					local transmission = activity.encounter and activity.encounter.transmission;

					if not transmission then
						highBarCenterText = "REPORT";
						local isJustSaved = self.savedTime and tonumber(activity.gameState["Time"]) <= self.savedTime + self.messagePeriod;
						lowBarCenterText = isJustSaved and "Game saved" or "Press DOWN to save game";

						local lineOffset = topOfPage;

						activity.drawing.drawString("AVAILABLE GOLD: " .. activity.economy.getPlayerGold(activity, 0), pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("-----------------------------------------------------------------------", pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;

						local fullReport = "";
						
						for i = 1, activity.constants.MaxMissionReportLines do
							local reportLine = activity.gameState["MissionReport" .. i] or "";
							fullReport = fullReport .. activity.drawing.splitStringToFitWidth(reportLine, 276, false);
							fullReport = fullReport .. "\n";
						end
					
						activity.drawing.drawString(fullReport, pos + Vector(0, lineOffset), 276, 110, nil, nil, 1, 0);

						local isSaving = cont:IsState(Controller.PRESS_DOWN);
						local hardcoreSlot = isSaving and activity.gameState["Hardcore"] and activity.saveSlots.hardcoreSlot(activity);

						--The game is saved as it is, and stowed for the save form's way back to it only should that save fail to load.
						if hardcoreSlot then
							if activity.saveSlots.writeSlot(activity, hardcoreSlot) then
								self.savedTime = tonumber(activity.gameState["Time"]);
							else
								self.messageText = "Failed to save game";
								self.messageTime = tonumber(activity.gameState["Time"]);
							end
						elseif isSaving and activity.saveSlots.save(activity, activity.saveSlots.pendingName) then
							local items = {};

							for item in MovableMan.Items do
								if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
									table.insert(items, item);
								end
							end

							for _, item in ipairs(items) do
								if activity.storage.countUsedStorageInArray(activity.storageItems) < tonumber(activity.gameState["PlayerVesselStorageCapacity"]) then
									activity.storage.putItemToStorageArray(activity.storageItems, item.PresetName, item.ClassName, item.ModuleName);
									activity.storage.storeSceneItem(activity, item);
								else
									break;
								end
							end

							local actors = {};

							for _, set in ipairs{ MovableMan.Actors, MovableMan.Particles } do for actor in set do
								if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
									table.insert(actors, ToActor(actor));
								end
							end end

							activity.formToLoad = "Save.lua";
							activity.sceneToLaunch = "Void Wanderers";
							activity.modeToLaunch = "Strategy";
							activity.onboardToSerialize = actors;
						end
					else
						local lineOffset = topOfPage;
						local message = activity.drawing.splitStringToFitWidth(transmission.message, 276, false);
						local offset = activity.drawing.drawString(message, pos + Vector(0, lineOffset), 276, 135, nil, nil, 1);

						if #transmission.options > 0 and transmission.timer:IsPastSimMS(1000) then
							if up then
								transmission.selected = transmission.selected - 1;

								if transmission.selected < 1 then
									transmission.selected = #transmission.options;
								end
							end

							if down then
								transmission.selected = transmission.selected + 1;

								if transmission.selected > #transmission.options then
									transmission.selected = 1;
								end
							end

							if transmission.timer:IsPastSimMS(self.dialogDefaultTime) then
								transmission.chosen = #transmission.options;
							end

							if activity.firePressState[player] == activity.pressStates.FRESH then
								transmission.chosen = transmission.selected;
							end
						end

						for i = 1, #transmission.options do
							local prefix = transmission.selected == i and "> " or "";
							message = prefix .. transmission.options[i];
							offset = offset + activity.drawing.drawString(message, pos + Vector(-137, -55) + offset, 276, 135);
							offset.Y = offset.Y + 5;
						end

						highBarCenterText = "INCOMING TRANSMISSION";
						lowBarCenterText = "U/D - Select, FIRE - Accept";
					end
				end
				if self.mode == self.modes.LOCATION then
					local locations = {};

					for _, location in ipairs(activity.registry.presets.Location) do
						if location.Planet == activity.gameState["Planet"] and (not location.Playable or activity.locations.canDeploy(activity, location.id)) then
							table.insert(locations, location.id);
						end
					end

					for i = 1, #locations do
						for j = 1, #locations - 1 do
							if
								activity.registry.presets.Location[locations[j]].FriendlyName
								> activity.registry.presets.Location[locations[j + 1]].FriendlyName
							then
								local s = locations[j];
								locations[j] = locations[j + 1];
								locations[j + 1] = s;
							end
						end
					end

					if up then
						self.selectedLocation = self.selectedLocation - 1;
						if self.selectedLocation < 1 then
							self.selectedLocation = #locations;
						end
					end

					if down then
						self.selectedLocation = self.selectedLocation + 1;
						if self.selectedLocation > #locations then
							self.selectedLocation = 1;
						end
					end

					--A location open only for a contract leaves the list with it.
					self.selectedLocation = math.max(math.min(self.selectedLocation, #locations), 1);
					local selectedLocation = locations[self.selectedLocation];

					if selectedLocation and activity.firePressState[player] == activity.pressStates.FRESH then
						if not activity.encounter then
							if activity.gameState["Location"] == nil then
								if activity.gameState["ShipX"] == nil or activity.gameState["ShipY"] == nil then
									self:SetRandomOrbitLocation();
								end
							end

							activity.gameState["Location"] = nil;
							activity.gameState["Destination"] = selectedLocation;
							local destination = activity.registry.presets.Location[activity.gameState["Destination"]];
							local destpos = destination and destination.Position or Vector();
							activity.gameState["DestX"] = tonumber(math.floor(destpos.X));
							activity.gameState["DestY"] = tonumber(math.floor(destpos.Y));

							activity.gameState["Distance"] = SceneMan:ShortestDistance(Vector(tonumber(activity.gameState["ShipX"]), tonumber(activity.gameState["ShipY"])), destpos, true).Magnitude;
						end
					end

					local locationListStart = self.selectedLocation - (self.selectedLocation - 1) % self.locationsPerPage;

					if activity.gameState["Destination"] ~= nil then
						local scale = activity.registry.presets.Planet[activity.gameState["Planet"]].Scale;
						local dst = tostring(math.ceil(tonumber(activity.gameState["Distance"]) * activity.constants.KmPerPixel * scale));
						local destination = activity.registry.presets.Location[activity.gameState["Destination"]];
						local destinationName = destination and destination.FriendlyName;
						highBarLeftText = "EN ROUTE TO: " .. (destinationName or "Unknown");
						highBarRightText = (dst and (dst .. " km") or "");
					else
						local location = activity.registry.presets.Location[activity.gameState["Location"]];
						local locationName = location and location.FriendlyName;
						highBarLeftText = "CURRENT LOCATION: " .. (locationName or "Distant orbit");
					end
					
					lowBarCenterText = "U/D - Select location, L/R - Mode, FIRE - Fly";

					local shippreset = "CurrentLocation";

					if activity.missionBoard.contractAt(activity, activity.gameState["Location"]) then
						shippreset = "CurrentMissionLocation";
					end

					local sx = tonumber(activity.gameState["ShipX"]);
					local sy = tonumber(activity.gameState["ShipY"]);

					local dx = tonumber(activity.gameState["DestX"]);
					local dy = tonumber(activity.gameState["DestY"]);

					local cx = pos.X + 70;
					local cy = pos.Y;
				
					local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/" .. shippreset .. ".png";
					PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(sx, sy) + Vector(70, 0), path, 0, false, false) });

					if dx ~= nil and dy ~= nil then
						self:DrawDottedLine(cx + dx, cy + dy, cx + sx, cy + sy, Activity.PLAYER_NONE, 5);
					end

					local shippos = Vector(sx, sy);

					local msn = activity.missionBoard.contractAt(activity, selectedLocation);
					local msntype;
					local msndiff;
					local msntgt;
					local msncon;

					if msn then
						msntype = activity.gameState["Mission" .. msn .. "Type"];
						msndiff = activity.missionBoard.getFullMissionDifficulty(activity, selectedLocation, msn);
						msntgt = tonumber(activity.gameState["Mission" .. msn .. "TargetPlayer"]);
						msncon = tonumber(activity.gameState["Mission" .. msn .. "SourcePlayer"]);
					end

					local selected = activity.registry.presets.Location[selectedLocation];
					local locpos = selected and selected.Position;
					if locpos ~= nil then
						if msn then
							local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/MissionDot.png";
							PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false) });
						else
							local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/LocationDot.png";
							PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false) });
						end

					end

					local diff;

					if msn then
						local text;
						local offset = Vector(3, -topOfPage);
						text = "TARGET: " .. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, msntgt)].FriendlyName;
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "CONTRACTOR: " .. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, msncon)].FriendlyName;
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "MISSION: " .. activity.registry.presets.Mission[msntype].FriendlyName;
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);

						diff = msndiff;
					else
						diff = activity.locations.difficultyAt(activity, selectedLocation);
					end

					local playable = not (selected and not selected.Playable);

					if playable then
						local text = "SECURITY: " .. string.upper(activity.constants.LocationDifficultyTexts[diff]);
						activity.drawing.drawString(text, pos + Vector(70, topOfPage), 136, 11, nil, nil, 1, nil, nil);
					else
						if activity.locations.isOfKind(activity, selectedLocation, "Trade Star") then
							activity.drawing.drawString("TRADE STAR", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif activity.locations.isOfKind(activity, selectedLocation, "Black Market") then
							activity.drawing.drawString("BLACK MARKET", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif activity.locations.isOfKind(activity, selectedLocation, "Shipyard") then
							activity.drawing.drawString("SHIPYARD", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						end
					end
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("FLY TO LOCATION: ", pos + Vector(-138, lineOffset), 135, 40, nil, nil, nil, nil, nil);
					lineOffset = lineOffset + 22;

					if #locations > 0 then
						for i = locationListStart, locationListStart + self.locationsPerPage - 1 do
							local pname = (activity.registry.presets.Location[locations[i]] and activity.registry.presets.Location[locations[i]].FriendlyName);
							if pname ~= nil then
								local prefix = (i == self.selectedLocation and "> " or "");
								activity.drawing.drawString(prefix .. pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil);
								lineOffset = lineOffset + 11;
							end
						end
					else
						activity.drawing.drawString("--NO OTHER LOCATIONS--", pos + Vector(-138, (lineOffset - topOfPage) / 2), 135, 11, nil, nil, 1, 1);
					end
				end
				if self.mode == self.modes.PLANET then
					local planets = {};
					local planetSelected = self.selectedPlanet;

					for _, planet in ipairs(activity.registry.presets.Planet) do
						table.insert(planets, planet.id);
					end

					for i = 1, #planets do
						for j = 1, #planets - 1 do
							if activity.registry.presets.Planet[planets[j]].FriendlyName > activity.registry.presets.Planet[planets[j + 1]].FriendlyName then
								local s = planets[j];
								planets[j] = planets[j + 1];
								planets[j + 1] = s;
							end
						end
					end

					if up then
						planetSelected = planetSelected - 1;

						if planetSelected < 1 then
							planetSelected = #planets;
						end
					end

					if down then
						planetSelected = planetSelected + 1;

						if planetSelected > #planets then
							planetSelected = 1;
						end
					end

					if activity.firePressState[player] == activity.pressStates.FRESH then
						if not activity.encounter then
							activity.gameState["Planet"] = planets[planetSelected];
							activity.gameState["Location"] = nil;
							activity.gameState["Destination"] = nil;

							activity.gameState["DestX"] = nil;
							activity.gameState["DestY"] = nil;

							self:SetRandomOrbitLocation();
							self.selectedLocation = 1;
						end
					end

					local planetListStart = planetSelected - (planetSelected - 1) % self.planetsPerPage;

					local planet = activity.registry.presets.Planet[activity.gameState["Planet"]];
					local locname = planet and planet.FriendlyName;
					highBarLeftText = "NOW ORBITING: " .. (locname or "");
					lowBarCenterText = "U/D - Select planet, L/R - Mode, FIRE - Fly";

					local locpos = planet and planet.Position;
					if locpos ~= nil then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/CurrentLocation.png";
						PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false) });
					end

					local shppos = (activity.registry.presets.Planet[planets[planetSelected]] and activity.registry.presets.Planet[planets[planetSelected]].Position);
					if shppos ~= nil then
						local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/LocationDot.png";
						PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, pos + shppos + Vector(70, 0), path, 0, false, false) });
					end

					if locpos ~= nil and shppos ~= nil then
						local x1, y1 = pos.X + 70 + locpos.X, pos.Y + locpos.Y;
						local x2, y2 = pos.X + 70 + shppos.X, pos.Y + shppos.Y;
						local interval = 3;
						local w = math.fmod(locpos.X - shppos.X, 6) - 3;
						local p = math.fmod(locpos.Y - shppos.Y, 2 * math.pi);
						local scale = 10;
						local i = SceneMan:ShortestDistance(Vector(x1, y1), Vector(x2, y2), true).Magnitude;
						local t = 0;

						local startOffsetX, startOffsetY = -math.cos(p) * scale, -math.sin(p) * scale;
						local endOffsetX, endOffsetY = -math.cos(p + w) * scale, -math.sin(p + w) * scale;

						while t < 1 do
							local dotPos = Vector(
								x1 + (x2 - x1) * t + startOffsetX + (endOffsetX - startOffsetX) * t + math.cos(p + w * t) * scale,
								y1 + (y2 - y1) * t + startOffsetY + (endOffsetY - startOffsetY) * t + math.sin(p + w * t) * scale
							);

							local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/RouteDot.png";
							PrimitiveMan:DrawPrimitives(activity.drawing.menuBlendMode, activity.drawing.menuBlendAmount, { BitmapPrimitive(Activity.PLAYER_NONE, dotPos, path, 0, false, false) });

							t = t + interval / math.min(math.abs(math.sqrt(
								((x2 - x1) + (endOffsetX - startOffsetX) - math.sin(p + w * t) * w * scale) ^ 2 +
								((y2 - y1) + (endOffsetY - startOffsetY) + math.cos(p + w * t) * w * scale) ^ 2
							)), i);
						end
					end
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("WARP TO ANOTHER PLANET:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 22;
					if #planets > 0 then
						for i = planetListStart, planetListStart + self.planetsPerPage - 1 do
							local pname = (activity.registry.presets.Planet[planets[i]] and activity.registry.presets.Planet[planets[i]].FriendlyName);
							if pname ~= nil then
								if i == planetSelected then
									activity.drawing.drawString("> " .. pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil);
								else
									activity.drawing.drawString(pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil);
								end
								lineOffset = lineOffset + 11;
							end
						end
					else
						activity.drawing.drawString("NO OTHER LOCATIONS", pos + Vector(-138, -49), 130, 12, nil, nil, nil, nil, nil);
					end

					self.selectedPlanet = planetSelected;
				end
				if self.mode == self.modes.MISSIONS then
					local cpus = tonumber(activity.gameState["ActiveCPUs"]);

					local missions = {};
					local missionSelected = self.selectedMission;

					for i = 1, activity.constants.MaxMissions do
						if activity.gameState["Mission" .. i .. "Location"] then
							local mission = {};
							mission.SourcePlayer = tonumber(activity.gameState["Mission" .. i .. "SourcePlayer"]);
							mission.TargetPlayer = tonumber(activity.gameState["Mission" .. i .. "TargetPlayer"]);
							mission.Difficulty = activity.missionBoard.getFullMissionDifficulty(activity, activity.gameState["Mission" .. i .. "Location"], i);
							mission.Location = activity.gameState["Mission" .. i .. "Location"];
							mission.Type = activity.gameState["Mission" .. i .. "Type"];

							local rep = math.floor(tonumber(activity.gameState["Participant" .. mission.SourcePlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.SourceFactionReputation = srep;
							mission.SourceFaction = activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.SourcePlayer)].FriendlyName;

							local rep = math.floor(tonumber(activity.gameState["Participant" .. mission.TargetPlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.TargetFactionRaputation = srep;
							mission.TargetFaction = activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.TargetPlayer)].FriendlyName;

							mission.Description = activity.registry.presets.Mission[mission.Type].Briefing;
							mission.GoldReward = activity.missionBoard.calculateReward(activity, activity.registry.presets.Mission[mission.Type].GoldRewardPerDifficulty, mission.Difficulty);
							mission.RepReward = activity.missionBoard.calculateReward(activity, activity.registry.presets.Mission[mission.Type].ReputationRewardPerDifficulty, mission.Difficulty);
							table.insert(missions, mission);
						end
					end

					if up then
						missionSelected = missionSelected - 1;
						if missionSelected < 1 then
							missionSelected = #missions;
						end
					end

					if down then
						missionSelected = missionSelected + 1;
						if missionSelected > #missions then
							missionSelected = 1;
						end
					end

					if activity.firePressState[player] == activity.pressStates.FRESH then
						local planet = activity.registry.presets.Location[missions[missionSelected].Location].Planet;

						if activity.gameState["Planet"] ~= planet then
							activity.gameState["Planet"] = planet;
							activity.gameState["Location"] = nil;
							activity.gameState["Destination"] = nil;

							self:SetRandomOrbitLocation();
							resetLists = true;
						end

						if activity.gameState["Location"] ~= nil then
							local location = activity.registry.presets.Location[activity.gameState["Location"]];
							local locpos = location and location.Position or Vector();

							activity.gameState["ShipX"] = math.floor(locpos.X);
							activity.gameState["ShipY"] = math.floor(locpos.Y);
						else
							if activity.gameState["ShipX"] == nil or activity.gameState["ShipY"] == nil then
								self:SetRandomOrbitLocation();
							end
						end

						activity.gameState["Location"] = nil;
						activity.gameState["Destination"] = missions[missionSelected].Location;

						local destination = activity.registry.presets.Location[activity.gameState["Destination"]];
						local destpos = destination and destination.Position or Vector();

						activity.gameState["DestX"] = math.floor(destpos.X);
						activity.gameState["DestY"] = math.floor(destpos.Y);

						activity.gameState["Distance"] = SceneMan:ShortestDistance(
							Vector(tonumber(activity.gameState["ShipX"]), tonumber(activity.gameState["ShipY"])),
							Vector(tonumber(activity.gameState["DestX"]), tonumber(activity.gameState["DestY"]))
						, true).Magnitude;

						self.mode = self.modes.LOCATION;
						self.setDestination = activity.gameState["Destination"];
					end
					
					local mission = missions[missionSelected];
					local listStart = missionSelected - (missionSelected - 1) % self.missionsPerPage;

					local lineOffset = topOfPage;
					for i = listStart, listStart + self.missionsPerPage - 1 do
						local mission = missions[i];
						if mission then
							local factionName = mission.SourceFaction;
							if factionName ~= nil then
								if i == missionSelected then
									activity.drawing.drawString("> " .. mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11);
									activity.drawing.drawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11);
								else
									activity.drawing.drawString(mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11);
									activity.drawing.drawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11);
								end
								lineOffset = lineOffset + 22;
							end
						end
					end

					if mission then
						local lineOffset = topOfPage;
						activity.drawing.drawString("TARGET: " .. mission.TargetFaction, pos + Vector(3, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("AT: " .. mission.Location, pos + Vector(3, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("SECURITY: " .. activity.constants.LocationDifficultyTexts[mission.Difficulty], pos + Vector(3, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;

						activity.drawing.drawString("GOLD: " .. mission.GoldReward .. " oz", pos + Vector(3, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("REPUTATION: " .. mission.RepReward, pos + Vector(3, lineOffset), 135, 11);
						lineOffset = lineOffset + 11;

						local text = mission.Description;
						text = activity.drawing.splitStringToFitWidth(text, 115, false);
						activity.drawing.drawString(text, pos + Vector(70, (lineOffset + 68) / 2), 115, 66, nil, nil, 1, 1);
						lineOffset = lineOffset + 11;
					end
					
					local page = math.ceil(missionSelected / self.missionsPerPage);
					local maxPages = math.ceil(#missions / self.missionsPerPage);
					highBarLeftText = "AVAILABLE MISSIONS: ";
					highBarRightText = page .. "/" .. maxPages;
					lowBarCenterText = "U/D - Select mission, L/R - Mode, FIRE - Fly";

					self.selectedMission = missionSelected;
				end
				if self.mode == self.modes.REPUTATION then
					local factions = {};

					for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
						local faction = {};
						faction.Faction = activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, i)].FriendlyName;
						faction.Reputation = math.floor(tonumber(activity.gameState["Participant" .. i .. "Reputation"]));
						table.insert(factions, faction);
					end

					local pageIndex = linesPerPage * (self.reputationPage - 1);
					local lineOffset = topOfPage;
					local maxPage = math.max(1, math.ceil(#factions / linesPerPage));

					if up then
						self.reputationPage = self.reputationPage - 1;
						if self.reputationPage < 1 then
							self.reputationPage = maxPage;
						end
					end

					if down then
						self.reputationPage = self.reputationPage + 1;
						if self.reputationPage > maxPage then
							self.reputationPage = 1;
						end
					end

					for i = 1, math.min(linesPerPage, #factions - pageIndex) do
						local faction = factions[pageIndex + i];

						local text;
						text = faction.Faction;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 270, 11, nil, nil, 0);
						text = (faction.Reputation > 0 and "+" or "") .. faction.Reputation;
						activity.drawing.drawString(text, pos + Vector(138, lineOffset), 270, 11, nil, nil, 2);

						if faction.Reputation < activity.constants.ReputationHuntThreshold then
							local diff = math.floor(math.abs(faction.Reputation / activity.constants.ReputationPerDifficulty));
							diff = math.max(1, math.min(activity.constants.MaxDifficulty, diff));

							local text = "Sent " .. activity.constants.VesselClasses[diff] .. "s!";
							activity.drawing.drawString(text, pos + Vector(33, lineOffset + 6), 270, 11, true, nil, 0, 1);
						end

						lineOffset = lineOffset + 11;
					end

					highBarLeftText = "INTELLIGENCE REPORT";
					highBarRightText = maxPage > 1 and (self.reputationPage .. "/" .. maxPage) or "";
					lowBarCenterText = "U/D - Next/Prev Page, L/R - Mode";
				end
				if self.mode == self.modes.BRAIN then
					local skills = {};
					local selectedSkill = self.selectedSkillUpgrade;

					do
						local skill;

						skill = {};
						skill.Name = "Toughness";
						skill.Variable = "Brain" .. player .. "Toughness";
						skill.Description = "Body and limbs withstand 20% more wounds and impacts per level, aim further, and fly a little longer.";
						skill.Price = (tonumber(activity.gameState[skill.Variable]) + 1) * 2;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Force field";
						skill.Variable = "Brain" .. player .. "Field";
						skill.Description = "Turns enemy projectiles aside, toggled from the PDA. Levels widen it, and it holds and recovers better.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Telekinesis";
						skill.Variable = "Brain" .. player .. "Telekinesis";
						skill.Description = "A PDA power per level: Distort, Push, Teleport, Disarm, Kill. Levels also add range, strength and recharge.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Scanning";
						skill.Variable = "Brain" .. player .. "Scanner";
						skill.Description = "Points out units all around, through walls, toggled from the PDA. Levels extend its range.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Morale";
						skill.Variable = "Brain" .. player .. "Heal";
						skill.Description = "You and, faster, the units around you regenerate for free. Levels add speed and range.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Nanomedicine";
						skill.Variable = "Brain" .. player .. "SelfHeal";
						skill.Description = "Quickly heals all wounds and health of yourself or a nearby unit, for matter; more for heavy bodies. Levels cut the price.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Engineering";
						skill.Variable = "Brain" .. player .. "Fix";
						skill.Description = "Repairs the held item for matter by the wound, as far as you can afford. Levels cut the price.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);

						skill = {};
						skill.Name = "Quantum Splitter";
						skill.Variable = "Brain" .. player .. "Splitter";
						skill.Description = "Nanolyzes held items into matter, and makes items of it. Matter also feeds medicine and repairs. Levels raise the yield.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);
					end

					if tonumber(activity.gameState["Brain" .. player .. "Splitter"]) > 0 then
						local skill = {};
						skill.Name = "Quantum Storage";
						skill.Variable = "Brain" .. player .. "QuantumCapacity";
						skill.Description = "Holds 50 q more matter per level.";
						skill.Price = tonumber(activity.gameState[skill.Variable]) + 1;
						table.insert(skills, skill);
					end

					if up then
						selectedSkill = selectedSkill - 1;

						if selectedSkill < 1 then
							selectedSkill = #skills;
						end
					end

					if down then
						selectedSkill = selectedSkill + 1;

						if selectedSkill > #skills then
							selectedSkill = 1;
						end
					end

					local current = tonumber(activity.gameState[skills[selectedSkill].Variable]);
					local maximum = 5;
					local price = skills[selectedSkill].Price;
					local sklpts = tonumber(activity.gameState["Brain" .. player .. "SkillPoints"]);

					if activity.firePressState[player] == activity.pressStates.FRESH then
						if current < maximum and price <= sklpts then
							activity.gameState[skills[selectedSkill].Variable] = current + 1;
							activity.gameState["Brain" .. player .. "SkillPoints"] = sklpts - price;
							local brain = activity.playerBrains[player + 1] and activity.playerBrains[player + 1]();

							if brain then
								activity.units.setPlayerBrainSkills(activity, brain, player);
							end
						end
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("LEVEL: " .. activity.gameState["Brain" .. player .. "Level"], pos + Vector(-138, lineOffset), 270, 11);
					activity.drawing.drawString(activity.gameState["Brain" .. player .. "Exp"] .. " / 250 EXP", pos + Vector(-3, lineOffset), 270, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					if price <= sklpts or tonumber(activity.gameState["Time"]) % 2 == 0 then
						activity.drawing.drawString("POINTS: " .. sklpts, pos + Vector(-70, lineOffset), 270, 11, nil, nil, 1);
					end
					lineOffset = lineOffset + 17;

					for i = 1, #skills do
						if i == selectedSkill then
							activity.drawing.drawString("> " .. skills[i].Name, pos + Vector(-138, lineOffset), 130, 11);
						else
							activity.drawing.drawString(skills[i].Name, pos + Vector(-138, lineOffset), 130, 11);
						end
						lineOffset = lineOffset + 11;
					end
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("Current level: ", pos + Vector(3, lineOffset), 270, 11);
					activity.drawing.drawString(current .. " / " .. maximum, pos + Vector(138, lineOffset), 270, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					if current < maximum then
						activity.drawing.drawString("Skill price: " .. skills[selectedSkill].Price .. " pts", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1);
					else
						activity.drawing.drawString("Skill already maxxed", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1);
					end
					lineOffset = lineOffset + 17;
					
					local text = skills[selectedSkill].Description;
					text = activity.drawing.splitStringToFitWidth(text, 115, false);
					activity.drawing.drawString(text, pos + Vector(70, lineOffset), 115, 110, nil, nil, 1);
					lineOffset = lineOffset + 11;

					self.selectedSkillUpgrade = selectedSkill;

					lowBarCenterText = "U/D - Select, L/R - Mode, FIRE - Upgrade";

					highBarRightText = "P" .. player + 1;
					highBarLeftText = "BRAIN SKILLS";
				end
				if self.mode == self.modes.UPGRADE then
					local upgrades = {};
					local selectedUpgrade = self.selectedUpgrade;

					do
						local vessel = activity.registry.presets.Vessel[activity.gameState["PlayerVessel"]];
						local upgrade;

						upgrade = {};
						upgrade.Name = "Cryo-chambers";
						upgrade.Variable = "PlayerVesselClonesCapacity";
						upgrade.Max = vessel.MaxClonesCapacity;
						upgrade.Description = "How many bodies you can store.";
						upgrade.Price = activity.constants.ClonePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Storage";
						upgrade.Variable = "PlayerVesselStorageCapacity";
						upgrade.Max = vessel.MaxStorageCapacity;
						upgrade.Description = "How many items you can store.";
						upgrade.Price = activity.constants.StoragePrice;
						upgrade.Bundle = 5;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Life support";
						upgrade.Variable = "PlayerVesselLifeSupport";
						upgrade.Max = vessel.MaxLifeSupport;
						upgrade.Description = "How many bodies can be active on ship simultaneously.";
						upgrade.Price = activity.constants.LifeSupportPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Communication";
						upgrade.Variable = "PlayerVesselCommunication";
						upgrade.Max = vessel.MaxCommunication;
						upgrade.Description = "How many bodies you can control on planet surface.";
						upgrade.Price = activity.constants.CommunicationPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Engine";
						upgrade.Variable = "PlayerVesselSpeed";
						upgrade.Max = vessel.MaxSpeed;
						upgrade.Description = "Speed of the vessel. Faster ships are harder to intercept.";
						upgrade.Price = activity.constants.EnginePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret systems";
						upgrade.Variable = "PlayerVesselTurrets";
						upgrade.Max = vessel.MaxTurrets;
						upgrade.Description = "How many turrets can be deployed inside the ship.";
						upgrade.Price = activity.constants.TurretPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret storage";
						upgrade.Variable = "PlayerVesselTurretStorage";
						upgrade.Max = vessel.MaxTurretStorage;
						upgrade.Description = "How many turrets can be stored in the ship.";
						upgrade.Price = activity.constants.TurretStoragePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb bays";
						upgrade.Variable = "PlayerVesselBombBays";
						upgrade.Max = vessel.MaxBombBays;
						upgrade.Description = "How many bombs can be launched simultaneously.";
						upgrade.Price = activity.constants.BombBayPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb storage";
						upgrade.Variable = "PlayerVesselBombStorage";
						upgrade.Max = vessel.MaxBombStorage;
						upgrade.Description = "How many bombs can be stored in the ship.";
						upgrade.Price = activity.constants.BombStoragePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);
					end

					if up then
						selectedUpgrade = selectedUpgrade - 1;
						if selectedUpgrade < 1 then
							selectedUpgrade = #upgrades;
						end
					end

					if down then
						selectedUpgrade = selectedUpgrade + 1;
						if selectedUpgrade > #upgrades then
							selectedUpgrade = 1;
						end
					end

					local current = tonumber(activity.gameState[upgrades[selectedUpgrade].Variable]);
					local maximum = upgrades[selectedUpgrade].Max;
					local bundle = upgrades[selectedUpgrade].Bundle;
					local amount = math.min(maximum - current, bundle);
					local price = upgrades[selectedUpgrade].Price * amount;

					if activity.firePressState[player] == activity.pressStates.FRESH then
						if current < maximum and price <= activity.economy.getPlayerGold(activity, 0) then
							activity.gameState[upgrades[selectedUpgrade].Variable] = current + amount;
							activity.economy.changePlayerGold(activity, -price);
						end
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("SELECT UPGRADE: ", pos + Vector(-138, lineOffset), 270, 11);
					lineOffset = lineOffset + 16;

					if price > activity.economy.getPlayerGold(activity, 0) then
						if tonumber(activity.gameState["Time"]) % 2 == 0 then
							activity.drawing.drawString("FUNDS: " .. activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1);
						end
					else
						activity.drawing.drawString("FUNDS: " .. activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1);
					end
					lineOffset = lineOffset + 17;

					for i = 1, #upgrades do
						if i == selectedUpgrade then
							activity.drawing.drawString("> " .. upgrades[i].Name, pos + Vector(-138, lineOffset), 135, 11);
						else
							activity.drawing.drawString(upgrades[i].Name, pos + Vector(-138, lineOffset), 135, 11);
						end
						lineOffset = lineOffset + 11;
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("Current: ", pos + Vector(3, lineOffset), 135, 11);
					activity.drawing.drawString(current .. " / " .. maximum, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					if current < maximum then
						activity.drawing.drawString("Upgrade price: " .. price .. " oz", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1);
					else
						activity.drawing.drawString("Upgrade already maxxed", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1);
					end
					lineOffset = lineOffset + 17;

					local text = upgrades[selectedUpgrade].Description .. (amount > 1 and " ( x" .. amount .. " )" or "");
					text = activity.drawing.splitStringToFitWidth(text, 115, false);
					activity.drawing.drawString(text, pos + Vector(70, lineOffset), 115, 88, nil, nil, 1);
					lineOffset = lineOffset + 11;

					self.selectedUpgrade = selectedUpgrade;

					highBarLeftText = "UPGRADE SHIP";
					highBarRightText = activity.registry.presets.Vessel[activity.gameState["PlayerVessel"]].FriendlyName;
					lowBarCenterText = "U/D - Select, L/R - Mode, FIRE - Upgrade";
				end
				if self.mode == self.modes.SHIPYARD then
					local vessels = {};
					local vesselSelected = self.selectedShip;
					for _, preset in ipairs(activity.registry.presets.Vessel) do
						table.insert(vessels, preset.id);
					end

					if up then
						vesselSelected = vesselSelected - 1;
						if vesselSelected < 1 then
							vesselSelected = #vessels;
						end
					end

					if down then
						vesselSelected = vesselSelected + 1;
						if vesselSelected > #vessels then
							vesselSelected = 1;
						end
					end

					local id = vessels[vesselSelected];
					local vessel = activity.registry.presets.Vessel[id];
					local playerVessel = activity.registry.presets.Vessel[activity.gameState["PlayerVessel"]];
					local price = vessel.Price;
					local tradeInDeduction = playerVessel.Price * activity.constants.ShipSellCoeff;
					local installFee = 0;
					local specLines = {};
					local newUnits = {};
					local upgrades = {
						{ stat = "ClonesCapacity", key = "PlayerVesselClonesCapacity", price = "ClonePrice", label = "Cryo" },
						{ stat = "StorageCapacity", key = "PlayerVesselStorageCapacity", price = "StoragePrice", label = "Storage" },
						{ stat = "LifeSupport", key = "PlayerVesselLifeSupport", price = "LifeSupportPrice", label = "Life support" },
						{ stat = "Communication", key = "PlayerVesselCommunication", price = "CommunicationPrice", label = "Communication" },
						{ stat = "Speed", key = "PlayerVesselSpeed", price = "EnginePrice", label = "Engine" },
						{ stat = "Turrets", key = "PlayerVesselTurrets", price = "TurretPrice", label = "Turrets" },
						{ stat = "TurretStorage", key = "PlayerVesselTurretStorage", price = "TurretStoragePrice", label = "Turret storage" },
						{ stat = "BombBays", key = "PlayerVesselBombBays", price = "BombBayPrice", label = "Bomb bays" },
						{ stat = "BombStorage", key = "PlayerVesselBombStorage", price = "BombStoragePrice", label = "Bomb storage" },
					};

					for _, upgrade in ipairs(upgrades) do
						local unitPrice = activity.constants[upgrade.price];
						local boughtUnits = math.max(0, tonumber(activity.gameState[upgrade.key]) - playerVessel["Start" .. upgrade.stat]);
						local maximumUnits = vessel["Max" .. upgrade.stat];
						local actualUnits = math.min(vessel["Start" .. upgrade.stat] + boughtUnits, maximumUnits);
						local transferredUnits = math.max(0, actualUnits - vessel["Start" .. upgrade.stat]);
						local extraUnits = boughtUnits - transferredUnits;

						tradeInDeduction = tradeInDeduction + extraUnits * unitPrice * activity.constants.ShipSellCoeff;
						installFee = installFee + transferredUnits * unitPrice * activity.constants.ShipDevInstallCoeff;

						newUnits[upgrade.key] = actualUnits;
						table.insert(specLines, actualUnits .. " / " .. maximumUnits);
					end

					local total = price + installFee - tradeInDeduction;

					if activity.firePressState[player] == activity.pressStates.FRESH then
						local ok = true;

						if activity.storage.countUsedClonesInArray(activity.clones) > newUnits.PlayerVesselClonesCapacity then
							self.messageTime = tonumber(activity.gameState["Time"]);
							self.messageText = "Not enough storage to transfer clones";
							ok = false;
						end

						if activity.storage.countUsedStorageInArray(activity.storageItems) > newUnits.PlayerVesselStorageCapacity then
							self.messageTime = tonumber(activity.gameState["Time"]);
							self.messageText = "Not enough storage to transfer items";
							ok = false;
						end

						if activity.economy.getPlayerGold(activity, 0) < total then
							self.messageTime = tonumber(activity.gameState["Time"]);
							self.messageText = "Not enough gold";
							ok = false;
						end

						if ok then
							activity.economy.changePlayerGold(activity, -total);

							local count = tonumber(activity.gameState["PlayerVesselTurrets"]);
							for i = 1, count do
								activity.gameState["Actors - Turret" .. i .. "X"] = nil;
								activity.gameState["Actors - Turret" .. i .. "Y"] = nil;
							end

							activity.gameState["PlayerVessel"] = id;

							for key, units in pairs(newUnits) do
								activity.gameState[key] = units;
							end
							
							activity.gameState["Scene"] = activity.registry.presets.Vessel[activity.gameState["PlayerVessel"]].Scene;
							for _, panel in pairs(activity.panels) do
								panel:Destroy();
							end
							local actors = {};

							for _, set in ipairs{ MovableMan.Actors, MovableMan.Particles } do for actor in set do
								if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" then
									table.insert(actors, ToActor(actor));
								end
							end end

							activity.sceneToLaunch = activity.gameState["Scene"];
							activity.modeToLaunch = "Tactics";
							activity.onboardToSerialize = actors;
						end
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("SELECT SHIP:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 11;

					for i = 1, #vessels do
						local id = vessels[i];

						if i == vesselSelected then
							activity.drawing.drawString("> " .. activity.registry.presets.Vessel[id].FriendlyName, pos + Vector(-138, lineOffset), 135, 11);
						else
							activity.drawing.drawString(activity.registry.presets.Vessel[id].FriendlyName, pos + Vector(-138, lineOffset), 135, 11);
						end
						lineOffset = lineOffset + 11;
					end
					
					local lineOffset = -topOfPage;
					activity.drawing.drawString("BASE PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2);
					activity.drawing.drawString(tostring(price) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2);
					lineOffset = lineOffset - 11;

					activity.drawing.drawString("YOUR PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2);
					activity.drawing.drawString(tostring(total) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2);
					lineOffset = lineOffset - 11;

					activity.drawing.drawString("FUNDS: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2);
					activity.drawing.drawString(activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2);
					lineOffset = lineOffset - 11;
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("SPECIFICATIONS:", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1);
					lineOffset = lineOffset + 17;
					for i = 1, #specLines do
						activity.drawing.drawString(upgrades[i].label .. ": ", pos + Vector(9, lineOffset), 123, 11, nil, nil, 0);
						activity.drawing.drawString(specLines[i], pos + Vector(132, lineOffset), 123, 11, nil, nil, 2);
						lineOffset = lineOffset + 11;
					end

					self.selectedShip = vesselSelected;
					
					highBarLeftText = "PURCHASE SHIP";
					lowBarCenterText = "U/D - Select ship, L/R - Mode, FIRE - Buy ship";
				end

				if not activity.encounter then
					if cont:IsState(Controller.PRESS_LEFT) then
						self.mode = self.mode - 1;
						self.selectedItem = 1;
						self.lastSelectedItem = 0;

						if self.mode == -1 then
							self.mode = self.modes.REPORT;
						end
					end

					if cont:IsState(Controller.PRESS_RIGHT) then
						self.mode = self.mode + 1;
						self.selectedItem = 1;
						self.lastSelectedItem = 0;

						if activity.locations.isOfKind(activity, activity.gameState["Location"], "Shipyard") then
							if self.mode == 8 then
								self.mode = self.modes.SHIPYARD;
							end
						else
							if self.mode == 6 then
								self.mode = self.modes.BRAIN;
							end
						end
					end
				else
					self.mode = self.modes.REPORT;
				end

				if self.messageText then
					if tonumber(activity.gameState["Time"]) <= self.messageTime + self.messagePeriod then
						lowBarPalette = activity.drawing.menuDangerIdle;
						lowBarCenterText = self.messageText;
					end
				end

				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 84, pos.X + 141, pos.Y - 70, highBarPalette);
				activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 71, pos.X + 141, pos.Y + 85, lowBarPalette);

				activity.drawing.drawString(highBarLeftText, pos + Vector(-138, -77), 276, 11, nil, nil, 0, 1);
				activity.drawing.drawString(highBarCenterText, pos + Vector(0, -77), 276, 11, nil, nil, 1, 1);
				activity.drawing.drawString(highBarRightText, pos + Vector(138, -77), 276, 11, nil, nil, 2, 1);

				activity.drawing.drawString(lowBarCenterText, pos + Vector(0, 78), 276, 11, nil, nil, 1, 1);
			end
		end
	end

	if resetLists then
		self.selectedLocation = 1;
		self.selectedPlanet = 1;
		self.selectedMission = 1;
		self.reputationPage = 1;
		self.selectedSkillUpgrade = 1;
		self.selectedUpgrade = 1;
		self.selectedShip = 1;
	end
	
	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		activity.drawing.drawPanelIcon(player, pos, "VoidWanderers.rte/Actors/ControlPanels/Ship/Icon.png");

		local transmission = activity.encounter and activity.encounter.transmission;

		if transmission and transmission.chosen == 0 and #transmission.options > 0 then
			activity:AddObjectivePoint("INCOMING TRANSMISSION", pos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	if panelActor then
		panelActor.Health = 100;
	end
end

function ShipPanel:DrawDottedLine(x1, y1, x2, y2, player, interval)
	local i = SceneMan:ShortestDistance(Vector(x1, y1), Vector(x2, y2), true).Magnitude;

	local ax = (x2 - x1) / i * interval;
	local ay = (y2 - y1) / i * interval;

	local x = x1;
	local y = y1;

	i = math.floor(i);

	for i = 1, i, interval do
		local path = "VoidWanderers.rte/Actors/ControlPanels/Ship/RouteDot.png";
		PrimitiveMan:DrawPrimitives(self.activity.drawing.menuBlendMode, self.activity.drawing.menuBlendAmount, { BitmapPrimitive(player, Vector(x, y), path, 0, false, false) });

		x = x + ax;
		y = y + ay;
	end
end

return ShipPanel;
