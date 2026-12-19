if not BigWigsLoader.isNext then return end -- XXX 12.2
--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Astalor's Anguish", 3153)
if not mod then return end
mod:SetEncounterID({3627, 3683}) -- Tier 8, Tier 11
mod:SetAllowWin(true)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	astalorsAnguish = "Astalor's Anguish",
})
mod.displayName = L.astalorsAnguish

--------------------------------------------------------------------------------
-- Locals
--

local overwhelmingAnguishCount = 1
local miseryCount = 1
local anguishSpikeCount = 1
local tormentCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

mod:SetRenames({
	[1319794] = {1319794}, -- Overwhelming Anguish
	[1315394] = {1315394}, -- Misery
	[1329525] = {1329525}, -- Anguish Spike
	[1318626] = {1318626}, -- Torment
})

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	{1315537, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Seeping Gore
	{1329525, tip = CL.debuffTargetedNote:format(mod:SpellName(1329525))}, -- Anguish Spike
	{1329545, tip = CL.debuffUnderYouNote}, -- Anguish Spike
	{1328536, tip = CL.debuffFailureGroupSoakNote:format(mod:SpellName(1318626))}, -- Torment
	{1323251, header = 274014}, -- Erasure (Magister's Memory)
	{1323322, header = 277293, tip = CL.debuffTargetedNote:format(mod:SpellName(1323322))}, -- Echo of Coercion (Echo of Coercion)
	{1323333, tip = CL.debuffFailureNote}, -- Echo of Coercion (Echo of Coercion)
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		1319794, -- Overwhelming Anguish
		1315394, -- Misery
		1329525, -- Anguish Spike
		1318626, -- Torment
	}
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	overwhelmingAnguishCount = 1
	miseryCount = 1
	anguishSpikeCount = 1
	tormentCount = 1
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

--------------------------------------------------------------------------------
-- Timeline Event Handlers
--

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	-- repeating cycle: OA 8s->30s, Mi 10s->26s, AS 15s->20s, To 60s
	if duration == 8 or (not self:IsWiping() and duration == 30) then -- Overwhelming Anguish
		barInfo = self:OverwhelmingAnguishTimeline(eventInfo)
	elseif duration == 10 or duration == 26 then -- Misery
		barInfo = self:MiseryTimeline(eventInfo)
	elseif duration == 15 or duration == 20 then -- Anguish Spike (Tank only)
		barInfo = self:AnguishSpikeTimeline(eventInfo)
	elseif duration == 60 then -- Torment
		barInfo = self:TormentTimeline(eventInfo)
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

function mod:OverwhelmingAnguishTimeline(eventInfo) -- Overwhelming Anguish
	local barText = CL.count:format(self:GetRename(1319794), overwhelmingAnguishCount)
	self:CDBar(1319794, eventInfo.duration, barText, nil, eventInfo.id)
	overwhelmingAnguishCount = overwhelmingAnguishCount + 1
	return {
		msg = barText,
		key = 1319794,
		callback = function()
			self:Message(1319794, "cyan", barText)
			self:PlaySound(1319794, "info")
		end
	}
end

function mod:MiseryTimeline(eventInfo) -- Misery
	local barText = CL.count:format(self:GetRename(1315394), miseryCount)
	self:CDBar(1315394, eventInfo.duration, barText, nil, eventInfo.id)
	miseryCount = miseryCount + 1
	return {
		msg = barText,
		key = 1315394,
		callback = function()
			self:Message(1315394, "orange", barText)
			self:PlaySound(1315394, "alarm")
		end
	}
end

function mod:AnguishSpikeTimeline(eventInfo) -- Anguish Spike
	local barText = CL.count:format(self:GetRename(1329525), anguishSpikeCount)
	self:CDBar(1329525, eventInfo.duration, barText, nil, eventInfo.id)
	anguishSpikeCount = anguishSpikeCount + 1
	return {
		msg = barText,
		key = 1329525,
		callback = function()
			self:Message(1329525, "red", barText)
			self:PlaySound(1329525, "alert")
		end
	}
end

function mod:TormentTimeline(eventInfo) -- Torment
	local barText = CL.count:format(self:GetRename(1318626), tormentCount)
	self:CDBar(1318626, eventInfo.duration, barText, nil, eventInfo.id)
	tormentCount = tormentCount + 1
	return {
		msg = barText,
		key = 1318626,
		callback = function()
			self:Message(1318626, "yellow", barText)
			self:PlaySound(1318626, "long")
		end
	}
end
