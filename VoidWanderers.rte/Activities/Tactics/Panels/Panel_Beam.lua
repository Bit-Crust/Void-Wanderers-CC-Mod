local BeamPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BeamPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BeamPanel:Create()
	local activity = self.activity;
	local x, y;

	x = tonumber(activity.SceneConfig["BeamControlPanelX"]);
	y = tonumber(activity.SceneConfig["BeamControlPanelY"]);
	if x ~= nil and y ~= nil then
		self.pos = Vector(x, y);
	else
		self.pos = nil;
	end

	if self.pos ~= nil then
		local panelActor = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Beam Control Panel" then
				panelActor = actor;
				break;
			end
		end end

		if not panelActor then
			panelActor = CreateActor("Beam Control Panel");
			panelActor.Pos = self.pos;
			panelActor.Team = activity.constants.PlayerTeam;
			MovableMan:AddActor(panelActor);
		end

		self.actor = MOHandle(panelActor);
	end

	-- Init variables
	local x1, y1, x2, y2;

	x1 = tonumber(activity.SceneConfig["BeamBoxX1"]);
	y1 = tonumber(activity.SceneConfig["BeamBoxY1"]);
	x2 = tonumber(activity.SceneConfig["BeamBoxX2"]);
	y2 = tonumber(activity.SceneConfig["BeamBoxY2"]);

	if x1 ~= nil and y1 ~= nil and x2 ~= nil and y2 ~= nil then
		self.box = Box(x1, y1, x2, y2);
	else
		self.box = nil;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BeamPanel:Destroy()
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == "Beam Control Panel" then
			actor.ToDelete = true;
		end
	end end
	
	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BeamPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	local showIdle = true;

	if panelActor then
		local pos = self.pos;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local act = activity:GetControlledActor(player);

			if act and act.PresetName == panelActor.PresetName then
				showIdle = false;
				local pos = self.pos;
				local cont = activity:GetPlayerController(player);
				local canbeam = false;
				local beamText = "";

				local brainCount = 0;

				local count = 0;
				for actor in MovableMan.Actors do
					if actor.GetsHitByMOs and self.box:IsWithinBox(actor.Pos) then
						-- Create particle effect around actors
						local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
						part.Pos = actor.Pos
							+ Vector(0, actor.IndividualRadius * 0.5)
							+ Vector(actor.IndividualRadius * RangeRand(0, 1.25), 0):RadRotate(RangeRand(-math.pi, math.pi));
						MovableMan:AddParticle(part);

						count = count + 1;

						if activity.units.isAnyBrain(actor) then
							brainCount = brainCount + 1;
						end
					end
				end

				-- Create teleport effects
				--if activity.TeleportEffectTimer:IsPastSimMS(50) then
				-- Create particle
				local p = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
				p.Pos = self.box:GetRandomPoint();
				p.Vel = p.Vel * 0.5;
				MovableMan:AddParticle(p);
				--	activity.TeleportEffectTimer:Reset()
				--end

				local locationID = activity.GS["Location"];
				--print (CF.LocationName[ locationID ])

				-- Search for detached brains
				local anybraindetached = false;

				for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
					if activity.GS["Brain" .. player .. "Detached"] == "True" then
						anybraindetached = true;
					end
				end

				local limit = tonumber(activity.GS["PlayerVesselCommunication"]);

				if brainCount > 0 and brainCount < activity.PlayerCount then
					beamText = "All brains must be on the landing deck";
					canbeam = false;
				else
					local locname = activity.registry.LocationName[locationID];
					if locname ~= nil then
						if
							activity.registry.LocationPlayable[locationID] == nil
							or activity.registry.LocationPlayable[locationID] == true
						then
							if count <= limit or anybraindetached then
								if count > 0 then
									beamText = "Deploy away team on\n" .. activity.registry.LocationName[locationID];
									canbeam = true;
								else
									beamText = "No units on the landing deck";
									canbeam = false;
								end
							else
								beamText = "Too many units!";
								canbeam = false;
							end
						else
							beamText = "Can't deploy to\n" .. activity.registry.LocationName[locationID];
							canbeam = false;
						end
					else
						beamText = "Can't deploy units into space";
						canbeam = false;
					end
				end

				-- Deploy units
				if activity.firePressState[player] == activity.pressStates.FRESH and canbeam then
					-- Save ground items
					local storageCapacity = tonumber(activity.GS["PlayerVesselStorageCapacity"]);
					local items = {};

					for item in MovableMan.Items do
						if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
							table.insert(items, item);
						end
					end

					for _, item in ipairs(items) do
						if activity.storage.countUsedStorageInArray(activity.StorageItems) < storageCapacity then
							activity.storage.putItemToStorageArray(activity.StorageItems, item.PresetName, item.ClassName, item.ModuleName);
							activity.storage.storeSceneItem(activity, item);
						else
							break;
						end
					end

					-- Clean previously saved actors and inventories in config
					activity.storage.clearDeployed(activity);
					activity.storage.clearOnboard(activity);

					local deployed = {};
					local onboard = {};

					-- Save actors to config and transfer them to scene
					for _, set in pairs{MovableMan.Actors, MovableMan.Particles} do
						for actor in set do
							if
								actor.GetsHitByMOs
								and actor.PresetName ~= "Brain Case"
								and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
								and actor.Team == Activity.TEAM_1
							then
								if self.box:IsWithinBox(actor.Pos) then
									table.insert(deployed, actor);
								else
									table.insert(onboard, actor);
								end
							end
						end
					end

					activity.deploymentToSerialize = deployed;
					activity.onboardToSerialize = onboard;
					local locationScenes = activity.registry.LocationScenes[locationID];
					local scene = locationScenes[math.random(#locationScenes)];

					-- Set new operating mode
					activity.GS["BrainsOnMission"] = brainCount == activity.PlayerCount and "True" or "False";
					activity.GS["Mode"] = "Mission";
					activity.GS["Scene"] = scene;
					for _, panel in pairs(activity.panels) do
						panel:Destroy();
					end
					
					activity.sceneToLaunch = activity.GS["Scene"];
					activity.modeToLaunch = "Tactics";
				end

				-- Draw background
				local player = Activity.PLAYER_NONE;
				activity.drawing.drawMenuBox(player, pos.X - 70, pos.Y - 24, pos.X + 70, pos.Y + 24, canbeam and activity.drawing.menuNormalIdle or activity.drawing.menuDeniedIdle);

				local text = "DEPLOY";
				if not anybraindetached then
					text = "DEPLOY [ " .. tostring(count) .. "/" .. activity.GS["PlayerVesselCommunication"] .. " ]";
				end
				activity.drawing.drawString(text, pos + Vector(0, -20), 130, 36, nil, nil, 1, nil, nil, player);

				activity.drawing.drawString(beamText, pos + Vector(0, 6), 124, 36, nil, nil, 1, 1, nil, player);
			end
		end
	end
	
	if showIdle and panelActor and panelActor.Team == Activity.TEAM_1 then
		local player = Activity.PLAYER_NONE;
		local pos = panelActor.Pos;
		local path = "Mods/VoidWanderers.rte/GUIs/ControlPanels/ControlPanel_Beam.png";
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
return BeamPanel;
