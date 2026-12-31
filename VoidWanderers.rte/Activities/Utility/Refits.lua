local Refits = {};

Refits.slots = {
	AHuman = { "Head", "FGArm", "BGArm", "FGLeg", "BGLeg", "Jetpack" },
	ACrab = { "Turret", "LeftFGLeg", "LeftBGLeg", "RightFGLeg", "RightBGLeg", "Jetpack" },
};
Refits.slotNames = {
	FGArm = "Front arm",
	BGArm = "Back arm",
	FGLeg = "Front leg",
	BGLeg = "Back leg",
	LeftFGLeg = "Left front leg",
	LeftBGLeg = "Left back leg",
	RightFGLeg = "Right front leg",
	RightBGLeg = "Right back leg",
};
Refits.prosthetics = {
	FGArm = "Prosthetic Arm",
	BGArm = "Prosthetic Arm",
	FGLeg = "Prosthetic Leg",
	BGLeg = "Prosthetic Leg",
};
Refits.priceFactor = 2;
Refits.grownMaterials = { "Flesh", "Bone" };

--What is made leaves no flesh torn when it comes off, which tells a helmet from an Exterminator's skull.
function Refits.isMade(part)
	for _, material in ipairs(Refits.grownMaterials) do
		if part.Material.PresetName:find(material) then
			return false;
		end
	end

	return not (part.ParentBreakWound and part.ParentBreakWound.Material.PresetName:find("Flesh"));
end

--Held Armor names on a part's preset the device it is carried in, and without that module nothing is known as armor.
function Refits.getArmorPreset(part)
	local preset = PresetMan:GetPreset(part.ClassName, part.PresetName, part.ModuleName);
	preset = preset and preset.ModuleName == part.ModuleName and ToAttachable(preset);
	return preset and preset:StringValueExists("CarriedAs") and preset or nil;
end

function Refits.getArmor(holder)
	local armor = {};

	for part in holder.Attachables do
		if Refits.getArmorPreset(part) then
			table.insert(armor, part);
		end
	end

	return armor;
end

--Takes armor off, and returns it as carried, owned by Lua. What veterancy changed of it is undone, and its wounds are kept.
function Refits.takeOffArmor(holder, armor)
	local preset = Refits.getArmorPreset(armor);
	local device = PresetMan:GetPreset("HeldDevice", preset:GetStringValue("CarriedAs"), preset.ModuleID);
	local carried = CreateHeldDevice(device.PresetName, device.ModuleName);

	for _, part in ipairs(Refits.getArmor(carried)) do
		carried:RemoveAttachable(part.UniqueID, false, false);
	end

	armor.GibImpulseLimit = preset.GibImpulseLimit;
	armor.GibWoundLimit = preset.GibWoundLimit;
	armor.DamageMultiplier = preset.DamageMultiplier;
	armor.JointStrength = preset.JointStrength;
	carried:AddAttachable(holder:RemoveAttachable(armor.UniqueID, false, false));

	return carried;
end

--Moves what armor is worn on one head to another, in place of its own, set as it was from the top front corner of the sprite.
function Refits.moveArmor(from, to)
	local worn = Refits.getArmor(from);

	if #worn > 0 then
		for _, part in ipairs(Refits.getArmor(to)) do
			to:RemoveAttachable(part.UniqueID, false, false);
		end
	end

	for _, part in ipairs(worn) do
		local offset = part.ParentOffset + to.SpriteOffset - from.SpriteOffset + Vector(to:GetSpriteWidth() - from:GetSpriteWidth(), 0);
		to:AddAttachable(from:RemoveAttachable(part.UniqueID, false, false), offset);
	end
end

