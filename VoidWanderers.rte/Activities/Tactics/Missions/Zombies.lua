local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Destroy all clone vats
--	Set used: 	Zombies
--	Events:
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("ZOMBIES CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;
	
	if diff == 1 then
		self.vatsCount = 3;
		self.maxZombiesPerVat = 5;
	elseif diff == 2 then
		self.vatsCount = 4;
		self.maxZombiesPerVat = 5;
	elseif diff == 3 then
		self.vatsCount = 5;
		self.maxZombiesPerVat = 4;
	elseif diff == 4 then
		self.vatsCount = 6;
		self.maxZombiesPerVat = 4;
	elseif diff == 5 then
		self.vatsCount = 7;
		self.maxZombiesPerVat = 3;
	elseif diff == 6 then
		self.vatsCount = 8;
		self.maxZombiesPerVat = 3;
	end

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

	-- Select set
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Zombies");

	-- Get LZs
	local missionVatsPos = activity.missionPoints.getPointsArray(activity.Pts, "Zombies", set, "Vat");
	missionVatsPos = activity.selection.randomSampleOfList(missionVatsPos, self.vatsCount);

	self.vats = {};

	-- Spawn vats
	for i = 1, self.vatsCount do
		local vat = CreateAEmitter("Zombie Generator");
		vat.Pos = missionVatsPos[i] + Vector(0, 46);
		vat.Team = -1;
		vat:EnableEmission(true);
		MovableMan:AddParticle(vat);
		self.vats[i] = MOHandle(vat);
	end

	-- Build random weapon lists
	local faction = activity.factions.getPlayerFaction(activity, self.missionContractor);
	local techLevel = activity.factions.getTechLevelFromDifficulty(activity, faction, self.difficulty);

	local rifles = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.RIFLE, techLevel);
	local snipers = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.SNIPER, techLevel);
	local pistols = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.PISTOL, techLevel);
	local grenades = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.GRENADE, techLevel);
	--local heavies = CF.MakeListOfMostPowerfulWeapons(faction, CF.WeaponTypes.HEAVY, techLevel)

	self.weapons = {};

	if rifles ~= nil and #rifles > 0 then
		self.weapons[#self.weapons + 1] = rifles;
	end

	if snipers ~= nil and #snipers > 0 then
		self.weapons[#self.weapons + 1] = snipers;
	end

	if pistols ~= nil and #pistols > 0 then
		self.weapons[#self.weapons + 1] = pistols;
	end

	if grenades ~= nil and #grenades > 0 then
		self.weapons[#self.weapons + 1] = grenades;
	end

	--if #heavies > 0 then
	--	self.weapons[#self.weapons + 1] = heavies
	--end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local vats = 0;

		-- Count vats
		for i = 1, self.vatsCount do
			local vat = self.vats[i] and self.vats[i]();

			if vat then
				vats = vats + 1;

				activity:AddObjectivePoint(
					"DESTROY",
					vat.Pos + Vector(0, -10),
					activity.constants.PlayerTeam,
					GameActivity.ARROWDOWN
				);
			else
				self.vats[i] = nil;
			end
		end

		self.missionStatus = "VATS: " .. vats;

		-- Check wining conditions
		if vats == 0 then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;

			-- Remember when we started showing mission status message
			self.statusShowStart = tonumber(activity.GS["Time"]);
		end

		-- Control zombie population
		local zcount = 0;
		for actor in MovableMan.Actors do
			if actor.Team == -1 and actor.ClassName == "AHuman" then
				zcount = zcount + 1;

				-- Arm clones
				if
					actor.Age < TimerMan.DeltaTimeMS * 1.5
					and actor.EquippedItem == nil
					and actor:IsInventoryEmpty()
				then
					local r1 = math.random(#self.weapons);
					local r2 = math.random(#self.weapons[r1]);

					local i = self.weapons[r1][r2]["Item"];
					local f = self.weapons[r1][r2]["Faction"];

					local w = activity.spawning.makeItem(activity.registry.ItmClasses[f][i], activity.registry.ItmPresets[f][i], activity.registry.ItmModules[f][i]);
					if w ~= nil then
						actor:AddInventoryItem(w);
					end
				end
			end
		end

		if zcount < self.maxZombiesPerVat * vats then
			for i = 1, self.vatsCount do
				local vat = self.vats[i] and self.vats[i]();

				if vat then
					if not vat:IsEmitting() then
						vat:EnableEmission(true);
					end
				end
			end
		else
			for i = 1, self.vatsCount do
				local vat = self.vats[i] and self.vats[i]();

				if vat then
					if vat:IsEmitting() then
						vat:EnableEmission(false);
					end
				end
			end
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		self.missionStatus = "MISSION COMPLETED";
		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.VICTORY);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player);
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true);
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.vats = {};

	for i, vat in pairs(self.vats) do
		saved.vats[i] = vat.tag;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	for i, tag in pairs(self.vats) do
		self.vats[i] = MOHandle(tag);
	end
end

return mission;
