local vessel = {};

--What an upgrade can raise, by the name the presets' Start and Max of it end with and the constant that prices one of it.
vessel.stats = {
	{ key = "clonesCapacity", preset = "ClonesCapacity", price = "ClonePrice" },
	{ key = "storageCapacity", preset = "StorageCapacity", price = "StoragePrice" },
	{ key = "lifeSupport", preset = "LifeSupport", price = "LifeSupportPrice" },
	{ key = "communication", preset = "Communication", price = "CommunicationPrice" },
	{ key = "speed", preset = "Speed", price = "EnginePrice" },
	{ key = "turrets", preset = "Turrets", price = "TurretPrice" },
	{ key = "turretStorage", preset = "TurretStorage", price = "TurretStoragePrice" },
	{ key = "bombBays", preset = "BombBays", price = "BombBayPrice" },
	{ key = "bombStorage", preset = "BombStorage", price = "BombStoragePrice" },
};

--The scene of the player's own vessel, wherever it is.
function vessel:sceneName(activity)
	return activity.registry.presets.Vessel[self.presetId].Scene;
end

--Its own set of the scene's points, by which several vessels in one scene are told apart.
function vessel:systemCenters(activity, pointType)
	return activity.sceneAreas.centers(activity.sceneData, activity.sceneAreas.pointAreaName("Systems", self.set, pointType));
end

function vessel:systemCorners(activity, pointType)
	return activity.sceneAreas.corners(activity.sceneData, activity.sceneAreas.pointAreaName("Systems", self.set, pointType));
end

function vessel:create(activity)
	local function find(groupName, pointType)
		return activity.sceneAreas.area(activity.sceneData, activity.sceneAreas.pointAreaName(groupName, self.set, pointType));
	end

	self.base = find("Garrison", "Base");
	self.deck = find("Garrison", "Deck");
	self.beamArea = find("Systems", "Beam Box");

	self.artificialGravity = Vector(0, rte.PxTravelledPerFrame / (1 + SceneMan.Scene.GlobalAcc.Y));
	self:restoreSystems();

	self.engines = {};

	for i, position in ipairs(self:systemCenters(activity, "Engine")) do
		local engine = CreateAEmitter("Vessel Main Thruster");
		engine.Pos = position;
		engine.Throttle = self.throttle;
		engine:EnableEmission(true);
		MovableMan:AddParticle(engine);
		self.engines[i] = MOHandle(engine);
	end
end

function vessel:restoreSystems()
	self.throttle = self.team == Activity.TEAM_1 and 1 or 0;
	self.flightDisabled = false;
	self.lifeSupportEnabled = true;
	self.beamEnabled = true;
	self.itemStorageEnabled = true;
	self.cloneStorageEnabled = true;
end

function vessel:update(activity)
	if self.team == Activity.TEAM_1 then
		self:updatePanels(activity);
		self:updateShops(activity);
	end

	self:updateEngines(activity);
	self:updateLifeSupport(activity);
	self:updateGravity();
end

function vessel:updatePanels(activity)
	local panels = activity.panels;

	for _, system in ipairs{
		{ panel = panels.ship, enabled = true },
		{ panel = panels.storage, enabled = self.itemStorageEnabled },
		{ panel = panels.clones, enabled = self.cloneStorageEnabled },
		{ panel = panels.beam, enabled = self.beamEnabled },
		{ panel = panels.turrets, enabled = not self:turretsManned() },
	} do
		if system.enabled then
			system.panel:Open();
		else
			system.panel:Close();
		end

		system.panel:Update();
	end
end

--The shops are only there while the vessel is docked at one.
function vessel:updateShops(activity)
	local panels = activity.panels;
	local isAtShop = activity.locations.isOfKind(activity, activity.location, "Trade Star") or activity.locations.isOfKind(activity, activity.location, "Black Market");

	if isAtShop and not activity.atShop then
		panels.itemShop:Create();
		panels.cloneShop:Create();
		activity.soundHandler:StartMusic(activity.constants.MusicTypes.COMMERCE);
	elseif activity.atShop and not isAtShop then
		panels.itemShop:Close();
		panels.cloneShop:Close();
		activity.soundHandler:StartMusic(activity.constants.MusicTypes.SHIP_CALM);
	end

	activity.atShop = isAtShop;

	if isAtShop then
		panels.itemShop:Open();
		panels.itemShop:Update();
		panels.cloneShop:Open();
		panels.cloneShop:Update();
	end
