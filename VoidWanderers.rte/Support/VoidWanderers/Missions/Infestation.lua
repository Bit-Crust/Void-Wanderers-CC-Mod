local mission = {};

-----------------------------------------------------------------------
--	Location script of abandoned vessels.
--	Points:		Deployment<n>: Ambient Enemy for the first zombies.
--				Systems<n>: Clones Deploy for the rest.
--				Garrison<n>: Base.
--				Vessel<n>: Explore.
--	Events:		Zombies spawn over time, each making for a random spot aboard. One may carry
--				a blackprint.
-----------------------------------------------------------------------
function mission:create(activity)
	print("INFESTATION CREATE");

	self.advanceMissions = false;

	local difficulty = self.difficulty;

	activity.missionHandler:WreckDoors(0.5);

	self.weaponLists = {};

	if PresetMan:GetModuleID("4Z.rte") ~= -1 then
		if difficulty < activity.constants.MaxDifficulty * 0.5 then
			self.zombiePresetNames = { "4Zombie", "4Zombie", "4Zombie", "4Zombie Spitter", "4Zombie Bloater" };
		else
			self.zombiePresetNames = { "4Zombie", "4Zombie Spitter", "4Zombie Bloater", "4Zombie Mantis" };
		end
	else
		self.zombiePresetNames = { "Culled Clone", "Thin Culled Clone", "Fat Culled Clone" };

		local faction = activity.factions.getPlayerFaction(activity, math.random(tonumber(activity.gameState["ActiveCPUs"])));
		local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, difficulty);
		local weaponTypes = activity.constants.WeaponTypes;

		for _, weaponType in ipairs{ weaponTypes.RIFLE, weaponTypes.SNIPER, weaponTypes.PISTOL, weaponTypes.GRENADE } do
			local weapons = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, weaponType, techLevel);

			if weapons then
				table.insert(self.weaponLists, weapons);
			end
		end
	end

	self.blackprintPlaced = false;

	local zombiePosts = activity.missionPoints.getPointsArray(activity.pts, "Deployment", self.pointSets["Deployment"], "Ambient Enemy");
	zombiePosts = activity.selection.randomSampleOfList(zombiePosts, math.ceil(#zombiePosts / (8 - difficulty)));

	for _, post in ipairs(zombiePosts) do
		self:spawnZombie(activity, post);
	end

	self.cloneSpawn = activity.vessel:systemCenters(activity, "Clones Deploy")[1];

	self.zombieInterval = 9 - difficulty;
	self.zombieTimer = Timer();
	self.zombieTimer:SetSimTimeLimitS(0);
	self.zombiesRemaining = math.random(15, 20) + difficulty;

	activity.missionHandler:InitExplorationPoints();
end

function mission:spawnZombie(activity, pos)
	local zombie = CreateAHuman(self.zombiePresetNames[math.random(#self.zombiePresetNames)]);
	zombie.Pos = pos;
	zombie.Team = Activity.NOTEAM;
	zombie.HUDVisible = false;
	zombie.AIMode = Actor.AIMODE_GOTO;
	zombie:AddAISceneWaypoint(activity.vessel.base:GetRandomPoint());
	activity.experienceHandler:SetVeterancy(zombie, math.random(math.min(self.difficulty, #activity.units.veterancyThresholds)));

	if #self.weaponLists > 0 then
		local weapons = self.weaponLists[math.random(#self.weaponLists)];
		local weapon = weapons[math.random(#weapons)];
		local itemEntry = activity.registry.factionOffers[weapon.Faction].Device[weapon.Item];
		local item = activity.spawning.makeItem(itemEntry.class, itemEntry.preset, itemEntry.module);

		if item then
			zombie:AddInventoryItem(item);
		end
	end

	if not self.blackprintPlaced and math.random() < self.difficulty / 200 then
		self.blackprintPlaced = true;
		zombie:AddInventoryItem(activity.spawning.createBlackPrint(activity));
	end

	MovableMan:AddActor(zombie);
end

function mission:update(activity)
	activity.missionHandler:ProcessExplorationPoints();

	if self.cloneSpawn and self.zombiesRemaining > 0 and self.zombieTimer:IsPastSimTimeLimit() then
		self.zombieTimer:SetSimTimeLimitS(self.zombieInterval + math.random(-2, 2));
		self.zombieTimer:Reset();
		self.zombiesRemaining = self.zombiesRemaining - 1;
		self:spawnZombie(activity, self.cloneSpawn);
	end
end

return mission;
