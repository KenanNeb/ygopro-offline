local _ENV=EDO_BOOT();--ハングリーバーガー
--Hungry Burger
local s,id=GetID()
function s.initial_effect(c)
	c:EnableReviveLimit()
end