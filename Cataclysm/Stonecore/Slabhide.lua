
--------------------------------------------------------------------------------
-- Module declaration
--

local mod, CL = BigWigs:NewBoss("Slabhide", 725, 111)
if not mod then return end
mod:RegisterEnableMob(43214)
mod:SetEncounterID(1059)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		{80801, "FLASH"}, -- Lava Pool
		92265, -- Crystal Storm
	}, {
		[80801] = "general",
		[92265] = "heroic",
	}
end

function mod:OnBossEnable()
	-- Normal
	self:Log("SPELL_AURA_APPLIED", "LavaPool", 80801)

	-- Heroic
	self:Log("SPELL_CAST_START", "CrystalStorm", 92265)
	self:Log("SPELL_AURA_APPLIED", "CrystalStormBegun", 92265)
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local eruptingRoarCount = 1
local crystallineFractureCount = 1
local stoneBreathCount = 1
local wingsOfRuinCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1323140] = {1323140}, -- Erupting Roar
		[1324993] = {1324993, CL.you:format(mod:SpellName(1324993)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {1324993, CL.you:format(mod:SpellName(1324993))}}, -- Crystalline Fracture
		[1329822] = {1329822}, -- Stone Breath
		[1326268] = {1326268}, -- Wings of Ruin
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1324994, tip = CL.debuffDotAfterCastNote:format(mod:SpellName(1324993))}, -- Crystalline Fracture
		{1329822, tip = CL.debuffTargetedNote:format(mod:SpellName(1329822))}, -- Stone Breath
		{1329823, tip = CL.debuffHitByCastNote:format(mod:SpellName(1329822))}, -- Stone Breath
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			1323140, -- Erupting Roar
			1324993, -- Crystalline Fracture
			1329822, -- Stone Breath
			1326268, -- Wings of Ruin
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		eruptingRoarCount = 1
		crystallineFractureCount = 1
		stoneBreathCount = 1
		wingsOfRuinCount = 1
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
	-- repeating cycle (33s): ER 5s, CF 10s, SB 18s, WoR 25s
	if duration == 5 then -- Erupting Roar
		barInfo = self:EruptingRoarTimeline(eventInfo)
	elseif duration == 10 then -- Crystalline Fracture
		barInfo = self:CrystallineFractureTimeline(eventInfo)
	elseif duration == 18 then -- Stone Breath
		barInfo = self:StoneBreathTimeline(eventInfo)
	elseif duration == 25 then -- Wings of Ruin
		barInfo = self:WingsOfRuinTimeline(eventInfo)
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

function mod:EruptingRoarTimeline(eventInfo) -- Erupting Roar
	local barText = CL.count:format(self:GetRename(1323140), eruptingRoarCount)
	self:CDBar(1323140, eventInfo.duration, barText, nil, eventInfo.id)
	eruptingRoarCount = eruptingRoarCount + 1
	return {
		msg = barText,
		key = 1323140,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1323140, "orange", barText)
			self:PlaySound(1323140, "alarm")
		end
	}
end

function mod:CrystallineFractureTimeline(eventInfo) -- Crystalline Fracture
	local barText = CL.count:format(self:GetRename(1324993), crystallineFractureCount)
	self:CDBar(1324993, eventInfo.duration, barText, nil, eventInfo.id)
	crystallineFractureCount = crystallineFractureCount + 1
	return {
		msg = barText,
		key = 1324993,
		callback = function()
			self:PersonalMessageFromBlizzMessage(1324993, 3, false, self:GetRename(1324993, 2))
			self:Message(1324993, "red", barText)
			self:PlaySound(1324993, "alert")
		end
	}
end

function mod:StoneBreathTimeline(eventInfo) -- Stone Breath
	local barText = CL.count:format(self:GetRename(1329822), stoneBreathCount)
	self:CDBar(1329822, eventInfo.duration, barText, nil, eventInfo.id)
	stoneBreathCount = stoneBreathCount + 1
	return {
		msg = barText,
		key = 1329822,
		callback = function()
			self:Message(1329822, "purple", barText)
			self:PlaySound(1329822, "alarm")
		end
	}
end

function mod:WingsOfRuinTimeline(eventInfo) -- Wings of Ruin
	local barText = CL.count:format(self:GetRename(1326268), wingsOfRuinCount)
	self:CDBar(1326268, eventInfo.duration, barText, nil, eventInfo.id)
	wingsOfRuinCount = wingsOfRuinCount + 1
	return {
		msg = barText,
		key = 1326268,
		callback = function()
			self:Message(1326268, "yellow", barText)
			self:PlaySound(1326268, "long")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:LavaPool(args)
	if self:Me(args.destGUID) then
		self:TargetMessageOld(args.spellId, args.destName, "blue", "alarm")
		self:Flash(args.spellId)
	end
end

function mod:CrystalStorm(args)
	self:MessageOld(args.spellId, "red", "alert", CL.casting:format(args.spellName))
	self:Bar(args.spellId, 2.5, CL.cast:format(args.spellName))
end

function mod:CrystalStormBegun(args)
	self:Bar(args.spellId, 6)
end
