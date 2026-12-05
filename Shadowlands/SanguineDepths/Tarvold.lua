--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Executor Tarvold", 2284, 2415)
if not mod then return end
mod:RegisterEnableMob(162103) -- Executor Tarvold
mod:SetEncounterID(2361)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		-- General
		{322554, "SAY"}, -- Castigate
		322574, -- Coalesce Manifestation
		{328494, "DISPEL"}, -- Sintouched Anima
		-- Fleeting Manifestation
		323551, -- Residue
	}, {
		[322554] = "general",
		[323551] = -21883, -- Fleeting Manifestation
	}
end

function mod:OnBossEnable()
	self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", nil, "boss1")
	self:Log("SPELL_CAST_START", "Castigate", 322554)
	self:Log("SPELL_AURA_APPLIED", "SintouchedAnimaApplied", 328494)
	self:Log("SPELL_AURA_APPLIED", "Residue", 323573)
	self:Log("SPELL_PERIODIC_DAMAGE", "Residue", 323573)
	self:Log("SPELL_PERIODIC_MISSED", "Residue", 323573)
	self:Death("FleetingManifestationDeath", 165556)
end

function mod:OnEngage()
	self:Bar(322554, 4.7) -- Castigate
	self:CDBar(322574, 10.8) -- Coalesce Manifestation
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local castigateCount = 1
local coalesceManifestationCount = 1
local count30 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1321786] = {1321786, CL.you:format(mod:SpellName(1321786)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1321786, CL.you:format(mod:SpellName(1321786))}}, -- Castigate
		[1331437] = {1331437}, -- Coalesce Manifestation
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{322554, soundOnApplied = "alarm", tip = CL.debuffPossibleAfterCastNote:format(mod:SpellName(1321786))}, -- Castigate
		{328494, soundOnApplied = "warning", difficulty = "mythic", tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(328494))}, -- Sintouched Anima
		{1320913, header = 165556, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Residue
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1321786, -- Castigate
			1331437, -- Coalesce Manifestation
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		castigateCount = 1
		coalesceManifestationCount = 1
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
end

--------------------------------------------------------------------------------
-- Timeline Event Handlers
--

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	-- initial: Ca 6s, CM 18s
	-- follow-ups: Ca 30s, CM 30s
	if duration == 6 or (duration == 30 and not self:IsWiping() and count30 % 2 == 1) then -- Castigate
		barInfo = self:CastigateTimeline(eventInfo)
	elseif duration == 18 or (duration == 30 and not self:IsWiping() and count30 % 2 == 0) then -- Coalesce Manifestation
		barInfo = self:CoalesceManifestationTimeline(eventInfo)
	elseif not self:IsWiping() then
		self:ErrorForTimelineEvent(eventInfo)
		backupBars[eventInfo.id] = true
		self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
		local state = C_EncounterTimeline.GetEventState(eventInfo.id)
		if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
			self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
		end
	end
	if duration == 30 and not self:IsWiping() then
		count30 = count30 + 1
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

function mod:CastigateTimeline(eventInfo) -- Castigate
	local barText = CL.count:format(self:GetRename(1321786), castigateCount)
	self:CDBar(1321786, eventInfo.duration, barText, nil, eventInfo.id)
	castigateCount = castigateCount + 1
	return {
		msg = barText,
		key = 1321786,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1321786, 1, false, self:GetRename(1321786, 2))
			self:Message(1321786, "orange", barText)
			self:PlaySound(1321786, "alert")
		end
	}
end

function mod:CoalesceManifestationTimeline(eventInfo) -- Coalesce Manifestation
	local barText = CL.count:format(self:GetRename(1331437), coalesceManifestationCount)
	self:CDBar(1331437, eventInfo.duration, barText, nil, eventInfo.id)
	coalesceManifestationCount = coalesceManifestationCount + 1
	return {
		msg = barText,
		key = 1331437,
		callback = function()
			self:Message(1331437, "yellow", barText)
			self:PlaySound(1331437, "info")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

do
	local prevGUID = nil
	function mod:UNIT_SPELLCAST_SUCCEEDED(_, _, castGUID, spellId)
		if not self:IsSecret(spellId) and spellId == 322573 and prevGUID ~= castGUID then -- Coalesce Manifestation
			prevGUID = castGUID
			self:Message(322574, "yellow") -- Coalesce Manifestation
			self:CDBar(322574, 30) -- Coalesce Manifestation
			self:PlaySound(322574, "info") -- Coalesce Manifestation
		end
	end
end

do
	local function printTarget(self, name, guid)
		self:TargetMessage(322554, "orange", name)
		if self:Me(guid) then
			self:Say(322554, nil, nil, "Castigate")
		end
		self:PlaySound(322554, "alert", nil, name)
	end

	function mod:Castigate(args)
		self:GetUnitTarget(printTarget, 0.4, args.sourceGUID)
		self:Bar(args.spellId, 20.7)
	end
end

function mod:SintouchedAnimaApplied(args)
	if self:Me(args.destGUID) or self:Dispeller("curse", nil, args.spellId) then
		self:TargetMessage(args.spellId, "yellow", args.destName)
		self:PlaySound(args.spellId, "info", nil, args.destName)
	end
end

do
	local prev = 0
	function mod:Residue(args)
		if self:Me(args.destGUID) then
			local t = args.time
			if t - prev > 1.5 then
				prev = t
				self:PersonalMessage(323551, "underyou") -- Residue
				self:PlaySound(323551, "underyou") -- Residue
			end
		end
	end
end

function mod:FleetingManifestationDeath(args)
	self:Message(323551, "orange") -- Residue
	self:PlaySound(323551, "alert") -- Residue
end
