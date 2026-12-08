
--------------------------------------------------------------------------------
-- Module declaration
--

local mod, CL = BigWigs:NewBoss("Corborus", 725, 110)
if not mod then return end
mod:RegisterEnableMob(43438)
mod:SetEncounterID(1056)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	burrow = "Burrow/emerge",
	burrow_desc = "Warn when Corborus burrows or emerges.",
	burrow_message = "Corborus burrows!",
	burrow_warning = "Burrow in 5 sec!",
	emerge_message = "Corborus emerges!",
	emerge_warning = "Emerge in 5 sec!",
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		"burrow",
		{86881, "FLASH"}, -- Crystal Barrage
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_AURA_APPLIED", "Barrage", 81634, 81637, 81638, 86881, 92012) -- XXX do we need all this?
end

function mod:OnEngage()
	self:Bar("burrow", 30, L.burrow_message, "ABILITY_HUNTER_PET_WORM")
	self:DelayedMessage("burrow", 25, "yellow", L.burrow_warning)
	self:ScheduleTimer("Burrow", 30)
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local rockBlastCount = 1
local tailSwipeCount = 1
local burrowCount = 1
local quakeCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1228449] = {1228449, CL.you:format(mod:SpellName(1228449)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1228449, CL.you:format(mod:SpellName(1228449))}}, -- Rock Blast
		[1326174] = {1326174}, -- Tail Swipe
		[1229316] = {1229316}, -- Burrow
		[1229342] = {1229342}, -- Quake
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1228449, tip = CL.debuffTargetedNote:format(mod:SpellName(1228449))}, -- Rock Blast
		{1229329, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Sink Hole
		{80028, header = 42845, soundOnAppliedDose = "none", tip = CL.debuffDotAfterCastNote:format(mod:SpellName(80028))}, -- Shattering Bite (Rock Borer)
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1228449, -- Rock Blast
			1326174, -- Tail Swipe
			1229316, -- Burrow
			1229342, -- Quake
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		rockBlastCount = 1
		tailSwipeCount = 1
		burrowCount = 1
		quakeCount = 1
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
	-- repeating cycle: RB 5->38s, TS 15->23s, Bu 25s, Qu 58s
	if duration == 5 or duration == 38 then -- Rock Blast
		barInfo = self:RockBlastTimeline(eventInfo)
	elseif duration == 15 or duration == 23 then -- Tail Swipe
		barInfo = self:TailSwipeTimeline(eventInfo)
	elseif duration == 25 then -- Burrow
		barInfo = self:BurrowTimeline(eventInfo)
	elseif duration == 58 then -- Quake
		barInfo = self:QuakeTimeline(eventInfo)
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

function mod:RockBlastTimeline(eventInfo) -- Rock Blast
	local barText = CL.count:format(self:GetRename(1228449), rockBlastCount)
	self:CDBar(1228449, eventInfo.duration, barText, nil, eventInfo.id)
	rockBlastCount = rockBlastCount + 1
	return {
		msg = barText,
		key = 1228449,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1228449, 1, false, self:GetRename(1228449, 2))
			self:Message(1228449, "red", barText)
			self:PlaySound(1228449, "alarm")
		end
	}
end

function mod:TailSwipeTimeline(eventInfo) -- Tail Swipe
	local barText = CL.count:format(self:GetRename(1326174), tailSwipeCount)
	self:CDBar(1326174, eventInfo.duration, barText, nil, eventInfo.id)
	tailSwipeCount = tailSwipeCount + 1
	return {
		msg = barText,
		key = 1326174,
		callback = function()
			self:Message(1326174, "purple", barText)
			self:PlaySound(1326174, "alert")
		end
	}
end

function mod:BurrowTimeline(eventInfo) -- Burrow
	local barText = CL.count:format(self:GetRename(1229316), burrowCount)
	self:CDBar(1229316, eventInfo.duration, barText, nil, eventInfo.id)
	burrowCount = burrowCount + 1
	return {
		msg = barText,
		key = 1229316,
		callback = function()
			self:Message(1229316, "orange", barText)
			self:PlaySound(1229316, "alarm")
		end
	}
end

function mod:QuakeTimeline(eventInfo) -- Quake
	local barText = CL.count:format(self:GetRename(1229342), quakeCount)
	self:CDBar(1229342, eventInfo.duration, barText, nil, eventInfo.id)
	quakeCount = quakeCount + 1
	return {
		msg = barText,
		key = 1229342,
		callback = function()
			self:Message(1229342, "yellow", barText)
			self:PlaySound(1229342, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:Burrow()
	self:MessageOld("burrow", "red", "info", L.burrow_message, "ABILITY_HUNTER_PET_WORM")
	self:Bar("burrow", 25, L.emerge_message, "ABILITY_HUNTER_PET_WORM")
	self:DelayedMessage("burrow", 20, "yellow", L.emerge_warning)
	self:ScheduleTimer("Emerge", 25)
end

function mod:Emerge()
	self:MessageOld("burrow", "red", "info", L.emerge_message, "ABILITY_HUNTER_PET_WORM")
	self:Bar("burrow", 90, L.burrow_message, "ABILITY_HUNTER_PET_WORM")
	self:DelayedMessage("burrow", 85, "yellow", L.burrow_warning)
	self:ScheduleTimer("Burrow", 90) --guesstimate
end

function mod:Barrage(args)
	if self:Me(args.destGUID) then
		self:TargetMessageOld(86881, args.destName, "blue", "alarm")
		self:Flash(86881)
	end
end
