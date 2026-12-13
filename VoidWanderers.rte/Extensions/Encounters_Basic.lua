-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Pirates
local id = "PIRATE_GENERIC";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;

CF.RandomEncounterScripts[id] = "VoidWanderers.rte/Activities/Tactics/Encounters/Pirates.lua";
CF.RandomEncounterEligibilityTests[id] = function(self)
	local validPlanet = self.GS["Planet"] ~= "TradeStar";
	return validPlanet and #self.registry.PirateBands > 0;
end;
-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Abandoned ship exploration
local id = "ABANDONED_VESSEL_GENERIC";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;
CF.RandomEncounterScripts[id] = "VoidWanderers.rte/Activities/Tactics/Encounters/AbandonedVessel.lua";
CF.RandomEncounterEligibilityTests[id] = function(self)
	for i = 1, #self.registry.Location do
		local id = self.registry.Location[i];

		if self.locations.isLocationHasAttribute(self, id, self.constants.LocationAttributeTypes.ABANDONEDVESSEL) then
			return true;
		end
	end

	return false;
end;
-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Hostile drone
local id = "HOSTILE_DRONE";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;
CF.RandomEncounterScripts[id] = "VoidWanderers.rte/Activities/Tactics/Encounters/HostileDrone.lua";
-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Asteroid field
local id = "ASTEROIDS";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;
CF.RandomEncounterScripts[id] = "VoidWanderers.rte/Activities/Tactics/Encounters/AsteroidField.lua";
-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Faction assault
local id = "AMBUSH";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;
CF.RandomEncounterScripts[id] = "VoidWanderers.rte/Activities/Tactics/Encounters/FactionAmbush.lua";
CF.RandomEncounterEligibilityTests[id] = function(self)
	for i = 1, tonumber(self.GS["ActiveCPUs"]) do
		local rep = tonumber(self.GS["Participant" .. i .. "Reputation"]);

		if rep <= self.constants.ReputationHuntThreshold then
			return true;
		end
	end

	return false;
end;
-----------------------------------------------------------------------
-----------------------------------------------------------------------
