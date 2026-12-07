local Units = {};

Units.ranks = { 50, 125, 250, 500, 1000 };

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
-----------------------------------------------------------------------
-- Use given XP to determine rank
-----------------------------------------------------------------------
function Units.getRankFromXP(xp)
	local maxRank = #Units.ranks;

	for rank = 1, maxRank do
		if xp < Units.ranks[rank] then
			return rank - 1;
		end
	end

	return maxRank;
end
-----------------------------------------------------------------------
-- Buff an actor based on their rank
-----------------------------------------------------------------------
function Units.buffActor(actor, factor)
	local sqrtFactor = math.sqrt(factor);
	actor.Perceptiveness = actor.Perceptiveness * factor;
	actor.ImpulseDamageThreshold = actor.ImpulseDamageThreshold * factor;
	actor.GibImpulseLimit = actor.GibImpulseLimit * factor;
	actor.GibWoundLimit = actor.GibWoundLimit * factor;
	actor.DamageMultiplier = actor.DamageMultiplier / factor;

	for attachable in actor.Attachables do
		attachable.GibImpulseLimit = attachable.GibImpulseLimit * factor;
		attachable.GibWoundLimit = attachable.GibWoundLimit * factor;
		attachable.DamageMultiplier = attachable.DamageMultiplier / factor;
		attachable.JointStrength = attachable.JointStrength * factor;
	end
	
	local human = IsAHuman(actor) and ToAHuman(actor) or nil;

	if human then
		for _, armName in ipairs{ "FGArm", "BGArm" } do
			local arm = human[armName];
			
			if arm then
				arm.GripStrength = arm.GripStrength * factor;
				arm.ThrowStrength = arm.ThrowStrength * sqrtFactor;
			end
		end
	end
	
	local crab = IsACrab(actor) and ToACrab(actor) or nil;
	local commonActor = human or crab;

	if commonActor then
		-- AHuman's SetLimbPathTravelSpeed only writes the foreground leg's path.
		-- TODO: For the next release, AHuman's SetLimbPathTravelSpeed should write the background leg's path too.
		for _, movementState in ipairs{ Actor.WALK, Actor.RUN } do
			commonActor:SetLimbPathTravelSpeed(movementState, commonActor:GetLimbPathTravelSpeed(movementState) * sqrtFactor);
			commonActor:SetLimbPathPushForce(movementState, commonActor:GetLimbPathPushForce(movementState) * sqrtFactor);
		end

		local jetpack = commonActor.Jetpack;

		if jetpack then
			jetpack.JetTimeTotal = jetpack.JetTimeTotal * factor;

			for emission in jetpack.Emissions do
				emission.ParticlesPerMinute = emission.ParticlesPerMinute * sqrtFactor;
				emission.BurstSize = emission.BurstSize * sqrtFactor;
			end
		end
	end
