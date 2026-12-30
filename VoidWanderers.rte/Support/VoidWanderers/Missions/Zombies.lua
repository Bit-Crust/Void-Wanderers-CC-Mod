local mission = {};

-----------------------------------------------------------------------
--	Objective:	Destroy 3 or more zombie generators.
--	Points:		Devices<n>: Device for the generators, of which there are never more.
--	Events:		Generators emit while there are fewer than so many unteamed AHumans per live
--				generator, up to 40 in all; every newborn unarmed one gets a contractor weapon.
-----------------------------------------------------------------------
function mission:create(activity)
	print("ZOMBIES CREATE");

	local difficulty = self.difficulty;

	activity.missionHandler:WreckDoors(0.5);

	local vatPosts = activity.missionPoints.getPointsArray(activity.pts, "Devices", self.pointSets["Devices"], "Device");
	vatPosts = activity.selection.randomSampleOfList(vatPosts, math.ceil(activity.scaling.approach(2 + difficulty, #vatPosts)));

	self.vatHandles = {};
	self.maxZombiesPerVat = math.ceil(activity.scaling.approach(13 + 2 * difficulty, 40) / #vatPosts);

	for _, post in ipairs(vatPosts) do
		local vat = CreateAEmitter("Zombie Generator");
		vat.Pos = post + Vector(0, 46);
		vat.Team = Activity.NOTEAM;
		vat:EnableEmission(true);
		MovableMan:AddParticle(vat);
		table.insert(self.vatHandles, MOHandle(vat));
	end

	local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
	local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, difficulty);
	local weaponTypes = activity.constants.WeaponTypes;

	self.weaponLists = {};

	for _, weaponType in ipairs{ weaponTypes.RIFLE, weaponTypes.SNIPER, weaponTypes.PISTOL, weaponTypes.GRENADE } do
		local weapons = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, weaponType, techLevel);

		if weapons then
			table.insert(self.weaponLists, weapons);
		end
	end
end

function mission:update(activity)
	local vats = {};
	local zombieCount = 0;

	for _, handle in ipairs(self.vatHandles) do
		table.insert(vats, handle());
	end

	for actor in MovableMan.Actors do
		if actor.Team == Activity.NOTEAM and IsAHuman(actor) then
			zombieCount = zombieCount + 1;

			local isNewborn = actor.Age < TimerMan.DeltaTimeMS * 1.5;
			local isUnarmed = ToAHuman(actor).EquippedItem == nil and actor:IsInventoryEmpty();

			if isNewborn and isUnarmed and #self.weaponLists > 0 then
				local weapons = self.weaponLists[math.random(#self.weaponLists)];
				local weapon = weapons[math.random(#weapons)];
				local itemEntry = activity.registry.factionOffers[weapon.Faction].Device[weapon.Item];
				local item = activity.spawning.makeItem(itemEntry.class, itemEntry.preset, itemEntry.module);

				if item then
					actor:AddInventoryItem(item);
				end
			end
		end
	end

	local vatsAreEmitting = zombieCount < self.maxZombiesPerVat * #vats;

	for _, vat in ipairs(vats) do
		if vat:IsEmitting() ~= vatsAreEmitting then
			vat:EnableEmission(vatsAreEmitting);
		end
	end
end

function mission:objective(activity)
	local vatCount = 0;

	for _, handle in ipairs(self.vatHandles) do
		local vat = handle();

		if vat then
			vatCount = vatCount + 1;
			activity:AddObjectivePoint("DESTROY", vat.Pos + Vector(0, -10), Activity.TEAM_1, GameActivity.ARROWDOWN);
		end
	end

	self.status = "VATS: " .. vatCount;

	if vatCount == 0 then
		return activity.constants.MissionStages.COMPLETED;
	end
end

return mission;
