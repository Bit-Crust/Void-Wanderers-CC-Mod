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
-----------------------------------------------------------------------
--	Lists the parts of the host's preset that the host lacks, or has another part in the place of, priced by their share of what
--	the whole host is sold for. A part comes with all that is attached to it, so a leg is sold and not its foot, unless the foot
--	is all that is missing.
-----------------------------------------------------------------------
function Refits.getRefits(host, hostPrice)
	local cast = _G["To" .. host.ClassName];
	local preset = cast(PresetMan:GetPreset(host.ClassName, host.PresetName, host.ModuleName));
	local refits = {};
	host = cast(host);

	local function addRefit(part, name, slot, holderSlot, replaced)
		if part.Mass > 0 and Refits.isMade(part) then
			table.insert(refits, {
				part = part,
				slot = slot,
				holderSlot = holderSlot,
				name = name or part.PresetName,
				replaced = replaced and replaced.PresetName,
				price = math.max(1, math.floor(hostPrice * math.min(1, Refits.priceFactor * part.Mass / preset.Mass) + 0.5)),
			});
		end
	end

	--What an arm or a turret holds is equipment, and a part in a slot is compared by its slot.
	local function addMissingAttachables(holder, presetHolder, holderSlot, slotted)
		local counts = {};

		for part in holder.Attachables do
			local name = part:GetModuleAndPresetName();
			counts[name] = (counts[name] or 0) + 1;
		end

		for part in presetHolder.Attachables do
			if not slotted[part.UniqueID] and not IsHeldDevice(part) then
				local name = part:GetModuleAndPresetName();
				counts[name] = (counts[name] or 0) - 1;

				if counts[name] < 0 then
					addRefit(part, nil, nil, holderSlot);
				end
			end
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
			else
				addRefit(part, Refits.slotNames[slot] or slot, slot, nil, current);
			end
		end
	end

	addMissingAttachables(host, preset, nil, slotted);

	return refits;
end

function Refits.fit(activity, host, refit)
	local part = refit.part:Clone();
	host = _G["To" .. host.ClassName](host);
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

	if refit.slot then
		holder[refit.slot] = part;
	else
		holder:AddAttachable(part);
	end
end

return Refits;
