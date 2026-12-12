local TurretsPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function TurretsPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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

	self.actors = {};

	for actor in MovableMan.AddedActors do
		if #self.actors >= count then
			break;
		end

		if actor.PresetName == "Turret Control Panel" then
			table.insert(self.actors, MOHandle(actor));
		end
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function TurretsPanel:Destroy()
	for _, handle in pairs(self.actors or {}) do
		local panelActor = handle:actor();

		if panelActor then
			panelActor.ToDelete = true;
		end
	end

	self.actors = {};
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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

						-- Add or delete 'remove turret' menu item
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
								-- Remove current turret  if 'remove turret' was selected
								if activity.Turrets[self.selectedTurret]["Preset"] == "Remove turret" then
									if
										activity.GS["DeployedTurret" .. turr .. "Preset"] ~= nil
										and activity.GS["DeployedTurret" .. turr .. "Class"] ~= nil
									then
										if
											activity.storage.countUsedTurretsInArray(activity.Turrets)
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

						if tonumber(activity.GS["Time"]) % 2 == 0 then
							if pre ~= nil then
								activity.drawing.drawString("Active: " .. pre, pos + Vector(-60, -24), 136, 10);
							else
								activity.drawing.drawString("Active: NONE", pos + Vector(-60, -24), 136, 10);
							end
						else
							activity.drawing.drawString(
								"Storage: "
									.. activity.storage.countUsedTurretsInArray(activity.Turrets)
									.. " / "
									.. activity.GS["PlayerVesselTurretStorage"],
								pos + Vector(-60, -24),
								136,
								10
							);
						end

						-- Draw list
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

						activity:PutGlow("ControlPanel_Turret_Select", self.positions[turr]);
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

							--if activity.vesselData["ship"]:IsInside(newpos) and SceneMan:GetTerrMatter(newpos.X, newpos.Y) == 0 then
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

						-- Draw background
						if empty then
							activity:PutGlow("ControlPanel_Turret_EmptyMove", self.positions[turr]);
						else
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

							activity:PutGlow("ControlPanel_Turret_Move", self.positions[turr]);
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
					activity:PutGlow("ControlPanel_Turret_Empty", self.positions[turr]);
				else
					activity:PutGlow("ControlPanel_Turret", self.positions[turr]);
				end
			end

			panelActor.Health = 100;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function TurretsPanel:DeployTurrets()
	local activity = self.activity;

	self.deployedActors = {};
	local count = tonumber(activity.GS["PlayerVesselTurrets"]);

	for turr = 1, count do
		local preset = activity.GS["DeployedTurret" .. turr .. "Preset"];
		local class = activity.GS["DeployedTurret" .. turr .. "Class"];
		local module = activity.GS["DeployedTurret" .. turr .. "Module"];

		if preset ~= nil and class ~= nil then
			local actor = activity.spawning.makeActor(activity, class, preset, module);
			if actor then
				actor.Team = activity.constants.PlayerTeam;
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

				MovableMan:AddActor(actor);
				self.deployedActors[turr] = MOHandle(actor);
			else
				print("Can't create turret " .. preset .. " of class " .. class .. " from module " .. module);
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function TurretsPanel:RemoveDeployedTurrets()
	local activity = self.activity;

	if self.deployedActors ~= nil then
		local count = tonumber(activity.GS["PlayerVesselTurrets"]);

		for turr = 1, count do
			local actor = self.deployedActors[turr] and self.deployedActors[turr]:actor();

			if actor then
				actor.ToDelete = true;
			else
				activity.GS["DeployedTurret" .. turr .. "Preset"] = nil;
				activity.GS["DeployedTurret" .. turr .. "Class"] = nil;
				activity.GS["DeployedTurret" .. turr .. "Module"] = nil;
			end
		end

		self.deployedActors = nil;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return TurretsPanel;
