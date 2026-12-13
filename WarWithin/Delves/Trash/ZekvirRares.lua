--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Zekvir Rares", {2664, 2679, 2680, 2681, 2683, 2684, 2685, 2686, 2687, 2688, 2689, 2690}) -- TWW Season 1 Delves
if not mod then return end
mod:RegisterEnableMob(
	-- TWW Season 1, standard rares
	223541, -- Stolen Loader
	207482, -- Invasive Sporecap
	228044, -- Reno Jackson
	228030, -- Sir Finley Mrgglton
	209721, -- Secret Treasure (spawns Treasure Wraith)
	208728, -- Treasure Wraith
	-- TWW Season 1, Zekvir lieutenants
	227632, -- Venombite
	227635, -- Kas'dru
	227513, -- Tala
	227514, -- Velo
	227573, -- Anub'vir
	-- Zekvir
	227471, -- Zekvir (unattackable)
	217208 -- Zekvir (random spawn)
)

--------------------------------------------------------------------------------
-- Locals
--

local zekvirEngaged = false

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	rares = "Rares",

	stolen_loader = "Stolen Loader",
	invasive_sporecap = "Invasive Sporecap",
	reno_jackson = "Reno Jackson",
	sir_finley_mrgglton = "Sir Finley Mrgglton",
	treasure_wraith = "Treasure Wraith",
	venombite = "Venombite",
	kasdru = "Kas'dru",
	tala = "Tala",
	velo = "Velo",
	anubvir = "Anub'vir",
	zekvir = "Zekvir",
	zekvirs_influence = "Zekvir's Influence",
	zekvir_random = "Zekvir (Random Spawn)",
	zekvir_breach = "Zekvir incoming",
	zekvir_breach_desc = "Show an alert when Zekvir is spawning in the Delve.",
	zekvir_breach_icon = "INV_Achievement_RaidNerubian_NerubianHulk",
})
mod.displayName = L.rares

--------------------------------------------------------------------------------
-- Renames
--

mod:SetSpellRename(445781, CL.frontal_cone) -- Lava Blast (Frontal Cone)
mod:SetSpellRename(415253, CL.frontal_cone) -- Fungal Breath (Frontal Cone)
mod:SetSpellRename(415250, CL.explosion) -- Fungal Bloom (Explosion)
mod:SetSpellRename(449038, CL.spikes) -- Impaling Spikes (Spikes)
mod:SetSpellRename(450492, CL.fear) -- Horrendous Roar (Fear)

--------------------------------------------------------------------------------
-- Initialization
--

local autotalk = mod:AddAutoTalkOption(false, "boss")
function mod:GetOptions()
	return {
		autotalk,
		-- Stolen Loader
		445781, -- Lava Blast
		445718, -- Magma Hammer
		-- Invasive Sporecap
		415253, -- Fungal Breath
		415250, -- Fungal Bloom
		-- Reno Jackson
		462686, -- Skull Cracker
		400335, -- Spike Traps
		-- Sir Finley Mrgglton
		461741, -- Consecration
		459421, -- Holy Light
		-- Treasure Wraith
		418295, -- Umbral Slash
		418297, -- Castigate
		-- Venombite
		458325, -- Evasive Dance
		458311, -- Venom Bite
		-- Kas'dru
		458397, -- Interrupting Shout
		458369, -- Venom Volley
		-- Tala
		458104, -- Venom Volley
		-- Velo
		458090, -- Void Slice
		458099, -- Grasping Darkness
		-- Anub'vir
		449038, -- Impaling Spikes
		-- Zekvir's Influence
		457880, -- Ascension
		457448, -- Shadow Eruption
		-- Zekvir
		"zekvir_breach",
		450519, -- Angler's Web
		450492, -- Horrendous Roar
		450505, -- Enfeebling Spittle
	},{
		[445781] = L.stolen_loader,
		[415253] = L.invasive_sporecap,
		[462686] = L.reno_jackson,
		[461741] = L.sir_finley_mrgglton,
		[418295] = L.treasure_wraith,
		[458325] = L.venombite,
		[458397] = L.kasdru,
		[458104] = L.tala,
		[458090] = L.velo,
		[449038] = L.anubvir,
		[457880] = L.zekvirs_influence,
		["zekvir_breach"] = L.zekvir_random,
	},{
		[445781] = CL.frontal_cone, -- Lava Blast (Frontal Cone)
		[415253] = CL.frontal_cone, -- Fungal Breath (Frontal Cone)
		[415250] = CL.explosion, -- Fungal Bloom (Explosion)
		[449038] = CL.spikes, -- Impaling Spikes (Spikes)
		[450492] = CL.fear, -- Horrendous Roar (Fear)
	}
