--[[
	Aspect's Scene Pack 1.0! by Aspect
	http://forums.datarealms.com/viewtopic.php?f=24&t=31954
	Supported out of the box
]]
--

if CF.PlanetName["Miranda"] == nil then
	local id = "Miranda";
	CF.Planet[#CF.Planet + 1] = id;
	CF.PlanetName[id] = "Miranda";
	CF.PlanetGlow[id] = "VoidWanderers.rte/GUIs/Planets/Miranda.png";
	CF.PlanetPos[id] = Vector(-43, 10);
end

local id = "Canyons";
CF.Location[#CF.Location + 1] = id;
CF.LocationName[id] = "Canyons";
CF.LocationPos[id] = Vector(29, 5);
CF.LocationDescription[id] = "";
CF.LocationSecurity[id] = 35;
CF.LocationGoldPresent[id] = true;
CF.LocationScenes[id] = { "Canyons" };
CF.LocationPlanet[id] = "Miranda";
CF.LocationMissions[id] = { "Assault", "Assassinate", "Dropships", "Mine", "Defend", "Squad" }; --]]--

--[[local id = "Stone Mountain"
CF.Location[#CF.Location + 1] = id
CF.LocationName[id] = "Stone Mountain"
CF.LocationPos[id] = Vector(-49 , -7)
CF.LocationDescription[id] = ""
CF.LocationSecurity[id] = 35
CF.LocationGoldPresent[id] = true
CF.LocationScenes[id] = {"Stone Mountain"}
CF.LocationPlanet[id] = "Miranda"
CF.LocationMissions[id] = {"Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad"}--]]
--

--[[local id = "Temple Cave"
CF.Location[#CF.Location + 1] = id
CF.LocationName[id] = "Temple Cave"
CF.LocationPos[id] = Vector(26 , 29)
CF.LocationDescription[id] = ""
CF.LocationSecurity[id] = 35
CF.LocationGoldPresent[id] = true
CF.LocationScenes[id] = {"Temple Cave"}
CF.LocationPlanet[id] = "Miranda"
CF.LocationMissions[id] = {"Assault", "Assassinate", "Dropships", "Mine", "Zombies", "Defend", "Destroy", "Squad"}--]]
--
