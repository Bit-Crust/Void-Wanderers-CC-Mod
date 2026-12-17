local mission = {};

-----------------------------------------------------------------------
--	Location script of abandoned vessels.
--	Points:		Deployment<n>: Ambient Enemy for the first zombies, Enemy LZ for the rest.
--				Vessel<n>: Interior, Explore.
--	Events:		Zombies spawn over time, hunting the player. One may carry a blackprint.
-----------------------------------------------------------------------
function mission:create(activity)
	print("INFESTATION CREATE");

	self.advanceMissions = false;

	local set = self.pointSets.Deployment;
	local difficulty = self.difficulty;

	local enm = activity.missionPoints.getPointsArray(activity.Pts, "Deployment", set, "Ambient Enemy");
	local enmpos = activity.selection.randomSampleOfList(enm, math.ceil(#enm / (8 - difficulty)));

	self.landingZones = activity.missionPoints.getPointsArray(activity.Pts, "Deployment", set, "Enemy LZ");

	self.selectedFaction = activity.factions.getPlayerFaction(activity, math.random(tonumber(activity.GS["ActiveCPUs"])));
	local faction = self.selectedFaction;

	difficulty = self.difficulty;

	activity.missionHandler:WreckDoors(0.5);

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

	for i = 1, #enmpos do
		local zombie = CreateAHuman(self.zombiePresetNames[math.random(#self.zombiePresetNames)]);
		if zombie then
			zombie.Pos = enmpos[i];
			zombie.Team = Activity.NOTEAM;
			zombie.HUDVisible = false;
			zombie.AIMode = Actor.AIMODE_GOTO;
			activity.experienceHandler:SetVeterancy(zombie, math.random(math.min(difficulty, #activity.units.veterancyThresholds)));
			local target = activity.vessel.interior:GetRandomPoint();
			zombie:AddAISceneWaypoint(target);

			if #self.weaponPresetNames ~= 0 then
				local r1 = math.random(#self.weaponPresetNames);
				local r2 = math.random(#self.weaponPresetNames[r1]);
				local i = self.weaponPresetNames[r1][r2]["Item"];
				local f = self.weaponPresetNames[r1][r2]["Faction"];
				local w = activity.spawning.makeItem(activity.registry.factions[f].items[i].class, activity.registry.factions[f].items[i].preset, activity.registry.factions[f].items[i].module);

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
				activity.experienceHandler:SetVeterancy(zombie, math.random(math.min(self.difficulty, #activity.units.veterancyThresholds)));
				local target = activity.vessel.interior:GetRandomPoint();
				zombie:AddAISceneWaypoint(target);

				local weaponPresets = self.weaponPresetNames;

				if #weaponPresets > 0 then
					local weaponCategory = weaponPresets[math.random(#weaponPresets)];

					if #weaponCategory > 0 then
						local weaponIndex = math.random(#weaponCategory);
						local index = weaponCategory[weaponIndex]["Item"];
						local faction = weaponCategory[weaponIndex]["Faction"];
						local weapon = activity.spawning.makeItem(activity.registry.factions[faction].items[index].class, activity.registry.factions[faction].items[index].preset, activity.registry.factions[faction].items[index].module);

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

function mission:save(activity, saved)
	saved.essentialZombie = self.essentialZombie and self.essentialZombie.tag;
	saved.explorationHologram = self.explorationHologram and self.explorationHologram.tag;
end

function mission:hydrate(activity)
	self.essentialZombie = self.essentialZombie and MOHandle(self.essentialZombie);
	self.explorationHologram = self.explorationHologram and MOHandle(self.explorationHologram);
end

return mission;