end

--Who would go down with a deployment now, the living and dead of the crew on the landing deck, who would stay aboard, and whether
--they can be beamed down to the location.
function vessel:surveyBeam(activity)
	local survey = { units = {}, onboard = {}, living = 0, brains = 0, limit = self.communication, canDeploy = false };
	local location = activity.registry.presets.Location[activity.location];

	for _, set in ipairs{ MovableMan.Actors, MovableMan.Particles } do for object in set do
		if (IsAHuman(object) or IsACrab(object)) and object.Team == Activity.TEAM_1 and not activity.units.isAlly(object) then
			local actor = ToActor(object);

			if not self.beamArea:IsInside(actor.Pos) then
				table.insert(survey.onboard, actor);
			else
				table.insert(survey.units, actor);

				if not actor:IsDead() then
					survey.living = survey.living + 1;

					if activity.units.isPlayerBrain(actor) then
						survey.brains = survey.brains + 1;
					end
				end
			end
		end
	end end

	if not self.beamEnabled then
		survey.status = "THE BEAM IS DOWN";
	elseif survey.brains > 0 and survey.brains < activity.units.countLivingPlayers(activity) then
		survey.status = "ALL BRAINS MUST BE ON THE LANDING DECK";
	elseif not location then
		survey.status = "CAN'T DEPLOY UNITS INTO SPACE";
	elseif not activity.locations.canDeploy(activity, activity.location) then
		survey.status = "CAN'T DEPLOY TO " .. location.FriendlyName:upper();
	elseif survey.brains == 0 and survey.living > survey.limit then
		survey.status = "TOO MANY UNITS";
	elseif survey.living == 0 then
		survey.status = "NO UNITS ON THE LANDING DECK";
	else
		survey.status = "DEPLOY AWAY TEAM ON " .. location.FriendlyName:upper();
		survey.canDeploy = true;
	end

	return survey;
end

function vessel:highlightBeam(activity, survey)
	for _, actor in ipairs(survey.units) do
		activity.drawing.highlightObject(actor);
	end

	local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
	part.Pos = self.beamArea:GetRandomPoint();
	part.Vel = part.Vel * 0.5;
	MovableMan:AddParticle(part);

	activity:AddObjectivePoint("LANDING DECK", self.beamArea:GetCenterPoint(), Activity.TEAM_1, GameActivity.ARROWDOWN);
end

--Stores what items fit, and sends the surveyed units down, leaving the rest aboard.
function vessel:beamDown(activity, survey)
	local storageCapacity = self.storageCapacity;
	local items = {};

	for item in MovableMan.Items do
		if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
			table.insert(items, item);
		end
	end

	for _, item in ipairs(items) do
		if activity.storage.countUsedStorageInArray(activity.storageItems) < storageCapacity then
			activity.storage.putItemToStorageArray(activity.storageItems, item.PresetName, item.ClassName, item.ModuleName);
			activity.storage.storeSceneItem(activity, item);
		else
			break;
		end
	end

	activity.actorsToDeploy = survey.units;
	activity.actorsToLeaveAboard = survey.onboard;

	activity.areBrainsOnMission = survey.brains == activity.units.countLivingPlayers(activity);
	activity.isOnMission = true;

	activity.sceneToLaunch = activity.location;
	activity.modeToLaunch = "Tactics";
end

