local SceneSelectForm = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
local function sceneButtonOnClick(element, form, activity)
	activity.editedLocation = element.Metadata.location;
	activity.sceneToLaunch = element.Text;
	activity.formToLoad = "FormSceneEditor.lua";
end
-----------------------------------------------------------------------
--	Load event. Put all UI element initializations here.
-----------------------------------------------------------------------
function SceneSelectForm:Load(document, activity)
	local ui = {};
	local registry = activity.registry;

	local buttonWidth = 140;
	local buttonHeight = 40;
	local columns = 5;
	local top = document.center.Y - document.resolution.Y / 2 + buttonHeight;
	local xTile = 1;
	local yTile = 1;

	for _, location in ipairs(registry.Location) do
		if registry.LocationPlayable[location] ~= false then
			for _, scene in ipairs(registry.LocationScenes[location]) do
				table.insert(ui, {
					Type = activity.drawing.elementTypes.BUTTON,
					Pos = Vector(document.center.X + (xTile - (columns + 1) / 2) * buttonWidth, top + (yTile - 1) * buttonHeight),
					Text = scene,
					Width = buttonWidth,
					Height = buttonHeight,
					OnClick = sceneButtonOnClick,
					Metadata = { location = location },
				});

				xTile = xTile + 1;

				if xTile > columns then
					xTile = 1;
					yTile = yTile + 1;
				end
			end
		end
	end

	document.scrollingScreen = { X = false, Y = true };
	document.bound.Corner = document.center * 1;
	document.bound.Width = 0;
	document.bound.Height = math.max(yTile * buttonHeight - document.resolution.Y + buttonHeight, 0);

	return ui;
end
-----------------------------------------------------------------------
-- When a click occurs anywhere without catching in an element
-----------------------------------------------------------------------
function SceneSelectForm:Click()
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SceneSelectForm:Update()
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SceneSelectForm:Draw()
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SceneSelectForm:Close()
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return SceneSelectForm;
