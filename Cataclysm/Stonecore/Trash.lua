if not BigWigsLoader.isNext then return end -- XXX 12.2
--------------------------------------------------------------------------------
-- Module Declaration
--

local mod = BigWigs:NewBoss("Stonecore Trash", 725)
if not mod then return end
mod:SetTrashModule(true)

--------------------------------------------------------------------------------
-- Auras
--

mod:SetAuraData({
	-- TODO add auras
})

--------------------------------------------------------------------------------
-- Initialization
--

function mod:GetOptions()
	return {
	}
end
