local _ENV=EDO_BOOT();--ネクメイド・スティッチ
--Necromaid Stitch
--ネクメイド・スティッチ
--Necromaid Stitch
--scripted by YoshiDuels
local s,id=(function() local t=GetID() return t,160023049 end)()
function s.initial_effect(c)
	local e1=Ritual.CreateProc({handler=c,lvtype=RITPROC_GREATER,filter=s.ritualfil,matfilter=s.forcedgroup})
	c:RegisterEffect(e1)
end
s.listed_names={160023044}
function s.ritualfil(c)
	return c:IsCode(160023044)
end
function s.forcedgroup(c,e,tp)
	return c:IsLocation(LOCATION_MZONE) and c:IsFaceup()
end