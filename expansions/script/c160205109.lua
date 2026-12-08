local _ENV=EDO_BOOT();--終焔魔神ディスペラシオン［Ｒ］
--Doomblaze Fiend Overlord Despairacion [R]
--終焔魔神ディスペラシオン［Ｒ］
--Doomblaze Fiend Overlord Despairacion [R]
--scripted by YoshiDuels
local s,id=(function() local t=GetID() return t,160205009 end)()
function s.initial_effect(c)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCode(EFFECT_CANNOT_SPECIAL_SUMMON)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetTargetRange(1,1)
	e1:SetTarget(s.sumlimit)
	c:RegisterEffect(e1)
	c:AddSideMaximumHandler(e1)
	--cannot mset
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetRange(LOCATION_MZONE)
	e2:SetCode(EFFECT_CANNOT_MSET)
	e2:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e2:SetTargetRange(0,1)
	e2:SetCondition(s.maxCon)
	c:RegisterEffect(e2)
	c:AddSideMaximumHandler(e2)
end
s.MaximumSide="Right"
function s.sumlimit(e,c,sump,sumtype,sumpos,targetp,se)
	return c:IsLocation(LOCATION_HAND|LOCATION_GRAVE) and c:IsLevel(7)
end
function s.maxCon(e)
	return e:GetHandler():IsMaximumMode()
end