--Puts a new campaign's crew, clones and items where the vessel keeps them.
function vessel:boardArrivals(activity)
	for _, unit in ipairs(activity.arrivals.crew) do
		local actor = activity.storage.makeClone(activity, unit);

		if actor then
			actor:RemoveNumberValue("VW_PreEquippedItemsPending");
			activity.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
			actor.Pos = unit.Position or activity.spawning.findFreePoint(self.beamArea, activity.constants.UnitClearance);
			activity:putIntoScene(actor);
		end
	end

	for _, clone in ipairs(activity.arrivals.clones) do
		activity.storage.storeClone(activity, activity.storage.makeClone(activity, clone));
	end

	for _, item in ipairs(activity.arrivals.items) do
		for _ = 1, item.Count do
			activity.storage.storeItem(activity, activity.spawning.makeItem(item.Class, item.Preset, item.Module));
		end
	end
end

--Those who stayed aboard are put back where they stood, and those who come back from a scene onto the landing deck.
function vessel:boardCrew(activity)
	local function isUnit(object)
		return (object.ClassName == "AHuman" or object.ClassName == "ACrab") and not object:NumberValueExists("VW_Absent");
	end

	local unit = activity:takeFromOffScene(isUnit);

	while unit do
		if unit:NumberValueExists("VW_AboardX") then
			unit.Pos = Vector(unit:GetNumberValue("VW_AboardX"), unit:GetNumberValue("VW_AboardY"));
			unit:RemoveNumberValue("VW_AboardX");
			unit:RemoveNumberValue("VW_AboardY");
		else
			unit.Pos = activity.spawning.findFreePoint(self.beamArea, activity.constants.UnitClearance);
		end

		activity:putIntoScene(unit);
		unit = activity:takeFromOffScene(isUnit);
	end

	for _, actor in ipairs(activity.deployedActors or {}) do
		actor.Pos = activity.spawning.findFreePoint(self.beamArea, activity.constants.UnitClearance);
		activity:putIntoScene(actor);
	end

	activity.deployedActors = nil;
end

--What becoming another vessel would cost, and the stats it would then have: upgrades are carried over at a fee as far as the other
--has room for them, and the rest are sold with the vessel.
function vessel:quoteTrade(activity, presetId)
	local constants = activity.constants;
	local old = activity.registry.presets.Vessel[self.presetId];
	local new = activity.registry.presets.Vessel[presetId];
	local quote = { stats = {}, price = new.Price - old.Price * constants.ShipSellCoeff };

	for _, stat in ipairs(self.stats) do
		local start = new["Start" .. stat.preset];
		local bought = math.max(0, self[stat.key] - old["Start" .. stat.preset]);
		local kept = math.max(0, math.min(bought, new["Max" .. stat.preset] - start));

		quote.stats[stat.key] = math.min(start + bought, new["Max" .. stat.preset]);
		quote.price = quote.price + (kept * constants.ShipDevInstallCoeff - (bought - kept) * constants.ShipSellCoeff) * constants[stat.price];
	end

	return quote;
end

--Its turrets are left without a place, as theirs were in the other scene.
function vessel:refit(presetId, stats)
	self.presetId = presetId;

	for key, value in pairs(stats) do
		self[key] = value;
	end

	for _, mount in pairs(self.mounts) do
		mount.position = nil;
	end
end

function vessel:turretMount(mount)
	self.mounts[mount] = self.mounts[mount] or {};

	return self.mounts[mount];
end

--A mount without a place is given any.
function vessel:turretMountPosition(activity, mount)
	local turretMount = self:turretMount(mount);
	turretMount.position = turretMount.position or activity.spawning.findFreePoint(self.base, activity.constants.UnitClearance).Floored;

	return turretMount.position;
end

function vessel:moveTurretMount(mount, pos)
	self:turretMount(mount).position = pos.Floored;
end

--Puts the stored turret on the mount, or with none takes the mounted one back into storage if there is room for it.
function vessel:mountTurret(activity, mount, turret)
	local turretMount = self:turretMount(mount);
	local mounted = turretMount.turret;

	if turret and turret.Count == 0 then
		return;
	elseif not turret and (not mounted or activity.storage.sumCountsInArray(self.storedTurrets) >= self.turretStorage) then
		return;
	end

	if turret then
		turret.Count = turret.Count - 1;
	end

	if mounted then
		activity.storage.putTurretToStorageArray(self.storedTurrets, mounted.Preset, mounted.Class, mounted.Module);
	end

	turretMount.turret = turret and { Preset = turret.Preset, Class = turret.Class, Module = turret.Module };
