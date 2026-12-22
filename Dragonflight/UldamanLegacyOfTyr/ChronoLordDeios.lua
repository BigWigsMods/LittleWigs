--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Chrono-Lord Deios", 2451, 2479)
if not mod then return end
mod:RegisterEnableMob(184125) -- Chrono-Lord Deios
mod:SetEncounterID(2559)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	warmup_icon = "achievement_dungeon_uldaman",
})

--------------------------------------------------------------------------------
-- Locals
--

local rewindTimeflowCount = 1
local wingBuffetCount = 1
local timeSinkCount = 1
local sandBreathCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		"warmup",
		376325, -- Eternity Zone
		376208, -- Rewind Timeflow
		376049, -- Wing Buffet
		{377405, "SAY"}, -- Time Sink
		375727, -- Sand Breath
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_AURA_APPLIED", "EternityZoneApplied", 376325)
	self:Log("SPELL_CAST_START", "RewindTimeflow", 376208)
	self:Log("SPELL_AURA_REMOVED", "RewindTimeflowOver", 376208)
	self:Log("SPELL_CAST_START", "WingBuffet", 376049)
	self:Log("SPELL_CAST_SUCCESS", "TimeSink", 377395)
	self:Log("SPELL_AURA_APPLIED", "TimeSinkApplied", 377405)
	self:Log("SPELL_CAST_START", "SandBreath", 375727)
end

function mod:OnEngage()
	rewindTimeflowCount = 1
	wingBuffetCount = 1
	timeSinkCount = 1
	sandBreathCount = 1
	self:StopBar(CL.active)
	if not self:Normal() then
		self:CDBar(377405, 5.4, CL.count:format(self:SpellName(377405), timeSinkCount)) -- Time Sink
	end
	self:CDBar(376049, 6.3, CL.count:format(self:SpellName(376049), wingBuffetCount)) -- Wing Buffet
	self:CDBar(375727, 12.1) -- Sand Breath
	self:CDBar(376208, 39.1, CL.count:format(self:SpellName(376208), rewindTimeflowCount)) -- Rewind Timeflow (1)
end

function mod:VerifyEnable(unit)
	-- the boss sticks around for a little RP after being defeated
	return self:GetHealth(unit) > 1
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local eternityOrbCount = 1
local temporalImplosionCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[376049] = {376049}, -- Wing Buffet
		[376208] = {376208, CL.cast:format(mod:SpellName(376208)), CL.onboss:format(mod:SpellName(376208)), notes = {CL.generalNote, CL.castTimerNote, CL.timerNote}, original = {376208, CL.cast:format(mod:SpellName(376208)), CL.onboss:format(mod:SpellName(376208))}}, -- Rewind Timeflow
		[376292] = {376292}, -- Eternity Orb
		[377405] = {377405}, -- Temporal Implosion
		[1330606] = {1330606}, -- Sand Breath
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{376325, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Eternity Zone
		{1333121, soundOnApplied = "alarm", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(1333121))}, -- Buffeted Sand
		{377405, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(377405))}, -- Temporal Implosion
		{1330639, tip = CL.postDebuffNote:format(mod:SpellName(377405))}, -- Time Sink
		{376333, soundOnApplied = "info", tip = CL.debuffWalkIntoObjectNote:format(mod:SpellName(376325))}, -- Temporal Zone
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			376049, -- Wing Buffet
			{376208, "CASTBAR"}, -- Rewind Timeflow
			376292, -- Eternity Orb
			377405, -- Temporal Implosion
			1330606, -- Sand Breath
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		wingBuffetCount = 1
		rewindTimeflowCount = 1
		eternityOrbCount = 1
		temporalImplosionCount = 1
		sandBreathCount = 1
		activeBars = {}
		backupBars = {}
		if self:ShouldShowBars() then
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
		end
	end

	function mod:OnBossDisable()
		for eventID in next, backupBars do
			self:SendMessage("BigWigs_StopBar", nil, nil, eventID)
		end
	end
end

--------------------------------------------------------------------------------
-- Timeline Event Handlers
--

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 1)
	local barInfo
	-- initial: EO 6s->7s, TI 20s, SB 30s, RT 40s
	-- repeating cycle (after RT): WB 25.5s, TI 34s, EO 46s->7s, SB 60s, RT 70s
	if duration == 6 or duration == 7 or duration == 46 then -- Eternity Orb
		barInfo = self:EternityOrbTimeline(eventInfo)
	elseif duration == 20 or duration == 34 then -- Temporal Implosion
		barInfo = self:TemporalImplosionTimeline(eventInfo)
	elseif (not self:IsWiping() and duration == 30) or duration == 60 then -- Sand Breath
		barInfo = self:SandBreathTimeline(eventInfo)
	elseif duration == 40 or duration == 70 then -- Rewind Timeflow
		barInfo = self:RewindTimeflowTimeline(eventInfo)
	elseif duration == 25.5 then -- Wing Buffet
		barInfo = self:WingBuffetTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if barInfo then
		activeBars[eventInfo.id] = barInfo
	end