-----------------------------------------------------------------------
--	Lists the parts of the host's preset that the host lacks, or has another part in the place of, priced by their share of what
--	the whole host is sold for. A part comes with all that is attached to it, so a leg is sold and not its foot, unless the foot
--	is all that is missing. Without a host price only prosthetics are listed, which stand in for lost limbs that were grown, at
--	the prices given by preset name. Armor replaces other armor worn in its place, and what is worn on a replaced head is kept,
--	so the armor of the new one is not paid for.
-----------------------------------------------------------------------
function Refits.getRefits(host, hostPrice, prostheticPrices)
	local cast = _G["To" .. host.ClassName];
	local preset = cast(PresetMan:GetPreset(host.ClassName, host.PresetName, host.ModuleName));
	local refits = {};
	host = cast(host);

	local function addRefit(part, name, slot, holderSlot, replaced)
		if hostPrice and part.Mass > 0 and Refits.isMade(part) then
			local mass = part.Mass;

			if slot and replaced and #Refits.getArmor(replaced) > 0 then
				for _, armor in ipairs(Refits.getArmor(part)) do
					mass = mass - armor.Mass;
				end
			end

			table.insert(refits, {
				part = part,
				slot = slot,
				holderSlot = holderSlot,
				name = name or part.PresetName,
				replaced = replaced and PresetMan:GetPreset(replaced.ClassName, replaced.PresetName, replaced.ModuleName),
				armorID = not slot and replaced and replaced.UniqueID or nil,
				price = math.max(1, math.floor(hostPrice * math.min(1, Refits.priceFactor * mass / preset.Mass) + 0.5)),
			});
		end
	end

	--What an arm or a turret holds is equipment, and a part in a slot is compared by its slot.
	local function addMissingAttachables(holder, presetHolder, holderSlot, slotted)
		local counts = {};
		local missing = {};
		local otherArmor;

		for part in holder.Attachables do
			local name = part:GetModuleAndPresetName();
			counts[name] = (counts[name] or 0) + 1;
		end

		for part in presetHolder.Attachables do
			if not slotted[part.UniqueID] and not IsHeldDevice(part) then
				local name = part:GetModuleAndPresetName();
				counts[name] = (counts[name] or 0) - 1;

				if counts[name] < 0 then
					table.insert(missing, part);
				end
			end
		end

		for _, part in ipairs(Refits.getArmor(holder)) do
			if counts[part:GetModuleAndPresetName()] > 0 then
				otherArmor = otherArmor or part;
			end
		end

		for _, part in ipairs(missing) do
			addRefit(part, nil, nil, holderSlot, Refits.getArmorPreset(part) and otherArmor);
		end
	end

	local function isSame(part, current)
		return current ~= nil and current:GetModuleAndPresetName() == part:GetModuleAndPresetName();
	end

	local slotted = {};

	for _, slot in ipairs(Refits.slots[host.ClassName] or {}) do
		local part, current = preset[slot], host[slot];

		if part then
			slotted[part.UniqueID] = true;

			if isSame(part, current) then
				local slottedInPart = {};

				if IsLeg(part) and part.Foot then
					slottedInPart[part.Foot.UniqueID] = true;

					if not isSame(part.Foot, current.Foot) then
						addRefit(part.Foot, (Refits.slotNames[slot]:gsub("leg", "foot")), "Foot", slot, current.Foot);
					end
				end

				addMissingAttachables(current, part, slot, slottedInPart);
			elseif not current and prostheticPrices[Refits.prosthetics[slot]] and not Refits.isMade(part) then
				table.insert(refits, {
					part = CreateHeldDevice(Refits.prosthetics[slot], "VoidWanderers.rte"),
					slot = slot,
					isProsthetic = true,
					name = Refits.slotNames[slot],
					price = prostheticPrices[Refits.prosthetics[slot]],
				});
			else
				addRefit(part, Refits.slotNames[slot] or slot, slot, nil, current);
			end
		end
	end

	addMissingAttachables(host, preset, nil, slotted);

	return refits;
end

--Returns the armor taken off to make place, as carried and owned by Lua, or nil if there was none.
function Refits.fit(activity, host, refit)
	host = _G["To" .. host.ClassName](host);

	if refit.isProsthetic then
		activity.units.attemptReplaceLimb(host, refit.part, refit.slot);

		if host:NumberValueExists("VW_Strength") then
			activity.units.strengthenPart(host[refit.slot], host:GetNumberValue("VW_Strength"));
		end

		return nil;
	end

	local part = refit.part:Clone();
	local holder = refit.holderSlot and host[refit.holderSlot] or host;

	--Veterancy strengthens only what is attached to the host itself.
	if not refit.holderSlot and host:NumberValueExists("VW_Strength") then
		activity.units.strengthenPart(part, host:GetNumberValue("VW_Strength"));
	end

	--What an arm holds is deleted with it when it is replaced.
	if refit.slot == "FGArm" then
		host:UnequipFGArm();
	elseif refit.slot == "BGArm" then
		host:UnequipBGArm();
	end

	local takenOff;

	if refit.slot then
		if holder[refit.slot] then
			Refits.moveArmor(holder[refit.slot], part);
		end

		holder[refit.slot] = part;
	else
		takenOff = refit.armorID and Refits.takeOffArmor(holder, ToAttachable(MovableMan:FindObjectByUniqueID(refit.armorID)));
		holder:AddAttachable(part);
	end

	return takenOff;
end

return Refits;
