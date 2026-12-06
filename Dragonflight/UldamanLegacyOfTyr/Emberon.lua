--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Emberon", 2451, 2476)
if not mod then return end
mod:RegisterEnableMob(184422) -- Emberon
mod:SetEncounterID(2558)
mod:SetRespawnTime(30)
mod:SetStage(1)

--------------------------------------------------------------------------------
-- Locals
--

local purgingFlamesDisabled = false
local purgingFlamesActive = false
local unstableEmbersRemaining = 3
local searingClapRemaining = 2
local nextUnstableEmbers = 0
local nextSearingClap = 0

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{368990, "CASTBAR"}, -- Purging Flames
		369043, -- Infusion
		369038, -- Titanic Ward
		369110, -- Unstable Embers
		369061, -- Searing Clap
	}, nil, {
		[369043] = CL.adds,
	}
end

function mod:OnBossEnable()
	self:RegisterUnitEvent("UNIT_HEALTH", nil, "boss1")
	self:Log("SPELL_CAST_SUCCESS", "PurgingFlamesPrecast", 369022)
	self:Log("SPELL_CAST_START", "PurgingFlames", 368990)
	self:Log("SPELL_CAST_SUCCESS", "HeatEngine", 369026)
	self:Log("SPELL_AURA_REMOVED", "PurgingFlamesRemoved", 368990)
	self:Log("SPELL_AURA_REMOVED", "SacredBarrierRemoved", 369031)
	self:Log("SPELL_AURA_APPLIED", "InfusionApplied", 369043)
	self:Log("SPELL_AURA_REMOVED", "InfusionRemoved", 369043)
	self:Log("SPELL_CAST_START", "UnstableEmbers", 369110)
	self:Log("SPELL_CAST_START", "SearingClap", 369061)
end