end

function mod:ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED(_, eventID)
	local barInfo = activeBars[eventID]
	if barInfo then
		local state = C_EncounterTimeline.GetEventState(eventID)
		if state == 0 then -- Active
			self:ResumeBar(barInfo.key, barInfo.msg)
		elseif state == 1 then -- Paused
			self:PauseBar(barInfo.key, barInfo.msg)
		elseif state == 2 then -- Finished
			self:StopBar(barInfo.msg)
			if barInfo.callback then
				barInfo.callback()
			end
			activeBars[eventID] = nil
		elseif state == 3 then -- Canceled
			self:StopBar(barInfo.msg)
			activeBars[eventID] = nil
		end
	elseif backupBars[eventID] then
		local newState = C_EncounterTimeline.GetEventState(eventID)
		if newState == 0 then -- Enum.EncounterTimelineEventState.Active
			self:SendMessage("BigWigs_ResumeBar", nil, nil, eventID)
		elseif newState == 1 then -- Enum.EncounterTimelineEventState.Paused
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventID)
		else -- Canceled / Finished
			self:SendMessage("BigWigs_StopBar", nil, nil, eventID)
		end
	end
end

function mod:ENCOUNTER_TIMELINE_EVENT_REMOVED(_, eventID)
	local barInfo = activeBars[eventID]
	if barInfo then
		self:StopBar(barInfo.msg)
		activeBars[eventID] = nil
	elseif backupBars[eventID] then
		backupBars[eventID] = nil
		self:SendMessage("BigWigs_StopBar", nil, nil, eventID)
	end
end

--------------------------------------------------------------------------------
-- Timeline Ability Handlers
--

function mod:WingBuffetTimeline(eventInfo) -- Wing Buffet
	local barText = CL.count:format(self:GetRename(376049), wingBuffetCount)
	self:CDBar(376049, eventInfo.duration, barText, nil, eventInfo.id)
	wingBuffetCount = wingBuffetCount + 1
	return {
		msg = barText,
		key = 376049,
		callback = function()
			self:Message(376049, "orange", barText)
			self:PlaySound(376049, "alarm")
		end
	}
end

function mod:RewindTimeflowTimeline(eventInfo) -- Rewind Timeflow
	local barText = CL.count:format(self:GetRename(376208), rewindTimeflowCount)
	self:CDBar(376208, eventInfo.duration, barText, nil, eventInfo.id)
	rewindTimeflowCount = rewindTimeflowCount + 1
	return {
		msg = barText,
		key = 376208,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(376208, "green", barText)
			-- 4s cast into a 12s channel
			self:CastBar(376208, 4, 2)
			self:ScheduleCallback(376208, 4, function()
				self:Bar(376208, 12, self:GetRename(376208, 3))
			end)
			self:PlaySound(376208, "long")
		end
	}
end

function mod:EternityOrbTimeline(eventInfo) -- Eternity Orb
	local barText = CL.count:format(self:GetRename(376292), eternityOrbCount)
	self:CDBar(376292, eventInfo.duration, barText, nil, eventInfo.id)
	eternityOrbCount = eternityOrbCount + 1
	return {
		msg = barText,
		key = 376292,
		callback = function()
			self:Message(376292, "yellow", barText)
			self:PlaySound(376292, "info")
		end
	}
end

function mod:TemporalImplosionTimeline(eventInfo) -- Temporal Implosion
	local barText = CL.count:format(self:GetRename(377405), temporalImplosionCount)
	self:CDBar(377405, eventInfo.duration, barText, nil, eventInfo.id)
	temporalImplosionCount = temporalImplosionCount + 1
	return {
		msg = barText,
		key = 377405,
		callback = function()
			self:Message(377405, "red", barText)
			self:PlaySound(377405, "alert")
		end
	}
end

