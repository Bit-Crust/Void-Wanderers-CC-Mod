function VoidWanderers:StartActivity()
	-- TODO: Remove by pre 7, make em figure it out themselves
	-- Localize substring function so that we're not indexing any tables in the table indexing handler
	local sub = string.sub

	local mt = {}
	
	-- Intercept indexes to CF_ anything and route them to the table instead
	mt.__index = function(table, key)
		if sub(key, 1, 3) == "CF_" and CF then
			return rawget(CF, sub(key, 4, -1))
		end
		return rawget(table, key)
	end
	mt.__newindex = function(table, key, value)
		if sub(key, 1, 3) == "CF_" and CF then
			rawset(CF, sub(key, 4, -1), value)
			return
		end
		rawset(table, key, value)
		return
	end

	-- Change the global metatable
	setmetatable(_G, mt)

	---- -- -- self.ModuleName = "VoidWanderers.rte"
	self.IsInitialized = false
	self.BuyMenuEnabled = false

	self.WasPaused = false

	LAUNCH_MISSION_PACK = nil
	STATE_CONFIG_FILE = "current.dat"

	self.Zone = SceneMan.Scene:GetArea("VoidWanderersAntiBugZone") 

	LIB_PATH = self.ModuleName .. "/Scripts/"
	BASE_PATH = self.ModuleName .. "/Activities/"

	if SKIP_LIBRARIES == nil then
		dofile(LIB_PATH .. "Lib_Generic.lua")
		dofile(LIB_PATH .. "Lib_Brain.lua")
		dofile(LIB_PATH .. "Lib_Config.lua")
		dofile(LIB_PATH .. "Lib_ExtensionsData.lua")
		dofile(LIB_PATH .. "Lib_Messages.lua")
		dofile(LIB_PATH .. "Lib_Spawn.lua")
		dofile(LIB_PATH .. "Lib_Storage.lua")
		dofile(LIB_PATH .. "Lib_Encounters.lua")

		dofile(BASE_PATH .. "Panels/Panel_Clones.lua")
		dofile(BASE_PATH .. "Panels/Panel_Ship.lua")
		dofile(BASE_PATH .. "Panels/Panel_Beam.lua")
		dofile(BASE_PATH .. "Panels/Panel_Storage.lua")
		dofile(BASE_PATH .. "Panels/Panel_ItemShop.lua")
		dofile(BASE_PATH .. "Panels/Panel_CloneShop.lua")
		dofile(BASE_PATH .. "Panels/Panel_LZ.lua")
		dofile(BASE_PATH .. "Panels/Panel_Brain.lua")
		dofile(BASE_PATH .. "Panels/Panel_Turrets.lua")
		dofile(BASE_PATH .. "Panels/Panel_Bombs.lua")
	end

	-- Check delta time and fix it to avoid problems with fonts
	if TimerMan.DeltaTimeMS >= 25 then
		print("Incorrect delta time, fixed")
		TimerMan.DeltaTimeSecs = 0.0166667
	end

	SKIP_LIBRARIES = nil

	-- Load custom AI
	--print (CF["UseCustomAI"])

	if TRANSFER_IN_PROGRESS == nil then
		TRANSFER_IN_PROGRESS = false
	end

	if not TRANSFER_IN_PROGRESS then
		print("\n\n\n")
		-- Reset all previouly set scenes and scripts before launch since we're starting clean
		SCENE_TO_LAUNCH = nil
		SCRIPT_TO_LAUNCH = nil
	else
		TRANSFER_IN_PROGRESS = false
	end

	print("VoidWanderers:MissionLauncher!")

	if SCENE_TO_LAUNCH == nil then
		SCENE_TO_LAUNCH = "VoidWanderers Strategy Screen"
	end

	if SCRIPT_TO_LAUNCH == nil then
		SCRIPT_TO_LAUNCH = BASE_PATH .. "StrategyScreenMain.lua"
	end

	TRANSFER_IN_PROGRESS = false

	for difficulty = GameActivity.MINDIFFICULTY, GameActivity.MAXDIFFICULTY do
		if self.Difficulty <= difficulty then
			self.Difficulty = difficulty
		else
			break
		end
	end
	-- This is ugly but that's ok
	CHOSEN_DIFFICULTY = self.Difficulty
	CHOSEN_AISKILLPLAYER = self:GetTeamAISkill(Activity.TEAM_1)
	CHOSEN_AISKILLCPU = self:GetTeamAISkill(Activity.TEAM_2)

	FORM_TO_LOAD = BASE_PATH .. "Forms/FormStart.lua"

	print("SCRIPT: " .. SCRIPT_TO_LAUNCH)
	print("SCENE : " .. SCENE_TO_LAUNCH)

	dofile(SCRIPT_TO_LAUNCH)
	SceneMan:LoadScene(SCENE_TO_LAUNCH, true)
end
-----------------------------------------------------------------------------------------
-- Launches new mission script without leaving current activity. Scene is case sensitive!
-----------------------------------------------------------------------------------------
function VoidWanderers:LaunchScript(scene, script)
	print("VoidWanderers-LaunchScript: " .. scene .. " / " .. script)
	--print(scene)
	--print(script)

	self.IsInitialized = false

	MovableMan:PurgeAllMOs()

	dofile(BASE_PATH .. script)
	SceneMan:LoadScene(scene, true)

	--Delete all added actors
	for actor in MovableMan.AddedActors do
		if actor.ClassName ~= "ADoor" then
			actor.ToDelete = true
		end
	end
end
-----------------------------------------------------------------------------------------
-- Pause Activity
-----------------------------------------------------------------------------------------
function VoidWanderers:PauseActivity(pause)
	print("PAUSE! -- VoidWanderers:PauseActivity()!")
