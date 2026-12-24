local Bombing = {};

function Bombing:Initialize(activity)
	self.activity = activity;
	self.payload = {};
	self.strike = nil;
end

function Bombing:IsPossible()
	local location = self.activity.registry.presets.Location[self.activity.gameState["Location"]];
	return location ~= nil and location.Bombable;
end

function Bombing:Capacity()
	return tonumber(self.activity.gameState["PlayerVesselBombBays"]) * self.activity.constants.BombsPerBay;
end

function Bombing:Stock()
	local stock = {};

	for _, bomb in ipairs(self.activity.storage.getBombsArray(self.activity)) do
		if bomb.Count > 0 then
			table.insert(stock, bomb);
		end
	end

	return stock;
end

function Bombing:Load(bomb)
	local activity = self.activity;

	if #self.payload >= self:Capacity() then
		return;
	end

	local stock = activity.storage.getBombsArray(activity);

	for _, stored in ipairs(stock) do
		if stored.Preset == bomb.Preset and stored.Class == bomb.Class and stored.Module == bomb.Module and stored.Count > 0 then
			stored.Count = stored.Count - 1;
			table.insert(self.payload, { Preset = stored.Preset, Class = stored.Class, Module = stored.Module });
			activity.storage.setBombsArray(activity, stock);
			return;
		end
	end
end

function Bombing:TakeOut()
	local bomb = table.remove(self.payload);

	if bomb then
		local stock = self.activity.storage.getBombsArray(self.activity);
		self.activity.storage.putBombToStorageArray(stock, bomb.Preset, bomb.Class, bomb.Module);
		self.activity.storage.setBombsArray(self.activity, stock);
	end
end

function Bombing:Unload()
	local activity = self.activity;

	if #self.payload > 0 then
		local stock = activity.storage.getBombsArray(activity);

		for _, bomb in ipairs(self.payload) do
			activity.storage.putBombToStorageArray(stock, bomb.Preset, bomb.Class, bomb.Module);
		end

		activity.storage.setBombsArray(activity, stock);
		self.payload = {};
	end
end

function Bombing:Ground(x)
	x = x % SceneMan.Scene.Width;
	local pos = SceneMan:MovePointToGround(Vector(x, 0), 20, 3);
	pos.Y = math.max(0, math.min(SceneMan.Scene.Height, pos.Y));
	return pos;
end

function Bombing:Range(x)
	local pos = self:Ground(x);
	return SceneMan:IsUnseen(pos.X, pos.Y, Activity.TEAM_1) and self.activity.constants.BombUnseenRange or self.activity.constants.BombSeenRange;
end

function Bombing:Launch(x)
	local activity = self.activity;
	local time = tonumber(activity.gameState["Time"]);

	self.strike = {
		target = self:Ground(x).X,
		range = self:Range(x),
		payload = self.payload,
		startTime = time,
		loadTime = math.ceil(#self.payload / tonumber(activity.gameState["PlayerVesselBombBays"])) * activity.constants.BombLoadInterval,
		lastBombShot = time,
		count = 1,
	};

	self.payload = {};
end

function Bombing:Status()
	local strike = self.strike;
	local constants = self.activity.constants;
	local time = tonumber(self.activity.gameState["Time"]);
	local release = strike.startTime + strike.loadTime + constants.BombFlightInterval;

	if time <= strike.startTime + strike.loadTime then
		return "LOADING BOMBS\nT-" .. tostring(release - time);
	elseif time <= release then
		return "BOMBS RELEASED\nT-" .. tostring(release - time);
	end

	return "BOMBARDMENT";
end

function Bombing:Update()
	local activity = self.activity;
	local strike = self.strike;

	if not strike then
		return;
	end

	local constants = activity.constants;
	local time = tonumber(activity.gameState["Time"]);

	activity:AddObjectivePoint(self:Status(), self:Ground(strike.target), Activity.TEAM_1, GameActivity.ARROWDOWN);

	if time > strike.startTime + strike.loadTime + constants.BombFlightInterval and time > strike.lastBombShot + constants.BombInterval then
		strike.lastBombShot = time;

		for _ = 1, tonumber(activity.gameState["PlayerVesselBombBays"]) do
			local bombData = strike.payload[strike.count];
			local bomb = activity.spawning.makeItem(bombData.Class, bombData.Preset, bombData.Module);

			if bomb then
				bomb.Pos = Vector(strike.target - strike.range / 2 + math.random(strike.range), -40);
				MovableMan:AddItem(bomb);
			end

			strike.count = strike.count + 1;

			if strike.count > #strike.payload then
				break;
			end
		end

		if not strike.alerted and #strike.payload > 1 then
			strike.alerted = true;
			local target = self:Ground(strike.target);

			for actor in MovableMan.Actors do
				if
					actor.Team ~= Activity.TEAM_1
					and actor.AIMode == Actor.AIMODE_SENTRY
					and (IsAHuman(actor) or IsACrab(actor))
					and SceneMan:ShortestDistance(actor.Pos, target, true):MagnitudeIsLessThan(strike.range * 1.5)
				then
					actor.AIMode = Actor.AIMODE_PATROL;
				end
			end
		end

		if strike.count > #strike.payload then
			self.strike = nil;
		end
	end
end

return Bombing;
