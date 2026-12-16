--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Grimrail Enforcers", 1195, 1236)
if not mod then return end
mod:RegisterEnableMob(80805, 80808, 80816) -- Makogg Emberblade, Neesa Nox, Ahri'ok Dugru
mod:SetEncounterID(1748)
mod:SetRespawnTime(33)

--------------------------------------------------------------------------------
-- Locals
--

local firstBombSquadSent = false

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	sphere_fail_message = "Shield was broken - They're all healing :(",
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		163689, -- Sanguine Sphere
		163705, -- Abrupt Restoration
		{163740, "DISPEL"}, -- Tainted Blood
		163665, -- Flaming Slash
		165152, -- Lava Sweep
		163376, -- Malfunctioning Jumper Cables 9000-XL
		163390, -- Ogre Traps
		163379, -- Big Boom
	}, {
		[163689] = -10449, -- Ahri'ok Dugru
		[163665] = -10453, -- Makogg Emberblade
		[163376] = -10456, -- Neesa Nox
	}, {
		[163689] = CL.shield -- Sanguine Sphere (Shield)
	}
end

function mod:OnBossEnable()
	-- Makogg Emberblade
	self:Log("SPELL_CAST_START", "FlamingSlash", 163665)
	self:Log("SPELL_CAST_SUCCESS", "EncounterEvent", 181089) -- Lava Sweep
	self:Death("MakoggDeath", 80805)

	-- Ahri'ok Dugru
	self:Log("SPELL_AURA_APPLIED", "SanguineSphere", 163689)
	self:Log("SPELL_AURA_REMOVED", "SanguineSphereRemoved", 163689)
	self:Log("SPELL_AURA_APPLIED", "AbruptRestoration", 163705)
	self:Log("SPELL_AURA_APPLIED", "TaintedBloodApplied", 163740)
	self:Death("AhriokDeath", 80816)

	-- Neesa Nox
	self:Log("SPELL_CAST_START", "MalfunctioningJumperCables9000XL", 163376)
	self:Log("SPELL_CAST_SUCCESS", "OgreTraps", 163390)
	self:Log("SPELL_CAST_START", "BigBoom", 163379)
	self:Death("NeesaDeath", 80808)
end

function mod:OnEngage()
	firstBombSquadSent = false
	self:CDBar(163689, 28, CL.shield) -- Shield
	self:Bar(163665, 4.9) -- Flaming Slash
	self:Bar(163390, 12.9) -- Ogre Traps
	self:Bar(165152, 14.6) -- Lava Sweep
	self:Bar(163376, 24.3) -- Malfunctioning Jumper Cables 9000-XL
end

--------------------------------------------------------------------------------
-- Midnight Locals
--

local flamingSlashCount = 1
local burningBladeCount = 1
local bombsquadCount = 1
local bloodTeleportCount = 1
local activeBars = {}
local backupBars = {}

--------------------------------------------------------------------------------
-- Midnight Renames
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetRenames({
		[1321957] = {1321957}, -- Flaming Slash
		[1321947] = {1321947}, -- Burning Blade
		[1322002] = {1322002}, -- Bombsquad
		[1327301] = {1327301}, -- Blood Teleport
		[1322108] = {CL.casting:format(CL.shield)}, -- Sanguine Sphere
	})
end

--------------------------------------------------------------------------------
-- Midnight Auras
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	mod:SetAuraData({
		{1321957, tip = CL.debuffTargetedNote:format(mod:SpellName(1321957))}, -- Flaming Slash
		{1321995, header = 80875, tip = CL.debuffTargetedNote:format(mod:SpellName(1321995))}, -- Targeted Destruction (Bombsquad)
		{163740, soundOnAppliedDose = "none", tip = CL.debuffDotAfterCastNote:format(mod:SpellName(163740))}, -- Tainted Blood
	})
end

--------------------------------------------------------------------------------
-- Midnight Initialization
--

if BigWigsLoader.isNext then -- Midnight+ XXX swap to mod:Retail() in 12.2
	function mod:GetOptions()
		return {
			-- Makogg Emberblade
			1321957, -- Flaming Slash
			1321947, -- Burning Blade
			-- Neesa Nox
			1322002, -- Bombsquad
			-- Ahri'ok Dugru
			1327301, -- Blood Teleport
			1322108, -- Sanguine Sphere
		}, {
			[1321957] = -10453, -- Makogg Emberblade
			[1322002] = -10456, -- Neesa Nox
			[1327301] = -10449, -- Ahri'ok Dugru
		}
	end

	function mod:OnBossEnable()
	end

	mod:UseCustomTimers(true)
	function mod:OnEncounterStart()
		flamingSlashCount = 1
		burningBladeCount = 1
		bombsquadCount = 1
		bloodTeleportCount = 1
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
end

--------------------------------------------------------------------------------
-- Timeline Event Handlers
--

function mod:ENCOUNTER_TIMELINE_EVENT_ADDED(_, eventInfo)
	if eventInfo.source ~= 0 then return end -- Enum.EncounterTimelineEventSource.Encounter
	local duration = self:RoundNumber(eventInfo.duration, 0)
	local barInfo
	-- repeating cycle: FS 5s, BB 18s, BS 24s, BT 34s
	-- Mythic:
	-- if Makogg dies: BS 14s, BT 16s
	-- if Makogg + Neesa die: no timers
	-- if Makogg + Ahri'ok die: BS 6s
	-- if Neesa dies: FS 5s, BB 12s, BT 15s
	-- if Neesa + Ahri'ok die: FS 5s, BB 12s
	-- if Ahri'ok dies: FS 5s, BB 12s, BS 14s
	if duration == 5 then -- Flaming Slash
		barInfo = self:FlamingSlashTimeline(eventInfo)
	elseif duration == 18 or duration == 12 then -- Burning Blade
		barInfo = self:BurningBladeTimeline(eventInfo)
	elseif duration == 24 or duration == 14 or duration == 6 then -- Bombsquad
		barInfo = self:BombsquadTimeline(eventInfo)
	elseif duration == 34 or duration == 16 or duration == 15 then -- Blood Teleport
		barInfo = self:BloodTeleportTimeline(eventInfo)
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

