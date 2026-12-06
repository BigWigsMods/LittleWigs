--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Bromach", 2451, 2487)
if not mod then return end
mod:RegisterEnableMob(184018) -- Bromach
mod:SetEncounterID(2556)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local quakingTotemCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

local totemMarker = mod:AddMarkerOption(true, "npc", 8, 369700, 8) -- Quaking Totem
function mod:GetOptions()
	return {
		-- Bromach
		369605, -- Call of the Deep
		369700, -- Quaking Totem
		totemMarker,
		369754, -- Bloodlust
		369703, -- Thundering Slam
		-- Stonevault Geomancer
		369675, -- Chain Lightning
		-- Quaking Totem
		369660, -- Tremor
	}, {
		[369605] = self.displayName,
		[369675] = -24988, -- Stonevault Geomancer
		[369660] = 369700, -- Quaking Totem
	}
end

function mod:OnBossEnable()
	-- Bromach
	self:Log("SPELL_CAST_SUCCESS", "CallOfTheDeep", 369605)
	self:Log("SPELL_CAST_START", "QuakingTotem", 382303)
	self:Log("SPELL_SUMMON", "QuakingTotemSummon", 382302)
	self:Log("SPELL_CAST_START", "Bloodlust", 369754)
	self:Log("SPELL_CAST_START", "ThunderingSlam", 369703)
	self:Log("SPELL_CAST_SUCCESS", "ThunderingSlamSuccess", 369703)

	-- Stonevault Geomancer
	self:Log("SPELL_CAST_START", "ChainLightning", 369675)

	-- Quaking Totem
	self:Log("SPELL_AURA_APPLIED", "TremorApplied", 369725)
end

function mod:OnEngage()
	quakingTotemCount = 1
	self:CDBar(369605, 5.1) -- Call of the Deep
	self:Bar(369700, 20.4, CL.count:format(self:SpellName(369700), quakingTotemCount)) -- Quaking Totem
	self:CDBar(369703, 12.1) -- Thundering Slam
	self:Bar(369754, 27.9) -- Bloodlust
end

function mod:OnWin()
	local trashMod = BigWigs:GetBossModule("Uldaman: Legacy of Tyr Trash", true)
	if trashMod then
		trashMod:Enable()
		trashMod:BromachDefeated()
	end
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local callOfTheDeepCount = 1
local thunderingSlamCount = 1
local shockingRelicCount = 1
local count35 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[369605] = {369605}, -- Chieftain's Call
		[369703] = {369703}, -- Quaking Slam
		[382306] = {382306}, -- Shocking Relic
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1329322, header = 186658, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1329322))}, -- Grounding Brand (Stalwart Geomancer)
		{1329644, header = 186696, soundOnApplied = "warning", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(1329395))}, -- Megashock (Shocking Relic)
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			369605, -- Chieftain's Call
			369703, -- Quaking Slam
			382306, -- Shocking Relic
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		callOfTheDeepCount = 1
		thunderingSlamCount = 1
		shockingRelicCount = 1
		count35 = 1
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
	-- initial: QS 9s, CoD 20s, SR 35s
	-- repeating cycle: QS 22s, CoD 35s, SR 50s
	if duration == 9 or duration == 22 then -- Thundering Slam
		barInfo = self:ThunderingSlamTimeline(eventInfo)
	elseif duration == 20 or (duration == 35 and count35 > 1) then -- Call of the Deep
		barInfo = self:CallOfTheDeepTimeline(eventInfo)
	elseif duration == 50 or (duration == 35 and count35 == 1) then -- Shocking Relic
		barInfo = self:ShockingRelicTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if duration == 35 then
		count35 = count35 + 1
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

function mod:CallOfTheDeepTimeline(eventInfo) -- Call of the Deep
	local barText = CL.count:format(self:GetRename(369605), callOfTheDeepCount)
	self:CDBar(369605, eventInfo.duration, barText, nil, eventInfo.id)
	callOfTheDeepCount = callOfTheDeepCount + 1
	return {
		msg = barText,
		key = 369605,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(369605, "cyan", barText)
			self:PlaySound(369605, "long")
		end
	}
end

function mod:ThunderingSlamTimeline(eventInfo) -- Thundering Slam
	local barText = CL.count:format(self:GetRename(369703), thunderingSlamCount)
	self:CDBar(369703, eventInfo.duration, barText, nil, eventInfo.id)
	thunderingSlamCount = thunderingSlamCount + 1
	return {
		msg = barText,
		key = 369703,
		callback = function()
			self:Message(369703, "orange", barText)
			self:PlaySound(369703, "alarm")
		end
	}
