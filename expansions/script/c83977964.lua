local _ENV=EDO_BOOT();--エンディミオンの懐剣ローグ
--Rogue, the Dagger of Endymion
--scripted by pyrQ
local s,id=GetID()
function s.initial_effect(c)
	--If this card is Normal or Special Summoned: You can add 1 card that mentions "Spell Counter" in its effect text or 1 "Endymion" card from your Deck to your hand, except "Rogue, the Dagger of Endymion"
	local e1a=Effect.CreateEffect(c)
	e1a:SetDescription(aux.Stringid(id,0))
	e1a:SetCategory(CATEGORY_TOHAND+CATEGORY_SEARCH)
	e1a:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_TRIGGER_O)
	e1a:SetProperty(EFFECT_FLAG_DELAY)
	e1a:SetCode(EVENT_SUMMON_SUCCESS)
	e1a:EdoSetCountLimit(1,{id,0})
	e1a:SetTarget(s.thtg)
	e1a:SetOperation(s.thop)
	c:RegisterEffect(e1a)
	local e1b=e1a:Clone()
	e1b:SetCode(EVENT_SPSUMMON_SUCCESS)
	c:RegisterEffect(e1b)
	--During the Main Phase, if you have "Regulus, the Prince of Endymion" in your field or GY (Quick Effect): You can target 1 card your opponent controls; give control of this card to your opponent, and if you do, destroy that card
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetCategory(CATEGORY_CONTROL+CATEGORY_DESTROY)
	e2:SetType(EFFECT_TYPE_QUICK_O)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetCode(EVENT_FREE_CHAIN)
	e2:SetRange(LOCATION_MZONE)
	e2:EdoSetCountLimit(1,{id,0})
	e2:SetCondition(function(e,tp,eg,ep,ev,re,r,rp)
		return Duel.IsMainPhase() and Duel.IsExistingMatchingCard(aux.FaceupFilter(Card.IsCode,CARD_REGULUS_THE_PRINCE_OF_ENDYMION),tp,LOCATION_ONFIELD|LOCATION_GRAVE,0,1,nil)
	end)
	e2:SetTarget(s.destg)
	e2:SetOperation(s.desop)
	e2:SetHintTiming(0,TIMING_MAIN_END|TIMINGS_CHECK_MONSTER)
	c:RegisterEffect(e2)
end
s.listed_names={id,CARD_REGULUS_THE_PRINCE_OF_ENDYMION}
s.listed_series={0x12a}
s.counter_list={COUNTER_SPELL}
s.mentions_spell_counter={[59080]=true,[799183]=true,[1118137]=true,[2525268]=true,[3611830]=true,[5640330]=true,[6061630]=true,[7180418]=true,[7802006]=true,[8034697]=true,[9156135]=true,[10239627]=true,[14553285]=true,[17896384]=true,[21051146]=true,[21113684]=true,[21984400]=true,[22923081]=true,[24429467]=true,[27354732]=true,[28570310]=true,[31924889]=true,[32062913]=true,[33413279]=true,[34029630]=true,[38325384]=true,[38943357]=true,[39000945]=true,[39123673]=true,[39910367]=true,[40089744]=true,[40732515]=true,[43930492]=true,[44640691]=true,[45462639]=true,[45819647]=true,[46363422]=true,[53112492]=true,[53842431]=true,[54331123]=true,[54965929]=true,[55424270]=true,[56321639]=true,[60258960]=true,[62154416]=true,[63101919]=true,[65338781]=true,[65342096]=true,[66104644]=true,[68334074]=true,[70791313]=true,[71413901]=true,[71413902]=true,[73665146]=true,[73752131]=true,[73853830]=true,[75014062]=true,[76137614]=true,[78121572]=true,[80959027]=true,[83035296]=true,[83269557]=true,[83977964]=true,[84055227]=true,[88232397]=true,[88901771]=true,[91182675]=true,[91336701]=true,[92559258]=true,[94256039]=true,[94599451]=true,[94937430]=true,[95451366]=true,[98986900]=true}
function s.thfilter(c)
	return (s.mentions_spell_counter[c:GetOriginalCode()] or c:IsSetCard(0x12a)) and not c:IsCode(id) and c:IsAbleToHand()
end
function s.thtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return Duel.IsExistingMatchingCard(s.thfilter,tp,LOCATION_DECK,0,1,nil) end
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,nil,1,tp,LOCATION_DECK)
end
function s.thop(e,tp,eg,ep,ev,re,r,rp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATOHAND)
	local g=Duel.SelectMatchingCard(tp,s.thfilter,tp,LOCATION_DECK,0,1,1,nil)
	if #g>0 then
		Duel.SendtoHand(g,nil,REASON_EFFECT)
		Duel.ConfirmCards(1-tp,g)
	end
end
function s.destg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsControler(1-tp) and chkc:IsOnField() end
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToChangeControler() and Duel.GetLocationCount(1-tp,LOCATION_MZONE,tp,LOCATION_REASON_CONTROL)>0
		and Duel.IsExistingTarget(nil,tp,0,LOCATION_ONFIELD,1,nil) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DESTROY)
	local g=Duel.SelectTarget(tp,nil,tp,0,LOCATION_ONFIELD,1,1,nil)
	Duel.SetOperationInfo(0,CATEGORY_CONTROL,c,1,tp,0)
	Duel.SetOperationInfo(0,CATEGORY_DESTROY,g,1,tp,0)
end
function s.desop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local tc=Duel.GetFirstTarget()
	if c:IsRelateToEffect(e) and Duel.GetControl(c,1-tp) and tc:IsRelateToEffect(e) then
		Duel.Destroy(tc,REASON_EFFECT)
	end
end
if s.listed_names then
	s.card_code_list=s.card_code_list or {}
	for _,code in ipairs(s.listed_names) do s.card_code_list[code]=true end
end
