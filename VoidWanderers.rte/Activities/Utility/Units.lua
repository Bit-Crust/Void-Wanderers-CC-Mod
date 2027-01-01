local Units = {};

Units.veterancyThresholds = { 50, 125, 250, 500, 1000 };

Units.limbIDs = {
	ACrab = { "LeftFGLeg", "LeftBGLeg", "RightFGLeg", "RightBGLeg", "Actors - Turret", "Jetpack" },
	AHuman = { "FGArm", "BGArm", "FGLeg", "BGLeg", "Head", "Jetpack" },
};

Units.randomNames = {
	{ "Big", "Just", "Killer", "Lt.", "Little", "Mad", "Major", "MC", "Sgt.", "Serious" },
	{ "Alex", "Ban", "Billy", "Brian", "Buck", "Chad", "Charlie", "Chuck", "Dick", "Dixie",
		"Frankie", "Gordon", "George", "Joe", "John", "Jordan", "Mack", "Mal", "Max", "Miles",
		"Morgan", "Pepper", "Roger", "Sam", "Smoke" },
	{ "Davis", "Freeman", "Function", "Griffin", "Hammer", "Hawkins", "Johnson", "McGee",
		"Moore", "Rambo", "Richards", "Simpson", "Williams", "Wilson" },
};

function Units.getVeterancyFromXP(xp)
	local mostVeterancy = #Units.veterancyThresholds;

	for veterancy = 1, mostVeterancy do
		if xp < Units.veterancyThresholds[veterancy] then
			return veterancy - 1;
		end
	end

	return mostVeterancy;
end

function Units.getLimbData(actor, id)
	local limb;

	if IsAHuman(actor) then
		actor = ToAHuman(actor);
		limb = actor[id];

		if limb then
			return limb:GetModuleAndPresetName();
		end
	elseif IsACrab(actor) then
		actor = ToACrab(actor);
		limb = actor[id];

		if limb then
			return limb:GetModuleAndPresetName();
		end
	end

	return "Null";
end

function Units.replaceLimbs(actor, limbs)
	if IsActor(actor) then
		local preset = ToActor(PresetMan:GetPreset(actor.ClassName, actor.PresetName, PresetMan:GetModuleID(actor.ModuleName)));

		if IsAHuman(actor) then
			actor = ToAHuman(actor);
			preset = ToAHuman(preset);
		
			for _, limbName in ipairs(Units.limbIDs.AHuman) do
				local targetLimb = actor[limbName];
				local limbString = limbs[limbName];

				if limbString == "Null" then
					actor:RemoveAttachable(targetLimb, false, false);
				elseif limbString then
					local newLimb = nil;

					if limbName == "Head" then
						newLimb = CreateAttachable(limbString)
						or CreateHeldDevice(limbString)
						or CreateAEmitter(limbString)
						or CreateAEJetpack(limbString)
						or CreateThrownDevice(limbString)
						or CreateTDExplosive(limbString)
						or CreateHDFirearm(limbString);
					elseif limbName == "Jetpack" then	
						-- Create the jetpack which the parent has if they are the same model, because, for some reason, it is standard practice to not specify the behavior of the jetpack in it's own preset
						local presetLimb = preset[limbName];
						newLimb = presetLimb and (presetLimb:GetModuleAndPresetName() == limbString) and presetLimb:Clone() or CreateAEJetpack(limbString);
					elseif limbName == "FGArm" or limbName == "BGArm" then
						newLimb = CreateArm(limbString);
					elseif limbName == "FGLeg" or limbName == "BGLeg" then
						newLimb = CreateLeg(limbString);
					end

					if newLimb then
						if targetLimb then
							newLimb.ParentOffset = targetLimb.ParentOffset;
							newLimb.DrawnAfterParent = targetLimb.DrawnAfterParent;

							if targetLimb.ParentBreakWound then
								newLimb.ParentBreakWound = ToAEmitter(targetLimb.ParentBreakWound):Clone();
							end
						end

						actor[limbName] = newLimb;
					end
				end
			end

			return true;
		elseif IsACrab(actor) then
			actor = ToACrab(actor);
			preset = ToACrab(preset);
		
			for _, limbName in ipairs(Units.limbIDs.ACrab) do
				local targetLimb = actor[limbName];
				local limbString = limbs[limbName];

				if limbString == "Null" then
					actor:RemoveAttachable(targetLimb, false, false);
				elseif limbString then
					local newLimb = nil;
					
					if limbName == "Actors - Turret" then
						newLimb = CreateTurret(limbString);
					elseif limbName == "Jetpack" then	
						-- Create the jetpack which the parent has if they are the same model, because, for some reason, it is standard practice to not specify the behavior of the jetpack in it's own preset
						local presetLimb = preset[limbName];
						newLimb = presetLimb and (presetLimb:GetModuleAndPresetName() == limbString) and presetLimb:Clone() or CreateAEJetpack(limbString);
					elseif limbName == "LeftFGLeg" or limbName == "RightFGLeg" or limbName == "LeftBGLeg" or limbName == "RightBGLeg" then
						newLimb = CreateLeg(limbString);
					end
					
					if newLimb then
						if targetLimb then
							newLimb.ParentOffset = targetLimb.ParentOffset;
							newLimb.DrawnAfterParent = targetLimb.DrawnAfterParent;

							if targetLimb.ParentBreakWound then
								newLimb.ParentBreakWound = ToAEmitter(targetLimb.ParentBreakWound):Clone();
							end
						end

						actor[limbName] = newLimb;
					end
				end
			end

			return true;
		end
	end

	return false;
