-- Define Gryphon vessel
local id = "Ager 9th";
CF.Vessel[#CF.Vessel + 1] = id;
CF.VesselPrice[id] = 25000;
CF.VesselName[id] = "Ager 9th";
CF.VesselScene[id] = "Vessel Ager 9th";
CF.VesselModule[id] = "VoidWanderers.rte";

CF.VesselMaxClonesCapacity[id] = 15;
CF.VesselStartClonesCapacity[id] = 8;

CF.VesselMaxStorageCapacity[id] = 100;
CF.VesselStartStorageCapacity[id] = 40;

CF.VesselMaxLifeSupport[id] = 10;
CF.VesselStartLifeSupport[id] = 4;

CF.VesselMaxCommunication[id] = 6;
CF.VesselStartCommunication[id] = 4;

CF.VesselMaxSpeed[id] = 50;
CF.VesselStartSpeed[id] = 20;
