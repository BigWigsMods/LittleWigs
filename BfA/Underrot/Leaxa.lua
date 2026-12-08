--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Elder Leaxa", 1841, 2157)
if not mod then return end
mod:RegisterEnableMob(131318) -- Elder Leaxa
mod:SetEncounterID(2111)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local bloodMirrorCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		260879, -- Blood Bolt
		260894, -- Creeping Rot
		264603, -- Blood Mirror
		264757, -- Sanguine Feast
	}, {
		[260879] = "general",
		[264757] = "heroic",
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_START", "BloodBolt", 260879)
	self:Log("SPELL_CAST_START", "CreepingRot", 260894)
	self:Log("SPELL_CAST_START", "BloodMirror", 264603)
	-- Heroic+
	self:Log("SPELL_CAST_START", "SanguineFeast", 264757)
end

function mod:OnEngage()
	bloodMirrorCount = 1
	if not self:Normal() then
		self:CDBar(264757, 6.2) -- Sanguine Feast
	end
	self:CDBar(260894, 12.2) -- Creeping Rot
	self:CDBar(264603, 15.5, CL.count:format(self:SpellName(264603), bloodMirrorCount)) -- Blood Mirror (1)
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local taintOfGhuunCount = 1
local sanguineFeastCount = 1
local count15 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1328533] = {1328533, CL.you:format(mod:SpellName(1328533)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1328533, CL.you:format(mod:SpellName(1328533))}}, -- Taint of G'huun
		[264747] = {264747}, -- Sanguine Feast
		[264603] = {264603}, -- Blood Mirror
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1328539, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Corrupted Blood
		{1328533, tip = CL.debuffHitByCastNote:format(mod:SpellName(1328533))}, -- Taint of G'huun
		{1328535, tip = CL.debuffFailureSafeZoneNote}, -- Sanguine Rupture
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1328533, -- Taint of G'huun
			264747, -- Sanguine Feast
			264603, -- Blood Mirror
		}, {
			[264603] = CL.mythic, -- Blood Mirror (Mythic)
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		taintOfGhuunCount = 1
		sanguineFeastCount = 1
		bloodMirrorCount = 1
		count15 = 1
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
	if self:Mythic() then
		-- repeating cycle: ToG 5s -> 23s, BM 15s, SF 20s -> 15s
		if duration == 5 or duration == 23 then -- Taint of G'huun
			barInfo = self:TaintOfGhuunTimeline(eventInfo)
		elseif duration == 20 or (duration == 15 and count15 % 2 == 0) then -- Sanguine Feast
			barInfo = self:SanguineFeastTimeline(eventInfo)
		elseif (duration == 15 and count15 % 2 == 1) then -- TODO Blood Mirror
			barInfo = self:BloodMirrorTimeline(eventInfo)
		elseif not self:IsWiping() then
			self:ErrorForTimelineEvent(eventInfo)
			backupBars[eventInfo.id] = true
			self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
			local state = C_EncounterTimeline.GetEventState(eventInfo.id)
			if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
				self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
			end
		end
		if duration == 15 then
			count15 = count15 + 1
		end
	else -- Normal, Heroic
		-- repeating cycle: ToG 5s -> 23s, SF 20s -> 15s
		if duration == 5 or duration == 23 then -- Taint of G'huun
			barInfo = self:TaintOfGhuunTimeline(eventInfo)
		elseif duration == 20 or duration == 15 then -- Sanguine Feast
			barInfo = self:SanguineFeastTimeline(eventInfo)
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

function mod:TaintOfGhuunTimeline(eventInfo) -- Taint of G'huun
	local barText = CL.count:format(self:GetRename(1328533), taintOfGhuunCount)
	self:CDBar(1328533, eventInfo.duration, barText, nil, eventInfo.id)
	taintOfGhuunCount = taintOfGhuunCount + 1
	return {
		msg = barText,
		key = 1328533,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1328533, 4, false, self:GetRename(1328533, 2))
			self:Message(1328533, "yellow", barText)
			self:PlaySound(1328533, "info")
		end
	}
end

function mod:SanguineFeastTimeline(eventInfo) -- Sanguine Feast
	local barText = CL.count:format(self:GetRename(264747), sanguineFeastCount)
	self:CDBar(264747, eventInfo.duration, barText, nil, eventInfo.id)
	sanguineFeastCount = sanguineFeastCount + 1
	return {
		msg = barText,
		key = 264747,
		callback = function()
			self:Message(264747, "orange", barText)
			self:PlaySound(264747, "alarm")
		end
	}
end

function mod:BloodMirrorTimeline(eventInfo) -- Blood Mirror
	local barText = CL.count:format(self:GetRename(264603), bloodMirrorCount)
	self:CDBar(264603, eventInfo.duration, barText, nil, eventInfo.id)
	bloodMirrorCount = bloodMirrorCount + 1
	return {
		msg = barText,
		key = 264603,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(264603, "cyan", barText)
			self:PlaySound(264603, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

do
	local prev = 0
	function mod:BloodBolt(args)
		if args.time - prev > 2 then
			prev = args.time
			self:Message(args.spellId, "red")
			local _, interruptReady = self:Interrupter()
			if interruptReady then
				self:PlaySound(args.spellId, "alert")
			end
		end
	end
end

do
	local prev = 0
	function mod:CreepingRot(args)
		local t = args.time
		if t - prev > 2 then
			prev = t
			self:Message(args.spellId, "yellow")
			self:PlaySound(args.spellId, "alarm")
		end
		if self:MobId(args.sourceGUID) == 131318 then -- Elder Leaxa, Effigies cast this too
			self:CDBar(args.spellId, 15.4)
		end
	end
end

function mod:BloodMirror(args)
	local bloodMirrorMessage = CL.count:format(args.spellName, bloodMirrorCount)
	self:StopBar(bloodMirrorMessage)
	self:Message(args.spellId, "cyan", bloodMirrorMessage)
	bloodMirrorCount = bloodMirrorCount + 1
	self:CDBar(args.spellId, 47.4, CL.count:format(args.spellName, bloodMirrorCount))
	self:PlaySound(args.spellId, "long")
end

function mod:SanguineFeast(args)
	self:Message(args.spellId, "orange")
	if self:MobId(args.sourceGUID) == 131318 then -- Elder Leaxa, Effigies cast this too
		self:CDBar(args.spellId, 30.1)
	end
	self:PlaySound(args.spellId, "alarm")
end
