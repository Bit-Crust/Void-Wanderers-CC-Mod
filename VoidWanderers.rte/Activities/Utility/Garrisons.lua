local Garrisons = {};

local function isApart(point, others, distance)
	for _, other in ipairs(others) do
		if SceneMan:ShortestDistance(other, point, SceneMan.SceneWrapsX).Magnitude < distance then
			return false;
		end
	end

	return true;
end

--A set's posts for each kind of unit. A post is somewhere one unit can stand clear of the others: the set's own points, of which only the first in any one place counts, then the clear floor beside them.
function Garrisons.posts(activity, points, groupName, set)
	local types = activity.constants.PresetTypes;
	local spacing = activity.constants.UnitClearance * 2;

	local deployments = {
		{ PointName = "Turret", Presets = { types.TURRET } },
		{ PointName = "Sniper", Presets = { types.SNIPER } },
		{ PointName = "Heavy", Presets = { types.HEAVY1, types.HEAVY2 } },
		{ PointName = "Shotgun", Presets = { types.SHOTGUN } },
		{ PointName = "Armor", Presets = { types.ARMOR1, types.ARMOR2 } },
		{ PointName = "Rifle", Presets = { types.INFANTRY1, types.INFANTRY2 } },
		{ PointName = "Any" },
	};

	local pointTypes = points[groupName][set] or {};
	local taken = {};

	for _, deployment in ipairs(deployments) do
		deployment.Points = {};
		deployment.Beside = {};

		for _, point in ipairs(pointTypes[deployment.PointName] or {}) do
			if isApart(point, taken, activity.constants.UnitClearance) then
				table.insert(deployment.Points, point);
				table.insert(taken, point);
			end
		end
	end

	for _, deployment in ipairs(deployments) do
		for _, point in ipairs(deployment.PointName ~= "Turret" and deployment.Points or {}) do
			for _, direction in ipairs{ -1, 1 } do
				local last = point;

				for i = 1, activity.constants.PostsBesidePoint do
					local post = SceneMan:MovePointToGround(last + Vector(spacing * direction, 0), activity.constants.UnitClearance, 1);
					local path = SceneMan:ShortestDistance(last, post, SceneMan.SceneWrapsX);

					if
						math.abs(path.Y) > spacing
						or not activity.spawning.isClearOfTerrain(post, activity.constants.UnitClearance)
						or SceneMan:CastStrengthRay(last, path, 5, Vector(), 4, rte.grassID, SceneMan.SceneWrapsX)
						or not isApart(post, taken, spacing * 0.9)
					then
						break;
					end

					table.insert(deployment.Beside, post);
					table.insert(taken, post);
					last = post;
				end
			end
		end
	end

	return deployments, #taken;
end

--The size of a set in small rooms, by what is built in its boxes. One in the wild has nothing built, so its boxes are all there is to go by. A deck counts for half.
function Garrisons.rooms(activity, areas, groupName, set)
	local sceneAreas = activity.sceneAreas;
	local base = areas[sceneAreas.pointAreaName(groupName, set, "Base")] or {};
	local deck = areas[sceneAreas.pointAreaName(groupName, set, "Deck")] or {};
	local area = sceneAreas.builtArea(base, activity.constants) + sceneAreas.builtArea(deck, activity.constants) / 2;

	if area == 0 then
		area = sceneAreas.boxArea(base) + sceneAreas.boxArea(deck) / 2;
	end

	return area / activity.constants.ModuleSize ^ 2 / 4;
end

--The garrisons of the scene as a location has them. Contracts are offered for places that aren't loaded, so what they pay for the size of a garrison goes by these.
function Garrisons.measure(activity, areas, points)
	local garrisons = {};

	for _, set in ipairs(activity.sceneAreas.setsWith(areas, "Garrison", "Base")) do
		local _, posts = Garrisons.posts(activity, points, "Garrison", set);

		if posts > 0 then
			table.insert(garrisons, { ClassName = "Garrison", Set = set, Rooms = math.floor(Garrisons.rooms(activity, areas, "Garrison", set) * 10 + 0.5) / 10, Posts = posts });
		end
	end

	return garrisons;
end

--The units to a small room, for a mission that has more of them the harder it is.
function Garrisons.density(missionPreset, difficulty)
	return missionPreset.GarrisonDensityPerDifficulty * difficulty;
end

--How many units a garrison has, and how many it would have in full.
function Garrisons.unitCount(activity, rooms, posts, density)
	local wanted = math.max(activity.constants.MinGarrisonUnits, rooms * density);
	local full = math.min(posts, activity.constants.MaxGarrisonUnits);
	return math.floor(activity.scaling.approach(wanted, full) + 0.5), full;
end

return Garrisons;
