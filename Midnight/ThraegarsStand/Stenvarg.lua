if not BigWigsLoader.isNext then return end -- XXX 12.2
--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Stenvarg", 3062, 2915)
if not mod then return end
mod:SetEncounterID(3555)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local impaleCount = 1
local lastImpale = 0
local massacreCount = 1
local titanicBolaCount = 1
local titanCaltropsCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

mod:SetRenames({
	[1321321] = {1321321, CL.you:format(mod:SpellName(1321321)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1321321, CL.you:format(mod:SpellName(1321321))}}, -- Impale
	[1321403] = {1321403, CL.cast:format(mod:SpellName(1321403)), notes = {CL.generalNote, CL.castTimerNote}, original = false}, -- Crushing Leap
	[1321503] = {1321503}, -- Massacre
	[1321866] = {1321866}, -- Titanic Bola
	[1331567] = {1331567}, -- Titan Caltrops
})

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	{1321373, tip = CL.debuffFailureNote}, -- Impaled
	{1322394}, -- Thraegar Remains
	{1321870, tip = CL.debuffTargetedNote:format(mod:SpellName(1321870))}, -- Titanic Bola
	{1329128, tip = CL.debuffGroupAfterCastNote:format(mod:SpellName(1321866))}, -- Titanic Bola
	{1331585, soundOnApplied = "underyou", difficulty = "mythic", tip = CL.debuffUnderYouNote}, -- Titan Caltrops
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		1321321, -- Impale
		{1321403, "CASTBAR"}, -- Crushing Leap
		1321503, -- Massacre
		1321866, -- Titanic Bola
		1331567, -- Titan Caltrops
	}, {
		[1331567] = CL.mythic, -- Titan Caltrops (Mythic)
	}
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	impaleCount = 1
	lastImpale = 0
	massacreCount = 1
	titanicBolaCount = 1
	titanCaltropsCount = 1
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
	-- repeating cycle: 8s->31s Impale, 21s->42s Massacre, 27s Titan Caltrops, 34s Titanic Bola
	-- TODO Venerating Reprisal 15s channel on boss
	if duration == 8 or duration == 31 then -- Impale
		barInfo = self:ImpaleTimeline(eventInfo)
	elseif duration == 21 or duration == 42 then -- Massacre
		barInfo = self:MassacreTimeline(eventInfo)
	elseif duration == 27 then -- Titan Caltrops
		barInfo = self:TitanCaltropsTimeline(eventInfo)
	elseif duration == 34 then -- Titanic Bola
		barInfo = self:TitanicBolaTimeline(eventInfo)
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

function mod:UNIT_SPELLCAST_START(event, unit) -- Crushing Leap
	local elapsed = GetTime() - lastImpale
	if elapsed >= 4 and elapsed <= 7 then -- Crushing Leap cast start (~5.3s after Impale begins)
		-- TODO at the end of this cast are 2x `[Thraegar Remains] fly off of Stenvarg's belt!`
		self:UnregisterUnitEvent(event, unit)
		self:Message(1321403, "orange")
		self:CastBar(1321403, 4.5, 2)
		self:PlaySound(1321403, "info")
	end
end

function mod:ImpaleTimeline(eventInfo) -- Impale
	local barText = CL.count:format(self:GetRename(1321321), impaleCount)
	self:CDBar(1321321, eventInfo.duration, barText, nil, eventInfo.id)
	impaleCount = impaleCount + 1
	return {
		msg = barText,
		key = 1321321,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1321321, 1, false, self:GetRename(1321321, 2))
			lastImpale = GetTime()
			self:RegisterUnitEvent("UNIT_SPELLCAST_START", nil, "boss1") -- Crushing Leap follows ~5.3s later
			self:Message(1321321, "red", barText)
			self:PlaySound(1321321, "alert")
		end
	}
end

function mod:MassacreTimeline(eventInfo) -- Massacre
	local barText = CL.count:format(self:GetRename(1321503), massacreCount)
	self:CDBar(1321503, eventInfo.duration, barText, nil, eventInfo.id)
	massacreCount = massacreCount + 1
	return {
		msg = barText,
		key = 1321503,
		callback = function()
			self:Message(1321503, "purple", barText)
			self:PlaySound(1321503, "alert")
		end
	}
end

function mod:TitanicBolaTimeline(eventInfo) -- Titanic Bola
	local barText = CL.count:format(self:GetRename(1321866), titanicBolaCount)
	self:CDBar(1321866, eventInfo.duration, barText, nil, eventInfo.id)
	titanicBolaCount = titanicBolaCount + 1
	return {
		msg = barText,
		key = 1321866,
		callback = function()
			self:Message(1321866, "yellow", barText)
			self:PlaySound(1321866, "info")
		end
	}
end

function mod:TitanCaltropsTimeline(eventInfo) -- Titan Caltrops
	local barText = CL.count:format(self:GetRename(1331567), titanCaltropsCount)
	self:CDBar(1331567, eventInfo.duration, barText, nil, eventInfo.id)
	titanCaltropsCount = titanCaltropsCount + 1
	return {
		msg = barText,
		key = 1331567,
		callback = function()
			self:Message(1331567, "orange", barText)
			self:PlaySound(1331567, "alarm")
		end
	}
end
