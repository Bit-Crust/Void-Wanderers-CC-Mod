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

	self.registeredActors = {};
	self.registeredFlags = {};

	if not (self:StringValueExists("spawnPreset")) then
		local actorTypes = readFromActivity(self, {"constants", "ActorTypes"});
		local factions = readFromActivity(self, {"registry", "Factions"});
		local factionPlayable = readFromActivity(self, {"registry", "FactionPlayable"});

		local artifactActorRate = 0.2;
		local factionsPlayable = {};

		for i, faction in ipairs(factions) do
			if factionPlayable[faction] then
				table.insert(factionsPlayable, i);
			end
		end

		local faction = factions[factionsPlayable[math.random(#factionsPlayable)]];
		local actors = callInActivity(self, {"factions", "makeListOfMostPowerfulActors"}, {faction, actorTypes.ANY, math.huge});
		local isUsingArtifacts = math.random() < artifactActorRate or actors == nil;

		if isUsingArtifacts then
			local index = math.random(#readFromActivity(self, {"registry", "ArtActPresets"}));

			self:SetStringValue("spawnPreset", readFromActivity(self, {"registry", "ArtActPresets", index}));
			self:SetStringValue("spawnClass", readFromActivity(self, {"registry", "ArtActClasses", index}));
			self:SetStringValue("spawnModule", readFromActivity(self, {"registry", "ArtActModules", index}));
		else
			local index = actors[math.random(#actors)].Actor;

			self:SetStringValue("spawnPreset", readFromActivity(self, {"registry", "ActPresets", faction, index}));
			self:SetStringValue("spawnClass", readFromActivity(self, {"registry", "ActClasses", faction, index}) or "AHuman");
			self:SetStringValue("spawnModule", readFromActivity(self, {"registry", "ActModules", faction, index}));
		end
	end
end

function Update(self)
	local activity = ToGameActivity(ActivityMan:GetActivity());

	local removals = {};

	for i, actor in ipairs(self.registeredActors) do
		if actor and MovableMan:IsActor(actor) then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;
			
			if (not actor:IsPlayerControlled()) or distance > self.interactDist + actor.IndividualRadius then
				self.registeredFlags[actor] = nil;
				table.insert(removals, 1, i);
				actor.PieMenu:RemovePieSlicesByPresetName(self.pieSliceToAdd.PresetName);
			end
		else
			self.registeredFlags[actor] = nil;
			table.insert(removals, 1, i);
		end
	end

	for i, removal in ipairs(removals) do
		table.remove(self.registeredActors, removal);
	end

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

			if distance < self.interactDist + actor.IndividualRadius then
				local isNewSlice = actor.PieMenu:AddPieSliceIfPresetNameIsUnique(self.pieSliceToAdd:Clone(), self, true, true);
				
				if isNewSlice and not self.registeredFlags[actor] then
					self.registeredFlags[actor] = true;
					table.insert(self.registeredActors, actor);
				end
			end

			if distance < self.interactDist + actor.IndividualRadius + 3 then
				if actor:NumberValueExists("VW_AttemptAccess") then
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
					local existingPieSlice = actor.PieMenu:GetFirstPieSliceByPresetName(self.pieSliceToAdd.PresetName);

					if existingPieSlice then
						existingPieSlice.Enabled = actor.GoldCarried >= self.cost or activity:GetTeamFunds(actor.Team) >= self.cost;
					end
				end
			end
		end
	end
end

function Destroy(self)
	for i, actor in ipairs(self.registeredActors) do
		if actor and MovableMan:IsActor(actor) then
			actor.PieMenu:RemovePieSlicesByPresetName(self.pieSliceToAdd.PresetName);
		end
	end

	if not self:NumberValueExists("VW_AttemptAccess") and math.random(50, 100) < ActivityMan:GetActivity().Difficulty then
		local actor = CreateACrab("Crab", "Base.rte");
		actor.Pos = self.Pos;
		actor.Vel = Vector(0, -5);
		actor.Team = Activity.NOTEAM;
		actor.AIMode = Actor.AIMODE_PATROL;

		if math.random() < 0.9 then
			local item = CreateTDExplosive("Standard Bomb", "Base.rte");
			item:Activate();
			actor:AddInventoryItem(item);
		else
			for i = 1, 3 do
				local item = CreateMOSRotating("Anti Personnel Mine Active");
				item.Pos = self.Pos;
				item.Vel = Vector(math.random(5, 10), 0):RadRotate(RangeRand(-math.pi, math.pi));
				MovableMan:AddParticle(item);
			end
		end

		MovableMan:AddActor(actor);
	else
		local actor = ToActor(PresetMan:GetPreset(self:GetStringValue("spawnClass"), self:GetStringValue("spawnPreset"), self:GetStringValue("spawnModule"))):Clone();

		if actor then
			actor.AngularVel = 0;
			actor.Vel = Vector(0, -3);
			actor.Pos = self.Pos + Vector(0, -10);
			actor.Team = Activity.PLAYER_1;
			actor.AIMode = Actor.AIMODE_SENTRY;
		end

		if not actor then
			local sizes = { 10, 15, 24 };

			for i = 30, math.random(30, 60) do
				local item = CreateMOSRotating(sizes[math.random(#sizes)] .. "oz Gold Brick", "Base.rte");
				item.Pos = self.Pos;
				item.Vel = Vector(0, -3) + Vector(math.random(6), 0):RadRotate(math.pi * 2 * math.random());
				item.AngularVel = math.random(-4, 4);
				MovableMan:AddParticle(item);
			end
		else
			MovableMan:AddActor(actor);
		end
	end
end
