local _ENV=EDO_BOOT();--磁石の戦士 Σ－
--Magnet Warrior Σ－
local s,id=GetID()
function s.initial_effect(c)
	PlusMinus.AddMagneticProcedure(c)
end