end

function vessel:turretsManned()
	for mount = 1, self.turrets do
		if self:turretMount(mount).handle then
			return true;
		end
	end

	return false;
end

--Mans the mounted turrets for a fight aboard, each facing the longer way it can see.
function vessel:deployTurrets(activity)
	for mount = 1, self.turrets do
		local turretMount = self:turretMount(mount);
		local turret = turretMount.turret;

		if turret and not turretMount.handle then
			local actor = activity.spawning.makeActor(activity, turret.Class, turret.Preset, turret.Module);

			if actor then
				actor.Team = Activity.TEAM_1;
				actor.Pos = self:turretMountPosition(activity, mount);
				actor.AIMode = Actor.AIMODE_SENTRY;
				activity.units.setAlly(actor, true);

				local leftSpace = SceneMan:CastObstacleRay(actor.Pos, Vector(-100, 0), Vector(), Vector(), actor.ID, actor.Team, rte.doorID, 5);
				local rightSpace = SceneMan:CastObstacleRay(actor.Pos, Vector(100, 0), Vector(), Vector(), actor.ID, actor.Team, rte.doorID, 5);

				if leftSpace < 0 and rightSpace < 0 then
					actor.HFlipped = math.random() < 0.5;
				elseif leftSpace < 0 or rightSpace < 0 then
					actor.HFlipped = leftSpace < 0;
				else
					actor.HFlipped = leftSpace > rightSpace;
				end

				turretMount.handle = MOHandle(actor);
				MovableMan:AddActor(actor);
			else
				print("Can't create turret " .. turret.Preset .. " of class " .. tostring(turret.Class) .. " from module " .. tostring(turret.Module));
			end
		end
	end
end

--Takes the manned turrets back onto their mounts; those destroyed are lost.
function vessel:stowTurrets()
	for mount = 1, self.turrets do
		local turretMount = self:turretMount(mount);

		if turretMount.handle then
			local actor = turretMount.handle:actor();

			if actor then
				actor.ToDelete = true;
			else
				turretMount.turret = nil;
			end

			turretMount.handle = nil;
		end
	end
end

function vessel:isUnderWay(activity)
	return self.team == Activity.TEAM_1 and activity.destination ~= nil and not self.flightDisabled;
end

--Returns whether the vessel is at its destination, which is then its location.
function vessel:arrive(activity)
	local destination = activity.locations.positionOf(activity, activity.destination);
	local hasArrived = SceneMan:ShortestDistance(self.position, destination, true).Magnitude <= 0.5;

	if hasArrived then
		activity.location = activity.destination;
		activity.destination = nil;
		self.position = Vector(destination.X, destination.Y);
	end

	return hasArrived;
end

function vessel:advance(activity)
	local destination = activity.locations.positionOf(activity, activity.destination);
	local distance = SceneMan:ShortestDistance(self.position, destination, true).Magnitude;

	self.position = self.position + (destination - self.position) / distance * (self.speed / activity.constants.KmPerPixel);
end

--How fast the vessel is going, which is nothing unless the player's ship is on its way somewhere.
function vessel:currentSpeed(activity)
	return self:isUnderWay(activity) and self.speed or 0;
end

function vessel:updateEngines(activity)
	local speed = self:currentSpeed(activity);

	for i, handle in ipairs(self.engines) do
		local engine = handle();

		if engine then
			engine:EnableEmission(speed > 0);
			engine.Throttle = self.throttle;
		end
	end

	local acceleration = 0.1;
	local targetVel = -math.ceil(speed / 5) + 0.2;
	for background in SceneMan.Scene.BackgroundLayers do
		local scroll = background.AutoScrollStepX * (self.team == Activity.TEAM_1 and 1 or 0);
		background.AutoScrollStepX = scroll + math.min(acceleration, math.max(-acceleration, targetVel - scroll));
	end
