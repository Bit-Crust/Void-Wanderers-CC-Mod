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

		if activity.gameState["Mode"] == "Vessel" then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local listener = activity:GetPlayerBrain(player) or activity:GetControlledActor(player);

				if listener then
					pos = listener.Pos;
					break;
				end
			end
		end

		if activity.gameState["Mode"] == "Mission" then
			local brain = MovableMan:GetFirstBrainActor(Activity.TEAM_2);
			if brain then
				pos = brain.Pos;
			end
		end

		self.alarmSound.Volume = volume;
		self.alarmSound:Play(pos);
	end
end

function SoundHandler:PickTrack(musicType)
	local tracks = self.activity.registry.music[musicType];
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

function SoundHandler:StartMusic(musicType)
	local activity = self.activity;
	local musicTypes = activity.constants.MusicTypes;
	local playsOnce = musicType == musicTypes.SHIP_INTENSE
		or musicType == musicTypes.MISSION_INTENSE
		or musicType == musicTypes.VICTORY
		or musicType == musicTypes.DEFEAT;

	-- TODO: For the next release, PlayMusic should stop the previous track unconditionally; it skips the stop when the group isn't
	-- reported as playing yet, as with a track started earlier the same frame, leaving both running. StopMusic stops unconditionally.
	AudioMan:StopMusic();
	AudioMan:PlayMusic(self:PickTrack(musicType), playsOnce and 0 or -1, -1);

	if playsOnce then
		local calmType = activity.gameState["Mode"] == "Vessel" and musicTypes.SHIP_CALM or musicTypes.MISSION_CALM;
		AudioMan:QueueMusicStream(self:PickTrack(calmType));
	end
end

return SoundHandler;
