--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Degentrius", 2811, 2662)
if not mod then return end
mod:SetEncounterID(3074)
mod:SetRespawnTime(30)

--------------------------------------------------------------------------------
-- Locals
--

local unstableVoidEssenceCount = 1
local hulkingFragmentCount = 1
local voidRayCount = 1
local devouringEntropyCount = 1 -- XXX remove in 12.2
local count24 = 1 -- XXX remove in 12.2
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Renames
--

if BigWigsLoader.isNext then
	mod:SetRenames({
		[1215067] = { -- Unstable Void Essence (Bouncing Ball)
			CL.bouncing_ball, CL.incoming:format(CL.bouncing_ball),
			notes = {CL.generalNote, CL.messageCastStartNote},
			original = {1215067, CL.incoming:format(mod:SpellName(1215067))}
		},
		[1280106] = {1280106}, -- Hulking Fragment
		[1332555] = {1332555}, -- Void Ray
	})
else -- XXX remove in 12.2
	mod:SetRenames({
		[1280106] = {CL.tank_debuff}, -- Hulking Fragment (Tank Debuff)
		[1215893] = { -- Devouring Entropy (Debuffs (Orbs))
			CL.extra:format(CL.debuffs, CL.orbs), CL.you:format(CL.orbs),
			notes = {CL.generalNote, CL.messageOnYouNote},
			original = {1215893, CL.you:format(mod:SpellName(1215893))}
		},
		[1215067] = { -- Unstable Void Essence (Bouncing Ball)
			CL.bouncing_ball, CL.incoming:format(CL.bouncing_ball),
			notes = {CL.generalNote, CL.messageCastStartNote},
			original = {1215067, CL.incoming:format(mod:SpellName(1215067))}
		},
	})
end

--------------------------------------------------------------------------------
-- Auras
--

if BigWigsLoader.isNext then
	mod:SetAuraData({
		{1215161, soundOnApplied = "warning", note = CL.bouncing_ball, tip = CL.debuffFailureGroupSoakNote:format(mod:SpellName(1215067))}, -- Void Destruction
		{1269631, tip = CL.debuffFailureMoveFromCastNote:format(mod:SpellName(1332555))}, -- Entropy Orb
		{1214714, soundOnApplied = "warning", difficulty = "mythic", tip = CL.debuffHitByCastNote:format(mod:SpellName(1214714))}, -- Void Torrent
	})
