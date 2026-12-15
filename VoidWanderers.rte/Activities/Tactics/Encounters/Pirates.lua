local encounter = {};

function encounter.isEligible(activity)
	return activity.GS["Planet"] ~= "TradeStar" and #activity.registry.pirateBands > 0;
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

	activity.vesselData["flightDisabled"] = true;
	activity.vesselData["flightAimless"] = true;
	activity.vesselData["lifeSupportEnabled"] = true;
	activity.vesselData["beamEnabled"] = false;
	activity.vesselData["itemStorageEnabled"] = true;
	activity.vesselData["cloneStorageEnabled"] = true;
	activity.vesselData["bridgeEnabled"] = true;

	local bandEncountered = activity.registry.pirateBands[math.random(#activity.registry.pirateBands)];
	local feeKey = "RandomEncounter_" .. self.encounterName .. "_" .. bandEncountered.organization .. "_" .. "Fee";
	self.bandEncountered = bandEncountered;
	self.feeKey = feeKey;
	local fee = tonumber(activity.GS[feeKey]) or bandEncountered.fee;

	if fee == -1 then
		local gold = math.random(bandEncountered.fee);
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = "Dead pirate vessel floats nearby. It seems to have been raided countless times, but you managed to scavenge " .. gold .. "oz of gold from it.";
		activity.missionBoard.saveMissionReport(activity, activity.reportData);
		activity.economy.changePlayerGold(activity, gold);
		
		self.encounterConcluded = true;
		activity.vesselData["dialog"] = nil;

		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["flightAimless"] = false;
		activity.vesselData["lifeSupportEnabled"] = true;
		activity.vesselData["beamEnabled"] = true;
		activity.vesselData["itemStorageEnabled"] = true;
		activity.vesselData["cloneStorageEnabled"] = true;
		activity.vesselData["bridgeEnabled"] = true;
		activity.panels.turrets:RemoveDeployedTurrets();
		activity.panels.turrets:Create();
	else
		self.askingFee = fee;
		self.unitsWithheld = bandEncountered.units;
		local message = bandEncountered.messages.greeting;

		if not message then
			message = "This is captain "
				.. bandEncountered.captain
				.. " of "
				.. bandEncountered.ship
				.. " speaking. You are in the vicinity of "
				.. bandEncountered.organization
				.. " and have to pay a small fee of "
				.. fee
				.. "oz of gold to pass. Comply at once and no one will get hurt.";
		end

		activity.vesselHandler:SendTransmission(message, {"I'm at your mercy, take whatever you want.", "Kid, don't threaten me. There are worse things than death and I can do all of them."});
		activity.vesselHandler:GiveFocusToBridge();
		activity.soundHandler:StartMusic(activity.constants.MusicTypes.SHIP_INTENSE);

		activity.GS[feeKey] = fee + bandEncountered.fee;
	end

	self.attackLaunched = false;
	self.attackWarningPeriod = math.random(5, 6);
end

function encounter:update(activity)
	FrameMan:ClearScreenText(0);
	
	local concludeEncounter = false;
	local conclusionMessage = "";
	local bandEncountered = self.bandEncountered;

	if not self.attackLaunched then
		local variant = activity.vesselData["dialogOptionChosen"];
		local launchAttack = false;

		if variant == 1 then
			local gold = activity.economy.getPlayerGold(activity);

			if gold < math.random(self.askingFee) then
				local message = "";

				if gold >= self.askingFee * 0.5 then
					activity.economy.setPlayerGold(activity, 0);
					message = "Thank you for your payment. My troops will come by to collect the rest. " .. bandEncountered.captain .. " out.";
				else
					message = bandEncountered.messages.broke or "In that case, we take your ship. " .. bandEncountered.captain .. " out.";
				end

				activity.vesselHandler:SendTransmission(message, {});
				activity.vesselHandler:GiveFocusToBridge();
				launchAttack = true;
			else
				gold = activity.economy.getPlayerGold(activity) - self.askingFee;

				if gold < 0 then
					gold = 0;
					conclusionMessage = bandEncountered.messages.debt or "Consider yourself lucky, punk. Next time we take your ship. " .. bandEncountered.captain .. " out.";
				else
					conclusionMessage = bandEncountered.messages.bribe or bandEncountered.organization .. " is always at your service. " .. bandEncountered.captain .. " out.";
				end
				
				activity.economy.setPlayerGold(activity, gold);
				concludeEncounter = true;
			end
		end

		if variant == 2 then
			local message = bandEncountered.messages.hostile or "Prepare to be punished! " .. bandEncountered.captain .. " out.";
			activity.vesselHandler:SendTransmission(message, {});
			activity.vesselHandler:GiveFocusToBridge();
			launchAttack = true;
		end

		if launchAttack then
			activity.GS[self.feeKey] = -1;
			self.attackLaunched = true;
			self.attackNextSpawnTime = tonumber(activity.GS["Time"]) + bandEncountered.interval;
			self.attackNextSpawnPos = activity.spawning.findFreePoint(activity.vesselData["ship"], activity.constants.BoardingClearance);

			activity.panels.turrets:Destroy();
			activity.panels.turrets:DeployTurrets();

			activity.vesselData["lifeSupportEnabled"] = false;
			activity.vesselData["beamEnabled"] = false;
			activity.vesselData["itemStorageEnabled"] = false;
			activity.vesselData["cloneStorageEnabled"] = false;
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
				conclusionMessage = bandEncountered.messages.defeat or "Fine, looks like you're a tough one. You can pass for free. " .. bandEncountered.captain .. " out.";
				concludeEncounter = true;
			end
		end

		if self.attackNextSpawnTime == tonumber(activity.GS["Time"]) then
			local cnt = math.random(math.ceil(bandEncountered.burst * 0.5), bandEncountered.burst);

			for i = 1, cnt do
				if self.unitsWithheld > 0 then
					self.unitsWithheld = self.unitsWithheld - 1;

					local actorIndex = math.random(#bandEncountered.actors);
					local actor = CreateAHuman(bandEncountered.actors[actorIndex]);

					if actor then
						local weapon;

						if #bandEncountered.items > 0 then
							local itemIndex = math.random(#bandEncountered.items);
							weapon = CreateHDFirearm(bandEncountered.items[itemIndex]);

							if weapon then
								actor:AddInventoryItem(weapon);
							end
						end

						if #bandEncountered.thrown > 0 and (not weapon or math.random() < 0.5) then
							local itemIndex = math.random(#bandEncountered.thrown);
							local thrown = CreateTDExplosive(bandEncountered.thrown[itemIndex]);

							if thrown then
								actor:AddInventoryItem(thrown);
							end
						end

						if bandEncountered.captain == "Apone" then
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
						elseif bandEncountered.captain == "SHODAN" then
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

			self.attackNextSpawnPos = activity.spawning.findFreePoint(activity.vesselData["ship"], activity.constants.BoardingClearance);
			self.attackNextSpawnTime = tonumber(activity.GS["Time"]) + bandEncountered.interval + math.random(0, 2);
		end

		if tonumber(activity.GS["Time"]) % 10 == 0 and self.unitsWithheld > 0 then
			FrameMan:SetScreenText("Remaining intruders: " .. self.unitsWithheld, 0, 0, 1500, true);
		end

		if self.unitsWithheld > 0 and tonumber(activity.GS["Time"]) > self.attackNextSpawnTime - self.attackWarningPeriod then
			activity:AddObjectivePoint("INTRUDER\nALERT", self.attackNextSpawnPos, Activity.TEAM_1, GameActivity.ARROWDOWN);

			if activity.TeleportEffectTimer:IsPastSimMS(50) then
				local p = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
				p.Pos = self.attackNextSpawnPos + Vector(math.random(-20, 20), math.random(10, 30));
				MovableMan:AddParticle(p);
				activity.TeleportEffectTimer:Reset();
			end
		end
	end

	if concludeEncounter then
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = conclusionMessage;
		activity.missionBoard.saveMissionReport(activity, activity.reportData);

		self.encounterConcluded = true;
		activity.vesselData["dialog"] = nil;

		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["flightAimless"] = false;
		activity.vesselData["lifeSupportEnabled"] = true;
		activity.vesselData["beamEnabled"] = true;
		activity.vesselData["itemStorageEnabled"] = true;
		activity.vesselData["cloneStorageEnabled"] = true;
		activity.vesselData["bridgeEnabled"] = true;
		activity.panels.turrets:RemoveDeployedTurrets();
		activity.panels.turrets:Create();
	end
end

return encounter;