function mod:SandBreathTimeline(eventInfo) -- Sand Breath
	local barText = CL.count:format(self:GetRename(1330606), sandBreathCount)
	self:CDBar(1330606, eventInfo.duration, barText, nil, eventInfo.id)
	sandBreathCount = sandBreathCount + 1
	return {
		msg = barText,
		key = 1330606,
		callback = function()
			self:Message(1330606, "purple", barText)
			self:PlaySound(1330606, "alarm")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- called from trash module
function mod:Warmup()
	self:Bar("warmup", 16.9, CL.active, L.warmup_icon)
end

do
	local prev = 0
	function mod:EternityZoneApplied(args)
		if self:Me(args.destGUID) then
			local t = args.time
			if t - prev > 2 then
				prev = t
				self:PersonalMessage(args.spellId, "underyou")
				self:PlaySound(args.spellId, "underyou")
			end
		end
	end
end

function mod:RewindTimeflow(args)
	self:StopBar(CL.count:format(args.spellName, rewindTimeflowCount))
	self:Message(args.spellId, "green", CL.count:format(args.spellName, rewindTimeflowCount))
	rewindTimeflowCount = rewindTimeflowCount + 1
	self:Bar(args.spellId, 57.1, CL.count:format(args.spellName, rewindTimeflowCount))
	-- extend other timers if needed, 2s cast + 12s channel + .5s delay
	if self:BarTimeLeft(375727) < 14.5 then -- Sand Breath
		self:CDBar(375727, {14.5, 18.2}) -- Sand Breath
		-- Sand Breath always happens before Wing Buffet, and the
		-- soonest Wing Buffet can be after Sand Breath is 3.6s
		if self:BarTimeLeft(CL.count:format(self:SpellName(376049), wingBuffetCount)) < 18.1 then -- Wing Buffet
			self:CDBar(376049, {18.1, 23.1}, CL.count:format(self:SpellName(376049), wingBuffetCount))
		end
	elseif self:BarTimeLeft(CL.count:format(self:SpellName(376049), wingBuffetCount)) < 14.5 then -- Wing Buffet
		self:CDBar(376049, {14.5, 23.1}, CL.count:format(self:SpellName(376049), wingBuffetCount))
	end
	self:PlaySound(args.spellId, "long")
end

function mod:RewindTimeflowOver(args)
	self:Message(args.spellId, "yellow", CL.over:format(args.spellName))
	self:PlaySound(args.spellId, "info")
end

function mod:WingBuffet(args)
	self:StopBar(CL.count:format(args.spellName, wingBuffetCount))
	self:Message(args.spellId, "orange", CL.count:format(args.spellName, wingBuffetCount))
	wingBuffetCount = wingBuffetCount + 1
	-- pull:6.9, 23.0, 27.9, 23.0, 34.0, 23.0, 34.0, 23.0
	if wingBuffetCount == 3 then
		self:CDBar(args.spellId, 27.9, CL.count:format(args.spellName, wingBuffetCount))
	elseif wingBuffetCount % 2 == 0 then
		self:CDBar(args.spellId, 23.0, CL.count:format(args.spellName, wingBuffetCount))
	else
		self:CDBar(args.spellId, 34.0, CL.count:format(args.spellName, wingBuffetCount))
	end
	self:PlaySound(args.spellId, "alarm")
end

do
	local playerList = {}

	function mod:TimeSink(args)
		if self:Normal() then
			-- this event fires on normal but no debuffs go out, ignore it
			return
		end
		playerList = {}
		self:StopBar(CL.count:format(args.spellName, timeSinkCount))
		timeSinkCount = timeSinkCount + 1
		-- pull:6.1, 20.6, 35.2, 23.1, 34.0, 23.1, 34.0
		if timeSinkCount == 2 then
			self:CDBar(377405, 20.6, CL.count:format(args.spellName, timeSinkCount))
		elseif timeSinkCount == 3 then
			self:CDBar(377405, 35.2, CL.count:format(args.spellName, timeSinkCount))
		elseif timeSinkCount % 2 == 0 then
			self:CDBar(377405, 23.1, CL.count:format(args.spellName, timeSinkCount))
		else
			self:CDBar(377405, 34.0, CL.count:format(args.spellName, timeSinkCount))
		end
	end

	function mod:TimeSinkApplied(args)
		playerList[#playerList + 1] = args.destName
		self:TargetsMessage(args.spellId, "red", playerList, 3)
		if self:Me(args.destGUID) then
			self:Say(args.spellId, nil, nil, "Time Sink")
		end
		self:PlaySound(args.spellId, "alert", nil, playerList)
	end
end

function mod:SandBreath(args)
	self:Message(args.spellId, "purple")
	sandBreathCount = sandBreathCount + 1
	-- pull:12.4, 20.6, 20.6, 18.2, 18.3, 20.6, 18.2, 18.2, 20.6, 18.2, 18.2
	if sandBreathCount == 2 or sandBreathCount % 3 == 0 then
		self:CDBar(args.spellId, 20.6)
	else
		self:CDBar(args.spellId, 18.2)
	end
	self:PlaySound(args.spellId, "alarm")
end
