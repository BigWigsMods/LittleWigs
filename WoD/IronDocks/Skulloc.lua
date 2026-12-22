--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Skulloc", 1195, 1238)
if not mod then return end
mod:RegisterEnableMob(83612, 83613, 83616) -- Skulloc, Koramar, Zoggosh
mod:SetEncounterID(1754)
mod:SetRespawnTime(33)

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		168227, -- Gronn Smash
		{168929, "FLASH"}, -- Cannon Barrage
		168965, -- Berserker Leap
		168348, -- Rapid Fire
	}, {
		[168227] = -10747, -- Skulloc
		[168965] = -10425, -- Koramar
		[168348] = -10429, -- Zoggosh
	}
end

function mod:OnBossEnable()
	-- Skulloc
	self:Log("SPELL_CAST_START", "GronnSmash", 168227)
	self:Log("SPELL_CAST_START", "CannonBarrage", 168929)
	self:Log("SPELL_CAST_SUCCESS", "EncounterEvent", 181089) -- Cannon Barrage ends
	self:Death("SkullocDeath", 83612)

	-- Koramar
	self:Log("SPELL_AURA_APPLIED", "BerserkerLeap", 168965)
	self:Death("KoramarDeath", 83613)

	-- Zoggosh
	self:Log("SPELL_AURA_APPLIED", "RapidFire", 168398)
end

function mod:OnEngage()
	self:Bar(168227, 30) -- Gronn Smash
	self:CDBar(168965, 8.4) -- Berserker Leap
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local riveCount = 1
local crushingSlamCount = 1
local cannonBarrageCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1322510] = {1322510}, -- Focused Fire
		[1322566] = {1322566}, -- Rive
		[1327396] = {1327396}, -- Crushing Slam
		[168927] = {168927, CL.over:format(mod:SpellName(168927)), notes = {CL.generalNote, CL.messageCastOverNote}, original = {168927, CL.over:format(mod:SpellName(168927))}}, -- Cannon Barrage
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1322510, tip = CL.preDebuffNote}, -- Focused Fire
		{168398, tip = CL.debuffTargetedNote:format(mod:SpellName(168398))}, -- Focused Fire
		{1322566, tip = CL.debuffTankAfterCastNote:format(mod:SpellName(1322566))}, -- Rive
		{168227, tip = CL.debuffGroupAfterCastNote:format(mod:SpellName(168227))}, -- Gronn Smash
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1322510, -- Focused Fire
			1322566, -- Rive
			1327396, -- Crushing Slam
			168927, -- Cannon Barrage
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		riveCount = 1
		crushingSlamCount = 1
		cannonBarrageCount = 1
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
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	-- repeating cycle: RS 4->33s, CS 8->23->44s, CB 68s
	if duration == 4 or duration == 33 then -- Rive
		barInfo = self:RiveTimeline(eventInfo)
	elseif duration == 8 or duration == 23 or duration == 44 then -- Crushing Slam
		barInfo = self:CrushingSlamTimeline(eventInfo)
	elseif duration == 68 then -- Cannon Barrage
		barInfo = self:CannonBarrageTimeline(eventInfo)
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

function mod:ENCOUNTER_WARNING(_, info)
	if info.severity == 1 and info.targetName then -- Focused Fire
		self:PersonalMessage(1322510)
		self:PlaySound(1322510, "info")
	end
end

function mod:RiveTimeline(eventInfo) -- Rive
	local barText = CL.count:format(self:GetRename(1322566), riveCount)
	self:CDBar(1322566, eventInfo.duration, barText, nil, eventInfo.id)
	riveCount = riveCount + 1
	return {
		msg = barText,
		key = 1322566,
		callback = function()
			self:Message(1322566, "purple", barText)
			self:PlaySound(1322566, "alert")
		end
	}
end

function mod:CrushingSlamTimeline(eventInfo) -- Crushing Slam
	local barText = CL.count:format(self:GetRename(1327396), crushingSlamCount)
	self:CDBar(1327396, eventInfo.duration, barText, nil, eventInfo.id)
	crushingSlamCount = crushingSlamCount + 1
	return {
		msg = barText,
		key = 1327396,
		callback = function()
			self:Message(1327396, "orange", barText)
			self:PlaySound(1327396, "alarm")
		end
	}
end

function mod:CannonBarrageTimeline(eventInfo) -- Cannon Barrage
	local barText = CL.count:format(self:GetRename(168927), cannonBarrageCount)
	self:CDBar(168927, eventInfo.duration, barText, nil, eventInfo.id)
	cannonBarrageCount = cannonBarrageCount + 1
	if cannonBarrageCount > 2 then
		self:Message(168927, "green", self:GetRename(168927, 2)) -- Cannon Barrage over
		self:PlaySound(168927, "info")
	end
	return {
		msg = barText,
		key = 168927,
		callback = function()
			self:Message(168927, "cyan", barText)
			self:PlaySound(168927, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Skulloc

function mod:GronnSmash(args)
	self:Message(args.spellId, "orange")
	self:StopBar(168965) -- Berserker Leap
	self:StopBar(168348) -- Rapid Fire
	self:PlaySound(args.spellId, "long")
end

function mod:CannonBarrage(args)
	self:Message(args.spellId, "yellow")
	self:Flash(args.spellId)
	self:PlaySound(args.spellId, "alert")
end

function mod:EncounterEvent() -- Cannon Barrage ends
	self:Message(168929, "green", CL.over:format(self:SpellName(168929)))
	self:Bar(168227, 40.7) -- Gronn Smash
	self:PlaySound(168929, "info")
end

function mod:SkullocDeath()
	self:StopBar(168227) -- Gronn Smash
end

-- Koramar

function mod:BerserkerLeap(args)
	self:Message(args.spellId, "orange")
	self:CDBar(args.spellId, 19.5)
	self:PlaySound(args.spellId, "alert")
end

function mod:KoramarDeath()
	self:StopBar(168965) -- Berserker Leap
	self:StopBar(168348) -- Rapid Fire
end

-- Zoggosh

function mod:RapidFire(args)
	local isOnMe = self:Me(args.destGUID)
	self:TargetMessage(168348, "red", args.destName)
	self:Bar(168348, 12.2)
	self:PlaySound(168348, isOnMe and "warning" or "alert", nil, args.destName)
end
