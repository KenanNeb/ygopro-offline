-- Engine functions that EDOPro has and our ocgcore does not.
-- Duel functions go into EDO_ENV.Duel only; Card methods must be global (c:Method()) and
-- none of these names exist in our engine, so TDOANE scripts are not affected.
do
local G=_G
local D=EDO_ENV.Duel
local function noop() end
local function no() return false end

D.EnableUnofficialProc=noop
D.EnableUnofficialRace=noop
D.EnableUnofficialAttribute=noop
D.SetPossibleOperationInfo=noop
D.AssumeReset=noop
D.TagSwap=noop
D.SortDeckbottom=noop
D.AttackCostPaid=noop
function D.IsAttackCostPaid() return true end
-- EDOPro duel type flags -> the rule flags of our engine (ocgcore/common.h). Our engine plays
-- Master Rule 2020, so triggers only activate where they are (TRIGGER_ONLY_IN_LOCATION) always.
local EDO_DUEL_FLAGS={
	{0x400000,0x10000},     -- DUEL_3_COLUMNS_FIELD
	{0x100000,0x20000},     -- DUEL_NO_STANDBY_PHASE
	{0x200000,0x40000},     -- DUEL_NO_MAIN_PHASE_2
	{0x200,0x80000},        -- DUEL_1ST_TURN_DRAW
	{0x800000,0x100000},    -- DUEL_DRAW_UNTIL_5
	{0x1000000,0x200000},   -- DUEL_NO_HAND_LIMIT
	{0x2000000,0x400000},   -- DUEL_UNLIMITED_SUMMONS
	{0x4000000,0x800000},   -- DUEL_INVERTED_QUICK_PRIORITY
	{0x800000000,0x1000000},-- DUEL_EXTRA_DECK_RITUAL
}
function D.IsDuelType(flags)
	flags=flags or 0
	local ours=G.Duel.GetDuelOptions and G.Duel.GetDuelOptions() or 0
	local have=0x20000 -- DUEL_TRIGGER_ONLY_IN_LOCATION
	for _,m in G.ipairs(EDO_DUEL_FLAGS) do
		if ours&m[2]~=0 then have=have|m[1] end
	end
	return flags~=0 and flags&have==flags
end
function D.GetPlayersCount() return 1 end
function D.GetStartingHand() return 5 end
function D.GetPlayerEffect(p,code)
	return G.Duel.IsPlayerAffectedByEffect(p,code)
end
-- deterministic (replays must replay the same): no duel RNG is exposed to Lua
function D.GetRandomNumber(min,max)
	if max==nil then min,max=0,min end
	return min
end
function D.RemoveCards(g)
	if G.aux.GetValueType(g)=="Card" then g=G.Group.FromCards(g) end
	return G.Duel.Exile(g,G.REASON_RULE)
end
function D.SelectFieldZone(p,count,s,o,filter)
	return G.Duel.SelectField(p,count,s,o,filter or 0)