end

-----------------------------------------------------------------------
--	Strengthens an actor or a part of one in all that the engine doesn't save, which is also to be done again once it is loaded.
--	TODO: For the next release, Scene::SaveSceneObject should save these.
-----------------------------------------------------------------------
function Units.strengthenUnsaved(object, factor)
	object.GibImpulseLimit = object.GibImpulseLimit * factor;
	object.GibWoundLimit = object.GibWoundLimit * factor;
	object.DamageMultiplier = object.DamageMultiplier / factor;

	if IsArm(object) then
		local arm = ToArm(object);
		arm.GripStrength = arm.GripStrength * factor;
		arm.ThrowStrength = arm.ThrowStrength * math.sqrt(factor);
	elseif IsAEJetpack(object) then
		for emission in ToAEJetpack(object).Emissions do
			emission.ParticlesPerMinute = emission.ParticlesPerMinute * math.sqrt(factor);
			emission.BurstSize = math.floor(emission.BurstSize * math.sqrt(factor) + 0.5);
		end
	elseif IsActor(object) then
		local actor = ToActor(object);
		actor.Perceptiveness = actor.Perceptiveness * factor;
		actor.ImpulseDamageThreshold = actor.ImpulseDamageThreshold * factor;

		local commonActor = IsAHuman(actor) and ToAHuman(actor) or IsACrab(actor) and ToACrab(actor) or nil;

		if commonActor then
			local sqrtFactor = math.sqrt(factor);

			-- AHuman's SetLimbPathTravelSpeed only writes the foreground leg's path.
			-- TODO: For the next release, AHuman's SetLimbPathTravelSpeed should write the background leg's path too.
			for _, movementState in ipairs{ Actor.WALK, Actor.RUN } do
				commonActor:SetLimbPathTravelSpeed(movementState, commonActor:GetLimbPathTravelSpeed(movementState) * sqrtFactor);
				commonActor:SetLimbPathPushForce(movementState, commonActor:GetLimbPathPushForce(movementState) * sqrtFactor);
			end
		end
	end
end

function Units.strengthenPart(part, factor)
	Units.strengthenUnsaved(part, factor);
	part.JointStrength = part.JointStrength * factor;

	if IsAEJetpack(part) then
		local jetpack = ToAEJetpack(part);
		jetpack.JetTimeTotal = jetpack.JetTimeTotal * factor;
	end
end

