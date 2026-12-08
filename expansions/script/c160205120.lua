local _ENV=EDO_BOOT();--サイバー・ツイン・ドラゴン (Rush)
--Cyber Twin Dragon (Rush)
--サイバー・ツイン・ドラゴン (Rush)
--Cyber Twin Dragon (Rush)
local s,id=(function() local t=GetID() return t,160205020 end)()
function s.initial_effect(c)
	c:EnableReviveLimit()
	--Fusion Summon Procedure
	Fusion.AddProcMixN(c,true,true,CARD_CYBER_DRAGON,2)
	--Extra attack
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_EXTRA_ATTACK)
	e1:SetValue(1)
	c:RegisterEffect(e1)
end
s.material_setcode={SET_CYBER,SET_CYBER_DRAGON}