local _ENV=EDO_BOOT();--Psycho-Puppet
local s,id=GetID()
function s.initial_effect(c)
	c:EnableReviveLimit()
end