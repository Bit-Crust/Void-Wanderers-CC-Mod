-- Reavers
local id = "REAVERS";
CF.RandomEncounters[#CF.RandomEncounters + 1] = id;
CF.RandomEncounterScripts[id] = "MirandaZoneReavers.rte/Support/Encounters/Reavers.lua";
CF.RandomEncounterEligibilityTests[id] = function(self)
	return self.GS["Planet"] == "MapPack-Space"
		or self.GS["Planet"] == "MapPack-City"
		or self.GS["Planet"] == "MapPack-Earth"
		or self.GS["Planet"] == "MapPack-Snow"
		or self.GS["Planet"] == "Miranda"
		or self.GS["Planet"] == "CC-11Y";
end;
