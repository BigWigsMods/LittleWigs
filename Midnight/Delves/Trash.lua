--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Midnight Delve Trash", {2933, 2952, 2953, 2961, 2962, 2963, 2964, 2965, 2979, 3003, 3038, 3043, 3077, 3097}) -- All Midnight Delves (except Nemesis Delves)
if not mod then return end
mod:SetTrashModule(true)

--------------------------------------------------------------------------------
-- Localization
--

--local L = mod:GetLocale()
--if L then
--end

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	--{1256045, header = 252950, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Null Zone (Nullaeus, Season 1)
	{1295701, header = 265525, soundOnApplied = "underyou", tip = CL.debuffUnderYouNote}, -- Noxious Poison (Azta'rec, Season 2)
})

--------------------------------------------------------------------------------
-- Initialization
--

local autotalk = mod:AddAutoTalkOption(false)
local autochoice = mod:AddAutoPlayerChoiceOption(true, "delve_power")
function mod:GetOptions()
	return {
		autotalk,
		autochoice,
	}
end

function mod:OnBossEnable()
	-- Autotalk
	self:RegisterEvent("GOSSIP_SHOW")
	-- Auto power select
	local frames = {GetFramesRegisteredForEvent("PLAYER_CHOICE_UPDATE")}
	for i = 1, #frames do
		if frames[i].UnregisterEvent then
			frames[i]:UnregisterEvent("PLAYER_CHOICE_UPDATE")
		end
	end
	self:RegisterEvent("PLAYER_CHOICE_UPDATE")
	for i = 1, #frames do
		if frames[i].RegisterEvent then
			frames[i]:RegisterEvent("PLAYER_CHOICE_UPDATE")
		end
	end
end

--------------------------------------------------------------------------------
-- Event Handlers
--

-- Autotalk

