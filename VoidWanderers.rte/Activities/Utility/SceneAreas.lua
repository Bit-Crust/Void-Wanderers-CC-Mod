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

function SceneAreas.area(areas, name)
	if not areas[name] then
		return nil;
	end

	local area = Area(SceneAreas.prefix .. name);

	for _, box in ipairs(areas[name]) do
		area:AddBox(Box(Vector(box.x, box.y), box.width, box.height));
	end

	return area;
end

--A box from one corner to another, kept as the engine keeps one: its size isn't negative, and along an axis the scene wraps its corner is within the scene, so that one crossing the seam runs past the far edge.
--Along such an axis it runs on from the first corner across the seam to the second, as old scene data has a box whose second corner is before its first.
function SceneAreas.cornerBox(scene, first, second)
	local function span(from, to, length, wraps)
		if not wraps then
			return math.min(from, to), math.abs(to - from);
		end

		return from % length, to - from >= length and length or (to - from) % length;
	end

	local x, width = span(first.X, second.X, scene.Width, scene.WrapsX);
	local y, height = span(first.Y, second.Y, scene.Height, scene.WrapsY);
	return { x = x, y = y, width = width, height = height };
end

function SceneAreas.pointBox(scene, point)
	local half = Vector(SceneAreas.pointSize, SceneAreas.pointSize) / 2;
	return SceneAreas.cornerBox(scene, point - half, point + half);
end

function SceneAreas.centers(areas, name)
	local centers = {};

	for _, box in ipairs(areas[name] or {}) do
		table.insert(centers, Vector(box.x + box.width / 2, box.y + box.height / 2));
	end

	return centers;
end

function SceneAreas.boxArea(boxes)
	local area = 0;

	for _, box in ipairs(boxes) do
		area = area + box.width * box.height;
	end

	return area;
end

--The area of the boxes' modules that have both open air and something built in them, which leaves out ground, caves and sky.
--TODO: For the next release, Lua should be able to read the terrain's background, which is what tells a room from the open.
function SceneAreas.builtArea(boxes, constants)
	local spacing = constants.ModuleSize / 8;
	local area = 0;

	for _, box in ipairs(boxes) do
		for left = box.x, box.x + box.width - 1, constants.ModuleSize do
			for top = box.y, box.y + box.height - 1, constants.ModuleSize do
				local right = math.min(left + constants.ModuleSize, box.x + box.width);
				local bottom = math.min(top + constants.ModuleSize, box.y + box.height);
				local hasAir = false;
				local hasBuilding = false;

				for x = left + spacing / 2, right - 1, spacing do
					for y = top + spacing / 2, bottom - 1, spacing do
						local material = SceneMan:GetTerrMatter(x, y);
						hasAir = hasAir or material == rte.airID;
						hasBuilding = hasBuilding or material >= constants.FirstBuildingMaterial and material <= constants.LastBuildingMaterial;
					end
				end

				if hasAir and hasBuilding then
					area = area + (right - left) * (bottom - top);
				end
			end
		end
	end

	return area;
end

function SceneAreas.corners(areas, name)
	local corners = {};

	for _, box in ipairs(areas[name] or {}) do
		table.insert(corners, Vector(box.x, box.y));
		table.insert(corners, Vector(box.x + box.width, box.y + box.height));
	end

	return corners;
end

--The engine flips a box of negative size, and keeps a box read from a scene's file as it was written.
function SceneAreas.boxesOf(area, scene)
	local boxes = {};

	for box in area.Boxes do
		local unflipped = Box(box);
		table.insert(boxes, SceneAreas.cornerBox(scene, unflipped.Corner, unflipped.Corner + Vector(unflipped.Width, unflipped.Height)));
	end

	return boxes;
end

