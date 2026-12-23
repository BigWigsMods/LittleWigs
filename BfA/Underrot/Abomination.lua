--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Unbound Abomination", 1841, 2158)
if not mod then return end
mod:RegisterEnableMob(133007, 134419) -- Unbound Abomination, Titan Keeper Hezrel
mod:SetEncounterID(2123)
mod:SetRespawnTime(20)

--------------------------------------------------------------------------------
-- Locals
--

local putridBloodList = {}
local visageRemaining = 6

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		"stages",
		{269301, "INFOBOX"}, -- Putrid Blood
		269843, -- Vile Expulsion
		269310, -- Cleansing Light
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_START", "VileExpulsion", 269843)
	self:Log("SPELL_CAST_START", "CleansingLight", 269310)
	self:Log("SPELL_AURA_APPLIED", "PutridBloodApplied", 269301)
	self:Log("SPELL_AURA_APPLIED_DOSE", "PutridBloodAppliedDose", 269301)
	self:Log("SPELL_AURA_REMOVED", "PutridBloodRemoved", 269301)
	self:RegisterUnitEvent("UNIT_POWER_UPDATE", nil, "boss1")
	self:Death("VisageDeath", 137103)
end

function mod:OnEngage()
	putridBloodList = {}
	visageRemaining = 6
	self:Bar(269843, 8.3) -- Vile Expulsion
	self:CDBar(269310, 18.0) -- Cleansing Light
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local cleansingLightCount = 1
local vileExpulsionCount = 1
local waveOfDecayCount = 1
local count27 = 1
local count28 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1331874] = {1331874}, -- Cleansing Light
		[269842] = {269842}, -- Vile Expulsion
		[1331889] = {1331889}, -- Wave of Decay
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{269301, soundOnAppliedDose = "none", tip = CL.debuffGroupAfterCastNote:format(mod:SpellName(269303))}, -- Putrid Blood
		{269838, soundOnApplied = "none", tip = CL.debuffUnderYouNote}, -- Lingering Corruption
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1331874, -- Cleansing Light
			269842, -- Vile Expulsion
			1331889, -- Wave of Decay
			-- TODO can we do something for 1331894 cast->channel by boss2?
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		cleansingLightCount = 1
		vileExpulsionCount = 1
		waveOfDecayCount = 1
		count27 = 1
		count28 = 1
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
	-- repeating cycle: CL 7s->24s->27s, VE 9s->27s->28s, WoD 19s->27s->28s
	if duration == 7 or duration == 24 or (duration == 27 and count27 % 3 == 0) then -- Cleansing Light
		barInfo = self:CleansingLightTimeline(eventInfo)
	elseif duration == 9 or (duration == 27 and count27 % 3 == 1) or (duration == 28 and count28 % 2 == 1) then -- Vile Expulsion
		barInfo = self:VileExpulsionTimeline(eventInfo)
	elseif duration == 19 or (duration == 27 and count27 % 3 == 2) or (duration == 28 and count28 % 2 == 0) then -- Wave of Decay
		barInfo = self:WaveOfDecayTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if duration == 27 then
		count27 = count27 + 1
	end
	if duration == 28 then
		count28 = count28 + 1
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

function mod:CleansingLightTimeline(eventInfo) -- Cleansing Light
	local barText = CL.count:format(self:GetRename(1331874), cleansingLightCount)
	self:CDBar(1331874, eventInfo.duration, barText, nil, eventInfo.id)
	cleansingLightCount = cleansingLightCount + 1
	return {
		msg = barText,
		key = 1331874,
		callback = function()
			self:Message(1331874, "green", barText)
			self:PlaySound(1331874, "long")
		end
	}
end

function mod:VileExpulsionTimeline(eventInfo) -- Vile Expulsion
	local barText = CL.count:format(self:GetRename(269842), vileExpulsionCount)
	self:CDBar(269842, eventInfo.duration, barText, nil, eventInfo.id)
	vileExpulsionCount = vileExpulsionCount + 1
	return {
		msg = barText,
		key = 269842,
		callback = function()
			self:Message(269842, "red", barText)
			self:PlaySound(269842, "warning")
		end
	}
end

function mod:WaveOfDecayTimeline(eventInfo) -- Wave of Decay
	local barText = CL.count:format(self:GetRename(1331889), waveOfDecayCount)
	self:CDBar(1331889, eventInfo.duration, barText, nil, eventInfo.id)
	waveOfDecayCount = waveOfDecayCount + 1
	return {
		msg = barText,
		key = 1331889,
		callback = function()
			self:Message(1331889, "yellow", barText)
			self:PlaySound(1331889, "info")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:VileExpulsion(args)
	self:Message(args.spellId, "red")
	self:Bar(args.spellId, 15.8)
	self:PlaySound(args.spellId, "warning")
end

function mod:CleansingLight(args)
	-- the boss frame for Titan Keeper Hezrel was removed, so target scanning is no longer possible
	self:Message(args.spellId, "green")
	-- use a CDBar because the Hezrel's casts can be delayed by the Purge Corruption channel
	if self:Normal() then
		self:CDBar(args.spellId, 16.2)
	else
		self:CDBar(args.spellId, 17.0)
	end
	self:PlaySound(args.spellId, "long")
end

function mod:PutridBloodApplied(args)
	if not next(putridBloodList) then
		self:OpenInfo(args.spellId, args.spellName)
	end
	putridBloodList[args.destName] = 1
	self:SetInfoByTable(args.spellId, putridBloodList)
end

function mod:PutridBloodAppliedDose(args)
	putridBloodList[args.destName] = args.amount
	self:SetInfoByTable(args.spellId, putridBloodList)

	-- 1 stack is applied every 8 seconds
	if self:Me(args.destGUID) and args.amount >= 4 and args.amount % 2 == 0 then
		self:StackMessage(args.spellId, "orange", args.destName, args.amount, 10)
		if args.amount < 9 then
			self:PlaySound(args.spellId, "alarm")
		else
			self:PlaySound(args.spellId, "warning")
		end
	end
end

function mod:PutridBloodRemoved(args)
	putridBloodList[args.destName] = nil
	if not next(putridBloodList) then
		self:CloseInfo(args.spellId)
	else
		self:SetInfoByTable(args.spellId, putridBloodList)
	end
end

function mod:UNIT_POWER_UPDATE(_, unit)
	if UnitPower(unit) == 0 then
		self:Message("stages", "yellow", CL.adds_spawning, false)
		self:PlaySound("stages", "info")
	end
end

function mod:VisageDeath()
	visageRemaining = visageRemaining - 1
	if visageRemaining > 0 then
		self:Message("stages", "cyan", CL.add_remaining:format(visageRemaining), false)
		self:PlaySound("stages", "info")
	end
end
