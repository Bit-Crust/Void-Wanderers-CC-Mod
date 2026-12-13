--[[
	Southlands by uberhen
	http://forums.datarealms.com/viewtopic.php?f=24&t=37713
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

local id = "Southlands";
CF.Location[#CF.Location + 1] = id;
CF.LocationName[id] = "Southlands";
CF.LocationPos[id] = Vector(-12, 52);
CF.LocationDescription[id] = "";
CF.LocationSecurity[id] = 15;
CF.LocationGoldPresent[id] = false;
CF.LocationScenes[id] = { "Southlands" };
CF.LocationPlanet[id] = "Miranda";
CF.LocationMissions[id] = { "Assault", "Assassinate", "Defend", "Squad" }; --]]--