end
function D.AnnounceNumberRange(p,min,max,...)
	local t={}
	for i=min,max do t[#t+1]=i end
	return G.Duel.AnnounceNumber(p,G.table.unpack(t))
end
function D.SelectCardsFromCodes(p,min,max,cancel,return_index,...)
	local codes={...}
	if #codes==0 then return nil end
	local code=G.Duel.AnnounceCard(p,G.table.unpack(codes))
	if return_index then
		for i,c in G.ipairs(codes) do if c==code then return {code,i} end end
	end
	return code
end
-- Deck Master (Duel Links style) and Action Cards (ARC-V) are not supported by our engine
D.IsDeckMaster=no
function D.GetDeckMaster() return nil end
D.SummonDeckMaster=noop
D.ClearDeckMasterZone=noop
G.Card.IsDeckMaster=G.Card.IsDeckMaster or no
G.Card.MoveToDeckMasterZone=G.Card.MoveToDeckMasterZone or noop
-- old trap-monster scripts finish with it; our engine needs no second step
G.Card.AddMonsterAttributeComplete=G.Card.AddMonsterAttributeComplete or noop
G.Card.IsVirus=G.Card.IsVirus or no
G.Card.IsActionCard=G.Card.IsActionCard or no
-- EDOPro's engine has Card.IsExactType (the card has all of the given type bits). utility.lua copies
-- it into Card.IsCompositeType (IsRitualMonster, IsQuickPlaySpell, IsFusionMonster, ...) before it
-- redefines IsExactType itself, so it must exist before utility.lua loads
G.Card.IsExactType=G.Card.IsExactType or function(c,typ) return (c:GetType()&typ)==typ end
-- EDOPro proc_workaround.lua sets it before Duel.MoveToField; our engine keeps the reason player itself
G.Card.SetReasonPlayer=G.Card.SetReasonPlayer or noop
-- EDOPro wrappers pass zone=nil explicitly; our engine reads a 7th argument nil as zone 0 (no zone)
function D.MoveToField(c,move_player,target_player,dest,pos,enabled,zone)
	if zone==nil then return G.Duel.MoveToField(c,move_player,target_player,dest,pos,enabled) end
	return G.Duel.MoveToField(c,move_player,target_player,dest,pos,enabled,zone)
end
-- Maximum Summon (proc_maximum.lua) puts the 3 pieces wherever the player clicks; in a Rush Duel
-- they belong Left - Center - Right in the 3 Main Monster Zones (sequences 1, 2, 3)
function EDO_PATCH_MAXIMUM(env)
	local M=env.Maximum
	if not M or M.__zones then return end
	M.__zones=true
	local FLAG_CENTER,FLAG_SIDE,FLAG_CENTER_PRE,FLAG_SIDE_PRE,FLAG_REL=170000000,170000001,170000002,170000004,180000000
	local RESET=env.RESET_EVENT+env.RESETS_STANDARD
	M.Operation=function(mats)
		local ct=#mats
		return function(e,tp,eg,ep,ev,re,r,rp,c,sg,og)
			if c==nil then return true end
			local tp=c:GetControler()
			local g=og and og:Filter(G.Card.IsLocation,nil,G.LOCATION_HAND) or G.Duel.GetFieldGroup(tp,G.LOCATION_HAND,0)
			local tg=env.aux.SelectUnselectGroup(g,e,tp,ct,ct,M.spcheck(mats),1,tp,G.HINTMSG_SPSUMMON,nil,nil,false)
			if #tg==0 then return end
			c:RegisterFlagEffect(FLAG_CENTER,RESET-G.RESET_TOFIELD,0,1)
			for tc in G.aux.Next(tg) do
				tc:RegisterFlagEffect(FLAG_SIDE,RESET-G.RESET_TOFIELD,0,1)
				tc:RegisterFlagEffect(FLAG_REL+c:GetCardID(),RESET-G.RESET_TOFIELD-G.RESET_TOGRAVE-G.RESET_LEAVE,0,1)
			end
			G.Duel.SendtoGrave(G.Duel.GetFieldGroup(tp,G.LOCATION_MZONE,0),G.REASON_RULE)
			G.Duel.MoveToField(c,tp,tp,G.LOCATION_MZONE,G.POS_FACEUP_ATTACK,true,0x4)
			for tc in G.aux.Next(tg) do
				local zone=0x8
				if tc:IsMaximumModeLeft() then zone=0x2 end
				if G.Duel.GetLocationCount(tp,G.LOCATION_MZONE,tp,G.LOCATION_REASON_TOFIELD,zone)==0 then zone=0xff end
				G.Duel.MoveToField(tc,tp,tp,G.LOCATION_MZONE,G.POS_FACEUP_ATTACK,true,zone)
			end
			c:RegisterFlagEffect(FLAG_CENTER_PRE,RESET-G.RESET_TOGRAVE-G.RESET_LEAVE,0,1)
			for tc in G.aux.Next(tg) do
				tc:RegisterFlagEffect(FLAG_SIDE_PRE,RESET-G.RESET_TOGRAVE-G.RESET_LEAVE,0,1)
			end
		end
	end
end
-- TDOANE scripts list the card names they mention with aux.AddCodeList (card_code_list), EDOPro
-- scripts with s.listed_names, and EDOPro's Card.ListsCode only reads listed_names. So an anime card
-- that searches "a Spell/Trap that mentions Slifer the Sky Dragon" would not find TDOANE cards.
-- Called after utility.lua (which defines Card.ListsCode).
function EDO_PATCH_LISTS(env)
	local lists=G.Card.ListsCode
	if not lists or G.Card.__tdoane_lists then return end
	G.Card.__tdoane_lists=true
	G.Card.ListsCode=function(c,...)
		if lists(c,...) then return true end
		local cl=c.card_code_list
		if cl then
			for _,code in G.ipairs({...}) do
				if cl[code] then return true end
			end
		end
		return false
	end
end
G.Card.IsActionSpell=G.Card.IsActionSpell or no
G.Card.IsActionTrap=G.Card.IsActionTrap or no
G.Card.IsActionField=G.Card.IsActionField or no
end

-- Functions EDOPro's helper libraries call. Built from our engine's own functions where possible.
do
local G=_G
local D=EDO_ENV.Duel
local C,Gr,E=G.Card,G.Group,G.Effect
local function noop() end
local function no() return false end

function D.GetReasonEffect() return nil end
function D.GetReasonPlayer() return nil end
function D.HasFlagEffect(p,code,ct) return G.Duel.GetFlagEffect(p,code)>=(ct or 1) end
function D.GetMetatable(code) return G.rawget(G,"c"..code) end
function D.LoadCardScript(code) return G.rawget(G,"c"..G.tostring(code):gsub("^c",""):gsub("%.lua$","")) end
D.LoadCardScriptAlias=D.LoadCardScript
-- utility.lua replaces both with EDOPro's versions, which set self_table and self_code as globals while
-- they load a script. In EDO_ENV those globals stayed behind as fields of EDO_ENV, so GetID() went on
-- returning the first such card's table: every anime card loaded after it in the duel (97 scripts call
-- Duel.LoadCardScript) got no effects. EDO_BOOT puts ours back.
local load_card_script=D.LoadCardScript
function EDO_PATCH_LOAD(env)
	env.Duel.LoadCardScript=load_card_script
	env.Duel.LoadCardScriptAlias=load_card_script
	G.rawset(env,"self_table",nil)
	G.rawset(env,"self_code",nil)
