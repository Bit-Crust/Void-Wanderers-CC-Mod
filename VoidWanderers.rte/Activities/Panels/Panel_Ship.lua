local ShipPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:Create()
	local activity = self.activity;
	local x, y;
	x = tonumber(activity.SceneConfig.ShipControlPanelX);
	y = tonumber(activity.SceneConfig.ShipControlPanelY);

	if x ~= nil and y ~= nil then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end
	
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
			panelActor.Team = activity.constants.PlayerTeam;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	-- Init variables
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

	self.messageTime = -1;
	self.messagePeriod = 3;
	self.messageText = "";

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Ship Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:SetRandomOrbitLocation()
	local activity = self.activity;
	local planetPanelWidth = 60;
	local randPos = Vector(planetPanelWidth * math.random(), 0):RadRotate(RangeRand(-math.pi, math.pi));

	activity.GS["ShipX"] = math.floor(randPos.X);
	activity.GS["ShipY"] = math.floor(randPos.Y);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local resetLists = true;
	local showIdle = true;

	if panelActor then
		local pos = self.pos;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local act = activity:GetControlledActor(player);

			if act and act.PresetName == self.presetName then
				resetLists = false;
				showIdle = false;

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

				if activity.HoldTimer[player + 1]:IsPastSimMS(activity.constants.KeyRepeatDelay) then
					activity.HoldTimer[player + 1]:Reset();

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
					or (self.mode == self.modes.BRAIN and activity.GS["Brain" .. player .. "Detached"] == "True")
				then
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X + 141, pos.Y + 71, activity.drawing.menuNormalIdle);
				else
					activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 71, activity.drawing.menuNormalIdle);
					if self.mode == self.modes.PLANET then
						local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_GalaxyBackA.png";
						PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
					else
						if self.mode == self.modes.LOCATION then
							local path = activity.registry.PlanetGlow[activity.GS["Planet"]];
							PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
						else
							activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X + 0, pos.Y - 70, pos.X + 141, pos.Y + 71, activity.drawing.menuNormalIdle);
						end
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

				-----------------------------------------------------------------------
				if self.mode == self.modes.REPORT then
					if not activity.vesselData.dialog then
						highBarCenterText = "REPORT";
						lowBarCenterText = "Press DOWN to save game";

						local lineOffset = topOfPage;

						activity.drawing.drawString("AVAILABLE GOLD: " .. activity.economy.getPlayerGold(activity, 0), pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("-----------------------------------------------------------------------", pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;

						local fullReport = "";
						
						for i = 1, activity.constants.MaxMissionReportLines do
							local reportLine = activity.GS["MissionReport" .. i] or "";
							fullReport = fullReport .. activity.drawing.splitStringToFitWidth(reportLine, 276, false);
							fullReport = fullReport .. "\n";
						end
					
						activity.drawing.drawString(fullReport, pos + Vector(0, lineOffset), 276, 110, nil, nil, 1, 0);

						if cont:IsState(Controller.PRESS_DOWN) then
							-- Save all items
							for item in MovableMan.Items do
								if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
									local count = activity.storage.countUsedStorageInArray(activity.StorageItems);

									if count < tonumber(activity.GS["PlayerVesselStorageCapacity"]) then
										activity.storage.putItemToStorageArray(
											activity.StorageItems,
											item.PresetName,
											item.ClassName,
											item.ModuleName
										);
									else
										break;
									end
								end
							end

							local actors = {};

							for actor in MovableMan.Actors do
								if actor.PresetName ~= "Brain Case" and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
									table.insert(actors, actor);
								end
							end

							activity.storage.setStorageArray(activity, activity.StorageItems);
							activity.formToLoad = "FormSave.lua";
							activity.sceneToLaunch = "Void Wanderers";
							activity.modeToLaunch = "Strategy";
							activity.onboardToSerialize = actors;
						end
					else
						local lineOffset = topOfPage;
						local message = activity.drawing.splitStringToFitWidth(activity.vesselData.dialog.message, 276, false);
						local offset = activity.drawing.drawString(message, pos + Vector(0, lineOffset), 276, 135, nil, nil, 1);

						if activity.vesselData.dialog.options and activity.vesselData.dialogDefaultTimer:IsPastSimMS(1000) then
							if up then
								activity.vesselData.dialogOptionSelected = activity.vesselData.dialogOptionSelected - 1

								if activity.vesselData.dialogOptionSelected < 1 then
									activity.vesselData.dialogOptionSelected = #activity.vesselData.dialog.options
								end
							end

							if down then
								activity.vesselData.dialogOptionSelected = activity.vesselData.dialogOptionSelected + 1

								if activity.vesselData.dialogOptionSelected > #activity.vesselData.dialog.options then
									activity.vesselData.dialogOptionSelected = 1
								end
							end

							if activity.vesselData.dialogDefaultTimer:IsPastSimMS(self.dialogDefaultTime) then
								activity.vesselData.dialogOptionChosen = #activity.vesselData.dialog.options
							end

							if activity.firePressState[player] == activity.pressStates.FRESH then
								activity.vesselData.dialogOptionChosen = activity.vesselData.dialogOptionSelected;
							end
						end

						for i = 1, #activity.vesselData.dialog.options do
							local prefix = activity.vesselData.dialogOptionSelected == i and "> " or "";
							message = prefix .. activity.vesselData.dialog.options[i];
							offset = offset + activity.drawing.drawString(message, pos + Vector(-137, -55) + offset, 276, 135);
							offset.Y = offset.Y + 5;
						end

						highBarCenterText = "INCOMING TRANSMISSION";
						lowBarCenterText = "U/D - Select, FIRE - Accept";
					end
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.LOCATION then
					-- Fill location list
					local locations = {}

					for i = 1, #activity.registry.Location do
						if activity.registry.LocationPlanet[activity.registry.Location[i]] == activity.GS["Planet"] then
							locations[#locations + 1] = activity.registry.Location[i]
						end
					end

					-- Sort location list
					for i = 1, #locations do
						for j = 1, #locations - 1 do
							if
								activity.registry.LocationName[locations[j]]
								> activity.registry.LocationName[locations[j + 1]]
							then
								local s = locations[j]
								locations[j] = locations[j + 1]
								locations[j + 1] = s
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

					local selectedLocation = locations[self.selectedLocation];

					if activity.firePressState[player] == activity.pressStates.FRESH then
						if not activity.encounter then
							if activity.GS["Location"] == nil then
								if activity.GS["ShipX"] == nil or activity.GS["ShipY"] == nil then
									self:SetRandomOrbitLocation();
								end
							end

							activity.GS["Location"] = nil;
							activity.GS["Destination"] = selectedLocation;
							local destpos = activity.registry.LocationPos[activity.GS["Destination"]] or Vector();
							activity.GS["DestX"] = tonumber(math.floor(destpos.X));
							activity.GS["DestY"] = tonumber(math.floor(destpos.Y));

							activity.GS["Distance"] = SceneMan:ShortestDistance(Vector(tonumber(activity.GS["ShipX"]), tonumber(activity.GS["ShipY"])), destpos, true).Magnitude;
						end
					end

					local locationListStart = self.selectedLocation - (self.selectedLocation - 1) % self.locationsPerPage;

					if activity.GS["Destination"] ~= nil then
						local scale = activity.registry.PlanetScale[activity.GS["Planet"]] or 1;
						local dst = tostring(math.ceil(tonumber(activity.GS["Distance"]) * activity.constants.KmPerPixel * scale));
						local destinationName = activity.registry.LocationName[activity.GS["Destination"]];
						highBarLeftText = "EN ROUTE TO: " .. (destinationName or "Unknown");
						highBarRightText = (dst and (dst .. " km") or "");
					else
						local locationName = activity.registry.LocationName[activity.GS["Location"]];
						highBarLeftText = "CURRENT LOCATION: " .. (locationName or "Distant orbit");
					end
					
					lowBarCenterText = "U/D - Select location, L/R - Mode, FIRE - Fly";

					-- Select green current location preset if we're on mission location
					local msn = false

					-- If we have mission in that location then draw red dot
					for m = 1, activity.constants.MaxMissions do
						if activity.GS["Location"] == activity.GS["Mission" .. m .. "Location"] then
							msn = true
							break
						end
					end

					local shippreset = "ControlPanel_Ship_CurrentLocation"

					if msn then
						shippreset = "ControlPanel_Ship_CurrentMissionLocation"
					end

					local sx = tonumber(activity.GS["ShipX"])
					local sy = tonumber(activity.GS["ShipY"])

					local dx = tonumber(activity.GS["DestX"])
					local dy = tonumber(activity.GS["DestY"])

					local cx = pos.X + 70
					local cy = pos.Y
				
					local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/" .. shippreset .. ".png";
					PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(sx, sy) + Vector(70, 0), path, 0, false, false);

					if dx ~= nil and dy ~= nil then
						self:DrawDottedLine(cx + dx, cy + dy, cx + sx, cy + sy, Activity.PLAYER_NONE, 5)
					end

					local shippos = Vector(sx, sy)

					local msn = false
					local msntype
					local msndiff
					local msntgt
					local msncon

					-- If we have mission in that location then draw red dot
					for m = 1, activity.constants.MaxMissions do
						if selectedLocation == activity.GS["Mission" .. m .. "Location"] then
							msn = true
							msntype = activity.GS["Mission" .. m .. "Type"]
							msndiff = activity.missionBoard.getFullMissionDifficulty(activity, activity.GS["Mission" .. m .. "Location"], m) --tonumber(activity.GS["Mission"..m.."Difficulty"])
							msntgt = tonumber(activity.GS["Mission" .. m .. "TargetPlayer"])
							msncon = tonumber(activity.GS["Mission" .. m .. "SourcePlayer"])
							break
						end
					end

					-- Show selected location dot
					local locpos = activity.registry.LocationPos[selectedLocation]
					if locpos ~= nil then
						if msn then
							local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_MissionDot.png";
							PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false);
						else
							local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_LocationDot.png";
							PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false);
						end

						--[[ Draw line to location
						local sx, sy = shippos.X, shippos.Y;
						local dx, dy = locpos.X, locpos.Y;
						local cx, cy = pos.X + 70, pos.Y;
						self:DrawDottedLine(cx + sx, cy + sy, cx + dx, cy + dy, "ControlPanel_Ship_RouteDot", 3);]]
					end

					-- Write security level
					local diff;

					if msn then
						local text;
						local offset = Vector(3, -topOfPage);
						text = "TARGET: " .. activity.registry.FactionNames[activity.factions.getPlayerFaction(activity, msntgt)];
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "CONTRACTOR: " .. activity.registry.FactionNames[activity.factions.getPlayerFaction(activity, msncon)];
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "MISSION: " .. activity.registry.MissionName[msntype];
						offset = offset - activity.drawing.drawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);

						diff = msndiff;
					else
						diff = activity.missionBoard.normalizeDifficulty(activity, activity.locations.getLocationSecurity(activity, activity.GS["Location"]) / 10);
					end

					-- As long as it isn't marked NOT playable, assume we can go.
					local playable = activity.registry.LocationPlayable[selectedLocation] ~= false;

					if playable then
						local text = "SECURITY: " .. string.upper(activity.constants.LocationDifficultyTexts[diff]);
						activity.drawing.drawString(text, pos + Vector(70, topOfPage), 136, 11, nil, nil, 1, nil, nil);
					else
						if activity.locations.isLocationHasAttribute(activity, selectedLocation, activity.constants.LocationAttributeTypes.TRADESTAR) then
							activity.drawing.drawString("TRADE STAR", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif activity.locations.isLocationHasAttribute(activity, selectedLocation, activity.constants.LocationAttributeTypes.BLACKMARKET) then
							activity.drawing.drawString("BLACK MARKET", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif activity.locations.isLocationHasAttribute(activity, selectedLocation, activity.constants.LocationAttributeTypes.SHIPYARD) then
							activity.drawing.drawString("SHIPYARD", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						end
					end
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("FLY TO LOCATION: ", pos + Vector(-138, lineOffset), 135, 40, nil, nil, nil, nil, nil);
					lineOffset = lineOffset + 22;

					if #locations > 0 then
						for i = locationListStart, locationListStart + self.locationsPerPage - 1 do
							local pname = activity.registry.LocationName[locations[i]];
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
				-----------------------------------------------------------------------
				if self.mode == self.modes.PLANET then
					local planets = {};
					local planetSelected = self.selectedPlanet;

					for i = 1, #activity.registry.Planet do
						planets[#planets + 1] = activity.registry.Planet[i];
					end

					for i = 1, #planets do
						for j = 1, #planets - 1 do
							if activity.registry.PlanetName[planets[j]] > activity.registry.PlanetName[planets[j + 1]] then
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
							-- Travel to another planet
							activity.GS["Planet"] = planets[planetSelected];
							activity.GS["Location"] = nil;
							activity.GS["Destination"] = nil;

							activity.GS["DestX"] = nil;
							activity.GS["DestY"] = nil;

							self:SetRandomOrbitLocation();
							self.selectedLocation = 1;
						end
					end

					local planetListStart = planetSelected - (planetSelected - 1) % self.planetsPerPage;

					-- Show current planet
					local locname = activity.registry.PlanetName[activity.GS["Planet"]];
					highBarLeftText = "NOW ORBITING: " .. (locname or "");
					lowBarCenterText = "U/D - Select planet, L/R - Mode, FIRE - Fly";

					-- Show current planet dot
					local locpos = activity.registry.PlanetPos[activity.GS["Planet"]]
					if locpos ~= nil then
						local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_CurrentLocation.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false);
					end

					-- Show selected planet dot
					local shppos = activity.registry.PlanetPos[planets[planetSelected]]
					if shppos ~= nil then
						local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_LocationDot.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + shppos + Vector(70, 0), path, 0, false, false);
					end

					if locpos ~= nil and shppos ~= nil then
						-- Draw line to location
						local sx, sy = locpos.X, locpos.Y;
						local dx, dy = shppos.X, shppos.Y;
						local cx, cy = pos.X + 70, pos.Y;
						local gap = 3;
						self:DrawWanderingDottedLine(cx + sx, cy + sy, cx + dx, cy + dy, Activity.PLAYER_NONE, gap, math.fmod(sx - dx, 6) - 3, math.fmod(sy - dy, 2 * math.pi), 10)
					end
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("WARP TO ANOTHER PLANET:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 22;
					-- Show planet list
					if #planets > 0 then
						for i = planetListStart, planetListStart + self.planetsPerPage - 1 do
							local pname = activity.registry.PlanetName[planets[i]]
							if pname ~= nil then
								if i == planetSelected then
									activity.drawing.drawString("> " .. pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil)
								else
									activity.drawing.drawString(pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil)
								end
								lineOffset = lineOffset + 11
							end
						end
					else
						activity.drawing.drawString("NO OTHER LOCATIONS", pos + Vector(-138, -49), 130, 12, nil, nil, nil, nil, nil);
					end

					self.selectedPlanet = planetSelected;
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.MISSIONS then
					-- Create CPU list
					local cpus = tonumber(activity.GS["ActiveCPUs"])

					local missions = {};
					local missionSelected = self.selectedMission;

					for i = 1, activity.constants.MaxMissions do
						if activity.GS["Mission" .. i .. "Location"] then
							local mission = {};
							mission.SourcePlayer = tonumber(activity.GS["Mission" .. i .. "SourcePlayer"]);
							mission.TargetPlayer = tonumber(activity.GS["Mission" .. i .. "TargetPlayer"]);
							mission.Difficulty = activity.missionBoard.getFullMissionDifficulty(activity, activity.GS["Mission" .. i .. "Location"], i);
							mission.Location = activity.GS["Mission" .. i .. "Location"];
							mission.Type = activity.GS["Mission" .. i .. "Type"];

							local rep = math.floor(tonumber(activity.GS["Participant" .. mission.SourcePlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.SourceFactionReputation = srep;
							mission.SourceFaction = activity.registry.FactionNames[activity.factions.getPlayerFaction(activity, mission.SourcePlayer)];

							local rep = math.floor(tonumber(activity.GS["Participant" .. mission.TargetPlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.TargetFactionRaputation = srep;
							mission.TargetFaction = activity.registry.FactionNames[activity.factions.getPlayerFaction(activity, mission.TargetPlayer)];

							mission.Description = activity.registry.MissionBriefingText[mission.Type];
							mission.GoldReward = activity.missionBoard.calculateReward(activity, activity.registry.MissionGoldRewardPerDifficulty[mission.Type], mission.Difficulty);
							mission.RepReward = activity.missionBoard.calculateReward(activity, activity.registry.MissionReputationRewardPerDifficulty[mission.Type], mission.Difficulty);
							table.insert(missions, mission);
						end
					end

					if up then
						-- Select planet
						missionSelected = missionSelected - 1
						if missionSelected < 1 then
							missionSelected = #missions
						end
					end

					if down then
						-- Select planet
						missionSelected = missionSelected + 1
						if missionSelected > #missions then
							missionSelected = 1
						end
					end

					if activity.firePressState[player] == activity.pressStates.FRESH then
						-- Find planet where mission is
						local planet = activity.registry.LocationPlanet[missions[missionSelected].Location]

						if activity.GS["Planet"] ~= planet then
							-- Move to planet if we're not there
							activity.GS["Planet"] = planet
							activity.GS["Location"] = nil
							activity.GS["Destination"] = nil

							self:SetRandomOrbitLocation()
							-- Recreate all lists
							resetLists = true
						end

						if activity.GS["Location"] ~= nil then
							local locpos = activity.registry.LocationPos[activity.GS["Location"]] or Vector()

							activity.GS["ShipX"] = math.floor(locpos.X)
							activity.GS["ShipY"] = math.floor(locpos.Y)
						else
							if activity.GS["ShipX"] == nil or activity.GS["ShipY"] == nil then
								self:SetRandomOrbitLocation()
							end
						end

						-- Fly to location
						activity.GS["Location"] = nil
						activity.GS["Destination"] = missions[missionSelected].Location

						local destpos = activity.registry.LocationPos[activity.GS["Destination"]] or Vector()

						activity.GS["DestX"] = math.floor(destpos.X)
						activity.GS["DestY"] = math.floor(destpos.Y)

						activity.GS["Distance"] = SceneMan:ShortestDistance(
							Vector(tonumber(activity.GS["ShipX"]), tonumber(activity.GS["ShipY"])),
							Vector(tonumber(activity.GS["DestX"]), tonumber(activity.GS["DestY"]))
						, true).Magnitude

						self.mode = self.modes.LOCATION
						self.setDestination = activity.GS["Destination"]
					end
					
					local mission = missions[missionSelected];
					local listStart = missionSelected - (missionSelected - 1) % self.missionsPerPage;

					-- Show faction list
					local lineOffset = topOfPage;
					for i = listStart, listStart + self.missionsPerPage - 1 do
						local mission = missions[i];
						if mission then
							local factionName = mission.SourceFaction;
							if factionName ~= nil then
								if i == missionSelected then
									activity.drawing.drawString("> " .. mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11)
									activity.drawing.drawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11)
								else
									activity.drawing.drawString(mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11)
									activity.drawing.drawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11)
								end
								lineOffset = lineOffset + 22;
							end
						end
					end

					-- Show selected mission info
					if mission then
						local lineOffset = topOfPage;
						activity.drawing.drawString("TARGET: " .. mission.TargetFaction, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("AT: " .. mission.Location, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("SECURITY: " .. activity.constants.LocationDifficultyTexts[mission.Difficulty], pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;

						activity.drawing.drawString("GOLD: " .. mission.GoldReward .. " oz", pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						activity.drawing.drawString("REPUTATION: " .. mission.RepReward, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;

						local text = mission.Description;
						text = activity.drawing.splitStringToFitWidth(text, 115, false);
						activity.drawing.drawString(text, pos + Vector(70, (lineOffset + 68) / 2), 115, 66, nil, nil, 1, 1)
						lineOffset = lineOffset + 11;
					end
					
					local page = math.ceil(missionSelected / self.missionsPerPage);
					local maxPages = math.ceil(#missions / self.missionsPerPage);
					highBarLeftText = "AVAILABLE MISSIONS: ";
					highBarRightText = page .. "/" .. maxPages;
					lowBarCenterText = "U/D - Select mission, L/R - Mode, FIRE - Fly";

					self.selectedMission = missionSelected;
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.REPUTATION then
					local factions = {};

					for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
						local faction = {};
						faction.Faction = activity.registry.FactionNames[activity.factions.getPlayerFaction(activity, i)];
						faction.Reputation = math.floor(tonumber(activity.GS["Participant" .. i .. "Reputation"]));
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

						local text
						text = faction.Faction;
						activity.drawing.drawString(text, pos + Vector(-138, lineOffset), 270, 11, nil, nil, 0);
						text = (faction.Reputation > 0 and "+" or "") .. faction.Reputation;
						activity.drawing.drawString(text, pos + Vector(138, lineOffset), 270, 11, nil, nil, 2);

						if faction.Reputation < activity.constants.ReputationHuntThreshold then
							local diff = math.floor(math.abs(faction.Reputation / activity.constants.ReputationPerDifficulty));
							diff = math.max(1, math.min(activity.constants.MaxDifficulty, diff));

							local text = "Sent " .. activity.constants.AssaultDifficultyTexts[diff] .. "s!";
							activity.drawing.drawString(text, pos + Vector(33, lineOffset + 6), 270, 11, true, nil, 0, 1);
						end

						lineOffset = lineOffset + 11;
					end

					highBarLeftText = "INTELLIGENCE REPORT";
					highBarRightText = maxPage > 1 and (self.reputationPage .. "/" .. maxPage) or "";
					lowBarCenterText = "U/D - Next/Prev Page, L/R - Mode";
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.BRAIN then
					if activity.GS["Brain" .. player .. "Detached"] == "True" then
						if tonumber(activity.GS["Time"]) % 2 == 0 then
							local text;
							text = "PLAYER " .. player + 1 .. " BRAIN DETACHED, ROBOT IN USE!"
							.. "\n" .. activity.GS["Brain" .. player .. "SkillPoints"] .. " POINTS AVAILABLE";
							activity.drawing.drawString(text, pos + Vector(0, 0), 270, 40, nil, nil, 1, 1);
						end
						lowBarCenterText = "L/R - Mode";
					else
						local skills = {};
						local selectedSkill = self.selectedSkillUpgrade;

						do
							local skill;

							skill = {};
							skill.Name = "Toughness";
							skill.Variable = "Brain" .. player .. "Toughness";
							skill.Description = "How much punishment your brain robot can take.";
							skill.Price = (tonumber(activity.GS[skill.Variable]) + 1) * 2;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Force field";
							skill.Variable = "Brain" .. player .. "Field";
							skill.Description = "Regeneration speed of force field.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Telekinesis";
							skill.Variable = "Brain" .. player .. "Telekinesis";
							skill.Description = "Telekinesis abilities and their power.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Scanning";
							skill.Variable = "Brain" .. player .. "Scanner";
							skill.Description = "Built-in scanner range.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Healing";
							skill.Variable = "Brain" .. player .. "Heal";
							skill.Description = "The strength of automatic healing of nearby allies.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Self-Healing";
							skill.Variable = "Brain" .. player .. "SelfHeal";
							skill.Description = "How many times brain-robot can fully heal itself.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Engineering";
							skill.Variable = "Brain" .. player .. "Fix";
							skill.Description = "How many times brain-robot can fix a weapon. Every level adds 3 charges.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);

							skill = {};
							skill.Name = "Quantum Splitter";
							skill.Variable = "Brain" .. player .. "Splitter";
							skill.Description = "Effectiveness of built-in quantum splitter matter processing.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
							table.insert(skills, skill);
						end

						if tonumber(activity.GS["Brain" .. player .. "Splitter"]) > 0 then
							local skill = {};
							skill.Name = "Quantum Storage";
							skill.Variable = "Brain" .. player .. "QuantumCapacity";
							skill.Description = "Capacity of built-in quantum storage.";
							skill.Price = tonumber(activity.GS[skill.Variable]) + 1;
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

						local current = tonumber(activity.GS[skills[selectedSkill].Variable]);
						local maximum = 5;
						local price = skills[selectedSkill].Price;
						local sklpts = tonumber(activity.GS["Brain" .. player .. "SkillPoints"]);

						if activity.firePressState[player] == activity.pressStates.FRESH then
							if current < maximum and price <= sklpts then
								activity.GS[skills[selectedSkill].Variable] = current + 1;
								activity.GS["Brain" .. player .. "SkillPoints"] = sklpts - price;
							end
						end

						local lineOffset = topOfPage;
						activity.drawing.drawString("LEVEL: " .. activity.GS["Brain" .. player .. "Level"], pos + Vector(-138, lineOffset), 270, 11);
						activity.drawing.drawString(activity.GS["Brain" .. player .. "Exp"] .. " / 250 EXP", pos + Vector(-3, lineOffset), 270, 11, nil, nil, 2);
						lineOffset = lineOffset + 16;

						if price <= sklpts or tonumber(activity.GS["Time"]) % 2 == 0 then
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
					end

					highBarRightText = "P" .. player + 1;
					highBarLeftText = "BRAIN SKILLS";
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.UPGRADE then
					-- Create upgrades list
					local upgrades = {};
					local selectedUpgrade = self.selectedUpgrade;

					do
						local upgrade;

						upgrade = {};
						upgrade.Name = "Cryo-chambers";
						upgrade.Variable = "PlayerVesselClonesCapacity";
						upgrade.Max = activity.registry.VesselMaxClonesCapacity[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies you can store.";
						upgrade.Price = activity.constants.ClonePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Storage";
						upgrade.Variable = "PlayerVesselStorageCapacity";
						upgrade.Max = activity.registry.VesselMaxStorageCapacity[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many items you can store.";
						upgrade.Price = activity.constants.StoragePrice;
						upgrade.Bundle = 5;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Life support";
						upgrade.Variable = "PlayerVesselLifeSupport";
						upgrade.Max = activity.registry.VesselMaxLifeSupport[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies can be active on ship simultaneously.";
						upgrade.Price = activity.constants.LifeSupportPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Communication";
						upgrade.Variable = "PlayerVesselCommunication";
						upgrade.Max = activity.registry.VesselMaxCommunication[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies you can control on planet surface.";
						upgrade.Price = activity.constants.CommunicationPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Engine";
						upgrade.Variable = "PlayerVesselSpeed";
						upgrade.Max = activity.registry.VesselMaxSpeed[activity.GS["PlayerVessel"]];
						upgrade.Description = "Speed of the vessel. Faster ships are harder to intercept.";
						upgrade.Price = activity.constants.EnginePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret systems";
						upgrade.Variable = "PlayerVesselTurrets";
						upgrade.Max = activity.registry.VesselMaxTurrets[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many turrets can be deployed inside the ship.";
						upgrade.Price = activity.constants.TurretPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret storage";
						upgrade.Variable = "PlayerVesselTurretStorage";
						upgrade.Max = activity.registry.VesselMaxTurretStorage[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many turrets can be stored in the ship.";
						upgrade.Price = activity.constants.TurretStoragePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb bays";
						upgrade.Variable = "PlayerVesselBombBays";
						upgrade.Max = activity.registry.VesselMaxBombBays[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bombs can be launched simultaneously.";
						upgrade.Price = activity.constants.BombBayPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb storage";
						upgrade.Variable = "PlayerVesselBombStorage";
						upgrade.Max = activity.registry.VesselMaxBombStorage[activity.GS["PlayerVessel"]];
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

					local current = tonumber(activity.GS[upgrades[selectedUpgrade].Variable]);
					local maximum = upgrades[selectedUpgrade].Max;
					local bundle = upgrades[selectedUpgrade].Bundle;
					local amount = math.min(maximum - current, bundle);
					local price = upgrades[selectedUpgrade].Price * amount;

					if activity.firePressState[player] == activity.pressStates.FRESH then
						if current < maximum and price <= activity.economy.getPlayerGold(activity, 0) then
							activity.GS[upgrades[selectedUpgrade].Variable] = current + amount;
							activity.economy.changePlayerGold(activity, -price);

							-- Re-init turrets panels to add new turrets to ship
							if selectedUpgrade == 6 then
								activity.panels.turrets:Create();
							end
						end
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("SELECT UPGRADE: ", pos + Vector(-138, lineOffset), 270, 11);
					lineOffset = lineOffset + 16;

					if price > activity.economy.getPlayerGold(activity, 0) then
						if tonumber(activity.GS["Time"]) % 2 == 0 then
							activity.drawing.drawString("FUNDS: " .. activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1)
						end
					else
						activity.drawing.drawString("FUNDS: " .. activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1)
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
						activity.drawing.drawString("Upgrade price: " .. price .. " oz", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1)
					else
						activity.drawing.drawString("Upgrade already maxxed", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1)
					end
					lineOffset = lineOffset + 17;

					local text = upgrades[selectedUpgrade].Description .. (amount > 1 and " ( x" .. amount .. " )" or "");
					text = activity.drawing.splitStringToFitWidth(text, 115, false);
					activity.drawing.drawString(text, pos + Vector(70, lineOffset), 115, 88, nil, nil, 1);
					lineOffset = lineOffset + 11;

					self.selectedUpgrade = selectedUpgrade;

					highBarLeftText = "UPGRADE SHIP";
					highBarRightText = activity.registry.VesselName[activity.GS["PlayerVessel"]];
					lowBarCenterText = "U/D - Select, L/R - Mode, FIRE - Upgrade";
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.SHIPYARD then
					local vessels = {};
					local vesselSelected = self.selectedShip;
					for i = 1, #activity.registry.Vessel do
						table.insert(vessels, activity.registry.Vessel[i]);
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
					local price = activity.registry.VesselPrice[id];
					local tradeInDeduction = activity.registry.VesselPrice[activity.GS["PlayerVessel"]] * activity.constants.ShipSellCoeff;
					local installFee = 0;
					local specLines = {};

					-- Procedurally index all of these values, which will look less ugly when a Vessel is an instantiated type.
					local maximumPrefix = "VesselMax";
					local referencePrefix = "VesselStart";
					local playerPrefix = "PlayerVessel";
					local upgradePostfixes = {
						"ClonesCapacity", "StorageCapacity", "LifeSupport",
						"Communication", "Speed", "Turrets",
						"TurretStorage", "BombBays", "BombStorage"
					};
					local priceKeys = {
						"ClonePrice", "StoragePrice", "LifeSupportPrice",
						"CommunicationPrice", "EnginePrice", "TurretPrice",
						"TurretStoragePrice", "BombBayPrice", "BombStoragePrice"
					};
					local upgradeLabels = {
						"Cryo", "Storage", "Life support",
						"Communication", "Engine", "Turrets",
						"Turret storage", "Bomb bays", "Bomb Storage"
					};

					for i = 1, #upgradePostfixes do
						local packageUnits = activity.registry[referencePrefix .. upgradePostfixes[i]][id];
						local currentUnits = tonumber(activity.GS[playerPrefix .. upgradePostfixes[i]]);
						local maximumUnits = activity.registry[maximumPrefix .. upgradePostfixes[i]][id];
						local actualUnits = packageUnits + currentUnits;
						local extraUnits = 0;

						if actualUnits > maximumUnits then
							extraUnits = actualUnits - maximumUnits;
							actualUnits = maximumUnits;
						end

						local purchaseUnits = actualUnits - packageUnits;

						if purchaseUnits < 0 then
							purchaseUnits = 0;
						end

						tradeInDeduction = tradeInDeduction + extraUnits * activity.constants[priceKeys[i]] * activity.constants.ShipSellCoeff;
						installFee = installFee + purchaseUnits * activity.constants[priceKeys[i]] * activity.constants.ShipDevInstallCoeff;

						table.insert(specLines, actualUnits .. " / " .. maximumUnits);
					end

					local total = price + installFee - tradeInDeduction;

					if activity.firePressState[player] == activity.pressStates.FRESH then
						local ok = true

						if activity.storage.countUsedClonesInArray(activity.Clones) > actcryo then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough storage to transfer clones"
							ok = false
						end

						if activity.storage.countUsedStorageInArray(activity.StorageItems) > actstor then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough storage to transfer items"
							ok = false
						end

						if activity.economy.getPlayerGold(activity, 0) < total then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough gold"
							ok = false
						end

						if ok then
							-- Pay
							activity.economy.changePlayerGold(activity, -total)

							-- Clear turrets pos
							local count = tonumber(activity.GS["PlayerVesselTurrets"])
							for i = 1, count do
								activity.GS["Actors - Turret" .. i .. "X"] = nil
								activity.GS["Actors - Turret" .. i .. "Y"] = nil
							end

							-- Assign new ship
							activity.GS["PlayerVessel"] = id;

							activity.GS["PlayerVesselStorageCapacity"] = actstor;
							activity.GS["PlayerVesselClonesCapacity"] = actcryo;
							activity.GS["PlayerVesselLifeSupport"] = actlife;
							activity.GS["PlayerVesselCommunication"] = actcomm;
							activity.GS["PlayerVesselSpeed"] = actengn;
							activity.GS["PlayerVesselTurrets"] = actturr;
							activity.GS["PlayerVesselTurretStorage"] = actturs;
							activity.GS["PlayerVesselBombBays"] = actbmbb;
							activity.GS["PlayerVesselBombStorage"] = actbmbs;
							
							activity.GS["Scene"] = activity.registry.VesselScene[activity.GS["PlayerVessel"]];
							for _, panel in pairs(activity.panels) do
								panel:Destroy();
							end
							local actors = {};

							for actor in MovableMan.Actors do
								if actor.PresetName ~= "Brain Case" and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
									table.insert(actors, actor);
								end
							end

							activity.sceneToLaunch = activity.GS["Scene"];
							activity.modeToLaunch = "Tactics";
							activity.onboardToSerialize = actors;
						end
					end

					local lineOffset = topOfPage;
					activity.drawing.drawString("SELECT SHIP:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 11;

					for i = 1, #vessels do
						local id = vessels[i]

						if i == vesselSelected then
							activity.drawing.drawString("> " .. activity.registry.VesselName[id], pos + Vector(-138, lineOffset), 135, 11)
						else
							activity.drawing.drawString(activity.registry.VesselName[id], pos + Vector(-138, lineOffset), 135, 11)
						end
						lineOffset = lineOffset + 11;
					end
					
					local lineOffset = -topOfPage;
					activity.drawing.drawString("BASE PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					activity.drawing.drawString(tostring(price) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;

					activity.drawing.drawString("YOUR PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					activity.drawing.drawString(tostring(total) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;

					activity.drawing.drawString("FUNDS: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					activity.drawing.drawString(activity.economy.getPlayerGold(activity, 0) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;
					
					local lineOffset = topOfPage;
					activity.drawing.drawString("SPECIFICATIONS:", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1)
					lineOffset = lineOffset + 17;
					for i = 1, #specLines do
						activity.drawing.drawString(upgradeLabels[i] .. ": ", pos + Vector(9, lineOffset), 123, 11, nil, nil, 0)
						activity.drawing.drawString(specLines[i], pos + Vector(132, lineOffset), 123, 11, nil, nil, 2)
						lineOffset = lineOffset + 11;
					end

					self.selectedShip = vesselSelected;
					
					highBarLeftText = "PURCHASE SHIP";
					lowBarCenterText = "U/D - Select ship, L/R - Mode, FIRE - Buy ship";
				end
				-----------------------------------------------------------------------

				if not activity.encounter then
					if cont:IsState(Controller.PRESS_LEFT) then
						self.mode = self.mode - 1
						self.selectedItem = 1
						self.lastSelectedItem = 0

						if self.mode == -1 then
							self.mode = self.modes.REPORT
						end
					end

					if cont:IsState(Controller.PRESS_RIGHT) then
						self.mode = self.mode + 1
						self.selectedItem = 1
						self.lastSelectedItem = 0

						if activity.locations.isLocationHasAttribute(activity, activity.GS["Location"], activity.constants.LocationAttributeTypes.SHIPYARD) then
							if self.mode == 8 then
								self.mode = self.modes.SHIPYARD
							end
						else
							if self.mode == 6 then
								self.mode = self.modes.BRAIN
							end
						end
					end
				else
					self.mode = self.modes.REPORT
				end

				if self.messageText then
					if tonumber(activity.GS["Time"]) <= self.messageTime + self.messagePeriod then
						lowBarPalette = activity.drawing.menuDeniedIdle;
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
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship.png";
		local rotation = 0;
		local hflip = false;
		local vflip = false;
		PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(player, pos, path, rotation, hflip, vflip) });
	end

	if panelActor then
		panelActor.Health = 100;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:DrawDottedLine(x1, y1, x2, y2, player, interval)
	local i = SceneMan:ShortestDistance(Vector(x1, y1), Vector(x2, y2), true).Magnitude

	local ax = (x2 - x1) / i * interval
	local ay = (y2 - y1) / i * interval

	local x = x1
	local y = y1

	i = math.floor(i)

	for i = 1, i, interval do
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_RouteDot.png";
		PrimitiveMan:DrawBitmapPrimitive(player, Vector(x, y), path, 0, false, false);

		x = x + ax
		y = y + ay
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ShipPanel:DrawWanderingDottedLine(x1, y1, x2, y2, player, interval, w, p, scale)
	local i = SceneMan:ShortestDistance(Vector(x1, y1), Vector(x2, y2), true).Magnitude
	local t = 0

	local startOffsetX, startOffsetY = -math.cos(p) * scale, -math.sin(p) * scale
	local endOffsetX, endOffsetY = -math.cos(p + w) * scale, -math.sin(p + w) * scale

	while t < 1 do
		local pos = Vector(
			x1 + (x2 - x1) * t + startOffsetX + (endOffsetX - startOffsetX) * t + math.cos(p + w * t) * scale,
			y1 + (y2 - y1) * t + startOffsetY + (endOffsetY - startOffsetY) * t + math.sin(p + w * t) * scale
		)
		
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_RouteDot.png";
		PrimitiveMan:DrawBitmapPrimitive(player, pos, path, 0, false, false);

		t = t + interval / math.min(math.abs(math.sqrt(
			((x2 - x1) + (endOffsetX - startOffsetX) - math.sin(p + w * t) * w * scale) ^ 2 +
			((y2 - y1) + (endOffsetY - startOffsetY) + math.cos(p + w * t) * w * scale) ^ 2
		)), i)
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return ShipPanel;
