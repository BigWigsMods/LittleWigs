
--------------------------------------------------------------------------------
-- Module declaration
--

local mod, CL = BigWigs:NewBoss("Ozruk", 725, 112)
if not mod then return end
mod:RegisterEnableMob(42188)
mod:SetEncounterID(1058)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		78939, -- Elementium Bulwark
		78903, -- Ground Slam
		78807, -- Shatter
		80467, -- Enrage
		92426, -- Paralyze
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_AURA_APPLIED", "ElementiumBulwark", 78939)
	self:Log("SPELL_AURA_REMOVED", "ElementiumBulwarkRemoved", 78939)
	self:Log("SPELL_AURA_APPLIED", "Enrage", 80467)
	self:Log("SPELL_CAST_START", "Paralyze", 92426)
	self:Log("SPELL_CAST_START", "Shatter", 78807)
	self:Log("SPELL_CAST_START", "GroundSlam", 78903)

	self:RegisterUnitEvent("UNIT_HEALTH", nil, "boss1")
end

function mod:OnEngage()
	self:Bar(78807, 20) -- Shatter
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local petrifyingAuraCount = 1
local tectonicStompCount = 1
local shatteringSlamCount = 1
local elementiumBulwarkCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1230565] = {1230565}, -- Petrifying Aura
		[1323957] = {1323957}, -- Tectonic Stomp
		[1324942] = {1324942}, -- Shattering Slam
		[1323840] = {1323840, CL.cast:format(mod:SpellName(1323840)), CL.onboss:format(mod:SpellName(1323840)), notes = {CL.generalNote, CL.castTimerNote, CL.timerNote}, original = {1323840, CL.cast:format(mod:SpellName(1323840)), CL.onboss:format(mod:SpellName(1323840))}}, -- Elementium Bulwark
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1230565, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1230565))}, -- Petrifying Aura
		{1230566, tip = CL.debuffPossibleAfterCastNote:format(mod:SpellName(1230566))}, -- Petrification
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1230565, -- Petrifying Aura
			1323957, -- Tectonic Stomp
			1324942, -- Shattering Slam
			{1323840, "CASTBAR"}, -- Elementium Bulwark
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		petrifyingAuraCount = 1
		tectonicStompCount = 1
		shatteringSlamCount = 1
		elementiumBulwarkCount = 1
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
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	-- repeating cycle (51s): PA 5s, TS 10->14s, SS 20s, EB 32s
	if duration == 5 then -- Petrifying Aura
		barInfo = self:PetrifyingAuraTimeline(eventInfo)
	elseif duration == 10 or duration == 14 then -- Tectonic Stomp
		barInfo = self:TectonicStompTimeline(eventInfo)
	elseif duration == 20 then -- Shattering Slam
		barInfo = self:ShatteringSlamTimeline(eventInfo)
	elseif duration == 32 then -- Elementium Bulwark
		barInfo = self:ElementiumBulwarkTimeline(eventInfo)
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

function mod:PetrifyingAuraTimeline(eventInfo) -- Petrifying Aura
	local barText = CL.count:format(self:GetRename(1230565), petrifyingAuraCount)
	self:CDBar(1230565, eventInfo.duration, barText, nil, eventInfo.id)
	petrifyingAuraCount = petrifyingAuraCount + 1
	return {
		msg = barText,
		key = 1230565,
		callback = function()
			self:Message(1230565, "red", barText)
			self:PlaySound(1230565, "info")
		end
	}
end

function mod:TectonicStompTimeline(eventInfo) -- Tectonic Stomp
	local barText = CL.count:format(self:GetRename(1323957), tectonicStompCount)
	self:CDBar(1323957, eventInfo.duration, barText, nil, eventInfo.id)
	tectonicStompCount = tectonicStompCount + 1
	return {
		msg = barText,
		key = 1323957,
		callback = function()
			self:Message(1323957, "purple", barText)
			self:PlaySound(1323957, "alarm")
		end
	}
end

function mod:ShatteringSlamTimeline(eventInfo) -- Shattering Slam
	local barText = CL.count:format(self:GetRename(1324942), shatteringSlamCount)
	self:CDBar(1324942, eventInfo.duration, barText, nil, eventInfo.id)
	shatteringSlamCount = shatteringSlamCount + 1
	return {
		msg = barText,
		key = 1324942,
		callback = function()
			self:Message(1324942, "orange", barText)
			self:PlaySound(1324942, "alert")
		end
	}
end

function mod:ElementiumBulwarkTimeline(eventInfo) -- Elementium Bulwark
	local barText = CL.count:format(self:GetRename(1323840), elementiumBulwarkCount)
	self:CDBar(1323840, eventInfo.duration, barText, nil, eventInfo.id)
	elementiumBulwarkCount = elementiumBulwarkCount + 1
	return {
		msg = barText,
		key = 1323840,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1323840, "yellow", barText)
			self:CastBar(1323840, 2, 2)
			self:ScheduleTimer(function()
				self:Bar(1323840, 15, self:GetRename(1323840, 3))
			end, 2)
			self:PlaySound(1323840, "warning")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:ElementiumBulwark(args)
	if self:MobId(args.destGUID) == 42188 then -- we only warn if the boss gains it, not a mage spell stealing
		self:MessageOld(args.spellId, "red", "alarm")
		self:Bar(args.spellId, 10)
	end
end

function mod:ElementiumBulwarkRemoved(args)
	self:StopBar(args.spellName)
end

function mod:UNIT_HEALTH(event, unit)
	local hp = self:GetHealth(unit)
	if hp < 27 then
		self:UnregisterUnitEvent(event, unit)
		self:MessageOld(80467, "yellow", nil, CL.soon:format(self:SpellName(80467)), false)
	end
end

function mod:Enrage(args)
	self:MessageOld(args.spellId, "yellow")
end

function mod:Paralyze(args)
	self:MessageOld(args.spellId, "red", "alert", CL.other:format(args.spellName, CL.soon:format(self:SpellName(78807))))
end

function mod:Shatter(args)
	self:Bar(args.spellId, 3, CL.cast:format(args.spellName))
	self:Bar(args.spellId, 20)
end

function mod:GroundSlam(args)
	self:MessageOld(args.spellId, "orange", "alarm", CL.casting:format(args.spellName))
	self:Bar(args.spellId, 3, CL.cast:format(args.spellName))
end
