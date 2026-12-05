--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Kryxis the Voracious", 2284, 2388)
if not mod then return end
mod:RegisterEnableMob(162100) -- Kryxis the Voracious
mod:SetEncounterID(2360)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local viciousHeadbuttCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{319650, "TANK_HEALER"}, -- Vicious Headbutt
		319654, -- Hungering Drain
		{319713, "SAY"}, -- Juggernaut Rush
		319685, -- Severing Smash
	}
end

function mod:OnBossEnable()
	self:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE")
	self:Log("SPELL_CAST_START", "ViciousHeadbutt", 319650)
	self:Log("SPELL_CAST_SUCCESS", "HungeringDrain", 319654)
	self:Log("SPELL_CAST_START", "SeveringSmash", 319685)
end

function mod:OnEngage()
	viciousHeadbuttCount = 1
	self:Bar(319650, 5.8) -- Vicious Headbutt
	self:Bar(319654, 10.6) -- Hungering Drain
	self:Bar(319713, 22.8) -- Juggernaut Rush
	self:Bar(319685, 32.5) -- Severing Smash
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local severingSmashCount = 1
local devourEssenceCount = 1
local juggernautShockwaveCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[319685] = {319685, CL.you:format(mod:SpellName(319685)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {319685, CL.you:format(mod:SpellName(319685))}}, -- Severing Smash
		[319650] = {319650}, -- Vicious Headbutt
		[1320573] = {1320573}, -- Devour Essence
		[1320391] = {1320391}, -- Juggernaut Shockwave
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{319687, soundOnApplied = "info", soundOnAppliedDose = "info", difficulty = "mythic", tip = CL.debuffWalkIntoObjectNote:format(mod:SpellName(319684))}, -- Essence Absorption
		{1320211, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Severed Essence
		{1320222, tip = CL.debuffTargetedNote:format(mod:SpellName(319685))}, -- Severing Smash
		{1320229, soundOnAppliedDose = "none", tip = CL.debuffDotAfterCastNote:format(mod:SpellName(319685))}, -- Severing Smash
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			319685, -- Severing Smash
			319650, -- Vicious Headbutt
			1320573, -- Devour Essence
			1320391, -- Juggernaut Shockwave
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		severingSmashCount = 1
		viciousHeadbuttCount = 1
		devourEssenceCount = 1
		juggernautShockwaveCount = 1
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
	local duration = self:RoundNumber(eventInfo.duration, 1)
	local barInfo
	-- initial: SS 8s, VH 14s, DE 22s
	-- repeating cycle: VH 18.5->24.5s, JS 24s, SS 36s, DE 51s
	if duration == 8 or duration == 36 then -- Severing Smash
		barInfo = self:SeveringSmashTimeline(eventInfo)
	elseif duration == 14 or duration == 18.5 or duration == 24.5 then -- Vicious Headbutt
		barInfo = self:ViciousHeadbuttTimeline(eventInfo)
	elseif duration == 22 or duration == 51 then -- Devour Essence
		barInfo = self:DevourEssenceTimeline(eventInfo)
	elseif duration == 24 then -- Juggernaut Shockwave
		barInfo = self:JuggernautShockwaveTimeline(eventInfo)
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

function mod:SeveringSmashTimeline(eventInfo) -- Severing Smash
	local barText = CL.count:format(self:GetRename(319685), severingSmashCount)
	self:CDBar(319685, eventInfo.duration, barText, nil, eventInfo.id)
	severingSmashCount = severingSmashCount + 1
	return {
		msg = barText,
		key = 319685,
		callback = function()
			self:PersonalMessageFromBlizzMessage(319685, 1, false, self:GetRename(319685, 2))
			self:Message(319685, "yellow", barText)
			self:PlaySound(319685, "info")
		end
	}
end

function mod:ViciousHeadbuttTimeline(eventInfo) -- Vicious Headbutt
	local barText = CL.count:format(self:GetRename(319650), viciousHeadbuttCount)
	self:CDBar(319650, eventInfo.duration, barText, nil, eventInfo.id)
	viciousHeadbuttCount = viciousHeadbuttCount + 1
	return {
		msg = barText,
		key = 319650,
		callback = function()
			self:Message(319650, "purple", barText)
			self:PlaySound(319650, "alert")
		end
	}
end

function mod:DevourEssenceTimeline(eventInfo) -- Devour Essence
	local barText = CL.count:format(self:GetRename(1320573), devourEssenceCount)
	self:CDBar(1320573, eventInfo.duration, barText, nil, eventInfo.id)
	devourEssenceCount = devourEssenceCount + 1
	return {
		msg = barText,
		key = 1320573,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1320573, "red", barText)
			self:PlaySound(1320573, "long")
		end
	}
end

function mod:JuggernautShockwaveTimeline(eventInfo) -- Juggernaut Shockwave
	local barText = CL.count:format(self:GetRename(1320391), juggernautShockwaveCount)
	self:CDBar(1320391, eventInfo.duration, barText, nil, eventInfo.id)
	juggernautShockwaveCount = juggernautShockwaveCount + 1
	return {
		msg = barText,
		key = 1320391,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1320391, "orange", barText)
			self:PlaySound(1320391, "alarm")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:CHAT_MSG_RAID_BOSS_EMOTE(_, msg, _, _, _, destName)
	if not self:IsSecret(msg) and msg:find("319713", nil, true) then
		self:TargetMessage(319713, "red", destName)
		self:Bar(319713, 36.4)
		local guid = self:UnitGUID(destName)
		if self:Me(guid) then
			self:Say(319713, nil, nil, "Juggernaut Rush")
		end
		self:PlaySound(319713, "alarm", nil, destName)
	end
end

function mod:ViciousHeadbutt(args)
	self:Message(args.spellId, "purple")
	self:Bar(args.spellId, viciousHeadbuttCount % 2 == 0 and 24.3 or 12.1)
	viciousHeadbuttCount = viciousHeadbuttCount + 1
	self:PlaySound(args.spellId, "alert")
end

function mod:HungeringDrain(args)
	self:Message(args.spellId, "orange")
	self:Bar(args.spellId, 36.4)
	self:PlaySound(args.spellId, "alert")
end

function mod:SeveringSmash(args)
	self:Message(args.spellId, "yellow")
	self:Bar(args.spellId, 36.4)
	self:PlaySound(args.spellId, "info")
end