function SceneAreas.ofScene(scene)
	local areas = {};

	for area in scene.Areas do
		local name = area.Name:sub(1, #SceneAreas.prefix) == SceneAreas.prefix and area.Name:sub(#SceneAreas.prefix + 1);

		if name then
			areas[name] = SceneAreas.boxesOf(area, scene);
		end
	end

	return areas;
end

function SceneAreas.parse(scene, lines)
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
			for i, written in ipairs(boxes) do
				boxes[i] = SceneAreas.cornerBox(scene, Vector(written.x, written.y), Vector(written.x + written.width, written.y + written.height));
			end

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

function SceneAreas.fromDataFile(activity, scene, config)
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
	for _, pointSetKind in ipairs(registry.presets.PointSetKind) do
		local groupName = pointSetKind.id;
		local pointTypes = { unpack(pointSetKind.PointTypes) };

		for _, name in ipairs(activity.legacyCF.retiredPointTypes[groupName] or {}) do
			table.insert(pointTypes, { Name = name });
		end

		for set = 1, activity.legacyCF.setMax do
			for _, pointType in ipairs(pointTypes) do
				local slotsPerEntry = pointType.IsBox and 2 or 1;

				for _, stem in ipairs(activity.legacyCF.pointKeyStems(groupName, set, pointType.Name)) do
					local boxes = {};

					for entry = 1, lastEntries[stem] or 0, slotsPerEntry do
						local first = point(stem .. entry);
						local second = slotsPerEntry == 2 and point(stem .. (entry + 1));

						if slotsPerEntry == 1 and first then
							table.insert(boxes, SceneAreas.pointBox(scene, first));
						elseif first and second then
							table.insert(boxes, SceneAreas.cornerBox(scene, first, second));
						end
					end

					if #boxes > 0 then
						areas[SceneAreas.pointAreaName(groupName, set, pointType.Name)] = boxes;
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
				table.insert(boxes, SceneAreas.pointBox(scene, position));
				position = point(stem .. (#boxes + 1));
			end

			areas[areaName(stem)] = #boxes > 0 and boxes or nil;
		end

		stem = key:match("^(%u%a-)X1$");

		if stem and not areas[areaName(stem)] then
			local x1, y1, x2, y2 = tonumber(config[stem .. "X1"]), tonumber(config[stem .. "Y1"]), tonumber(config[stem .. "X2"]), tonumber(config[stem .. "Y2"]);

			if x1 and y1 and x2 and y2 then
				used[stem .. "X1"], used[stem .. "Y1"], used[stem .. "X2"], used[stem .. "Y2"] = true, true, true, true;
				areas[areaName(stem)] = { SceneAreas.cornerBox(scene, Vector(x1, y1), Vector(x2, y2)) };
			end
		end

		stem = key:match("^(%u%a-)Left$");

		if stem and not areas[areaName(stem)] then
			local left, top, right, bottom = tonumber(config[stem .. "Left"]), tonumber(config[stem .. "Top"]), tonumber(config[stem .. "Right"]), tonumber(config[stem .. "Bottom"]);

			if left and top and right and bottom then
				used[stem .. "Left"], used[stem .. "Top"], used[stem .. "Right"], used[stem .. "Bottom"] = true, true, true, true;
				areas[areaName(stem)] = { SceneAreas.cornerBox(scene, Vector(left, top), Vector(right, bottom)) };
			end
		end
	end

	for _, key in ipairs(keys) do
		local stem = key:match("^(%u%a-)X$");

		if stem and not used[key] and not areas[areaName(stem)] then
			local position = point(stem);

			if position then
				areas[areaName(stem)] = { SceneAreas.pointBox(scene, position) };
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

		supported = SceneAreas.parse(scene, function()
			if not LuaMan:FileEOF(file) then
				return LuaMan:FileReadLine(file);
			end
		end);

		LuaMan:FileClose(file);
	elseif LuaMan:FileExists(legacyPath) then
		supported = SceneAreas.fromDataFile(activity, scene, activity.dataFiles.readDataFile(legacyPath));
	end

	for name, boxes in pairs(supported) do
		areas[name] = areas[name] or boxes;
	end

	activity.legacyCF.moveAreas(activity, areas, scene);
	return areas;
end

return SceneAreas;
