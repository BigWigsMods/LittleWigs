--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Grand Proctor Beryllia", 2284, 2421)
if not mod then return end
mod:RegisterEnableMob(162102) -- Grand Proctor Beryllia
mod:SetEncounterID(2362)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local ironSpikesCount = 0

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{325254, "TANK_HEALER"}, -- Iron Spikes
		325360, -- Rite of Supremacy
		328737, -- Fragment of Radiance
		326039, -- Endless Torment
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_START", "IronSpikes", 325254)
	self:Log("SPELL_CAST_START", "RiteOfSupremacy", 325360)
	self:Log("SPELL_AURA_APPLIED", "FragmentOfRadianceApplied", 328737)
	self:Log("SPELL_CAST_SUCCESS", "EndlessTorment", 326039)
end

function mod:OnEngage()
	ironSpikesCount = 0
	self:Bar(325254, 3.5) -- Iron Spikes
	self:Bar(325360, 11) -- Rite of Supremacy
	self:Bar(326039, 24.1) -- Endless Torment
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local endlessTormentCount = 1
local agonizeCount = 1
local riteOfSupremacyCount = 1
local count39 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[325254] = {325254}, -- Iron Spikes
		[326039] = {326039}, -- Endless Torment
		[328593] = {328593}, -- Agonize
		[325791] = {325791}, -- Rite of Supremacy
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{325254, tip = CL.debuffTankAfterCastNote:format(mod:SpellName(325254))}, -- Iron Spikes
		{325885, soundOnApplied = "alarm", soundOnAppliedDose = "alarm", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(326039))}, -- Anguished Cries
		{328593, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(328593))}, -- Agonize
		{1320963, soundOnApplied = "warning", tip = CL.debuffFailureNote:format(mod:SpellName(1320963))}, -- Rite of Supremacy
		{328737, soundOnApplied = "info", soundOnAppliedDose = "info", tip = CL.debuffPickupNote:format(mod:SpellName(328737))}, -- Fragment of Radiance
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			325254, -- Iron Spikes
			326039, -- Endless Torment
			328593, -- Agonize
			325791, -- Rite of Supremacy
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		ironSpikesCount = 1
		endlessTormentCount = 1
		agonizeCount = 1
		riteOfSupremacyCount = 1
		count39 = 1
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
	-- initial: IS 5s, ET 14s, Ag 28s, RoS 39s
	-- repeating cycle: Ag 20->33s, IS 30s, ET 39s, RoS 64s
	if duration == 5 or (duration == 30 and not self:IsWiping()) then -- Iron Spikes
		barInfo = self:IronSpikesTimeline(eventInfo)
	elseif duration == 14 or (duration == 39 and count39 > 1) then -- Endless Torment
		barInfo = self:EndlessTormentTimeline(eventInfo)
	elseif duration == 28 or duration == 20 or duration == 33 then -- Agonize
		barInfo = self:AgonizeTimeline(eventInfo)
	elseif duration == 39 or duration == 64 then -- Rite of Supremacy
		barInfo = self:RiteOfSupremacyTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if duration == 39 then
		count39 = count39 + 1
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

function mod:IronSpikesTimeline(eventInfo) -- Iron Spikes
	local barText = CL.count:format(self:GetRename(325254), ironSpikesCount)
	self:CDBar(325254, eventInfo.duration, barText, nil, eventInfo.id)
	ironSpikesCount = ironSpikesCount + 1
	return {
		msg = barText,
		key = 325254,
		callback = function()
			self:Message(325254, "purple", barText)
			self:PlaySound(325254, "alert")
		end
	}
end

function mod:EndlessTormentTimeline(eventInfo) -- Endless Torment
	local barText = CL.count:format(self:GetRename(326039), endlessTormentCount)
	self:CDBar(326039, eventInfo.duration, barText, nil, eventInfo.id)
	endlessTormentCount = endlessTormentCount + 1
	return {
		msg = barText,
		key = 326039,
		callback = function()
			self:Message(326039, "orange", barText)
			self:PlaySound(326039, "alert")
		end
	}
end

function mod:AgonizeTimeline(eventInfo) -- Agonize
	local barText = CL.count:format(self:GetRename(328593), agonizeCount)
	self:CDBar(328593, eventInfo.duration, barText, nil, eventInfo.id)
	agonizeCount = agonizeCount + 1
	return {
		msg = barText,
		key = 328593,
		callback = function()
			self:Message(328593, "yellow", barText)
			self:PlaySound(328593, "info")
		end
	}
end

function mod:RiteOfSupremacyTimeline(eventInfo) -- Rite of Supremacy
	local barText = CL.count:format(self:GetRename(325791), riteOfSupremacyCount)
	self:CDBar(325791, eventInfo.duration, barText, nil, eventInfo.id)
	riteOfSupremacyCount = riteOfSupremacyCount + 1
	return {
		msg = barText,
		key = 325791,
		callback = function()
			self:Message(325791, "red", barText)
			self:PlaySound(325791, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:IronSpikes(args)
	ironSpikesCount = ironSpikesCount + 1
	self:Message(args.spellId, "purple")
	-- Iron Spikes syncs up with the 38.8 second ability cadence after the first cast
	self:Bar(args.spellId, ironSpikesCount == 1 and 31 or 38.8)
	self:PlaySound(args.spellId, "alert")
end

function mod:RiteOfSupremacy(args)
	self:Message(args.spellId, "red")
	self:Bar(args.spellId, 38.8)
	self:PlaySound(args.spellId, "long")
end

function mod:FragmentOfRadianceApplied(args)
	if self:Me(args.destGUID) then
		self:StackMessageOld(args.spellId, args.destName, args.amount, "blue")
		self:PlaySound(args.spellId, "info", nil, self.destName)
	end
end

function mod:EndlessTorment(args)
	self:Message(args.spellId, "orange")
	self:Bar(args.spellId, 38.8)
	self:PlaySound(args.spellId, "alert")
end
