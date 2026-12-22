--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Sentinel Talondras", 2451, 2484)
if not mod then return end
mod:RegisterEnableMob(184124) -- Sentinel Talondras
mod:SetEncounterID(2557)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local titanicEmpowermentActive = false
local lastTitanicEmpowermentCooldown = 30.4

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		372600, -- Inexorable
		372719, -- Titanic Empowerment
		{372623, "SAY", "SAY_COUNTDOWN"}, -- Resonating Orb
		372701, -- Crushing Stomp
		{372718, "ME_ONLY_EMPHASIZE"}, -- Earthen Shards
	}
end

function mod:OnBossEnable()
	self:RegisterUnitEvent("UNIT_POWER_UPDATE", nil, "boss1")
	self:Log("SPELL_AURA_REMOVED_DOSE", "InexorableRemovedDose", 372600)
	self:Log("SPELL_AURA_REMOVED", "InexorableRemoved", 372600)
	self:Log("SPELL_CAST_START", "InexorableCast", 372600)
	self:Log("SPELL_AURA_APPLIED", "InexorableApplied", 372600)
	self:Log("SPELL_CAST_START", "TitanicEmpowerment", 372719)
	self:Log("SPELL_AURA_APPLIED", "TitanicEmpowermentApplied", 372719)
	self:Log("SPELL_CAST_START", "ResonatingOrb", 372623)
	self:Log("SPELL_AURA_APPLIED", "ResonatingOrbApplied", 382071)
	self:Log("SPELL_AURA_REMOVED", "ResonatingOrbRemoved", 382071)
	self:Log("SPELL_CAST_START", "CrushingStomp", 372701)
	self:Log("SPELL_CAST_SUCCESS", "EarthenShardsApplied", 372718)
end

