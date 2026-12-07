--[[
A Lua reference to an engine object is a raw pointer, and a deleted object's memory goes to the next object of its class, which
MovableMan:IsActor and the like accept as the same object. A handle keeps no reference; calling it looks the object up again,
and what it returns is only safe within the callback it was got in.
]]

_G.MOHandle = {};

do
	--Groups are not saved with an object, but string values are, so the tag is kept in one too.
	MOHandle.tagKey = "MOHandle";

	local function restoreTag(object)
		if not object:StringValueExists(MOHandle.tagKey) then
			return nil;
		end

		local tag = object:GetStringValue(MOHandle.tagKey);

		if not object:IsInGroup(tag) then
			object:AddToGroup(tag);
		end

		return tag;
	end

	--HasObjectInGroup looks through an actor's inventory and held devices but not through attachables, so a part whose object
	--is copied, as on loading, would otherwise never be found again.
	local function heldBy(object)
		local items = {};

		if IsMOSRotating(object) then
			for attachable in ToMOSRotating(object).Attachables do
				table.insert(items, attachable);
			end
		end

		if not IsActor(object) then
			return items;
		end

		for item in ToActor(object).Inventory do
			table.insert(items, item);
		end

		if IsAHuman(object) then
			local human = ToAHuman(object);
			table.insert(items, human.EquippedItem);
			table.insert(items, human.EquippedBGItem);
		elseif IsACrab(object) then
			table.insert(items, ToACrab(object).EquippedItem);
		end

		return items;
	end

	local function findIn(object, tag)
		if object:IsInGroup(tag) then
			return object;
		end

		for _, carried in pairs(heldBy(object)) do
			local found = findIn(carried, tag);

			if found then
				return found;
			end
		end

		return nil;
	end

	local function searchTagged(tag, lists)
		local present = false;

		--What a craft with its hatch open has just taken aboard is held where Lua cannot reach until the hatch closes, so the
		--tag is present but not found.
		for _, objects in ipairs(lists) do
			for object in objects do
				if not object.ToDelete then
					local found = findIn(object, tag);

					if found then
						return found, true;
					end

					present = present or object:HasObjectInGroup(tag);
				end
			end
		end

		return nil, present;
	end

	--A dead actor is moved among the particles, which are many, so they are only looked through for what is nowhere else.
	local function findTagged(tag)
		local found, present = searchTagged(tag, { MovableMan.Actors, MovableMan.AddedActors, MovableMan.Items, MovableMan.AddedItems });

		if present then
			return found, present;
		end

		return searchTagged(tag, { MovableMan.Particles, MovableMan.AddedParticles });
	end

	local function restoreTags(object)
		restoreTag(object);

		for _, carried in pairs(heldBy(object)) do
			restoreTags(carried);
		end
	end

	local function restoreAllTags()
		for _, objects in ipairs({ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Items, MovableMan.AddedItems, MovableMan.Particles, MovableMan.AddedParticles }) do
			for object in objects do
				restoreTags(object);
			end
		end
	end

	local mt = {};

	mt.ClassName = "MOHandle";
	mt.__index = mt;
	mt.__luabind_class = false;

	local function adopt(handle, object)
		handle.id = object.UniqueID;
		handle.cast = _G["To" .. object.ClassName];
	end

	mt.__call = function(handle)
		if handle.dead then
			return nil;
		end

		local object = handle.id and MovableMan:FindObjectByUniqueID(handle.id);

		--A craft taking an object aboard, and saving and loading, replace it with a copy under a new UniqueID, which carries the
		--tag. Deleted objects stay findable until the end of the frame, when the original of a craft's copy is among them.
		if not object or object.ToDelete then
			local found, present = findTagged(handle.tag);

			if not found then
				handle.dead = not present;
				return nil;
			end

			adopt(handle, found);
			object = found;
		end

		return handle.cast and handle.cast(object) or object;
	end;

	--A dead actor stays among MovableMan's particles until its body is gone, and one in a craft is not among its actors.
	mt.actor = function(handle)
		local object = handle();

		if object and MovableMan:IsActor(object) then
			return object;
		end

		return nil;
	end;

	mt.__tostring = function(handle)
		return "MOHandle(" .. handle.tag .. ")";
	end;

	local classMT = {};

	classMT.__call = function(...)
		local n = select("#", ...);
		local class, x = ...;

		if n == 2 and class == MOHandle then
			local t = type(x);

			if t == "string" then
				local handle = setmetatable({ tag = x }, mt);
				local found, present = findTagged(x);

				--Just after a load, nobody has put the tags back in their groups yet.
				if not found and not present then
					restoreAllTags();
					found, present = findTagged(x);
				end

				if found then
					adopt(handle, found);
				else
					handle.dead = not present;
				end

				return handle;
			elseif t == "userdata" and x.UniqueID then
				local tag = restoreTag(x);

				if not tag then
					--The engine's random generator starts the same on every launch, so a new tag may already be in the scene from
					--a loaded save; the tags are put back first, as a loaded one may not be in its group yet.
					restoreAllTags();

					repeat
						tag = "MOHandle " .. string.format(
							"%04x%04x%04x%04x",
							math.random(0, 65535),
							math.random(0, 65535),
							math.random(0, 65535),
							math.random(0, 65535)
						);

						local found, present = findTagged(tag);
					until not found and not present;

					x:SetStringValue(MOHandle.tagKey, tag);
					x:AddToGroup(tag);
				end

				local handle = setmetatable({ tag = tag }, mt);
				adopt(handle, x);
				return handle;
			end
		end

		local argString = "";

		for i = 2, n do
			local arg = select(i, ...);
			local argType = type(arg);

			if arg ~= nil and (argType == "table" or argType == "userdata") and arg.ClassName then
				argType = "custom [" .. arg.ClassName .. "]";
			end

			argString = argString .. argType;

			if i ~= n then
				argString = argString .. ", ";
			end
		end

		error("no constructor of 'MOHandle' matched the arguments (" .. argString .. ")"
		.. "\n" .. "candidates are: "
		.. "\n" .. "MOHandle(custom [MovableObject])"
		.. "\n" .. "MOHandle(string)", 2);
	end;

	MOHandle.ClassName = "<MOHandle>";
	setmetatable(MOHandle, classMT);
end
