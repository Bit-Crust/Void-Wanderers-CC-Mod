local SoundHandler = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SoundHandler:Initialize(activity)
	self.activity = activity;
	self.alarmTimer = Timer();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SoundHandler:MakeAlertSound(volume)
	local activity = self.activity;

	if self.alarmTimer:IsPastRealMS(2000) then
		self.alarmTimer:Reset();
		local pos = Vector(SceneMan.SceneWidth * 0.5, SceneMan.SceneHeight * 0.5)

		if activity.GS["Mode"] == "Vessel" then
			local brain = activity:GetPlayerBrain(Activity.PLAYER_1) or activity:GetControlledActor(Activity.PLAYER_1)
			if brain then
				pos = brain.Pos
			end
		end

		if activity.GS["Mode"] == "Mission" then
			local brain = MovableMan:GetFirstBrainActor(activity.constants.CPUTeam)
			if brain then
				pos = brain.Pos
			end
		end

		local alarm = CreateAEmitter("Alarm Effect", activity.constants.ModuleName)
		alarm.Pos = pos
		alarm.BurstSound.Volume = volume
		MovableMan:AddParticle(alarm)
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SoundHandler:PickTrack(musicType)
	local tracks = self.activity.registry.Music[musicType];
	local candidates = {};

	for _, track in ipairs(tracks) do
		if track ~= self.lastTrack then
			table.insert(candidates, track);
		end
	end

	if #candidates == 0 then
		candidates = tracks;
	end

	self.lastTrack = candidates[math.random(#candidates)];

	return self.lastTrack;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function SoundHandler:StartMusic(musicType)
	local activity = self.activity;
	local musicTypes = activity.constants.MusicTypes;
	local playsOnce = musicType == musicTypes.SHIP_INTENSE
		or musicType == musicTypes.MISSION_INTENSE
		or musicType == musicTypes.VICTORY
		or musicType == musicTypes.DEFEAT;

	AudioMan:ClearMusicQueue();
	AudioMan:PlayMusic(self:PickTrack(musicType), playsOnce and 0 or -1, -1);

	if playsOnce then
		local calmType = activity.GS["Mode"] == "Vessel" and musicTypes.SHIP_CALM or musicTypes.MISSION_CALM;
		AudioMan:QueueMusicStream(self:PickTrack(calmType));
	end

	activity.GS["CurrentMusicType"] = musicType;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return SoundHandler;
