local mission = {};

-----------------------------------------------------------------------
-----------------------------------------------------------------------

-----------------------------------------------------------------------
function mission:create(activity)
	print("ABANDONED VESSEL ZOMBIES CREATE");

	self.advanceMissions = false;

	-- Spawn random wandering enemies
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Deploy");
	local difficulty = self.difficulty;

	local enm = activity.missionPoints.getPointsArray(activity.Pts, "Deploy", set, "AmbientEnemy");
	local enmpos = activity.selection.randomSampleOfList(enm, math.ceil(#enm / (8 - difficulty)));

	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Deploy", set, "EnemyLZ");

	-- Select faction
	self.selectedFaction = activity.factions.getPlayerFaction(activity, math.random(tonumber(activity.GS["ActiveCPUs"])));
	local faction = self.selectedFaction;

	difficulty = self.difficulty;

	for actor in MovableMan.Actors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.NOTEAM;

			if math.random() < 0.50 then
				for attachable in actor.Attachables do
					actor:RemoveAttachable(attachable, false, false);
				end
				
				actor.BodyHitSound = nil;
				actor.AlarmSound = nil;
				actor.PainSound = nil;
				actor.DeathSound = nil;
				actor.GibSound = nil;
				actor:GibThis();
			end
		end
	end

	self.zombieRespawnInterval = 9 - difficulty;
	self.zombieRespawnTime = tonumber(activity.GS["Time"]);
	self.zombieCount = math.random(15, 20) + difficulty;
	self.artifactSpawned = false;

	local rifles, snipers, pistols, grenades;
	if PresetMan:GetModuleID("4Z.rte") ~= -1 then
		if difficulty < activity.constants.MaxDifficulty * 0.5 then
			self.zombiePresetNames = { "4Zombie", "4Zombie", "4Zombie", "4Zombie Spitter", "4Zombie Bloater" };
		else
			self.zombiePresetNames = { "4Zombie", "4Zombie Spitter", "4Zombie Bloater", "4Zombie Mantis" };
		end
	else
		self.zombiePresetNames = { "Culled Clone", "Thin Culled Clone", "Fat Culled Clone" };
		-- Build random weapon lists
		
		local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, difficulty);
		rifles = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.RIFLE, techLevel);
		snipers = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.SNIPER, techLevel);
		pistols = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.PISTOL, techLevel);
		grenades = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.GRENADE, techLevel);
	end

	local weaponPresets = {};

	if rifles ~= nil and #rifles > 0 then
		weaponPresets[#weaponPresets + 1] = rifles;
	end

	if snipers ~= nil and #snipers > 0 then
		weaponPresets[#weaponPresets + 1] = snipers;
	end

	if pistols ~= nil and #pistols > 0 then
		weaponPresets[#weaponPresets + 1] = pistols;
	end

	if grenades ~= nil and #grenades > 0 then
		weaponPresets[#weaponPresets + 1] = grenades;
	end

	self.weaponPresetNames = weaponPresets;

	-- Spawn some random zombies
	for i = 1, #enmpos do
		local zombie = CreateAHuman(self.zombiePresetNames[math.random(#self.zombiePresetNames)]);
		if zombie then
			zombie.Pos = enmpos[i];
			zombie.Team = Activity.NOTEAM;
			zombie.HUDVisible = false;
			zombie.AIMode = Actor.AIMODE_GOTO;
			activity.experienceHandler:SetRank(zombie, math.random(math.min(difficulty, #activity.units.ranks)));
			local target = activity.vesselData["ship"]:GetRandomPoint();
			zombie:AddAISceneWaypoint(target);

			if #self.weaponPresetNames ~= 0 then
				local r1 = math.random(#self.weaponPresetNames);
				local r2 = math.random(#self.weaponPresetNames[r1]);
				local i = self.weaponPresetNames[r1][r2]["Item"];
				local f = self.weaponPresetNames[r1][r2]["Faction"];
				local w = activity.spawning.makeItem(activity.registry.ItmClasses[f][i], activity.registry.ItmPresets[f][i], activity.registry.ItmModules[f][i]);

				if w ~= nil then
					zombie:AddInventoryItem(w);
				end
			end

			if not self.artifactSpawned and math.random() < difficulty / 200 then
				zombie:AddInventoryItem(activity.spawning.createBlackPrint(activity));
				self.artifactSpawned = true;
				self.essentialZombie = MOHandle(zombie);
			end

			MovableMan:AddActor(zombie);
			activity.units.huntForActors(zombie, Activity.TEAM_1);
		end
	end

	activity.missionHandler:InitExplorationPoints();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();
	local zombiesLeft = self.zombieCount;

	if zombiesLeft > 0 and tonumber(activity.GS["Time"]) >= self.zombieRespawnTime then
		self.zombieRespawnTime = tonumber(activity.GS["Time"]) + self.zombieRespawnInterval + math.random(-2, 2);
		local spawnZones = self.landingZones;

		if #spawnZones > 0 then
			local zombiePresets = self.zombiePresetNames;
			local zombie = CreateAHuman(zombiePresets[math.random(#zombiePresets)]);

			if zombie then
				zombie.Pos = spawnZones[math.random(#spawnZones)];
				zombie.Team = Activity.NOTEAM;
				zombie.HUDVisible = false;
				zombie.AIMode = Actor.AIMODE_GOTO;
				activity.experienceHandler:SetRank(zombie, math.random(math.min(self.difficulty, #activity.units.ranks)));
				local target = activity.vesselData["ship"]:GetRandomPoint();
				zombie:AddAISceneWaypoint(target);

				local weaponPresets = self.weaponPresetNames;

				if #weaponPresets > 0 then
					local weaponCategory = weaponPresets[math.random(#weaponPresets)];

					if #weaponCategory > 0 then
						local weaponIndex = math.random(#weaponCategory);
						local index = weaponCategory[weaponIndex]["Item"];
						local faction = weaponCategory[weaponIndex]["Faction"];
						local weapon = activity.spawning.makeItem(activity.registry.ItmClasses[faction][index], activity.registry.ItmPresets[faction][index], activity.registry.ItmModules[faction][index]);

						if weapon then
							zombie:AddInventoryItem(weapon);
						end
					end
				end

				if not self.artifactSpawned and math.random() < self.difficulty / 200 then
					zombie:AddInventoryItem(activity.spawning.createBlackPrint(activity));
					self.artifactSpawned = true;
					self.essentialZombie = MOHandle(zombie);
				end

				MovableMan:AddActor(zombie);
				activity.units.huntForActors(zombie, Activity.TEAM_1);
				self.zombieCount = zombiesLeft - 1;
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.essentialZombie = self.essentialZombie and self.essentialZombie.tag;
	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.essentialZombie = self.essentialZombie and MOHandle(self.essentialZombie);
	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
