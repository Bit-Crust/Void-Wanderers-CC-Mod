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
function SoundHandler:StartMusic(musicType)
	MusicMan:ResetMusicState();
	MusicMan:PlayDynamicSong(self.activity.registry.Music[musicType], "Default", true, false, false);
	self.activity.GS["CurrentMusicType"] = musicType;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return SoundHandler;
