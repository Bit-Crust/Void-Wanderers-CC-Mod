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

function Refits.isMade(part)
	for _, material in ipairs(Refits.grownMaterials) do
		if part.Material.PresetName:find(material) then
			return false;
		end
	end

	return true;
end
-----------------------------------------------------------------------
--	Lists the parts of the host's preset that the host lacks, or has another part in the place of, priced by their share of what
--	the whole host is sold for. A part comes with all that is attached to it, so a leg is sold and not its foot.
-----------------------------------------------------------------------
function Refits.getRefits(host, hostPrice)
	local cast = _G["To" .. host.ClassName];
	local preset = cast(PresetMan:GetPreset(host.ClassName, host.PresetName, host.ModuleName));
	local refits = {};
	local slotted = {};
	host = cast(host);

	local function addRefit(part, slot, replaced)
		if part.Mass > 0 and Refits.isMade(part) then
			table.insert(refits, {
				part = part,
				slot = slot,
				name = Refits.slotNames[slot] or slot or part.PresetName,
				replaced = replaced and replaced.PresetName,
				price = math.max(1, math.floor(hostPrice * math.min(1, Refits.priceFactor * part.Mass / preset.Mass) + 0.5)),
			});
		end
	end

	for _, slot in ipairs(Refits.slots[host.ClassName] or {}) do
		local part, current = preset[slot], host[slot];

		if part then
			slotted[part.UniqueID] = true;

			if slot ~= "Head" and not (current and current:GetModuleAndPresetName() == part:GetModuleAndPresetName()) then
				addRefit(part, slot, current);
			end
		end
	end

	local counts = {};

	for part in host.Attachables do
		local name = part:GetModuleAndPresetName();
		counts[name] = (counts[name] or 0) + 1;
	end

	for part in preset.Attachables do
		if not slotted[part.UniqueID] then
			local name = part:GetModuleAndPresetName();
			counts[name] = (counts[name] or 0) - 1;

			if counts[name] < 0 then
				addRefit(part);
			end
		end
	end

	return refits;
end

function Refits.fit(activity, host, refit)
	local part = refit.part:Clone();
	host = _G["To" .. host.ClassName](host);

	if host:NumberValueExists("VW_Strength") then
		activity.units.strengthenPart(part, host:GetNumberValue("VW_Strength"));
	end

	--What an arm holds is deleted with it when it is replaced.
	if refit.slot == "FGArm" then
		host:UnequipFGArm();
	elseif refit.slot == "BGArm" then
		host:UnequipBGArm();
	end

	if refit.slot then
		host[refit.slot] = part;
	else
		host:AddAttachable(part);
	end
end

return Refits;
