--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Cragmaw the Infested", 1841, 2131)
if not mod then return end
mod:RegisterEnableMob(131817) -- Cragmaw the Infested
mod:SetEncounterID(2118)
mod:SetRespawnTime(25)

--------------------------------------------------------------------------------
-- Locals
--

local chargeCount = 1
local tantrumCount = 1
local timeAddedToCharge = 0

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		260292, -- Charge
		260793, -- Indigestion
		260333, -- Tantrum
	}, {
		[260292] = "general",
		[260333] = "heroic",
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_START", "Charge", 260292)
	self:Log("SPELL_CAST_START", "Indigestion", 260793)
	-- Heroic+
	self:Log("SPELL_CAST_SUCCESS", "Tantrum", 260333)
end

function mod:OnEngage()
	chargeCount = 1
	tantrumCount = 1
	timeAddedToCharge = 0
	self:CDBar(260292, 8.2) -- Charge
	self:CDBar(260793, 19.3) -- Indigestion
	if not self:Normal() then
		self:CDBar(260333, 45.0, CL.count:format(self:SpellName(260333), tantrumCount)) -- Tantrum
	end
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local indigestionCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[260290] = {260290}, -- Charge
		[260793] = {260793}, -- Indigestion
		[260333] = {260333}, -- Tantrum
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{260455, header = 132051, soundOnAppliedDose = "none", tip = CL.debuffHitByCastNote:format(mod:SpellName(260455))}, -- Serrated Fangs (Blood Tick)
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			260290, -- Charge
			260793, -- Indigestion
			260333, -- Tantrum
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		chargeCount = 1
		indigestionCount = 1
		tantrumCount = 1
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
	-- repeating cycle (58s): Charge 8s -> 22s, Indigestion 18s, Tantrum 46s
	if duration == 8 or duration == 22 then -- Charge
		barInfo = self:ChargeTimeline(eventInfo)
	elseif duration == 18 then -- Indigestion
		barInfo = self:IndigestionTimeline(eventInfo)
	elseif duration == 46 then -- Tantrum
		barInfo = self:TantrumTimeline(eventInfo)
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

function mod:ChargeTimeline(eventInfo) -- Charge
	local barText = CL.count:format(self:GetRename(260290), chargeCount)
	self:CDBar(260290, eventInfo.duration, barText, nil, eventInfo.id)
	chargeCount = chargeCount + 1
	return {
		msg = barText,
		key = 260290,
		callback = function()
			self:Message(260290, "yellow", barText)
			self:PlaySound(260290, "alert")
		end
	}
end

function mod:IndigestionTimeline(eventInfo) -- Indigestion
	local barText = CL.count:format(self:GetRename(260793), indigestionCount)
	self:CDBar(260793, eventInfo.duration, barText, nil, eventInfo.id)
	indigestionCount = indigestionCount + 1
	return {
		msg = barText,
		key = 260793,
		callback = function()
			self:Message(260793, "purple", barText)
			self:PlaySound(260793, "alarm")
		end
	}
end

function mod:TantrumTimeline(eventInfo) -- Tantrum
	local barText = CL.count:format(self:GetRename(260333), tantrumCount)
	self:CDBar(260333, eventInfo.duration, barText, nil, eventInfo.id)
	tantrumCount = tantrumCount + 1
	return {
		msg = barText,
		key = 260333,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(260333, "orange", barText)
			self:PlaySound(260333, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:Charge(args)
	timeAddedToCharge = 0
	self:Message(args.spellId, "yellow")
	chargeCount = chargeCount + 1
	self:CDBar(args.spellId, 20.6)
	-- minimum 10.5s before Indigestion after Charge
	if self:BarTimeLeft(260793) < 10.5 then -- Indigestion
		self:CDBar(260793, {10.5, 43.0})
	end
	self:PlaySound(args.spellId, "alert")
end

function mod:Indigestion(args)
	self:Message(args.spellId, "purple")
	self:CDBar(args.spellId, 43.0)
	-- minimum 12.15s before Charge after Indigestion
	local chargeTimeLeft = self:BarTimeLeft(260292) -- Charge
	if chargeTimeLeft < 12.15 then -- Charge
		timeAddedToCharge = 12.15 - chargeTimeLeft
		self:CDBar(260292, {12.15, 20.6})
	end
	self:PlaySound(args.spellId, "alarm")
end

function mod:Tantrum(args)
	local tantrumMessage = CL.count:format(args.spellName, tantrumCount)
	self:StopBar(tantrumMessage)
	self:Message(args.spellId, "orange", tantrumMessage)
	tantrumCount = tantrumCount + 1
	self:CDBar(args.spellId, 44.9, CL.count:format(args.spellName, tantrumCount))
	if self:MythicPlus() then
		-- minimum 18.2 seconds before either ability can be cast
		if self:BarTimeLeft(260292) < 18.2 then -- Charge
			self:CDBar(260292, {18.2, 20.6})
		end
		if self:BarTimeLeft(260793) < 18.2 then -- Indigestion
			self:CDBar(260793, {18.2, 43.0})
		end
	else
		-- minimum 7.26 seconds before either ability can be cast, and
		-- additionally 7.26s is added to the Charge timer.
		local chargeTimeLeft = self:BarTimeLeft(260292) -- Charge
		if chargeTimeLeft > .1 and chargeTimeLeft > timeAddedToCharge then
			-- subtract any time added to Charge by Indigestion
			self:CDBar(260292, {chargeTimeLeft - timeAddedToCharge + 7.26, 27.86})
		else
			self:CDBar(260292, {7.26, 20.6})
		end
		if self:BarTimeLeft(260793) < 7.26 then -- Indigestion
			self:CDBar(260793, {7.26, 43.0})
		end
	end
	self:PlaySound(args.spellId, "long")
end