function mod:OnEngage()
	purgingFlamesDisabled = false
	purgingFlamesActive = false
	unstableEmbersRemaining = 3
	searingClapRemaining = 2
	nextUnstableEmbers = 0
	nextSearingClap = 0
	self:SetStage(1)
	self:CDBar(369061, 4.5) -- Searing Clap
	self:CDBar(369110, 12.1) -- Unstable Embers
	-- 35s energy gain + ~3.5s delay
	self:CDBar(368990, 38.5) -- Purging Flames
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local purgingFlamesCount = 1
local heatEngineCount = 1
local searingClapCount = 1
local scorchingEmbersCount = 1
local nextEncounterWarning = nil
local nextEncounterWarningTime
local resumingBars = 0
local canceledElapsed = nil
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[368990] = {368990, CL.over:format(mod:SpellName(368990)), notes = {CL.generalNote, CL.messageCastOverNote}, original = {368990, CL.over:format(mod:SpellName(368990))}}, -- Purging Flames
		[369061] = {369061, CL.you:format(mod:SpellName(369061)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {369061, CL.you:format(mod:SpellName(369061))}}, -- Searing Clap
		[1330252] = {1330252, CL.you:format(mod:SpellName(1330252)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1330252, CL.you:format(mod:SpellName(1330252))}}, -- Scorching Embers
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{369006, tip = CL.debuffTankAfterCastNote:format(mod:SpellName(369061))}, -- Searing Clap
		{369110, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1330252))}, -- Scorching Embers
		{369052, soundOnApplied = "alarm", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(369052))}, -- Traveling Flames
		{368996, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Purging Flames
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			368990, -- Purging Flames
			369061, -- Searing Clap
			1330252, -- Scorching Embers
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		self:SetStage(1)
		purgingFlamesCount = 1
		heatEngineCount = 1
		searingClapCount = 1
		scorchingEmbersCount = 1
		nextEncounterWarning = nil
		nextEncounterWarningTime = nil
		resumingBars = 0
		canceledElapsed = nil
		activeBars = {}
		backupBars = {}
		if self:ShouldShowBars() then
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
			self:SendMessage("BigWigs_BlockBlizzMessages")
			self:RegisterEvent("ENCOUNTER_WARNING")
		end
	end

	function mod:OnBossDisable()
		self:SendMessage("BigWigs_AllowBlizzMessages")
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
	local duration
	if resumingBars > 0 then
		resumingBars = resumingBars - 1
		-- bars are recreated with their time remaining when canceled + 6s.
		-- when resuming bars, recalculate their original duration for matching.
		duration = self:RoundNumber(eventInfo.duration + canceledElapsed - 6, 0)
	else
		duration = self:RoundNumber(eventInfo.duration, 0)
	end
	local barInfo
	-- initial: SC 8s, SE 18s
	-- repeating cycle: SC 13s, SE 23s
	-- SE and SC are always added together as a pair.
	if duration == 8 or duration == 13 then -- Searing Clap
		barInfo = self:SearingClapTimeline(eventInfo)
	elseif duration == 18 or duration == 23 then -- Scorching Embers
		barInfo = self:ScorchingEmbersTimeline(eventInfo)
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
			nextEncounterWarning = barInfo.key
			nextEncounterWarningTime = GetTime()
			if barInfo.callback then
				barInfo.callback()
			end
			activeBars[eventID] = nil
		elseif state == 3 then -- Canceled
			self:StopBar(barInfo.msg)
			canceledElapsed = barInfo.duration - (barInfo.expirationTime - GetTime())
			resumingBars = resumingBars + 1
			if barInfo.cancelCallback then
				barInfo.cancelCallback()
			end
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

function mod:ENCOUNTER_WARNING(_, info)
	if info.severity == 1 then -- Searing Clap or Scorching Embers
		if nextEncounterWarning and GetTime() - nextEncounterWarningTime > 5 then
			nextEncounterWarning = nil
		end
		if nextEncounterWarning == 369061 then -- Searing Clap
			self:PersonalMessage(369061, false, self:GetRename(369061, 2))
		elseif nextEncounterWarning == 1330252 then -- Scorching Embers
			self:PersonalMessage(1330252, false, self:GetRename(1330252, 2))
		end
		nextEncounterWarning = nil
	elseif info.severity == 2 then -- Purging Flames or Inferno Barrier
		-- PF and IB always come in pairs, PF first
		if purgingFlamesCount <= heatEngineCount then -- Emberon prepares to cast [Purging Flames]!
			-- cast at 67% and 33% health
			self:SetStage(2)
			local percent = purgingFlamesCount == 1 and 67 or 33
			self:Message(368990, "cyan", CL.percent:format(percent, self:GetRename(368990))) -- Purging Flames
			purgingFlamesCount = purgingFlamesCount + 1
			self:PlaySound(368990, "long")
		else -- Emberon extinguishes its [Inferno Barrier]!
			-- cast when all adds are dead
			self:SetStage(1)
			self:Message(368990, "green", self:GetRename(368990, 2)) -- Purging Flames over
			heatEngineCount = heatEngineCount + 1
			self:PlaySound(368990, "info")
		end
	end
end

function mod:SearingClapTimeline(eventInfo) -- Searing Clap
	local barText = CL.count:format(self:GetRename(369061), searingClapCount)
	self:CDBar(369061, eventInfo.duration, barText, nil, eventInfo.id)
	searingClapCount = searingClapCount + 1
	return {
		msg = barText,
		key = 369061,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		callback = function()
			self:Message(369061, "purple", barText)
			self:PlaySound(369061, "alarm")
		end,
		cancelCallback = function()
			searingClapCount = searingClapCount - 1
		end
	}
end

function mod:ScorchingEmbersTimeline(eventInfo) -- Scorching Embers
	local barText = CL.count:format(self:GetRename(1330252), scorchingEmbersCount)
	self:CDBar(1330252, eventInfo.duration, barText, nil, eventInfo.id)
	scorchingEmbersCount = scorchingEmbersCount + 1
	return {
		msg = barText,
		key = 1330252,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		callback = function()
			self:Message(1330252, "orange", barText)
			self:PlaySound(1330252, "alert")
		end,
		cancelCallback = function()
			scorchingEmbersCount = scorchingEmbersCount - 1
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:UNIT_HEALTH(event, unit)
	-- Emberon won't cast Purging Flames below 10%, but he also resumes
	-- casting his other abilities which are normally limited.
	if self:GetHealth(unit) < 10 then
		purgingFlamesDisabled = true
		self:UnregisterUnitEvent(event, unit)
		self:StopBar(368990) -- Purging Flames
		-- resume timers for Unstable Embers and Searing Clap
		local t = GetTime()
		local unstableEmbersTimer = nextUnstableEmbers - t
		if unstableEmbersTimer > 0 then
			self:CDBar(369110, {unstableEmbersTimer, 11.7}) -- Unstable Embers
		end
		local searingClapTimer = nextSearingClap - t
		if searingClapTimer > 0 then
			self:CDBar(369061, {searingClapTimer, 23.0}) -- Searing Clap
		end
	end
end

function mod:PurgingFlamesPrecast(args)
	-- this is cast when the boss runs to the center, we can clean up extra
	-- timers for skipped abilities a little early
	nextUnstableEmbers = 0
	nextSearingClap = 0
	self:StopBar(369110) -- Unstable Embers
	self:StopBar(369061) -- Searing Clap
end

function mod:PurgingFlames(args)
	purgingFlamesActive = true
	self:SetStage(2)
	self:StopBar(args.spellId)
	self:Message(args.spellId, "cyan")
	if self:Normal() then
		-- Normal has a fixed cast time instead of needing to kill adds to end the stage
		self:CastBar(args.spellId, 24.3)
	end
	self:PlaySound(args.spellId, "long")
end

function mod:HeatEngine(args)
	self:Message(369038, "green", CL.removed:format(self:SpellName(369038))) -- Titanic Ward
	self:PlaySound(369038, "info")
end

function mod:PurgingFlamesRemoved()
	purgingFlamesActive = false
end

function mod:SacredBarrierRemoved()
	if self:Normal() then
		self:StopBar(CL.cast:format(self:SpellName(368990))) -- Purging Flames
	end
	self:SetStage(1)
	if self:Mythic() then
		unstableEmbersRemaining = 3 -- usually 2, rarely 3
		searingClapRemaining = 2
		self:CDBar(369061, 5.9) -- Searing Clap
		self:CDBar(369110, 13.3) -- Unstable Embers
	else
		unstableEmbersRemaining = 4 -- usually 3, rarely 4
		searingClapRemaining = 2
		self:CDBar(369110, 1.2) -- Unstable Embers
		self:CDBar(369061, 5.4) -- Searing Clap
	end
	if not purgingFlamesDisabled then
		-- 35s energy gain + ~2.7s delay
		self:CDBar(368990, 37.7) -- Purging Flames
	end
	self:Message(368990, "cyan", CL.over:format(self:SpellName(368990))) -- Purging Flames over
	self:PlaySound(368990, "long")
end

do
	local addsKilled = 0

	function mod:InfusionApplied(args)
		addsKilled = 0
	end

	function mod:InfusionRemoved(args)
		if not purgingFlamesActive then
			-- avoid spamming alerts on a Stage 2 wipe
			return
		end
		addsKilled = addsKilled + 1
		if addsKilled ~= 4 then
			self:Message(args.spellId, "green", CL.add_killed:format(addsKilled, 4))
			self:PlaySound(args.spellId, "info")
		end
	end
end

function mod:UnstableEmbers(args)
	self:Message(args.spellId, "orange")
	unstableEmbersRemaining = unstableEmbersRemaining - 1
	if purgingFlamesDisabled or unstableEmbersRemaining > 0 then
		self:CDBar(args.spellId, 11.7)
	else
		nextUnstableEmbers = GetTime() + 11.7
		self:StopBar(args.spellId)
	end
	self:PlaySound(args.spellId, "alert")
end

function mod:SearingClap(args)
	self:Message(args.spellId, "purple")
	searingClapRemaining = searingClapRemaining - 1
	if purgingFlamesDisabled or searingClapRemaining > 0 then
		self:CDBar(args.spellId, 23.0)
	else
		nextSearingClap = GetTime() + 23.0
		self:StopBar(args.spellId)
	end
	self:PlaySound(args.spellId, "alarm")
end
