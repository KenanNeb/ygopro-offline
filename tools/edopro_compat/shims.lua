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
G.Card.IsPlusOrMinus=G.Card.IsPlusOrMinus or no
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