else -- XXX remove in 12.2
	mod:SetAuraData({
		{1215161, soundOnAppliedDose = "none", note = CL.bouncing_ball, tip = CL.debuffFailureNote}, -- Void Destruction
		{1215897, soundOnApplied = "warning", note = CL.orbs}, -- Devouring Entropy
		{1269631, mechanic = "rooted", note = CL.orbs, tip = CL.debuffFailureNote}, -- Entropy Orb
		{1284627, dispel = "magic", soundOnAppliedDose = "none", tip = CL.debuffTankAfterCastNote:format(CL.extra:format(mod:SpellName(1280106), CL.tank_debuff))}, -- Umbral Splinters
		{1284633, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Stygian Ichor
	})
end

--------------------------------------------------------------------------------
-- Initialization
--

if BigWigsLoader.isNext then
	function mod:GetOptions()
		return {
			1215067, -- Unstable Void Essence
			1280106, -- Hulking Fragment
			1332555, -- Void Ray
		}
	end
else -- XXX remove in 12.2
	function mod:GetOptions()
		return {
			1280106, -- Hulking Fragment
			{1215893, "ME_ONLY_EMPHASIZE"}, -- Devouring Entropy
			1215067, -- Unstable Void Essence
		}
	end
end

mod:UseCustomTimers(true)
function mod:OnEncounterStart()
	unstableVoidEssenceCount = 1
	hulkingFragmentCount = 1
	voidRayCount = 1
	devouringEntropyCount = 1
	count24 = 1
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
	if BigWigsLoader.isNext then
		-- Mythic:
		-- opening sequence:
		-- UVE: 16s -> 24s
		-- HF: 18s -> 14s -> 23s
		-- VR: 28s -> 15s -> 6s -> 6s
		-- follow-up repeating sequence:
		-- UVE: 3s
		-- VR: 6s -> 6s -> 6s
		-- HF: 18s
		-- XXX Normal same as Mythic but also with fake pre-12.2 initial timers: 7s HF, 13s DE, 16s UVE + 2s VR follow-ups
		if self:Normal() and (duration == 7 or duration == 13 or duration == 2) then return end -- broken/fake timers
		if duration == 16 or duration == 24 or duration == 3 then -- Unstable Void Essence
			barInfo = self:UnstableVoidEssenceTimeline(eventInfo)
		elseif duration == 18 or duration == 14 or duration == 23 then -- Hulking Fragment
			barInfo = self:HulkingFragmentTimeline(eventInfo)
		elseif duration == 28 or duration == 15 or duration == 6 then -- Void Ray
			barInfo = self:VoidRayTimeline(eventInfo)
		elseif not self:IsWiping() then
			self:ErrorForTimelineEvent(eventInfo)
			backupBars[eventInfo.id] = true
			self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
			local state = C_EncounterTimeline.GetEventState(eventInfo.id)
			if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
				self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
			end
		end
	else -- XXX remove in 12.2
		if self:Mythic() then
			if duration == 3 or ((duration == 24 or duration == 22) and count24 % 3 == 1) then -- Hulking Fragment
				barInfo = self:HulkingFragmentTimeline(eventInfo)
			elseif duration == 9 or ((duration == 24 or duration == 22) and count24 % 3 == 2) then -- Devouring Entropy
				barInfo = self:DevouringEntropyTimeline(eventInfo)
			elseif duration == 15 or ((duration == 24 or duration == 22) and count24 % 3 == 0) then -- Unstable Void Essence
				barInfo = self:UnstableVoidEssenceTimeline(eventInfo)
			elseif not self:IsWiping() then
				self:ErrorForTimelineEvent(eventInfo)
				backupBars[eventInfo.id] = true
				self:SendMessage("BigWigs_StartBar", nil, nil, ("[B] %s"):format(eventInfo.spellName), eventInfo.duration, eventInfo.iconFileID, eventInfo.maxQueueDuration, nil, eventInfo.id, eventInfo.id)
				local state = C_EncounterTimeline.GetEventState(eventInfo.id)
				if state == 1 then -- Enum.EncounterTimelineEventState.Paused = 1
					self:SendMessage("BigWigs_PauseBar", nil, nil, eventInfo.id)
				end
			end
			-- TODO presumed hotfix 22 -> 24, confirm and clean up old timer
			if duration == 24 or duration == 22 then
				count24 = count24 + 1
			end
		else -- Normal
			if duration == 7 or duration == 15 then -- Hulking Fragment
				barInfo = self:HulkingFragmentTimeline(eventInfo)
			elseif duration == 13 or duration == 20 then -- Devouring Entropy
				barInfo = self:DevouringEntropyTimeline(eventInfo)
			elseif duration == 16 or duration == 31 then -- Unstable Void Essence
				barInfo = self:UnstableVoidEssenceTimeline(eventInfo)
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

function mod:UnstableVoidEssenceTimeline(eventInfo) -- Bouncing Ball
	local barText = CL.count:format(self:GetRename(1215067), unstableVoidEssenceCount)
	local messageText = CL.count:format(self:GetRename(1215067, 2), unstableVoidEssenceCount)
	self:CDBar(1215067, eventInfo.duration, barText, nil, eventInfo.id)
	unstableVoidEssenceCount = unstableVoidEssenceCount + 1
	return {
		msg = barText,
		key = 1215067,
		callback = function()
			self:StopBlizzMessages(1)
			self:Message(1215067, "red", messageText)
			self:PlaySound(1215067, "info")
		end
	}
end

function mod:HulkingFragmentTimeline(eventInfo) -- Hulking Fragment
	local barText = CL.count:format(self:GetRename(1280106), hulkingFragmentCount)
	self:CDBar(1280106, eventInfo.duration, barText, nil, eventInfo.id)
	hulkingFragmentCount = hulkingFragmentCount + 1
	return {
		msg = barText,
		key = 1280106,
		callback = function()
			self:Message(1280106, "orange", barText)
			self:PlaySound(1280106, "alarm")
		end
	}
end

function mod:VoidRayTimeline(eventInfo) -- Void Ray
	local barText = CL.count:format(self:GetRename(1332555), voidRayCount)
	self:CDBar(1332555, eventInfo.duration, barText, nil, eventInfo.id)
	voidRayCount = voidRayCount + 1
	return {
		msg = barText,
		key = 1332555,
		callback = function()
			self:Message(1332555, "yellow", barText)
			self:PlaySound(1332555, "alert")
		end
	}
end

do -- XXX remove in 12.2
	local function IfOnMe(self)
		self:PlaySound(1215893, "warning", nil, self:UnitName("player")) -- Debuff was demoted from being a PA
	end
	function mod:DevouringEntropyTimeline(eventInfo) -- XXX remove in 12.2
		local barText = CL.count:format(self:GetRename(1215893), devouringEntropyCount)
		self:CDBar(1215893, eventInfo.duration, barText, nil, eventInfo.id)
		devouringEntropyCount = devouringEntropyCount + 1
		return {
			msg = barText,
			key = 1215893,
			callback = function()
				self:PersonalMessageFromBlizzMessage(1215893, 2, false, self:GetRename(1215893, 2), nil, nil, IfOnMe)
			end
		}
	end
end
