local TurretsPanel = {};

function TurretsPanel:Initialize(activity)
	self.activity = activity;
end

function TurretsPanel:Create()
	local activity = self.activity;
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);

	self.positions = {};

	for i = 1, count do
		local x = tonumber(activity.GS["Actors - Turret" .. i .. "X"]);
		local y = tonumber(activity.GS["Actors - Turret" .. i .. "Y"]);

		if x ~= nil and y ~= nil then
			self.positions[i] = Vector(x, y);
		else
			self.positions[i] = activity.AwayTeamPos[i];
		end
	end

	local panels = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Turret Control Panel" and not actor.ToDelete then
			table.insert(panels, actor);
		end
	end end

	self.actors = {};

	for i = 1, count do
		local panelActor = nil;

		for index, panel in ipairs(self.positions[i] and panels or {}) do
			if SceneMan:ShortestDistance(panel.Pos, self.positions[i], true).Magnitude < 10 then
				panelActor = table.remove(panels, index);
				break;
			end
		end

		if not panelActor and self.positions[i] then
			panelActor = CreateActor("Turret Control Panel");
			panelActor.Pos = self.positions[i];
			panelActor.Team = Activity.TEAM_1;
			MovableMan:AddActor(panelActor);
		end

		self.actors[i] = panelActor and MOHandle(panelActor);
	end

	for _, panel in ipairs(panels) do
		panel.ToDelete = true;
	end

	self.editMode = {};
	self.initialized = {};
	for i = 1, count do
		self.editMode[i] = false;
		self.initialized[i] = false;
	end

	activity.Turrets = activity.storage.getTurretsArray(activity);
	self.linesPerPage = 4;
end

function TurretsPanel:Destroy()
	for _, handle in pairs(self.actors or {}) do
		local panelActor = handle:actor();

		if panelActor then
			panelActor.ToDelete = true;
		end
	end

	self.actors = {};
end

