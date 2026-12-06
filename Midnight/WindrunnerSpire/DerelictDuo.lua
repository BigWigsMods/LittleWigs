--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Derelict Duo", 2805, 2656)
if not mod then return end
mod:SetEncounterID(3057)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local splatteringSpewCount = 1
local boneHackCount = 1
local curseofDarknessCount = 1
local debilitatingShriekCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

mod:SetRenames({
	[472745] = {CL.spread}, -- Splattering Spew (Spread)
	[472888] = {CL.tank_hit}, -- Bone Hack (Tank Hit)
	[474105] = {CL.curse, CL.you:format(CL.curse), notes = {CL.generalNote, CL.messageOnYouNote}, original = {474105, CL.you:format(mod:SpellName(474105))}}, -- Curse of Darkness (Curse)
	[472736] = {CL.group_damage}, -- Debilitating Shriek (Group Damage)
	[472793] = {CL.you:format(mod:SpellName(472793)), notes = {CL.messageOnYouNote}, original = CL.you:format(mod:SpellName(472793))}, -- Heaving Yank
})

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	{472777, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Gunk Splatter
	{472793, soundOnApplied = "warning"}, -- Heaving Yank
	{472888, note = CL.tank_hit}, -- Bone Hack
	{474129, soundOnApplied = "alarm", note = CL.spread}, -- Splattering Spew
	{1253834, dispel = "curse", soundOnApplied = "info", tip = CL.preDebuffNote}, -- Curse of Darkness
	{1215803, dispel = "curse", soundOnApplied = "alarm", tip = CL.mainDebuffNote}, -- Curse of Darkness
	{1282272, tip = CL.postDebuffNote:format(CL.extra:format(mod:SpellName(474129), CL.spread))}, -- Splattered
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		472745, -- Splattering Spew
		{472888, "TANK_HEALER"}, -- Bone Hack
		{474105, "ME_ONLY_EMPHASIZE"}, -- Curse of Darkness
		472736, -- Debilitating Shriek
		{472793, "ME_ONLY_EMPHASIZE"}, -- Heaving Yank
	}
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	splatteringSpewCount = 1
	boneHackCount = 1
	curseofDarknessCount = 1
	debilitatingShriekCount = 1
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

function mod:OnWin()
	activeBars = {}
end

--------------------------------------------------------------------------------
-- Timeline Event Handlers
--

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 2)
	local barInfo
	if duration == 8 or duration == 27.33 then -- Splattering Spew
		barInfo = self:SplatteringSpewTimeline(eventInfo)
	elseif duration == 17.33 then -- Bone Hack
		barInfo = self:BoneHackTimeline(eventInfo)
	elseif duration == 22.67 then -- Curse of Darkness
		barInfo = self:CurseofDarknessTimeline(eventInfo)
	elseif duration == 48 then -- Debilitating Shriek
		-- TODO suppress at end of fight
		barInfo = self:DebilitatingShriekTimeline(eventInfo)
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
			if not self:IsWiping() and barInfo.cancelCallback then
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

function mod:SplatteringSpewTimeline(eventInfo) -- Spread
	local barText = CL.count:format(self:GetRename(472745), splatteringSpewCount)
	self:CDBar(472745, eventInfo.duration, barText, nil, eventInfo.id)
	splatteringSpewCount = splatteringSpewCount + 1
	return {
		msg = barText,
		key = 472745,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(472745, "orange", barText) -- Everyone gets it
			--self:PlaySound(472745, "alarm") -- PA sound
		end
	}
end

function mod:BoneHackTimeline(eventInfo) -- Tank Hit
	local barText = CL.count:format(self:GetRename(472888), boneHackCount)
	self:CDBar(472888, eventInfo.duration, barText, nil, eventInfo.id)
	boneHackCount = boneHackCount + 1
	return {
		msg = barText,
		key = 472888,
		callback = function()
			self:Message(472888, "purple", barText)
			self:PlaySound(472888, "alarm")
		end
	}
end

function mod:CurseofDarknessTimeline(eventInfo) -- Curse
	local barText = CL.count:format(self:GetRename(474105), curseofDarknessCount)
	self:CDBar(474105, eventInfo.duration, barText, nil, eventInfo.id)
	curseofDarknessCount = curseofDarknessCount + 1
	return {
		msg = barText,
		key = 474105,
		callback = function()
			self:PersonalMessageFromBlizzMessage(474105, 1, false, self:GetRename(474105, 2))
			self:Message(474105, "red", barText)
			self:PlaySound(474105, "alert")
		end
	}
end

function mod:DebilitatingShriekTimeline(eventInfo) -- Group Damage
	local barText = CL.count:format(self:GetRename(472736), debilitatingShriekCount)
	self:CDBar(472736, eventInfo.duration, barText, nil, eventInfo.id)
	debilitatingShriekCount = debilitatingShriekCount + 1
	return {
		msg = barText,
		key = 472736,
		cancelCallback = function()
			self:PersonalMessageFromBlizzMessage(472793, 1, false) -- Heaving Yank
			self:Message(472736, "yellow", barText)
			self:PlaySound(472736, "long")
		end
	}
end
