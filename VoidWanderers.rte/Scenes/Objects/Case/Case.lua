--Copying a pie menu, as cloning and saving do, drops the slices other objects added, so only the same object can hold this
--one, and it is looked up by UniqueID, which a deleted object gives up before the next takes its memory.
local function withdrawAll(self)
	for id in pairs(self.offeredTo) do
		local actor = MovableMan:FindObjectByUniqueID(id);

		if actor then
			ToActor(actor).PieMenu:RemovePieSlicesByOriginalSource(self);
		end
	end

	self.offeredTo = {};
end

local function releaseContents(self, team)
	local preset = PresetMan:GetPreset(self:GetStringValue("spawnClass"), self:GetStringValue("spawnPreset"), self:GetStringValue("spawnModule"));
	local item = preset and ToHeldDevice(preset):Clone();

	if item then
		item.AngularVel = 0;
		item.Vel = Vector(0, -3);
		item.Pos = self.Pos + Vector(0, -5);
		item.Team = team;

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
		local entry = nil;

		if math.random() >= 0.2 then
			local weaponTypes = readFromActivity(self, {"constants", "WeaponTypes"});
			local factionsPlayable = {};

			for _, faction in ipairs(readFromActivity(self, {"registry", "presets", "Faction"})) do
				if faction.Playable then
					table.insert(factionsPlayable, faction.id);
				end
			end

			if #factionsPlayable > 0 then
				local faction = factionsPlayable[math.random(#factionsPlayable)];
				local weapons = callInActivity(self, {"factions", "makeListOfMostPowerfulWeapons"}, {faction, weaponTypes.ANY, math.huge});

				if weapons then
					entry = readFromActivity(self, {"registry", "factionOffers", faction, "Device", weapons[math.random(#weapons)].Item});
				end
			end
		end

		if not entry then
			local artifacts = readFromActivity(self, {"registry", "marketOffers", readFromActivity(self, {"constants", "MarketTypes", "ARTIFACTS"}), "Device"});
			entry = artifacts[math.random(#artifacts)];
		end

		if entry then
			self:SetStringValue("spawnPreset", entry.preset);
			self:SetStringValue("spawnClass", entry.class or "HDFirearm");
			self:SetStringValue("spawnModule", entry.module);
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
						activity:ChangeTeamFunds(actor.GoldCarried - self.cost, actor.Team);
						actor.GoldCarried = 0;
					end

					actor:RemoveNumberValue("VW_AttemptAccess");

					withdrawAll(self);

					self:SetNumberValue("VW_Opened", 1);
					releaseContents(self, actor.Team);
					self:GibThis();
					return;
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
--It also runs for every object still standing when the scene is purged, which drops whatever is added without deleting it,
--so only a gibbing, which sets ToDelete, may open the container.
--TODO: For the next release, MOSRotating should offer a scripted gib event so this need not be told apart from a purge.
function Destroy(self)
	withdrawAll(self);

	if not self.ToDelete or self:NumberValueExists("VW_Opened") then
		return;
	end

	if math.random(50, 100) < ActivityMan:GetActivity().Difficulty then
		for i = 1, math.random(3) do
			local item = CreateTDExplosive("Frag Grenade", "Base.rte");
			item.Pos = self.Pos;
			item.Vel = Vector(math.random(-2, 2), math.random(-5, -3));
			item:Activate();
			MovableMan:AddItem(item);
		end
	else
		releaseContents(self, Activity.NOTEAM);
	end
end
