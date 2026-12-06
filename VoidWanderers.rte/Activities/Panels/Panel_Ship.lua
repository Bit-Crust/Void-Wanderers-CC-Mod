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
			panelActor.Team = CF.PlayerTeam;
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

				if activity.HoldTimer[player + 1]:IsPastSimMS(CF.KeyRepeatDelay) then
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
					CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X + 141, pos.Y + 71, CF.MenuNormalIdle);
				else
					CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 70, pos.X, pos.Y + 71, CF.MenuNormalIdle);
					if self.mode == self.modes.PLANET then
						local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_GalaxyBackA.png";
						PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
					else
						if self.mode == self.modes.LOCATION then
							local path = CF.PlanetGlow[activity.GS["Planet"]];
							PrimitiveMan.DrawPrimitives(PrimitiveMan, DrawBlendMode.NoBlend, 080, 080, 080, 080, { BitmapPrimitive(Activity.PLAYER_NONE, pos + Vector(70, 0), path, 0, false, false) });
						else
							CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X + 0, pos.Y - 70, pos.X + 141, pos.Y + 71, CF.MenuNormalIdle);
						end
					end
				end

				local highBarLeftText = "";
				local highBarCenterText = "";
				local highBarRightText = "";
				local highBarPalette = CF.MenuNormalIdle;

				local lowBarCenterText = "";
				local lowBarPalette = CF.MenuNormalIdle;
				
				local linesPerPage = 12;
				local topOfPage = -68;

				-----------------------------------------------------------------------
				if self.mode == self.modes.REPORT then
					if not activity.vesselData.dialog then
						highBarCenterText = "REPORT";
						lowBarCenterText = "Press DOWN to save game";

						local lineOffset = topOfPage;

						CF.DrawString("AVAILABLE GOLD: " .. CF.GetPlayerGold(activity.GS, 0), pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;
						CF.DrawString("-----------------------------------------------------------------------", pos + Vector(0, lineOffset), 276, 11, nil, nil, 1);
						lineOffset = lineOffset + 11;

						local fullReport = "";
						
						for i = 1, CF.MaxMissionReportLines do
							local reportLine = activity.GS["MissionReport" .. i] or "";
							fullReport = fullReport .. CF.SplitStringToFitWidth(reportLine, 276, false);
							fullReport = fullReport .. "\n";
						end
					
						CF.DrawString(fullReport, pos + Vector(0, lineOffset), 276, 110, nil, nil, 1, 0);

						if cont:IsState(Controller.PRESS_DOWN) then
							-- Save all items
							for item in MovableMan.Items do
								if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
									local count = CF.CountUsedStorageInArray(activity.StorageItems);

									if count < tonumber(activity.GS["PlayerVesselStorageCapacity"]) then
										CF.PutItemToStorageArray(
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

							CF.SetStorageArray(activity.GS, activity.StorageItems);
							activity.formToLoad = "FormSave.lua";
							activity.sceneToLaunch = "Void Wanderers";
							activity.modeToLaunch = "Strategy";
							activity.onboardToSerialize = actors;
						end
					else
						local lineOffset = topOfPage;
						local message = CF.SplitStringToFitWidth(activity.vesselData.dialog.message, 276, false);
						local offset = CF.DrawString(message, pos + Vector(0, lineOffset), 276, 135, nil, nil, 1);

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
							offset = offset + CF.DrawString(message, pos + Vector(-137, -55) + offset, 276, 135);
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

					for i = 1, #CF.Location do
						if CF.LocationPlanet[CF.Location[i]] == activity.GS["Planet"] then
							locations[#locations + 1] = CF.Location[i]
						end
					end

					-- Sort location list
					for i = 1, #locations do
						for j = 1, #locations - 1 do
							if
								CF.LocationName[locations[j]]
								> CF.LocationName[locations[j + 1]]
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
							local destpos = CF.LocationPos[activity.GS["Destination"]] or Vector();
							activity.GS["DestX"] = tonumber(math.floor(destpos.X));
							activity.GS["DestY"] = tonumber(math.floor(destpos.Y));

							activity.GS["Distance"] = CF.Dist(Vector(tonumber(activity.GS["ShipX"]), tonumber(activity.GS["ShipY"])), destpos);
						end
					end

					local locationListStart = self.selectedLocation - (self.selectedLocation - 1) % self.locationsPerPage;

					if activity.GS["Destination"] ~= nil then
						local scale = CF.PlanetScale[activity.GS["Planet"]] or 1;
						local dst = tostring(math.ceil(tonumber(activity.GS["Distance"]) * CF.KmPerPixel * scale));
						local destinationName = CF.LocationName[activity.GS["Destination"]];
						highBarLeftText = "EN ROUTE TO: " .. (destinationName or "Unknown");
						highBarRightText = (dst and (dst .. " km") or "");
					else
						local locationName = CF.LocationName[activity.GS["Location"]];
						highBarLeftText = "CURRENT LOCATION: " .. (locationName or "Distant orbit");
					end
					
					lowBarCenterText = "U/D - Select location, L/R - Mode, FIRE - Fly";

					-- Select green current location preset if we're on mission location
					local msn = false

					-- If we have mission in that location then draw red dot
					for m = 1, CF.MaxMissions do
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
					for m = 1, CF.MaxMissions do
						if selectedLocation == activity.GS["Mission" .. m .. "Location"] then
							msn = true
							msntype = activity.GS["Mission" .. m .. "Type"]
							msndiff = CF.GetFullMissionDifficulty(activity.GS, activity.GS["Mission" .. m .. "Location"], m) --tonumber(activity.GS["Mission"..m.."Difficulty"])
							msntgt = tonumber(activity.GS["Mission" .. m .. "TargetPlayer"])
							msncon = tonumber(activity.GS["Mission" .. m .. "SourcePlayer"])
							break
						end
					end

					-- Show selected location dot
					local locpos = CF.LocationPos[selectedLocation]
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
						text = "TARGET: " .. CF.FactionNames[CF.GetPlayerFaction(activity.GS, msntgt)];
						offset = offset - CF.DrawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "CONTRACTOR: " .. CF.FactionNames[CF.GetPlayerFaction(activity.GS, msncon)];
						offset = offset - CF.DrawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);
						text = "MISSION: " .. CF.MissionName[msntype];
						offset = offset - CF.DrawString(text, pos + offset, 136, 33, nil, nil, nil, 2, nil);

						diff = msndiff;
					else
						diff = CF.NormalizeDifficulty(CF.GetLocationSecurity(activity.GS, activity.GS["Location"]) / 10);
					end

					-- As long as it isn't marked NOT playable, assume we can go.
					local playable = CF.LocationPlayable[selectedLocation] ~= false;

					if playable then
						local text = "SECURITY: " .. string.upper(CF.LocationDifficultyTexts[diff]);
						CF.DrawString(text, pos + Vector(70, topOfPage), 136, 11, nil, nil, 1, nil, nil);
					else
						if CF.IsLocationHasAttribute(selectedLocation, CF.LocationAttributeTypes.TRADESTAR) then
							CF.DrawString("TRADE STAR", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif CF.IsLocationHasAttribute(selectedLocation, CF.LocationAttributeTypes.BLACKMARKET) then
							CF.DrawString("BLACK MARKET", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						elseif CF.IsLocationHasAttribute(selectedLocation, CF.LocationAttributeTypes.SHIPYARD) then
							CF.DrawString("SHIPYARD", pos + Vector(70, -71), 136, 11, nil, nil, 1, nil, nil);
						end
					end
					
					local lineOffset = topOfPage;
					CF.DrawString("FLY TO LOCATION: ", pos + Vector(-138, lineOffset), 135, 40, nil, nil, nil, nil, nil);
					lineOffset = lineOffset + 22;

					if #locations > 0 then
						for i = locationListStart, locationListStart + self.locationsPerPage - 1 do
							local pname = CF.LocationName[locations[i]];
							if pname ~= nil then
								local prefix = (i == self.selectedLocation and "> " or "");
								CF.DrawString(prefix .. pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil);
								lineOffset = lineOffset + 11;
							end
						end
					else
						CF.DrawString("--NO OTHER LOCATIONS--", pos + Vector(-138, (lineOffset - topOfPage) / 2), 135, 11, nil, nil, 1, 1);
					end
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.PLANET then
					local planets = {};
					local planetSelected = self.selectedPlanet;

					for i = 1, #CF.Planet do
						planets[#planets + 1] = CF.Planet[i];
					end

					for i = 1, #planets do
						for j = 1, #planets - 1 do
							if CF.PlanetName[planets[j]] > CF.PlanetName[planets[j + 1]] then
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
					local locname = CF.PlanetName[activity.GS["Planet"]];
					highBarLeftText = "NOW ORBITING: " .. (locname or "");
					lowBarCenterText = "U/D - Select planet, L/R - Mode, FIRE - Fly";

					-- Show current planet dot
					local locpos = CF.PlanetPos[activity.GS["Planet"]]
					if locpos ~= nil then
						local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Ship_CurrentLocation.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos + locpos + Vector(70, 0), path, 0, false, false);
					end

					-- Show selected planet dot
					local shppos = CF.PlanetPos[planets[planetSelected]]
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
					CF.DrawString("WARP TO ANOTHER PLANET:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 22;
					-- Show planet list
					if #planets > 0 then
						for i = planetListStart, planetListStart + self.planetsPerPage - 1 do
							local pname = CF.PlanetName[planets[i]]
							if pname ~= nil then
								if i == planetSelected then
									CF.DrawString("> " .. pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil)
								else
									CF.DrawString(pname, pos + Vector(-138, lineOffset), 135, 11, nil, nil, nil, nil, nil)
								end
								lineOffset = lineOffset + 11
							end
						end
					else
						CF.DrawString("NO OTHER LOCATIONS", pos + Vector(-138, -49), 130, 12, nil, nil, nil, nil, nil);
					end

					self.selectedPlanet = planetSelected;
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.MISSIONS then
					-- Create CPU list
					local cpus = tonumber(activity.GS["ActiveCPUs"])

					local missions = {};
					local missionSelected = self.selectedMission;

					for i = 1, CF.MaxMissions do
						if activity.GS["Mission" .. i .. "Location"] then
							local mission = {};
							mission.SourcePlayer = tonumber(activity.GS["Mission" .. i .. "SourcePlayer"]);
							mission.TargetPlayer = tonumber(activity.GS["Mission" .. i .. "TargetPlayer"]);
							mission.Difficulty = CF.GetFullMissionDifficulty(activity.GS, activity.GS["Mission" .. i .. "Location"], i);
							mission.Location = activity.GS["Mission" .. i .. "Location"];
							mission.Type = activity.GS["Mission" .. i .. "Type"];

							local rep = math.floor(tonumber(activity.GS["Participant" .. mission.SourcePlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.SourceFactionReputation = srep;
							mission.SourceFaction = CF.FactionNames[CF.GetPlayerFaction(activity.GS, mission.SourcePlayer)];

							local rep = math.floor(tonumber(activity.GS["Participant" .. mission.TargetPlayer .. "Reputation"]));
							local srep = (rep > 0 and "+" or "") .. tostring(rep);
							mission.TargetFactionRaputation = srep;
							mission.TargetFaction = CF.FactionNames[CF.GetPlayerFaction(activity.GS, mission.TargetPlayer)];

							mission.Description = CF.MissionBriefingText[mission.Type];
							mission.GoldReward = CF.CalculateReward(CF.MissionGoldRewardPerDifficulty[mission.Type], mission.Difficulty);
							mission.RepReward = CF.CalculateReward(CF.MissionReputationRewardPerDifficulty[mission.Type], mission.Difficulty);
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
						local planet = CF.LocationPlanet[missions[missionSelected].Location]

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
							local locpos = CF.LocationPos[activity.GS["Location"]] or Vector()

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

						local destpos = CF.LocationPos[activity.GS["Destination"]] or Vector()

						activity.GS["DestX"] = math.floor(destpos.X)
						activity.GS["DestY"] = math.floor(destpos.Y)

						activity.GS["Distance"] = CF.Dist(
							Vector(tonumber(activity.GS["ShipX"]), tonumber(activity.GS["ShipY"])),
							Vector(tonumber(activity.GS["DestX"]), tonumber(activity.GS["DestY"]))
						)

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
									CF.DrawString("> " .. mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11)
									CF.DrawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11)
								else
									CF.DrawString(mission.SourceFaction, pos + Vector(-137, lineOffset), 135, 11)
									CF.DrawString("    VS " .. mission.TargetFaction, pos + Vector(-137, lineOffset + 11), 135, 11)
								end
								lineOffset = lineOffset + 22;
							end
						end
					end

					-- Show selected mission info
					if mission then
						local lineOffset = topOfPage;
						CF.DrawString("TARGET: " .. mission.TargetFaction, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						CF.DrawString("AT: " .. mission.Location, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						CF.DrawString("SECURITY: " .. CF.LocationDifficultyTexts[mission.Difficulty], pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;

						CF.DrawString("GOLD: " .. mission.GoldReward .. " oz", pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;
						CF.DrawString("REPUTATION: " .. mission.RepReward, pos + Vector(3, lineOffset), 135, 11)
						lineOffset = lineOffset + 11;

						local text = mission.Description;
						text = CF.SplitStringToFitWidth(text, 115, false);
						CF.DrawString(text, pos + Vector(70, (lineOffset + 68) / 2), 115, 66, nil, nil, 1, 1)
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
						faction.Faction = CF.FactionNames[CF.GetPlayerFaction(activity.GS, i)];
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
						CF.DrawString(text, pos + Vector(-138, lineOffset), 270, 11, nil, nil, 0);
						text = (faction.Reputation > 0 and "+" or "") .. faction.Reputation;
						CF.DrawString(text, pos + Vector(138, lineOffset), 270, 11, nil, nil, 2);

						if faction.Reputation < CF.ReputationHuntThreshold then
							local diff = math.floor(math.abs(faction.Reputation / CF.ReputationPerDifficulty));
							diff = math.max(1, math.min(CF.MaxDifficulty, diff));

							local text = "Sent " .. CF.AssaultDifficultyTexts[diff] .. "s!";
							CF.DrawString(text, pos + Vector(33, lineOffset + 6), 270, 11, true, nil, 0, 1);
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
							CF.DrawString(text, pos + Vector(0, 0), 270, 40, nil, nil, 1, 1);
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
						CF.DrawString("LEVEL: " .. activity.GS["Brain" .. player .. "Level"], pos + Vector(-138, lineOffset), 270, 11);
						CF.DrawString(activity.GS["Brain" .. player .. "Exp"] .. " / 250 EXP", pos + Vector(-3, lineOffset), 270, 11, nil, nil, 2);
						lineOffset = lineOffset + 16;

						if price <= sklpts or tonumber(activity.GS["Time"]) % 2 == 0 then
							CF.DrawString("POINTS: " .. sklpts, pos + Vector(-70, lineOffset), 270, 11, nil, nil, 1);
						end
						lineOffset = lineOffset + 17;

						for i = 1, #skills do
							if i == selectedSkill then
								CF.DrawString("> " .. skills[i].Name, pos + Vector(-138, lineOffset), 130, 11);
							else
								CF.DrawString(skills[i].Name, pos + Vector(-138, lineOffset), 130, 11);
							end
							lineOffset = lineOffset + 11;
						end
						
						local lineOffset = topOfPage;
						CF.DrawString("Current level: ", pos + Vector(3, lineOffset), 270, 11);
						CF.DrawString(current .. " / " .. maximum, pos + Vector(138, lineOffset), 270, 11, nil, nil, 2);
						lineOffset = lineOffset + 16;

						if current < maximum then
							CF.DrawString("Skill price: " .. skills[selectedSkill].Price .. " pts", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1);
						else
							CF.DrawString("Skill already maxxed", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1);
						end
						lineOffset = lineOffset + 17;
						
						local text = skills[selectedSkill].Description;
						text = CF.SplitStringToFitWidth(text, 115, false);
						CF.DrawString(text, pos + Vector(70, lineOffset), 115, 110, nil, nil, 1);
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
						upgrade.Max = CF.VesselMaxClonesCapacity[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies you can store.";
						upgrade.Price = CF.ClonePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Storage";
						upgrade.Variable = "PlayerVesselStorageCapacity";
						upgrade.Max = CF.VesselMaxStorageCapacity[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many items you can store.";
						upgrade.Price = CF.StoragePrice;
						upgrade.Bundle = 5;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Life support";
						upgrade.Variable = "PlayerVesselLifeSupport";
						upgrade.Max = CF.VesselMaxLifeSupport[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies can be active on ship simultaneously.";
						upgrade.Price = CF.LifeSupportPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Communication";
						upgrade.Variable = "PlayerVesselCommunication";
						upgrade.Max = CF.VesselMaxCommunication[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bodies you can control on planet surface.";
						upgrade.Price = CF.CommunicationPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Engine";
						upgrade.Variable = "PlayerVesselSpeed";
						upgrade.Max = CF.VesselMaxSpeed[activity.GS["PlayerVessel"]];
						upgrade.Description = "Speed of the vessel. Faster ships are harder to intercept.";
						upgrade.Price = CF.EnginePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret systems";
						upgrade.Variable = "PlayerVesselTurrets";
						upgrade.Max = CF.VesselMaxTurrets[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many turrets can be deployed inside the ship.";
						upgrade.Price = CF.TurretPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Turret storage";
						upgrade.Variable = "PlayerVesselTurretStorage";
						upgrade.Max = CF.VesselMaxTurretStorage[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many turrets can be stored in the ship.";
						upgrade.Price = CF.TurretStoragePrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb bays";
						upgrade.Variable = "PlayerVesselBombBays";
						upgrade.Max = CF.VesselMaxBombBays[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bombs can be launched simultaneously.";
						upgrade.Price = CF.BombBayPrice;
						upgrade.Bundle = 1;
						table.insert(upgrades, upgrade);

						upgrade = {};
						upgrade.Name = "Bomb storage";
						upgrade.Variable = "PlayerVesselBombStorage";
						upgrade.Max = CF.VesselMaxBombStorage[activity.GS["PlayerVessel"]];
						upgrade.Description = "How many bombs can be stored in the ship.";
						upgrade.Price = CF.BombStoragePrice;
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
						if current < maximum and price <= CF.GetPlayerGold(activity.GS, 0) then
							activity.GS[upgrades[selectedUpgrade].Variable] = current + amount;
							CF.ChangePlayerGold(activity.GS, -price);

							-- Re-init turrets panels to add new turrets to ship
							if selectedUpgrade == 6 then
								activity.panels.turrets:Create();
							end
						end
					end

					local lineOffset = topOfPage;
					CF.DrawString("SELECT UPGRADE: ", pos + Vector(-138, lineOffset), 270, 11);
					lineOffset = lineOffset + 16;

					if price > CF.GetPlayerGold(activity.GS, 0) then
						if tonumber(activity.GS["Time"]) % 2 == 0 then
							CF.DrawString("FUNDS: " .. CF.GetPlayerGold(activity.GS, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1)
						end
					else
						CF.DrawString("FUNDS: " .. CF.GetPlayerGold(activity.GS, 0) .. " oz", pos + Vector(-70, lineOffset), 135, 11, nil, nil, 1)
					end
					lineOffset = lineOffset + 17;

					for i = 1, #upgrades do
						if i == selectedUpgrade then
							CF.DrawString("> " .. upgrades[i].Name, pos + Vector(-138, lineOffset), 135, 11);
						else
							CF.DrawString(upgrades[i].Name, pos + Vector(-138, lineOffset), 135, 11);
						end
						lineOffset = lineOffset + 11;
					end

					local lineOffset = topOfPage;
					CF.DrawString("Current: ", pos + Vector(3, lineOffset), 135, 11);
					CF.DrawString(current .. " / " .. maximum, pos + Vector(138, lineOffset), 135, 11, nil, nil, 2);
					lineOffset = lineOffset + 16;

					if current < maximum then
						CF.DrawString("Upgrade price: " .. price .. " oz", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1)
					else
						CF.DrawString("Upgrade already maxxed", pos + Vector(70, lineOffset), 125, 11, nil, nil, 1)
					end
					lineOffset = lineOffset + 17;

					local text = upgrades[selectedUpgrade].Description .. (amount > 1 and " ( x" .. amount .. " )" or "");
					text = CF.SplitStringToFitWidth(text, 115, false);
					CF.DrawString(text, pos + Vector(70, lineOffset), 115, 88, nil, nil, 1);
					lineOffset = lineOffset + 11;

					self.selectedUpgrade = selectedUpgrade;

					highBarLeftText = "UPGRADE SHIP";
					highBarRightText = CF.VesselName[activity.GS["PlayerVessel"]];
					lowBarCenterText = "U/D - Select, L/R - Mode, FIRE - Upgrade";
				end
				-----------------------------------------------------------------------
				if self.mode == self.modes.SHIPYARD then
					local vessels = {};
					local vesselSelected = self.selectedShip;
					for i = 1, #CF.Vessel do
						table.insert(vessels, CF.Vessel[i]);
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
					local price = CF.VesselPrice[id];
					local tradeInDeduction = CF.VesselPrice[activity.GS["PlayerVessel"]] * CF.ShipSellCoeff;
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
						local packageUnits = CF[referencePrefix .. upgradePostfixes[i]][id];
						local currentUnits = tonumber(activity.GS[playerPrefix .. upgradePostfixes[i]]);
						local maximumUnits = CF[maximumPrefix .. upgradePostfixes[i]][id];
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

						tradeInDeduction = tradeInDeduction + extraUnits * CF[priceKeys[i]] * CF.ShipSellCoeff;
						installFee = installFee + purchaseUnits * CF[priceKeys[i]] * CF.ShipDevInstallCoeff;

						table.insert(specLines, actualUnits .. " / " .. maximumUnits);
					end

					local total = price + installFee - tradeInDeduction;

					if activity.firePressState[player] == activity.pressStates.FRESH then
						local ok = true

						if CF.CountUsedClonesInArray(activity.Clones) > actcryo then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough storage to transfer clones"
							ok = false
						end

						if CF.CountUsedStorageInArray(activity.StorageItems) > actstor then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough storage to transfer items"
							ok = false
						end

						if CF.GetPlayerGold(activity.GS, 0) < total then
							self.messageTime = tonumber(activity.GS["Time"])
							self.messageText = "Not enough gold"
							ok = false
						end

						if ok then
							-- Pay
							CF.ChangePlayerGold(activity.GS, -total)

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
							
							activity.GS["Scene"] = CF.VesselScene[activity.GS["PlayerVessel"]];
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
					CF.DrawString("SELECT SHIP:", pos + Vector(-138, lineOffset), 135, 11);
					lineOffset = lineOffset + 11;

					for i = 1, #vessels do
						local id = vessels[i]

						if i == vesselSelected then
							CF.DrawString("> " .. CF.VesselName[id], pos + Vector(-138, lineOffset), 135, 11)
						else
							CF.DrawString(CF.VesselName[id], pos + Vector(-138, lineOffset), 135, 11)
						end
						lineOffset = lineOffset + 11;
					end
					
					local lineOffset = -topOfPage;
					CF.DrawString("BASE PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					CF.DrawString(tostring(price) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;

					CF.DrawString("YOUR PRICE: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					CF.DrawString(tostring(total) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;

					CF.DrawString("FUNDS: ", pos + Vector(-138, lineOffset), 135, 11, nil, nil, 0, 2)
					CF.DrawString(CF.GetPlayerGold(activity.GS, 0) .. " oz", pos + Vector(-3, lineOffset), 135, 11, nil, nil, 2, 2)
					lineOffset = lineOffset - 11;
					
					local lineOffset = topOfPage;
					CF.DrawString("SPECIFICATIONS:", pos + Vector(70, lineOffset), 135, 11, nil, nil, 1)
					lineOffset = lineOffset + 17;
					for i = 1, #specLines do
						CF.DrawString(upgradeLabels[i] .. ": ", pos + Vector(9, lineOffset), 123, 11, nil, nil, 0)
						CF.DrawString(specLines[i], pos + Vector(132, lineOffset), 123, 11, nil, nil, 2)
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

						if CF.IsLocationHasAttribute(activity.GS["Location"], CF.LocationAttributeTypes.SHIPYARD) then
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
						lowBarPalette = CF.MenuDeniedIdle;
						lowBarCenterText = self.messageText;
					end
				end

				CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y - 84, pos.X + 141, pos.Y - 70, highBarPalette);
				CF.DrawMenuBox(Activity.PLAYER_NONE, pos.X - 141, pos.Y + 71, pos.X + 141, pos.Y + 85, lowBarPalette);

				CF.DrawString(highBarLeftText, pos + Vector(-138, -77), 276, 11, nil, nil, 0, 1);
				CF.DrawString(highBarCenterText, pos + Vector(0, -77), 276, 11, nil, nil, 1, 1);
				CF.DrawString(highBarRightText, pos + Vector(138, -77), 276, 11, nil, nil, 2, 1);

				CF.DrawString(lowBarCenterText, pos + Vector(0, 78), 276, 11, nil, nil, 1, 1);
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
	local i = CF.Dist(Vector(x1, y1), Vector(x2, y2))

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
	local i = CF.Dist(Vector(x1, y1), Vector(x2, y2))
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
