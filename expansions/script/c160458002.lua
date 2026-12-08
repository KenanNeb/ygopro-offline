local _ENV=EDO_BOOT();--フュージョン
--Fusion
--フュージョン
--Fusion
local s,id=(function() local t=GetID() return t,160204050 end)()
function s.initial_effect(c)
	--Activate
	Fusion.RegisterSummonEff(c,nil,Fusion.OnFieldMat(Card.IsFaceup))
end