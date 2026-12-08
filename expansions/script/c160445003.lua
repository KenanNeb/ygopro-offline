local _ENV=EDO_BOOT();--竜騎士ガイア
--Gaia the Dragon Champion (Rush)
--竜騎士ガイア (Rush)
--Gaia the Dragon Champion (Rush)
local s,id=(function() local t=GetID() return t,160433001 end)()
function s.initial_effect(c)
	c:EnableReviveLimit()
	--fusion material
	Fusion.AddProcMix(c,true,true,6368038,28279543)
end
s.material_setcode=SET_GAIA_THE_FIERCE_KNIGHT