--Fits the front limb first if both are missing, unless given the slot to fit.
function Units.attemptReplaceLimb(actor, limb, slot)
	local j = 0;
	local isArm = string.find(limb.PresetName, " Arm");
	local isLeg = string.find(limb.PresetName, " Leg");
	local isHead = string.find(limb.PresetName, " Head");

	if isArm then
		j = not actor.FGArm and slot ~= "BGArm" and 1 or (not actor.BGArm and 2 or j);
	elseif isLeg then
		j = not actor.FGLeg and slot ~= "BGLeg" and 3 or (not actor.BGLeg and 4 or j);
	elseif isHead and actor.Head == nil and not Units.isBrain(actor) then
		-- A brain's head is the brain, so losing it is the end. No replacing that.
		j = 5;
	end

	if j ~= 0 then
		local reference = CreateAHuman(actor:GetModuleAndPresetName());
		local referenceLimb;

		if j == 1 then
			referenceLimb = reference.FGArm;
		elseif j == 2 then
			referenceLimb = reference.BGArm;
		elseif j == 3 then
			referenceLimb = reference.FGLeg;
		elseif j == 4 then
			referenceLimb = reference.BGLeg;
		elseif j == 5 then
			referenceLimb = reference.Head;
		end

		local newLimb;

		if isArm then
			newLimb = CreateArm(limb:GetStringValue(j == 1 and "FGLimb" or "BGLimb"));
		elseif isLeg then
			newLimb = CreateLeg(limb:GetStringValue(j == 3 and "FGLimb" or "BGLimb"));
		else
			newLimb = limb:Clone();
		end

		if newLimb then
			if referenceLimb then
				newLimb.ParentOffset = referenceLimb.ParentOffset;
				local woundName = referenceLimb:GetEntryWoundPresetName();

				if woundName ~= "" then
					newLimb.ParentBreakWound = CreateAEmitter(woundName);
				end
			end

			for wound in newLimb.Wounds do
				if
					math.floor(wound.ParentOffset.X - newLimb.JointOffset.X + 0.5) == 0
					and math.floor(wound.ParentOffset.Y - newLimb.JointOffset.Y + 0.5) == 0
				then
					for em in wound.Emissions do
						em.ParticlesPerMinute = 0;
					end

					wound.Scale = wound.Scale * 0.7;
				end
			end

			if j == 1 then
				actor.FGArm = newLimb;
			elseif j == 2 then
				actor.BGArm = newLimb;
			elseif j == 3 then
				actor.FGLeg = newLimb;
			elseif j == 4 then
				actor.BGLeg = newLimb;
			elseif j == 5 then
				actor.Head = newLimb;
			end

			for wound in actor.Wounds do
				if
					math.floor(wound.ParentOffset.X - newLimb.ParentOffset.X + 0.5) == 0
					and math.floor(wound.ParentOffset.Y - newLimb.ParentOffset.Y + 0.5) == 0
				then
					for em in wound.Emissions do
						em.ParticlesPerMinute = 0;
					end

					wound.Scale = wound.Scale * 0.7;
				end
			end

			limb:RemoveNumberValue("Carriable");
		else
			j = 0;
		end

		DeleteEntity(reference);
	end

	return j ~= 0;
end