end

function mod:OnBossEnable()
	-- Autotalk
	self:RegisterEvent("GOSSIP_SHOW")

	-- Stolen Loader
	self:Log("SPELL_CAST_START", "LavaBlast", 445781)
	self:Log("SPELL_CAST_START", "MagmaHammer", 445718)
	self:Death("StolenLoaderDeath", 223541)

	-- Invasive Sporecap
	self:Log("SPELL_CAST_START", "FungalBreath", 415253)
	self:Log("SPELL_CAST_START", "FungalBloom", 415250)
	self:Death("InvasiveSporecapDeath", 207482)

	-- Reno Jackson
	self:Log("SPELL_CAST_START", "SkullCracker", 462686)
	self:Log("SPELL_CAST_START", "SpikeTraps", 400335)
	self:Log("SPELL_CAST_SUCCESS", "SupplyBag", 447392) -- Reno Jackson defeated

	-- Sir Finley Mrgglton (pulls with Reno Jackson)
	self:Log("SPELL_CAST_START", "Consecration", 461741)
	self:Log("SPELL_AURA_APPLIED", "ConsecrationDamage", 461742)
	self:Log("SPELL_PERIODIC_DAMAGE", "ConsecrationDamage", 461742)
	self:Log("SPELL_PERIODIC_MISSED", "ConsecrationDamage", 461742)
	self:Log("SPELL_CAST_START", "HolyLight", 459421)

	-- Treasure Wraith
	self:Log("SPELL_CAST_START", "UmbralSlash", 418295)
	self:Log("SPELL_AURA_APPLIED", "Castigate", 418297)
	self:Death("TreasureWraithDeath", 208728)

	-- Venombite
	self:Log("SPELL_CAST_START", "EvasiveDance", 458325)
	self:Log("SPELL_CAST_START", "VenomBite", 458311)
	self:Death("VenombiteDeath", 227632)

	-- Kas'dru (pulls with Venombite)
	self:Log("SPELL_CAST_START", "InterruptingShout", 458397)
	self:Log("SPELL_CAST_START", "VenomVolley", 458369)
	self:Death("KasdruDeath", 227635)

	-- Tala
	self:Log("SPELL_CAST_START", "VenomVolley", 458104)
	self:Death("TalaDeath", 227513)

	-- Velo (pulls with Tala)
	self:Log("SPELL_CAST_START", "VoidSlice", 458090)
	self:Log("SPELL_CAST_SUCCESS", "VoidSliceSuccess", 458090)
	self:Log("SPELL_CAST_START", "GraspingDarkness", 458099)
	self:Death("VeloDeath", 227514)

	-- Anub'vir
	self:Log("SPELL_CAST_START", "ImpalingSpikes", 449038)
	self:Death("AnubvirDeath", 227573)

	-- Zekvir's Influence
	self:Log("SPELL_CAST_START", "Ascension", 457880) -- cast by any Zekvir-empowered mob
	self:Log("SPELL_CAST_START", "ShadowEruption", 457448) -- cast by any Zekvir-empowered mob
	self:Log("SPELL_CAST_START", "AnglersWebImage", 457881) -- cast by untargetable Zekvir 227471

	-- Zekvir (random spawn)
	self:RegisterEvent("CHAT_MSG_RAID_BOSS_EMOTE") -- Zekvir incoming or Zekvir leaving
	self:Log("SPELL_CAST_START", "EnfeeblingSpittle", 450505)
	self:Log("SPELL_INTERRUPT", "EnfeeblingSpittleInterrupt", 450505)
	self:Log("SPELL_CAST_SUCCESS", "EnfeeblingSpittleSuccess", 450505)
	self:Log("SPELL_AURA_APPLIED", "EnfeeblingSpittleApplied", 450505)
	self:Log("SPELL_CAST_START", "HorrendousRoar", 450492)
	self:Log("SPELL_CAST_START", "AnglersWeb", 450519)
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Autotalk

