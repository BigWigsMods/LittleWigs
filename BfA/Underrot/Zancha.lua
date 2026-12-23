--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Sporecaller Zancha", 1841, 2130)
if not mod then return end
mod:RegisterEnableMob(131383)
mod:SetEncounterID(2112)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local festeringHarvestCount = 1
local shockwaveCount = 1
local upheavalCount = 1
local volatilePodsCount = 1

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		259732, -- Festering Harvest
		259830, -- Boundless Rot
		272457, -- Shockwave
		{259718, "SAY", "SAY_COUNTDOWN"}, -- Upheaval
		273285, -- Volatile Pods
	}, {
		[259732] = "general",
		[273285] = "heroic",
	}
end

function mod:OnBossEnable()
	self:Log("SPELL_CAST_START", "FesteringHarvest", 259732)
	self:Log("SPELL_CAST_SUCCESS", "BoundlessRot", 259830)
	self:Log("SPELL_CAST_START", "Shockwave", 272457)
	self:Log("SPELL_AURA_APPLIED", "UpheavalApplied", 259718)
	self:Log("SPELL_AURA_REMOVED", "UpheavalRemoved", 259718)

	-- Heroic+
	self:Log("SPELL_CAST_SUCCESS", "VolatilePods", 273285)
end

function mod:OnEngage()
	festeringHarvestCount = 1
	shockwaveCount = 1
	upheavalCount = 1
	volatilePodsCount = 1
	if self:Normal() then
		self:CDBar(272457, 10.5) -- Shockwave
		self:CDBar(259718, 16.0) -- Upheaval
		self:CDBar(259732, 46.0, CL.count:format(self:SpellName(259732), festeringHarvestCount)) -- Festering Harvest
	else -- Heroic, Mythic
		self:CDBar(272457, 10.6) -- Shockwave
		self:CDBar(259718, 16.6) -- Upheaval
		self:CDBar(273285, 21.6) -- Volatile Pods
		self:CDBar(259732, 45.9, CL.count:format(self:SpellName(259732), festeringHarvestCount)) -- Festering Harvest
	end
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local count17 = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[272457] = {272457}, -- Shockwave
		[259717] = {259717, CL.you:format(mod:SpellName(259717)), notes = {CL.generalNote, CL.messageOnYouNote}, original = {259717, CL.you:format(mod:SpellName(259717))}}, -- Upheaval
		[273271] = {273271}, -- Volatile Pods
		[259732] = {259732}, -- Festering Harvest
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{259718, tip = CL.debuffTargetedNote:format(mod:SpellName(259718))}, -- Upheaval
		{273226, soundOnAppliedDose = "none", tip = CL.plus:format(CL.debuffWalkIntoObjectNote:format(mod:SpellName(273271)), CL.debuffHitByCastNote:format(mod:SpellName(273271)))}, -- Decaying Spores
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			272457, -- Shockwave
			259717, -- Upheaval
			273271, -- Volatile Pods
			259732, -- Festering Harvest
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		shockwaveCount = 1
		upheavalCount = 1
		volatilePodsCount = 1
		festeringHarvestCount = 1
		count17 = 1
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
		-- repeating cycle: SW 10s->17s, UV 14s->17s, VP 16->17->13, VP/FH 46s
		-- the Volatile Pods 46 is really Festering Harvest
		if duration == 10 or (duration == 17 and count17 % 3 == 1) then -- Shockwave
			barInfo = self:ShockwaveTimeline(eventInfo)
		elseif duration == 14 or (duration == 17 and count17 % 3 == 2) then -- Upheaval
			barInfo = self:UpheavalTimeline(eventInfo)
		elseif duration == 16 or (duration == 17 and count17 % 3 == 0) or duration == 13 then -- Volatile Pods
			barInfo = self:VolatilePodsTimeline(eventInfo)
		elseif duration == 46 then -- Festering Harvest
			barInfo = self:FesteringHarvestTimeline(eventInfo)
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
		-- repeating cycle: SW 10s->17s, UV 14s->17s, VP/FH 46s
		-- the Volatile Pods 46 is really Festering Harvest
		if duration == 10 or (duration == 17 and count17 % 2 == 1) then -- Shockwave
			barInfo = self:ShockwaveTimeline(eventInfo)
		elseif duration == 14 or (duration == 17 and count17 % 2 == 0) then -- Upheaval
			barInfo = self:UpheavalTimeline(eventInfo)
		elseif duration == 46 then -- Festering Harvest
			barInfo = self:FesteringHarvestTimeline(eventInfo)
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
	if duration == 17 then
		count17 = count17 + 1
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

function mod:ShockwaveTimeline(eventInfo) -- Shockwave
	local barText = CL.count:format(self:GetRename(272457), shockwaveCount)
	self:CDBar(272457, eventInfo.duration, barText, nil, eventInfo.id)
	shockwaveCount = shockwaveCount + 1
	return {
		msg = barText,
		key = 272457,
		callback = function()
			self:Message(272457, "purple", barText)
			self:PlaySound(272457, "alert")
		end
	}
end

function mod:UpheavalTimeline(eventInfo) -- Upheaval
	local barText = CL.count:format(self:GetRename(259717), upheavalCount)
	self:CDBar(259717, eventInfo.duration, barText, nil, eventInfo.id)
	upheavalCount = upheavalCount + 1
	return {
		msg = barText,
		key = 259717,
		callback = function()
			self:PersonalMessageFromBlizzMessage(259717, 4, false, self:GetRename(259717, 2))
			self:Message(259717, "orange", barText)
			self:PlaySound(259717, "alarm")
		end
	}
