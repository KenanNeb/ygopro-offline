--Prayers to the Egyptian Gods (fan card by TeamSamuraiX1, ygopro-offline)
--When this card is activated: You can add 1 DIVINE monster and/or 1 other monster that mentions a "Divine-Beast" monster or such a monster's card name
--from your Deck or GY to your hand, then discard 1 card.
--During your Main Phase, you can Normal Summon 1 DIVINE monster in addition to your Normal Summon/Set.
--Your Divine-Beast monsters (anywhere) are unaffected by your opponent's monster effects.
--You can only activate 1 "Prayers to the Egyptian Gods" per turn.
local s,id,o=GetID()
s.divine_mentions={5253985,7373632,32247099,41044418,59094601,79387392,
	260000101,260000102,260000103,260000104,260000105}
--the Egyptian Gods: a card that lists one of their names also counts
s.god_codes={10000000,10000010,10000020,10000080,10000090}
function s.mentions(c)
	if c:IsCode(table.unpack(s.divine_mentions)) then return true end
	for _,code in ipairs(s.god_codes) do
		if c.card_code_list and c.card_code_list[code] then return true end
		if type(c.listed_names)=="table" then
			for _,v in ipairs(c.listed_names) do
				if v==code then return true end
			end
		end
	end
	return false
end
function s.initial_effect(c)
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH+CATEGORY_HANDES)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetCountLimit(1,id+EFFECT_COUNT_CODE_OATH)
	e1:SetOperation(s.activate)
	c:RegisterEffect(e1)
	--extra Normal Summon
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_EXTRA_SUMMON_COUNT)
	e2:SetRange(LOCATION_SZONE)
	e2:SetTargetRange(LOCATION_HAND+LOCATION_MZONE,0)
	e2:SetTarget(aux.TargetBoolFunction(Card.IsAttribute,ATTRIBUTE_DIVINE))
	c:RegisterEffect(e2)
	--unaffected by opponent's monster effects
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_IMMUNE_EFFECT)
	e3:SetRange(LOCATION_SZONE)
	e3:SetTargetRange(LOCATION_HAND+LOCATION_DECK+LOCATION_MZONE+LOCATION_GRAVE+LOCATION_REMOVED+LOCATION_EXTRA,0)
	e3:SetTarget(aux.TargetBoolFunction(Card.IsRace,RACE_DIVINE))
	e3:SetValue(s.immval)
	c:RegisterEffect(e3)
end
function s.dfilter(c)
	return c:IsAttribute(ATTRIBUTE_DIVINE) and c:IsType(TYPE_MONSTER)
end
function s.mfilter(c)
	return s.mentions(c) and c:IsType(TYPE_MONSTER)
end
function s.thfilter(c)
	return (s.dfilter(c) or s.mfilter(c)) and c:IsAbleToHand()
end
function s.gcheck(g)
	if #g==1 then return true end
	local a=g:GetFirst()
	local b=g:GetNext()
	return (s.dfilter(a) and s.mfilter(b)) or (s.dfilter(b) and s.mfilter(a))
end
function s.activate(e,tp,eg,ep,ev,re,r,rp)
	if not e:GetHandler():IsRelateToEffect(e) then return end
	local g=Duel.GetMatchingGroup(aux.NecroValleyFilter(s.thfilter),tp,LOCATION_DECK+LOCATION_GRAVE,0,nil)
	if #g==0 or not Duel.SelectYesNo(tp,aux.Stringid(id,0)) then return end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local sg=g:SelectSubGroup(tp,s.gcheck,false,1,2)
	if sg and Duel.SendtoHand(sg,nil,REASON_EFFECT)>0 then
		Duel.ConfirmCards(1-tp,sg)
		Duel.ShuffleHand(tp)
		Duel.BreakEffect()
		Duel.DiscardHand(tp,nil,1,1,REASON_EFFECT+REASON_DISCARD)
	end
end
function s.immval(e,te)
	return te:IsActiveType(TYPE_MONSTER) and te:GetOwnerPlayer()~=e:GetHandlerPlayer()
end