end
-----------------------------------------------------------------------------------------
-- End Activity
-----------------------------------------------------------------------------------------
function VoidWanderers:EndActivity()
	print("END! -- VoidWanderers:EndActivity()!")
	CF["Self"] = nil
	CF["GS"] = nil
end
-----------------------------------------------------------------------------------------
-- Update Activity
-----------------------------------------------------------------------------------------
function VoidWanderers:UpdateActivity()
	--print("VoidWanderers::Mission launcher - Update Once!")
	if TRANSFER_IN_PROGRESS then
		self:StartActivity()
	end
end
-----------------------------------------------------------------------------------------
--
-----------------------------------------------------------------------------------------
function VoidWanderers:LoadCurrentGameState()
	if CF["IsFileExists"](self.ModuleName, STATE_CONFIG_FILE) then
		self.GS = CF["ReadConfigFile"](self.ModuleName, STATE_CONFIG_FILE)

		self.Time = tonumber(self.GS["Time"])

		-- Move ship to tradestar if last location was removed
		if CF["PlanetName"][self.GS["Planet"]] == nil then
			--print (self.GS["Location"].." not found. Relocated to tradestar.")

			self.GS["Planet"] = CF["Planet"][1]
			self.GS["Location"] = nil
		end

		if self.GS["Difficulty"] then
			CF["Difficulty"] = tonumber(self.GS["Difficulty"])
		end
		if self.GS["AISkillPlayer"] then
			CF["AISkillPlayer"] = tonumber(self.GS["AISkillPlayer"])
		end
		if self.GS["AISkillCPU"] then
			CF["AISkillCPU"] = tonumber(self.GS["AISkillCPU"])
		end

		-- Check missions for missing scenes, if any of them found - recreate missions
		for i = 1, CF["MaxMissions"] do
			if CF["LocationName"][self.GS["Mission" .. i .. "Location"]] == nil then
				CF["GenerateRandomMissions"](self.GS)
				break
			end
		end

		-- Create RPG brain values if they are not present
		-- This is needed to update old save files, those values are not created during save-file initialization
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local val = self.GS["Brain" .. player .. "SkillPoints"]
			if val == nil then
				self.GS["Brain" .. player .. "SkillPoints"] = 0
			end

			local val = self.GS["Brain" .. player .. "Exp"]
			if val == nil then
				self.GS["Brain" .. player .. "Exp"] = 0
			end

			local val = self.GS["Brain" .. player .. "Level"]
			if val == nil then
				self.GS["Brain" .. player .. "Level"] = 0
			end

			local val = self.GS["Brain" .. player .. "Toughness"]
			if val == nil then
				self.GS["Brain" .. player .. "Toughness"] = 0
			end

			local val = self.GS["Brain" .. player .. "Field"]
			if val == nil then
				self.GS["Brain" .. player .. "Field"] = 0
			end

			local val = self.GS["Brain" .. player .. "Telekinesis"]
			if val == nil then
				self.GS["Brain" .. player .. "Telekinesis"] = 0
			end

			local val = self.GS["Brain" .. player .. "Scanner"]
			if val == nil then
				self.GS["Brain" .. player .. "Scanner"] = 0
			end

			local val = self.GS["Brain" .. player .. "Heal"]
			if val == nil then
				self.GS["Brain" .. player .. "Heal"] = 0
			end

			local val = self.GS["Brain" .. player .. "SelfHeal"]
			if val == nil then
				self.GS["Brain" .. player .. "SelfHeal"] = 0
			end

			local val = self.GS["Brain" .. player .. "Fix"]
			if val == nil then
				self.GS["Brain" .. player .. "Fix"] = 0
			end

			local val = self.GS["Brain" .. player .. "Fix"]
			if val == nil then
				self.GS["Brain" .. player .. "Fix"] = 0
			end

			local val = self.GS["Brain" .. player .. "Splitter"]
			if val == nil then
				self.GS["Brain" .. player .. "Splitter"] = 0
			end

			local val = self.GS["Brain" .. player .. "QuantumStorage"]
			if val == nil then
				self.GS["Brain" .. player .. "QuantumStorage"] = 0
			end

			local val = self.GS["Brain" .. player .. "QuantumCapacity"]
			if val == nil then
				self.GS["Brain" .. player .. "QuantumCapacity"] = 0
			end
		end

		local arr = CF["GetAvailableQuantumItems"](self.GS)
		if #arr == 0 then
			CF["UnlockRandomQuantumItem"](self.GS)
		end

		local val = self.GS["Player0VesselTurrets"]
		if val == nil then
			self.GS["Player0VesselTurrets"] = CF["VesselStartTurrets"][self.GS["Player0Vessel"]]
		end

		local val = self.GS["Player0VesselTurretStorage"]
		if val == nil then
			self.GS["Player0VesselTurretStorage"] = CF["VesselStartTurretStorage"][self.GS["Player0Vessel"]]
		end

		local val = self.GS["Player0VesselBombBays"]
		if val == nil then
			self.GS["Player0VesselBombBays"] = CF["VesselStartBombBays"][self.GS["Player0Vessel"]]
		end

		local val = self.GS["Player0VesselBombStorage"]
		if val == nil then
			self.GS["Player0VesselBombStorage"] = CF["VesselStartBombStorage"][self.GS["Player0Vessel"]]
		end
	end
end
-----------------------------------------------------------------------------------------
--
-----------------------------------------------------------------------------------------
function VoidWanderers:SaveCurrentGameState()
	self.GS["Time"] = tostring(self.Time)
	CF["WriteConfigFile"](self.GS, self.ModuleName, STATE_CONFIG_FILE)
end
-----------------------------------------------------------------------------------------
--
-----------------------------------------------------------------------------------------
