-----------------------------------------------------------------------
-- Checks whether the mission can be started from a given scene.
-----------------------------------------------------------------------
function VoidWanderers:isCompatibleScene(scene)
	return (scene.ClassName == "Scene" and scene.PresetName == "Void Wanderers" and scene.ModuleName == "VoidWanderers.rte");
end

function VoidWanderers:IsCompatibleScene(scene)
	return self:isCompatibleScene(scene);
end

--v6.2.2 has no IsCompatibleScene; it calls SceneTest with the scene in the global TestScene, and clearing that rejects the scene.
function VoidWanderers:SceneTest()
	if not self:isCompatibleScene(TestScene) then
		TestScene = nil;
	end
end
-----------------------------------------------------------------------
function VoidWanderers:StartActivity()
	print("VoidWanderersSceneEditor:StartActivity");

	self.IsInitialized = false;

	stateConfigFileName = "current.dat";
	basePath = self.ModuleName .. "/Activities/";

	self.constants = dofile("VoidWanderers.rte/Activities/Utility/Constants.lua");
	self.drawing = dofile("VoidWanderers.rte/Activities/Utility/Drawing.lua");
	self.formatting = dofile("VoidWanderers.rte/Activities/Utility/Formatting.lua");
	self.selection = dofile("VoidWanderers.rte/Activities/Utility/Selection.lua");
	self.dataFiles = dofile("VoidWanderers.rte/Activities/Utility/DataFiles.lua");
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.factions = dofile("VoidWanderers.rte/Activities/Utility/Factions.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.economy = dofile("VoidWanderers.rte/Activities/Utility/Economy.lua");
	self.storage = dofile("VoidWanderers.rte/Activities/Utility/Storage.lua");
	self.locations = dofile("VoidWanderers.rte/Activities/Utility/Locations.lua");
	self.missionBoard = dofile("VoidWanderers.rte/Activities/Utility/MissionBoard.lua");
	self.missionPoints = dofile("VoidWanderers.rte/Activities/Utility/MissionPoints.lua");
	self.legacyCF = dofile("VoidWanderers.rte/Activities/Utility/LegacyCF.lua");

	FORM_TO_LOAD = basePath .. "Forms/FormSceneSelect.lua";

	self.mode = dofile(basePath .. "Modes/Strategy.lua");
	self.mode.start(self, true);
end
-----------------------------------------------------------------------
-- Pause Activity
-----------------------------------------------------------------------
function VoidWanderers:PauseActivity(pause)
	print("PAUSE! -- VoidWanderersSceneEditor:PauseActivity()!");
end
-----------------------------------------------------------------------
-- End Activity
-----------------------------------------------------------------------
function VoidWanderers:EndActivity()
	print("END! -- VoidWanderersSceneEditor:EndActivity()!");
	self.legacyCF.uninstall(self);
end
-----------------------------------------------------------------------
-- Update Activity
-----------------------------------------------------------------------
function VoidWanderers:UpdateActivity()
	--self.mode.update(self);
end