end
function D.GetMasterRule() return 5 end
function D.IsDamageStep() return G.Duel.GetCurrentPhase()==G.PHASE_DAMAGE end
function D.GetTargetCards(e)
	local g=G.Duel.GetChainInfo(0,G.CHAININFO_TARGET_CARDS)
	if not g then return G.Group.CreateGroup() end
	return g:Filter(G.Card.IsRelateToEffect,nil,e)
end
function D.GetTargetGroup(f,p,s,o,ex,...)
	local extra={...}
	return G.Duel.GetMatchingGroup(function(c) return c:IsCanBeEffectTarget() and (not f or f(c,G.table.unpack(extra))) end,p,s,o,ex)
end
function D.SelectEffect(p,...)
	local opts,map={},{}
	for i,opt in G.ipairs({...}) do
		if opt[1] then opts[#opts+1]=opt[2]; map[#opts]=i end
	end
	if #opts==0 then return nil end
	return map[G.Duel.SelectOption(p,G.table.unpack(opts))+1]
end
-- EDOPro: (tp,f,minc,maxc,use_hand,check,ex,...); ours: (tp,f,count,ex,...)
function D.CheckReleaseGroupCost(tp,f,minc,maxc,use_hand,check,ex,...)
	return G.Duel.CheckReleaseGroup(tp,f,minc or 1,ex,...)
end
function D.SelectReleaseGroupCost(tp,f,minc,maxc,use_hand,check,ex,...)
	return G.Duel.SelectReleaseGroup(tp,f,minc or 1,maxc or minc or 1,ex,...)
end
D.CheckReleaseGroupSummon=function(c,tp,e,f,minc,maxc,last,...) return G.Duel.CheckReleaseGroup(tp,f,minc or 1,nil,...) end
D.SelectReleaseGroupSummon=function(c,tp,e,f,minc,maxc,last,...) return G.Duel.SelectReleaseGroup(tp,f,minc or 1,maxc or minc or 1,nil,...) end
function D.IsPlayerCanAdditionalTributeSummon() return false end
function D.MoveToDeckTop(c) return G.Duel.MoveSequence(c,G.SEQ_DECKTOP) end
function D.MoveToDeckBottom(c) return G.Duel.MoveSequence(c,G.SEQ_DECKBOTTOM) end
function D.SummonOrSet(tp,c,ignore,e,min)
	if c:IsSummonable(ignore,e,min) then return G.Duel.Summon(tp,c,ignore,e,min) end
	return G.Duel.MSet(tp,c,ignore,e,min)
end
function D.PlaceFieldSpell(c,p,tp) return G.Duel.MoveToField(c,p,tp,G.LOCATION_FZONE,G.POS_FACEUP,true) end
function D.ActivateFieldSpell(c,e,tp) return G.Duel.MoveToField(c,tp,tp,G.LOCATION_FZONE,G.POS_FACEUP,true) end
function D.GetCardSetcodeFromCode() return nil end
function D.GetZoneWithLinkedCount() return 0 end
function D.AskAny(desc) return G.Duel.SelectYesNo(0,desc) or G.Duel.SelectYesNo(1,desc) end
function D.AskEveryone(desc) return G.Duel.SelectYesNo(0,desc) and G.Duel.SelectYesNo(1,desc) end
function D.CallCoin(p) return G.Duel.SelectOption(p,60,61)==G.Duel.TossCoin(p,1) end
function D.CountHeads(...) local n=0 for _,v in G.ipairs({...}) do if v==1 then n=n+1 end end return n end
function D.CountTails(...) local n=0 for _,v in G.ipairs({...}) do if v==0 then n=n+1 end end return n end
function D.AnnounceAnotherAttribute(g,p) local a=0 for c in G.aux.Next(g) do a=a|c:GetAttribute() end return G.Duel.AnnounceAttribute(p,1,G.ATTRIBUTE_ALL&~a) end
function D.AnnounceAnotherRace(g,p) local r=0 for c in G.aux.Next(g) do r=r|c:GetRace() end return G.Duel.AnnounceRace(p,1,G.RACE_ALL&~r) end
function D.GoatConfirm(tp,loc) end
function D.GetPossibleOperationInfo() return false end
function D.CheckPendulumZones(p) return G.Duel.CheckLocation(p,G.LOCATION_PZONE,0) or G.Duel.CheckLocation(p,G.LOCATION_PZONE,1) end

-- Group methods (do not exist in our engine)
function Gr.Includes(g1,g2) for c in G.aux.Next(g2) do if not g1:IsContains(c) then return false end end return true end
function Gr.Match(g,f,ex,...)
	local extra={...}
	local rm=g:Filter(function(c) return (f and not f(c,G.table.unpack(extra))) end,nil)
	if ex then if G.aux.GetValueType(ex)=="Card" then rm:AddCard(ex) else rm:Merge(ex) end end
	g:Sub(rm)
	return g
end
function Gr.Split(g,f,ex,...)
	local yes=g:Filter(f,ex,...)
	return yes,g-yes
end
function Gr.GetBitwiseOr(g,f,...) local v=0 for c in G.aux.Next(g) do v=v|(f(c,...) or 0) end return v end

-- Card methods
function C.GetCardEffect(c,code) return c:IsHasEffect(code) end
function C.GetCardID(c) return c:GetRealFieldID() end
function C.IsSummonCode(c,sc,st,tp,...) return c:IsCode(...) end
function C.IsOriginalType(c,t) return c:GetOriginalType()&t~=0 end
function C.IsOriginalAttribute(c,a) return c:GetOriginalAttribute()&a~=0 end
function C.IsOriginalRace(c,r) return c:GetOriginalRace()&r~=0 end
function C.IsOriginalCode(c,...) for _,code in G.ipairs({...}) do if c:GetOriginalCode()==code then return true end end return false end
C.IsDeleted=no
C.Cover=noop
function C.GetOwnEffects() return {} end
function C.GetLinkMarker(c) return 0 end

-- Effect methods
function E.GetReset() return 0,0 end
function E.GetCountLimit() return 0 end
E.RestoreCountLimit=noop
function E.GetTargetRange() return 0,0 end
E.SetReasonPlayer=noop
end

do
local G=_G
local C=G.Card
-- EDOPro c:Alias(): the code the card is treated as
function C.Alias(c) return c:GetOriginalCodeRule() end
-- EDOPro c:EnableUnsummonable(): "Cannot be Normal Summoned/Set"
function C.EnableUnsummonable(c)
	local e=G.Effect.CreateEffect(c)
	e:SetType(G.EFFECT_TYPE_SINGLE)
	e:SetProperty(G.EFFECT_FLAG_CANNOT_DISABLE+G.EFFECT_FLAG_UNCOPYABLE)
	e:SetCode(G.EFFECT_UNSUMMONABLE_CARD)
	c:RegisterEffect(e)
end
end
do
local G=_G
local E=G.Effect
-- EDOPro scripts keep a Lua table as an effect's label object ({function, function}); our engine
-- only takes a Card, Effect or Group there, so tables are kept beside the effect instead
if not E.edo_table_label then
	E.edo_table_label=true
	local labels=G.setmetatable({},{__mode="k"})
	local set,get,clone=E.SetLabelObject,E.GetLabelObject,E.Clone
	function E.SetLabelObject(e,obj)
		if G.type(obj)=="table" and G.getmetatable(obj)==nil then
			labels[e]=obj
			return
		end
		labels[e]=nil
		return set(e,obj)
	end
	function E.GetLabelObject(e)
		local t=labels[e]
		if t~=nil then return t end
		return get(e)
	end
	function E.Clone(e)
		local ne=clone(e)
		if labels[e]~=nil then labels[ne]=labels[e] end
		return ne
	end
end
end
-- Fixes for anime cards that the duel tests (tools/tests/duel_ai_test.cpp, story_duel_test.cpp) caught
do
local G=_G
local D=EDO_ENV.Duel
local C=G.Card
-- EDOPro's Duel.HintSelection takes a Card or a Group (and a second argument we have no use for);
-- ours only takes a Group. Attack Guidance Armor (Anime) and others pass a single card.
function D.HintSelection(obj)
	if obj==nil then return end
	if G.aux.GetValueType(obj)=="Card" then obj=G.Group.FromCards(obj) end
	return G.Duel.HintSelection(obj)
end
-- EDOPro's Duel.AnnounceCard also takes the filter as one table; ours only reads separate numbers, so it saw
-- the table as "0" and let nobody name any card: the player could not answer, and the computer gave up.
-- OPCODE_ALLOW_ALIASES and OPCODE_ALLOW_TOKENS do not exist in our engine (it never lists alternative
-- artworks or Tokens) and count as a wrong number there, so they are left out.
local ALLOW={[0x4000001400000000]=true,[0x4000001500000000]=true}
function D.AnnounceCard(p,...)
	local opcodes={}
	for _,arg in G.ipairs({...}) do
		for _,op in G.ipairs(G.type(arg)=="table" and arg or {arg}) do
			if not ALLOW[op] then opcodes[#opcodes+1]=op end
		end
	end
	return G.Duel.AnnounceCard(p,G.table.unpack(opcodes))
end
-- EDOPro's c:CanAttack(): the monster could declare an attack now, by the same checks our engine
-- uses when it lists the monsters that can attack in the Battle Phase. Used by the anime Egyptian Gods.
-- Plus/Minus monsters (proc_unofficial.lua) ask it in the condition of their "must attack this monster"
-- effect, and listing the attack targets checks that condition again: inside that check the targets
-- are not asked a second time (without this: endless recursion, "C stack overflow" on every check).
local listing_targets={}
function C.CanAttack(c)
	if not c:IsLocation(G.LOCATION_MZONE) or c:GetControler()~=G.Duel.GetTurnPlayer() then return false end
	if not c:IsAttackable() or c:IsHasEffect(G.EFFECT_CANNOT_ATTACK_ANNOUNCE)
		or G.Duel.IsPlayerAffectedByEffect(c:GetControler(),G.EFFECT_CANNOT_ATTACK_ANNOUNCE) then
		return false
	end
	if listing_targets[c] then return true end
	listing_targets[c]=true
	local ok,g,direct=G.pcall(c.GetAttackableTarget,c)
	listing_targets[c]=nil
	if not ok then G.error(g,0) end
	return g:GetCount()>0 or direct
end
-- Our engine only moves an attack onto one of the opponent's monsters. EDOPro scripts that send an
-- attack onto the attacker's own monster first register EFFECT_SELF_ATTACK; then the battle with
-- that monster is played out at once, as the TDOANE version of Attack Guidance Armor does.
function D.ChangeAttackTarget(tc,...)
	if G.Duel.ChangeAttackTarget(tc) then return true end
	local a=G.Duel.GetAttacker()
	local self_attack=G.rawget(EDO_ENV,"EFFECT_SELF_ATTACK")
	if tc and a and self_attack and tc~=a and tc:IsLocation(G.LOCATION_MZONE) and tc:IsControler(a:GetControler())
		and a:IsAttackable() and G.Duel.IsPlayerAffectedByEffect(a:GetControler(),self_attack) then
		G.Duel.CalculateDamage(a,tc)
		return true
	end
	return false
end
-- Called after utility.lua has loaded EDOPro's summon procedures (proc_normal.lua) and helpers.
-- A card in hand used as Synchro Material: in EDOPro's scripts the value of the effect is the filter for those cards, in
-- ours a number (their limit), which EDOPro's Synchro procedure cannot use.
function EDO_HAND_FILTER(te)
	if te and G.type(te:GetValue())=="function" then return te end
	return {GetValue=function() return function() return false end end}
end
-- Cards made for our own engine and the converted ones can be in the same duel, and what they hand each other differs.
function EDO_PATCH_NATIVE(env)
	if G.Card.__edo_native then return end
	G.Card.__edo_native=true
	G.Card.SetReasonEffect=G.Card.SetReasonEffect or function() end
	G.Card.CanChainAttack=G.Card.CanChainAttack or G.Card.IsChainAttackable
	-- EDOPro takes one Card as material too (the converted scripts call this one, build_bundle.py)
	G.Card.EdoSetMaterial=function(c,g)
		if g and G.aux.GetValueType(g)=="Card" then g=G.Group.FromCards(g) end
		return c:SetMaterial(g)
	end
	-- a Group kept in the data of a Chain Link (the cards discarded or detached as cost) must outlive the script call
	local get=G.Effect.GetChainData
	if get then
		G.Effect.GetChainData=function(e,ch)
			local data=get(e,ch)
			if data and not G.getmetatable(data) then
				G.setmetatable(data,{__newindex=function(t,k,v)
					if G.aux.GetValueType(v)=="Group" then v:KeepAlive() end
					G.rawset(t,k,v)
				end})
			end
			return data
		end
	end
	-- the card that must be a Fusion Material is a Card in our engine's scripts, a Group in EDOPro's
	local F=env.Fusion
	local function group(gc)
		if gc and G.aux.GetValueType(gc)=="Card" then return G.Group.FromCards(gc) end
		return gc
	end
	for _,name in G.ipairs({"ConditionMix","ConditionMixRep","ConditionMixRepUnfix"}) do
		local make=F and F[name]
		if make then
			F[name]=function(...)
				local f=make(...)
				return function(e,g,gc,...) return f(e,g,group(gc),...) end
			end
		end
	end
	for _,name in G.ipairs({"OperationMix","OperationMixRep","OperationMixRepUnfix"}) do
		local make=F and F[name]
		if make then
			F[name]=function(...)
				local f=make(...)
				return function(e,tp,eg,ep,ev,re,r,rp,gc,...) return f(e,tp,eg,ep,ev,re,r,rp,group(gc),...) end
			end
		end
	end
	-- the same for the card that must be a Synchro Material
	local S=env.Synchro
	for _,name in G.ipairs({"Condition","MajesticCondition","DarkCondition"}) do
		local make=S and S[name]
		if make then
			S[name]=function(...)
				local f=make(...)
				return function(e,c,smat,...) return f(e,c,group(smat),...) end
			end
		end
	end
	for _,name in G.ipairs({"Target","MajesticTarget","DarkTarget"}) do
		local make=S and S[name]
		if make then
			S[name]=function(...)
				local f=make(...)
				return function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,...) return f(e,tp,eg,ep,ev,re,r,rp,chk,c,group(smat),...) end
			end
		end
	end
	-- Our engine's Duel.LinkSummon hands on (materials to pick from, card that must be used), its Duel.XyzSummon
	-- (materials to pick from, min, max); EDOPro's procedures expect (cards that must be used, materials to pick from, min, max)
	local function link(a,b,...)
		if b and G.aux.GetValueType(b)=="Card" then return group(b),a,... end
		return a,b,...
	end
	local function xyz(a,b,...)
		if G.type(b)=="number" then return nil,a,b,... end
		return a,b,...
	end
	for lib,order in G.pairs({Link=link,Xyz=xyz}) do
		local P=env[lib]
		for _,name in G.ipairs({"Condition","Condition2"}) do
			local make=P and P[name]
			if make then
				P[name]=function(...)
					local f=make(...)
					return function(e,c,...) return f(e,c,order(...)) end
				end
			end
		end
		for _,name in G.ipairs({"Target","Target2"}) do
			local make=P and P[name]
			if make then
				P[name]=function(...)
					local f=make(...)
					return function(e,tp,eg,ep,ev,re,r,rp,chk,c,...) return f(e,tp,eg,ep,ev,re,r,rp,chk,c,order(...)) end
				end
			end
		end
		for _,name in G.ipairs({"Operation","Operation2"}) do
			local make=P and P[name]
			if make then
				P[name]=function(...)
					local f=make(...)
					return function(e,tp,eg,ep,ev,re,r,rp,c,...) return f(e,tp,eg,ep,ev,re,r,rp,c,order(...)) end
				end
			end
		end
	end
end
function EDO_PATCH_PROCS(env)
	local A=env.Auxiliary
	if A.__edo_procs then return end
	A.__edo_procs=true
	-- EDOPro picks the Tributes of a Normal Summon/Set procedure (aux.AddNormalSummonProcedure,
	-- aux.AddNormalSetProcedure) in the procedure's target; our engine never calls the target of a
	-- summon procedure, only its operation. So the operation runs the target first. Without this the
	-- anime Egyptian Gods (3 Tributes) and many other anime cards could not be Normal Summoned.
	-- Our engine passes the releasable zones as 0 when nothing limits them (EDOPro: 0xff00ff), and a
	-- Set procedure gets no Tribute count or zones at all.
	local function with_target(make)
		if not make then return nil end
		return function(...)
			local op=make(...)
			return function(e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
				minc=minc or 0
				zone=zone or 0x1f
				if not relzone or relzone==0 then relzone=0xff00ff end
				local tg=e:GetTarget()
				if tg and not tg(e,tp,eg,ep,ev,re,r,rp,1,c,minc,zone,relzone,exeff) then return end
				return op(e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
			end
		end
	end
	A.NormalSummonOperation=with_target(A.NormalSummonOperation)
	A.NormalSetOperation=with_target(A.NormalSetOperation)
	-- EDOPro keeps a Group alive while an effect holds it as its label object; ours deletes it when the
	-- script call ends unless it is kept alive. aux.DelayedOperation (and aux.RemoveUntil, which calls
	-- it) holds the affected cards that way until the phase it waits for, e.g. the anime Egyptian Gods
	-- returning to where they were Special Summoned from in the End Phase.
	local delayed=A.DelayedOperation
	if delayed then
		A.DelayedOperation=function(card_or_group,...)
			local g=card_or_group
			local t=G.aux.GetValueType(g)
			if t=="Card" then g=G.Group.FromCards(g) elseif t=="Group" then g=g:Clone() end
			if t=="Card" or t=="Group" then g:KeepAlive() end
			return delayed(g,...)
		end
	end
	EDO_PATCH_SYNCHRO_SEARCH(env)
	EDO_PATCH_FUSION_SEARCH(env)
end
-- EDOPro's search for Fusion materials with one kind that repeats ("Cyber Dragon" + 1 or more Machine monsters) has
-- the same fault as our own library had: once the player has picked some, it tries every order of them. This one uses
-- the search of our library (Auxiliary.FMixRepComplete).
function EDO_PATCH_FUSION_SEARCH(env)
	local F=env.Fusion
	if not F or not F.CheckMixRepSelected then return end
	-- proc_fusion.lua calls this in Fusion.SelectMixRep (LIBRARY_FIXES in build_bundle.py)
	function F.FindMixRep(tp,mg,sg,mustg,fc,sub,sub2,contact,sumtype,zones,chkf,fun1,minc,maxc,...)
		local A,funs=G.Auxiliary,{...}
		local function beside_others(c,g)
			return A.FMixRepPlaces(function(f,subm) return f(c,fc,subm,sub2,mg,g,tp,contact,sumtype) end,sub,fun1,funs)
		end
		local function alone(c)
			return A.FMixRepPlaces(function(f,subm) return f(c,fc,subm,sub2,nil,nil,tp,contact,sumtype) end,sub,fun1,funs)
		end
		local function check(g)
			if F.CheckAdditional and not F.CheckAdditional(tp,g,fc,sumtype,tp) then return false end
			return true,chkf==env.PLAYER_NONE or G.Duel.GetLocationCountFromEx(chkf,tp,g,fc,zones)>0
		end
		local function goal(g) return g:Includes(mustg) end
		local must=nil
		if not F.CheckAdditional then must=mustg end
		local function complete(states)
			return A.FMixRepComplete(tp,mg,sg,states,minc,maxc,#funs,beside_others,check,goal,must)
		end
		local states=A.FMixRepStates(sg,sub,maxc,#funs,beside_others)
		if complete(states) then return true end
		-- A material can depend on the ones before it ("with different names"), and then the order does count. If the
		-- cards do not fit even without that, no order helps.
		local others=A.FMixRepStates(sg,sub,maxc,#funs,alone)
		for state in G.pairs(states) do others[state]=nil end
		if not complete(others) then return false end
		return sg:IsExists(F.CheckMixRepSelected,1,nil,tp,mg,sg,mustg,G.Group.CreateGroup(),fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	end
end
-- EDOPro's search for Synchro materials (Synchro.CheckP41 picks the Tuners, Synchro.CheckP42 the others) tries
-- every order of the monsters. With 10 of them and no fitting Levels that is millions of tries for each Synchro
-- Monster in the Extra Deck, and the duel stood still. The answer depends on which monsters are picked and not on
-- the order, so each set is tried once, and a set whose Levels already are too high is not added to.
-- Cards that limit what can be used together (EFFECT_SYNCHRO_MAT_RESTRICTION) or that are used from the hand
-- change the search as it goes along, so with those every order is still tried, only up to the wanted Level.
-- Synchro.CheckP31/32, the search for cards that change the materials' Levels or types (EFFECT_SYNCHRO_CHECK),
-- stays as it was.
function EDO_PATCH_SYNCHRO_SEARCH(env)
	local S=env.Synchro
	if not S or not S.CheckP41 or not S.CheckP42 then return end
	local tuners,others=S.CheckP41,S.CheckP42
	local FROM_HAND=env.EFFECT_HAND_SYNCHRO+env.EFFECT_SYNCHRO_CHECK
	local search=nil -- what the running search knows; a search never waits for a player, so it ends in one go
	local function each(g,f) for c in G.aux.Next(g) do f(c) end end
	-- the lowest Level a monster counts as (some count as either of two)
	local function lowest_level(c,sc)
		local lv=c:GetSynchroLevel(sc)
		local a,b=lv&0xffff,(lv>>16)&0x7fff
		if b>0 and b<a then return b end
		return a
	end
	local function start(sc,...)
		local s={bit={},level={},count=0,done={},by_level=true}
		for _,g in G.ipairs({...}) do
			each(g,function(c)
				if s.bit[c] then return end
				if s.count>=62 or c:IsHasEffect(env.EFFECT_SYNCHRO_MAT_RESTRICTION) or c:IsHasEffect(FROM_HAND) then
					s.by_order=true
				end
				-- such a card can decide by itself whether the Levels fit
				if c:IsHasEffect(env.EFFECT_SYNCHRO_MATERIAL_CUSTOM) then s.by_level=false end
				s.bit[c]=1<<s.count
				s.level[c]=lowest_level(c,sc)
				s.count=s.count+1
			end)
		end
		return s
	end
	-- old: the EDOPro check; c: the monster it adds to the picked Tuners tsg and others ntsg
	local function check(old,kind,c,tsg,ntsg,lv,...)
		local s=search
		if not s.bit[c] then return old(c,...) end
		local tmask,nmask,level=0,0,s.level[c]
		each(tsg,function(tc) tmask=tmask|s.bit[tc] level=level+s.level[tc] end)
		each(ntsg,function(tc) nmask=nmask|s.bit[tc] level=level+s.level[tc] end)
		if s.by_level and level>lv then return false end
		if s.by_order then return old(c,...) end
		if kind==1 then tmask=tmask|s.bit[c] else nmask=nmask|s.bit[c] end
		local key=kind..":"..tmask..":"..nmask
		local res=s.done[key]
		if res==nil then
			res=old(c,...) and true or false
			s.done[key]=res
		end
		return res
	end
	local function outermost(s,...)
		search=s
		local ok,res=G.pcall(check,...)
		search=nil
		if not ok then G.error(res,0) end
		return res
	end
	function S.CheckP41(c,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,...)
		if search then return check(tuners,1,c,tsg,ntsg,lv,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,...) end
		return outermost(start(sc,tg,ntg,sg),tuners,1,c,tsg,ntsg,lv,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,...)
	end
	function S.CheckP42(c,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,...)
		if search then return check(others,2,c,tsg,ntsg,lv,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,...) end
		return outermost(start(sc,ntg,sg),others,2,c,tsg,ntsg,lv,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,...)
	end
end
end
