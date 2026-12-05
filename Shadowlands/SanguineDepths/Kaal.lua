--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("General Kaal", 2284, 2407)
if not mod then return end
mod:RegisterEnableMob(
	162133, -- General Kaal (trash)
	162099 -- General Kaal (boss)
)
mod:SetEncounterID(2363)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local piercingBlurCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{323845, "SAY"}, -- Wicked Rush
		323821, -- Piercing Blur
		{322903, "CASTBAR"}, -- Gloom Squall
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_SUCCESS", "WickedRush", 323845)
	self:Log("SPELL_AURA_APPLIED", "WickedRushApplied", 323845)
	self:Log("SPELL_CAST_SUCCESS", "PiercingBlurStart", 323821)
	self:Log("SPELL_CAST_SUCCESS", "PiercingBlur", 323810)
	self:Log("SPELL_CAST_START", "GloomSquall", 322903, 324103)
end

function mod:OnEngage()
	piercingBlurCount = 1
	self:Bar(323845, 5.2) -- Wicked Rush
	self:Bar(323821, 16.7) -- Piercing Blur
	self:Bar(322903, 35.3) -- Gloom Squall
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local wickedRushCount = 1
local gloomSquallCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1321573] = {1321573, CL.you:format(mod:SpellName(1321573)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1321573, CL.you:format(mod:SpellName(1321573))}}, -- Wicked Rush
		[323821] = {323821}, -- Piercing Blur
		[322895] = {322895, CL.cast:format(mod:SpellName(322895)), notes = {CL.generalNote, CL.castTimerNote}, original = false}, -- Gloom Squall
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{323845, tip = CL.debuffTargetedNote:format(mod:SpellName(323845))}, -- Wicked Rush
		{331415, soundOnAppliedDose = "none", tip = CL.debuffDotAfterCastNote:format(mod:SpellName(323845))}, -- Wicked Rush
		{326790}, -- Radiant Recharge
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1321573, -- Wicked Rush
			323821, -- Piercing Blur
			{322895, "CASTBAR", "CASTBAR_COUNTDOWN"}, -- Gloom Squall
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		wickedRushCount = 1
		piercingBlurCount = 1
		gloomSquallCount = 1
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
	-- initial: WR 7s, PB 17s, GS 33s
	-- repeating cycle: WR 14s, PB 25s, GS 42s
	if duration == 7 or duration == 14 then -- Wicked Rush
		barInfo = self:WickedRushTimeline(eventInfo)
	elseif duration == 17 or duration == 25 then -- Piercing Blur
		barInfo = self:PiercingBlurTimeline(eventInfo)
	elseif duration == 33 or duration == 42 then -- Gloom Squall
		barInfo = self:GloomSquallTimeline(eventInfo)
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

function mod:WickedRushTimeline(eventInfo) -- Wicked Rush
	local barText = CL.count:format(self:GetRename(1321573), wickedRushCount)
	self:CDBar(1321573, eventInfo.duration, barText, nil, eventInfo.id)
	wickedRushCount = wickedRushCount + 1
	return {
		msg = barText,
		key = 1321573,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1321573, 1, false, self:GetRename(1321573, 2))
			self:Message(1321573, "yellow", barText)
			self:PlaySound(1321573, "alert")
		end
	}
end

function mod:PiercingBlurTimeline(eventInfo) -- Piercing Blur
	local barText = CL.count:format(self:GetRename(323821), piercingBlurCount)
	self:CDBar(323821, eventInfo.duration, barText, nil, eventInfo.id)
	piercingBlurCount = piercingBlurCount + 1
	return {
		msg = barText,
		key = 323821,
		callback = function()
			self:Message(323821, "orange", barText)
			self:PlaySound(323821, "alarm")
		end
	}
end

function mod:GloomSquallTimeline(eventInfo) -- Gloom Squall
	local barText = CL.count:format(self:GetRename(322895), gloomSquallCount)
	self:CDBar(322895, eventInfo.duration, barText, nil, eventInfo.id)
	gloomSquallCount = gloomSquallCount + 1
	return {
		msg = barText,
		key = 322895,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(322895, "red", barText)
			self:CastBar(322895, 5, 2)
			self:PlaySound(322895, "warning")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Gauntlet

-- called from trash module
function mod:KaalGauntletEngage()
	self:Bar(322903, 35) -- Gloom Squall
end

-- called from trash module
function mod:KaalGauntletRetreat()
	self:StopBar(322903) -- Gloom Squall
end

-- Boss Fight

local function getGloomSquallDelayedTimer(time, duration)
	-- Some casts are delayed if the cast or the subsequent effects would overlap with gloom squall
	local gloomSquallCastTime = 5.5 -- 4 sec cast time, then she waits 1.5 sec before doing anything else
	local gloomSquallTimeLeft = mod:BarTimeLeft(322903)
	if gloomSquallTimeLeft < time + duration then
		return math.max(gloomSquallTimeLeft + gloomSquallCastTime, time)
	end
	return time
end

function mod:WickedRush(args)
	self:Bar(args.spellId, getGloomSquallDelayedTimer(15.8, 5))
end

do
	local playerList = mod:NewTargetList()
	function mod:WickedRushApplied(args)
		playerList[#playerList+1] = args.destName
		self:TargetsMessageOld(args.spellId, "yellow", playerList, 2)
		if self:Me(args.destGUID) then
			self:Say(args.spellId, nil, nil, "Wicked Rush")
		end
		self:PlaySound(args.spellId, "alert", nil, playerList)
	end
end

function mod:PiercingBlurStart(args)
	piercingBlurCount = 1
	self:Message(args.spellId, "orange")
	self:Bar(args.spellId, getGloomSquallDelayedTimer(17, 6.6))
	self:Bar(args.spellId, 4.2, CL.count:format(args.spellName, piercingBlurCount))
	self:PlaySound(args.spellId, "alarm")
end

function mod:PiercingBlur(args)
	piercingBlurCount = piercingBlurCount + 1
	if piercingBlurCount <= 3 then
		self:Bar(323821, 1.2, CL.count:format(args.spellName, piercingBlurCount))
	end
end

function mod:GloomSquall(args)
	local isGauntletVersion = args.spellId == 324103
	self:Message(322903, "red", CL.casting:format(args.spellName))
	self:Bar(322903, isGauntletVersion and 40 or 38.9)
	self:CastBar(322903, 4)
	self:PlaySound(322903, "warning")
end