function Units.randomizeLimbs(actor, limbs)
	if IsAHuman(actor) then
		actor = ToAHuman(actor);
		local reference = RandomAHuman("Actors - Heavy", actor.ModuleName);

		if reference then
			if reference.PresetName == actor.PresetName then
				return false;
			end

			local rand = math.random();

			if rand < 0.66 and actor.Head and reference.Head then
				local organicHead = string.find(actor.Head.PresetName, "Flesh");
				local matchingHead = string.find(reference.Head.PresetName, "Flesh") == organicHead;

				if matchingHead and reference.Head.ClassName == "Attachable" then
					local newHead = CreateAttachable(reference.Head.PresetName, reference.ModuleName);
					newHead.ParentOffset = actor.Head.ParentOffset;
					newHead.DrawnAfterParent = actor.Head.DrawnAfterParent;
					actor.Head = newHead;
				end
			end

			if rand < 0.33 or rand > 0.66 then
				if actor.FGArm and reference.FGArm then
					local newArm = CreateArm(reference.FGArm.PresetName, reference.ModuleName);
					newArm.ParentOffset = actor.FGArm.ParentOffset;
					actor.FGArm = newArm;
				end

				if actor.BGArm and reference.BGArm then
					local newArm = CreateArm(reference.BGArm.PresetName, reference.ModuleName);
					newArm.ParentOffset = actor.BGArm.ParentOffset;
					actor.BGArm = newArm;
				end
			end

			if math.random() <= actor:GetNumberValue("VW_XP") / Units.veterancyThresholds[#Units.veterancyThresholds] and not actor:StringValueExists("VW_Name") then
				actor:SetStringValue("VW_Name", Units.generateRandomName());
			end
		end

		return true;
	elseif IsACrab(actor) then
		actor = ToACrab(actor);
		return false;
	end
	return false;
end

function Units.generateRandomName()
	local rand = math.random();
	local first = Units.randomNames[1];
	local second = Units.randomNames[2];
	local third = Units.randomNames[3];

	if rand < 0.25 then
		return first[math.random(#first)]
			.. " "
			.. second[math.random(#second)]
			.. " "
			.. third[math.random(#third)];
	elseif rand < 0.50 then
		return first[math.random(#first)]
			.. " "
			.. second[math.random(#second)];
	elseif rand < 0.75 then
		return second[math.random(#second)]
			.. " "
			.. third[math.random(#third)];
	else
		return first[math.random(#first)]
			.. " "
			.. third[math.random(#third)];
	end
end

-----------------------------------------------------------------------
-- Get table with inventory of actor, inventory cleared as a result
-----------------------------------------------------------------------
function Units.getInventory(activity, actor)
	local presets = {};
	local classes = {};
	local modules = {};

	if IsActor(actor) then
		if actor.ClassName == "AHuman" then
			local human = ToAHuman(actor);
			local equipped = { human.EquippedItem, human.EquippedBGItem };

			for _, item in pairs(equipped) do
				if item then
					local skip = false;

					if activity.registry.discardedItems[actor.PresetName] ~= nil then
						for i = 1, #activity.registry.discardedItems[actor.PresetName] do
							if activity.registry.discardedItems[actor.PresetName][i] == item.PresetName then
								skip = true;
								break;
							end
						end
					end

					if not skip then
						presets[#presets + 1] = item.PresetName;
						classes[#classes + 1] = item.ClassName;
						modules[#modules + 1] = item.ModuleName;
					end
				end
			end
		end

		if not actor:IsInventoryEmpty() then
			for item in actor.Inventory do
				local skip = false;

				if activity.registry.discardedItems[actor.PresetName] ~= nil then
					for i = 1, #activity.registry.discardedItems[actor.PresetName] do
						if activity.registry.discardedItems[actor.PresetName][i] == item.PresetName then
							skip = true;
							break;
						end
					end
				end

				if not skip then
					presets[#presets + 1] = item.PresetName;
					classes[#classes + 1] = item.ClassName;
					modules[#modules + 1] = item.ModuleName;
				end
			end
		end
	end

	return presets, classes, modules;
end

function Units.countActors(team)
	local count = 0;

	for actor in MovableMan.Actors do
		if actor.Team == team and Units.isCommonUnit(actor) then
			count = count + 1;
		end
	end

	return count;
end

function Units.isPlayerAlive(activity, player)
	return activity:PlayerActive(player) and activity:PlayerHuman(player) and not activity.deadPlayers[player + 1];
end

function Units.countLivingPlayers(activity)
	local count = 0;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if Units.isPlayerAlive(activity, player) then
			count = count + 1;
		end
	end

	return count;
end

--An ally is on the players' side but not of their crew. The employer is the participant who is paid for letting them go, or 0 if
--nobody is.
function Units.setAlly(actor, yes, employer)
	actor:RemoveNumberValue("VW_HuntedTeam");

	if yes then
		actor:SetNumberValue("VW_Ally", 1);

		if employer then
			actor:SetNumberValue("VW_Employer", employer);
		end

		actor.PlayerControllable = false;
		actor.CanRevealUnseen = false;

		if Units.isBrain(actor) then
			actor:DisableScript("VoidWanderers.rte/Actors/Shared/Conscript.lua");
		elseif actor:HasScript("VoidWanderers.rte/Actors/Shared/Conscript.lua") then
			actor:EnableScript("VoidWanderers.rte/Actors/Shared/Conscript.lua");
		else
			actor:AddScript("VoidWanderers.rte/Actors/Shared/Conscript.lua");
		end
	else
		actor:RemoveNumberValue("VW_Ally");
		actor:RemoveNumberValue("VW_Employer");
		actor:RemoveNumberValue("VW_SuperiorID");
		actor:RemoveNumberValue("VW_Subordinates");
		actor.PlayerControllable = true;
		actor.CanRevealUnseen = true;
		actor:FlashWhite(50);

		actor:DisableScript("VoidWanderers.rte/Actors/Shared/Conscript.lua");
	end
end

function Units.isAlly(actor)
	return actor:NumberValueExists("VW_Ally");
end

--A brain left aboard is out of the scene, where no handle finds it. One whose player has left the game is kept there too.
function Units.getPlayerBrain(activity, player)
	local handle = activity.brains.handles[player + 1];
	local brain = handle and handle();

	if brain then
		return brain;
	end

	if activity.offSceneHolder then
		for object in activity.offSceneHolder.Inventory do
			if object:GetNumberValue("VW_BrainOfPlayer") - 1 == player and not object:NumberValueExists("VW_Absent") then
				return ToActor(object);
			end
		end
	end

	return nil;
end

function Units.setBrain(actor, yes)
	if yes then
		actor:SetNumberValue("VW_Brain", 1);

		if actor:HasScript("VoidWanderers.rte/Actors/Shared/Brain.lua") then
			actor:EnableScript("VoidWanderers.rte/Actors/Shared/Brain.lua");
		else
			actor:AddScript("VoidWanderers.rte/Actors/Shared/Brain.lua");
		end
	else
		actor:RemoveNumberValue("VW_Brain");

		actor:DisableScript("VoidWanderers.rte/Actors/Shared/Brain.lua");
	end
end

function Units.isBrain(actor)
	return actor:NumberValueExists("VW_Brain");
end

--What a player's brain keeps when it is lost and restored.
Units.brainValues = {
	"Identity", "VW_BrainLevel", "VW_BrainExperience", "VW_SkillPoints",
	"VW_ToughSkill", "VW_ShieldSkill", "VW_TelekinesisSkill", "VW_ScannerSkill", "VW_HealSkill",
	"VW_SelfHealSkill", "VW_RepairSkill", "VW_SplitterSkill", "VW_QuantumSkill",
	"VW_QuantumStorage", "VW_ScannerEnabled", "VW_ShieldEnabled",
};

function Units.isPlayerBrain(actor)
	return actor:GetNumberValue("VW_BrainOfPlayer") > 0;
end

function Units.isCommander(actor)
	return (Units.isBrain(actor) or actor:GetNumberValue("VW_Prestige") ~= 0);
end

--Returns 0 for whoever is no officer, and more the more others would answer to them.
function Units.officerStanding(actor)
	if Units.isBrain(actor) then
		return math.huge;
	end

	return actor:GetNumberValue("VW_Prestige");
end

function Units.nameOf(actor)
	local name = actor:GetStringValue("VW_Name");

	return name and name ~= "" and name or actor.PresetName;
end

--TODO: For the next release, a craft should open its hatch for whoever is moving to board it, and close it behind them, by itself.
function Units.openHatchFor(craft, passenger)
	local hatchPos = craft.Pos + Vector(0, craft.Radius * 0.5);
	local distance = SceneMan:ShortestDistance(hatchPos, passenger.Pos, SceneMan.SceneWrapsX);

	if craft.HatchState == ACraft.CLOSED and distance:MagnitudeIsLessThan(craft.Radius + passenger.Radius) then
		craft:OpenHatch();
	end
end

function Units.isCommonUnit(actor)
	return (IsAHuman(actor) or IsACrab(actor)) and not (Units.isBrain(actor) or Units.isAlly(actor));
end

return Units;
