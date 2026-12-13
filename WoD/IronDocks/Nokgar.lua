--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Fleshrender Nok'gar", 1195, 1235)
if not mod then return end
mod:RegisterEnableMob(81297, 81305) -- Dreadfang, Fleshrender Nok'gar
mod:SetEncounterID(1749)
mod:SetRespawnTime(33)
mod:SetStage(1)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	["175755_icon"] = "ui-vehicles-button-exit-down-icon",
	["175755_desc"] = -10432,
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		"stages",
		{164426, "FLASH"}, -- Reckless Provocation
		164632, -- Burning Arrows
		166923, -- Barbed Arrow Barrage
		{164837, "ICON"}, -- Savage Mauling
		164835, -- Bloodletting Howl
		164734, -- Shredding Swipes
	}, {
		["stages"] = "general",
		[164426] = -10433, -- Fleshrender Nok'gar
		[164837] = -10437, -- Dreadfang
	}
end

function mod:OnBossEnable()
	-- Stages
	self:RegisterUnitEvent("UNIT_HEALTH", nil, "boss2")
	self:Log("SPELL_CAST_SUCCESS", "DismountClassic", 175755)

	-- Fleshrender Nok'gar
	self:Log("SPELL_CAST_SUCCESS", "BurningArrows", 164635)
	self:Log("SPELL_CAST_SUCCESS", "BarbedArrowBarrage", 166923)
	self:Log("SPELL_CAST_START", "RecklessProvocationInc", 164426)
	self:Log("SPELL_AURA_APPLIED", "RecklessProvocation", 164426)
	self:Log("SPELL_AURA_REMOVED", "RecklessProvocationOver", 164426)

	-- Dreadfang
	self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", nil, "boss2")
	self:Log("SPELL_CAST_SUCCESS", "SavageMauling", 164837)
	self:Log("SPELL_AURA_APPLIED", "SavageMaulingApplied", 164837)
	self:Log("SPELL_AURA_REMOVED", "SavageMaulingRemoved", 164837)
	self:Log("SPELL_CAST_SUCCESS", "BloodlettingHowl", 164835)
	self:Death("DreadfangDeath", 81297)
end