function mod:ENCOUNTER_WARNING(_, info)
	if info.severity == 2 then -- Sanguine Sphere
		self:Message(1322108, "red")
		self:PlaySound(1322108, "alert")
	end
end

function mod:FlamingSlashTimeline(eventInfo) -- Flaming Slash
	local barText = CL.count:format(self:GetRename(1321957), flamingSlashCount)
	self:CDBar(1321957, eventInfo.duration, barText, nil, eventInfo.id)
	flamingSlashCount = flamingSlashCount + 1
	return {
		msg = barText,
		key = 1321957,
		callback = function()
			self:Message(1321957, "orange", barText)
			self:PlaySound(1321957, "alarm")
		end
	}
end

function mod:BurningBladeTimeline(eventInfo) -- Burning Blade
	local barText = CL.count:format(self:GetRename(1321947), burningBladeCount)
	self:CDBar(1321947, eventInfo.duration, barText, nil, eventInfo.id)
	burningBladeCount = burningBladeCount + 1
	return {
		msg = barText,
		key = 1321947,
		callback = function()
			self:Message(1321947, "purple", barText)
			self:PlaySound(1321947, "alert")
		end
	}
end

function mod:BombsquadTimeline(eventInfo) -- Bombsquad
	local barText = CL.count:format(self:GetRename(1322002), bombsquadCount)
	self:CDBar(1322002, eventInfo.duration, barText, nil, eventInfo.id)
	bombsquadCount = bombsquadCount + 1
	return {
		msg = barText,
		key = 1322002,
		callback = function()
			self:Message(1322002, "cyan", barText)
			self:PlaySound(1322002, "long")
		end
	}
end

function mod:BloodTeleportTimeline(eventInfo) -- Blood Teleport
	local barText = CL.count:format(self:GetRename(1327301), bloodTeleportCount)
	self:CDBar(1327301, eventInfo.duration, barText, nil, eventInfo.id)
	bloodTeleportCount = bloodTeleportCount + 1
	return {
		msg = barText,
		key = 1327301,
		callback = function()
			self:Message(1327301, "yellow", barText)
			self:PlaySound(1327301, "info")
		end
	}
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Ahri'ok Dugru

function mod:SanguineSphere(args)
	-- use a more severe warning if you are still targeting the boss which gains the shield
	if args.destGUID == self:UnitGUID("target") then
		self:TargetMessage(args.spellId, "red", args.destName, CL.shield) -- Shield on <boss>
		self:PlaySound(args.spellId, "warning")
	else
		self:TargetMessage(args.spellId, "yellow", args.destName, CL.shield) -- Shield on <boss>
		self:PlaySound(args.spellId, "alert")
	end
	self:TargetBar(args.spellId, 10, args.destName, CL.shield) -- Shield on <boss>
	self:Bar(args.spellId, 28, CL.shield) -- Shield
end

function mod:SanguineSphereRemoved(args)
	self:StopBar(CL.shield, args.destName) -- Shield on <boss>

	-- if args.amount > 0 then the shield was not broken
	if args.amount > 0 then
		self:Message(args.spellId, "green", CL.over:format(CL.shield)) -- Shield Over
		self:PlaySound(args.spellId, "info")
	end
end

do
	local prev = 0
	function mod:AbruptRestoration(args)
		self:StopBar(CL.shield, args.destName) -- Shield on <boss>
		local t = args.time
		if t-prev > 10 then
			prev = t
			self:Message(args.spellId, "yellow", L.sphere_fail_message) -- Shield was broken - They're all healing :(
			self:PlaySound(args.spellId, "warning")
		end
	end
end

function mod:AhriokDeath()
	self:StopBar(CL.shield) -- Shield
end

-- Makogg Emberblade

function mod:TaintedBloodApplied(args)
	if self:Dispeller("disease", nil, args.spellId) then
		self:TargetMessage(args.spellId, "yellow", args.destName)
		self:PlaySound(args.spellId, "alert", nil, args.destName)
	end
end

function mod:FlamingSlash(args)
	self:Message(args.spellId, "orange")
	self:PlaySound(args.spellId, "alarm")
	self:Bar(args.spellId, 29.2)
end

function mod:EncounterEvent(args) -- Lava Sweep
	self:Message(165152, "red")
	self:PlaySound(165152, "alarm")
	self:Bar(165152, 29.2)
end

function mod:MakoggDeath()
	self:StopBar(163665) -- Flaming Slash
	self:StopBar(165152) -- Lava Sweep
end

-- Neesa Nox

function mod:MalfunctioningJumperCables9000XL(args)
	self:Message(args.spellId, "yellow")
	self:PlaySound(args.spellId, "alert")
	self:Bar(args.spellId, 29.2)
end

function mod:OgreTraps(args)
	self:Message(args.spellId, "red")
	self:PlaySound(args.spellId, "alarm")
	self:Bar(args.spellId, 29.2)
end

function mod:BigBoom(args)
	self:Message(args.spellId, "red")
	self:PlaySound(args.spellId, "alert")
	self:Bar(args.spellId, firstBombSquadSent and 29.2 or 15.8)
	firstBombSquadSent = true
end

function mod:NeesaDeath()
	self:StopBar(163376) -- Malfunctioning Jumper Cables 9000-XL
	self:StopBar(163390) -- Ogre Traps
	self:StopBar(163379) -- Big Boom
end