function mod:OnEngage()
	titanicEmpowermentActive = false
	if self:Healer() then
		self:CDBar(372718, 4.5) -- Earthen Shards
	end
	self:CDBar(372701, 5.1) -- Crushing Stomp
	if not self:Normal() then
		-- 25s energy gain + 5s cast + .4s delay
		lastTitanicEmpowermentCooldown = 30.4
		self:CDBar(372719, 30.4) -- Titanic Empowerment
	end
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local resonatingOrbCount = 1
local shatteredDefenseCount = 1
local radiantEjectionCount = 1
local unstableDynamoCount = 1
local crushingStompCount = 1
local activeBars = {}
local backupBars = {}
local canceledBars = {} -- [spellID] = {remaining, duration}
local resuming = 0 -- number of canceled events that are still expected to resume
local won = false -- Shattered Defense can also be applied after win
local timelineSpellHandlers = {
	[372623] = "ResonatingOrbTimeline",
	[1329833] = "RadiantEjectionTimeline",
	[1329758] = "UnstableDynamoTimeline",
	[372701] = "CrushingStompTimeline",
}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[372623] = {372623}, -- Resonating Orbs
		[1329756] = {1329756, CL.onboss:format(mod:SpellName(1329756)), notes = {CL.generalNote, CL.timerNote}, original = {1329756, CL.onboss:format(mod:SpellName(1329756))}}, -- Shattered Defense
		[1329833] = {1329833, CL.you:format(mod:SpellName(1329833)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1329833, CL.you:format(mod:SpellName(1329833))}}, -- Radiant Ejection
		[1329758] = {1329758, CL.onboss:format(mod:SpellName(1329758)), notes = {CL.generalNote, CL.timerNote}, original = {1329758, CL.onboss:format(mod:SpellName(1329758))}}, -- Unstable Dynamo
		[372701] = {372701}, -- Crushing Stomp
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{372652, soundOnApplied = "warning", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(372623))}, -- Resonating Orbs
		{1329831, tip = CL.debuffTargetedNote:format(mod:SpellName(1329833))}, -- Radiant Ejection
		{1329847, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1329833))}, -- Radiant Ejection
		{1335656, tip = CL.debuffGroupAfterCastNote:format(mod:SpellName(1329758))}, -- Rising Instability
		{1336756, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Titanic Residue
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			372623, -- Resonating Orbs
			1329756, -- Shattered Defense
			1329833, -- Radiant Ejection
			1329758, -- Unstable Dynamo
			372701, -- Crushing Stomp
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		resonatingOrbCount = 1
		shatteredDefenseCount = 1
		radiantEjectionCount = 1
		unstableDynamoCount = 1
		crushingStompCount = 1
		activeBars = {}
		backupBars = {}
		canceledBars = {}
		resuming = 0
		won = false
		if self:ShouldShowBars() then
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
			self:SendMessage("BigWigs_BlockBlizzMessages")
			self:RegisterEvent("ENCOUNTER_WARNING")
		end
	end

	function mod:OnWin()
		won = true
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

function mod:GetResumedSpell(eventInfo)
	local closestKey, minDiff
	for key, canceledBar in pairs(canceledBars) do
		local diff = math.abs(canceledBar.remaining - eventInfo.duration)
		if not minDiff or diff < minDiff then
			minDiff, closestKey = diff, key
		end
	end
	if closestKey and minDiff < 0.5 then
		local duration = canceledBars[closestKey].duration
		canceledBars[closestKey] = nil
		return closestKey, duration
	end
end

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	local resumedSpell, resumedDuration
	if resuming > 0 and not self:IsWiping() then -- a canceled event was re-added
		resumedSpell, resumedDuration = self:GetResumedSpell(eventInfo)
	end
	-- initial: RO 6s, RE 13s, UD 23s
	-- repeating cycle (after UD): CS 25->27s, RO 35s, RE 42s, UD 62s
	if resumedSpell then -- best effort, the duration of a resumed event is not a canonical value
		resuming = resuming - 1
		barInfo = self[timelineSpellHandlers[resumedSpell]](self, eventInfo, resumedDuration)
	elseif duration == 6 or (duration == 35 and not self:IsWiping()) then -- Resonating Orbs
		barInfo = self:ResonatingOrbTimeline(eventInfo)
	elseif duration == 13 or duration == 42 then -- Radiant Ejection
		barInfo = self:RadiantEjectionTimeline(eventInfo)
	elseif duration == 23 or duration == 62 then -- Unstable Dynamo
		barInfo = self:UnstableDynamoTimeline(eventInfo)
	elseif duration == 25 or duration == 27 then -- Crushing Stomp
		barInfo = self:CrushingStompTimeline(eventInfo)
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
			activeBars[eventID] = nil
			if barInfo.callback then
				barInfo.callback()
			end
		elseif state == 3 then -- Canceled
			-- Shattered Defense stuns the boss for 10s, which cancels the pending timeline
			-- events. in 10s they will be re-added with the time they had left when they
			-- were canceled, so we store the remaining time left for later.
			self:StopBar(barInfo.msg)
			activeBars[eventID] = nil
			if not self:IsWiping() and not won then
				canceledBars[barInfo.key] = {remaining = barInfo.expirationTime - GetTime(), duration = barInfo.duration}
				resuming = resuming + 1
				if barInfo.cancelCallback then
					barInfo.cancelCallback()
				end
				if resuming == 1 then -- several events are canceled at once, only alert once
					self:Message(1329756, "green", CL.count:format(self:GetRename(1329756), shatteredDefenseCount)) -- Shattered Defense
					self:Bar(1329756, 10, self:GetRename(1329756, 2))
					shatteredDefenseCount = shatteredDefenseCount + 1
					self:PlaySound(1329756, "info")
				end
			end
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
	if info.severity == 1 and info.targetName then -- Radiant Ejection
		self:PersonalMessage(1329833, false, self:GetRename(1329833, 2))
	elseif info.severity == 2 then -- Unstable Dynamo
		if info.targetName then -- on boss (also fires on cast start without info.targetName)
			self:Message(1329758, "yellow", self:GetRename(1329758, 2))
			self:PlaySound(1329758, "warning")
		end
	end
end

function mod:ResonatingOrbTimeline(eventInfo, maxDuration) -- Resonating Orbs
	local barText = CL.count:format(self:GetRename(372623), resonatingOrbCount)
	if maxDuration then
		self:CDBar(372623, {eventInfo.duration, maxDuration}, barText, nil, eventInfo.id)
	else
		self:CDBar(372623, eventInfo.duration, barText, nil, eventInfo.id)
	end
	resonatingOrbCount = resonatingOrbCount + 1
	return {
		msg = barText,
		key = 372623,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		cancelCallback = function()
			resonatingOrbCount = resonatingOrbCount - 1
		end,
		callback = function()
			self:Message(372623, "cyan", barText)
			self:PlaySound(372623, "info")
		end
	}
end

function mod:RadiantEjectionTimeline(eventInfo, maxDuration) -- Radiant Ejection
	local barText = CL.count:format(self:GetRename(1329833), radiantEjectionCount)
	if maxDuration then
		self:CDBar(1329833, {eventInfo.duration, maxDuration}, barText, nil, eventInfo.id)
	else
		self:CDBar(1329833, eventInfo.duration, barText, nil, eventInfo.id)
	end
	radiantEjectionCount = radiantEjectionCount + 1
	return {
		msg = barText,
		key = 1329833,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		cancelCallback = function()
			radiantEjectionCount = radiantEjectionCount - 1
		end,
		callback = function()
			self:Message(1329833, "red", barText)
			self:PlaySound(1329833, "alarm")
		end
	}
end

function mod:UnstableDynamoTimeline(eventInfo, maxDuration) -- Unstable Dynamo
	local barText = CL.count:format(self:GetRename(1329758), unstableDynamoCount)
	if maxDuration then
		self:CDBar(1329758, {eventInfo.duration, maxDuration}, barText, nil, eventInfo.id)
	else
		self:CDBar(1329758, eventInfo.duration, barText, nil, eventInfo.id)
	end
	unstableDynamoCount = unstableDynamoCount + 1
	return {
		msg = barText,
		key = 1329758,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		cancelCallback = function()
			unstableDynamoCount = unstableDynamoCount - 1
		end,
		callback = function()
			self:Message(1329758, "yellow", barText)
			self:PlaySound(1329758, "long")
		end
	}
end

function mod:CrushingStompTimeline(eventInfo, maxDuration) -- Crushing Stomp
	local barText = CL.count:format(self:GetRename(372701), crushingStompCount)
	if maxDuration then
		self:CDBar(372701, {eventInfo.duration, maxDuration}, barText, nil, eventInfo.id)
	else
		self:CDBar(372701, eventInfo.duration, barText, nil, eventInfo.id)
	end
	crushingStompCount = crushingStompCount + 1
	return {
		msg = barText,
		key = 372701,
		duration = eventInfo.duration,
		expirationTime = GetTime() + eventInfo.duration,
		cancelCallback = function()
			crushingStompCount = crushingStompCount - 1
		end,
		callback = function()
			self:Message(372701, "orange", barText)
			self:PlaySound(372701, "alarm")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:UNIT_POWER_UPDATE(_, unit)
	-- use UNIT_POWER_UPDATE instead of something like Resonating Orb applying to boss because
	-- you can actually stun the boss to reset her energy with player abilities as well.
	if not titanicEmpowermentActive and UnitPower(unit) == 0 then
		self:Message(372719, "green", CL.interrupted:format(self:SpellName(372719))) -- Titanic Empowerment Interrupted
		-- energy gain is paused for 3s out of the 5.5s while stunned
		if not self:Normal() then
			-- 3s pause + 25s energy gain + 5s cast + .6 delay
			lastTitanicEmpowermentCooldown = 33.6
			self:CDBar(372719, 33.6) -- Titanic Empowerment
		end
		-- 5.5s stun, abilities can't happen while stunned
		if self:Healer() and self:BarTimeLeft(372718) < 5.5 then -- Earthen Shards
			self:CDBar(372718, {5.5, 9.7})
		end
		if self:BarTimeLeft(372701) < 5.5 then -- Crushing Stomp
			self:CDBar(372701, {5.5, 12.1})
		end
		if self:BarTimeLeft(372623) < 5.5 then -- Resonating Orb
			self:CDBar(372623, {5.5, 26.7})
		end
		self:PlaySound(372719, "info")
	end
end

function mod:InexorableRemovedDose(args)
	self:Message(args.spellId, "yellow", CL.stack:format(1, args.spellName, CL.boss))
	self:PlaySound(args.spellId, "info")
end

function mod:InexorableRemoved(args)
	if not titanicEmpowermentActive then
		self:Message(args.spellId, "green", CL.removed:format(args.spellName))
		self:PlaySound(args.spellId, "info")
	end
end

function mod:InexorableCast(args)
	if self:IsEngaged() then
		titanicEmpowermentActive = false
		-- after a stun, her energy gain starts when this is cast
		-- 25s energy gain + 5s cast + ~.6s delay
		self:CDBar(372719, {30.6, lastTitanicEmpowermentCooldown}) -- Titanic Empowerment
	end
end

function mod:InexorableApplied(args)
	if self:IsEngaged() then
		if titanicEmpowermentActive then
			titanicEmpowermentActive = false
			-- after Titanic Empowerment, her energy gain starts when this is applied (no cast)
			-- 25s energy gain + 5s cast + ~.6s delay
			lastTitanicEmpowermentCooldown = 30.6
			self:CDBar(372719, 30.6) -- Titanic Empowerment
		end
		self:Message(args.spellId, "red", CL.stack:format(2, args.spellName, CL.boss))
		self:PlaySound(args.spellId, "long")
	end
end

function mod:TitanicEmpowerment(args)
	self:Message(args.spellId, "orange", CL.casting:format(args.spellName))
	-- correct the bar
	self:Bar(args.spellId, {5, lastTitanicEmpowermentCooldown})
	-- 5s cast, abilities can't happen while casting
	if self:Healer() and self:BarTimeLeft(372718) < 5 then -- Earthen Shards
		self:CDBar(372718, {5, 9.7})
	end
	if self:BarTimeLeft(372701) < 5 then -- Crushing Stomp
		self:CDBar(372701, {5, 12.1})
	end
	if self:BarTimeLeft(372623) < 5 then -- Resonating Orb
		self:CDBar(372623, {5, 26.7})
	end
	self:PlaySound(args.spellId, "warning")
end

function mod:TitanicEmpowermentApplied(args)
	titanicEmpowermentActive = true
	self:Message(args.spellId, "red", CL.onboss:format(args.spellName))
	self:Bar(args.spellId, 30, CL.onboss:format(args.spellName))
	self:PlaySound(args.spellId, "long")
end

do
	local playerList = {}

	function mod:ResonatingOrb(args)
		playerList = {}
		self:CDBar(args.spellId, 26.7)
	end

	function mod:ResonatingOrbApplied(args)
		playerList[#playerList + 1] = args.destName
		self:TargetsMessage(372623, "cyan", playerList, 2)
		if self:Me(args.destGUID) then
			self:Say(372623, nil, nil, "Resonating Orb")
			self:SayCountdown(372623, 5)
		end
		self:PlaySound(372623, "alert", nil, playerList)
	end

	function mod:ResonatingOrbRemoved(args)
		if self:Me(args.destGUID) then
			self:CancelSayCountdown(372623)
		end
	end
end

function mod:CrushingStomp(args)
	self:Message(args.spellId, "orange")
	self:CDBar(args.spellId, 12.1)
	self:PlaySound(args.spellId, "alarm")
end

function mod:EarthenShardsApplied(args)
	if self:Healer() then
		-- mostly noise, so scope the bar to just healers
		self:CDBar(args.spellId, 9.7)
	end
	if not self:Tank() and (self:Healer() or self:Me(args.destGUID)) then
		self:TargetMessage(args.spellId, "red", args.destName)
		self:PlaySound(args.spellId, "alert", nil, args.destName)
	end
end
