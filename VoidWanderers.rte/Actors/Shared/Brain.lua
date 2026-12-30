--Whoever of the brain and the allied units around it has the least of their health, if anyone is hurt.
local function findPatient(self)
	local patient = nil;
	local leastHealth = nil;

	for actor in MovableMan.Actors do
		if
			(actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
			and actor.Team == self.Team
			and actor.Health > 0
			and not actor:IsDead()
			and (actor.Health < actor.MaxHealth or actor.WoundCount > 0)
			and SceneMan:ShortestDistance(self.Pos, actor.Pos, true):MagnitudeIsLessThan(self.nanohealRange)
		then
			local health = actor.Health / actor.MaxHealth;

			if not patient or health < leastHealth then
				patient = actor;
				leastHealth = health;
			end
		end
	end

	return patient;
end

local function surveyTargets(self)
	local targets = { foes = {}, patient = findPatient(self) };
	local foeRange = self.distPerPower * self.telekinesisLevel;
	local foeDistance = foeRange;
	local armedFoeDistance = foeRange;
	local itemDistance = foeRange;

	for actor in MovableMan.Actors do
		if (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") and not self.units.isBrain(actor) then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

			if actor.Team ~= self.Team and distance <= foeRange then
				table.insert(targets.foes, actor);

				if distance <= foeDistance then
					targets.foe = actor;
					foeDistance = distance;
				end

				if distance <= armedFoeDistance and IsAHuman(actor) and ToAHuman(actor).EquippedItem then
					targets.armedFoe = actor;
					armedFoeDistance = distance;
				end
			end
		end
	end

	for item in MovableMan.Items do
		local distance = SceneMan:ShortestDistance(self.Pos, item.Pos, true).Magnitude;

		if distance <= itemDistance then
			targets.item = item;
			itemDistance = distance;
		end
	end

	return targets;
end

local function addGlow(position)
	local pix = CreateMOPixel("Huge Glow");
	pix.Pos = position;
	MovableMan:AddParticle(pix);
end

local function setQuantumStorage(self, amount)
	self.quantumStorage = math.min(amount, self.quantumCapacity);
	self:SetNumberValue("VW_QuantumStorage", self.quantumStorage);
end

--Priced by the body's preset, so neither gear nor lost limbs change it.
local function getNanohealPrice(self, patient)
	local preset = PresetMan:GetPreset(patient.ClassName, patient.PresetName, patient.ModuleName);
	local mass = preset and ToActor(preset).Mass or patient.Mass;
	return math.ceil(math.max(self.constants.NanohealBasePrice, mass * self.constants.NanohealPricePerMass) * self.nanohealPriceFactor);
end

local function startNanohealing(self, patient)
	self.nanohealPatientID = patient.UniqueID;
	self.nanohealTimer:Reset();
	self.nanohealWoundTimer:Reset();
	self.nanohealSwarm = SwarmCreate(self, patient);
	setQuantumStorage(self, self.quantumStorage - getNanohealPrice(self, patient));
end

local function stopNanohealing(self)
	SwarmDestroy(self.nanohealSwarm);
	self.nanohealPatientID = nil;
	self.nanohealSwarm = nil;
end

local function getMendableWoundCount(self, item)
	return math.min(item:GetWoundCount(), math.floor(self.quantumStorage / self.repairPricePerWound));
end

local function getSynthesisItems(self)
	self.synthesisItems = self.synthesisItems or callInActivity(self, {"economy", "getAvailableQuantumItems"}, {});
	return self.synthesisItems;
end

local function getSynthesisPageCount(self)
	return math.max(1, math.ceil(#getSynthesisItems(self) / self.synthesisItemsPerPage));
end

local function getSynthesisPageItem(self, slot)
	return getSynthesisItems(self)[(self.synthesisPage - 1) * self.synthesisItemsPerPage + slot];
end

local function getLastSynthesis(self)
	for _, item in ipairs(getSynthesisItems(self)) do
		if item.module .. "/" .. item.preset == self:GetStringValue("VW_LastSynthesis") then
			return item;
		end
	end
end

local function synthesize(self, entry)
	local item = self.spawning.makeItem(entry.class, entry.preset, entry.module);

	if item then
		self:AddInventoryItem(item);
		self:GetController():SetState(Controller.WEAPON_CHANGE_PREV, true);
		self:SetStringValue("VW_LastSynthesis", entry.module .. "/" .. entry.preset);
		setQuantumStorage(self, self.quantumStorage - entry.Price);
	end
end

local function getNanolyzedMatter(self)
	return math.floor(self.EquippedItem.Mass * self.quantumEfficacy);
end

local function makeTelekineticPower(name, level, cost, targetType, use)
	return {
		describe = function(self, targets)
			if self.telekinesisLevel < level then
				return name .. " (needs Telekinesis " .. level .. ")", false;
			end

			local isArea = targetType == "foes";
			local target = targets[isArea and "foe" or targetType];
			local targetName = target and (isArea and #targets.foes .. (#targets.foes > 1 and " foes" or " foe") or target.PresetName);
			local ready = self.energy >= cost and self.telekineticCoolDownTimer:IsPastSimMS(self.telekeneticCoolDown);

			return name .. (targetName and " " .. targetName or "") .. ", " .. cost .. "% psychic", target ~= nil and ready;
		end,
		use = function(self, targets)
			use(self, targets);
			self.telekineticCoolDownTimer:Reset();
			self.energy = self.energy - cost;
		end
	};
end

local function makeSynthesisPower(slot)
	return {
		describe = function(self)
			local item = getSynthesisPageItem(self, slot);

			if not item then
				return "Empty", false;
			end

			return item.preset .. ", " .. item.Price .. " q", self.quantumStorage >= item.Price;
		end,
		use = function(self)
			synthesize(self, getSynthesisPageItem(self, slot));
		end
	};
end

local function makePagingPower(name, step)
	return {
		describe = function(self)
			local pageCount = getSynthesisPageCount(self);
			return name .. " (" .. self.synthesisPage .. "/" .. pageCount .. ")", pageCount > 1;
		end,
		use = function(self)
			self.synthesisPage = (self.synthesisPage - 1 + step) % getSynthesisPageCount(self) + 1;
		end
	};
end

--Keyed by the preset names of the slices of the PDA menu.
local function makePowers()
	return {
		["Shield"] = {
			describe = function(self)
				if self.shieldLevel < 1 then
					return "Shield (needs Force field skill)", false;
				end

				return "Shield " .. (self.shieldEnabled and "ON" or "OFF"), true;
			end,
			use = function(self)
				self.shieldEnabled = not self.shieldEnabled;
				self:SetNumberValue("VW_ShieldEnabled", self.shieldEnabled and 1 or 0);
			end
		},
		["Scanner"] = {
			describe = function(self)
				if self.scannerLevel < 1 then
					return "Scanner (needs Scanning skill)", false;
				end

				return "Scanner " .. (self.scannerEnabled and "ON" or "OFF"), true;
			end,
			use = function(self)
				self.scannerEnabled = not self.scannerEnabled;
				self:SetNumberValue("VW_ScannerEnabled", self.scannerEnabled and 1 or 0);
			end
		},

		["Distort"] = makeTelekineticPower("Distort", 1, 35, "foe", function(self, targets)
			self.aimDistortSwarm = SwarmCreate(self, targets.foe);
			self.aimDistortTargetID = targets.foe.UniqueID;
		end),
		["Push"] = makeTelekineticPower("Push", 2, 25, "foes", function(self, targets)
			for _, foe in ipairs(targets.foes) do
				local pow = 600 * self.telekinesisLevel;
				local angle = SceneMan:ShortestDistance(self.Pos, foe.Pos, true).AbsRadAngle;
				foe:AddImpulseForce(Vector(math.cos(-angle) * pow, math.sin(-angle) * pow), Vector(0, 0));
				foe.Status = Actor.UNSTABLE;
				addGlow(foe.Pos);
			end

			addGlow(self.focalPart.Pos);
		end),
		["Teleport"] = makeTelekineticPower("Teleport", 3, 20, "item", function(self, targets)
			addGlow(self.focalPart.Pos);
			addGlow(targets.item.Pos);
			self:AddInventoryItem(MovableMan:RemoveItem(targets.item));
		end),
		["Disarm"] = makeTelekineticPower("Disarm", 4, 45, "armedFoe", function(self, targets)
			local weapon = ToAHuman(targets.armedFoe).EquippedItem;

			if weapon.ClassName == "TDExplosive" then
				weapon:GibThis();
			else
				local angle = SceneMan:ShortestDistance(self.Pos, weapon.Pos, true).AbsRadAngle;
				local pulledWeapon = weapon:Clone();
				pulledWeapon.Pos = weapon.Pos;

				pulledWeapon.Vel = Vector(
					-math.cos(-angle) * (2 * self.telekinesisLevel),
					-math.sin(-angle) * (2 * self.telekinesisLevel)
				);

				MovableMan:AddItem(pulledWeapon);
				weapon.ToDelete = true;
			end

			addGlow(weapon.Pos);
			addGlow(self.Pos);
		end),
		["Kill"] = makeTelekineticPower("Kill", 5, 65, "foe", function(self, targets)
			local foe = targets.foe;

			for i = 1, self.telekinesisLevel / 4 do
				local pix = CreateMOPixel("Hit particle");
				pix.Pos = foe.Pos + Vector(-2 + math.random(4), -2 + math.random(4));
				pix.Vel = Vector(-2 + math.random(4), -2 + math.random(4));
				MovableMan:AddParticle(pix);
			end

			addGlow(foe.Pos);
			addGlow(self.Pos);

			self.damageThreatID = foe.UniqueID;
			foe:AddAbsImpulseForce(Vector(0, -6), Vector(0, 0));
		end),

		["Morale"] = {
			describe = function(self)
				return "Morale, regenerating " .. (#self.moraleTargetIDs == 0 and "self" or "self and " .. #self.moraleTargetIDs), false;
			end
		},
		["Nanoheal"] = {
			describe = function(self, targets)
				if self.nanomedicineLevel < 1 then
					return "Nanoheal (needs Nanomedicine skill)", false;
				end

				if self.nanohealPatientID then
					return "Nanohealing...", false;
				end

				local patient = targets.patient;

				if not patient then
					return "Nanoheal, nobody nearby is hurt", false;
				end

				local price = getNanohealPrice(self, patient);
				local name = patient.UniqueID == self.UniqueID and "self" or patient.PresetName;

				return "Nanoheal " .. name .. ", " .. price .. " q", self.quantumStorage >= price;
			end,
			use = function(self, targets)
				startNanohealing(self, targets.patient);
			end
		},
		["Repair"] = {
			describe = function(self)
				if self.repairLevel < 1 then
					return "Repair item (needs Engineering skill)", false;
				end

				local item = self.EquippedItem;

				if not item or item.MissionCritical then
					return "Repair item", false;
				end

				local woundCount = item:GetWoundCount();

				if woundCount == 0 then
					return item.PresetName .. " is undamaged", false;
				end

				local mendable = getMendableWoundCount(self, item);

				if mendable == 0 then
					return "Repair " .. item.PresetName .. ", from " .. self.repairPricePerWound .. " q", false;
				end

				local extent = mendable < woundCount and " " .. mendable .. "/" .. woundCount or "";

				return "Repair " .. item.PresetName .. extent .. ", " .. mendable * self.repairPricePerWound .. " q", true;
			end,
			use = function(self)
				local item = self.EquippedItem;
				local mendable = getMendableWoundCount(self, item);
				local remaining = item:GetWoundCount() - mendable;

				--RemoveWounds may spend its count on parts that have no wounds left, and remove fewer than asked.
				while item:GetWoundCount() > remaining do
					item:RemoveWounds(1);
				end

				setQuantumStorage(self, self.quantumStorage - mendable * self.repairPricePerWound);
			end
		},

		["Synthesize Last"] = {
			describe = function(self)
				local item = getLastSynthesis(self);

				if not item then
					return "Nothing synthesized yet", false;
				end

				return "Make " .. item.preset .. ", " .. item.Price .. " q", self.quantumStorage >= item.Price;
			end,
			use = function(self)
				synthesize(self, getLastSynthesis(self));
			end
		},
		["Nanolyze"] = {
			describe = function(self)
				if not self.EquippedItem then
					return "Nanolyze item", false;
				end

				if self.EquippedItem.MissionCritical then
					return "Can't nanolyze this", false;
				end

				return "Nanolyze " .. self.EquippedItem.PresetName .. ", +" .. getNanolyzedMatter(self) .. " q", self.quantumStorage < self.quantumCapacity;
			end,
			use = function(self)
				setQuantumStorage(self, self.quantumStorage + getNanolyzedMatter(self));
				self.EquippedItem.ToDelete = true;
				self:GetController():SetState(Controller.WEAPON_CHANGE_NEXT, true);
			end
		},

		["Previous Page"] = makePagingPower("Previous", -1),
		["Synthesize 1"] = makeSynthesisPower(1),
		["Synthesize 2"] = makeSynthesisPower(2),
		["Synthesize 3"] = makeSynthesisPower(3),
		["Next Page"] = makePagingPower("Next", 1)
	};
end

local function refreshSlices(self, pieMenu, targets)
	for slice in pieMenu.PieSlices do
		local power = self.powers[slice.PresetName];

		if power then
			slice.Description, slice.Enabled = power.describe(self, targets);
		elseif slice.SubPieMenu then
			refreshSlices(self, slice.SubPieMenu, targets);
		end
	end
end

--Hovering a slice opens its sub-menu even if the slice is disabled, so a locked one is a slice of its own that has none.
local function renewMenu(self)
	local isMedical = self.moraleLevel > 0 or self.nanomedicineLevel > 0 or self.repairLevel > 0;
	local isSkilled = isMedical or self.toughnessLevel > 0 or self.shieldLevel > 0 or self.telekinesisLevel > 0 or self.scannerLevel > 0 or self.splitterLevel > 0;
	local menuSlice = CreatePieSlice(isSkilled and "PDA Menu" or "Locked PDA Menu", "VoidWanderers.rte");

	if isSkilled then
		local function lock(pieMenu, presetName)
			pieMenu:ReplacePieSlice(pieMenu:GetFirstPieSliceByPresetName(presetName), CreatePieSlice("Locked " .. presetName, "VoidWanderers.rte"));
		end

		local menu = menuSlice.SubPieMenu;

		if self.telekinesisLevel < 1 then
			lock(menu, "Telekinesis");
		end

		if self.splitterLevel < 1 then
			lock(menu, "Quantum");
		end

		if not isMedical then
			lock(menu, "Skills");
		elseif self.moraleLevel < 1 then
			lock(menu:GetFirstPieSliceByPresetName("Skills").SubPieMenu, "Morale");
		end
	end

	local oldSlice = self.PieMenu:GetFirstPieSliceByPresetName("PDA Menu") or self.PieMenu:GetFirstPieSliceByPresetName("Locked PDA Menu");

	if oldSlice then
		self.PieMenu:ReplacePieSlice(oldSlice, menuSlice);
	else
		self.PieMenu:AddPieSlice(menuSlice, nil);
	end
end

local function applySkills(self)
	local reference = _G["To" .. self.ClassName](PresetMan:GetPreset(self.ClassName, self.PresetName, self.ModuleName));

	self.level = self:GetNumberValue("VW_BrainLevel");
	self.toughnessLevel = self:GetNumberValue("VW_ToughSkill");
	self.shieldLevel = self:GetNumberValue("VW_ShieldSkill");
	self.telekinesisLevel = self:GetNumberValue("VW_TelekinesisSkill");
	self.scannerLevel = self:GetNumberValue("VW_ScannerSkill");
	self.moraleLevel = self:GetNumberValue("VW_HealSkill");
	self.nanomedicineLevel = self:GetNumberValue("VW_SelfHealSkill");
	self.repairLevel = self:GetNumberValue("VW_RepairSkill");
	self.splitterLevel = self:GetNumberValue("VW_SplitterSkill");
	self.quantumStorageLevel = self:GetNumberValue("VW_QuantumSkill");

	local healthProportion = self.Health / self.MaxHealth;
	self.MaxHealth = reference.MaxHealth * (100 + self.level) / 100;
	self.Health = self.MaxHealth * healthProportion;

	self.energy = 100;
	self.maxEnergy = 100;

	self.quantumCapacity = (1 + self.quantumStorageLevel) * self.constants.QuantumCapacityPerLevel;
	self.quantumEfficacy = (1 + self.splitterLevel) * self.constants.QuantumSplitterEffectiveness;
	self.quantumStorage = math.max(0, self:GetNumberValue("VW_QuantumStorage"));

	self.repairPricePerWound = 10 - self.repairLevel;
	self.nanohealPriceFactor = 1 - 0.1 * (self.nanomedicineLevel - 1);

	self.scannerEnabled = self:GetNumberValue("VW_ScannerEnabled") ~= 0;
	self.scannerRange = 200 + self.scannerLevel * 160;

	self.shieldEnabled = self:GetNumberValue("VW_ShieldEnabled") ~= 0;
	self.shieldRadius = 75;
	self.shieldRadiusPerPower = 25;
	self.shieldIneffectiveRadius = 25;
	self.shieldMinVelocity = 25;
	self.shieldPressure = 0;
	self.shieldPressureAmp = 10;
	self.shieldDepressureDelay = 1000;

	self.depressureTimer = Timer();
	self.depressureTimer:SetSimTimeLimitMS(self.shieldDepressureDelay);
	self.shieldThreatLinger = 3000;
	self.shieldThreatTimer = nil;
	self.shieldLastHealth = self.Health;
	
	local moraleFactor = 1 - self.moraleLevel / 5;
	self.baseMoraleDelay = 40 + 200 * moraleFactor;
	self.moraleIncrementPerTarget = 30 + 150 * moraleFactor;
	self.moraleIncrementPerWound = 10 + 50 * moraleFactor;
	self.moraleSelfShare = 1 / 3;
	self.moraleTimer = Timer();
	self.moraleTimer:SetSimTimeLimitMS(self.baseMoraleDelay);

	self.crossTimer = Timer();
	self.crossTimer:SetSimTimeLimitMS(800);

	self.visual = {};
	self.visual.Colors = { 135, 133, 149, 148, 145, 148, 149, 133 };
	self.visual.CurrentColor = 0;
	self.visual.Rotation = 0;
	self.visual.RPM = 60;
	self.visual.ArcCount = 3;

	self.moraleRange = 50 + self.moraleLevel * 5;
	self.moraleTargetIDs = {};

	local toughnessFactor = (1 + self.toughnessLevel / 5);
	self.AimDistance = reference.AimDistance * toughnessFactor;
	self.ImpulseDamageThreshold = reference.ImpulseDamageThreshold * toughnessFactor;
	self.GibWoundLimit = reference.GibWoundLimit * toughnessFactor;
	self.GibImpulseLimit = reference.GibImpulseLimit * toughnessFactor;

	for _, limb in ipairs({"Head", "FGArm", "BGArm", "FGLeg", "BGLeg", "Turret", "LeftFGLeg", "LeftBGLeg", "RightFGLeg", "RightBGLeg"}) do
		if self[limb] and reference[limb] then
			self[limb].GibWoundLimit = reference[limb].GibWoundLimit * toughnessFactor;
			self[limb].GibImpulseLimit = reference[limb].GibImpulseLimit * toughnessFactor;
		end
	end

	for _, arm in ipairs({"FGArm", "BGArm"}) do
		if self[arm] then
			self[arm].GripStrength = 400000;
		end
	end

	if self.Jetpack and reference.Jetpack then
		local softnessFactor = math.sqrt(toughnessFactor);
		self.Jetpack.JetTimeTotal = reference.Jetpack.JetTimeTotal * softnessFactor;
		self.Jetpack.JetTimeLeft = reference.Jetpack.JetTimeLeft * softnessFactor;
		self.Jetpack.JetReplenishRate = reference.Jetpack.JetReplenishRate * softnessFactor;

		local emissionFactor = softnessFactor / (self.jetpackSoftness or 1);
		self.jetpackSoftness = softnessFactor;

		for em in self.Jetpack.Emissions do
			em.ParticlesPerMinute = em.ParticlesPerMinute * emissionFactor;
			em.BurstSize = em.BurstSize * emissionFactor;
		end
	end

	renewMenu(self);
end

do
	local tempvar = nil;

	function readFromActivity(self, path) 
		tempvar = nil;
		ActivityMan:GetActivity():SendMessage("read_from_activity", {self, path});
		return tempvar;
	end

	function callInActivity(self, path, arguments) 
		tempvar = nil;
		ActivityMan:GetActivity():SendMessage("call_in_activity", {self, path, arguments});
		return unpack(tempvar);
	end

	function OnMessage(self, message, context)
		if message == "return_from_activity" then
			tempvar = context;
		elseif message == "VW_LeavingScene" then
			LeaveScene(self);
		elseif message == "VW_SkillsChanged" then
			applySkills(self);
		end
	end
end

function Create(self)
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.drawing = dofile("VoidWanderers.rte/Activities/Utility/Drawing.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.constants = dofile("VoidWanderers.rte/Activities/Utility/Constants.lua");

	self.powers = makePowers();
	self.synthesisPage = 1;
	self.synthesisItemsPerPage = 3;

	self.distPerPower = 100;
	self.telekeneticCoolDown = 3000;
	self.nanohealRange = 100;
	self.nanohealDuration = 6000;

	self.holdTimer = Timer();
	self.energyTickTimer = Timer();
	self.telekineticCoolDownTimer = Timer();
	self.nanohealTimer = Timer();
	self.nanohealWoundTimer = Timer();
	self.nanohealWoundTimer:SetSimTimeLimitMS(100);
	
	applySkills(self);
end

function WhilePieMenuOpen(self, pieMenu)
	local menuSlice = pieMenu:GetFirstPieSliceByPresetName("PDA Menu");

	if menuSlice then
		refreshSlices(self, menuSlice.SubPieMenu, surveyTargets(self));
	end
end

function Update(self)
	if ActivityMan:GetActivity().ActivityState ~= Activity.RUNNING then
		return;
	end

	if self.Health <= 0 or self.Status >= Actor.DYING or (IsAHuman(self) and not self.Head) then
		return;
	end

	self.focalPart = self.Head or self.Turret or self;

	local aimDistortTarget = self.aimDistortTargetID and MovableMan:FindObjectByUniqueID(self.aimDistortTargetID);

	if aimDistortTarget and MovableMan:IsActor(aimDistortTarget) then
		aimDistortTarget = ToActor(aimDistortTarget);

		if not self.telekineticCoolDownTimer:IsPastSimMS(self.telekeneticCoolDown) then
			aimDistortTarget:GetController():SetState(Controller.AIM_UP, true);
			SwarmUpdate(self.aimDistortSwarm);

			if aimDistortTarget:GetAimAngle(false) < 0.75 then
				aimDistortTarget:GetController():SetState(Controller.WEAPON_FIRE, true);
			end
		else
			self.aimDistortTargetID = nil;
			SwarmDestroy(self.aimDistortSwarm);
			self.aimDistortSwarm = nil;
		end
	end

	local damageThreat = self.damageThreatID and MovableMan:FindObjectByUniqueID(self.damageThreatID);

	if damageThreat and MovableMan:IsActor(damageThreat) and not self.telekineticCoolDownTimer:IsPastSimMS(self.telekeneticCoolDown) then
		damageThreat = ToActor(damageThreat);
		damageThreat:GetController():SetState(Controller.BODY_CROUCH, true);
		damageThreat:GetController():SetState(Controller.AIM_DOWN, true);
	else
		self.damageThreatID = nil;
	end

	self.energy = math.min(self.maxEnergy, self.energy + self.telekinesisLevel * 1/60);

	if self.telekinesisLevel > 0 then
		local glownum = math.min(10, math.ceil(self.telekinesisLevel * 2 * (self.energy / 100)));

		if glownum > 0 then
			local pix = CreateMOPixel("Purple Glow " .. glownum, "VoidWanderers.rte");
			pix.Pos = self.focalPart.Pos + self.Vel / 3;
			MovableMan:AddParticle(pix);
		end
	end

	if self.shieldEnabled and self.shieldLevel > 0 then
		local maximumPressure = (self.shieldRadius + self.shieldLevel * self.shieldRadiusPerPower) * self.shieldPressureAmp;

		if self:IsStatus(Actor.UNSTABLE) then
			self.shieldPressure = maximumPressure;
		end

		local radius = math.max(0, (maximumPressure - self.shieldPressure) / self.shieldPressureAmp);
		local massindex = 1 + ((5 - self.shieldLevel) * 0.20);

		if radius > self.shieldIneffectiveRadius then
			for i = 1, math.max(1, 2 * math.pi * radius / 100) do
				local angle = math.random() * math.pi * 2;
				local pos = self.focalPart.Pos + Vector(math.cos(angle) * radius, math.sin(angle) * radius);
				if SceneMan:GetTerrMatter(pos.X, pos.Y) == 0 then
					local pix = CreateMOPixel("Purple Glow 1", "VoidWanderers.rte");
					pix.Pos = pos;
					MovableMan:AddParticle(pix);
				end
			end

			local pressureTotal = 0;
			for projectile in MovableMan:GetMOsInRadius(self.focalPart.Pos, radius, self.Team, false) do
				if projectile.HitsMOs and projectile.Vel:MagnitudeIsGreaterThan(self.shieldMinVelocity) then
					local incidentOffset = SceneMan:ShortestDistance(self.focalPart.Pos, projectile.Pos, true);
					local incidentAngle = incidentOffset.AbsRadAngle;
					local tempVel = (projectile.Vel * 1):GetRadRotatedCopy(-incidentAngle); 

					if tempVel.X < 0 then
						if incidentOffset:MagnitudeIsGreaterThan(self.shieldIneffectiveRadius) then
							projectile.Vel = tempVel:FlipX(true):GetRadRotatedCopy(incidentAngle + RangeRand(-0.1, 0.1));
						end
					
						local pressureIncrement = (projectile.Mass * massindex * projectile.Vel.Magnitude * projectile.Sharpness) * math.cos(tempVel.AbsRadAngle);
						pressureTotal = pressureTotal + pressureIncrement;

						local glowIndex = math.min(math.floor(pressureIncrement * 0.1), 15);
						for i = 1, math.sqrt(glowIndex) do
							local glowNumb = math.random(glowIndex);
							local pix = CreateMOPixel("Purple Glow " .. tostring(glowNumb), "VoidWanderers.rte");
							local angle = math.random() * math.pi * 2;
							pix.Pos = projectile.Pos + Vector(math.cos(angle), math.sin(angle)) * math.sqrt(1 - glowNumb / glowIndex) * glowIndex;
							MovableMan:AddParticle(pix);
						end
					end
				end
			end
			if pressureTotal > 0 then
				self.shieldPressure = self.shieldPressure + pressureTotal;
				self.depressureTimer:Reset();
			end
		else
			local angle = math.random() * math.pi * 2;
			local radius = math.random(self.shieldIneffectiveRadius);
			local pos = self.focalPart.Pos + Vector(math.cos(angle) * radius, math.sin(angle) * radius);
			if SceneMan:GetTerrMatter(pos.X, pos.Y) == 0 then
				local pix = CreateMOPixel("Purple Glow 1", "VoidWanderers.rte");
				pix.Pos = pos;
				MovableMan:AddParticle(pix);
			end
		end

		if self.depressureTimer:IsPastSimMS(self.shieldDepressureDelay) then
			self.shieldPressure = math.max(0, math.min(maximumPressure, self.shieldPressure - 3 * self.shieldLevel));
		end
	end

	if self.scannerLevel > 0 and self.scannerEnabled then
		for actor in MovableMan.Actors do
			if actor.ClassName ~= "ADoor" and actor.ClassName ~= "Actor" and actor.ID ~= self.ID then
				local shortestDistance = SceneMan:ShortestDistance(self.focalPart.Pos, actor.Pos, true);
				local a, d = shortestDistance.AbsRadAngle, shortestDistance.Magnitude;

				if d < self.scannerRange then
					local relpos = Vector(math.cos(-a) * (20 + (d * 0.1)), math.sin(-a) * (20 + (d * 0.1)));
					local effect = "Blue Glow";

					if actor.Team ~= self.Team then
						local pos = self.focalPart.Pos + Vector(math.cos(-a) * 20, math.sin(-a) * 20);
						local actorpos = pos;
						effect = "Yellow Glow";
						local offsets = { Vector(0, -15), Vector(0, -7), Vector(0, 0), Vector(0, 7), Vector(0, 15) };

						for i = 1, #offsets do
							local vectortoactor = actor.Pos + offsets[i] - actorpos;
							local outv = Vector(0, 0);

							if not SceneMan:CastStrengthRay(actorpos, vectortoactor, 1, outv, 6, -1, true) then
								effect = "Red Glow";
								break;
							end
						end
					end
						
					local pix = CreateMOPixel(effect, "VoidWanderers.rte");
					pix.Pos = self.focalPart.Pos + relpos;
					MovableMan:AddParticle(pix);
				end
			end
		end

		local shortestDistance = SceneMan:ShortestDistance(self.focalPart.Pos, self.ViewPoint, true);
		local a, d = shortestDistance.AbsRadAngle, shortestDistance.Magnitude;
		local relpos = Vector(math.cos(-a) * (20 + (d * 0.1)), math.sin(-a) * (20 + (d * 0.1)));
		local effect = "Green Glow";
			
		local pix = CreateMOPixel(effect, "VoidWanderers.rte");
		pix.Pos = self.focalPart.Pos + relpos;
		MovableMan:AddParticle(pix);
	end

	if self:StringValueExists("VW_SelectedPower") then
		local power = self.powers[self:GetStringValue("VW_SelectedPower")];
		local targets = surveyTargets(self);
		local _, usable = power.describe(self, targets);

		if usable then
			power.use(self, targets);
		end

		self:RemoveStringValue("VW_SelectedPower");
	end

	if not self.PieMenu:IsEnabled() then
		self.synthesisItems = nil;
	end

	if self.moraleLevel > 0 then
		local moraleRange = self.moraleRange;
		local color = self.visual.Colors[self.visual.CurrentColor];
		if #self.moraleTargetIDs > 0 then
			self.visual.Rotation = self.visual.Rotation - self.visual.RPM / (TimerMan.DeltaTimeMS * 0.5);
			local angleSize = 180 / self.visual.ArcCount;
			for i = 0, self.visual.ArcCount - 1 do
				local arcThin = i * 360 / self.visual.ArcCount + self.visual.Rotation;
				local arcThick = arcThin + angleSize * 0.1;
				PrimitiveMan:DrawArcPrimitive(self.focalPart.Pos, arcThick, arcThick + angleSize * 0.8, moraleRange, color, 2);
				PrimitiveMan:DrawArcPrimitive(self.focalPart.Pos, arcThin, arcThin + angleSize, moraleRange, color, 1);
			end
		end
		if self.moraleTimer:IsPastSimTimeLimit() then
			self.visual.CurrentColor = self.visual.CurrentColor % #self.visual.Colors + 1;
			self.moraleTimer:Reset();
			self.Health = math.min(self.Health + self.moraleSelfShare, self.MaxHealth);
			for _, id in pairs(self.moraleTargetIDs) do
				local moraleTarget = MovableMan:FindObjectByUniqueID(id);
				moraleTarget = moraleTarget and MovableMan:IsActor(moraleTarget) and ToActor(moraleTarget);

				if
					moraleTarget
					and (moraleTarget.Health < moraleTarget.MaxHealth or moraleTarget.WoundCount > 0)
					and (moraleTarget.Vel - self.Vel).Largest < 10
				then
					local trace = SceneMan:ShortestDistance(self.Pos, moraleTarget.Pos, true);
					if
						(trace.Magnitude - moraleTarget.Radius) < moraleRange
						and SceneMan:CastObstacleRay(
								self.Pos,
								trace,
								Vector(),
								Vector(),
								self.ID,
								self.IgnoresWhichTeam,
								rte.grassID,
								5
							)
							< 0
					then
						moraleTarget.Health = math.min(moraleTarget.Health + 1, moraleTarget.MaxHealth);
						if self.crossTimer:IsPastSimTimeLimit() then
							local cross = CreateMOSParticle("Particle Heal Effect", "Base.rte");
							if cross then
								cross.Pos = moraleTarget.AboveHUDPos + Vector(0, 4);
								MovableMan:AddParticle(cross);
							end
							moraleTarget:RemoveWounds(1);
						end
					end
				end
			end
			if self.crossTimer:IsPastSimTimeLimit() then
				self.crossTimer:Reset();
			end
			self.moraleTargetIDs = {};
			for actor in MovableMan.Actors do
				if
					actor.Team == self.Team
					and actor.ID ~= self.ID
					and (actor.Health < actor.MaxHealth or actor.WoundCount > 0)
					and (actor.Vel - self.Vel).Largest < 10
				then
					local trace = SceneMan:ShortestDistance(self.Pos, actor.Pos, true);
					if (trace.Magnitude - actor.Radius) < (moraleRange * 0.9) then
						if
							SceneMan:CastObstacleRay(
								self.Pos,
								trace,
								Vector(),
								Vector(),
								self.ID,
								self.IgnoresWhichTeam,
								rte.airID,
								3
							) < 0
						then
							table.insert(self.moraleTargetIDs, actor.UniqueID);
						end
					end
				end
			end
			self.moraleTimer:SetSimTimeLimitMS(
				self.baseMoraleDelay
					+ (self.moraleIncrementPerWound * self.WoundCount)
					+ (self.moraleIncrementPerTarget * #self.moraleTargetIDs)
			);
		end
	end
	
	if self.nanohealPatientID then
		local patient = MovableMan:FindObjectByUniqueID(self.nanohealPatientID);
		patient = patient and MovableMan:IsActor(patient) and ToActor(patient);

		if not patient or patient.Health <= 0 or patient:IsDead() or self.nanohealTimer:IsPastSimMS(self.nanohealDuration) then
			stopNanohealing(self);
		else
			SwarmUpdate(self.nanohealSwarm);
			patient.Health = math.min(patient.Health + patient.MaxHealth * TimerMan.DeltaTimeMS / self.nanohealDuration, patient.MaxHealth);

			if self.nanohealWoundTimer:IsPastSimTimeLimit() then
				self.nanohealWoundTimer:Reset();
				patient:RemoveWounds(math.ceil(patient.WoundCount / 10));
			end
		end
	end

	if self.Team ~= Activity.TEAM_1 then
		if self.nanomedicineLevel > 0 and not self.nanohealPatientID then
			local patient = findPatient(self);

			if patient and patient.Health < 40 and self.quantumStorage >= getNanohealPrice(self, patient) then
				startNanohealing(self, patient);
			end
		end

		if self.shieldLevel > 0 then
			local threatened = self.Health < self.shieldLastHealth;
			self.shieldLastHealth = self.Health;

			if not threatened then
				local watchRadius = (self.shieldRadius + self.shieldLevel * self.shieldRadiusPerPower) * 2;

				for projectile in MovableMan:GetMOsInRadius(self.focalPart.Pos, watchRadius, self.Team, false) do
					if projectile.HitsMOs and projectile.Vel:MagnitudeIsGreaterThan(self.shieldMinVelocity) and projectile.Vel:Dot(SceneMan:ShortestDistance(projectile.Pos, self.focalPart.Pos, true)) > 0 then
						threatened = true;
						break;
					end
				end
			end

			if threatened then
				self.shieldThreatTimer = self.shieldThreatTimer or Timer();
				self.shieldThreatTimer:Reset();
			end

			self.shieldEnabled = self.shieldThreatTimer ~= nil and not self.shieldThreatTimer:IsPastSimMS(self.shieldThreatLinger);
		end
	end

	if self:IsPlayerControlled() then
		local screen = ActivityMan:GetActivity():ScreenOfPlayer(self:GetController().Player);
		local camOff = CameraMan:GetOffset(screen);
		local pos, text;

		pos = camOff + Vector(16, 11);
		text = "\242";
		self.drawing.drawString(text, pos, 135, 11, false, 11, 0, 0, 0, screen);
		pos = camOff + Vector(27, 11);
		text = "Matter: " .. self.quantumStorage .. "/" .. self.quantumCapacity .. " q";
		self.drawing.drawString(text, pos, 135, 11, false, 11, 0, 0, 0, screen);
		pos = camOff + Vector(16, 22);
		text = "\208";
		self.drawing.drawString(text, pos, 135, 11, false, 11, 0, 0, 0, screen);
		pos = camOff + Vector(27, 22);
		text = "Psychic: " .. math.floor(self.energy / self.maxEnergy * 100) .. "%";
		self.drawing.drawString(text, pos, 135, 11, false, 11, 0, 0, 0, screen);
	end
end

function LeaveScene(self)
	if self.aimDistortSwarm then
		SwarmDestroy(self.aimDistortSwarm);
	end

	if self.nanohealSwarm then
		SwarmDestroy(self.nanohealSwarm);
	end

	if self.nanohealPatientID ~= self.UniqueID then
		self.nanohealPatientID = nil;
		self.nanohealSwarm = nil;
	end

	self.aimDistortSwarm = nil;
	self.aimDistortTargetID = nil;
	self.damageThreatID = nil;
	self.moraleTargetIDs = {};
end

function SwarmCreate(self, target)
	local swarm = {};

	swarm.InitialWasps = 25;
	swarm.WaspFlickerProbability = 0.2;
	swarm.WaspRoster = {};
	swarm.WaspOffsets = {};
	swarm.CloudPos = self.Pos;
	swarm.CloudRadius = 15;
	swarm.CloudMaxSpeed = 5;
	swarm.CloudTargetID = target.UniqueID;
	swarm.CloudOutterBound = 75;

	for i = 1, swarm.InitialWasps do
		local wasp = CreateMOPixel("Purple Glow 1", "VoidWanderers.rte");

		if wasp then
			wasp:SetEffectStrength(0.25);
			wasp.Vel = Vector(math.random(-10, 10), math.random(-10, 10));
			swarm.WaspOffsets[i] = Vector(math.random(-swarm.CloudRadius, swarm.CloudRadius), math.random(-swarm.CloudRadius, swarm.CloudRadius));
			wasp.Pos = swarm.CloudPos + swarm.WaspOffsets[i];
			swarm.WaspRoster[i] = wasp.UniqueID;
			MovableMan:AddParticle(wasp);
		end
	end

	return swarm;
end

function SwarmUpdate(self)
	local cloudTarget = MovableMan:FindObjectByUniqueID(self.CloudTargetID);

	if cloudTarget and MovableMan:IsActor(cloudTarget) then
		for i = 1, #self.WaspRoster do
			local wasp = MovableMan:FindObjectByUniqueID(self.WaspRoster[i]);

			if wasp then
				wasp.ToDelete = false;
				wasp.ToSettle = false;
				wasp:NotResting();
				wasp.Age = 0;

				local target = cloudTarget.Pos + self.WaspOffsets[i];
				local baseVector = SceneMan:ShortestDistance(wasp.Pos, target, true);
				local dist = baseVector.Magnitude;

				if dist > 0 then
					wasp.Vel = wasp.Vel + baseVector / baseVector.Largest * math.random() * dist / 5;
				end

				local speedMod = math.max(1, dist / 5);

				wasp.Vel.Y = wasp.Vel.Y - SceneMan.Scene.GlobalAcc.Y * TimerMan.DeltaTimeSecs;

				if wasp.Vel.Largest > self.CloudMaxSpeed * speedMod then
					wasp.Vel = (wasp.Vel / wasp.Vel.Largest) * self.CloudMaxSpeed * speedMod;
				end

				local distVec = SceneMan:ShortestDistance(target, wasp.Pos, true);

				if math.abs(distVec.Largest) > self.CloudOutterBound then
					wasp.Pos = distVec:SetMagnitude(self.CloudOutterBound) + target;
				end

				if math.random() <= self.WaspFlickerProbability then
					local flicker = CreateMOPixel("Purple Glow 5", "VoidWanderers.rte");
					flicker:SetEffectStrength(0.5);
					flicker.Pos = wasp.Pos;
					MovableMan:AddParticle(flicker);
				end
			else
				local wasp = CreateMOPixel("Purple Glow 1", "VoidWanderers.rte");
				wasp:SetEffectStrength(0.25);
				wasp.Pos = cloudTarget.Pos + self.WaspOffsets[i];
				wasp.Vel = Vector(math.random(-10, 10), math.random(-10, 10));
				self.WaspRoster[i] = wasp.UniqueID;
				MovableMan:AddParticle(wasp);
			end
		end
	else
		SwarmDestroy(self);
	end
end

function SwarmDestroy(self)
	if self.WaspRoster ~= nil then
		for i = 1, #self.WaspRoster do
			local wasp = MovableMan:FindObjectByUniqueID(self.WaspRoster[i]);

			if wasp then
				wasp.ToDelete = true;
			end
		end
	end
end