--Egyptian God's Anger (fan card by TeamSamuraiX1, ygopro-offline)
--If your opponent controls more monsters than you do, or you control a Divine-Beast monster, you can activate
--this card from your hand.
--Choose cards on the field, up to the number of Divine-Beast monsters on the field and in your GY,
--destroy them, then apply 1 of these effects.
--● Until the end of your opponent's turn, they must Special Summon monsters in Attack Position.
--● Special Summon 2 "Egyptian God Servant Tokens" (Fiend/LIGHT/Level 4/ATK 0/DEF 0).
--  They cannot be used as material for a Link Summon this turn.
--● Return control of all face-up monsters to their owners.
local s,id,o=GetID()
local TOKEN_SERVANT=260000106
function s.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_DESTROY+CATEGORY_SPECIAL_SUMMON+CATEGORY_TOKEN+CATEGORY_CONTROL)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetHintTiming(0,TIMINGS_CHECK_MONSTER+TIMING_END_PHASE)
	e1:SetTarget(s.target)
	e1:SetOperation(s.activate)
	c:RegisterEffect(e1)
	--activate from hand
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,0))
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_TRAP_ACT_IN_HAND)
	e2:SetCondition(s.handcon)
	c:RegisterEffect(e2)
end
function s.godfilter(c)
	return c:IsRace(RACE_DIVINE) and c:IsType(TYPE_MONSTER) and (c:IsFaceup() or c:IsLocation(LOCATION_GRAVE))
end
function s.handcon(e)
	local tp=e:GetHandlerPlayer()
	return Duel.GetFieldGroupCount(tp,0,LOCATION_MZONE)>Duel.GetFieldGroupCount(tp,LOCATION_MZONE,0)
		or Duel.IsExistingMatchingCard(s.godfilter,tp,LOCATION_MZONE,0,1,nil)
end
function s.godcount(tp)
	return Duel.GetMatchingGroupCount(s.godfilter,tp,LOCATION_MZONE+LOCATION_GRAVE,LOCATION_MZONE,nil)
end
function s.target(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return s.godcount(tp)>0
		and Duel.IsExistingMatchingCard(aux.TRUE,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,1,c) end
	local g=Duel.GetMatchingGroup(aux.TRUE,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,c)
	Duel.SetOperationInfo(0,CATEGORY_DESTROY,g,1,0,0)
end
function s.ctfilter(c)
	return c:IsFaceup() and c:GetControler()~=c:GetOwner()
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local ct=s.godcount(tp)
	local g=Duel.GetMatchingGroup(aux.TRUE,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,aux.ExceptThisCard(e))
	if ct==0 or #g==0 then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DESTROY)
	local dg=g:Select(tp,1,ct,nil)
	Duel.HintSelection(dg)
	if Duel.Destroy(dg,REASON_EFFECT)==0 then return end
	local b2=Duel.GetLocationCount(tp,LOCATION_MZONE)>1 and not Duel.IsPlayerAffectedByEffect(tp,59822133)
		and Duel.IsPlayerCanSpecialSummonMonster(tp,TOKEN_SERVANT,0,TYPES_TOKEN_MONSTER,0,0,4,RACE_FIEND,ATTRIBUTE_LIGHT)
	local ops={aux.Stringid(id,1)}
	local sel={1}
	if b2 then ops[#ops+1]=aux.Stringid(id,2) sel[#sel+1]=2 end
	ops[#ops+1]=aux.Stringid(id,3) sel[#sel+1]=3
	local op=sel[Duel.SelectOption(tp,table.unpack(ops))+1]
	Duel.BreakEffect()
	if op==1 then
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_FIELD)
		e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		e1:SetCode(EFFECT_LIMIT_SPECIAL_SUMMON_POSITION)
		e1:SetTargetRange(0,1)
		e1:SetTarget(s.sumlimit)
		if Duel.GetTurnPlayer()==tp then
			e1:SetReset(RESET_PHASE+PHASE_END+RESET_OPPO_TURN)
		else
			e1:SetReset(RESET_PHASE+PHASE_END)
		end
		Duel.RegisterEffect(e1,tp)
	elseif op==2 then
		for i=1,2 do
			local token=Duel.CreateToken(tp,TOKEN_SERVANT)
			Duel.SpecialSummonStep(token,0,tp,tp,false,false,POS_FACEUP)
			local e1=Effect.CreateEffect(c)
			e1:SetType(EFFECT_TYPE_SINGLE)
			e1:SetCode(EFFECT_CANNOT_BE_LINK_MATERIAL)
			e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
			e1:SetValue(1)
			e1:SetReset(RESET_EVENT+RESETS_STANDARD+RESET_PHASE+PHASE_END)
			token:RegisterEffect(e1,true)
		end
		Duel.SpecialSummonComplete()
	else
		local cg=Duel.GetMatchingGroup(s.ctfilter,tp,LOCATION_MZONE,LOCATION_MZONE,nil)
		for tc in aux.Next(cg) do
			Duel.GetControl(tc,tc:GetOwner())
		end
	end
end
function s.sumlimit(e,c,sump,sumtype,sumpos,targetp)
	return sumpos&POS_DEFENSE>0
end
