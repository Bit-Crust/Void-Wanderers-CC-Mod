local function surveyTargets(self)
	local targets = { foes = {} };
	local allyDistance = self.healRange;
	local foeRange = self.distPerPower * self.telekinesisLevel;
	local foeDistance = foeRange;
	local armedFoeDistance = foeRange;
	local itemDistance = foeRange;

	for actor in MovableMan.Actors do
		if (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") and not self.units.isBrain(actor) then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

			if actor.Team == self.Team then
				if distance <= allyDistance then
					targets.ally = actor;
					allyDistance = distance;
				end
			elseif distance <= foeRange then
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

local function startHealing(self, target, price)
	if self.healTargetID == nil and self.quantumStorage >= price then
		self.healTargetID = target.UniqueID;
		self.healSkillTimer:Reset();
		self.healingSwarm = SwarmCreate(self, target);
		setQuantumStorage(self, self.quantumStorage - price);
	end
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
		setQuantumStorage(self, self.quantumStorage - entry.price);
	end
end

local function getNanolyzedMatter(self)
	return math.floor(self.EquippedItem.Mass * self.quantumEfficacy);
end

local function makeTelekineticPower(name, level, cost, targetType, use)
	return {
		describe = function(self, targets)
			if self.telekinesisLevel < level then
				return name .. " (level " .. level .. ")", false;
			end

			local target = targets[targetType];
			local ready = self.energy >= cost and self.telekineticCoolDownTimer:IsPastSimMS(self.telekeneticCoolDown);

			return name .. (target and " " .. target.PresetName or "") .. ", " .. cost .. "%", target ~= nil and ready;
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

			return item.preset .. ", " .. item.price .. " q", self.quantumStorage >= item.price;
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
					return "Shield (level 1)", false;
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
					return "Scanner (level 1)", false;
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
		["Push"] = makeTelekineticPower("Push", 2, 25, "foe", function(self, targets)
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

		["Heal Unit"] = {
			describe = function(self, targets)
				if self.healLevel < 1 then
					return "Heal unit (level 1)", false;
				end

				local ready = targets.ally ~= nil and self.healTargetID == nil and self.quantumStorage >= self.healPrice;

				return "Heal " .. (targets.ally and targets.ally.PresetName or "unit") .. ", " .. self.healPrice .. " q", ready;
			end,
			use = function(self, targets)
				startHealing(self, targets.ally, self.healPrice);
			end
		},
		["Heal Self"] = {
			describe = function(self)
				if self.selfHealLevel < 1 then
					return "Heal self (level 1)", false;
				end

				return "Heal self, " .. self.selfHealPrice .. " q", self.healTargetID == nil and self.quantumStorage >= self.selfHealPrice;
			end,
			use = function(self)
				startHealing(self, self, self.selfHealPrice);
			end
		},
		["Repair"] = {
			describe = function(self)
				if self.repairLevel < 1 then
					return "Repair item (level 1)", false;
				end

				local item = self.EquippedItem;

				local damaged = item ~= nil and item:GetWoundCount() > 0;

				return "Repair " .. (item and item.PresetName or "item") .. ", " .. self.repairPrice .. " q", damaged and self.quantumStorage >= self.repairPrice;
			end,
			use = function(self)
				self.EquippedItem:RemoveWounds(self.EquippedItem:GetWoundCount());
				setQuantumStorage(self, self.quantumStorage - self.repairPrice);
			end
		},

		["Synthesize Last"] = {
			describe = function(self)
				local item = getLastSynthesis(self);

				if not item then
					return "Nothing made yet", false;
				end

				return "Make " .. item.preset .. ", " .. item.price .. " q", self.quantumStorage >= item.price;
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

local function applySkills(self)
	local reference = _G["To" .. self.ClassName](PresetMan:GetPreset(self.ClassName, self.PresetName, self.ModuleName));

	self.level = self:GetNumberValue("VW_BrainLevel");
	self.toughnessLevel = self:GetNumberValue("VW_ToughSkill");
	self.shieldLevel = self:GetNumberValue("VW_ShieldSkill");
	self.telekinesisLevel = self:GetNumberValue("VW_TelekinesisSkill");
	self.scannerLevel = self:GetNumberValue("VW_ScannerSkill");
	self.healLevel = self:GetNumberValue("VW_HealSkill");
	self.selfHealLevel = self:GetNumberValue("VW_SelfHealSkill");
	self.repairLevel = self:GetNumberValue("VW_RepairSkill");
	self.splitterLevel = self:GetNumberValue("VW_SplitterSkill");
	self.quantumStorageLevel = self:GetNumberValue("VW_QuantumSkill");

	local healthProportion = self.Health / self.MaxHealth;
	self.MaxHealth = reference.MaxHealth * (100 + self.level) / 100;
	self.Health = self.MaxHealth * healthProportion;
	self.regenInterval = 2 - self.level * 0.01;

	self.energy = 100;
	self.maxEnergy = 100;

	self.quantumCapacity = (1 + self.quantumStorageLevel) * self.constants.QuantumCapacityPerLevel;
	self.quantumEfficacy = (1 + self.splitterLevel) * self.constants.QuantumSplitterEffectiveness;
	self.quantumStorage = math.max(0, self:GetNumberValue("VW_QuantumStorage"));

	self.repairPrice = 10 - self.repairLevel;
	self.healPrice = 20 - 2 * self.healLevel;
	self.selfHealPrice = 30 - 2 * self.selfHealLevel;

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
	
	local healSkillFactor = 1 - self.healLevel / 5;
	self.baseHealDelay = 40 + 200 * healSkillFactor;
	self.healIncrementPerTarget = 30 + 150 * healSkillFactor;
	self.healIncrementPerWound = 10 + 50 * healSkillFactor;
	self.healTimer = Timer();
	self.healTimer:SetSimTimeLimitMS(self.baseHealDelay);

	self.crossTimer = Timer();
	self.crossTimer:SetSimTimeLimitMS(800);

	self.visual = {};
	self.visual.Colors = { 135, 133, 149, 148, 145, 148, 149, 133 };
	self.visual.CurrentColor = 0;
	self.visual.Rotation = 0;
	self.visual.RPM = 60;
	self.visual.ArcCount = 3;

	self.maxHealRange = 50 + self.healLevel * 5;
	self.healTargetIDs = {};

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

	self.PieMenu:AddPieSlice(CreatePieSlice("PDA Menu", "VoidWanderers.rte"), nil);
	self.powers = makePowers();
	self.synthesisPage = 1;
	self.synthesisItemsPerPage = 3;

	self.distPerPower = 100;
	self.telekeneticCoolDown = 3000;
	self.healRange = 100;

	self.holdTimer = Timer();
	self.holdTimer:Reset();
	self.energyTickTimer = Timer();
	self.energyTickTimer:Reset();
	self.telekineticCoolDownTimer = Timer();
	self.telekineticCoolDownTimer:Reset();
	self.regenTimer = Timer();
	self.regenTimer:Reset();
	self.healSkillTimer = Timer();
	self.healSkillTimer:Reset();
	
	self.brainNumber = self:GetNumberValue("VW_BrainOfPlayer") - 1;

	applySkills(self);
end

function WhilePieMenuOpen(self, pieMenu)
	refreshSlices(self, pieMenu:GetFirstPieSliceByPresetName("PDA Menu").SubPieMenu, surveyTargets(self));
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
	self.Health = math.min(self.MaxHealth, self.Health + 1/60 / self.regenInterval);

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

	if self.healLevel > 0 then
		local healRange = self.maxHealRange;
		local color = self.visual.Colors[self.visual.CurrentColor];
		if #self.healTargetIDs > 0 then
			self.visual.Rotation = self.visual.Rotation - self.visual.RPM / (TimerMan.DeltaTimeMS * 0.5);
			local angleSize = 180 / self.visual.ArcCount;
			for i = 0, self.visual.ArcCount - 1 do
				local arcThin = i * 360 / self.visual.ArcCount + self.visual.Rotation;
				local arcThick = arcThin + angleSize * 0.1;
				PrimitiveMan:DrawArcPrimitive(self.focalPart.Pos, arcThick, arcThick + angleSize * 0.8, healRange, color, 2);
				PrimitiveMan:DrawArcPrimitive(self.focalPart.Pos, arcThin, arcThin + angleSize, healRange, color, 1);
			end
		end
		if self.healTimer:IsPastSimTimeLimit() then
			self.visual.CurrentColor = self.visual.CurrentColor % #self.visual.Colors + 1;
			self.healTimer:Reset();
			for _, id in pairs(self.healTargetIDs) do
				local healTarget = MovableMan:FindObjectByUniqueID(id);
				healTarget = healTarget and MovableMan:IsActor(healTarget) and ToActor(healTarget);

				if
					healTarget
					and (healTarget.Health < healTarget.MaxHealth or healTarget.WoundCount > 0)
					and (healTarget.Vel - self.Vel).Largest < 10
				then
					local trace = SceneMan:ShortestDistance(self.Pos, healTarget.Pos, true);
					if
						(trace.Magnitude - healTarget.Radius) < healRange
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
						healTarget.Health = math.min(healTarget.Health + 1, healTarget.MaxHealth);
						if self.crossTimer:IsPastSimTimeLimit() then
							local cross = CreateMOSParticle("Particle Heal Effect", "Base.rte");
							if cross then
								cross.Pos = healTarget.AboveHUDPos + Vector(0, 4);
								MovableMan:AddParticle(cross);
							end
							healTarget:RemoveWounds(1);
						end
					end
				end
			end
			if self.crossTimer:IsPastSimTimeLimit() then
				self.crossTimer:Reset();
			end
			self.healTargetIDs = {};
			for actor in MovableMan.Actors do
				if
					actor.Team == self.Team
					and actor.ID ~= self.ID
					and (actor.Health < actor.MaxHealth or actor.WoundCount > 0)
					and (actor.Vel - self.Vel).Largest < 10
				then
					local trace = SceneMan:ShortestDistance(self.Pos, actor.Pos, true);
					if (trace.Magnitude - actor.Radius) < (healRange * 0.9) then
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
							table.insert(self.healTargetIDs, actor.UniqueID);
						end
					end
				end
			end
			self.healTimer:SetSimTimeLimitMS(
				self.baseHealDelay
					+ (self.healIncrementPerWound * self.WoundCount)
					+ (self.healIncrementPerTarget * #self.healTargetIDs)
			);
		end
	end
	
	if self.healTargetID ~= nil then
		SwarmUpdate(self.healingSwarm);

		if self.healSkillTimer:IsPastSimMS(6000) then
			local target = MovableMan:FindObjectByUniqueID(self.healTargetID);

			if target and MovableMan:IsActor(target) then
				target = ToActor(target);
				local limbs = {};

				if IsAHuman(target) then
					target = ToAHuman(target);
					limbs = {"Head", "FGArm", "BGArm", "FGLeg", "BGLeg"};
				elseif IsACrab(target) then
					target = ToACrab(target);
					limbs = {"Turret", "LeftFGLeg", "LeftBGLeg", "RightFGLeg", "RightBGLeg"};
				end

				local preset = PresetMan:GetPreset(target.ClassName, target.PresetName, target.ModuleName);
				local reference = preset and _G["To" .. target.ClassName](preset);
				local armRestored = false;

				for _, limb in ipairs(limbs) do
					if not target[limb] and reference and reference[limb] then
						target[limb] = reference[limb]:Clone();
						armRestored = armRestored or limb == "FGArm" or limb == "BGArm";
					end
				end

				target:RemoveWounds(target.WoundCount);
				target.Health = target.MaxHealth;

				if armRestored then
					target:GetController():SetState(Controller.WEAPON_CHANGE_PREV, true);
				end
			end

			self.healTargetID = nil;
			SwarmDestroy(self.healingSwarm);
			self.healingSwarm = nil;
		end
	end
		
	if self.Team ~= Activity.TEAM_1 then
		local healThreshold = 40;
		
		if self.selfHealLevel > 0 and self.Health < healThreshold then
			startHealing(self, self, self.selfHealPrice);
		end

		if self.healLevel > 0 then
			local neediestTarget = nil;
			local dist = self.healRange;

			for actor in MovableMan.Actors do
				if actor.Team == self.Team and actor.ID ~= self.ID and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
					local d = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

					if d <= dist and actor.Health < healThreshold then
						neediestTarget = actor;
						dist = d;
						healThreshold = actor.Health;
					end
				end
			end

			if neediestTarget ~= nil then
				startHealing(self, neediestTarget, self.healPrice);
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
		local screen = ActivityMan:GetActivity():ScreenOfPlayer(self.brainNumber);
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

	if self.healingSwarm then
		SwarmDestroy(self.healingSwarm);
	end

	if self.healTargetID ~= self.UniqueID then
		self.healTargetID = nil;
		self.healingSwarm = nil;
	end

	self.aimDistortSwarm = nil;
	self.aimDistortTargetID = nil;
	self.damageThreatID = nil;
	self.healTargetIDs = {};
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