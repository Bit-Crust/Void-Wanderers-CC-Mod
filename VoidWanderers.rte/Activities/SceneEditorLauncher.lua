-----------------------------------------------------------------------
-- Checks whether the mission can be started from a given scene.
-----------------------------------------------------------------------
function VoidWanderers:IsCompatibleScene(scene)
	return (scene.ClassName == "Scene" and scene.PresetName == "Void Wanderers" and scene.ModuleName == "VoidWanderers.rte");
end
-----------------------------------------------------------------------
function VoidWanderers:StartActivity()
	print("VoidWanderersSceneEditor:StartActivity");

	self.IsInitialized = false;

	stateConfigFileName = "current.dat";
	libPath = self.ModuleName .. "/Scripts/";
	basePath = self.ModuleName .. "/Activities/";

	dofile(libPath .. "Lib_Generic.lua");
	dofile(libPath .. "Lib_Config.lua");
	dofile(libPath .. "Lib_Spawn.lua");
	dofile(libPath .. "Lib_Storage.lua");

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
end
-----------------------------------------------------------------------
-- Update Activity
-----------------------------------------------------------------------
function VoidWanderers:UpdateActivity()
	--self.mode.update(self);
end
