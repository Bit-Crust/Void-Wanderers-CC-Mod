--[[
	Cliffside by Lizardheim
	http://forums.datarealms.com/viewtopic.php?f=24&t=19321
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

local id = "Mirokan's Cliffside";
CF.Location[#CF.Location + 1] = id;
CF.LocationName[id] = "Mirokan's Cliffside";
CF.LocationPos[id] = Vector(51, -25);
CF.LocationDescription[id] = "";
CF.LocationSecurity[id] = 25;
CF.LocationGoldPresent[id] = false;
CF.LocationScenes[id] = { "Mirokan's Cliffside" };
CF.LocationPlanet[id] = "Miranda";
CF.LocationMissions[id] = { "Assault", "Assassinate", "Zombies", "Defend", "Destroy", "Squad" }; --]]--
