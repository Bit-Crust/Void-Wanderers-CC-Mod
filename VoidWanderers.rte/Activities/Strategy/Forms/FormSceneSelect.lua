-----------------------------------------------------------------------
--	Load event. Put all UI element initialiations here.
-----------------------------------------------------------------------
function VoidWanderers:FormLoad()
	local el;
	self.ui = {};

	local sx = 140
	local sy = 40
	local wx = 5
	local x = 1
	local y = 1

	local pos = Vector(
		(SceneMan.Scene.Width - sx) / 2,
		((SceneMan.Scene.Height + sy) / 4) / math.max(#self.registry.Location / (wx * sy), 1)
	)

	-- Create scene buttons
	for i = 1, #self.registry.Location do
		local playable = true

		if self.registry.LocationPlayable[self.registry.Location[i]] ~= nil and self.registry.LocationPlayable[self.registry.Location[i]] == false then
			playable = false
		end

		if playable then
			for j = 1, #self.registry.LocationScenes[self.registry.Location[i]] do
				el = {}
				el["Type"] = self.drawing.elementTypes.BUTTON
				el["Presets"] = {}
				el["Presets"][self.drawing.elementStates.IDLE] = "ButtonIdle"
				el["Presets"][self.drawing.elementStates.MOUSE_OVER] = "ButtonMouseOver"
				el["Presets"][self.drawing.elementStates.PRESSED] = "ButtonPressed"
				el["Pos"] = pos + Vector(-(wx * sx / 2) + x * sx, y * sy)
				el["Text"] = self.registry.LocationScenes[self.registry.Location[i]][j]
				el["LocationID"] = self.registry.LocationScenes[self.registry.Location[i]][j]
				el["Width"] = sx
				el["Height"] = sy

				x = x + 1
				if x > wx then
					x = 1
					y = y + 1
				end

				--el["OnHover"] = self.SaveSlots_OnHover
				el["OnClick"] = self.SceneButton_OnClick

				self.ui[#self.ui + 1] = el
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:FormClick()
	local el = self.pressHoldIndex

	if el then
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:SceneButton_OnClick()
	local el = self.pressHoldIndex

	self:FormClose()
	SceneMan:LoadScene(self.ui[el]["Text"], true)

	--[[for actor in MovableMan.AddedActors do
		--print (actor.PresetName)
		if actor.ClassName == "AHuman" or actor.ClassName == "ACrab" or actor.PresetName == "Brain Case" then
			actor.ToDelete = true
		end
	end--]]
	--

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self:SetPlayerBrain(nil, player)
	end

	self.SelectedLocationID = self.ui[el]["LocationID"]
	dofile(basePath .. "Strategy/Forms/FormSceneEditor.lua")
	self:FormLoad()
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:FormUpdate() end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:FormDraw() end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------

function VoidWanderers:FormClose() end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
