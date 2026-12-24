local encounter = {};

function encounter.isEligible(activity)
	return #activity.locations.deployableOfKind(activity, "Abandoned Vessel") > 0;
end

-----------------------------------------------------------------------
--	Objective: 	Investigate, or do not investigate, the abandoned vessel.
--	Events: 	
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("ABANDONED VESSEL CREATE");

	local locations = activity.locations.deployableOfKind(activity, "Abandoned Vessel");
	self.location = locations[math.random(#locations)];

	activity.vessel.flightDisabled = true;

	local message = "A vessel drifts dark in an asteroid field, answering no hails. There is no telling how long it has been this way, or whether anyone is left aboard.\n\nYou may deploy at will.";
	local options = {
		"Just cut off everything valuable from the hull.",
		"Leave it alone... we're going elsewhere.",
	};

	activity.panels.ship:Transmit(self, message, options);
	activity.panels.ship:CallToBridge();
	activity.gameState["Location"] = self.location;
	activity.gameState["LocationDifficulty"] = math.random(activity.constants.MaxDifficulty);
end

function encounter:update(activity)
	local variant = self.transmission.chosen;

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
				local screen = activity:ScreenOfPlayer(player);

				if screen >= 0 then
					FrameMan:FlashScreen(screen, 13, 1000);
				end
			end

			-- Kept on the activity because a destroyed SoundContainer leaves its playing channels pointing at freed memory.
			activity.shipDamageSound = activity.shipDamageSound or CreateSoundContainer("Ship Damage Explosion", "VoidWanderers.rte");
			activity.shipDamageSound:Play(activity.panels.ship.pos);

			if r == 1 then
				local clones = activity.storage.getClonesArray(activity);
				local hitCell = math.random(tonumber(activity.gameState["PlayerVesselClonesCapacity"]));

				if hitCell <= #clones then
					activity.storage.discardClone(activity, clones[hitCell].UniqueID);
				end

				activity.clones = activity.storage.getClonesArray(activity);

				activity.gameState["PlayerVesselClonesCapacity"] = math.max(tonumber(activity.gameState["PlayerVesselClonesCapacity"]) - 1, 1);

				losstext = "and destroyed one of our cryo-chambers.";
			elseif r == 2 then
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

				activity.gameState["PlayerVesselStorageCapacity"] = math.max(tonumber(activity.gameState["PlayerVesselStorageCapacity"]) - damage, 1);

				while activity.storage.countUsedStorageInArray(items) > activity.gameState["PlayerVesselStorageCapacity"] do
					local item = items[math.random(#items)];

					if item.Count > 0 then
						item.Count = item.Count - 1;

						if activity.panels.storage.inputBox then
							local thrown = activity.storage.takeItem(activity, item.Preset, item.Module);

							if thrown then
								thrown.Pos = activity.panels.storage.inputBox.Center;
								local a = math.random(360);
								local r = 10 + math.random(40);
								thrown.Vel = Vector(math.cos(a / (180 / 3.14)) * r, math.sin(a / (180 / 3.14)) * r);
								MovableMan:AddMO(thrown);
							end
						else
							activity.storage.discardItem(activity, item.Preset, item.Module);
						end
					end
				end

				activity.storageItems, activity.storageFilters = activity.storage.getStorageArray(activity, true);

				losstext = "and destroyed some of our storage cells.";
			elseif r == 3 then
				activity.gameState["PlayerVesselLifeSupport"] = tonumber(activity.gameState["PlayerVesselLifeSupport"]) - 1;

				if activity.gameState["PlayerVesselLifeSupport"] <= 0 then
					activity.gameState["PlayerVesselLifeSupport"] = 1;
				end

				losstext = "and destroyed our oxygen regeneration tank. Our life support system degraded.";
			elseif r == 4 then
				activity.gameState["PlayerVesselCommunication"] = tonumber(activity.gameState["PlayerVesselCommunication"]) - 1;

				if activity.gameState["PlayerVesselCommunication"] <= 0 then
					activity.gameState["PlayerVesselCommunication"] = 1;
				end

				losstext = "and destroyed one of our antennas. Communications to ground will suffer.";
			elseif r == 5 then
				activity.gameState["PlayerVesselSpeed"] = math.floor(tonumber(activity.gameState["PlayerVesselSpeed"]) * 0.9 + 0.5)
					- math.random(5);

				if activity.gameState["PlayerVesselSpeed"] <= 5 then
					activity.gameState["PlayerVesselSpeed"] = 5;
				end

				losstext = "and damaged our engine. We've lost some speed.";
			end

			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "We tried to cut off "
				.. devices[math.random(#devices)]
				.. ", but it exploded "
				.. losstext;
			activity.missionBoard.saveMissionReport(activity, activity.reportData);
		else
			local gold = math.random(1000 - activity.gameState["Difficulty"] * 5);
			activity.economy.changePlayerGold(activity, gold);

			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "We managed to find some intact parts of "
				.. devices[math.random(#devices)]
				.. " worth "
				.. gold
				.. " oz of gold.";

			activity.missionBoard.saveMissionReport(activity, activity.reportData);
		end

		self.encounterConcluded = true;
		activity.gameState["Location"] = nil;
		activity.gameState["LocationDifficulty"] = nil;
	end

	if variant == 2 then
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = "Farewell, silent wanderer of the void.";
		activity.missionBoard.saveMissionReport(activity, activity.reportData);

		self.encounterConcluded = true;
		activity.gameState["Location"] = nil;
		activity.gameState["LocationDifficulty"] = nil;
	end
end

return encounter;
