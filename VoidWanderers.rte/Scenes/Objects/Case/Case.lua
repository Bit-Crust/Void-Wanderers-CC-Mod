do
	local tempvar = nil;

	function readFromActivity(self, path) 
		tempvar = nil;
		ActivityMan:GetActivity():SendMessage("read_from_activity", {self, path});
		return tempvar;
	end

	function callInActivity(self, path, arguments) 
		tempvar = nil;
		ActivityMan:GetActivity():SendMessage("call_in_activity", {self, path, arguments});
		return unpack(tempvar);
	end

	function OnMessage(self, message, context)
		if message == "return_from_activity" then
			tempvar = context;
		end
	end
end

function Create(self)
	self.cost = self:GetGoldValue(0, 1, 1);
	self.text = "Open for " .. self.cost .. " gold";
	self.interactDist = 25;

	self.pieSliceToAdd = CreatePieSlice("Monetary Access");
	self.pieSliceToAdd.Description = self.text;

	self.offeredTo = {};
	
	if not self:StringValueExists("spawnPreset") then
		local isUsingArtifacts = math.random() < 0.2;

		if not isUsingArtifacts then
			local weaponTypes = readFromActivity(self, {"constants", "WeaponTypes"});
			local factions = readFromActivity(self, {"registry", "Factions"});
			local factionPlayable = readFromActivity(self, {"registry", "FactionPlayable"});
			local factionsPlayable = {};

			for i, faction in ipairs(factions) do
				if factionPlayable[faction] then
					table.insert(factionsPlayable, i);
				end
			end

			local faction = factions[factionsPlayable[math.random(#factionsPlayable)]];
			local weapons = callInActivity(self, {"factions", "makeListOfMostPowerfulWeapons"}, {faction, weaponTypes.ANY, math.huge});
			
			if weapons == nil then
				isUsingArtifacts = true;
			else
				local index = weapons[math.random(#weapons)].Item;

				self:SetStringValue("spawnPreset", readFromActivity(self, {"registry", "ItmPresets", faction, index}));
				self:SetStringValue("spawnClass", readFromActivity(self, {"registry", "ItmClasses", faction, index}) or "HDFirearm");
				self:SetStringValue("spawnModule", readFromActivity(self, {"registry", "ItmModules", faction, index}));
			end
		end

		if isUsingArtifacts then
			local index = math.random(#readFromActivity(self, {"registry", "ArtItmPresets"}));

			self:SetStringValue("spawnPreset", readFromActivity(self, {"registry", "ArtItmPresets", index}));
			self:SetStringValue("spawnClass", readFromActivity(self, {"registry", "ArtItmClasses", index}));
			self:SetStringValue("spawnModule", readFromActivity(self, {"registry", "ArtItmModules", index}));
		end
	end
end

function Update(self)
	local activity = ToGameActivity(ActivityMan:GetActivity());

	for id in pairs(self.offeredTo) do
		local actor = MovableMan:FindObjectByUniqueID(id);
		actor = actor and ToActor(actor);

		if
			not (actor and actor:IsPlayerControlled())
			or SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude > self.interactDist + actor.IndividualRadius
		then
			if actor then
				actor.PieMenu:RemovePieSlicesByOriginalSource(self);
			end

			self.offeredTo[id] = nil;
		end
	end

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

			if distance < self.interactDist + actor.IndividualRadius then
				actor.PieMenu:AddPieSliceIfPresetNameIsUnique(self.pieSliceToAdd, self, true, true);
				self.offeredTo[actor.UniqueID] = true;
			end

			if distance < self.interactDist + actor.IndividualRadius + 3 then
				if actor:GetNumberValue("VW_AttemptAccess") == self.UniqueID then
					if actor.GoldCarried >= self.cost then
						actor.GoldCarried = actor.GoldCarried - self.cost;
					else
						self.cost = self.cost - actor.GoldCarried;
						actor.GoldCarried = 0;
						activity:ChangeTeamFunds(-self.cost, actor.Team);
					end

					actor:RemoveNumberValue("VW_AttemptAccess");
					self:SetNumberValue("VW_AttemptAccess", 1);
					self:GibThis();
				else
					for slice in actor.PieMenu.PieSlices do
						if slice.PresetName == self.pieSliceToAdd.PresetName and ToMovableObject(slice.OriginalSource).UniqueID == self.UniqueID then
							slice.Enabled = actor.GoldCarried >= self.cost or activity:GetTeamFunds(actor.Team) >= self.cost;
						end
					end
				end
			end
		end
	end
end

--MovableMan runs this while deleting, with objects it has already deleted still in its lists, so they must not be looked through.
--Copying a pie menu, as cloning and saving do, drops the slices other objects added, so only the same object can hold this one.
function Destroy(self)
	for id in pairs(self.offeredTo) do
		local actor = MovableMan:FindObjectByUniqueID(id);

		if actor then
			ToActor(actor).PieMenu:RemovePieSlicesByOriginalSource(self);
		end
	end

	if not self:NumberValueExists("VW_AttemptAccess") and math.random(50, 100) < ActivityMan:GetActivity().Difficulty then
		for i = 1, math.random(3) do
			local item = CreateTDExplosive("Frag Grenade", "Base.rte");
			item.Pos = self.Pos;
			item.Vel = Vector(math.random(-2, 2), math.random(-5, -3));
			item:Activate();
			MovableMan:AddItem(item);
		end
	else
		local item = ToHeldDevice(PresetMan:GetPreset(self:GetStringValue("spawnClass"), self:GetStringValue("spawnPreset"), self:GetStringValue("spawnModule"))):Clone();

		if item then
			item.AngularVel = 0;
			item.Vel = Vector(0, -3);
			item.Pos = self.Pos + Vector(0, -5);
		end

		if item then
			MovableMan:AddParticle(item);
		else
			local sizes = { 10, 24 };

			for i = 30, math.random(30, 60) do
				local item = CreateMOSRotating(sizes[math.random(#sizes)] .. "oz Gold Brick", "Base.rte");
				item.Pos = self.Pos;
				item.Vel = Vector(0, -3) + Vector(math.random(6), 0):RadRotate(math.pi * 2 * math.random());
				item.AngularVel = math.random(-4, 4);
				MovableMan:AddParticle(item);
			end
		end
	end
end