function TurretsPanel:Update()
	local activity = self.activity;
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);

	for turr = 1, count do
		local panelActor = self.actors[turr] and self.actors[turr]:actor();

		if panelActor then
			local showIdle = true;
			local empty = true;

			if activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil then
				empty = false;
			end

			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local act = activity:GetControlledActor(player);

				if
					act
					and MovableMan:IsActor(act)
					and act.ID == panelActor.ID
				then
					showIdle = false;

					local pos = self.positions[turr];
					local cont = activity:GetPlayerController(player);

					if self.editMode[turr] then
						if not self.initialized[turr] then
							if #activity.Turrets > 0 then
								self.selectedTurret = 1;
							else
								self.selectedTurret = 0;
							end

							self.storageSelectedItem = 1;

							self.initialized[turr] = true;
						end

						if activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil then
							if activity.Turrets[#activity.Turrets]["Preset"] ~= "Remove turret" then
								local n = #activity.Turrets + 1;

								activity.Turrets[n] = {};
								activity.Turrets[n]["Preset"] = "Remove turret";
								activity.Turrets[n]["Class"] = "";
								activity.Turrets[n]["Module"] = "";
								activity.Turrets[n]["Count"] = 0;
							end
						end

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

						if up then
							if #activity.Turrets > 0 then
								self.selectedTurret = self.selectedTurret - 1;

								if self.selectedTurret < 1 then
									self.selectedTurret = #activity.Turrets;
								end
							end
						end

						if down then
							if #activity.Turrets > 0 then
								self.selectedTurret = self.selectedTurret + 1;

								if self.selectedTurret > #activity.Turrets then
									self.selectedTurret = 1;
								end
							end
						end

						if activity.firePressState[player] == activity.pressStates.FRESH then
							if self.selectedTurret > 0 then
								if activity.Turrets[self.selectedTurret]["Preset"] == "Remove turret" then
									if
										activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil
										and activity.GS["DeployedTurret" .. turr .. "Class"] ~= nil
									then
										if
											activity.storage.sumCountsInArray(activity.Turrets)
											< tonumber(activity.GS["PlayerVesselTurretStorage"])
										then
											if activity.Turrets[#activity.Turrets]["Preset"] == "Remove turret" then
												activity.Turrets[#activity.Turrets] = nil;
											end

											self.selectedTurret = #activity.Turrets;

											activity.storage.putTurretToStorageArray(
												activity.Turrets,
												activity.GS["DeployedTurret" .. turr .. "Preset"],
												activity.GS["DeployedTurret" .. turr .. "Class"],
												activity.GS["DeployedTurret" .. turr .. "Module"]
											);

											activity.GS["DeployedTurret" .. turr .. "Preset"] = nil;
											activity.GS["DeployedTurret" .. turr .. "Class"] = nil;
											activity.GS["DeployedTurret" .. turr .. "Module"] = nil;
											activity.storage.setTurretsArray(activity, activity.Turrets);
										end
									end
								else
									if activity.Turrets[self.selectedTurret]["Count"] > 0 then
										if
											activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil
											and activity.GS["DeployedTurret" .. turr .. "Class"] ~= nil
										then
											activity.storage.putTurretToStorageArray(
												activity.Turrets,
												activity.GS["DeployedTurret" .. turr .. "Preset"],
												activity.GS["DeployedTurret" .. turr .. "Class"],
												activity.GS["DeployedTurret" .. turr .. "Module"]
											);
										end

										activity.GS["DeployedTurret" .. turr .. "Preset"] =
											activity.Turrets[self.selectedTurret]["Preset"];
										activity.GS["DeployedTurret" .. turr .. "Class"] =
											activity.Turrets[self.selectedTurret]["Class"];
										activity.GS["DeployedTurret" .. turr .. "Module"] =
											activity.Turrets[self.selectedTurret]["Module"];
										activity.Turrets[self.selectedTurret]["Count"] = activity.Turrets[self.selectedTurret]["Count"]
											- 1;

										activity.storage.setTurretsArray(activity, activity.Turrets);
									end
								end
							end
						end

						self.cloneListStart = self.selectedTurret
							- (self.selectedTurret - 1) % self.linesPerPage;

						local pre = activity.GS["DeployedTurret" .. turr .. "Preset"];

						activity.drawing.drawMenuBox(Activity.PLAYER_NONE, pos.X - 70, pos.Y - 34, pos.X + 70, pos.Y + 34);

						if tonumber(activity.GS["Time"]) % 2 == 0 then
							if pre ~= nil then
								activity.drawing.drawString("Active: " .. pre, pos + Vector(-60, -24), 136, 10);
							else
								activity.drawing.drawString("Active: NONE", pos + Vector(-60, -24), 136, 10);
							end
						else
							activity.drawing.drawString(
								"Storage: "
									.. activity.storage.sumCountsInArray(activity.Turrets)
									.. " / "
									.. activity.GS["PlayerVesselTurretStorage"],
								pos + Vector(-60, -24),
								136,
								10
							);
						end

						for i = self.cloneListStart, self.cloneListStart + self.linesPerPage - 1 do
							if i <= #activity.Turrets and i > 0 then
								local loc = i - self.cloneListStart;

								if i == self.selectedTurret then
									activity.drawing.drawString(
										"> " .. activity.Turrets[i]["Preset"],
										pos + Vector(-60, -8) + Vector(0, loc * 12),
										120,
										10
									);
								else
									activity.drawing.drawString(
										activity.Turrets[i]["Preset"],
										pos + Vector(-60, -8) + Vector(0, loc * 12),
										120,
										10
									);
								end
								if activity.Turrets[i]["Preset"] ~= "Remove turret" then
									activity.drawing.drawString(
										tostring(activity.Turrets[i]["Count"]),
										pos + Vector(56, -8) + Vector(0, loc * 12),
										120,
										10
									);
								end
							end
						end
					else
						local up = false;
						local down = false;
						local left = false;
						local right = false;

						if cont:IsState(Controller.PRESS_UP) then
							activity.HoldTimer[player + 1]:Reset();
							up = true;
						end

						if cont:IsState(Controller.PRESS_DOWN) then
							activity.HoldTimer[player + 1]:Reset();
							down = true;
						end

						if cont:IsState(Controller.PRESS_LEFT) then
							activity.HoldTimer[player + 1]:Reset();
							left = true;
						end

						if cont:IsState(Controller.PRESS_RIGHT) then
							activity.HoldTimer[player + 1]:Reset();
							right = true;
						end

						if activity.HoldTimer[player + 1]:IsPastSimMS(50) then
							activity.HoldTimer[player + 1]:Reset();

							if cont:IsState(Controller.HOLD_UP) then
								up = true;
							end

							if cont:IsState(Controller.HOLD_DOWN) then
								down = true;
							end

							if cont:IsState(Controller.HOLD_LEFT) then
								left = true;
							end

							if cont:IsState(Controller.HOLD_RIGHT) then
								right = true;
							end
						end

						local ax = 0;
						local ay = 0;

						if left then
							ax = -1;
						end

						if right then
							ax = 1;
						end

						if up then
							ay = -1;
						end

						if down then
							ay = 1;
						end

						if ax ~= 0 or ay ~= 0 then
							local newpos = Vector(
								panelActor.Pos.X + ax * 8,
								panelActor.Pos.Y + ay * 8
							);

							if activity.vesselData["ship"]:IsInside(newpos) then
								panelActor.Pos = newpos;
								self.positions[turr] = newpos;
								activity.GS["Actors - Turret" .. turr .. "X"] = math.floor(newpos.X);
								activity.GS["Actors - Turret" .. turr .. "Y"] = math.floor(newpos.Y);
							end
						end

						if activity.firePressState[player] == activity.pressStates.FRESH then
							self.editMode[turr] = true;
							self.initialized[turr] = false;
						end

						if empty then
							activity.drawing.drawPanelIcon(Activity.PLAYER_NONE, self.positions[turr], "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Turret_EmptyMove_Icon.png", 18);
						else
							activity.drawing.drawPanelIcon(Activity.PLAYER_NONE, self.positions[turr], "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Turret_Move_Icon.png", 18);

							if
								activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil
								and activity.GS["DeployedTurret" .. turr .. "Class"] ~= nil
							then
								local l = activity.drawing.getStringPixelWidth(activity.GS["DeployedTurret" .. turr .. "Preset"]);
								activity.drawing.drawString(
									activity.GS["DeployedTurret" .. turr .. "Preset"],
									self.positions[turr] + Vector(-l / 2, -28),
									120,
									10
								);
							end
						end
					end
				end
			end

			if showIdle then
				self.editMode[turr] = false;
				self.initialized[turr] = false;
			end

			if showIdle and self.positions[turr] ~= nil then
				if empty then
					activity.drawing.drawPanelIcon(Activity.PLAYER_NONE, self.positions[turr], "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Turret_Empty_Icon.png", 18);
				else
					activity.drawing.drawPanelIcon(Activity.PLAYER_NONE, self.positions[turr], "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Turret_Icon.png", 18);
				end
			end

			panelActor.Health = 100;
		end
	end
end

function TurretsPanel:DeployTurrets()
	local activity = self.activity;
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);

	for turr = 1, count do
		local preset = activity.GS["DeployedTurret" .. turr .. "Preset"];
		local class = activity.GS["DeployedTurret" .. turr .. "Class"];
		local module = activity.GS["DeployedTurret" .. turr .. "Module"];

		if preset ~= nil and class ~= nil and self.positions[turr] then
			local actor = activity.spawning.makeActor(activity, class, preset, module);
			if actor then
				actor.Team = Activity.TEAM_1;
				actor.Pos = self.positions[turr];
				actor.AIMode = Actor.AIMODE_SENTRY;
				activity.units.setAlly(actor, true);

				local leftSpace = SceneMan:CastObstacleRay(
					actor.Pos,
					Vector(-100, 0),
					Vector(),
					Vector(),
					actor.ID,
					actor.Team,
					rte.doorID,
					5
				);
				local rightSpace = SceneMan:CastObstacleRay(
					actor.Pos,
					Vector(100, 0),
					Vector(),
					Vector(),
					actor.ID,
					actor.Team,
					rte.doorID,
					5
				);
				if leftSpace < 0 and rightSpace < 0 then
					actor.HFlipped = math.random() < 0.5;
				elseif leftSpace < 0 then
					actor.HFlipped = true;
				elseif rightSpace < 0 then
					actor.HFlipped = false;
				else
					actor.HFlipped = leftSpace > rightSpace;
				end

				activity.GS["DeployedTurret" .. turr .. "Handle"] = MOHandle(actor).tag;
				MovableMan:AddActor(actor);
			else
				print("Can't create turret " .. preset .. " of class " .. class .. " from module " .. module);
			end
		end
	end
end

function TurretsPanel:RemoveDeployedTurrets()
	local activity = self.activity;
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);

	for turr = 1, count do
		local tag = activity.GS["DeployedTurret" .. turr .. "Handle"];

		if tag then
			local actor = MOHandle(tag):actor();

			if actor then
				actor.ToDelete = true;
			else
				activity.GS["DeployedTurret" .. turr .. "Preset"] = nil;
				activity.GS["DeployedTurret" .. turr .. "Class"] = nil;
				activity.GS["DeployedTurret" .. turr .. "Module"] = nil;
			end

			activity.GS["DeployedTurret" .. turr .. "Handle"] = nil;
		end
	end
end

return TurretsPanel;