end

function vessel:updateLifeSupport(activity)
	local isPlayers = self.team == Activity.TEAM_1;
	local overCrowd = isPlayers and activity.units.countActors(Activity.TEAM_1) - self.lifeSupport or 0;

	if overCrowd > 0 then
		local text = "LIFE SUPPORT OVERLOADED\nSTORE OR DUMP " .. overCrowd .. (overCrowd == 1 and " BODY" or " BODIES");

		activity.drawing.showScreenText(text);

		activity.soundHandler:MakeAlertSound(0.25);
	end

	for actor in MovableMan.Actors do
		local sentient = actor.ClassName == "AHuman" or actor.ClassName == "ACrab";

		if sentient then
			local ourTeam = actor.Team == self.team;
			local spaceWalking = not self.base:IsInside(actor.Pos) and not (self.deck and self.deck:IsInside(actor.Pos));

			if overCrowd > 0 or spaceWalking then
				actor.Health = actor.Health - 1 / math.sqrt(1 + math.abs(actor.Mass + actor.Material.StructuralIntegrity));
			else
				if actor.Health > 0 and actor.Health < actor.MaxHealth and ourTeam and isPlayers and self.lifeSupportEnabled then
					actor.Health = math.min(actor.Health + 0.1, actor.MaxHealth);
				end
			end
		end
	end
end

--Away from any brain, the units past what the vessel can keep in touch with do now and then the opposite of what they are told.
function vessel:updateConnection(activity)
	local isBreakingUp = activity.sceneTimer.ElapsedSimTimeS % 4 < 1;
	local count = 0;

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.Team == Activity.TEAM_1 and activity.units.isCommonUnit(actor) and not activity.units.isAlly(actor) then
			count = count + 1;

			if isBreakingUp and count > self.communication and actor:GetNumberValue("VW_Prestige") == 0 then
				local controller = actor:GetController();

				if controller:IsState(Controller.BODY_JUMP) then
					controller:SetState(Controller.BODY_JUMP, false);
					controller:SetState(Controller.BODY_JUMPSTART, false);
					controller:SetState(Controller.BODY_CROUCH, true);
				elseif controller:IsState(Controller.BODY_CROUCH) then
					controller:SetState(Controller.BODY_JUMP, true);
					controller:SetState(Controller.BODY_CROUCH, false);
				end

				if controller:IsState(Controller.MOVE_LEFT) then
					controller:SetState(Controller.MOVE_LEFT, false);
					controller:SetState(Controller.MOVE_RIGHT, true);
				elseif controller:IsState(Controller.MOVE_RIGHT) then
					controller:SetState(Controller.MOVE_RIGHT, false);
					controller:SetState(Controller.MOVE_LEFT, true);
				end

				if controller:IsState(Controller.WEAPON_PICKUP) then
					controller:SetState(Controller.WEAPON_PICKUP, false);
					controller:SetState(Controller.WEAPON_DROP, true);
				elseif controller:IsState(Controller.WEAPON_DROP) then
					controller:SetState(Controller.WEAPON_DROP, false);
					controller:SetState(Controller.WEAPON_PICKUP, true);
				end

				activity:AddObjectivePoint("CONNECTION LOST", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWUP);
			end
		end
	end end
end

function vessel:updateGravity()
	local coll = { MovableMan.Actors, MovableMan.Items };

	for i = 1, #coll do
		for mo in coll[i] do
			if mo.PinStrength == 0 then
				local inShip = self.base:IsInside(mo.Pos);
				local onDeck = self.deck and self.deck:IsInside(mo.Pos);
				local artGrav = self.artificialGravity * mo.GlobalAccScalar;

				if artGrav then
					if inShip then
						mo.Vel = mo.Vel + artGrav;
					elseif onDeck then
						mo.Vel = mo.Vel + artGrav / 2;
					end
				end
			end
		end
	end
end

return vessel;