function mod:OnEngage()
	self:SetStage(1)
	self:Bar(164632, 15.9) -- Burning Arrows
	self:Bar(166923, 32.4) -- Barbed Arrow Barrage
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local burningArrowsCount = 1
local ferociousHowlCount = 1
local viciousSwingCount = 1
local savageLeapCount = 1
local massiveCleaveCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[164635] = {164635}, -- Burning Arrows
		[1321898] = {1321898}, -- Ferocious Howl
		[1321891] = {1321891}, -- Vicious Swing
		[1321893] = {1321893}, -- Savage Leap
		[175755] = {175755}, -- Dismount
		[1321875] = {1321875}, -- Massive Cleave
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{164632, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Burning Arrows
		{1321893, tip = CL.debuffTargetedNote:format(mod:SpellName(1321893))}, -- Savage Leap
		{1321875, tip = CL.debuffTargetedNote:format(mod:SpellName(1321875))}, -- Massive Cleave
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			164635, -- Burning Arrows
			1321898, -- Ferocious Howl
			1321891, -- Vicious Swing
			1321893, -- Savage Leap
			-- Stage 2
			175755, -- Dismount
			1321875, -- Massive Cleave
		}, {
			[175755] = CL.stage:format(2), -- Stage 2
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		burningArrowsCount = 1
		ferociousHowlCount = 1
		viciousSwingCount = 1
		savageLeapCount = 1
		massiveCleaveCount = 1
		activeBars = {}
		backupBars = {}
		self:SetStage(1)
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
	if self:GetStage() == 1 and (duration == 7 or duration == 9 or duration == 12 or duration == 22 or duration == 35) then -- stage 2 initial timers
		self:Dismount()
	end
	-- stage 1 repeating cycle: BA 5s, FH 8s, VS 15s, SL 18s
	-- stage 2 repeating cycle: BA 7s->11s, MC 9s, FH 12s->15s, SL 22s, VS 35s
	if duration == 5 or duration == 7 or duration == 11 then -- Burning Arrows
		barInfo = self:BurningArrowsTimeline(eventInfo)
	elseif duration == 8 or duration == 12 or (self:GetStage() == 2 and duration == 15) then -- Ferocious Howl
		barInfo = self:FerociousHowlTimeline(eventInfo)
	elseif (self:GetStage() == 1 and duration == 15) or duration == 35 then -- Vicious Swing
		barInfo = self:ViciousSwingTimeline(eventInfo)
	elseif duration == 18 or duration == 22 then -- Savage Leap
		barInfo = self:SavageLeapTimeline(eventInfo)
	elseif duration == 9 then -- Massive Cleave
		barInfo = self:MassiveCleaveTimeline(eventInfo)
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
			if barInfo.cancelCallback then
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

function mod:BurningArrowsTimeline(eventInfo) -- Burning Arrows
	local barText = CL.count:format(self:GetRename(164635), burningArrowsCount)
	self:CDBar(164635, eventInfo.duration, barText, nil, eventInfo.id)
	burningArrowsCount = burningArrowsCount + 1
	return {
		msg = barText,
		key = 164635,
		cancelCallback = function()
			burningArrowsCount = burningArrowsCount - 1
		end,
		callback = function()
			self:Message(164635, "yellow", barText)
			self:PlaySound(164635, "info")
		end
	}
end

function mod:FerociousHowlTimeline(eventInfo) -- Ferocious Howl
	local barText = CL.count:format(self:GetRename(1321898), ferociousHowlCount)
	self:CDBar(1321898, eventInfo.duration, barText, nil, eventInfo.id)
	ferociousHowlCount = ferociousHowlCount + 1
	return {
		msg = barText,
		key = 1321898,
		cancelCallback = function()
			ferociousHowlCount = ferociousHowlCount - 1
		end,
		callback = function()
			self:Message(1321898, "red", barText)
			self:PlaySound(1321898, "alert")
		end
	}
end

function mod:ViciousSwingTimeline(eventInfo) -- Vicious Swing
	local barText = CL.count:format(self:GetRename(1321891), viciousSwingCount)
	self:CDBar(1321891, eventInfo.duration, barText, nil, eventInfo.id)
	viciousSwingCount = viciousSwingCount + 1
	return {
		msg = barText,
		key = 1321891,
		cancelCallback = function()
			viciousSwingCount = viciousSwingCount - 1
		end,
		callback = function()
			self:Message(1321891, "purple", barText)
			self:PlaySound(1321891, "alert")
		end
	}
end

function mod:SavageLeapTimeline(eventInfo) -- Savage Leap
	local barText = CL.count:format(self:GetRename(1321893), savageLeapCount)
	self:CDBar(1321893, eventInfo.duration, barText, nil, eventInfo.id)
	savageLeapCount = savageLeapCount + 1
	return {
		msg = barText,
		key = 1321893,
		cancelCallback = function()
			savageLeapCount = savageLeapCount - 1
		end,
		callback = function()
			self:Message(1321893, "orange", barText)
			self:PlaySound(1321893, "alarm")
		end
	}
end

function mod:Dismount() -- Dismount
	self:SetStage(2)
	self:Message(175755, "cyan", nil, L["175755_icon"])
	self:PlaySound(175755, "long")
end

function mod:MassiveCleaveTimeline(eventInfo) -- Massive Cleave
	local barText = CL.count:format(self:GetRename(1321875), massiveCleaveCount)
	self:CDBar(1321875, eventInfo.duration, barText, nil, eventInfo.id)
	massiveCleaveCount = massiveCleaveCount + 1
	return {
		msg = barText,
		key = 1321875,
		callback = function()
			self:Message(1321875, "purple", barText)
			self:PlaySound(1321875, "alarm")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- General

function mod:UNIT_HEALTH(event, unit)
	if self:GetHealth(unit) < 55 then
		self:UnregisterUnitEvent(event, unit)
		self:Message("stages", "cyan", CL.soon:format(CL.stage:format(2)), false)
		self:PlaySound("stages", "info")
	end
end

function mod:DismountClassic(args)
	self:SetStage(2)
	self:Message("stages", "cyan", CL.stage:format(2), false)
	self:PlaySound("stages", "long")
	self:CDBar(164426, 16) -- Reckless Provocation
	self:Bar(164632, 14.6) -- Burning Arrows
	self:Bar(166923, 28) -- Barbed Arrow Barrage
	self:CDBar(164837, 10) -- Savage Mauling
end

-- Fleshrender Nok'gar

function mod:BurningArrows(args)
	self:Message(164632, "yellow")
	self:PlaySound(164632, "long")
	self:Bar(164632, self:GetStage() == 1 and 30.4 or 40.1)
end

function mod:BarbedArrowBarrage(args)
	self:Message(args.spellId, "yellow")
	self:PlaySound(args.spellId, "alert")
	self:Bar(args.spellId, self:GetStage() == 1 and 32.4 or 42.5)
end

function mod:RecklessProvocationInc(args)
	self:Bar(args.spellId, 42.5)
	self:Message(args.spellId, "orange", CL.incoming:format(args.spellName))
	self:PlaySound(args.spellId, "warning")
	self:Flash(args.spellId)
end

function mod:RecklessProvocation(args)
	self:Bar(args.spellId, 5, CL.onboss:format(args.spellName))
	self:Message(args.spellId, "orange")
	self:PlaySound(args.spellId, "warning")
end

function mod:RecklessProvocationOver(args)
	self:StopBar(CL.onboss:format(args.spellName))
	self:Message(args.spellId, "green", CL.over:format(args.spellName))
	self:PlaySound(args.spellId, "info")
end

-- Dreadfang

function mod:BloodlettingHowl(args)
	self:Message(args.spellId, "yellow")
	if self:Dispeller("enrage", true) then
		self:PlaySound(args.spellId, "warning")
	else
		self:PlaySound(args.spellId, "alert")
	end
	self:Bar(args.spellId, 25.5)
end

function mod:SavageMauling(args)
	self:CDBar(args.spellId, 10.7)
end

function mod:SavageMaulingApplied(args)
	self:TargetMessage(args.spellId, "red", args.destName)
	self:PlaySound(args.spellId, "alert")
	self:TargetBar(args.spellId, 6, args.destName)
	self:PrimaryIcon(args.spellId, args.destName)
end

function mod:SavageMaulingRemoved(args)
	self:StopBar(args.spellId, args.destName)
	self:PrimaryIcon(args.spellId)
end

function mod:UNIT_SPELLCAST_SUCCEEDED(_, _, _, spellId)
	if not self:IsSecret(spellId) and spellId == 164730 then
		self:Message(164734, "yellow")
		self:PlaySound(164734, "alarm")
		self:CDBar(164734, 17)
	end
end

function mod:DreadfangDeath()
	self:StopBar(164835) -- Bloodletting Howl
	self:StopBar(164734) -- Shredding Swipes
	self:StopBar(164837) -- Savage Mauling
end
