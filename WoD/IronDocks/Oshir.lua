--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Oshir", 1195, 1237)
if not mod then return end
mod:RegisterEnableMob(79852)
mod:SetEncounterID(1750)
mod:SetRespawnTime(33)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	freed = "Freed after %.1f sec!",
	wolves = "Wolves",
	rylak = "Rylak",
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{162415, "ICON"}, -- Time to Feed
		178124, -- Breakout
		161256, -- Primal Assault
	}
end

function mod:OnBossEnable()
	self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", nil, "boss1")
	self:Log("SPELL_AURA_APPLIED", "TimeToFeed", 162415)
	self:Log("SPELL_AURA_REMOVED", "TimeToFeedOver", 162415)
end

function mod:OnEngage()
	self:CDBar(161256, 7.4) -- Primal Assault
	self:CDBar(178124, 18.3, CL.other:format(self:SpellName(178124), L.wolves)) -- Breakout: Wolves
	self:CDBar(162415, 39) -- Time to Feed
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local rupturingPounceCount = 1
local eruptingStompCount = 1
local deafeningRoarCount = 1
local breakoutCount = 1
local count29 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1327315] = {1327315}, -- Rupturing Pounce
		[1327307] = {1327307, CL.you:format(mod:SpellName(1327307)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1327307, CL.you:format(mod:SpellName(1327307))}}, -- Erupting Stomp
		[1322330] = {1322330}, -- Deafening Roar
		[1322377] = {1322377}, -- Breakout
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1327307, tip = CL.debuffTargetedNote:format(mod:SpellName(1327307))}, -- Erupting Stomp
		{1327313}, -- Erupting Stomp (TODO tip)
		{178156, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote:format(mod:SpellName(178156))}, -- Acid Splash
		{178139, header = 89012, tip = CL.debuffTargetedNote:format(mod:SpellName(178139))}, -- Fixate (Ravenous Wolf)
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1327315, -- Rupturing Pounce
			1327307, -- Erupting Stomp
			1322330, -- Deafening Roar
			1322377, -- Breakout
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		rupturingPounceCount = 1
		eruptingStompCount = 1
		deafeningRoarCount = 1
		breakoutCount = 1
		count29 = 1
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
	-- repeating cycle: RP 5->29s, ES 12->29s, DR 24s, BO 53s
	if duration == 5 or (duration == 29 and count29 % 2 == 1) then -- Rupturing Pounce
		barInfo = self:RupturingPounceTimeline(eventInfo)
	elseif duration == 12 or (duration == 29 and count29 % 2 == 0) then -- Erupting Stomp
		barInfo = self:EruptingStompTimeline(eventInfo)
	elseif duration == 24 then -- Deafening Roar
		barInfo = self:DeafeningRoarTimeline(eventInfo)
	elseif duration == 53 then -- Breakout
		barInfo = self:BreakoutTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if duration == 29 then
		count29 = count29 + 1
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

function mod:RupturingPounceTimeline(eventInfo) -- Rupturing Pounce
	local barText = CL.count:format(self:GetRename(1327315), rupturingPounceCount)
	self:CDBar(1327315, eventInfo.duration, barText, nil, eventInfo.id)
	rupturingPounceCount = rupturingPounceCount + 1
	return {
		msg = barText,
		key = 1327315,
		callback = function()
			self:Message(1327315, "orange", barText)
			self:PlaySound(1327315, "alarm")
		end
	}
end

function mod:EruptingStompTimeline(eventInfo) -- Erupting Stomp
	local barText = CL.count:format(self:GetRename(1327307), eruptingStompCount)
	self:CDBar(1327307, eventInfo.duration, barText, nil, eventInfo.id)
	eruptingStompCount = eruptingStompCount + 1
	return {
		msg = barText,
		key = 1327307,
		callback = function()
			-- TODO needs cancelCallback instead?
			self:PersonalMessageFromBlizzMessage(1327307, 4, false, self:GetRename(1327307, 2))
			self:Message(1327307, "red", barText)
			self:PlaySound(1327307, "alarm")
		end
	}
end

function mod:DeafeningRoarTimeline(eventInfo) -- Deafening Roar
	local barText = CL.count:format(self:GetRename(1322330), deafeningRoarCount)
	self:CDBar(1322330, eventInfo.duration, barText, nil, eventInfo.id)
	deafeningRoarCount = deafeningRoarCount + 1
	return {
		msg = barText,
		key = 1322330,
		callback = function()
			self:Message(1322330, "yellow", barText)
			self:PlaySound(1322330, "alert")
		end
	}
end

function mod:BreakoutTimeline(eventInfo) -- Breakout
	local barText = CL.count:format(self:GetRename(1322377), breakoutCount)
	self:CDBar(1322377, eventInfo.duration, barText, nil, eventInfo.id)
	breakoutCount = breakoutCount + 1
	return {
		msg = barText,
		key = 1322377,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1322377, "cyan", barText)
			self:PlaySound(1322377, "info")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:UNIT_SPELLCAST_SUCCEEDED(_, _, _, spellId)
	if not self:IsSecret(spellId) and spellId == 178126 then -- Breakout (Rylak Skyterror)
		self:Message(178124, "yellow", CL.other:format(self:SpellName(178124), L.rylak)) -- Breakout: Rylak
		self:PlaySound(178124, "alert")
		self:CDBar(178124, 40, CL.other:format(self:SpellName(178124), L.wolves)) -- Breakout: Wolves
	elseif not self:IsSecret(spellId) and spellId == 178128 then -- Breakout (Ravenous Wolf)
		self:Message(178124, "yellow", CL.other:format(self:SpellName(178124), L.wolves)) -- Breakout: Wolves
		self:PlaySound(178124, "alert")
		self:CDBar(178124, 40, CL.other:format(self:SpellName(178124), L.rylak)) -- Breakout: Rylak
	elseif not self:IsSecret(spellId) and spellId == 162769 then -- Hamstring Backflip
		self:Message(161256, "orange") -- Primal Assault
		self:PlaySound(161256, "alarm")
		self:CDBar(161256, 26.8)
	end
end

do
	local t = 0
	function mod:TimeToFeed(args)
		t = args.time
		self:TargetMessage(args.spellId, "red", args.destName)
		self:PlaySound(args.spellId, "long", nil, args.destName)
		self:TargetBar(args.spellId, 20, args.destName)
		self:PrimaryIcon(args.spellId, args.destName)
		self:StopBar(args.spellId)
	end

	function mod:TimeToFeedOver(args)
		self:Message(args.spellId, "green", L.freed:format(args.time - t))
		self:PlaySound(args.spellId, "info")
		self:PrimaryIcon(args.spellId)
		self:StopBar(args.spellId, args.destName)
		self:CDBar(args.spellId, 47.4)
	end
end