function mod:GOSSIP_SHOW()
	if self:GetOption(autotalk) then
		if self:GetGossipID(123520) then -- Reno Jackson, start combat
			-- 123520:Let's fight!
			self:SelectGossipID(123520)
		end
	end
end

-- Stolen Loader

function mod:LavaBlast(args)
	self:Message(args.spellId, "red", CL.frontal_cone)
	self:CDBar(args.spellId, 17.0, CL.frontal_cone)
	self:ScheduleCallback(223541, 30, function() self:StolenLoaderDeath() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:MagmaHammer(args)
	self:Message(args.spellId, "purple")
	self:CDBar(args.spellId, 9.3)
	self:ScheduleCallback(223541, 30, function() self:StolenLoaderDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:StolenLoaderDeath()
	self:CancelCallback(223541)
	self:StopBar(CL.frontal_cone) -- Lava Blast
	self:StopBar(445718) -- Magma Hammer
end

-- Invasive Sporecap

function mod:FungalBreath(args)
	self:Message(args.spellId, "orange", CL.frontal_cone)
	self:CDBar(args.spellId, 19.4, CL.frontal_cone)
	self:ScheduleCallback(207482, 30, function() self:InvasiveSporecapDeath() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:FungalBloom(args)
	self:Message(args.spellId, "red", CL.explosion)
	self:CDBar(args.spellId, 23.1, CL.explosion)
	self:ScheduleCallback(207482, 30, function() self:InvasiveSporecapDeath() end)
	self:PlaySound(args.spellId, "warning")
end

function mod:InvasiveSporecapDeath()
	self:CancelCallback(207482)
	self:StopBar(CL.frontal_cone) -- Fungal Breath
	self:StopBar(CL.explosion) -- Fungal Bloom
end

-- Reno Jackson

function mod:SkullCracker(args)
	self:Message(args.spellId, "red", CL.casting:format(args.spellName))
	self:CDBar(args.spellId, 15.8)
	self:ScheduleCallback(228044, 30, function() self:RenoJacksonDefeated() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:SpikeTraps(args)
	self:Message(args.spellId, "yellow")
	self:CDBar(args.spellId, 20.6)
	self:ScheduleCallback(228044, 30, function() self:RenoJacksonDefeated() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:SupplyBag(args)
	-- Reno Jackson creates a "Supply Bag" when you defeat him
	if self:MobId(args.sourceGUID) == 228044 then -- Reno Jackson
		self:RenoJacksonDefeated()
	end
end

function mod:RenoJacksonDefeated()
	self:CancelCallback(228044)
	self:StopBar(462686) -- Skull Cracker
	self:StopBar(400335) -- Steel Traps
end

-- Sir Finley Mrgglton

function mod:Consecration(args)
	self:Message(args.spellId, "orange")
	--self:CDBar(args.spellId, 17.0)
	self:PlaySound(args.spellId, "alarm")
end

do
	local prev = 0
	function mod:ConsecrationDamage(args)
		if self:Me(args.destGUID) and args.time - prev > 2 then
			prev = args.time
			self:PersonalMessage(461741, "underyou")
			self:PlaySound(461741, "underyou")
		end
	end
end

function mod:HolyLight(args)
	self:Message(args.spellId, "yellow", CL.casting:format(args.spellName))
	self:PlaySound(args.spellId, "alert")
end

-- Treasure Wraith

function mod:UmbralSlash(args)
	self:Message(args.spellId, "yellow")
	self:CDBar(args.spellId, 17.6)
	self:ScheduleCallback(208728, 30, function() self:TreasureWraithDeath() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:Castigate(args)
	self:Message(args.spellId, "red", CL.casting:format(args.spellName))
	self:CDBar(args.spellId, 17.5)
	self:ScheduleCallback(208728, 30, function() self:TreasureWraithDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:TreasureWraithDeath()
	self:CancelCallback(208728)
	self:StopBar(418295) -- Umbral Slash
	self:StopBar(418297) -- Castigate
end

-- Venombite

function mod:EvasiveDance(args)
	self:Message(args.spellId, "cyan")
	self:CDBar(args.spellId, 21.8)
	self:ScheduleCallback(227632, 30, function() self:VenombiteDeath() end)
	self:PlaySound(args.spellId, "info")
end

function mod:VenomBite(args)
	self:Message(args.spellId, "purple", CL.casting:format(args.spellName))
	self:CDBar(args.spellId, 10.3)
	self:ScheduleCallback(227632, 30, function() self:VenombiteDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:VenombiteDeath()
	self:CancelCallback(227632)
	self:StopBar(458325) -- Evasive Dance
	self:StopBar(458311) -- Venom Bite
end

-- Kas'dru

function mod:InterruptingShout(args)
	self:Message(args.spellId, "yellow")
	self:CDBar(args.spellId, 23.0)
	self:ScheduleCallback(227635, 30, function() self:KasdruDeath() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:VenomVolley(args)
	self:Message(args.spellId, "red")
	self:CDBar(args.spellId, 18.2)
	self:ScheduleCallback(227635, 30, function() self:KasdruDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:KasdruDeath()
	self:CancelCallback(227635)
	self:StopBar(458397) -- Interrupting Shout
	self:StopBar(458369) -- Venom Volley
end

-- Tala

function mod:VenomVolley(args)
	self:Message(args.spellId, "yellow", CL.casting:format(args.spellName))
	self:CDBar(args.spellId, 17.8)
	self:ScheduleCallback(227513, 30, function() self:TalaDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:TalaDeath()
	self:CancelCallback(227513)
	self:StopBar(458104) -- Venom Volley
end

-- Velo

function mod:VoidSlice(args)
	self:Message(args.spellId, "yellow")
	self:ScheduleCallback(227514, 30, function() self:VeloDeath() end)
	self:PlaySound(args.spellId, "alarm")
end

function mod:VoidSliceSuccess(args)
	-- doesn't go on cooldown if outranged, 18.2s - 1.5s cast time
	self:CDBar(args.spellId, 16.7)
end

function mod:GraspingDarkness(args)
	self:Message(args.spellId, "red", CL.casting:format(args.spellName))
	self:CDBar(args.spellId, 21.8)
	self:ScheduleCallback(227514, 30, function() self:VeloDeath() end)
	self:PlaySound(args.spellId, "alert")
end

function mod:VeloDeath()
	self:CancelCallback(227514)
	self:StopBar(458090) -- Void Slice
	self:StopBar(458099) -- Grasping Darkness
end

-- Anub'vir

function mod:ImpalingSpikes(args)
	if self:MobId(args.sourceGUID) == 227573 then -- Cast by others
		self:Message(args.spellId, "yellow", CL.spikes)
		self:CDBar(args.spellId, 13.3, CL.spikes)
		self:ScheduleCallback(227573, 30, function() self:AnubvirDeath() end)
		self:PlaySound(args.spellId, "warning")
	end
end

function mod:AnubvirDeath()
	self:CancelCallback(227573)
	self:StopBar(CL.spikes) -- Impaling Spikes
end

-- Zekvir's Influence

do
	local prev = 0
	function mod:Ascension(args)
		if args.time - prev > 2.5 then
			prev = args.time
			self:Message(args.spellId, "yellow", CL.casting:format(args.spellName))
			self:PlaySound(args.spellId, "long")
		end
	end
end

do
	local prev = 0
	function mod:ShadowEruption(args)
		if args.time - prev > 2.5 then
			prev = args.time
			self:Message(args.spellId, "orange")
			self:PlaySound(args.spellId, "alarm")
		end
	end
end

function mod:AnglersWebImage()
	self:Message(450519, "orange")
	self:PlaySound(450519, "alarm")
end

-- Zekvir

function mod:CHAT_MSG_RAID_BOSS_EMOTE(_, msg)
	-- [CHAT_MSG_RAID_BOSS_EMOTE] |TInterface\\ICONS\\INV_Achievement_RaidNerubian_NerubianHulk.BLP:36|t Zekvir has breached the Delve!#Zekvir
	-- [CHAT_MSG_RAID_BOSS_EMOTE] |TInterface\\ICONS\\INV_Achievement_RaidNerubian_NerubianHulk.BLP:36|t Zekvir burrows into the ground and escapes!#Zekvir
	if not self:IsSecret(msg) and msg:find("INV_Achievement_RaidNerubian_NerubianHulk", nil, true) then
		if not zekvirEngaged then
			zekvirEngaged = true
			self:Message("zekvir_breach", "cyan", CL.incoming:format(L.zekvir), L.zekvir_breach_icon)
			self:PlaySound("zekvir_breach", "long")
		else
			self:ZekvirRetreat()
		end
	end
end

function mod:EnfeeblingSpittle(args)
	if self:MobId(args.sourceGUID) == 217208 then -- Zekvir rare spawn
		self:Message(args.spellId, "red", CL.casting:format(args.spellName))
		self:PlaySound(args.spellId, "alert")
	end
end

function mod:EnfeeblingSpittleInterrupt(args)
	if self:MobId(args.destGUID) == 217208 then -- Zekvir rare spawn
		self:CDBar(450505, 15.3)
		self:ScheduleCallback(217208, 30, function() self:ZekvirRetreat() end)
	end
end

function mod:EnfeeblingSpittleSuccess(args)
	if self:MobId(args.sourceGUID) == 217208 then -- Zekvir rare spawn
		self:CDBar(args.spellId, 15.3)
		self:ScheduleCallback(217208, 30, function() self:ZekvirRetreat() end)
	end
end

function mod:EnfeeblingSpittleApplied(args)
	if self:MobId(args.sourceGUID) == 217208 then -- Zekvir rare spawn
		if self:Me(args.destGUID) then
			self:PersonalMessage(args.spellId)
			self:PlaySound(args.spellId, "info", nil, args.destName)
		end
	end
end

function mod:HorrendousRoar(args)
	if self:MobId(args.sourceGUID) == 217208 then -- Zekvir rare spawn
		self:Message(args.spellId, "yellow", CL.fear)
		self:CDBar(args.spellId, 18.2, CL.fear)
		self:ScheduleCallback(217208, 30, function() self:ZekvirRetreat() end)
		self:PlaySound(args.spellId, "alarm")
	end
end

function mod:AnglersWeb(args)
	if self:MobId(args.sourceGUID) == 217208 then -- Zekvir rare spawn
		self:Message(args.spellId, "orange")
		self:CDBar(args.spellId, 23.1)
		self:ScheduleCallback(217208, 30, function() self:ZekvirRetreat() end)
		self:PlaySound(args.spellId, "alarm")
	end
end

function mod:ZekvirRetreat()
	zekvirEngaged = false
	self:CancelCallback(217208)
	self:StopBar(450505) -- Enfeebling Spittle
	self:StopBar(CL.fear) -- Horrendous Roar
	self:StopBar(450519) -- Angler's Web
end
