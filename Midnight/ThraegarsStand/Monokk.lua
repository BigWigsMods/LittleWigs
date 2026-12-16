if not BigWigsLoader.isNext then return end -- XXX 12.2
--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Monokk", 3062, 2914)
if not mod then return end
mod:SetEncounterID(3554)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local ruptureSpiresCount = 1
local reverberatingSmashCount = 1
local chargedQuakeCount = 1
local shapeAzeriteCount = 1
local count5 = 1
local count18 = 1
local count23 = 1
local count30 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

mod:SetRenames({
	[1323219] = {1323219}, -- Rupture Spires
	[1323499] = {1323499}, -- Reverberating Smash
	[1323664] = {1323664, CL.you:format(mod:SpellName(1323664)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1323664, CL.you:format(mod:SpellName(1323664))}}, -- Charged Quake
	[1330194] = {1330194}, -- Shape Azerite
})

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	{1327386, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Resonating Echo
	{1323663, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1323664))}, -- Charged Quake
	{1335986, tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(1323664))}, -- Charged Echo
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		1323219, -- Rupture Spires
		1323499, -- Reverberating Smash
		1323664, -- Charged Quake
		1330194, -- Shape Azerite
	}, {
		[1330194] = CL.mythic, -- Shape Azerite (Mythic)
	}
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	ruptureSpiresCount = 1
	reverberatingSmashCount = 1
	chargedQuakeCount = 1
	shapeAzeriteCount = 1
	count5 = 1
	count18 = 1
	count23 = 1
	count30 = 1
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
	if self:Mythic() then
		-- initial timers: RuS 5s->45s, ReS 11s->38s, CQ 17s->18s, SA 30s->25s (2nd timer for each ability always canceled)
		-- then repeating cycle: ReS 5s->23s->23s, RuS 10s->30s, CQ 18s->18s, SA 30s->30s (last timer for each ability is always canceled)
		if duration == 45 or duration == 38 or duration == 25 then
			return -- always canceled
		elseif (duration == 5 and count5 == 1) or duration == 10 then -- Rupture Spires
			if duration == 5 then
				count5 = count5 + 1
			end
			barInfo = self:RuptureSpiresTimeline(eventInfo)
		elseif duration == 11 or (duration == 5 and count5 > 1) or duration == 23 then -- Reverberating Smash
			if duration == 5 then
				count5 = count5 + 1
			elseif duration == 23 and count23 % 2 == 0 then
				count23 = count23 + 1
				return -- 2nd 23 always canceled
			elseif duration == 23 then
				count23 = count23 + 1
			end
			barInfo = self:ReverberatingSmashTimeline(eventInfo)
		elseif duration == 17 or duration == 18 then -- Charged Quake
			if duration == 18 and count18 % 2 == 1 then
				count18 = count18 + 1
				return -- initial and 2nd 18 always canceled
			elseif duration == 18 then
				count18 = count18 + 1
			end
			barInfo = self:ChargedQuakeTimeline(eventInfo)
		elseif (duration == 30 and not self:IsWiping()) then -- Shape Azerite
			if count30 > 1 and count30 % 3 ~= 2 then
				count30 = count30 + 1
				return -- 2nd and 3rd 30 always canceled (Rupture Spires placeholder + 2nd Shape Azerite)
			end
			count30 = count30 + 1
			barInfo = self:ShapeAzeriteTimeline(eventInfo)
		elseif not self:IsWiping() then
			self:ErrorForTimelineEvent(eventInfo)
			backupBars[eventInfo.id] = true
			self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
			local state = C_EncounterTimeline.GetEventState(eventInfo.id)
			if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
				self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
			end
		end
	else -- Normal, Heroic
		-- TODO, no Shape Azerite
		if not self:IsWiping() then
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

function mod:RuptureSpiresTimeline(eventInfo) -- Rupture Spires
	local barText = CL.count:format(self:GetRename(1323219), ruptureSpiresCount)
	self:CDBar(1323219, eventInfo.duration, barText, nil, eventInfo.id)
	ruptureSpiresCount = ruptureSpiresCount + 1
	return {
		msg = barText,
		key = 1323219,
		callback = function()
			self:Message(1323219, "orange", barText)
			self:PlaySound(1323219, "alarm")
		end
	}
end

function mod:ReverberatingSmashTimeline(eventInfo) -- Reverberating Smash
	local barText = CL.count:format(self:GetRename(1323499), reverberatingSmashCount)
	self:CDBar(1323499, eventInfo.duration, barText, nil, eventInfo.id)
	reverberatingSmashCount = reverberatingSmashCount + 1
	return {
		msg = barText,
		key = 1323499,
		callback = function()
			self:Message(1323499, "purple", barText)
			self:PlaySound(1323499, "alert")
		end
	}
end

function mod:ChargedQuakeTimeline(eventInfo) -- Charged Quake
	local barText = CL.count:format(self:GetRename(1323664), chargedQuakeCount)
	self:CDBar(1323664, eventInfo.duration, barText, nil, eventInfo.id)
	chargedQuakeCount = chargedQuakeCount + 1
	return {
		msg = barText,
		key = 1323664,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1323664, 3, false, self:GetRename(1323664, 2))
			self:Message(1323664, "red", barText)
			self:PlaySound(1323664, "info")
		end
	}
end

function mod:ShapeAzeriteTimeline(eventInfo) -- Shape Azerite
	local barText = CL.count:format(self:GetRename(1330194), shapeAzeriteCount)
	self:CDBar(1330194, eventInfo.duration, barText, nil, eventInfo.id)
	shapeAzeriteCount = shapeAzeriteCount + 1
	return {
		msg = barText,
		key = 1330194,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1330194, "cyan", barText)
			self:PlaySound(1330194, "long")
		end
	}
end
