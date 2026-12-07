local encounter = {};

-----------------------------------------------------------------------
--	Objective: 	Investigate, or do not investigate, the abandoned vessel.
--	Events: 	
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("ABANDONED VESSEL CREATE");

	local locations = {};

	-- Find usable scene
	for i = 1, #activity.registry.Location do
		local id = activity.registry.Location[i];

		if activity.locations.isLocationHasAttribute(activity, id, activity.constants.LocationAttributeTypes.ABANDONEDVESSEL) then
			locations[#locations + 1] = id;
		end
	end

	self.location = locations[math.random(#locations)];

	activity.vesselData["flightDisabled"] = true;
	activity.vesselData["flightAimless"] = true;

	local message = "A dead vessel floats in an asteroid field. It might have been abandoned for years, although that does not mean that it is empty.\n\nYou may deploy at will.";
	local options = {
		"Just cut off everything valuable from the hull.",
		"Leave it alone... we're going elsewhere.",
	};

	activity.vesselHandler:SendTransmission(message, options);
	activity.vesselHandler:GiveFocusToBridge();
	activity.GS["Location"] = self.location;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:update(activity)
	local variant = activity.vesselData["dialogOptionChosen"];

	if variant == 1 then
		local devices = {
			"a zrbite reactor",
			"an elerium reactor",
			"a solar panel",
			"a warp projector",
			"an observation lens",
			"a hangar door",
			"a dust filter",
			"a neutrino collector",
			"a Higgs boson detector",
			"a microwave heater",
			"a coffee bean roaster",
		};

		if math.random() < 0.125 then
			local losstext;
			local r = math.random(5);

			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:FlashScreen(activity:ScreenOfPlayer(player), 13, 1000);
			end

			-- Kept on the activity because a destroyed SoundContainer leaves its playing channels pointing at freed memory.
			activity.shipDamageSound = activity.shipDamageSound or CreateSoundContainer("Ship Damage Explosion", "VoidWanderers.rte");
			activity.shipDamageSound:Play(activity.panels.ship.pos);

			if r == 1 then
				-- Destroy stored clone if any
				local clones = activity.storage.getClonesArray(activity);
				local hitCell = math.random(tonumber(activity.GS["PlayerVesselClonesCapacity"]));

				if hitCell <= #clones then
					table.remove(clones, hitCell);
				end

				activity.storage.setClonesArray(activity, clones);
				activity.Clones = activity.storage.getClonesArray(activity);

				activity.GS["PlayerVesselClonesCapacity"] = math.max(tonumber(activity.GS["PlayerVesselClonesCapacity"]) - 1, 1);

				losstext = "and destroyed one of our cryo-chambers."
			elseif r == 2 then
				-- Destroy storage cells
				local items = activity.storage.getStorageArray(activity, false);
				local damage = math.random(3, 9);

				if #items > 0 then
					for i = 1, damage do
						local item = items[math.random(#items)];

						if item.Count > 0 then
							item.Count = item.Count - 1;
							activity.storage.discardItem(activity, item.Preset, item.Module);
						end
					end
				end

				activity.GS["PlayerVesselStorageCapacity"] = math.max(tonumber(activity.GS["PlayerVesselStorageCapacity"]) - damage, 1);

				-- If we have some items left in nonexisting cell then throw them around
				while activity.storage.countUsedStorageInArray(items) > activity.GS["PlayerVesselStorageCapacity"] do
					local item = items[math.random(#items)];

					if item.Count > 0 then
						item.Count = item.Count - 1;

						if activity.StorageInputPos ~= nil then
							local thrown = activity.storage.takeItem(activity, item.Preset, item.Module);

							if thrown then
								thrown.Pos = activity.StorageInputPos;
								local a = math.random(360);
								local r = 10 + math.random(40);
								thrown.Vel = Vector(math.cos(a / (180 / 3.14)) * r, math.sin(a / (180 / 3.14) * r));
								MovableMan:AddItem(ToHeldDevice(thrown));
							end
						else
							activity.storage.discardItem(activity, item.Preset, item.Module);
						end
					end
				end

				activity.StorageItems, activity.StorageFilters = activity.storage.getStorageArray(activity, true);

				losstext = "and destroyed some of our storage cells."
			elseif r == 3 then
				-- Destroy life support
				activity.GS["PlayerVesselLifeSupport"] = tonumber(activity.GS["PlayerVesselLifeSupport"]) - 1

				if activity.GS["PlayerVesselLifeSupport"] <= 0 then
					activity.GS["PlayerVesselLifeSupport"] = 1
				end

				losstext = "and destroyed our oxygen regeneration tank. Our life support system degraded."
			elseif r == 4 then
				-- Destroy life support
				activity.GS["PlayerVesselCommunication"] = tonumber(activity.GS["PlayerVesselCommunication"]) - 1

				if activity.GS["PlayerVesselCommunication"] <= 0 then
					activity.GS["PlayerVesselCommunication"] = 1
				end

				losstext = "and destroyed one of our antennas. Communications to ground will suffer."
			elseif r == 5 then
				-- Destroy engine
				activity.GS["PlayerVesselSpeed"] = math.floor(tonumber(activity.GS["PlayerVesselSpeed"]) * 0.9 + 0.5)
					- math.random(5)

				if activity.GS["PlayerVesselSpeed"] <= 5 then
					activity.GS["PlayerVesselSpeed"] = 5
				end

				losstext = "and damaged our engine. We've lost some speed."
			end

			activity.reportData = {}
			activity.reportData[#activity.reportData + 1] = "We tried to cut off "
				.. devices[math.random(#devices)]
				.. ", but it exploded "
				.. losstext
			activity.missionBoard.saveMissionReport(activity, activity.reportData)
		else
			local gold = math.random(1000 - activity.GS["Difficulty"] * 5)
			activity.economy.changePlayerGold(activity, gold);

			activity.reportData = {}
			activity.reportData[#activity.reportData + 1] = "We managed to find some intact parts of "
				.. devices[math.random(#devices)]
				.. " worth "
				.. gold
				.. " oz of gold.";

			activity.missionBoard.saveMissionReport(activity, activity.reportData);
		end

		-- Finish encounter
		self.encounterConcluded = true
		activity.vesselData["flightDisabled"] = false
		activity.vesselData["flightAimless"] = false
		activity.vesselData["dialog"] = nil
		activity.panels.turrets:RemoveDeployedTurrets()
	end

	if variant == 2 then
		activity.reportData = {}
		activity.reportData[#activity.reportData + 1] = "Farewell, silent wanderer of the void." --"Adios, lone nomad of the unknown."
		activity.missionBoard.saveMissionReport(activity, activity.reportData)

		-- Finish encounter
		self.encounterConcluded = true
		activity.vesselData["flightDisabled"] = false
		activity.vesselData["flightAimless"] = false
		activity.vesselData["dialog"] = nil
		activity.panels.turrets:RemoveDeployedTurrets()
	end
end

return encounter;