end

function mod:VolatilePodsTimeline(eventInfo) -- Volatile Pods
	local barText = CL.count:format(self:GetRename(273271), volatilePodsCount)
	self:CDBar(273271, eventInfo.duration, barText, nil, eventInfo.id)
	volatilePodsCount = volatilePodsCount + 1
	return {
		msg = barText,
		key = 273271,
		callback = function()
			self:Message(273271, "yellow", barText)
			self:PlaySound(273271, "info")
		end
	}
end

function mod:FesteringHarvestTimeline(eventInfo) -- Festering Harvest
	local barText = CL.count:format(self:GetRename(259732), festeringHarvestCount)
	self:CDBar(259732, eventInfo.duration, barText, nil, eventInfo.id)
	festeringHarvestCount = festeringHarvestCount + 1
	self:ScheduleCallback(eventInfo.id, eventInfo.duration, function()
		self:StopBar(barText)
		self:Message(259732, "red", barText)
		self:PlaySound(259732, "long")
	end)
	return {
		msg = barText,
		key = 259732,
		callback = function() -- callback never fires
			self:Error("Festering Harvest now has a callback")
		end,
		cancelCallback = function()
			self:CancelCallback(eventInfo.id)
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:FesteringHarvest(args)
	local festeringHarvestMessage = CL.count:format(args.spellName, festeringHarvestCount)
	self:StopBar(festeringHarvestMessage)
	self:Message(args.spellId, "red", festeringHarvestMessage)
	self:PlaySound(args.spellId, "alarm")
	festeringHarvestCount = festeringHarvestCount + 1
	if self:Normal() then
		self:CDBar(args.spellId, 55.9, CL.count:format(args.spellName, festeringHarvestCount))
	else
		self:Bar(args.spellId, 51.1, CL.count:format(args.spellName, festeringHarvestCount))
	end
end

function mod:BoundlessRot(args)
	self:Message(args.spellId, "cyan")
	self:PlaySound(args.spellId, "info", "watchstep")
	-- doesn't need its own timer, it occurs immediately on pull and
	-- 3.5s after each Festering Harvest after that.
end

function mod:Shockwave(args)
	self:Message(args.spellId, "purple")
	self:PlaySound(args.spellId, "alert")
	shockwaveCount = shockwaveCount + 1
	if self:Normal() then
		if shockwaveCount == 2 then
			self:Bar(args.spellId, 14.6)
		elseif shockwaveCount == 4 then
			self:Bar(args.spellId, 30.4)
		elseif shockwaveCount % 2 == 0 then
			self:Bar(args.spellId, 40.1)
		else
			self:Bar(args.spellId, 15.8)
		end
	else -- Heroic, Mythic
		if shockwaveCount == 2 then
			self:Bar(args.spellId, 14.6)
		elseif shockwaveCount == 3 then
			self:Bar(args.spellId, 45.1)
		elseif shockwaveCount % 2 == 0 then
			self:Bar(args.spellId, 20.7)
		else
			self:Bar(args.spellId, 30.4)
		end
	end
end

do
	local playerList = {}
	local prev = 0
	function mod:UpheavalApplied(args)
		local t = args.time
		if t - prev > 1 then
			prev = t
			-- Upheaval gets double cast by the boss if there's more than 1 person alive,
			-- so just use the debuff application with a throttle for the timer.
			playerList = {}
			upheavalCount = upheavalCount + 1
			if self:Normal() then
				if upheavalCount == 3 then
					self:Bar(args.spellId, 30.4)
				elseif upheavalCount % 3 == 0 then
					self:Bar(args.spellId, 24.3)
				else
					self:Bar(args.spellId, 15.8)
				end
			else -- Heroic, Mythic
				if upheavalCount == 3 then
					self:Bar(args.spellId, 24.3)
				elseif upheavalCount % 2 == 0 then
					self:Bar(args.spellId, 20.7)
				else
					self:Bar(args.spellId, 30.4)
				end
			end
		end
		playerList[#playerList + 1] = args.destName
		if self:Me(args.destGUID) then
			self:PlaySound(args.spellId, "warning", "runout")
			self:Say(args.spellId, nil, nil, "Upheaval")
			self:SayCountdown(args.spellId, 6)
		end
		self:TargetsMessage(args.spellId, "orange", playerList, 2)
	end
end

function mod:UpheavalRemoved(args)
	if self:Me(args.destGUID) then
		self:CancelSayCountdown(args.spellId)
		self:PersonalMessage(args.spellId, "underyou")
		self:PlaySound(args.spellId, "alarm", nil, args.destName)
	end
end

-- Heroic+

do
	local prev = 0
	function mod:VolatilePods(args)
		local t = args.time
		if t - prev > 2 then -- throttle because each of the 4 Volatile Pod NPCs casts this simultaneously
			prev = t
			self:Message(args.spellId, "yellow")
			self:PlaySound(args.spellId, "long")
			volatilePodsCount = volatilePodsCount + 1
			if volatilePodsCount == 4 then
				self:CDBar(args.spellId, 27.9)
			else
				self:CDBar(args.spellId, 25.5)
			end
		end
	end
end