end
-----------------------------------------------------------------------
-- Get a specific limb by ID
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Read the limb data of this AHuman and replace limbs accordingly
-----------------------------------------------------------------------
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
						or CreateHDFirearm(limbString); -- Lets get retarded in here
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
						newLimb = CreateTurret(limbString)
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
--
-----------------------------------------------------------------------
function Units.attemptReplaceLimb(actor, limb)
	local j = 0;
	local isArm = string.find(limb.PresetName, " Arm");
	local isLeg = string.find(limb.PresetName, " Leg");
	local isHead = string.find(limb.PresetName, " Head");
	local limbName = limb:StringValueExists("LimbName") and limb:GetStringValue("LimbName") or limb.PresetName;

	if isArm then
		j = not actor.FGArm and 1 or (not actor.BGArm and 2 or j);
	elseif isLeg then
		j = not actor.FGLeg and 3 or (not actor.BGLeg and 4 or j);
	elseif isHead and actor.Head == nil and not Units.isAnyBrain(actor) then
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
			newLimb = CreateArm(limbName .. (j == 1 and " FG" or " BG"));
		elseif isLeg then
			newLimb = CreateLeg(limbName .. (j == 3 and " FG" or " BG"));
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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

			if math.random() <= actor:GetNumberValue("VW_XP") / Units.ranks[#Units.ranks] then
				Units.setRandomName(actor);
			end
		end

		return true;
	elseif IsACrab(actor) then
		actor = ToACrab(actor);
		return false;
	end
	return false;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Units.setRandomName(actor)
	if not actor:StringValueExists("VW_Name") then
		actor:SetStringValue("VW_Name", Units.generateRandomName());
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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
-- Set actors to hunt for nearby actors of a specific team - or regroup near actors of the same team
-----------------------------------------------------------------------
function Units.huntForActors(hunter, targetTeam)
	if hunter and MovableMan:IsActor(hunter) and hunter.AIMode == Actor.AIMODE_SENTRY then
		local enemies = {};
		local brains = {};
		local closestActor, closestDistance;

		for target in MovableMan.Actors do
			if
				(targetTeam == nil or targetTeam == Activity.NOTEAM or target.Team == targetTeam)
				and target.ID ~= hunter.ID
				and (target.ClassName == "AHuman" or target.ClassName == "ACrab")
			then
				table.insert(enemies, target);
				local dist = SceneMan:ShortestDistance(hunter.Pos, target.Pos, true);

				if not closestDistance or dist:MagnitudeIsLessThan(closestDistance) then
					closestDistance = dist.Magnitude;
					closestActor = target;
				end

				if Units.isBrain(target) then
					table.insert(brains, target);
				end
			end
		end

		local target;

		if #brains > 0 and math.random(3) <= 1 then
			hunter.AIMode = Actor.AIMODE_GOTO;
			target = brains[math.random(#brains)];
			hunter:AddAIMOWaypoint(target);
		elseif #enemies > 0 then
			hunter.AIMode = Actor.AIMODE_GOTO;
			target = math.random() * SceneMan.SceneWidth * 0.3 > closestDistance and closestActor
				or enemies[math.random(#enemies)];

			if SceneMan:IsUnseen(target.Pos.X, target.Pos.Y, hunter.Team) then
				hunter:AddAISceneWaypoint(target.Pos);
			else
				hunter:AddAIMOWaypoint(target);
			end
		else
			hunter.AIMode = Actor.AIMODE_PATROL;
		end

		return target;
	end

	return nil;
end
-----------------------------------------------------------------------
-- Send actors after specific target(s)
-----------------------------------------------------------------------
function Units.hunt(hunter, targets)
	if hunter and MovableMan:IsActor(hunter) and #targets > 0 then
		local target = targets[math.random(#targets)];

		if target then
			hunter.AIMode = Actor.AIMODE_GOTO;
			hunter:ClearMovePath();

			if MovableMan:IsActor(target) and not SceneMan:IsUnseen(target.Pos.X, target.Pos.Y, hunter.Team) then
				hunter:AddAIMOWaypoint(target);
			elseif IsActor(target) then
				hunter:AddAISceneWaypoint(target.Pos);
			end

			hunter:UpdateMovePath();
			return true;
		end

		hunter.AIMode = Actor.AIMODE_PATROL;
	end

	return false;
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

					if activity.registry.DiscardableItems[actor.PresetName] ~= nil then
						for i = 1, #activity.registry.DiscardableItems[actor.PresetName] do
							if activity.registry.DiscardableItems[actor.PresetName][i] == item.PresetName then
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

				if activity.registry.DiscardableItems[actor.PresetName] ~= nil then
					for i = 1, #activity.registry.DiscardableItems[actor.PresetName] do
						if activity.registry.DiscardableItems[actor.PresetName][i] == item.PresetName then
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Units.countActors(team)
	local count = 0;

	for actor in MovableMan.Actors do
		if actor.Team == team and Units.isCommonUnit(actor) then
			count = count + 1;
		end
	end

	return count;
end
-----------------------------------------------------------------------
-- Sets whether an actor is an NPC on the player's team
-----------------------------------------------------------------------
function Units.setAlly(actor, yes)
	if yes then
		actor:SetNumberValue("VW_Ally", 1);
		actor.PlayerControllable = false;
		actor.CanRevealUnseen = false;

		if actor:HasScript("Mods/VoidWanderers.rte/Actors/Shared/Conscript.lua") then
			actor:EnableScript("Mods/VoidWanderers.rte/Actors/Shared/Conscript.lua");
		else
			actor:AddScript("Mods/VoidWanderers.rte/Actors/Shared/Conscript.lua");
		end
	else
		actor:RemoveNumberValue("VW_Ally");
		actor.PlayerControllable = true;
		actor.CanRevealUnseen = true;
		actor:FlashWhite(50);

		actor:DisableScript("Mods/VoidWanderers.rte/Actors/Shared/Conscript.lua");
	end

	if Units.isBrain(actor) then
		actor:DisableScript("Mods/VoidWanderers.rte/Actors/Shared/Conscript.lua");
	end
end
-----------------------------------------------------------------------
-- Whether an actor is an NPC on the player's team
-----------------------------------------------------------------------
function Units.isAlly(actor)
	return actor:NumberValueExists("VW_Ally");
end
-----------------------------------------------------------------------
-- Sets whether an actor is a VW brain for anyone
-----------------------------------------------------------------------
function Units.setBrain(actor, yes)
	if yes then
		actor:SetNumberValue("VW_Brain", 1);

		if actor:HasScript("Mods/VoidWanderers.rte/Actors/Shared/Brain.lua") then
			actor:EnableScript("Mods/VoidWanderers.rte/Actors/Shared/Brain.lua");
		else
			actor:AddScript("Mods/VoidWanderers.rte/Actors/Shared/Brain.lua");
		end
	else
		actor:RemoveNumberValue("VW_Brain");

		actor:DisableScript("Mods/VoidWanderers.rte/Actors/Shared/Brain.lua");
	end
end
-----------------------------------------------------------------------
-- Whether an actor is a VW brain for anyone
-----------------------------------------------------------------------
function Units.isBrain(actor)
	return actor:NumberValueExists("VW_Brain");
end
-----------------------------------------------------------------------
-- Whether an actor is a VW brain or a mission's brain
-----------------------------------------------------------------------
function Units.isAnyBrain(actor)
	return Units.isBrain(actor) or actor:IsInGroup("MissionBrain");
end
-----------------------------------------------------------------------
-- Whether an actor is the brain or otherwise prestigious
-----------------------------------------------------------------------
function Units.isCommander(actor)
	return (Units.isBrain(actor) or actor:GetNumberValue("VW_Prestige") ~= 0);
end
-----------------------------------------------------------------------
-- Whether an actor is a generic unit
-----------------------------------------------------------------------
function Units.isCommonUnit(actor)
	return (IsAHuman(actor) or IsACrab(actor)) and not (Units.isAnyBrain(actor) or Units.isAlly(actor));
end

return Units;
