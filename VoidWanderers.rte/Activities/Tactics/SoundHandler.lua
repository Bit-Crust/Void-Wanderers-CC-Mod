local SoundHandler = {};

function SoundHandler:Initialize(activity)
	self.activity = activity;
	self.alarmTimer = Timer();
	self.alarmSound = CreateSoundContainer("Alarm", "VoidWanderers.rte");
end

function SoundHandler:MakeAlertSound(volume)
	local activity = self.activity;

	if self.alarmTimer:IsPastRealMS(2000) then
		self.alarmTimer:Reset();
		local pos = Vector(SceneMan.SceneWidth * 0.5, SceneMan.SceneHeight * 0.5);

		if activity.GS["Mode"] == "Vessel" then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local listener = activity:GetPlayerBrain(player) or activity:GetControlledActor(player);

				if listener then
					pos = listener.Pos;
					break;
				end
			end
		end

		if activity.GS["Mode"] == "Mission" then
			local brain = MovableMan:GetFirstBrainActor(Activity.TEAM_2);
			if brain then
				pos = brain.Pos;
			end
		end

		self.alarmSound.Volume = volume;
		self.alarmSound:Play(pos);
	end
end

function SoundHandler:PickSong(musicType)
	local songs = self.activity.registry.music[musicType];
	local candidates = {};

	for _, song in ipairs(songs) do
		if song ~= self.lastSong then
			table.insert(candidates, song);
		end
	end

	if #candidates == 0 then
		candidates = songs;
	end

	self.lastSong = candidates[math.random(#candidates)];

	return self.lastSong;
end

function SoundHandler:StartMusic(musicType)
	local activity = self.activity;
	local musicTypes = activity.constants.MusicTypes;
	local playsOnce = musicType == musicTypes.SHIP_INTENSE
		or musicType == musicTypes.MISSION_INTENSE
		or musicType == musicTypes.VICTORY
		or musicType == musicTypes.DEFEAT;

	MusicMan:PlayDynamicSong(self:PickSong(musicType), "Default", true, false, false);

	if playsOnce then
		local calmType = activity.GS["Mode"] == "Vessel" and musicTypes.SHIP_CALM or musicTypes.MISSION_CALM;
		MusicMan:PlayDynamicSong(self:PickSong(calmType));
	end

	activity.GS["CurrentMusicType"] = musicType;
end

return SoundHandler;
