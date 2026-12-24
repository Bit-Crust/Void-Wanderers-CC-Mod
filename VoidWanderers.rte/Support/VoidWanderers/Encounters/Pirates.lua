local encounter = {};

function encounter.isEligible(activity)
	return activity.gameState["Planet"] ~= "TradeStar" and #activity.registry.presets.PirateBand > 0;
end

-----------------------------------------------------------------------
--	Objective: 	Kill all invading troops.
--	Events: 	Depending on mission difficulty AI might send dropships with up to 2 actors and
--	 			launch one counterattack when it will try to kill player actors with
--				1/3 of it's actors. Initial spawn rate varies based on mission difficulty
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("PIRATE ENCOUNTER CREATE");

	activity.vessel.flightDisabled = true;
	activity.vessel.beamEnabled = false;

	local bandEncountered = activity.registry.presets.PirateBand[math.random(#activity.registry.presets.PirateBand)];
	local feeKey = "RandomEncounter_" .. self.encounterName .. "_" .. bandEncountered.id .. "_" .. "Fee";
	self.bandName = bandEncountered.id;
	self.feeKey = feeKey;
	local fee = tonumber(activity.gameState[feeKey]) or bandEncountered.Fee;

	if fee == -1 then
		local gold = math.random(bandEncountered.Fee);
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = "Dead pirate vessel floats nearby. It seems to have been raided countless times, but you managed to scavenge " .. gold .. "oz of gold from it.";
		activity.missionBoard.saveMissionReport(activity, activity.reportData);
		activity.economy.changePlayerGold(activity, gold);
		
		self.encounterConcluded = true;
	else
		self.askingFee = fee;
		self.unitsWithheld = bandEncountered.Units;
		local message = bandEncountered.GreetingMessage;

		if not message then
			message = "This is captain "
				.. bandEncountered.Captain
				.. " of "
				.. bandEncountered.Ship
				.. " speaking. You are in the vicinity of "
				.. bandEncountered.id
				.. " and have to pay a small fee of "
				.. fee
				.. "oz of gold to pass. Comply at once and no one will get hurt.";
		end

		activity.panels.ship:Transmit(self, message, {"I'm at your mercy, take whatever you want.", "Kid, don't threaten me. There are worse things than death and I can do all of them."});
		activity.panels.ship:CallToBridge();
		activity.soundHandler:StartMusic(activity.constants.MusicTypes.SHIP_INTENSE);

		activity.gameState[feeKey] = fee + bandEncountered.Fee;
	end

	self.attackLaunched = false;
	self.attackWarningPeriod = math.random(5, 6);
end

function encounter:update(activity)
	local concludeEncounter = false;
	local conclusionMessage = "";
	local bandEncountered = activity.registry.presets.PirateBand[self.bandName];

	if not self.attackLaunched then
		local variant = self.transmission.chosen;
		local launchAttack = false;

		if variant == 1 then
			local gold = activity.economy.getPlayerGold(activity);

			if gold < math.random(self.askingFee) then
				local message = "";

				if gold >= self.askingFee * 0.5 then
					activity.economy.setPlayerGold(activity, 0);
					message = "Thank you for your payment. My troops will come by to collect the rest. " .. bandEncountered.Captain .. " out.";
				else
					message = bandEncountered.BrokeMessage or "In that case, we take your ship. " .. bandEncountered.Captain .. " out.";
				end

				activity.panels.ship:Transmit(self, message, {});
				activity.panels.ship:CallToBridge();
				launchAttack = true;
			else
				gold = activity.economy.getPlayerGold(activity) - self.askingFee;

				if gold < 0 then
					gold = 0;
					conclusionMessage = bandEncountered.DebtMessage or "Consider yourself lucky, punk. Next time we take your ship. " .. bandEncountered.Captain .. " out.";
				else
					conclusionMessage = bandEncountered.BribeMessage or bandEncountered.id .. " is always at your service. " .. bandEncountered.Captain .. " out.";
				end
				
				activity.economy.setPlayerGold(activity, gold);
				concludeEncounter = true;
			end
		end

		if variant == 2 then
			local message = bandEncountered.HostileMessage or "Prepare to be punished! " .. bandEncountered.Captain .. " out.";
			activity.panels.ship:Transmit(self, message, {});
			activity.panels.ship:CallToBridge();
			launchAttack = true;
		end

		if launchAttack then
			activity.gameState[self.feeKey] = -1;
			self.attackLaunched = true;
			self.attackNextSpawnTime = tonumber(activity.gameState["Time"]) + bandEncountered.Interval;
			self.attackNextSpawnPos = activity.spawning.findFreePoint(activity.vessel.base, activity.constants.UnitClearance);

			activity.vessel:deployTurrets(activity);

			activity.vessel.lifeSupportEnabled = false;
			activity.vessel.beamEnabled = false;
			activity.vessel.itemStorageEnabled = false;
			activity.vessel.cloneStorageEnabled = false;
		end
	else
		local enemyCount = 0;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == Activity.TEAM_2 then
				enemyCount = enemyCount + 1;
				actor.AIMode = Actor.AIMODE_BRAINHUNT;
			end
		end end

		if self.unitsWithheld == 0 then
			if enemyCount == 0 then
				activity.experienceHandler:GiveRandomExperienceReward();
				conclusionMessage = bandEncountered.DefeatMessage or "Fine, looks like you're a tough one. You can pass for free. " .. bandEncountered.Captain .. " out.";
				concludeEncounter = true;
			end
		end

		if self.attackNextSpawnTime == tonumber(activity.gameState["Time"]) then
			local cnt = math.random(math.ceil(bandEncountered.Burst * 0.5), bandEncountered.Burst);

			for i = 1, cnt do
				if self.unitsWithheld > 0 then
					self.unitsWithheld = self.unitsWithheld - 1;

					local actorEntry = bandEncountered.Actors[math.random(#bandEncountered.Actors)];
					local actor = CreateAHuman(actorEntry.preset, actorEntry.module);

					if actor then
						local weapon;

						if #bandEncountered.Devices > 0 then
							local weaponEntry = bandEncountered.Devices[math.random(#bandEncountered.Devices)];
							weapon = activity.spawning.makeItem(weaponEntry.class, weaponEntry.preset, weaponEntry.module);

							if weapon then
								actor:AddInventoryItem(weapon);
							end
						end

						if #bandEncountered.Grenades > 0 and (not weapon or math.random() < 0.5) then
							local grenadeEntry = bandEncountered.Grenades[math.random(#bandEncountered.Grenades)];
							local thrown = activity.spawning.makeItem(grenadeEntry.class, grenadeEntry.preset, grenadeEntry.module);

							if thrown then
								actor:AddInventoryItem(thrown);
							end
						end

						if bandEncountered.Captain == "Apone" then
							if math.random() < 0.3 then
								if math.random() < 0.5 then
									local arm = CreateArm("Base.rte/Brainbot Arm FG");

									if actor.FGArm then
										arm.ParentOffset = actor.FGArm.ParentOffset;
									end

									arm:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
									arm:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Arm");
									actor.FGArm = arm;
								else
									local arm = CreateArm("Base.rte/Brainbot Arm BG");

									if actor.BGArm then
										arm.ParentOffset = actor.BGArm.ParentOffset;
									end

									arm:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
									arm:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Arm");
									actor.BGArm = arm;
								end
							end
							if math.random() < 0.3 then
								if math.random() < 0.5 then
									local leg = CreateLeg("Base.rte/Brainbot Leg FG");

									if actor.FGLeg then
										leg.ParentOffset = actor.FGLeg.ParentOffset;
									end

									leg:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
									leg:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Leg");
									actor.FGLeg = leg;
								else
									local leg = CreateLeg("Base.rte/Brainbot Leg BG");

									if actor.BGLeg then
										leg.ParentOffset = actor.BGLeg.ParentOffset;
									end

									leg:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
									leg:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Leg");
									actor.BGLeg = leg;
								end
							end
						elseif bandEncountered.Captain == "SHODAN" then
							if math.random() < 0.3 then
								local head = CreateHeldDevice("Replacement Head");

								if actor.Head then
									head.ParentOffset = actor.Head.ParentOffset;
								end

								head:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
								actor.Head = head;
							end
						end

						actor.HFlipped = cnt == 1 and math.random() < 0.5 or i % 2 == 0;
						actor.Pos = self.attackNextSpawnPos + Vector(math.random(-4, 4), math.random(-2, 2));
						actor.Team = Activity.TEAM_2;
						actor.AIMode = Actor.AIMODE_BRAINHUNT;
						MovableMan:AddActor(actor);

						actor:FlashWhite(math.random(200, 300));
					end
				end
			end

			local sfx = CreateAEmitter("Teleporter Effect 1", "VoidWanderers.rte");
			sfx.Pos = self.attackNextSpawnPos;
			MovableMan:AddParticle(sfx);

			self.attackNextSpawnPos = activity.spawning.findFreePoint(activity.vessel.base, activity.constants.UnitClearance);
			self.attackNextSpawnTime = tonumber(activity.gameState["Time"]) + bandEncountered.Interval + math.random(0, 2);
		end

		if tonumber(activity.gameState["Time"]) % 10 == 0 and self.unitsWithheld > 0 then
			activity.drawing.showScreenText("Remaining intruders: " .. self.unitsWithheld);
		end

		if self.unitsWithheld > 0 and tonumber(activity.gameState["Time"]) > self.attackNextSpawnTime - self.attackWarningPeriod then
			activity:AddObjectivePoint("INTRUDER\nALERT", self.attackNextSpawnPos, Activity.TEAM_1, GameActivity.ARROWDOWN);

			if activity.teleportEffectTimer:IsPastSimMS(50) then
				local p = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
				p.Pos = self.attackNextSpawnPos + Vector(math.random(-20, 20), math.random(10, 30));
				MovableMan:AddParticle(p);
				activity.teleportEffectTimer:Reset();
			end
		end
	end

	if concludeEncounter then
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = conclusionMessage;
		activity.missionBoard.saveMissionReport(activity, activity.reportData);

		self.encounterConcluded = true;
	end
end

return encounter;
