local SceneAreas = {};

SceneAreas.prefix = "Void Wanderers ";
SceneAreas.pointSize = 24;

function SceneAreas.pointAreaName(groupName, set, pointType)
	return groupName .. " " .. set .. " " .. pointType;
end

function SceneAreas.supportDirectory(moduleName)
	return "VoidWanderers.rte/Support/" .. moduleName:gsub("%.rte$", "") .. "/Scenes/";
end

function SceneAreas.supportPath(moduleName, sceneName)
	return SceneAreas.supportDirectory(moduleName) .. sceneName .. ".ini";
end

--The numbers of a group's sets that a scene has, in order.
function SceneAreas.setsOf(areas, groupName)
	local sets = {};
	local found = {};

	for name in pairs(areas) do
		local set = name:sub(1, #groupName + 1) == groupName .. " " and tonumber(name:match("^(%d+) ", #groupName + 2));

		if set and not found[set] then
			found[set] = true;
			table.insert(sets, set);
		end
	end

	table.sort(sets);
	return sets;
end

--The sets of a group that have a type of point, in order.
function SceneAreas.setsWith(areas, groupName, pointType)
	local sets = {};

	for _, set in ipairs(SceneAreas.setsOf(areas, groupName)) do
		if areas[SceneAreas.pointAreaName(groupName, set, pointType)] then
			table.insert(sets, set);
		end
	end

	return sets;
end

local function makeArea(boxes, fullName)
	local area = Area(fullName);

	for _, box in ipairs(boxes) do
		area:AddBox(Box(Vector(box.x, box.y), box.width, box.height));
	end

	return area;
end

--An area that isn't put on the scene, so it can't be saved; nil if the scene has none by that name.
function SceneAreas.unsavedArea(areas, name)
	return areas[name] and makeArea(areas[name], SceneAreas.prefix .. name) or nil;
end

function SceneAreas.pointBox(point)
	return { x = point.X - SceneAreas.pointSize / 2, y = point.Y - SceneAreas.pointSize / 2, width = SceneAreas.pointSize, height = SceneAreas.pointSize };
end

--A box between two corners keeps their order, so that a box whose second corner is left of or above its first still crosses the seam of a wrapping scene.
function SceneAreas.cornerBox(first, second)
	return { x = first.X, y = first.Y, width = second.X - first.X, height = second.Y - first.Y };
end

function SceneAreas.centers(areas, name)
	local centers = {};

	for _, box in ipairs(areas[name] or {}) do
		table.insert(centers, Vector(box.x + box.width / 2, box.y + box.height / 2));
	end

	return centers;
end

function SceneAreas.corners(areas, name)
	local corners = {};

	for _, box in ipairs(areas[name] or {}) do
		table.insert(corners, Vector(box.x, box.y));
		table.insert(corners, Vector(box.x + box.width, box.y + box.height));
	end

	return corners;
end

function SceneAreas.boxesOf(area)
	local boxes = {};

	for box in area.Boxes do
		table.insert(boxes, { x = box.Corner.X, y = box.Corner.Y, width = box.Width, height = box.Height });
	end

	return boxes;
end

--The area itself, to ask what is inside it. It is put on the running scene if it isn't the scene's own, since a save keeps an area by its name there.
function SceneAreas.area(areas, name)
	if not areas[name] then
		return nil;
	end

	local fullName = SceneAreas.prefix .. name;

	if not SceneMan.Scene:HasArea(fullName) then
		SceneMan.Scene:SetArea(makeArea(areas[name], fullName));
	end

	return SceneMan.Scene:GetArea(fullName);
end

function SceneAreas.ofScene(scene)
	local areas = {};

	for area in scene.Areas do
		local name = area.Name:sub(1, #SceneAreas.prefix) == SceneAreas.prefix and area.Name:sub(#SceneAreas.prefix + 1);

		if name then
			areas[name] = SceneAreas.boxesOf(area);
		end
	end

	return areas;
end

function SceneAreas.parse(lines)
	local areas = {};
	local boxes = {};
	local box = nil;

	for line in lines do
		local key, value = line:gsub("//.*", ""):match("^%s*(%a+)%s*=%s*(.-)%s*$");

		if key == "AddArea" then
			boxes = {};
			box = nil;
		elseif key == "AddBox" then
			box = { x = 0, y = 0, width = 0, height = 0 };
			table.insert(boxes, box);
		elseif box and (key == "X" or key == "Y" or key == "Width" or key == "Height") then
			box[key == "X" and "x" or key == "Y" and "y" or key:lower()] = tonumber(value);
		elseif key == "Name" and value:sub(1, #SceneAreas.prefix) == SceneAreas.prefix then
			areas[value:sub(#SceneAreas.prefix + 1)] = boxes;
		end
	end

	return areas;
end

function SceneAreas.format(areas)
	local names = {};

	for name in pairs(areas) do
		table.insert(names, name);
	end

	table.sort(names);

	local lines = {};

	for _, name in ipairs(names) do
		table.insert(lines, "\tAddArea = Area");

		for _, box in ipairs(areas[name]) do
			table.insert(lines, "\t\tAddBox = Box");
			table.insert(lines, "\t\t\tCorner = Vector");
			table.insert(lines, "\t\t\t\tX = " .. tostring(box.x));
			table.insert(lines, "\t\t\t\tY = " .. tostring(box.y));
			table.insert(lines, "\t\t\tWidth = " .. tostring(box.width));
			table.insert(lines, "\t\t\tHeight = " .. tostring(box.height));
		end

		table.insert(lines, "\t\tName = " .. SceneAreas.prefix .. name);
	end

	return lines;
end

function SceneAreas.writeFile(path, areas)
	LuaMan:DirectoryCreate(path:match("^(.*/)"), true);
	local file = LuaMan:FileOpen(path, "w");

	for _, line in ipairs(SceneAreas.format(areas)) do
		LuaMan:FileWriteLine(file, line .. "\n");
	end

	LuaMan:FileClose(file);
end

function SceneAreas.fromDataFile(activity, config)
	local registry = activity.registry;
	local areas = {};
	local used = {};

	local function point(key)
		local x, y = tonumber(config[key .. "X"]), tonumber(config[key .. "Y"]);

		if x and y then
			used[key .. "X"], used[key .. "Y"] = true, true;
			return Vector(x, y);
		end
	end

	local lastEntries = {};

	for key in pairs(config) do
		local stem, entry = key:match("^(.-)(%d+)X$");

		if stem then
			lastEntries[stem] = math.max(lastEntries[stem] or 0, tonumber(entry));
		end
	end

	--A box is read only if both its corners are given.
	for _, groupName in ipairs(registry.pointGroupIds) do
		local pointTypes = { unpack(registry.pointGroups[groupName].pointTypes) };

		for _, name in ipairs(activity.legacyCF.retiredPointTypes[groupName] or {}) do
			table.insert(pointTypes, { name = name, type = "Vector" });
		end

		for set = 1, activity.legacyCF.setMax do
			for _, pointType in ipairs(pointTypes) do
				local slotsPerEntry = pointType.type == "Box" and 2 or 1;

				for _, stem in ipairs(activity.legacyCF.pointKeyStems(groupName, set, pointType.name)) do
					local boxes = {};

					for entry = 1, lastEntries[stem] or 0, slotsPerEntry do
						local first = point(stem .. entry);
						local second = slotsPerEntry == 2 and point(stem .. (entry + 1));

						if slotsPerEntry == 1 and first then
							table.insert(boxes, SceneAreas.pointBox(first));
						elseif first and second then
							table.insert(boxes, SceneAreas.cornerBox(first, second));
						end
					end

					if #boxes > 0 then
						areas[SceneAreas.pointAreaName(groupName, set, pointType.name)] = boxes;
					end
				end
			end
		end
	end

	local keys = {};

	for key in pairs(config) do
		table.insert(keys, key);
	end

	table.sort(keys);

	local function areaName(stem)
		return (stem:gsub("(%l)(%u)", "%1 %2"));
	end

	--The vessels' own keys: numbered points were read up to the first missing one, and a box was given by its corners or its sides.
	for _, key in ipairs(keys) do
		local stem = key:match("^(%u%a-)1X$");

		if stem and not used[key] then
			local boxes = {};
			local position = point(stem .. 1);

			while position do
				table.insert(boxes, SceneAreas.pointBox(position));
				position = point(stem .. (#boxes + 1));
			end

			areas[areaName(stem)] = #boxes > 0 and boxes or nil;
		end

		stem = key:match("^(%u%a-)X1$");

		if stem and not areas[areaName(stem)] then
			local x1, y1, x2, y2 = tonumber(config[stem .. "X1"]), tonumber(config[stem .. "Y1"]), tonumber(config[stem .. "X2"]), tonumber(config[stem .. "Y2"]);

			if x1 and y1 and x2 and y2 then
				used[stem .. "X1"], used[stem .. "Y1"], used[stem .. "X2"], used[stem .. "Y2"] = true, true, true, true;
				areas[areaName(stem)] = { SceneAreas.cornerBox(Vector(x1, y1), Vector(x2, y2)) };
			end
		end

		stem = key:match("^(%u%a-)Left$");

		if stem and not areas[areaName(stem)] then
			local left, top, right, bottom = tonumber(config[stem .. "Left"]), tonumber(config[stem .. "Top"]), tonumber(config[stem .. "Right"]), tonumber(config[stem .. "Bottom"]);

			if left and top and right and bottom then
				used[stem .. "Left"], used[stem .. "Top"], used[stem .. "Right"], used[stem .. "Bottom"] = true, true, true, true;
				areas[areaName(stem)] = { SceneAreas.cornerBox(Vector(left, top), Vector(right, bottom)) };
			end
		end
	end

	for _, key in ipairs(keys) do
		local stem = key:match("^(%u%a-)X$");

		if stem and not used[key] and not areas[areaName(stem)] then
			local position = point(stem);

			if position then
				areas[areaName(stem)] = { SceneAreas.pointBox(position) };
			end
		end
	end

	local unused = {};

	for _, key in ipairs(keys) do
		if not used[key] and config[key] ~= "" then
			table.insert(unused, key);
		end
	end

	return areas, unused;
end

function SceneAreas.read(activity, scene, moduleName)
	local areas = SceneAreas.ofScene(scene);
	local supported = {};
	local supportPath = SceneAreas.supportPath(moduleName, scene.PresetName);
	local legacyPath = "VoidWanderers.rte/Scenes/Data/" .. moduleName .. "/" .. scene.PresetName .. ".dat";

	if LuaMan:FileExists(supportPath) then
		local file = LuaMan:FileOpen(supportPath, "r");

		supported = SceneAreas.parse(function()
			if not LuaMan:FileEOF(file) then
				return LuaMan:FileReadLine(file);
			end
		end);

		LuaMan:FileClose(file);
	elseif LuaMan:FileExists(legacyPath) then
		supported = SceneAreas.fromDataFile(activity, activity.dataFiles.readDataFile(legacyPath));
	end

	for name, boxes in pairs(supported) do
		areas[name] = areas[name] or boxes;
	end

	activity.legacyCF.moveAreas(activity, areas, scene);
	return areas;
end

return SceneAreas;
