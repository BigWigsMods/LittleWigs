if not BigWigsLoader.isNext then return end -- XXX 12.2
--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Deepskar Foremen", 3062, 2913)
if not mod then return end
mod:SetEncounterID(3553)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local fracturingWreckingBallCount = 1
local diggingForTreasureCount = 1
local stoneStormCount = 1
local shinyShakedownCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

mod:SetRenames({
	[1310995] = {1310995, CL.you:format(mod:SpellName(1310995)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1310995, CL.you:format(mod:SpellName(1310995))}}, -- Fracturing Wrecking Ball
	[1324932] = {1324932}, -- Digging for Treasure
	[1320648] = {1320648}, -- Lustrous Azerite
	[1319664] = {1319664}, -- Stone Storm
	[1320215] = {1320215}, -- Shiny Shakedown
})

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	{1328157, tip = CL.debuffTargetedNote:format(mod:SpellName(1328157))}, -- Fracturing Wrecking Ball
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		1310995, -- Fracturing Wrecking Ball
		1324932, -- Digging for Treasure
		1320648, -- Lustrous Azerite
		1319664, -- Stone Storm
		1320215, -- Shiny Shakedown
	}
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	fracturingWreckingBallCount = 1
	diggingForTreasureCount = 1
	stoneStormCount = 1
	shinyShakedownCount = 1
	activeBars = {}
	backupBars = {}
	if self:ShouldShowBars() then
		self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_ADDED")
		self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED")
		self:RegisterEvent("ENCOUNTER_TIMELINE_EVENT_REMOVED")
		self:SendMessage("BigWigs_BlockBlizzMessages")
		self:RegisterEvent("ENCOUNTER_WARNING")
	end
end

function mod:OnBossDisable()
	self:SendMessage("BigWigs_AllowBlizzMessages")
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
	-- repeating cycle: FWB 5s->19s->10s->21s, DfT 12s, StS 44s, ShS 60s
	if duration == 5 or duration == 19 or duration == 10 or duration == 21 then -- Fracturing Wrecking Ball
		barInfo = self:FracturingWreckingBallTimeline(eventInfo)
	elseif duration == 12 then -- Digging for Treasure
		barInfo = self:DiggingForTreasureTimeline(eventInfo)
	elseif duration == 44 then -- Stone Storm
		barInfo = self:StoneStormTimeline(eventInfo)
	elseif duration == 60 then -- Shiny Shakedown
		barInfo = self:ShinyShakedownTimeline(eventInfo)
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

do
	local prevFracturingWreckingBall = 0

	function mod:ENCOUNTER_WARNING()
		if GetTime() - prevFracturingWreckingBall < 1 then -- Fracturing Wrecking Ball
			self:PersonalMessage(1310995, false, self:GetRename(1310995, 2))
		else -- Lustrous Azerite
			self:Message(1320648, "orange")
		end
	end

	function mod:FracturingWreckingBallTimeline(eventInfo) -- Fracturing Wrecking Ball
		local barText = CL.count:format(self:GetRename(1310995), fracturingWreckingBallCount)
		self:CDBar(1310995, eventInfo.duration, barText, nil, eventInfo.id)
		fracturingWreckingBallCount = fracturingWreckingBallCount + 1
		self:ScheduleCallback(eventInfo.id, eventInfo.duration, function()
			prevFracturingWreckingBall = GetTime()
			self:StopBar(barText)
			--self:PersonalMessageFromBlizzMessage(1310995, 1, false, self:GetRename(1310995, 2))
			self:Message(1310995, "yellow", barText)
			self:PlaySound(1310995, "alert")
		end)
		return {
			msg = barText,
			key = 1310995,
			--callback = function()
				-- the callback is late
			--end
		}
	end
end

function mod:DiggingForTreasureTimeline(eventInfo) -- Digging for Treasure
	local barText = CL.count:format(self:GetRename(1324932), diggingForTreasureCount)
	self:CDBar(1324932, eventInfo.duration, barText, nil, eventInfo.id)
	diggingForTreasureCount = diggingForTreasureCount + 1
	return {
		msg = barText,
		key = 1324932,
		callback = function()
			self:Message(1324932, "red", barText)
			self:PlaySound(1324932, "info")
		end
	}
end

function mod:StoneStormTimeline(eventInfo) -- Stone Storm
	local barText = CL.count:format(self:GetRename(1319664), stoneStormCount)
	self:CDBar(1319664, eventInfo.duration, barText, nil, eventInfo.id)
	stoneStormCount = stoneStormCount + 1
	return {
		msg = barText,
		key = 1319664,
		callback = function()
			self:Message(1319664, "orange", barText)
			self:PlaySound(1319664, "alarm")
		end
	}
end

function mod:ShinyShakedownTimeline(eventInfo) -- Shiny Shakedown
	local barText = CL.count:format(self:GetRename(1320215), shinyShakedownCount)
	self:CDBar(1320215, eventInfo.duration, barText, nil, eventInfo.id)
	shinyShakedownCount = shinyShakedownCount + 1
	return {
		msg = barText,
		key = 1320215,
		callback = function()
			self:Message(1320215, "cyan", barText)
			self:PlaySound(1320215, "long")
		end
	}
end
