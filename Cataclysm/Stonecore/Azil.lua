
--------------------------------------------------------------------------------
-- Module declaration
--

local mod, CL = BigWigs:NewBoss("High Priestess Azil", 725, 113)
if not mod then return end
mod:RegisterEnableMob(42333)
mod:SetEncounterID(1057)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		79345, -- Curse of Blood
		79050, -- Energy Shield
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_AURA_APPLIED", "CurseOfBlood", 79345)
	self:Log("SPELL_CAST_START", "EnergyShield", 79050, 82858)
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local shadowflameConflagrationCount = 1
local lastShadowflameConflagration = 0
local shadowflameBlastCount = 1
local moltenMeteorCount = 1
local flamesOfAscensionCount = 1
local searingCurseCount = 1
local twilightFanaticsCount = 1
local count12 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1323532] = {1323532}, -- Shadowflame Conflagration
		[1326283] = {1326283}, -- Shadowflame Blast
		[1323323] = {1323323, CL.you:format(mod:SpellName(1323323)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1323323, CL.you:format(mod:SpellName(1323323))}}, -- Molten Meteor
		[1323704] = {1323704}, -- Flames of Ascension
		[1323672] = {1323672}, -- Twilight Fanatics
		[1323573] = {1323573}, -- Searing Curse
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1323259, tip = CL.debuffTargetedNote:format(mod:SpellName(1323259))}, -- Molten Meteor
		{1323707, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Flames of Ascension
		{1323573, difficulty = "mythic", tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1323573))}, -- Searing Curse
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1323532, -- Shadowflame Conflagration
			1326283, -- Shadowflame Blast
			1323323, -- Molten Meteor
			1323704, -- Flames of Ascension
			1323672, -- Twilight Fanatics
			1323573, -- Searing Curse
		}, {
			[1323573] = CL.mythic, -- Searing Curse (Mythic)
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		shadowflameConflagrationCount = 1
		lastShadowflameConflagration = 0
		shadowflameBlastCount = 1
		moltenMeteorCount = 1
		flamesOfAscensionCount = 1
		searingCurseCount = 1
		twilightFanaticsCount = 1
		count12 = 1
		activeBars = {}
		backupBars = {}
		if self:ShouldShowBars() then
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
			self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
			self:SendMessage("BigWigs_BlockBlizzMessages")
			self:RegisterEvent("ENCOUNTER_WARNING")
			self:RegisterUnitEvent("UNIT_SPELLCAST_START", nil, "boss1")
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
	if self:Mythic() then
		-- repeating cycle: SeC 8s->15s->12s->18s, ShC 12s, MM 40s, FA 60s
		if duration == 8 or (duration == 12 and count12 % 2 == 0) or duration == 15 or duration == 18 then -- Searing Curse
			barInfo = self:SearingCurseTimeline(eventInfo)
		elseif (duration == 12 and count12 % 2 == 1) then -- Shadowflame Conflagration
			barInfo = self:ShadowflameConflagrationTimeline(eventInfo)
		elseif duration == 40 then -- Molten Meteor
			barInfo = self:MoltenMeteorTimeline(eventInfo)
		elseif duration == 60 then -- Flames of Ascension
			barInfo = self:FlamesOfAscensionTimeline(eventInfo)
		elseif not self:IsWiping() then
			self:ErrorForTimelineEvent(eventInfo)
			backupBars[eventInfo.id] = true
			self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
			local state = C_EncounterTimeline.GetEventState(eventInfo.id)
			if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
				self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
			end
		end
		if duration == 12 then
			count12 = count12 + 1
		end
	else -- Normal, Heroic
		-- repeating cycle: ShC 12s, MM 40s, FA 60s
		if duration == 12 then -- Shadowflame Conflagration
			barInfo = self:ShadowflameConflagrationTimeline(eventInfo)
		elseif duration == 40 then -- Molten Meteor
			barInfo = self:MoltenMeteorTimeline(eventInfo)
		elseif duration == 60 then -- Flames of Ascension
			barInfo = self:FlamesOfAscensionTimeline(eventInfo)
		elseif not self:IsWiping() then
			self:ErrorForTimelineEvent(eventInfo)
			backupBars[eventInfo.id] = true
			self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
			local state = C_EncounterTimeline.GetEventState(eventInfo.id)
			if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
				self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
			end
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

do
	local prev = 0
	function mod:TwilightFanatics()
		local t = GetTime()
		if t - prev > 1 then -- two groups summoned at a time
			prev = t
			local barText = CL.count:format(self:GetRename(1323672), twilightFanaticsCount)
			twilightFanaticsCount = twilightFanaticsCount + 1
			self:Message(1323672, "cyan", barText)
			self:PlaySound(1323672, "long")
		end
	end
end

function mod:ENCOUNTER_WARNING(_, info)
	if info.severity == 1 and info.targetName then -- Molten Meteor
		self:PersonalMessage(1323323, false, self:GetRename(1323323, 2))
	elseif info.severity == 2 then -- Twilight Fanatics
		self:TwilightFanatics()
	end
end

function mod:ShadowflameBlast(unit, followUp)
	local barText = CL.count:format(self:GetRename(1326283), shadowflameBlastCount)
	self:StopBar(barText)
	self:SecretTargetMessage(1326283, "purple", unit, barText)
	shadowflameBlastCount = shadowflameBlastCount + 1
	if followUp then
		self:CDBar(1326283, {31, nil, 6}, CL.count:format(self:GetRename(1326283), shadowflameBlastCount))
	end
	self:PlaySound(1326283, "alert")
end

function mod:UNIT_SPELLCAST_START(_, unit) -- Shadowflame Blast
	local elapsed = GetTime() - lastShadowflameConflagration
	if elapsed >= 4 and elapsed <= 9 then -- Shadowflame Blast (ShC cast + 6s)
		self:ShadowflameBlast(unit, true)
	elseif elapsed >= 35 and elapsed <= 40 then -- Shadowflame Blast (ShC cast + 37s)
		self:ShadowflameBlast(unit, false)
	end
end

function mod:ShadowflameConflagrationTimeline(eventInfo) -- Shadowflame Conflagration
	local barText = CL.count:format(self:GetRename(1323532), shadowflameConflagrationCount)
	self:CDBar(1323532, eventInfo.duration, barText, nil, eventInfo.id)
	shadowflameConflagrationCount = shadowflameConflagrationCount + 1
	self:CDBar(1326283, {eventInfo.duration + 6, nil, 6}, CL.count:format(self:GetRename(1326283), shadowflameBlastCount)) -- Shadowflame Blast
	return {
		msg = barText,
		key = 1323532,
		callback = function()
			lastShadowflameConflagration = GetTime()
			self:Message(1323532, "orange", barText)
			self:PlaySound(1323532, "alarm")
		end
	}
end

function mod:MoltenMeteorTimeline(eventInfo) -- Molten Meteor
	local barText = CL.count:format(self:GetRename(1323323), moltenMeteorCount)
	self:CDBar(1323323, eventInfo.duration, barText, nil, eventInfo.id)
	moltenMeteorCount = moltenMeteorCount + 1
	return {
		msg = barText,
		key = 1323323,
		callback = function()
			self:Message(1323323, "red", barText)
			self:PlaySound(1323323, "info")
		end
	}
end

function mod:FlamesOfAscensionTimeline(eventInfo) -- Flames of Ascension
	local createdAt = GetTime()
	local barText = CL.count:format(self:GetRename(1323704), flamesOfAscensionCount)
	self:CDBar(1323704, eventInfo.duration, barText, nil, eventInfo.id)
	flamesOfAscensionCount = flamesOfAscensionCount + 1
	return {
		msg = barText,
		key = 1323704,
		cancelCallback = function()
			if GetTime() - createdAt > 58 then
				self:Message(1323704, "yellow", barText)
				self:PlaySound(1323704, "info")
			end
		end,
		callback = function()
			self:Error("Flames of Ascension now has a callback")
		end
	}
end

function mod:SearingCurseTimeline(eventInfo) -- Searing Curse
	local barText = CL.count:format(self:GetRename(1323573), searingCurseCount)
	self:CDBar(1323573, eventInfo.duration, barText, nil, eventInfo.id)
	searingCurseCount = searingCurseCount + 1
	return {
		msg = barText,
		key = 1323573,
		callback = function()
			self:Message(1323573, "orange", barText)
			self:PlaySound(1323573, "alert")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:CurseOfBlood(args)
	self:TargetMessageOld(args.spellId, args.destName, "yellow")
end

function mod:EnergyShield()
	self:MessageOld(79050, "red", "alert")
end