function mod:GOSSIP_SHOW()
	if self:GetOption(autotalk) then
		if self:GetGossipID(140123) then -- All Delves, make abundant (Dundun)
			-- 140123:Make my delve Abundantly Bountiful!
			self:SelectGossipID(140123)
		elseif self:GetGossipID(136318) then -- Atal'Aman, start Delve (Fleek)
			-- 136318:|cFF0000FF(Delve)|r I will save them!
			self:SelectGossipID(136318)
		elseif self:GetGossipID(136385) then -- Atal'Aman, start Delve (Kasha)
			-- 136385:|cFF0000FF(Delve)|r I'll break the hexes and set your kin free.
			self:SelectGossipID(136385)
		elseif self:GetGossipID(136317) then -- Atal'Aman, start Delve (Torundo The Grizzled)
			-- 136317:|cFF0000FF(Delve)|r I'll get rid of these totems!
			self:SelectGossipID(136317)
		elseif self:GetGossipID(138496) then -- Atal'Aman, teleport to boss (Mojo)
			-- 138496:Help me reach Spiritflayer Jin'Ma.
			self:SelectGossipID(138496)
		elseif self:GetGossipID(140366) then -- Atal'Aman, start Delve (Marla)
			-- 140366:Snakes and Toxic Clouds? Must be Ula'tek...
			self:SelectGossipID(140366)
		elseif self:GetGossipID(135708) then -- Collegiate Calamity, start Delve (Bloomkeeper Thornflare)
			-- 135708:|cFF0000FF(Delve)|r I'll get rid of these weeds!
			self:SelectGossipID(135708)
		elseif self:GetGossipID(135865) then -- Collegiate Calamity, start Delve (Celoenus Blackflame)
			-- 135865:|cFF0000FF(Delve)|r I'll deal with this!
			self:SelectGossipID(135865)
		elseif self:GetGossipID(135798) then -- Collegiate Calamity, start Delve (Thalandri Fatesinger)
			-- 135798:|cFF0000FF(Delve)|r I'll stop this invasion!
			self:SelectGossipID(135798)
		elseif self:GetGossipID(138592) then -- Collegiate Calamity, start Delve (Sir Finley Mrrgglton)
			-- 138592:|cFF0000FF(Delve)|r Never did enjoy homework.
			self:SelectGossipID(138592)
		elseif self:GetGossipID(139635) then -- Gnarldor Isle, start Delve (Artolla)
			-- 139635:They'll never know what hit them.
			self:SelectGossipID(139635)
		elseif self:GetGossipID(139585) then -- Gnarldor Isle, start Delve (Minchi)
			-- 139585:|cFF0000FF(Delve)|r Education is important. Let's go.
			self:SelectGossipID(139585)
		elseif self:GetGossipID(139462) then -- Gnarldor Isle, start Delve (Tormunda)
			-- 139462:Rescue the elderly and grab supplies. On it!
			self:SelectGossipID(139462)
		elseif self:GetGossipID(136477) then -- Parhelion Plaza, start Delve (Grand Artificer Romuul)
			-- 136477:|cFF0000FF(Delve)|r I will break that shield and eliminate the units inside.
			self:SelectGossipID(136477)
		elseif self:GetGossipID(134669) then -- Parhelion Plaza, start Delve (Grand Artificer Romuul)
			-- 134669:I'll take the devices into the portal and shut them down!
			self:SelectGossipID(134669)
		elseif self:GetGossipID(136446) then -- Parhelion Plaza, start Delve (Vindicator Xayann)
			-- 136446:|cFF0000FF(Delve)|r I'll drive back the attackers.
			self:SelectGossipID(136446)
		elseif self:GetGossipID(141655) then -- Labyrinth of Kindo'jan, continue Delve (Warlord Kaz'kara)
			-- 141655:I will find your faithful steed.
			self:SelectGossipID(141655)
		elseif self:GetGossipID(134949) then -- Shadowguard Point, start Delve (Lysikas)
			-- 134949:|cFF0000FF(Delve)|r Sounds like a plan.
			self:SelectGossipID(134949)
		elseif self:GetGossipID(136275) then -- Sunkiller Sanctum, start Delve (Riftblade Maella)
			-- 136275:|cFF0000FF(Delve)|r I'll deal with this mess!
			self:SelectGossipID(136275)
		elseif self:GetGossipID(136279) then -- Sunkiller Sanctum, start Delve (Darkmender Deremius Duskwalk)
			-- 136279:|cFF0000FF(Delve)|r I'll take care of this!
			self:SelectGossipID(136279)
		elseif self:GetGossipID(136086) then -- Sunkiller Sanctum, start Delve (Null-Theorist Selune)
			-- 136086:|cFF0000FF(Delve)|r I'll take care of this!
			self:SelectGossipID(136086)
		elseif self:GetGossipID(138009) then -- The Darkway, start Delve (Technician Mireille)
			-- 138009:I will re-align the conduits and restore the energy.
			self:SelectGossipID(138009)
		elseif self:GetGossipID(138317) then -- The Darkway, start Delve (Technician Mireille)
			-- 138317:Deal with the big ogre. On it!
			self:SelectGossipID(138317)
		elseif self:GetGossipID(136141) then -- The Darkway, start Delve (Technician Mireille)
			-- 136141:I'll help you restore the ley lines... and show these cultists a thing or two!
			self:SelectGossipID(136141)
		elseif self:GetGossipID(141485) then -- The Darkway, start Delve (Technician Mireille)
			-- 141485:Clear the pylons and destroy the eggs before they hatch. Got it.
			self:SelectGossipID(141485)
		elseif self:GetGossipID(137248) then -- The Gulf of Memory, start Delve (Ashayo)
			-- 137248:Release the moths near Lightbloom patches on the ground and they'll eat it. Seems easy enough.
			self:SelectGossipID(137248)
		elseif self:GetGossipID(137389) then -- The Gulf of Memory, start Delve (Ashayo)
			-- 137389:Deal with the big ones. Got it.
			self:SelectGossipID(137389)
		elseif self:GetGossipID(134668) then -- The Grudge Pit, start Delve (Boletus)
			-- 134668:|cFF0000FF(Delve)|r I can play the villain.
			self:SelectGossipID(134668)
		elseif self:GetGossipID(137619) then -- The Shadow Enclave, start Delve (Doleana Silverstalk)
			-- 137619:Looting and killing, understood!
			self:SelectGossipID(137619)
		elseif self:GetGossipID(137580) then -- The Shadow Enclave, start Delve (Gabby Flashwiks)
			-- 137580:Use the mirrors to spread the light. Got it.
			self:SelectGossipID(137580)
		elseif self:GetGossipID(135239) then -- Twilight Crypts, start Delve (Dulgor Legstuck)
			-- 135239:Alright... pardon! I'll just step around you...
			self:SelectGossipID(135239)
		elseif self:GetGossipID(135634) then -- Twilight Crypts, start Delve (Twilight Hostage)
			-- 135634:I'll take care of it!
			self:SelectGossipID(135634)
		elseif self:GetGossipID(135811) then -- Twilight Crypts, start Delve (Scout Lok'aemon)
			-- 135811:|cFF0000FF(Delve)|r Drink this if the Bound Loa gets close? But what's it taste like?
			self:SelectGossipID(135811)
		elseif self:GetGossipID(138141) then -- Twilight Crypts, start Delve (Harrison Jones)
			-- 138141:|cFF0000FF(Delve)|r You got it, Dr. Jones!
			self:SelectGossipID(138141)
		end
	end
end

-- Auto power select

function mod:PLAYER_CHOICE_UPDATE()
	if self:GetOption(autochoice) then
		local choiceInfo = self:GetPlayerChoiceOptions()
		if choiceInfo then
			local numChoices = self:GetPlayerChoiceCount(choiceInfo)
			if numChoices == 1 then
				local spellID = self:GetPlayerChoiceSpellID(choiceInfo, numChoices)
				local numButtons = self:GetPlayerChoiceButtonCount(choiceInfo, numChoices)
				if numButtons == 1 and spellID then
					self:SelectPlayerChoiceButton(choiceInfo, numChoices, numButtons)
				end
			end
		end
	end
end