end

function mod:ShockingRelicTimeline(eventInfo) -- Shocking Relic
	local barText = CL.count:format(self:GetRename(382306), shockingRelicCount)
	self:CDBar(382306, eventInfo.duration, barText, nil, eventInfo.id)
	shockingRelicCount = shockingRelicCount + 1
	return {
		msg = barText,
		key = 382306,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(382306, "yellow", barText)
			self:PlaySound(382306, "info")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Bromach

function mod:CallOfTheDeep(args)
	self:Message(args.spellId, "cyan")
	self:PlaySound(args.spellId, "long")
	self:CDBar(args.spellId, 28.0)
end

function mod:QuakingTotem(args)
	self:StopBar(CL.count:format(args.spellName, quakingTotemCount))
	self:Message(369700, "yellow", CL.count:format(args.spellName, quakingTotemCount))
	self:PlaySound(369700, "info")
	quakingTotemCount = quakingTotemCount + 1
	self:Bar(369700, 30.3, CL.count:format(args.spellName, quakingTotemCount))
end

do
	local totemGUID = nil

	function mod:QuakingTotemSummon(args)
		-- register events to auto-mark totem
		if self:GetOption(totemMarker) then
			totemGUID = args.destGUID
			self:RegisterTargetEvents("MarkTotem")
		end
	end

	function mod:MarkTotem(_, unit, guid)
		if totemGUID == guid then
			totemGUID = nil
			self:CustomIcon(totemMarker, unit, 8)
			self:UnregisterTargetEvents()
		end
	end
end

function mod:Bloodlust(args)
	self:Message(args.spellId, "red")
	self:PlaySound(args.spellId, "alert")
	self:Bar(args.spellId, 30.3)
end

function mod:ThunderingSlam(args)
	self:Message(args.spellId, "orange")
	self:PlaySound(args.spellId, "alarm")
	-- this doesn't go on cooldown if interrupted with Tremor
end

function mod:ThunderingSlamSuccess(args)
	-- 18.2s CD - 3.5s cast
	self:CDBar(args.spellId, 14.7)
end

-- Stonevault Geomancer

function mod:ChainLightning(args)
	if self:MobId(args.sourceGUID) == 186658 then -- Stonevault Geomancer (boss version)
		self:Message(args.spellId, "red", CL.casting:format(args.spellName))
		self:PlaySound(args.spellId, "alert")
	end
end

-- Quaking Totem

function mod:TremorApplied(args)
	if self:MobId(args.destGUID) == 184018 then -- Bromach
		self:Message(369660, "green", CL.onboss:format(args.spellName))
		self:PlaySound(369660, "info")
		self:Bar(369660, 10, CL.onboss:format(args.spellName))
		-- Tremor being applied to Bromach adds 9.8 seconds to timers,
		-- but since the stun lasts 10s there is a 10s minimum.
		local callOfTheDeepTimeLeft = self:BarTimeLeft(369605) -- Call of the Deep
		if callOfTheDeepTimeLeft >= .2 then
			self:CDBar(369605, {callOfTheDeepTimeLeft + 9.8, 37.8})
		else
			self:CDBar(369605, {10, 37.8})
		end
		local quakingTotemTimeLeft = self:BarTimeLeft(CL.count:format(self:SpellName(369700), quakingTotemCount)) -- Quaking Totem
		if quakingTotemTimeLeft >= .2 then
			self:Bar(369700, {quakingTotemTimeLeft + 9.8, 40.1}, CL.count:format(self:SpellName(369700), quakingTotemCount))
		else
			self:Bar(369700, {10, 40.1}, CL.count:format(self:SpellName(369700), quakingTotemCount))
		end
		local bloodlustTimeLeft = self:BarTimeLeft(369754) -- Bloodlust
		if bloodlustTimeLeft >= .2 then
			self:Bar(369754, {bloodlustTimeLeft + 9.8, 40.1})
		else
			self:Bar(369754, {10, 40.1})
		end
		local thunderingSlamTimeLeft = self:BarTimeLeft(369703) -- Thundering Slam
		if thunderingSlamTimeLeft >= .2 then
			self:CDBar(369703, {thunderingSlamTimeLeft + 9.8, 28})
		else
			self:CDBar(369703, {10, 28})
		end
	end
end
