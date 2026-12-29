-- Load EDOPro's libraries inside EDO_ENV the first time an anime card script is loaded.
-- (Not at engine start: the libraries create effects, which needs a running duel.)
function EDO_BOOT()
	local G=_G
	local env=EDO_ENV
	if env.__booted then return env end
	env.__booted=true
	for _,name in G.ipairs({"constant.lua","archetype_setcode_constants.lua","card_counter_constants.lua"}) do
		env.Duel.LoadScript(name)
	end
	-- our engine's constant values always win (EDOPro numbers would be wrong for our engine)
	for k,v in G.pairs(env) do
		if G.type(v)=="number" and G.rawget(G,k)~=nil then env[k]=nil end
	end
	-- EDOPro's 575 is "Select the card(s) to negate"; ours is another line, "negate" is HINTMSG_DISABLE
	env.HINTMSG_NEGATE=G.HINTMSG_DISABLE
	env.Duel.LoadScript("utility.lua")
	env.Duel.LoadScript("deprecated_functions.lua")
	EDO_PATCH_LOAD(env)
	EDO_PATCH_MAXIMUM(env)
	EDO_PATCH_LISTS(env)
	EDO_PATCH_PROCS(env)
	EDO_PATCH_NATIVE(env)
	for _,msg in G.ipairs(EDO_ERRORS) do G.Debug.Message("EDOPro library: "..msg) end
	return env
end
