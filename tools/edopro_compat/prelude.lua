-- EDOPro compatibility prelude (generated into script/procedure.lua by build_bundle.py).
-- Anime scripts start with "local _ENV=EDO_ENV;" so they see EDOPro's helper libraries,
-- while TDOANE scripts keep using the normal globals.
do
local G=_G
EDO_LIBS=EDO_LIBS or {}
EDO_ERRORS={}
local env=setmetatable({},{__index=G})
EDO_ENV=env
env._G=env
-- tables that EDOPro libraries extend with plain functions get private copies,
-- so TDOANE scripts never see EDOPro's versions
env.Duel=setmetatable({},{__index=G.Duel})
env.Debug=setmetatable({},{__index=G.Debug})
env.Auxiliary={}
env.aux=env.Auxiliary
-- load() without an environment runs the chunk in the real globals. EDOPro's deprecated_functions.lua
-- builds its wrappers with load("Auxiliary.X=..."), which replaced TDOANE's own Auxiliary.IsCodeListed,
-- nzatk, EnableSpiritReturn, ... with functions that only raise an error. Chunks loaded from EDOPro
-- code run in EDO_ENV instead.
function env.load(chunk,name,mode,chunkenv)
	if chunkenv==nil then chunkenv=env end
	return G.load(chunk,name,mode or "bt",chunkenv)
end

local loaded={}
function env.Duel.LoadScript(name)
	if loaded[name] then return true end
	local f=EDO_LIBS[name]
	if not f then return false end
	loaded[name]=true
	local ok,err=G.pcall(f)
	if not ok then EDO_ERRORS[#EDO_ERRORS+1]=name..": "..G.tostring(err) end
	return ok
end

-- count limit codes: card codes above 0x0fffffff would collide with the flag bits
local MAX_CODE=0x0fffffff
local function edo_count_code(code,flag)
	local index=0
	if G.type(code)=="table" then code,index=code[1],code[2] or 0 end
	code=code or 0
	flag=flag or 0
	local id=code&MAX_CODE
	local hi=code&~MAX_CODE
	if code>MAX_CODE and hi~=G.EFFECT_COUNT_CODE_OATH and hi~=G.EFFECT_COUNT_CODE_DUEL and hi~=G.EFFECT_COUNT_CODE_CHAIN then
		id=code%0x0ffffffb
		hi=0
	end
	if index>0 then id=(id+index*0x1000003)%0x0ffffffb end
	if id==G.EFFECT_COUNT_CODE_SINGLE and code~=G.EFFECT_COUNT_CODE_SINGLE then id=id+2 end
	return id|hi|flag
end
function G.Effect.EdoSetCountLimit(e,count,code,flag,...)
	if code==nil and flag==nil then return e:SetCountLimit(count) end
	return e:SetCountLimit(count,edo_count_code(code,flag))
end
EDO_COUNT_CODE=edo_count_code
end
