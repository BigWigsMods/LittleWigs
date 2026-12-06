--------------------------------------------------------------------------------
-- Module Declaration
--

local mod, CL = BigWigs:NewBoss("Pyroguard Emberseer", 229)
if not mod then return end
mod:RegisterEnableMob(9816, 10316) -- Pyroguard Emberseer, Blackhand Incarcerator
mod:SetEncounterID(3062)
mod:SetAllowWin(true)
mod:SetEnabledOnInstanceEntry(true)

--------------------------------------------------------------------------------
-- Localization
--

local L = mod:SetDefaultLocale({
	pyroguard_emberseer = "Pyroguard Emberseer",
})
mod.displayName = L.pyroguard_emberseer

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
		"warmup",
	}
end

function mod:OnBossEnable()
	self:RegisterEvent("CHAT_MSG_MONSTER_EMOTE")
end

--------------------------------------------------------------------------------
-- Event Handlers
--

function mod:CHAT_MSG_MONSTER_EMOTE(event, _, source)
	if not self:IsSecret(source) and source == self.displayName then
		self:UnregisterEvent(event)
		self:Bar("warmup", 66, CL.active, "spell_fire_lavaspawn")
	end
end
