--Fusion check functions
Auxiliary.FCheckAdditional=nil
Auxiliary.FGoalCheckAdditional=nil

--Ritual check functions
Auxiliary.RCheckAdditional=nil
Auxiliary.RGCheckAdditional=nil

--Gemini Summon
function Auxiliary.IsDualState(effect)
	local c=effect:GetHandler()
	return not c:IsDisabled() and c:IsDualState()
end
function Auxiliary.IsNotDualState(effect)
	local c=effect:GetHandler()
	return c:IsDisabled() or not c:IsDualState()
end
function Auxiliary.DualNormalCondition(effect)
	local c=effect:GetHandler()
	return c:IsFaceup() and not c:IsDualState()
end
function Auxiliary.EnableDualAttribute(c)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_DUAL_SUMMONABLE)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_ADD_TYPE)
	e2:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_IGNORE_IMMUNE)
	e2:SetRange(LOCATION_MZONE+LOCATION_GRAVE)
	e2:SetCondition(Auxiliary.DualNormalCondition)
	e2:SetValue(TYPE_NORMAL)
	c:RegisterEffect(e2)
	local e3=e2:Clone()
	e3:SetCode(EFFECT_REMOVE_TYPE)
	e3:SetValue(TYPE_EFFECT)
	c:RegisterEffect(e3)
end

--Synchro Summon
function Auxiliary.Tuner(f,...)
	local ext_params=table.pack(...)
	return	function(target,syncard)
				return target:IsTuner(syncard) and (not f or f(target,table.unpack(ext_params,1,ext_params.n)))
			end
end
function Auxiliary.NonTuner(f,...)
	local ext_params=table.pack(...)
	return	function(target,syncard)
				return target:IsNotTuner(syncard) and (not f or f(target,table.unpack(ext_params,1,ext_params.n)))
			end
end
---Synchro monster, 1 tuner + min to max monsters
---@param c Card
---@param f1 function|nil
---@param f2 function|nil
---@param minc integer
---@param maxc? integer
function Auxiliary.AddSynchroProcedure(c,f1,f2,minc,maxc)
	if maxc==nil then maxc=c:GetLevel()-1 end
	local maxct=math.min(maxc,c:GetLevel()-1)
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1164)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Auxiliary.SynCondition(f1,f2,minc,maxct))
	e1:SetTarget(Auxiliary.SynTarget(f1,f2,minc,maxct))
	e1:SetOperation(Auxiliary.SynOperation(f1,f2,minc,maxct))
	e1:SetValue(SUMMON_TYPE_SYNCHRO)
	c:RegisterEffect(e1)
end
function Auxiliary.SynCondition(f1,f2,minct,maxct)
	return	function(e,c,smat,mg,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
					if minc>maxc then return false end
				end
				if smat and smat:IsTuner(c) and (not f1 or f1(smat)) then
					return Duel.CheckTunerMaterial(c,smat,f1,f2,minc,maxc,mg) end
				return Duel.CheckSynchroMaterial(c,f1,f2,minc,maxc,smat,mg)
			end
end
function Auxiliary.SynTarget(f1,f2,minct,maxct)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,mg,min,max)
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
					if minc>maxc then return false end
				end
				local g=nil
				if smat and smat:IsTuner(c) and (not f1 or f1(smat)) then
					g=Duel.SelectTunerMaterial(c:GetControler(),c,smat,f1,f2,minc,maxc,mg)
				else
					g=Duel.SelectSynchroMaterial(c:GetControler(),c,f1,f2,minc,maxc,smat,mg)
				end
				if g then
					g:KeepAlive()
					e:SetLabelObject(g)
					return true
				else return false end
			end
end
function Auxiliary.SynOperation(f1,f2,minct,maxct)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,smat,mg,min,max)
				local g=e:GetLabelObject()
				c:SetMaterial(g)
				Duel.SendtoGrave(g,REASON_MATERIAL+REASON_SYNCHRO)
				g:DeleteGroup()
			end
end
--Synchro monster, 1 tuner + 1 monster
--backward compatibility
function Auxiliary.AddSynchroProcedure2(c,f1,f2)
	Auxiliary.AddSynchroProcedure(c,f1,f2,1,1)
end
---Synchro monster, f1~f3 each 1 MONSTER + f4 min to max monsters
---@param c Card
---@param f1 function|nil
---@param f2 function|nil
---@param f3 function|nil
---@param f4 function|nil
---@param minc integer
---@param maxc integer
---@param gc? function
function Auxiliary.AddSynchroMixProcedure(c,f1,f2,f3,f4,minc,maxc,gc)
	local maxct=maxc
	if maxct>c:GetLevel() then
		maxct=c:GetLevel()
		if f1 then maxct=maxct-1 end
		if f2 then maxct=maxct-1 end
		if f3 then maxct=maxct-1 end
	end
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1164)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Auxiliary.SynMixCondition(f1,f2,f3,f4,minc,maxct,gc))
	e1:SetTarget(Auxiliary.SynMixTarget(f1,f2,f3,f4,minc,maxct,gc))
	e1:SetOperation(Auxiliary.SynMixOperation(f1,f2,f3,f4,minc,maxct,gc))
	e1:SetValue(SUMMON_TYPE_SYNCHRO)
	c:RegisterEffect(e1)
end
function Auxiliary.SynMaterialFilter(c,syncard)
	return c:IsFaceupEx() and c:IsCanBeSynchroMaterial(syncard)
end
function Auxiliary.SynLimitFilter(c,f,e,syncard)
	return f and not f(e,c,syncard)
end
function Auxiliary.GetSynchroLevelFlowerCardian(c)
	return 2
end
function Auxiliary.GetMinSynchroLevel(c,syncard)
	local lv=c:GetSynchroLevel(syncard)
	local minlv=c:GetLevel()
	while lv&MAX_PARAMETER>0 do
		minlv=math.min(minlv,lv&MAX_PARAMETER)
		lv=lv>>16
	end
	return minlv
end
function Auxiliary.GetSynMaterials(tp,syncard)
	local mg=Duel.GetSynchroMaterial(tp):Filter(Auxiliary.SynMaterialFilter,nil,syncard)
	if mg:IsExists(Card.GetHandSynchro,1,nil) then
		local mg2=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND,0,nil,syncard)
		if mg2:GetCount()>0 then mg:Merge(mg2) end
	end
	return mg
end
function Auxiliary.SynMixCondition(f1,f2,f3,f4,minct,maxct,gc)
	return	function(e,c,smat,mg1,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local minc=minct
				local maxc=maxct
				if min then
					local exct=0
					if f2 then exct=exct+1 end
					if f3 then exct=exct+1 end
					if min-exct>minc then minc=min-exct end
					if max-exct<maxc then maxc=max-exct end
					if minc>maxc then return false end
				end
				local tp=c:GetControler()
				Auxiliary.SynchroRequireState[tp]={Duel.IsPlayerAffectedByEffect(tp,EFFECT_SYNCHRO_MATERIAL_REQUIRE)}
				if smat and not smat:IsCanBeSynchroMaterial(c) then
					Auxiliary.SynchroRequireState[tp]=nil
					return false
				end
				local mg
				local mgchk=false
				local goalchk=false
				if mg1 then
					mg=mg1:Filter(Card.IsCanBeSynchroMaterial,nil,c)
					mgchk=true
					if min and min==max and #mg==#mg1 and #mg==min+1 then
						goalchk=Auxiliary.SynMixCheckGoal(tp,mg,0,0,c,Group.CreateGroup(),smat,gc,mgchk,goalchk)
						if not goalchk then
							Auxiliary.SynchroRequireState[tp]=nil
							return false
						end
					end
				else
					mg=Auxiliary.GetSynMaterials(tp,c)
				end
				if smat~=nil then mg:AddCard(smat) end
				local res=Auxiliary.SynchroRequireCheck(tp,mg)
					and mg:IsExists(Auxiliary.SynMixFilter1,1,nil,f1,f2,f3,f4,minc,maxc,c,mg,smat,gc,mgchk,goalchk)
				Auxiliary.SynchroRequireState[tp]=nil
				return res
			end
end
function Auxiliary.SynMixTarget(f1,f2,f3,f4,minct,maxct,gc)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,mg1,min,max)
				local minc=minct
				local maxc=maxct
				if min then
					local exct=0
					if f2 then exct=exct+1 end
					if f3 then exct=exct+1 end
					if min-exct>minc then minc=min-exct end
					if max-exct<maxc then maxc=max-exct end
					if minc>maxc then return false end
				end
				Auxiliary.SynchroRequireState[tp]={Duel.IsPlayerAffectedByEffect(tp,EFFECT_SYNCHRO_MATERIAL_REQUIRE)}
				::SynMixTargetSelectStart::
				local cancel=Duel.IsSummonCancelable()
				local g=Group.CreateGroup()
				local mg
				local mgchk=false
				local goalchk=false
				if mg1 then
					mg=mg1:Filter(Card.IsCanBeSynchroMaterial,nil,c)
					mgchk=true
					if min and min==max and #mg==#mg1 and #mg==min+1 and not cancel then
						g:Merge(mg)
						g:KeepAlive()
						e:SetLabelObject(g)
						Auxiliary.SynchroRequireState[tp]=nil
						return true
					end
				else
					mg=Auxiliary.GetSynMaterials(tp,c)
				end
				if smat~=nil then mg:AddCard(smat) end
				local c1
				local c2
				local c3
				local g4=Group.CreateGroup()
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
				c1=mg:Filter(Auxiliary.SynMixFilter1,nil,f1,f2,f3,f4,minc,maxc,c,mg,smat,gc,mgchk,goalchk):SelectUnselect(g,tp,false,cancel,1,1)
				if not c1 then goto SynMixTargetSelectCancel end
				g:AddCard(c1)
				if f2 then
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
					c2=mg:Filter(Auxiliary.SynMixFilter2,g,f2,f3,f4,minc,maxc,c,mg,smat,c1,gc,mgchk,goalchk):SelectUnselect(g,tp,false,cancel,1,1)
					if not c2 then goto SynMixTargetSelectCancel end
					if g:IsContains(c2) then goto SynMixTargetSelectStart end
					g:AddCard(c2)
					if f3 then
						Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
						c3=mg:Filter(Auxiliary.SynMixFilter3,g,f3,f4,minc,maxc,c,mg,smat,c1,c2,gc,mgchk,goalchk):SelectUnselect(g,tp,false,cancel,1,1)
						if not c3 then goto SynMixTargetSelectCancel end
						if g:IsContains(c3) then goto SynMixTargetSelectStart end
						g:AddCard(c3)
					end
				end
				for i=0,maxc-1 do
					local mg2=mg:Clone()
					if f4 then
						mg2=mg2:Filter(f4,g,c,c1,c2,c3)
					else
						mg2:Sub(g)
					end
					local fulltraversal=mg:IsExists(Card.IsHasEffect,1,nil,89818984)
					local cg=mg2:Filter(Auxiliary.SynMixCheckRecursive,g4,tp,g4,mg2,i,minc,maxc,c,g,smat,gc,mgchk,goalchk,fulltraversal)
					if cg:GetCount()==0 then break end
					local finish=Auxiliary.SynMixCheckGoal(tp,g4,minc,i,c,g,smat,gc,mgchk,goalchk)
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
					local c4=cg:SelectUnselect(g+g4,tp,finish,cancel,minc,maxc)
					if not c4 then
						if finish then break
						else goto SynMixTargetSelectCancel end
					end
					if g:IsContains(c4) or g4:IsContains(c4) then goto SynMixTargetSelectStart end
					g4:AddCard(c4)
				end
				g:Merge(g4)
				if g:GetCount()>0 then
					g:KeepAlive()
					e:SetLabelObject(g)
					Auxiliary.SynchroRequireState[tp]=nil
					return true
				end
				::SynMixTargetSelectCancel::
				Auxiliary.SynchroRequireState[tp]=nil
				return false
			end
end
function Auxiliary.SynMixOperation(f1,f2,f3,f4,minct,maxct,gc)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,smat,mg,min,max)
				local g=e:GetLabelObject()
				c:SetMaterial(g)
				Duel.SendtoGrave(g,REASON_MATERIAL+REASON_SYNCHRO)
				g:DeleteGroup()
			end
end
function Auxiliary.SynMixFilter1(c,f1,f2,f3,f4,minc,maxc,syncard,mg,smat,gc,mgchk,goalchk)
	return (not f1 or f1(c,syncard)) and mg:IsExists(Auxiliary.SynMixFilter2,1,c,f2,f3,f4,minc,maxc,syncard,mg,smat,c,gc,mgchk,goalchk)
end
function Auxiliary.SynMixFilter2(c,f2,f3,f4,minc,maxc,syncard,mg,smat,c1,gc,mgchk,goalchk)
	if f2 then
		return f2(c,syncard,c1)
			and (mg:IsExists(Auxiliary.SynMixFilter3,1,Group.FromCards(c1,c),f3,f4,minc,maxc,syncard,mg,smat,c1,c,gc,mgchk,goalchk)
				or minc==0 and Auxiliary.SynMixFilter4(c,nil,1,1,syncard,mg,smat,c1,nil,nil,gc,mgchk,goalchk))
	else
		return mg:IsExists(Auxiliary.SynMixFilter4,1,c1,f4,minc,maxc,syncard,mg,smat,c1,nil,nil,gc,mgchk,goalchk)
	end
end
function Auxiliary.SynMixFilter3(c,f3,f4,minc,maxc,syncard,mg,smat,c1,c2,gc,mgchk,goalchk)
	if f3 then
		return f3(c,syncard,c1,c2)
			and (mg:IsExists(Auxiliary.SynMixFilter4,1,Group.FromCards(c1,c2,c),f4,minc,maxc,syncard,mg,smat,c1,c2,c,gc,mgchk,goalchk)
				or minc==0 and Auxiliary.SynMixFilter4(c,nil,1,1,syncard,mg,smat,c1,c2,nil,gc,mgchk,goalchk))
	else
		return mg:IsExists(Auxiliary.SynMixFilter4,1,Group.FromCards(c1,c2),f4,minc,maxc,syncard,mg,smat,c1,c2,nil,gc,mgchk,goalchk)
	end
end
function Auxiliary.SynMixFilter4(c,f4,minc,maxc,syncard,mg1,smat,c1,c2,c3,gc,mgchk,goalchk)
	if f4 and not f4(c,syncard,c1,c2,c3) then return false end
	local sg=Group.FromCards(c1,c)
	if c2 then sg:AddCard(c2) end
	if c3 then sg:AddCard(c3) end
	local mg=mg1:Clone()
	if f4 then
		mg=mg:Filter(f4,sg,syncard,c1,c2,c3)
	else
		mg:Sub(sg)
	end
	return Auxiliary.SynMixCheck(mg,sg,minc-1,maxc-1,syncard,mg1,smat,gc,mgchk,goalchk)
end
function Auxiliary.SynMixCheck(mg,sg1,minc,maxc,syncard,mg1,smat,gc,mgchk,goalchk)
	local tp=syncard:GetControler()
	local sg=Group.CreateGroup()
	if minc<=0 and Auxiliary.SynMixCheckGoal(tp,sg1,0,0,syncard,sg,smat,gc,mgchk,goalchk) then return true end
	if maxc==0 then return false end
	local fulltraversal=#mg<=5 or mg1:IsExists(Card.IsHasEffect,1,nil,89818984)
	return mg:IsExists(Auxiliary.SynMixCheckRecursive,1,nil,tp,sg,mg,0,minc,maxc,syncard,sg1,smat,gc,mgchk,goalchk,fulltraversal)
end
function Auxiliary.SynMixCheckRecursive(c,tp,sg,mg,ct,minc,maxc,syncard,sg1,smat,gc,mgchk,goalchk,fulltraversal)
	sg:AddCard(c)
	ct=ct+1
	local res=Auxiliary.SynMixCheckGoal(tp,sg,minc,ct,syncard,sg1,smat,gc,mgchk,goalchk)
	if not res and ct<maxc
		and (fulltraversal or not Auxiliary.SynMixCheckPrune(sg,sg1,syncard)) then
		res=mg:IsExists(Auxiliary.SynMixCheckRecursive,1,sg,tp,sg,mg,ct,minc,maxc,syncard,sg1,smat,gc,mgchk,goalchk,fulltraversal)
	end
	sg:RemoveCard(c)
	ct=ct-1
	return res
end
function Auxiliary.SynMixCheckPrune(sg,sg1,syncard)
	local g=sg+sg1
	local sumlv=g:GetSum(Auxiliary.GetMinSynchroLevel,syncard)
	return sumlv>=syncard:GetLevel()
end
-- the material is in hand and don't has extra synchro material effect itself
-- that mean some other tuner added it as material
function Auxiliary.SynMixHandFilter(c,tp,syncard)
	if not c:IsLocation(LOCATION_HAND) then return false end
	local le={c:IsHasEffect(EFFECT_EXTRA_SYNCHRO_MATERIAL,tp)}
	for _,te in pairs(le) do
		local tf=te:GetValue()
		if Auxiliary.GetValueType(tf)=="function" then
			if tf(te,syncard) then return false end
		else
			if tf~=0 then return false end
		end
	end
	return true
end
function Auxiliary.SynMixHandCheck(g,tp,syncard)
	local hg=g:Filter(Auxiliary.SynMixHandFilter,nil,tp,syncard)
	local hct=hg:GetCount()
	if hct>0 then
		local found=false
		for c in Auxiliary.Next(g) do
			local he,hf,hmin,hmax=c:GetHandSynchro()
			if he then
				found=true
				if hf and hg:IsExists(Auxiliary.SynLimitFilter,1,c,hf,he,syncard) then return false end
				if (hmin and hct<hmin) or (hmax and hct>hmax) then return false end
			end
		end
		if not found then return false end
	end
	return true
end
function Auxiliary.SynMixCheckGoal(tp,sg,minc,ct,syncard,sg1,smat,gc,mgchk,goalchk)
	if goalchk then return true end
	if ct<minc then return false end
	local g=sg+sg1
	if Duel.GetLocationCountFromEx(tp,tp,g,syncard)<=0 then return false end
	if gc and not gc(g,syncard,tp) then return false end
	if smat and not g:IsContains(smat) then return false end
	if not Auxiliary.MustMaterialCheck(g,tp,EFFECT_MUST_BE_SMATERIAL) then return false end
	if not g:CheckWithSumEqual(Card.GetSynchroLevel,syncard:GetLevel(),g:GetCount(),g:GetCount(),syncard)
		and (not g:IsExists(Card.IsHasEffect,1,nil,89818984)
		or not g:CheckWithSumEqual(Auxiliary.GetSynchroLevelFlowerCardian,syncard:GetLevel(),g:GetCount(),g:GetCount(),syncard))
		then return false end
	if not (mgchk or Auxiliary.SynMixHandCheck(g,tp,syncard)) then return false end
	for c in Auxiliary.Next(g) do
		local le,lf,lloc,lmin,lmax=c:GetTunerLimit()
		if le then
			local lct=g:GetCount()-1
			if lloc then
				local llct=g:FilterCount(Card.IsLocation,c,lloc)
				if llct~=lct then return false end
			end
			if lf and g:IsExists(Auxiliary.SynLimitFilter,1,c,lf,le,syncard) then return false end
			if (lmin and lct<lmin) or (lmax and lct>lmax) then return false end
		end
	end
	return true
end
--Checking Tune Magician
function Auxiliary.TuneMagicianFilter(c,e)
	local f=e:GetValue()
	return f(e,c)
end
function Auxiliary.TuneMagicianCheckX(c,sg,ecode)
	local eset={c:IsHasEffect(ecode)}
	for _,te in pairs(eset) do
		if sg:IsExists(Auxiliary.TuneMagicianFilter,1,c,te) then return true end
	end
	return false
end
function Auxiliary.TuneMagicianCheckAdditionalXyz(g)
	return not g:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,g,EFFECT_TUNE_MAGICIAN_X)
end
--deprecated, use plain function instead of this factory
function Auxiliary.TuneMagicianCheckAdditionalX(ecode)
	return	function(g)
				return not g:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,g,ecode)
			end
end
function Auxiliary.SynGroupCheckLevelAddition(syncard)
	return	function(g)
				local sumlv=g:GetSum(Auxiliary.GetMinSynchroLevel,syncard)
				return sumlv<=syncard:GetLevel()
			end
end

--Xyz Summon
function Auxiliary.XyzAlterFilter(c,alterf,xyzc,e,tp,alterop)
	return alterf(c,e,tp,xyzc) and c:IsCanBeXyzMaterial(xyzc) and Duel.GetLocationCountFromEx(tp,tp,c,xyzc)>0
		and not c:IsHasEffect(EFFECT_XYZ_MIN_COUNT)
		and Auxiliary.MustMaterialCheck(c,tp,EFFECT_MUST_BE_XMATERIAL) and (not alterop or alterop(e,tp,0,c))
end
---Xyz monster, lv k*n
---@param c Card
---@param f function|nil
---@param lv integer
---@param ct integer
---@param alterf? function
---@param alterdesc? string
---@param maxct? integer
---@param alterop? function
function Auxiliary.AddXyzProcedure(c,f,lv,ct,alterf,alterdesc,maxct,alterop)
	if not maxct then maxct=ct end
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1165)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Auxiliary.XyzCondition(f,lv,ct,maxct,alterf,alterdesc,alterop))
	e1:SetTarget(Auxiliary.XyzTarget(f,lv,ct,maxct,alterf,alterdesc,alterop))
	e1:SetOperation(Auxiliary.XyzOperation(f,lv,ct,maxct,alterf,alterdesc,alterop))
	e1:SetValue(SUMMON_TYPE_XYZ)
	c:RegisterEffect(e1)
end
function Auxiliary.XyzCondition(f,lv,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,c,og,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
				end
				if alterf and (not min or min<=1) then
					if mg:IsExists(Auxiliary.XyzAlterFilter,1,nil,alterf,c,e,tp,alterop) then
						return true
					end
				end
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
				end
				if minct>=3 and mg:IsExists(Auxiliary.Xyz2XMaterialEffectFilter,1,nil,c,lv,f,tp) then
					return Auxiliary.CheckXyz2XMaterial(c,f,lv,minc,maxc,mg)
				else
					if minc>maxc then return false end
					return Duel.CheckXyzMaterial(c,f,lv,minc,maxc,og)
				end
			end
end
function Auxiliary.Xyz2XMaterialFilter(c,xyzc,lv,f)
	return c:IsFaceupEx() and c:IsCanBeXyzMaterial(xyzc) and c:IsXyzLevel(xyzc,lv) and (not f or f(c,xyzc))
end
function Auxiliary.Xyz2XMaterialEffectFilter(c,xyzc,lv,f,tp,checked)
	if not checked and not Auxiliary.Xyz2XMaterialFilter(c,xyzc,lv,f) then return false end
	local e=c:IsHasEffect(EFFECT_DOUBLE_XMATERIAL,tp)
	if not e then return false end
	local tg=e:GetTarget()
	if tg and not tg(e,xyzc,tp) then return false end
	return true
end
function Auxiliary.Xyz2XMaterialGoal(g,tp,xyzc,minc)
	if Duel.GetLocationCountFromEx(tp,tp,g,xyzc)<=0 then return false end
	local lg=g:Filter(Card.IsHasEffect,nil,EFFECT_XYZ_MIN_COUNT,tp)
	for c in Auxiliary.Next(lg) do
		local le=c:IsHasEffect(EFFECT_XYZ_MIN_COUNT)
		local ct=le:GetValue()
		if #g<ct then return false end
	end
	local ct2=0
	local limit_table={}
	for c in Auxiliary.Next(g) do
		local le=c:IsHasEffect(EFFECT_DOUBLE_XMATERIAL,tp)
		if le then
			local tg=le:GetTarget()
			local limit_value=le:GetValue() -- not fully implemented: assuming Hard once per turn effects
			if (not tg or tg(le,xyzc,tp)) and (not limit_value or not limit_table[limit_value]) then
				ct2=ct2+1
				if limit_value then
					limit_table[limit_value]=true
				end
			end
		end
	end
	return #g+ct2>=minc
end
function Auxiliary.CheckXyz2XMaterial(c,f,lv,minc,maxc,mg)
	local tp=c:GetControler()
	mg=mg:Filter(Auxiliary.Xyz2XMaterialFilter,nil,c,lv,f)
	local sg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_XMATERIAL)
	if sg:IsExists(Auxiliary.MustMaterialCounterFilter,1,nil,mg) then return false end
	Duel.SetSelectedCard(sg)
	Auxiliary.GCheckAdditional=Auxiliary.TuneMagicianCheckAdditionalXyz
	local res=mg:CheckSubGroup(Auxiliary.Xyz2XMaterialGoal,2,maxc,tp,c,minc)
	Auxiliary.GCheckAdditional=nil
	return res
end
function Auxiliary.XyzTarget(f,lv,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,og,min,max)
				if og and not min then
					return true
				end
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
				end
				local b1=true
				local b2=false
				local altg=nil
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
				end
				if alterf and (not min or min<=1) then
					altg=mg:Filter(Auxiliary.XyzAlterFilter,nil,alterf,c,e,tp,alterop)
					if minct>=3 and mg:IsExists(Auxiliary.Xyz2XMaterialEffectFilter,1,nil,c,lv,f,tp) then
						b1=Auxiliary.CheckXyz2XMaterial(c,f,lv,minc,maxc,mg)
					else
						b1=Duel.CheckXyzMaterial(c,f,lv,minc,maxc,og)
					end
					b2=#altg>0
				end
				local g=nil
				if b2 and (not b1 or Duel.SelectYesNo(tp,alterdesc)) then
					e:SetLabel(1)
					local cancel=Duel.IsSummonCancelable()
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
					local tc=altg:SelectUnselect(nil,tp,false,cancel,1,1)
					if tc then
						g=Group.FromCards(tc)
						if alterop then alterop(e,tp,1,tc) end
					end
				else
					e:SetLabel(0)
					if minct>=3 and mg:IsExists(Auxiliary.Xyz2XMaterialEffectFilter,1,nil,c,lv,f,tp) then
						mg=mg:Filter(Auxiliary.Xyz2XMaterialFilter,nil,c,lv,f)
						local cancel=Duel.IsSummonCancelable()
						local sg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_XMATERIAL)
						Duel.SetSelectedCard(sg)
						Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
						Auxiliary.GCheckAdditional=Auxiliary.TuneMagicianCheckAdditionalXyz
						g=mg:SelectSubGroup(tp,Auxiliary.Xyz2XMaterialGoal,cancel,2,maxc,tp,c,minc)
						Auxiliary.GCheckAdditional=nil
					else
						g=Duel.SelectXyzMaterial(tp,c,f,lv,minc,maxc,og)
					end
				end
				if g then
					g:KeepAlive()
					e:SetLabelObject(g)
					return true
				else return false end
			end
end
function Auxiliary.XyzOperation(f,lv,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,og,min,max)
				if og and not min then
					Auxiliary.Xyz2XMaterialOperation(tp,og,c,minct,maxct)
					local sg=Group.CreateGroup()
					local tc=og:GetFirst()
					while tc do
						local sg1=tc:GetOverlayGroup()
						sg:Merge(sg1)
						tc=og:GetNext()
					end
					Duel.SendtoGrave(sg,REASON_RULE)
					c:SetMaterial(og)
					Duel.Overlay(c,og)
				else
					local mg=e:GetLabelObject()
					if e:GetLabel()==1 then
						local mg2=mg:GetFirst():GetOverlayGroup()
						if mg2:GetCount()~=0 then
							Duel.Overlay(c,mg2)
						end
					else
						Auxiliary.Xyz2XMaterialOperation(tp,mg,c,minct,maxct)
						local sg=Group.CreateGroup()
						local tc=mg:GetFirst()
						while tc do
							local sg1=tc:GetOverlayGroup()
							sg:Merge(sg1)
							tc=mg:GetNext()
						end
						Duel.SendtoGrave(sg,REASON_RULE)
					end
					c:SetMaterial(mg)
					Duel.Overlay(c,mg)
					mg:DeleteGroup()
				end
			end
end
function Auxiliary.Xyz2XMaterialOperation(tp,mg,xyzc,minct,maxct)
	local sg=mg:Clone()
	while #sg<minct do
		local g=sg:Filter(Auxiliary.Xyz2XMaterialEffectFilter,nil,xyzc,nil,nil,tp,true)
		if #g>1 then
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RESOLVECARD)
			g=g:Select(tp,1,1,nil)
		end
		local tc=g:GetFirst()
		local te=tc:IsHasEffect(EFFECT_DOUBLE_XMATERIAL,tp)
		Duel.Hint(HINT_CARD,0,tc:GetCode())
		te:UseCountLimit(tp)
		sg:RemoveCard(tc)
		minct=minct-2
	end
end
---Xyz monster, any condition(level free)
---@param c Card
---@param f function|nil
---@param gf function|nil
---@param minc integer
---@param maxc integer
---@param alterf? function
---@param alterdesc? string
---@param alterop? function
function Auxiliary.AddXyzProcedureLevelFree(c,f,gf,minc,maxc,alterf,alterdesc,alterop)
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1165)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Auxiliary.XyzLevelFreeCondition(f,gf,minc,maxc,alterf,alterdesc,alterop))
	e1:SetTarget(Auxiliary.XyzLevelFreeTarget(f,gf,minc,maxc,alterf,alterdesc,alterop))
	e1:SetOperation(Auxiliary.XyzLevelFreeOperation(f,gf,minc,maxc,alterf,alterdesc,alterop))
	e1:SetValue(SUMMON_TYPE_XYZ)
	c:RegisterEffect(e1)
end
-- not fully implemented: EFFECT_DOUBLE_XMATERIAL is not supported
function Auxiliary.XyzLevelFreeFilter(c,xyzc,f)
	return (not c:IsOnField() or c:IsFaceup()) and c:IsCanBeXyzMaterial(xyzc) and (not f or f(c,xyzc))
end
function Auxiliary.XyzLevelFreeGoal(g,tp,xyzc,gf)
	if Duel.GetLocationCountFromEx(tp,tp,g,xyzc)<=0 then return false end
	if gf and not gf(g,xyzc,tp) then return false end
	local lg=g:Filter(Card.IsHasEffect,nil,EFFECT_XYZ_MIN_COUNT)
	for c in Auxiliary.Next(lg) do
		local le=c:IsHasEffect(EFFECT_XYZ_MIN_COUNT)
		local ct=le:GetValue()
		if #g<ct then return false end
	end
	return true
end
function Auxiliary.XyzLevelFreeCondition(f,gf,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,c,og,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
				end
				if maxc<minc then return false end
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
				end
				if alterf and (not min or min<=1) then
					if mg:IsExists(Auxiliary.XyzAlterFilter,1,nil,alterf,c,e,tp,alterop) then
						return true
					end
				end
				mg=mg:Filter(Auxiliary.XyzLevelFreeFilter,nil,c,f)
				local sg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_XMATERIAL)
				if sg:IsExists(Auxiliary.MustMaterialCounterFilter,1,nil,mg) then return false end
				Duel.SetSelectedCard(sg)
				Auxiliary.GCheckAdditional=Auxiliary.TuneMagicianCheckAdditionalXyz
				local res=mg:CheckSubGroup(Auxiliary.XyzLevelFreeGoal,minc,maxc,tp,c,gf)
				Auxiliary.GCheckAdditional=nil
				return res
			end
end
function Auxiliary.XyzLevelFreeTarget(f,gf,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,og,min,max)
				if og and not min then
					return true
				end
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
				end
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
				end
				local b1=true
				local b2=false
				local altg=nil
				local sg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_XMATERIAL)
				if alterf and (not min or min<=1) then
					altg=mg:Filter(Auxiliary.XyzAlterFilter,nil,alterf,c,e,tp,alterop)
					mg=mg:Filter(Auxiliary.XyzLevelFreeFilter,nil,c,f)
					Duel.SetSelectedCard(sg)
					Auxiliary.GCheckAdditional=Auxiliary.TuneMagicianCheckAdditionalXyz
					b1=mg:CheckSubGroup(Auxiliary.XyzLevelFreeGoal,minc,maxc,tp,c,gf)
					Auxiliary.GCheckAdditional=nil
					b2=#altg>0
				else
					mg=mg:Filter(Auxiliary.XyzLevelFreeFilter,nil,c,f)
				end
				local g=nil
				local cancel=Duel.IsSummonCancelable()
				if b2 and (not b1 or Duel.SelectYesNo(tp,alterdesc)) then
					e:SetLabel(1)
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
					local tc=altg:SelectUnselect(nil,tp,false,cancel,1,1)
					if tc then
						g=Group.FromCards(tc)
						if alterop then alterop(e,tp,1,tc) end
					end
				else
					e:SetLabel(0)
					Duel.SetSelectedCard(sg)
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
					Auxiliary.GCheckAdditional=Auxiliary.TuneMagicianCheckAdditionalXyz
					g=mg:SelectSubGroup(tp,Auxiliary.XyzLevelFreeGoal,cancel,minc,maxc,tp,c,gf)
					Auxiliary.GCheckAdditional=nil
				end
				if g and g:GetCount()>0 then
					g:KeepAlive()
					e:SetLabelObject(g)
					return true
				else return false end
			end
end
function Auxiliary.XyzLevelFreeOperation(f,gf,minct,maxct,alterf,alterdesc,alterop)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,og,min,max)
				if og and not min then
					local sg=Group.CreateGroup()
					local tc=og:GetFirst()
					while tc do
						local sg1=tc:GetOverlayGroup()
						sg:Merge(sg1)
						tc=og:GetNext()
					end
					Duel.SendtoGrave(sg,REASON_RULE)
					c:SetMaterial(og)
					Duel.Overlay(c,og)
				else
					local mg=e:GetLabelObject()
					if e:GetLabel()==1 then
						local mg2=mg:GetFirst():GetOverlayGroup()
						if mg2:GetCount()~=0 then
							Duel.Overlay(c,mg2)
						end
					else
						local sg=Group.CreateGroup()
						local tc=mg:GetFirst()
						while tc do
							local sg1=tc:GetOverlayGroup()
							sg:Merge(sg1)
							tc=mg:GetNext()
						end
						Duel.SendtoGrave(sg,REASON_RULE)
					end
					c:SetMaterial(mg)
					Duel.Overlay(c,mg)
					mg:DeleteGroup()
				end
			end
end

--Fusion Summon

---Fusion monster, mixed materials (fixed count)
---@param fcard Card
---@param sub boolean Can be fusion summoned with substitute material
---@param insf boolean Can be fusion summoned with no material (Instant Fusion)
---@param ... number|function|table
function Auxiliary.AddFusionProcMix(fcard,sub,insf,...)
	if fcard:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={...}
	local fun={}
	local mat={}
	for i=1,#val do
		if type(val[i])=='function' then
			fun[i]=function(c,fc,subm,mg,sg) return val[i](c,fc,subm,mg,sg) and not c:IsHasEffect(6205579) end
		elseif type(val[i])=='table' then
			fun[i]=function(c,fc,subm,mg,sg)
					for _,fcode in ipairs(val[i]) do
						if type(fcode)=='function' then
							if fcode(c,fc,subm,mg,sg) and not c:IsHasEffect(6205579) then return true end
						elseif type(fcode)=='number' then
							if c:IsFusionCode(fcode) or (subm and c:CheckFusionSubstitute(fc)) then return true end
						end
					end
					return false
			end
			for _,fcode in ipairs(val[i]) do
				if type(fcode)=='number' then mat[fcode]=true end
			end
		elseif type(val[i])=='number' then
			fun[i]=function(c,fc,subm) return c:IsFusionCode(val[i]) or (subm and c:CheckFusionSubstitute(fc)) end
			mat[val[i]]=true
		end
	end
	local mt=getmetatable(fcard)
	if mt.material==nil then
		mt.material=mat
	end
	if mt.material_count==nil then
		mt.material_count={#fun,#fun}
	end
	for index,_ in pairs(mat) do
		Auxiliary.AddCodeList(fcard,index)
	end
	local e1=Effect.CreateEffect(fcard)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Auxiliary.FConditionMix(insf,sub,table.unpack(fun)))
	e1:SetOperation(Auxiliary.FOperationMix(insf,sub,table.unpack(fun)))
	fcard:RegisterEffect(e1)
end
function Auxiliary.FConditionMix(insf,sub,...)
	--g:Material group(nil for Instant Fusion)
	--gc:Material already used
	--chkf: check field, default:PLAYER_NONE
	--chkf&0x100: Not fusion summon, can use substitute (Hex-Sealed Fusion)
	--chkf&0x200: Not fusion summon, can't use substitute ("Contact Fusion", Neos Fusion)
	local funs={...}
	return	function(e,g,gc,chkfnf)
				if g==nil then return insf and Auxiliary.MustMaterialCheck(nil,e:GetHandlerPlayer(),EFFECT_MUST_BE_FMATERIAL) end
				local c=e:GetHandler()
				local tp=c:GetControler()
				local hexsealed=chkfnf&0x100>0
				local notfusion=chkfnf&0x200>0
				local sub2=(sub or hexsealed) and not notfusion
				local mg=g:Filter(Auxiliary.FConditionFilterMix,c,c,sub2,notfusion,table.unpack(funs))
				if gc then
					if not mg:IsContains(gc) then return false end
					Duel.SetSelectedCard(gc)
				end
				return mg:CheckSubGroup(Auxiliary.FCheckMixGoal,#funs,#funs,tp,c,sub2,chkfnf,table.unpack(funs))
			end
end
function Auxiliary.FOperationMix(insf,sub,...)
	local funs={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkfnf)
				local c=e:GetHandler()
				local hexsealed=chkfnf&0x100>0
				local notfusion=chkfnf&0x200>0
				local sub2=(sub or hexsealed) and not notfusion
				local cancel=notfusion and Duel.GetCurrentChain()==0
				local mg=eg:Filter(Auxiliary.FConditionFilterMix,c,c,sub2,notfusion,table.unpack(funs))
				if gc then Duel.SetSelectedCard(gc) end
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
				local sg=mg:SelectSubGroup(tp,Auxiliary.FCheckMixGoal,cancel,#funs,#funs,tp,c,sub2,chkfnf,table.unpack(funs))
				if sg then
					Duel.SetFusionMaterial(sg)
				else
					Duel.SetFusionMaterial(Group.CreateGroup())
				end
			end
end
function Auxiliary.FConditionFilterMix(c,fc,sub,notfusion,...)
	local check_type=notfusion and SUMMON_TYPE_SPECIAL or SUMMON_TYPE_FUSION
	if not c:IsCanBeFusionMaterial(fc,check_type) then return false end
	for i,f in ipairs({...}) do
		if f(c,fc,sub) then return true end
	end
	return false
end
function Auxiliary.FCheckMix(c,mg,sg,fc,sub,fun1,fun2,...)
	if fun2 then
		sg:AddCard(c)
		local res=false
		if fun1(c,fc,false,mg,sg) then
			res=mg:IsExists(Auxiliary.FCheckMix,1,sg,mg,sg,fc,sub,fun2,...)
		elseif sub and fun1(c,fc,true,mg,sg) then
			res=mg:IsExists(Auxiliary.FCheckMix,1,sg,mg,sg,fc,false,fun2,...)
		end
		sg:RemoveCard(c)
		return res
	else
		return fun1(c,fc,sub,mg,sg)
	end
end
--if sg1 is subset of sg2 then not Auxiliary.FCheckAdditional(tp,sg1,fc) -> not Auxiliary.FCheckAdditional(tp,sg2,fc)
function Auxiliary.FCheckMixGoal(sg,tp,fc,sub,chkfnf,...)
	local chkf=chkfnf&0xff
	local not_fusion=chkfnf&(0x100|0x200)>0
	if not not_fusion and sg:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,sg,EFFECT_TUNE_MAGICIAN_F) then return false end
	if not Auxiliary.MustMaterialCheck(sg,tp,EFFECT_MUST_BE_FMATERIAL) then return false end
	local g=Group.CreateGroup()
	return sg:IsExists(Auxiliary.FCheckMix,1,nil,sg,g,fc,sub,...) and (chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(tp,tp,sg,fc)>0)
		and (not Auxiliary.FCheckAdditional or Auxiliary.FCheckAdditional(tp,sg,fc))
		and (not Auxiliary.FGoalCheckAdditional or Auxiliary.FGoalCheckAdditional(tp,sg,fc))
end

---Fusion monster, mixed material * minc to maxc + material + ...
---@param fcard Card
---@param sub boolean Can be fusion summoned with substitute material
---@param insf boolean Can be fusion summoned with no material (Instant Fusion)
---@param fun1 number|function|table
---@param minc integer
---@param maxc integer
---@param ... number|function|table
function Auxiliary.AddFusionProcMixRep(fcard,sub,insf,fun1,minc,maxc,...)
	if fcard:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={fun1,...}
	local fun={}
	local mat={}
	for i=1,#val do
		if type(val[i])=='function' then
			fun[i]=function(c,fc,subm) return val[i](c,fc,subm) and not c:IsHasEffect(6205579) end
		elseif type(val[i])=='table' then
			fun[i]=function(c,fc,subm)
					for _,fcode in ipairs(val[i]) do
						if type(fcode)=='function' then
							if fcode(c,fc,subm) and not c:IsHasEffect(6205579) then return true end
						elseif type(fcode)=='number' then
							if c:IsFusionCode(fcode) or (subm and c:CheckFusionSubstitute(fc)) then return true end
						end
					end
					return false
			end
			for _,fcode in ipairs(val[i]) do
				if type(fcode)=='number' then mat[fcode]=true end
			end
		elseif type(val[i])=='number' then
			fun[i]=function(c,fc,subm) return c:IsFusionCode(val[i]) or (subm and c:CheckFusionSubstitute(fc)) end
			mat[val[i]]=true
		end
	end
	local mt=getmetatable(fcard)
	if mt.material==nil then
		mt.material=mat
	end
	if mt.material_count==nil then
		mt.material_count={#fun+minc-1,#fun+maxc-1}
	end
	for index,_ in pairs(mat) do
		Auxiliary.AddCodeList(fcard,index)
	end
	local e1=Effect.CreateEffect(fcard)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Auxiliary.FConditionMixRep(insf,sub,fun[1],minc,maxc,table.unpack(fun,2)))
	e1:SetOperation(Auxiliary.FOperationMixRep(insf,sub,fun[1],minc,maxc,table.unpack(fun,2)))
	fcard:RegisterEffect(e1)
end
function Auxiliary.FConditionMixRep(insf,sub,fun1,minc,maxc,...)
	local funs={...}
	return	function(e,g,gc,chkfnf)
				if g==nil then return insf and Auxiliary.MustMaterialCheck(nil,e:GetHandlerPlayer(),EFFECT_MUST_BE_FMATERIAL) end
				local c=e:GetHandler()
				local tp=c:GetControler()
				local hexsealed=chkfnf&0x100>0
				local notfusion=chkfnf&0x200>0
				local sub2=(sub or hexsealed) and not notfusion
				local mg=g:Filter(Auxiliary.FConditionFilterMix,c,c,sub2,notfusion,fun1,table.unpack(funs))
				if gc then
					if not mg:IsContains(gc) then return false end
					local sg=Group.CreateGroup()
					return Auxiliary.FSelectMixRep(gc,tp,mg,sg,c,sub2,chkfnf,fun1,minc,maxc,table.unpack(funs))
				end
				local sg=Group.CreateGroup()
				return mg:IsExists(Auxiliary.FSelectMixRep,1,nil,tp,mg,sg,c,sub2,chkfnf,fun1,minc,maxc,table.unpack(funs))
			end
end
function Auxiliary.FOperationMixRep(insf,sub,fun1,minc,maxc,...)
	local funs={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkfnf)
				local c=e:GetHandler()
				local tp=c:GetControler()
				local hexsealed=chkfnf&0x100>0
				local notfusion=chkfnf&0x200>0
				local sub2=(sub or hexsealed) and not notfusion
				local cancel=notfusion and Duel.GetCurrentChain()==0
				local mg=eg:Filter(Auxiliary.FConditionFilterMix,c,c,sub2,notfusion,fun1,table.unpack(funs))
				local sg=Group.CreateGroup()
				if gc then sg:AddCard(gc) end
				while sg:GetCount()<maxc+#funs do
					local cg=mg:Filter(Auxiliary.FSelectMixRep,sg,tp,mg,sg,c,sub2,chkfnf,fun1,minc,maxc,table.unpack(funs))
					if cg:GetCount()==0 then break end
					local finish=Auxiliary.FCheckMixRepGoal(tp,sg,c,sub2,chkfnf,fun1,minc,maxc,table.unpack(funs))
					local cancel_group=sg:Clone()
					if gc then cancel_group:RemoveCard(gc) end
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
					local tc=cg:SelectUnselect(cancel_group,tp,finish,cancel,minc+#funs,maxc+#funs)
					if not tc then
						if not finish then sg:Clear() end
						break
					end
					if sg:IsContains(tc) then
						sg:RemoveCard(tc)
					else
						sg:AddCard(tc)
					end
				end
				Duel.SetFusionMaterial(sg)
			end
end
function Auxiliary.FCheckMixRep(sg,g,fc,sub,chkf,fun1,minc,maxc,fun2,...)
	if fun2 then
		return sg:IsExists(Auxiliary.FCheckMixRepFilter,1,g,sg,g,fc,sub,chkf,fun1,minc,maxc,fun2,...)
	else
		local ct1=sg:FilterCount(fun1,g,fc,sub)
		local ct2=sg:FilterCount(fun1,g,fc,false)
		return ct1==sg:GetCount()-g:GetCount() and ct1-ct2<=1
	end
end
function Auxiliary.FCheckMixRepFilter(c,sg,g,fc,sub,chkf,fun1,minc,maxc,fun2,...)
	if fun2(c,fc,sub) then
		g:AddCard(c)
		sub=sub and fun2(c,fc,false)
		local res=Auxiliary.FCheckMixRep(sg,g,fc,sub,chkf,fun1,minc,maxc,...)
		g:RemoveCard(c)
		return res
	end
	return false
end
function Auxiliary.FCheckMixRepGoalCheck(tp,sg,fc,chkfnf)
	local not_fusion=chkfnf&(0x100|0x200)>0
	if not not_fusion and sg:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,sg,EFFECT_TUNE_MAGICIAN_F) then return false end
	if not Auxiliary.MustMaterialCheck(sg,tp,EFFECT_MUST_BE_FMATERIAL) then return false end
	if Auxiliary.FGoalCheckAdditional and not Auxiliary.FGoalCheckAdditional(tp,sg,fc) then return false end
	return true
end
function Auxiliary.FCheckMixRepGoal(tp,sg,fc,sub,chkfnf,fun1,minc,maxc,...)
	local chkf=chkfnf&0xff
	if sg:GetCount()<minc+#{...} or sg:GetCount()>maxc+#{...} then return false end
	if not (chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(tp,tp,sg,fc)>0) then return false end
	if Auxiliary.FCheckAdditional and not Auxiliary.FCheckAdditional(tp,sg,fc) then return false end
	if not Auxiliary.FCheckMixRepGoalCheck(tp,sg,fc,chkfnf) then return false end
	local g=Group.CreateGroup()
	return Auxiliary.FCheckMixRep(sg,g,fc,sub,chkf,fun1,minc,maxc,...)
end
--Can the picked cards sg be completed to a full set of materials with the other cards of mg?
--The order of the picked cards makes no difference, so each card is given a place once: with many cards picked and
--one that does not fit, trying every order of them never ended.
function Auxiliary.FCheckMixRepSelected(tp,mg,sg,fc,sub,chkfnf,fun1,minc,maxc,...)
	local funs={...}
	local chkf=chkfnf&0xff
	local not_fusion=chkfnf&(0x100|0x200)>0
	local known={}
	local function places(c)
		if not known[c] then known[c]={Auxiliary.FMixRepPlaces(function(f,subm) return f(c,fc,subm) end,sub,fun1,funs)} end
		return table.unpack(known[c])
	end
	local function check(g)
		if Auxiliary.FCheckAdditional and not Auxiliary.FCheckAdditional(tp,g,fc) then return false end
		--cards that cannot be used together cannot be used together with more cards either
		if not not_fusion and g:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,g,EFFECT_TUNE_MAGICIAN_F) then return false end
		return true,chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(tp,tp,g,fc)>0
	end
	local function goal(g) return Auxiliary.FCheckMixRepGoalCheck(tp,g,fc,chkfnf) end
	local must=nil
	if not Auxiliary.FCheckAdditional and not Auxiliary.FGoalCheckAdditional then must=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_FMATERIAL) end
	local states=Auxiliary.FMixRepStates(sg,sub,maxc,#funs,places)
	return Auxiliary.FMixRepComplete(tp,mg,sg,states,minc,maxc,#funs,places,check,goal,must)
end
--Where a card fits: bits 0 to #funs-1 are the materials that are needed once, bit #funs is the one that repeats.
--First value: the card as itself, second value: the card as itself or as a substitute.
function Auxiliary.FMixRepPlaces(fits,sub,fun1,funs)
	local as_itself,as_any=0,0
	for i=0,#funs do
		local f=funs[i+1] or fun1
		if fits(f,false) then as_itself=as_itself|1<<i end
		if sub and fits(f,true) then as_any=as_any|1<<i end
	end
	return as_itself,as_any
end
--A state says how a set of cards is placed: bits 0 to n-1 are the taken places, bit n is set while a substitute can
--still be used. Calls next_state with each state that one more card in one of the places leads to.
function Auxiliary.FMixRepPlace(state,as_itself,as_any,places,n,next_state)
	local can=state&(1<<n)>0 and as_any or as_itself
	for i=0,n do
		local place=1<<i
		if can&places&place>0 and (i==n or state&place==0) then
			local new=as_itself&place>0 and state or state&~(1<<n)
			if i<n then new=new|place end
			if next_state(new,i==n) then return true end
		end
	end
	return false
end
--Every state the cards of sg can be placed in, with the number of cards in the repeated place
function Auxiliary.FMixRepStates(sg,sub,maxc,n,places)
	local states={[sub and 1<<n or 0]=0}
	local used=Group.CreateGroup()
	for c in Auxiliary.Next(sg:Clone()) do
		used:AddCard(c)
		local as_itself,as_any=places(c,used)
		local new_states={}
		for state,rep in pairs(states) do
			Auxiliary.FMixRepPlace(state,as_itself,as_any,(2<<n)-1,n,function(new,repeated)
				local count=repeated and rep+1 or rep
				if count<=maxc then new_states[new]=count end
			end)
		end
		states=new_states
	end
	return states
end
--Tries to complete sg from one of these states, each set of cards once.
--check(g): whether cards may be added to g at all, and whether there is a zone for the Fusion Monster
--goal(g): the last check of a full set. must: when set, only the cards missing from it can make goal succeed
function Auxiliary.FMixRepComplete(tp,mg,sg,states,minc,maxc,n,places,check,goal,must)
	local cards={}
	for c in Auxiliary.Next(mg:Clone()) do
		if not sg:IsContains(c) then cards[#cards+1]=c end
	end
	local g=sg:Clone()
	local all=(1<<n)-1
	local tried={}
	local function complete(state,rep,used)
		local key=state..":"..used
		if tried[key] then return false end
		tried[key]=true
		local possible,zone=check(g)
		if not possible then return false end
		local missing=~state&all
		local open=missing|(rep<maxc and 1<<n or 0)
		local only=nil
		if zone then
			if missing>0 then
				open=missing&-missing
			elseif rep>=minc then
				if goal(g) then return true end
				only=must
			end
		end
		if open==0 then return false end
		for i,c in ipairs(cards) do
			if used:byte(i)==48 and (not only or only:IsContains(c))
				and (zone or c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)) then
				g:AddCard(c)
				local as_itself,as_any=places(c,g)
				local now_used=used:sub(1,i-1).."1"..used:sub(i+1)
				local res=Auxiliary.FMixRepPlace(state,as_itself,as_any,open,n,function(new,repeated)
					return complete(new,repeated and rep+1 or rep,now_used)
				end)
				g:RemoveCard(c)
				if res then return true end
			end
		end
		return false
	end
	for state,rep in pairs(states) do
		if complete(state,rep,("0"):rep(#cards)) then return true end
	end
	return false
end
function Auxiliary.FSelectMixRep(c,tp,mg,sg,fc,sub,chkfnf,...)
	sg:AddCard(c)
	local res=false
	if Auxiliary.FCheckAdditional and not Auxiliary.FCheckAdditional(tp,sg,fc) then
		res=false
	elseif Auxiliary.FCheckMixRepGoal(tp,sg,fc,sub,chkfnf,...) then
		res=true
	else
		res=Auxiliary.FCheckMixRepSelected(tp,mg,sg,fc,sub,chkfnf,...)
	end
	sg:RemoveCard(c)
	return res
end

---Fusion monster, name + name
---@param c Card
---@param code1 integer
---@param code2 integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCode2(c,code1,code2,sub,insf)
	Auxiliary.AddFusionProcMix(c,sub,insf,code1,code2)
end
---Fusion monster, name + name + name
---@param c Card
---@param code1 integer
---@param code2 integer
---@param code3 integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCode3(c,code1,code2,code3,sub,insf)
	Auxiliary.AddFusionProcMix(c,sub,insf,code1,code2,code3)
end
---Fusion monster, name + name + name + name
---@param c Card
---@param code1 integer
---@param code2 integer
---@param code3 integer
---@param code4 integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCode4(c,code1,code2,code3,code4,sub,insf)
	Auxiliary.AddFusionProcMix(c,sub,insf,code1,code2,code3,code4)
end
---Fusion monster, name * n
---@param c Card
---@param code1 integer
---@param cc integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCodeRep(c,code1,cc,sub,insf)
	local code={}
	for i=1,cc do
		code[i]=code1
	end
	Auxiliary.AddFusionProcMix(c,sub,insf,table.unpack(code))
end
---Fusion monster, name * minc to maxc
---@param c Card
---@param code1 integer|table
---@param minc integer
---@param maxc integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCodeRep2(c,code1,minc,maxc,sub,insf)
	Auxiliary.AddFusionProcMixRep(c,sub,insf,code1,minc,maxc)
end
---Fusion monster, name + condition * n
---@param c Card
---@param code1 integer|table
---@param f function|table
---@param cc integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCodeFun(c,code1,f,cc,sub,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f
	end
	Auxiliary.AddFusionProcMix(c,sub,insf,code1,table.unpack(fun))
end
---Fusion monster, condition + condition
---@param c Card
---@param f1 function|table
---@param f2 function|table
---@param insf boolean
function Auxiliary.AddFusionProcFun2(c,f1,f2,insf)
	Auxiliary.AddFusionProcMix(c,false,insf,f1,f2)
end
---Fusion monster, condition * n
---@param c Card
---@param f function|table
---@param cc integer
---@param insf boolean
function Auxiliary.AddFusionProcFunRep(c,f,cc,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f
	end
	Auxiliary.AddFusionProcMix(c,false,insf,table.unpack(fun))
end
---Fusion monster, condition * minc to maxc
---@param c Card
---@param f function|table
---@param minc integer
---@param maxc integer
---@param insf boolean
function Auxiliary.AddFusionProcFunRep2(c,f,minc,maxc,insf)
	Auxiliary.AddFusionProcMixRep(c,false,insf,f,minc,maxc)
end
---Fusion monster, condition1 + condition2 * n
---@param c Card
---@param f1 function|table
---@param f2 function|table
---@param cc integer
---@param insf boolean
function Auxiliary.AddFusionProcFunFun(c,f1,f2,cc,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f2
	end
	Auxiliary.AddFusionProcMix(c,false,insf,f1,table.unpack(fun))
end
--Fusion monster, condition1 + condition2 * minc to maxc
function Auxiliary.AddFusionProcFunFunRep(c,f1,f2,minc,maxc,insf)
	Auxiliary.AddFusionProcMixRep(c,false,insf,f2,minc,maxc,f1)
end
---Fusion monster, name + condition * minc to maxc
---@param c Card
---@param code1 integer|table
---@param f function|table
---@param minc integer
---@param maxc integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCodeFunRep(c,code1,f,minc,maxc,sub,insf)
	Auxiliary.AddFusionProcMixRep(c,sub,insf,f,minc,maxc,code1)
end
---Fusion monster, name + name + condition * minc to maxc
---@param c Card
---@param code1 integer|table
---@param code2 integer|table
---@param f function|table
---@param minc integer
---@param maxc integer
---@param sub boolean
---@param insf boolean
function Auxiliary.AddFusionProcCode2FunRep(c,code1,code2,f,minc,maxc,sub,insf)
	Auxiliary.AddFusionProcMixRep(c,sub,insf,f,minc,maxc,code1,code2)
end
---Fusion monster, Shaddoll materials
---@param c Card
---@param attr integer
function Auxiliary.AddFusionProcShaddoll(c,attr)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Auxiliary.FShaddollCondition(attr))
	e1:SetOperation(Auxiliary.FShaddollOperation(attr))
	c:RegisterEffect(e1)
end
function Auxiliary.FShaddollFilter(c,fc,attr)
	return (Auxiliary.FShaddollFilter1(c) or Auxiliary.FShaddollFilter2(c,attr)) and c:IsCanBeFusionMaterial(fc) and not c:IsHasEffect(6205579)
end
function Auxiliary.FShaddollExFilter(c,fc,attr,fe)
	return c:IsFaceup() and not c:IsImmuneToEffect(fe) and Auxiliary.FShaddollFilter(c,fc,attr)
end
function Auxiliary.FShaddollFilter1(c)
	return c:IsFusionSetCard(0x9d)
end
function Auxiliary.FShaddollFilter2(c,attr)
	return c:IsFusionAttribute(attr) or c:IsHasEffect(4904633)
end
function Auxiliary.FShaddollSpFilter1(c,fc,tp,mg,exg,attr,chkf)
	return mg:IsExists(Auxiliary.FShaddollSpFilter2,1,c,fc,tp,c,attr,chkf)
		or (exg and exg:IsExists(Auxiliary.FShaddollSpFilter2,1,c,fc,tp,c,attr,chkf))
end
function Auxiliary.FShaddollSpFilter2(c,fc,tp,mc,attr,chkf)
	local sg=Group.FromCards(c,mc)
	if sg:IsExists(Auxiliary.TuneMagicianCheckX,1,nil,sg,EFFECT_TUNE_MAGICIAN_F) then return false end
	if not Auxiliary.MustMaterialCheck(sg,tp,EFFECT_MUST_BE_FMATERIAL) then return false end
	if Auxiliary.FCheckAdditional and not Auxiliary.FCheckAdditional(tp,sg,fc)
		or Auxiliary.FGoalCheckAdditional and not Auxiliary.FGoalCheckAdditional(tp,sg,fc) then return false end
	return ((Auxiliary.FShaddollFilter1(c) and Auxiliary.FShaddollFilter2(mc,attr))
		or (Auxiliary.FShaddollFilter2(c,attr) and Auxiliary.FShaddollFilter1(mc)))
		and (chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(tp,tp,sg,fc)>0)
end
function Auxiliary.FShaddollCondition(attr)
	return 	function(e,g,gc,chkf)
				if g==nil then return Auxiliary.MustMaterialCheck(nil,e:GetHandlerPlayer(),EFFECT_MUST_BE_FMATERIAL) end
				local c=e:GetHandler()
				local mg=g:Filter(Auxiliary.FShaddollFilter,nil,c,attr)
				local tp=e:GetHandlerPlayer()
				local fc=Duel.GetFieldCard(tp,LOCATION_FZONE,0)
				local exg=nil
				if fc and fc:IsHasEffect(81788994) and fc:IsCanRemoveCounter(tp,0x16,3,REASON_EFFECT) then
					local fe=fc:IsHasEffect(81788994)
					exg=Duel.GetMatchingGroup(Auxiliary.FShaddollExFilter,tp,0,LOCATION_MZONE,mg,c,attr,fe)
				end
				if gc then
					if not mg:IsContains(gc) then return false end
					return Auxiliary.FShaddollSpFilter1(gc,c,tp,mg,exg,attr,chkf)
				end
				return mg:IsExists(Auxiliary.FShaddollSpFilter1,1,nil,c,tp,mg,exg,attr,chkf)
			end
end
function Auxiliary.FShaddollOperation(attr)
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkf)
				local c=e:GetHandler()
				local mg=eg:Filter(Auxiliary.FShaddollFilter,nil,c,attr)
				local fc=Duel.GetFieldCard(tp,LOCATION_FZONE,0)
				local exg=nil
				if fc and fc:IsHasEffect(81788994) and fc:IsCanRemoveCounter(tp,0x16,3,REASON_EFFECT) then
					local fe=fc:IsHasEffect(81788994)
					exg=Duel.GetMatchingGroup(Auxiliary.FShaddollExFilter,tp,0,LOCATION_MZONE,mg,c,attr,fe)
				end
				local g=nil
				if gc then
					g=Group.FromCards(gc)
					mg:RemoveCard(gc)
				else
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
					g=mg:FilterSelect(tp,Auxiliary.FShaddollSpFilter1,1,1,nil,c,tp,mg,exg,attr,chkf)
					mg:Sub(g)
				end
				if exg and exg:IsExists(Auxiliary.FShaddollSpFilter2,1,nil,c,tp,g:GetFirst(),attr,chkf)
					and (mg:GetCount()==0 or (exg:GetCount()>0 and Duel.SelectYesNo(tp,Auxiliary.Stringid(81788994,0)))) then
					fc:RemoveCounter(tp,0x16,3,REASON_EFFECT)
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
					local sg=exg:FilterSelect(tp,Auxiliary.FShaddollSpFilter2,1,1,nil,c,tp,g:GetFirst(),attr,chkf)
					g:Merge(sg)
				else
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
					local sg=mg:FilterSelect(tp,Auxiliary.FShaddollSpFilter2,1,1,nil,c,tp,g:GetFirst(),attr,chkf)
					g:Merge(sg)
				end
				Duel.SetFusionMaterial(g)
			end
end

--Fusion Summon Effect
function Auxiliary.FMaterialFilter(c,e,tp)
	return c:IsCanBeFusionMaterial()
end
function Auxiliary.FMaterialRemoveFilter(c,e,tp)
	return c:IsAbleToRemove()
end
function Auxiliary.FMaterialToGraveFilter(c,e,tp)
	return c:IsAbleToGrave()
end
function Auxiliary.FMaterialToGrave(mat)
	Duel.SendtoGrave(mat,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
end
function Auxiliary.FMaterialRemove(mat)
	Duel.Remove(mat,POS_FACEUP,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
end
function Auxiliary.FMaterialToDeck(mat)
	Duel.SendtoDeck(mat,nil,2,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
end
---Add Fusion Summon with table `params`.
---@param c Card
---@param params table
---@return Effect
function Auxiliary.AddFusionEffectProcUltimate(c,params)
	--filter,mat_location,mat_filter,mat_operation,gc,reg,get_extra_mat,include_this_card
	--grave_filter,grave_operation,removed_filter,removed_operation,deck_filter,deck_operation,extra_filter,extra_operation
	--get_fcheck,get_gcheck,get_fgoalcheck,foperation,fcheck,gcheck,fgoalcheck,spsummon_nocheck
	--category,opinfo,mat_operation2,foperation2
	if params.mat_location==nil then params.mat_location=LOCATION_HAND+LOCATION_MZONE end
	if params.mat_filter==nil then params.mat_filter=Auxiliary.FMaterialFilter end
	if params.mat_operation==nil then params.mat_operation=Auxiliary.FMaterialToGrave end
	if params.grave_filter==nil then params.grave_filter=Auxiliary.FMaterialRemoveFilter end
	if params.grave_operation==nil then params.grave_operation=Auxiliary.FMaterialRemove end
	if params.removed_operation==nil then params.removed_operation=params.mat_operation end
	if params.deck_filter==nil then params.deck_filter=Auxiliary.FMaterialToGraveFilter end
	if params.deck_operation==nil then params.deck_operation=params.mat_operation end
	if params.extra_filter==nil then params.extra_filter=Auxiliary.FMaterialToGraveFilter end
	if params.extra_operation==nil then params.extra_operation=params.mat_operation end
	if params.spsummon_nocheck==nil then params.spsummon_nocheck=false end
	if params.category==nil then params.category=0 end
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON|CATEGORY_FUSION_SUMMON|params.category)
	e1:SetTarget(Auxiliary.FusionEffectUltimateTarget(params))
	e1:SetOperation(Auxiliary.FusionEffectUltimateOperation(params))
	if params.reg~=false then
		e1:SetType(EFFECT_TYPE_ACTIVATE)
		e1:SetCode(EVENT_FREE_CHAIN)
		c:RegisterEffect(e1)
	end
	return e1
end
Auxiliary.FMaterialBase=nil
function Auxiliary.FusionEffectUltimateFilter(c,e,tp,mg,chkf,params)
	--mg,gc,f1,f2,get_fcheck,spsummon_nocheck
	if not c:IsType(TYPE_FUSION) then return false end
	if not c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_FUSION,tp,params.spsummon_nocheck,false) then return false end
	if params.filter1 and not params.filter1(c) then return false end
	if params.filter2 and not params.filter2(c) then return false end
	if params.get_fcheck then Auxiliary.FCheckAdditional=params.get_fcheck(c,e,tp) end
	local res=c:CheckFusionMaterial(mg,params.gc,chkf)
	if params.get_fcheck then Auxiliary.FCheckAdditional=nil end
	return res
end
function Auxiliary.FusionEffectUltimateMatFilter(c,e,tp,f)
	return not c:IsImmuneToEffect(e) and (not f or f(c,e,tp))
end
function Auxiliary.FusionEffectUltimateMatLocFilter(c,e,tp,loc,f)
	return not c:IsLocation(loc) or (not f or f(c,e,tp))
end
function Auxiliary.FusionEffectUltimateTarget(params)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then
					local chkf=tp
					local gc
					if params.include_this_card then
						gc=e:GetHandler()
					end
					local mgall,mgbase=Duel.GetFusionMaterial(tp,params.mat_location)
					local mgex=Group.CreateGroup()
					if params.get_extra_mat then mgex=params.get_extra_mat(e,tp,eg,ep,ev,re,r,rp) end
					mgall:Merge(mgex)
					mgbase:Merge(mgex)
					local mg1=mgall:Filter(Auxiliary.FusionEffectUltimateMatFilter,nil,e,tp,params.mat_filter)
						:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_GRAVE,params.grave_filter)
						:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_REMOVED,params.removed_filter)
						:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_DECK,params.deck_filter)
						:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_EXTRA,params.extra_filter)
					if gc then mg1:AddCard(gc) end
					Auxiliary.FMaterialBase=mgbase:Filter(Auxiliary.IsInGroup,nil,mg1)
					Auxiliary.FCheckAdditional=params.fcheck
					Auxiliary.GCheckAdditional=params.gcheck
					if params.get_gcheck then
						Auxiliary.GCheckAdditional=params.get_gcheck(e,tp,nil)
					end
					Auxiliary.FGoalCheckAdditional=params.fgoalcheck
					local res=Duel.IsExistingMatchingCard(Auxiliary.FusionEffectUltimateFilter,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg1,chkf,{
						filter1=params.filter,
						gc=gc,
						get_fcheck=params.get_fcheck,
						spsummon_nocheck=params.spsummon_nocheck
					})
					Auxiliary.FCheckAdditional=nil
					Auxiliary.GCheckAdditional=nil
					if not res then
						local ce=Duel.GetChainMaterial(tp)
						if ce~=nil then
							local fgroup=ce:GetTarget()
							local mg2=fgroup(ce,e,tp):Filter(Auxiliary.FusionEffectUltimateMatFilter,nil,e,tp,params.mat_filter)
							local mf=ce:GetValue()
							res=Duel.IsExistingMatchingCard(Auxiliary.FusionEffectUltimateFilter,tp,LOCATION_EXTRA,0,1,nil,e,tp,mg2,chkf,{
								filter1=params.filter,
								filter2=mf,
								gc=gc,
								get_fcheck=params.get_fcheck
							})
						end
					end
					Auxiliary.FMaterialBase=nil
					Auxiliary.FGoalCheckAdditional=nil
					return res
				end
				Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_EXTRA)
				if params.mat_operation==Auxiliary.FMaterialRemove
					or params.grave_operation==Auxiliary.FMaterialRemove
					or params.deck_operation==Auxiliary.FMaterialRemove then
					Duel.SetOperationInfo(0,CATEGORY_REMOVE,nil,1,tp,params.mat_location)
					e:SetCategory(e:GetCategory()|CATEGORY_REMOVE)
				end
				if params.mat_operation==Auxiliary.FMaterialToDeck
					or params.grave_operation==Auxiliary.FMaterialToDeck
					or params.deck_operation==Auxiliary.FMaterialToDeck then
					Duel.SetOperationInfo(0,CATEGORY_TODECK,nil,1,tp,params.mat_location)
					e:SetCategory(e:GetCategory()|CATEGORY_TODECK)
				end
				if params.mat_location&LOCATION_DECK>0 then
					e:SetCategory(e:GetCategory()|CATEGORY_DECKDES)
				end
				if params.opinfo then
					params.opinfo(e,tp)
				end
			end
end
---
---@param params table
---@return function
function Auxiliary.FusionEffectUltimateOperation(params)
	return	function(e,tp,eg,ep,ev,re,r,rp)
				local chkf=tp
				local gc
				if params.include_this_card then
					gc=e:GetHandler()
					if gc:IsOnField() and gc:IsFacedown() or not gc:IsRelateToEffect(e) or gc:IsImmuneToEffect(e) then return end
				end
				local mgall,mgbase=Duel.GetFusionMaterial(tp,params.mat_location)
				local mgex=Group.CreateGroup()
				if params.get_extra_mat then mgex=params.get_extra_mat(e,tp,eg,ep,ev,re,r,rp) end
				mgall:Merge(mgex)
				mgbase:Merge(mgex)
				local mg1=mgall:Filter(Auxiliary.FusionEffectUltimateMatFilter,nil,e,tp,params.mat_filter)
					:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_GRAVE,params.grave_filter)
					:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_REMOVED,params.removed_filter)
					:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_DECK,params.deck_filter)
					:Filter(Auxiliary.FusionEffectUltimateMatLocFilter,nil,e,tp,LOCATION_EXTRA,params.extra_filter)
				if gc then mg1:AddCard(gc) end
				Auxiliary.FMaterialBase=mgbase:Filter(Auxiliary.IsInGroup,nil,mg1)
				Auxiliary.FCheckAdditional=params.fcheck
				Auxiliary.GCheckAdditional=params.gcheck
				if params.get_gcheck then
					Auxiliary.GCheckAdditional=params.get_gcheck(e,tp,nil)
				end
				Auxiliary.FGoalCheckAdditional=params.fgoalcheck
				local sg1=Duel.GetMatchingGroup(Auxiliary.FusionEffectUltimateFilter,tp,LOCATION_EXTRA,0,nil,e,tp,mg1,chkf,{
					filter1=params.filter,
					gc=gc,
					get_fcheck=params.get_fcheck,
					spsummon_nocheck=params.spsummon_nocheck
				})
				Auxiliary.FCheckAdditional=nil
				Auxiliary.GCheckAdditional=nil
				local mg2=nil
				local sg2=nil
				local ce=Duel.GetChainMaterial(tp)
				if ce then
					local fgroup=ce:GetTarget()
					mg2=fgroup(ce,e,tp):Filter(Auxiliary.FusionEffectUltimateMatFilter,nil,e,tp,params.mat_filter)
					local mf=ce:GetValue()
					sg2=Duel.GetMatchingGroup(Auxiliary.FusionEffectUltimateFilter,tp,LOCATION_EXTRA,0,nil,e,tp,mg2,chkf,{
						filter1=params.filter,
						filter2=mf,
						gc=gc,
						get_fcheck=params.get_fcheck
					})
				end
				if sg1:GetCount()>0 or (sg2~=nil and sg2:GetCount()>0) then
					local sg=sg1:Clone()
					if sg2 then sg:Merge(sg2) end
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
					local tg=sg:Select(tp,1,1,nil)
					local tc=tg:GetFirst()
					Auxiliary.FCheckAdditional=params.fcheck
					Auxiliary.GCheckAdditional=params.gcheck
					if params.get_gcheck then
						Auxiliary.GCheckAdditional=params.get_gcheck(e,tp,tc)
					end
					if params.get_fcheck then Auxiliary.FCheckAdditional=params.get_fcheck(tc,e,tp) end
					if sg1:IsContains(tc) and (sg2==nil or not sg2:IsContains(tc) or ce and not Duel.SelectYesNo(tp,ce:GetDescription())) then
						local mat1=Duel.SelectFusionMaterial(tp,tc,mg1,gc,chkf)
						tc:SetMaterial(mat1)
						if params.mat_operation2 then params.mat_operation2(e,tp,mat1) end
						if params.grave_operation~=params.mat_operation then
							local mat=mat1:Filter(Card.IsLocation,nil,LOCATION_GRAVE)
							mat1:Sub(mat)
							params.grave_operation(mat)
						end
						if params.removed_operation~=params.mat_operation then
							local mat=mat1:Filter(Card.IsLocation,nil,LOCATION_REMOVED)
							mat1:Sub(mat)
							params.removed_operation(mat)
						end
						if params.deck_operation~=params.mat_operation then
							local mat=mat1:Filter(Card.IsLocation,nil,LOCATION_DECK)
							mat1:Sub(mat)
							params.deck_operation(mat)
						end
						if params.extra_operation~=params.mat_operation then
							local mat=mat1:Filter(Card.IsLocation,nil,LOCATION_EXTRA)
							mat1:Sub(mat)
							params.extra_operation(mat)
						end
						params.mat_operation(mat1)
						Duel.BreakEffect()
						Duel.SpecialSummon(tc,SUMMON_TYPE_FUSION,tp,tp,params.spsummon_nocheck,false,POS_FACEUP)
					elseif ce and mg2 then
						local mat2=Duel.SelectFusionMaterial(tp,tc,mg2,gc,chkf)
						local fop=ce:GetOperation()
						fop(ce,e,tp,tc,mat2)
					end
					tc:CompleteProcedure()
					if params.foperation then params.foperation(e,tp,tc) end
				end
				Auxiliary.FCheckAdditional=nil
				Auxiliary.GCheckAdditional=nil
				Auxiliary.FGoalCheckAdditional=nil
				Auxiliary.FMaterialBase=nil
				if params.foperation2 then params.foperation2(e,tp,eg,ep,ev,re,r,rp) end
			end
end
function Auxiliary.AddFusionEffectProc(c,filter,mat_location,mat_filter,mat_operation,params)
	if params==nil then params={} end
	params.filter=filter
	params.mat_location=mat_location
	params.mat_filter=mat_filter
	params.mat_operation=mat_operation
	return Auxiliary.AddFusionEffectProcUltimate(c,params)
end

--Contact Fusion
function Auxiliary.AddContactFusionProcedure(c,filter,self_location,opponent_location,mat_operation,...)
	self_location=self_location or 0
	opponent_location=opponent_location or 0
	local operation_params={...}
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_SPSUMMON_PROC)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e2:SetRange(LOCATION_EXTRA)
	e2:SetCondition(Auxiliary.ContactFusionCondition(filter,self_location,opponent_location))
	e2:SetTarget(Auxiliary.ContactFusionTarget(filter,self_location,opponent_location))
	e2:SetOperation(Auxiliary.ContactFusionOperation(mat_operation,operation_params))
	c:RegisterEffect(e2)
	return e2
end
function Auxiliary.ContactFusionMaterialFilter(c,fc,filter)
	return c:IsCanBeFusionMaterial(fc,SUMMON_TYPE_SPECIAL) and (not filter or filter(c,fc))
end
function Auxiliary.ContactFusionCondition(filter,self_location,opponent_location)
	return	function(e,c)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local mg=Duel.GetMatchingGroup(Auxiliary.ContactFusionMaterialFilter,tp,self_location,opponent_location,c,c,filter)
				return c:CheckFusionMaterial(mg,nil,tp|0x200)
			end
end
function Auxiliary.ContactFusionTarget(filter,self_location,opponent_location)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c)
				local mg=Duel.GetMatchingGroup(Auxiliary.ContactFusionMaterialFilter,tp,self_location,opponent_location,c,c,filter)
				local g=Duel.SelectFusionMaterial(tp,c,mg,nil,tp|0x200)
				if #g>0 then
					g:KeepAlive()
					e:SetLabelObject(g)
					return true
				else return false end
			end
end
function Auxiliary.ContactFusionOperation(mat_operation,operation_params)
	return	function(e,tp,eg,ep,ev,re,r,rp,c)
				local g=e:GetLabelObject()
				c:SetMaterial(g)
				mat_operation(g,table.unpack(operation_params))
				g:DeleteGroup()
			end
end
--send to deck of contact fusion
function Auxiliary.ContactFusionSendToDeck(c)
	return	function(g)
				local cg=g:Filter(Card.IsFacedown,nil)
				if cg:GetCount()>0 then
					Duel.ConfirmCards(1-c:GetControler(),cg)
				end
				local hg=g:Filter(Card.IsLocation,nil,LOCATION_GRAVE+LOCATION_REMOVED)
				if hg:GetCount()>0 then
					Duel.HintSelection(hg)
				end
				Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_COST)
			end
end
Auxiliary.tdcfop=Auxiliary.ContactFusionSendToDeck

--Ritual Summon
function Auxiliary.AddRitualProcUltimate(c,filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	summon_location=summon_location or LOCATION_HAND
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(Auxiliary.RitualUltimateTarget(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,extra_target))
	e1:SetOperation(Auxiliary.RitualUltimateOperation(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,extra_operation))
	if not pause then
		c:RegisterEffect(e1)
	end
	return e1
end
---@param g Group
---@param c Card
---@param lv integer
---@return boolean
function Auxiliary.RitualCheckGreater(g,c,lv)
	Duel.SetSelectedCard(g)
	return g:CheckWithSumGreater(Card.GetRitualLevel,lv,c)
end
---@param g Group
---@param c Card
---@param lv integer
---@return boolean
function Auxiliary.RitualCheckEqual(g,c,lv)
	return g:CheckWithSumEqual(Card.GetRitualLevel,lv,#g,#g,c)
end
---@param g Group
---@param tp integer
---@param c Card
---@param lv integer
---@param greater_or_equal string
---|"'Greater'"
---|"'Equal'"
---@return boolean
function Auxiliary.RitualCheck(g,tp,c,lv,greater_or_equal)
	-- Check if there's space to summon
	if c:IsLocation(LOCATION_EXTRA) then
		if Duel.GetLocationCountFromEx(tp,tp,g,c)<=0 then
			return false
		end
	else
		if Duel.GetMZoneCount(tp,g,tp)<=0 then
			return false
		end
	end
	return Auxiliary["RitualCheck"..greater_or_equal](g,c,lv) and (not c.mat_group_check or c.mat_group_check(g,tp))
		and (not Auxiliary.RCheckAdditional or Auxiliary.RCheckAdditional(tp,g,c))
end
function Auxiliary.RitualCheckAdditionalLevel(c,rc)
	local raw_level=c:GetRitualLevel(rc)
	local lv1=raw_level&0xffff
	local lv2=raw_level>>16
	if lv2>0 then
		return math.min(lv1,lv2)
	else
		return lv1
	end
end
function Auxiliary.RitualCheckAdditional(c,lv,greater_or_equal)
	if greater_or_equal=="Equal" then
		return	function(g)
					return (not Auxiliary.RGCheckAdditional or Auxiliary.RGCheckAdditional(g)) and g:GetSum(Auxiliary.RitualCheckAdditionalLevel,c)<=lv
				end
	else
		return	function(g,ec)
					if ec then
						return (not Auxiliary.RGCheckAdditional or Auxiliary.RGCheckAdditional(g,ec)) and g:GetSum(Auxiliary.RitualCheckAdditionalLevel,c)-Auxiliary.RitualCheckAdditionalLevel(ec,c)<=lv
					else
						return not Auxiliary.RGCheckAdditional or Auxiliary.RGCheckAdditional(g)
					end
				end
	end
end
function Auxiliary.RitualUltimateFilter(c,filter,e,tp,m1,m2,level_function,greater_or_equal,chk)
	if bit.band(c:GetType(),0x81)~=0x81 or (filter and not filter(c,e,tp,chk)) or not c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,tp,false,true) then return false end
	local mg=m1:Filter(Card.IsCanBeRitualMaterial,c,c)
	if m2 then
		mg:Merge(m2)
	end
	if c.mat_filter then
		mg=mg:Filter(c.mat_filter,c,tp)
	else
		mg:RemoveCard(c)
	end
	local lv=level_function(c)
	Auxiliary.GCheckAdditional=Auxiliary.RitualCheckAdditional(c,lv,greater_or_equal)
	local res=mg:CheckSubGroup(Auxiliary.RitualCheck,1,lv,tp,c,lv,greater_or_equal)
	Auxiliary.GCheckAdditional=nil
	return res
end
function Auxiliary.RitualExtraFilter(c,f)
	return c:GetLevel()>0 and f(c) and c:IsType(TYPE_MONSTER) and c:IsAbleToRemove()
end
function Auxiliary.RitualUltimateTarget(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,extra_target)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then
					local mg=Duel.GetRitualMaterial(tp)
					if mat_filter then mg=mg:Filter(mat_filter,nil,e,tp,true) end
					local exg=nil
					if grave_filter then
						exg=Duel.GetMatchingGroup(Auxiliary.RitualExtraFilter,tp,LOCATION_GRAVE,0,nil,grave_filter)
					end
					return Duel.IsExistingMatchingCard(Auxiliary.RitualUltimateFilter,tp,summon_location,0,1,nil,filter,e,tp,mg,exg,level_function,greater_or_equal,true)
				end
				Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,summon_location)
				if grave_filter then
					Duel.SetOperationInfo(0,CATEGORY_REMOVE,nil,0,tp,LOCATION_GRAVE)
				end
				if extra_target then
					extra_target(e,tp,eg,ep,ev,re,r,rp)
				end
			end
end
function Auxiliary.RitualUltimateOperation(filter,level_function,greater_or_equal,summon_location,grave_filter,mat_filter,extra_operation)
	return	function(e,tp,eg,ep,ev,re,r,rp)
				::RitualUltimateSelectStart::
				local mg=Duel.GetRitualMaterial(tp)
				if mat_filter then mg=mg:Filter(mat_filter,nil,e,tp) end
				local exg=nil
				if grave_filter then
					exg=Duel.GetMatchingGroup(Auxiliary.RitualExtraFilter,tp,LOCATION_GRAVE,0,nil,grave_filter)
				end
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
				local tg=Duel.SelectMatchingCard(tp,Auxiliary.NecroValleyFilter(Auxiliary.RitualUltimateFilter),tp,summon_location,0,1,1,nil,filter,e,tp,mg,exg,level_function,greater_or_equal)
				local tc=tg:GetFirst()
				local mat
				if tc then
					mg=mg:Filter(Card.IsCanBeRitualMaterial,tc,tc)
					if exg then
						mg:Merge(exg)
					end
					if tc.mat_filter then
						mg=mg:Filter(tc.mat_filter,tc,tp)
					else
						mg:RemoveCard(tc)
					end
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RELEASE)
					local lv=level_function(tc)
					Auxiliary.GCheckAdditional=Auxiliary.RitualCheckAdditional(tc,lv,greater_or_equal)
					mat=mg:SelectSubGroup(tp,Auxiliary.RitualCheck,true,1,lv,tp,tc,lv,greater_or_equal)
					Auxiliary.GCheckAdditional=nil
					if not mat then goto RitualUltimateSelectStart end
					tc:SetMaterial(mat)
					Duel.ReleaseRitualMaterial(mat)
					Duel.BreakEffect()
					Duel.SpecialSummon(tc,SUMMON_TYPE_RITUAL,tp,tp,false,true,POS_FACEUP)
					tc:CompleteProcedure()
				end
				if extra_operation then
					extra_operation(e,tp,eg,ep,ev,re,r,rp,tc,mat)
				end
			end
end
--Ritual Summon, geq fixed lv
function Auxiliary.AddRitualProcGreater(c,filter,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	return Auxiliary.AddRitualProcUltimate(c,filter,Card.GetOriginalLevel,"Greater",summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcGreaterCode(c,code1,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1)
	return Auxiliary.AddRitualProcGreater(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
--Ritual Summon, equal to fixed lv
function Auxiliary.AddRitualProcEqual(c,filter,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	return Auxiliary.AddRitualProcUltimate(c,filter,Card.GetOriginalLevel,"Equal",summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcEqualCode(c,code1,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1)
	return Auxiliary.AddRitualProcEqual(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
--Ritual Summon, equal to monster lv
function Auxiliary.AddRitualProcEqual2(c,filter,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	return Auxiliary.AddRitualProcUltimate(c,filter,Card.GetLevel,"Equal",summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcEqual2Code(c,code1,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1)
	return Auxiliary.AddRitualProcEqual2(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcEqual2Code2(c,code1,code2,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1,code2)
	return Auxiliary.AddRitualProcEqual2(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1,code2),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
--Ritual Summon, geq monster lv
function Auxiliary.AddRitualProcGreater2(c,filter,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	return Auxiliary.AddRitualProcUltimate(c,filter,Card.GetLevel,"Greater",summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcGreater2Code(c,code1,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1)
	return Auxiliary.AddRitualProcGreater2(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end
function Auxiliary.AddRitualProcGreater2Code2(c,code1,code2,summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
	Auxiliary.AddCodeList(c,code1,code2)
	return Auxiliary.AddRitualProcGreater2(c,Auxiliary.FilterBoolFunction(Card.IsCode,code1,code2),summon_location,grave_filter,mat_filter,pause,extra_operation,extra_target)
end

--Pendulum Summon
--add procedure to Pendulum monster, also allows registeration of activation effect
function Auxiliary.EnablePendulumAttribute(c,reg)
	if not Auxiliary.PendulumChecklist then
		Auxiliary.PendulumChecklist=0
		local ge1=Effect.CreateEffect(c)
		ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge1:SetCode(EVENT_PHASE_START+PHASE_DRAW)
		ge1:SetOperation(Auxiliary.PendulumReset)
		Duel.RegisterEffect(ge1,0)
	end
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1163)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC_G)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_PZONE)
	e1:SetCondition(Auxiliary.PendCondition)
	e1:SetOperation(Auxiliary.PendOperation)
	e1:SetValue(SUMMON_TYPE_PENDULUM)
	c:RegisterEffect(e1)
	--register by default
	if reg==nil or reg then
		local e2=Effect.CreateEffect(c)
		e2:SetDescription(1160)
		e2:SetType(EFFECT_TYPE_ACTIVATE)
		e2:SetCode(EVENT_FREE_CHAIN)
		e2:SetRange(LOCATION_HAND)
		c:RegisterEffect(e2)
	end
end
function Auxiliary.PendulumReset(e,tp,eg,ep,ev,re,r,rp)
	Auxiliary.PendulumChecklist=0
end
function Auxiliary.PConditionExtraFilterSpecific(c,e,tp,lscale,rscale,te)
	if not te then return true end
	local f=te:GetValue()
	return not f or f(te,c,e,tp,lscale,rscale)
end
function Auxiliary.PConditionExtraFilter(c,e,tp,lscale,rscale,eset)
	for _,te in ipairs(eset) do
		if Auxiliary.PConditionExtraFilterSpecific(c,e,tp,lscale,rscale,te) then return true end
	end
	return false
end
function Auxiliary.PConditionFilter(c,e,tp,lscale,rscale,eset)
	local lv=0
	if c.pendulum_level then
		lv=c.pendulum_level
	else
		lv=c:GetLevel()
	end
	local bool=Auxiliary.PendulumSummonableBool(c)
	return (c:IsLocation(LOCATION_HAND) or (c:IsFaceup() and c:IsType(TYPE_PENDULUM)))
		and lv>lscale and lv<rscale and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_PENDULUM,tp,bool,bool)
		and not c:IsForbidden()
		and (Auxiliary.PendulumChecklist&(0x1<<tp)==0 or Auxiliary.PConditionExtraFilter(c,e,tp,lscale,rscale,eset))
end
function Auxiliary.PendCondition(e,c,og)
	if c==nil then return true end
	local tp=c:GetControler()
	local eset={Duel.IsPlayerAffectedByEffect(tp,EFFECT_EXTRA_PENDULUM_SUMMON)}
	if Auxiliary.PendulumChecklist&(0x1<<tp)~=0 and #eset==0 then return false end
	local rpz=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
	if rpz==nil or c==rpz then return false end
	local lscale=c:GetLeftScale()
	local rscale=rpz:GetRightScale()
	if lscale>rscale then lscale,rscale=rscale,lscale end
	local loc=0
	if Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then loc=loc+LOCATION_HAND end
	if Duel.GetLocationCountFromEx(tp,tp,nil,TYPE_PENDULUM)>0 then loc=loc+LOCATION_EXTRA end
	if loc==0 then return false end
	local g=nil
	if og then
		g=og:Filter(Card.IsLocation,nil,loc)
	else
		g=Duel.GetFieldGroup(tp,loc,0)
	end
	return g:IsExists(Auxiliary.PConditionFilter,1,nil,e,tp,lscale,rscale,eset)
end
function Auxiliary.PendOperationCheck(ft1,ft2,ft)
	return	function(g)
				local exg=g:Filter(Card.IsLocation,nil,LOCATION_EXTRA)
				local mg=g-exg
				return #g<=ft and #exg<=ft2 and #mg<=ft1
			end
end
function Auxiliary.PendOperation(e,tp,eg,ep,ev,re,r,rp,c,sg,og)
	local rpz=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
	local lscale=c:GetLeftScale()
	local rscale=rpz:GetRightScale()
	if lscale>rscale then lscale,rscale=rscale,lscale end
	local eset={Duel.IsPlayerAffectedByEffect(tp,EFFECT_EXTRA_PENDULUM_SUMMON)}
	local tg=nil
	local loc=0
	local ft1=Duel.GetLocationCount(tp,LOCATION_MZONE)
	local ft2=Duel.GetLocationCountFromEx(tp,tp,nil,TYPE_PENDULUM)
	local ft=Duel.GetUsableMZoneCount(tp)
	local ect=c29724053 and Duel.IsPlayerAffectedByEffect(tp,29724053) and c29724053[tp]
	if ect and ect<ft2 then ft2=ect end
	if Duel.IsPlayerAffectedByEffect(tp,59822133) then
		if ft1>0 then ft1=1 end
		if ft2>0 then ft2=1 end
		ft=1
	end
	if ft1>0 then loc=loc|LOCATION_HAND end
	if ft2>0 then loc=loc|LOCATION_EXTRA end
	if og then
		tg=og:Filter(Card.IsLocation,nil,loc):Filter(Auxiliary.PConditionFilter,nil,e,tp,lscale,rscale,eset)
	else
		tg=Duel.GetMatchingGroup(Auxiliary.PConditionFilter,tp,loc,0,nil,e,tp,lscale,rscale,eset)
	end
	local ce=nil
	local b1=Auxiliary.PendulumChecklist&(0x1<<tp)==0
	local b2=#eset>0
	if b1 and b2 then
		local options={1163}
		for _,te in ipairs(eset) do
			table.insert(options,te:GetDescription())
		end
		local op=Duel.SelectOption(tp,table.unpack(options))
		if op>0 then
			ce=eset[op]
		end
	elseif b2 and not b1 then
		local options={}
		for _,te in ipairs(eset) do
			table.insert(options,te:GetDescription())
		end
		local op=Duel.SelectOption(tp,table.unpack(options))
		ce=eset[op+1]
	end
	if ce then
		tg=tg:Filter(Auxiliary.PConditionExtraFilterSpecific,nil,e,tp,lscale,rscale,ce)
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
	Auxiliary.GCheckAdditional=Auxiliary.PendOperationCheck(ft1,ft2,ft)
	local g=tg:SelectSubGroup(tp,Auxiliary.TRUE,true,1,math.min(#tg,ft))
	Auxiliary.GCheckAdditional=nil
	if not g then return end
	if ce then
		Duel.Hint(HINT_CARD,0,ce:GetOwner():GetOriginalCode())
		ce:UseCountLimit(tp)
	else
		Auxiliary.PendulumChecklist=Auxiliary.PendulumChecklist|(0x1<<tp)
	end
	sg:Merge(g)
	Duel.HintSelection(Group.FromCards(c))
	Duel.HintSelection(Group.FromCards(rpz))
end
--enable revive limit for monsters that are also pendulum sumonable from certain locations (Odd-Eyes Revolution Dragon)
function Auxiliary.EnableReviveLimitPendulumSummonable(c, loc)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	c:EnableReviveLimit()
	local mt=getmetatable(c)
	if loc==nil then loc=0xff end
	mt.psummonable_location=loc
	--complete procedure on pendulum summon success
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetOperation(Auxiliary.PSSCompleteProcedure)
	c:RegisterEffect(e1)
end
function Auxiliary.PendulumSummonableBool(c)
	return c.psummonable_location~=nil and c:GetLocation()&c.psummonable_location>0
end
function Auxiliary.PSSCompleteProcedure(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsSummonType(SUMMON_TYPE_PENDULUM) then
		c:CompleteProcedure()
	end
end

---Link Summon
---@param c Card
---@param f function|nil
---@param min integer
---@param max? integer
---@param gf? function
---@return Effect
function Auxiliary.AddLinkProcedure(c,f,min,max,gf)
	if max==nil then max=c:GetLink() end
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1166)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Auxiliary.LinkCondition(f,min,max,gf))
	e1:SetTarget(Auxiliary.LinkTarget(f,min,max,gf))
	e1:SetOperation(Auxiliary.LinkOperation(f,min,max,gf))
	e1:SetValue(SUMMON_TYPE_LINK)
	c:RegisterEffect(e1)
	return e1
end
function Auxiliary.LConditionFilter(c,f,lc,e)
	return (c:IsFaceup() or not c:IsOnField() or e:IsHasProperty(EFFECT_FLAG_SET_AVAILABLE))
		and c:IsCanBeLinkMaterial(lc) and (not f or f(c))
end
function Auxiliary.LExtraFilter(c,f,lc,tp)
	if c:IsOnField() and c:IsFacedown() then return false end
	if not c:IsCanBeLinkMaterial(lc) or f and not f(c) then return false end
	local le={c:IsHasEffect(EFFECT_EXTRA_LINK_MATERIAL,tp)}
	for _,te in pairs(le) do
		local tf=te:GetValue()
		local related,valid=tf(te,lc,nil,c,tp)
		if related then return true end
	end
	return false
end
function Auxiliary.GetLinkCount(c)
	if c:IsLinkType(TYPE_LINK) and c:GetLink()>1 then
		return 1+0x10000*c:GetLink()
	else return 1 end
end
function Auxiliary.GetLinkMaterials(tp,f,lc,e)
	local mg=Duel.GetMatchingGroup(Auxiliary.LConditionFilter,tp,LOCATION_MZONE,0,nil,f,lc,e)
	local mg2=Duel.GetMatchingGroup(Auxiliary.LExtraFilter,tp,LOCATION_HAND+LOCATION_SZONE,LOCATION_ONFIELD,nil,f,lc,tp)
	if mg2:GetCount()>0 then mg:Merge(mg2) end
	return mg
end
function Auxiliary.LCheckOtherMaterial(c,mg,lc,tp)
	local le={c:IsHasEffect(EFFECT_EXTRA_LINK_MATERIAL,tp)}
	local res1=false
	local res2=true
	for _,te in pairs(le) do
		local f=te:GetValue()
		local related,valid=f(te,lc,mg,c,tp)
		if related then res2=false end
		if related and valid then res1=true end
	end
	return res1 or res2
end
function Auxiliary.LUncompatibilityFilter(c,sg,lc,tp)
	local mg=sg:Filter(Auxiliary.TRUE,c)
	return not Auxiliary.LCheckOtherMaterial(c,mg,lc,tp)
end
function Auxiliary.LCheckGoal(sg,tp,lc,gf,lmat)
	return sg:CheckWithSumEqual(Auxiliary.GetLinkCount,lc:GetLink(),#sg,#sg)
		and Duel.GetLocationCountFromEx(tp,tp,sg,lc)>0 and (not gf or gf(sg,lc,tp))
		and not sg:IsExists(Auxiliary.LUncompatibilityFilter,1,nil,sg,lc,tp)
		and (not lmat or sg:IsContains(lmat))
end
function Auxiliary.LExtraMaterialCount(mg,lc,tp)
	for tc in Auxiliary.Next(mg) do
		local le={tc:IsHasEffect(EFFECT_EXTRA_LINK_MATERIAL,tp)}
		for _,te in pairs(le) do
			local sg=mg:Filter(Auxiliary.TRUE,tc)
			local f=te:GetValue()
			local related,valid=f(te,lc,sg,tc,tp)
			if related and valid then
				te:UseCountLimit(tp)
			end
		end
	end
end
function Auxiliary.LinkCondition(f,minct,maxct,gf)
	return	function(e,c,og,lmat,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
					if minc>maxc then return false end
				end
				local tp=c:GetControler()
				local mg=nil
				if og then
					mg=og:Filter(Auxiliary.LConditionFilter,nil,f,c,e)
				else
					mg=Auxiliary.GetLinkMaterials(tp,f,c,e)
				end
				if lmat~=nil then
					if not Auxiliary.LConditionFilter(lmat,f,c,e) then return false end
					mg:AddCard(lmat)
				end
				local fg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_LMATERIAL)
				if fg:IsExists(Auxiliary.MustMaterialCounterFilter,1,nil,mg) then return false end
				Duel.SetSelectedCard(fg)
				return mg:CheckSubGroup(Auxiliary.LCheckGoal,minc,maxc,tp,c,gf,lmat)
			end
end
function Auxiliary.LinkTarget(f,minct,maxct,gf)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,og,lmat,min,max)
				local minc=minct
				local maxc=maxct
				if min then
					if min>minc then minc=min end
					if max<maxc then maxc=max end
					if minc>maxc then return false end
				end
				local mg=nil
				if og then
					mg=og:Filter(Auxiliary.LConditionFilter,nil,f,c,e)
				else
					mg=Auxiliary.GetLinkMaterials(tp,f,c,e)
				end
				if lmat~=nil then
					if not Auxiliary.LConditionFilter(lmat,f,c,e) then return false end
					mg:AddCard(lmat)
				end
				local fg=Duel.GetMustMaterial(tp,EFFECT_MUST_BE_LMATERIAL)
				Duel.SetSelectedCard(fg)
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_LMATERIAL)
				local cancel=Duel.IsSummonCancelable()
				local sg=mg:SelectSubGroup(tp,Auxiliary.LCheckGoal,cancel,minc,maxc,tp,c,gf,lmat)
				if sg then
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				else return false end
			end
end
function Auxiliary.LinkOperation(f,minct,maxct,gf)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,og,lmat,min,max)
				local g=e:GetLabelObject()
				c:SetMaterial(g)
				Auxiliary.LExtraMaterialCount(g,c,tp)
				Duel.SendtoGrave(g,REASON_MATERIAL+REASON_LINK)
				g:DeleteGroup()
			end
end

--Must use X as material
function Auxiliary.MustMaterialCheck(v,tp,code)
	if code==EFFECT_MUST_BE_SMATERIAL and not Auxiliary.SynchroRequireCheck(tp,v) then return false end
	local g=Duel.GetMustMaterial(tp,code)
	if not v then
		if code==EFFECT_MUST_BE_XMATERIAL and Duel.IsPlayerAffectedByEffect(tp,67120578) then return false end
		return #g==0
	end
	return Duel.CheckMustMaterial(tp,v,code)
end
function Auxiliary.MustMaterialCounterFilter(c,g)
	return not g:IsContains(c)
end

--Synchro Summon must use a monster that meets f as material (リペア・ジェネクス・コントローラー)

--requirements of each player cached during SynMix material checks; non-nil also lifts the material limit fallback
Auxiliary.SynchroRequireState={}

---@param c Card
---@param tp integer
---@param f fun(c:Card):boolean
---@param reset integer
function Auxiliary.RegisterSynchroMaterialRequire(c,tp,f,reset)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_CANNOT_SPECIAL_SUMMON)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetTargetRange(1,0)
	e1:SetTarget(Auxiliary.SynchroRequireSummonLimit)
	e1:SetReset(reset)
	Duel.RegisterEffect(e1,tp)
	--fallback for the synchro procedures checked by the core (AddSynchroProcedure): the tuner must meet f
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_CANNOT_BE_SYNCHRO_MATERIAL)
	e2:SetProperty(EFFECT_FLAG_IGNORE_RANGE+EFFECT_FLAG_IGNORE_IMMUNE)
	e2:SetTarget(Auxiliary.SynchroRequireTunerLimit(f))
	e2:SetValue(Auxiliary.SynchroRequireMaterialLimit)
	e2:SetReset(reset)
	Duel.RegisterEffect(e2,tp)
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_SYNCHRO_MATERIAL_REQUIRE)
	e3:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e3:SetTargetRange(1,0)
	e3:SetValue(f)
	e3:SetReset(reset)
	Duel.RegisterEffect(e3,tp)
end
function Auxiliary.SynchroRequireSummonLimit(e,c,sump,sumtype,sumpos,targetp,se)
	return c:IsLocation(LOCATION_EXTRA) and sumtype&SUMMON_TYPE_SYNCHRO~=SUMMON_TYPE_SYNCHRO
end
--tuners that don't meet f
function Auxiliary.SynchroRequireTunerLimit(f)
	return	function(e,c)
				return c:IsType(TYPE_TUNER) and not f(c)
			end
end
function Auxiliary.SynchroRequireMaterialLimit(e,sc)
	local tp=e:GetHandlerPlayer()
	return sc:GetControler()==tp and Auxiliary.SynchroRequireState[tp]==nil
end
---@param g Group|nil
function Auxiliary.SynchroRequireCheck(tp,g)
	local reqs=Auxiliary.SynchroRequireState[tp] or {Duel.IsPlayerAffectedByEffect(tp,EFFECT_SYNCHRO_MATERIAL_REQUIRE)}
	for _,te in ipairs(reqs) do
		if not g or not g:IsExists(te:GetValue(),1,nil) then return false end
	end
	return true
end

--Summon Condition
--sp_summon condition for fusion monster
function Auxiliary.fuslimit(e,se,sp,st)
	return st&SUMMON_TYPE_FUSION==SUMMON_TYPE_FUSION
end
--sp_summon condition for ritual monster
function Auxiliary.ritlimit(e,se,sp,st)
	return st&SUMMON_TYPE_RITUAL==SUMMON_TYPE_RITUAL
end
--sp_summon condition for synchro monster
function Auxiliary.synlimit(e,se,sp,st)
	return st&SUMMON_TYPE_SYNCHRO==SUMMON_TYPE_SYNCHRO
end
--sp_summon condition for xyz monster
function Auxiliary.xyzlimit(e,se,sp,st)
	return st&SUMMON_TYPE_XYZ==SUMMON_TYPE_XYZ
end
--sp_summon condition for pendulum monster
function Auxiliary.penlimit(e,se,sp,st)
	return st&SUMMON_TYPE_PENDULUM==SUMMON_TYPE_PENDULUM
end
--sp_summon condition for link monster
function Auxiliary.linklimit(e,se,sp,st)
	return st&SUMMON_TYPE_LINK==SUMMON_TYPE_LINK
end
--sp_summon condition for /Assault Mode
function Auxiliary.AssaultModeLimit(e,se,sp,st)
	return st==SUMMON_TYPE_SPECIAL+SUMMON_VALUE_ASSAULT_MODE or se:GetHandler():IsCode(80280737)
end
--sp_summon condition for Masked HERO
function Auxiliary.MaskChangeLimit(e,se,sp,st)
	return st==SUMMON_TYPE_SPECIAL+SUMMON_VALUE_MASK_CHANGE or se:GetHandler():IsCode(21143940)
end
--sp_summon condition for Evil HERO
function Auxiliary.DarkFusionLimit(e,se,sp,st)
	return se:GetHandler():IsCode(94820406)
		or st==SUMMON_VALUE_DARK_FUSION
		or (Duel.IsPlayerAffectedByEffect(sp,72043279) and st&SUMMON_TYPE_FUSION==SUMMON_TYPE_FUSION)
end
--sp_summon condition for Fossil
function Auxiliary.FossilFusionLimit(e,se,sp,st)
	return st==SUMMON_VALUE_FOSSIL_FUSION or se:GetHandler():IsCode(59419719)
		or not e:GetHandler():IsLocation(LOCATION_EXTRA)
end

-- BEGIN EDOPRO BUNDLE (generated by tools/edopro_compat/build_bundle.py)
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

EDO_LIBS["archetype_setcode_constants.lua"]=function() local _ENV=EDO_ENV
--[[
	Archetype setcode constants list (akin to common card names).
	Includes every archetype that's being used in OCG/TCG card scripts.
	
	To be formatted, probably alphabetically while keeping sub-archetypes with the original.

	Available/unused values:
	- 0x68
	- 0x6c
	- 0x8c
	- 0xb6
	- 0xb8
--]]

SET_ALLY_OF_JUSTICE               = 0x1
SET_GENEX                         = 0x2
SET_R_GENEX                       = 0x1002
SET_GENEX_ALLY                    = 0x2002
SET_HORUS                         = 0x3
SET_HORUS_THE_BLACK_FLAME_DRAGON  = 0x1003
SET_AMAZONESS                     = 0x4
SET_ARCANA_FORCE                  = 0x5
SET_DARK_WORLD                    = 0x6
SET_ANCIENT_GEAR                  = 0x7
SET_HERO                          = 0x8
SET_ELEMENTAL_HERO                = 0x3008
SET_VISION_HERO                   = 0x5008
SET_EVIL_HERO                     = 0x6008
SET_MASKED_HERO                   = 0xa008
SET_DESTINY_HERO                  = 0xc008
SET_NEOS                          = 0x9
SET_LSWARM                        = 0xa
SET_STEELSWARM                    = 0x100a
SET_INFERNITY                     = 0xb
SET_ALIEN                         = 0xc
SET_SABER                         = 0xd
SET_X_SABER                       = 0x100d
SET_XX_SABER                      = 0x300d
SET_ELEMENTSABER                  = 0x400d
SET_WATT                          = 0xe
SET_OJAMA                         = 0xf
SET_GUSTO                         = 0x10
SET_KARAKURI                      = 0x11
SET_FROG                          = 0x12
SET_MEKLORD                       = 0x13
SET_MEKLORD_EMPEROR               = 0x3013
SET_MEKLORD_ARMY                  = 0x6013
SET_MEKLORD_ASTRO                 = 0x9013
SET_ALLURE_QUEEN                  = 0x14
SET_BES                           = 0x15
SET_ROID                          = 0x16
SET_VEHICROID                     = 0x1016
SET_SPEEDROID                     = 0x2016
SET_SYNCHRO                       = 0x17
SET_SYNCHRON                      = 0x1017
SET_SYNCHRO_DRAGON                = 0x2017
SET_CLOUDIAN                      = 0x18
SET_GLADIATOR                     = 0x19
SET_GLADIATOR_BEAST               = 0x1019
SET_DARK_SCORPION                 = 0x1a
SET_PHANTOM_BEAST                 = 0x1b
SET_MECHA_PHANTOM_BEAST           = 0x101b
SET_SPIRIT_MESSAGE                = 0x1c
SET_KOAKI_MEIRU                   = 0x1d
SET_CHRYSALIS                     = 0x1e
SET_NEO_SPACIAN                   = 0x1f
SET_SHIEN                         = 0x20
SET_EARTHBOUND                    = 0x21
SET_EARTHBOUND_IMMORTAL           = 0x1021
SET_JURRAC                        = 0x22
SET_MALEFIC                       = 0x23
SET_SCRAP                         = 0x24
SET_IRON_CHAIN                    = 0x25
SET_MORPHTRONIC                   = 0x26
SET_TG                            = 0x27
SET_BATTERYMAN                    = 0x28
SET_DRAGUNITY                     = 0x29
SET_NATURIA                       = 0x2a
SET_NINJA                         = 0x2b
SET_FLAMVELL                      = 0x2c
SET_NITRO                         = 0x2d
SET_GRAVEKEEPERS                  = 0x2e
SET_ICE_BARRIER                   = 0x2f
SET_VYLON                         = 0x30
SET_FORTUNE_LADY                  = 0x31
SET_VOLCANIC                      = 0x32
SET_BLACKWING                     = 0x33
SET_ASSAULT_BLACKWING             = 0x1033
SET_CRYSTAL                       = 0x34
SET_CRYSTAL_BEAST                 = 0x1034
SET_ULTIMATE_CRYSTAL              = 0x2034
SET_ADVANCED_CRYSTAL_BEAST        = 0x5034
SET_FABLED                        = 0x35
SET_MACHINA                       = 0x36
SET_MIST_VALLEY                   = 0x37
SET_LIGHTSWORN                    = 0x38
SET_LAVAL                         = 0x39
SET_GISHKI                        = 0x3a
SET_RED_EYES                      = 0x3b
SET_REPTILIANNE                   = 0x3c
SET_SIX_SAMURAI                   = 0x3d
SET_SECRET_SIX_SAMURAI            = 0x103d
SET_WORM                          = 0x3e
SET_MAJESTIC                      = 0x3f
SET_FORBIDDEN_ONE                 = 0x40
SET_LV                            = 0x41
SET_NORDIC                        = 0x42
SET_NORDIC_ASCENDANT              = 0x3042
SET_NORDIC_BEAST                  = 0x6042
SET_NORDIC_ALFAR                  = 0xa042
SET_NORDIC_RELIC                  = 0x5042
SET_JUNK                          = 0x43
SET_THE_AGENT                     = 0x44
SET_ARCHFIEND                     = 0x45
SET_RED_DRAGON_ARCHFIEND          = 0x1045
SET_POLYMERIZATION                = 0x46
SET_FUSION                        = 0x46
SET_FUSION_DRAGON                 = 0x1046
SET_GEM                           = 0x47
SET_GEM_KNIGHT                    = 0x1047
SET_NUMBER                        = 0x48
SET_NUMBER_C                      = 0x1048
SET_NUMBER_C39                    = 0x5048
SET_NUMBER_99                     = 0x8048
SET_SKYBLASTER                    = 0x49
SET_TIMELORD                      = 0x4a
SET_AESIR                         = 0x4b
SET_TRAP_HOLE                     = 0x4c
SET_BEASTS_BATTLE                 = 0x4d
SET_EVOLTILE                      = 0x304e
SET_EVOLSAUR                      = 0x604e
SET_EVOLZAR                       = 0x504e
SET_DARK_LUCIUS                   = 0x4f
SET_ASSAULT_MODE                  = 0x104f
SET_VENOM                         = 0x50
SET_STARVING_VENOM                = 0x1050
SET_GADGET                        = 0x51
SET_GUARDIAN                      = 0x52
SET_GATE_GUARDIAN                 = 0x1052
SET_SKULL_GUARDIAN                = 0x2052
SET_CONSTELLAR                    = 0x53
SET_GAGAGA                        = 0x54
SET_PHOTON                        = 0x55
SET_INZEKTOR                      = 0x56
SET_RESONATOR                     = 0x57
SET_WIND_UP                       = 0x58
SET_GOGOGO                        = 0x59
SET_PENGUIN                       = 0x5a
SET_INMATO                        = 0x5b
SET_SPHINX                        = 0x5c
SET_ULTIMATE_INSECT               = 0x5d
SET_DARK_MIMIC                    = 0x5e
SET_MYSTIC_SWORDSMAN              = 0x5f
SET_BAMBOO_SWORD                  = 0x60
SET_NINJITSU_ART                  = 0x61
SET_TOON                          = 0x62
SET_REACTOR                       = 0x63
SET_HARPIE                        = 0x64
SET_HARPIE_LADY                   = 0x1064
SET_INFESTATION                   = 0x65
SET_MAGNET                        = 0x1066
SET_WARRIOR                       = 0x2066
SET_MAGNET_WARRIOR                = 0x3066
SET_SYMPHONIC_WARRIOR             = 0x6066
SET_MAGNET_WARRIOR_SIGMA          = 0xb066
SET_HIERATIC                      = 0x69
SET_BUTTERSPY                     = 0x6a
SET_BOUNZER                       = 0x6b
SET_DJINN                         = 0x6d
SET_PROPHECY                      = 0x6e
SET_SPELLBOOK                     = 0x106e
SET_HEROIC                        = 0x6f
SET_HEROIC_CHALLENGER             = 0x106f
SET_HEROIC_CHAMPION               = 0x206f
SET_CHRONOMALY                    = 0x70
SET_MADOLCHE                      = 0x71
SET_GEARGIA                       = 0x72
SET_GEARGIANO                     = 0x1072
SET_XYZ                           = 0x73
SET_CXYZ                          = 0x1073
SET_XYZ_DRAGON                    = 0x2073
SET_ARMORED_XYZ                   = 0x4073
SET_MERMAIL                       = 0x74
SET_ABYSS                         = 0x75
SET_HERALDIC_BEAST                = 0x76
SET_ATLANTEAN                     = 0x77
SET_NIMBLE                        = 0x78
SET_FIRE_FIST                     = 0x79
SET_NOBLE_KNIGHT                  = 0x107a
SET_INFERNOBLE_KNIGHT             = 0x507a
SET_NOBLE_ARMS                    = 0x207a
SET_INFERNOBLE_ARMS               = 0x607a
SET_GALAXY                        = 0x7b
SET_GALAXY_EYES                   = 0x107b
SET_GALAXY_EYES_TACHYON_DRAGON    = 0x307b
SET_FIRE_FORMATION                = 0x7c
SET_HAZY                          = 0x7d
SET_HAZY_FLAME                    = 0x107d
SET_ZEXAL                         = 0x7e
SET_ZW                            = 0x107e
SET_ZS                            = 0x207e
SET_UTOPIC                        = 0x7f
SET_UTOPIA                        = 0x107f
SET_UTOPIC_FUTURE                 = 0x207f
SET_DUSTON                        = 0x80
SET_FIRE_KING                     = 0x81
SET_FIRE_KING_AVATAR              = 0x1081
SET_DODODO                        = 0x82
SET_PUPPET                        = 0x83
SET_GIMMICK_PUPPET                = 0x1083
SET_BATTLIN_BOXER                 = 0x84
SET_SUPER_DEFENSE_ROBOT           = 0x85
SET_STAR_SERAPH                   = 0x86
SET_UMBRAL_HORROR                 = 0x87
SET_BUJIN                         = 0x88
SET_HOLE                          = 0x89
SET_TRAPTRIX                      = 0x8a
SET_MALICEVOROUS                  = 0x8b
SET_GHOSTRICK                     = 0x8d
SET_VAMPIRE                       = 0x8e
SET_ZUBABA                        = 0x8f
SET_SYLVAN                        = 0x90
SET_NECROVALLEY                   = 0x91
SET_HERALDRY                      = 0x92
SET_CYBER                         = 0x93
SET_CYBER_DRAGON                  = 0x1093
SET_CYBER_ANGEL                   = 0x2093
SET_CYBERDARK                     = 0x4093
SET_CYBERNETIC                    = 0x94
SET_RANK_UP_MAGIC                 = 0x95
SET_FISHBORG                      = 0x96
SET_ARTIFACT                      = 0x97
SET_MAGICIAN                      = 0x98
SET_ODD_EYES                      = 0x99
SET_SUPERHEAVY_SAMURAI            = 0x9a
SET_SUPERHEAVY_SAMURAI_SOUL       = 0x109a
SET_MELODIOUS                     = 0x9b
SET_MELODIOUS_MAESTRA             = 0x109b
SET_TELLARKNIGHT                  = 0x9c
SET_STELLARKNIGHT                 = 0x109c
SET_SHADDOLL                      = 0x9d
SET_YANG_ZING                     = 0x9e
SET_PERFORMAPAL                   = 0x9f
SET_LEGENDARY_KNIGHT              = 0xa0
SET_LEGENDARY_DRAGON              = 0xa1
SET_DARK_MAGICIAN                 = 0x10a2
SET_MAGICIAN_GIRL                 = 0x20a2
SET_DARK_MAGICIAN_GIRL            = 0x30a2
SET_STARDUST                      = 0xa3
SET_KURIBOH                       = 0xa4
SET_WINGED_KURIBOH                = 0x10a4
SET_CHANGE                        = 0xa5
SET_SPROUT                        = 0xa6
SET_ARTORIGUS                     = 0xa7
SET_LAUNDSALLYN                   = 0xa8
SET_FLUFFAL                       = 0xa9
SET_QLI                           = 0xaa
SET_APOQLIPHORT                   = 0x10aa
SET_DESKBOT                       = 0xab
SET_GOBLIN                        = 0xac
SET_GOBLIN_RIDER                  = 0x10ac
SET_FRIGHTFUR                     = 0xad
SET_DARK_CONTRACT                 = 0xae
SET_DD                            = 0xaf
SET_DDD                           = 0x10af
SET_GOTTOMS                       = 0xb0
SET_BURNING_ABYSS                 = 0xb1
SET_UA                            = 0xb2
SET_YOSENJU                       = 0xb3
SET_NEKROZ                        = 0xb4
SET_RITUAL_BEAST                  = 0xb5
SET_RITUAL_BEAST_TAMER            = 0x10b5
SET_SPIRITUAL_BEAST               = 0x20b5
SET_SPIRITUAL_BEAST_TAMER         = 0x30b5
SET_RITUAL_BEAST_ULTI             = 0x40b5
SET_OUTER_ENTITY                  = 0x10b7
SET_ELDER_ENTITY                  = 0x20b7
SET_OLD_ENTITY                    = 0x40b7
SET_BLAZE_ACCELERATOR             = 0xb9
SET_RAIDRAPTOR                    = 0xba
SET_INFERNOID                     = 0xbb
SET_JINZO                         = 0xbc
SET_GAIA_THE_FIERCE_KNIGHT        = 0xbd
SET_MONARCH                       = 0xbe
SET_CHARMER                       = 0xbf
SET_POSSESSED                     = 0xc0
SET_FAMILIAR_POSSESSED            = 0x10c0
SET_PSY_FRAME                     = 0xc1
SET_PSY_FRAMEGEAR                 = 0x10c1
SET_POWER_TOOL                    = 0xc2
SET_EDGE_IMP                      = 0xc3
SET_ZEFRA                         = 0xc4
SET_VOID                          = 0xc5
SET_VOID_OGRE_DRAGON              = 0x10c5
SET_PERFORMAGE                    = 0xc6
SET_DRACOSLAYER                   = 0xc7
SET_IGKNIGHT                      = 0xc8
SET_AROMA                         = 0xc9
SET_EMPOWERED_WARRIOR             = 0xca
SET_AETHER                        = 0xcb
SET_PREDICTION_PRINCESS           = 0xcc
SET_AQUAACTRESS                   = 0x10cd
SET_AQUARIUM                      = 0x20cd
SET_CHAOS                         = 0xcf
SET_BLACK_LUSTER_SOLDIER          = 0x10cf
SET_MAJESPECTER                   = 0xd0
SET_GRAYDLE                       = 0xd1
SET_KOZMO                         = 0xd2
SET_KAIJU                         = 0xd3
SET_PALEOZOIC                     = 0xd4
SET_DANTE                         = 0xd5
SET_DESTRUCTION_SWORD             = 0xd6
SET_BUSTER_BLADER                 = 0xd7
SET_DINOMIST                      = 0xd8
SET_SHIRANUI                      = 0xd9
SET_SHIRANUI_SPECTRALSWORD        = 0x10d9
SET_DRACOVERLORD                  = 0xda
SET_PHANTOM_KNIGHTS               = 0xdb
SET_THE_PHANTOM_KNIGHTS           = 0x10db
SET_SUPER_QUANT                   = 0xdc
SET_SUPER_QUANTUM                 = 0x10dc
SET_SUPER_QUANTAL_MECH_BEAST      = 0x20dc
SET_BLUE_EYES                     = 0xdd
SET_EXODIA                        = 0xde
SET_LUNALIGHT                     = 0xdf
SET_AMORPHAGE                     = 0xe0
SET_METALFOES                     = 0xe1
SET_TRIAMID                       = 0xe2
SET_CUBIC                         = 0xe3
SET_CELTIC_GUARD                  = 0xe4
SET_CIPHER                        = 0xe5
SET_CIPHER_DRAGON                 = 0x10e5
SET_FLOWER_CARDIAN                = 0xe6
SET_SILENT_SWORDSMAN              = 0xe7
SET_SILENT_MAGICIAN               = 0xe8
SET_MAGNA_WARRIOR                 = 0xe9
SET_CRYSTRON                      = 0xea
SET_CHEMICRITTER                  = 0xeb
SET_ABYSS_ACTOR                   = 0x10ec
SET_ABYSS_SCRIPT                  = 0x20ec
SET_SUBTERROR                     = 0xed
SET_SUBTERROR_BEHEMOTH            = 0x10ed
SET_SPYRAL                        = 0xee
SET_SPYRAL_GEAR                   = 0x10ee
SET_SPYRAL_MISSION                = 0x20ee
SET_DARKLORD                      = 0xef
SET_WINDWITCH                     = 0xf0
SET_ZOODIAC                       = 0xf1
SET_PENDULUM                      = 0xf2
SET_PENDULUM_DRAGON               = 0x10f2
SET_PENDULUMGRAPH                 = 0x20f2
SET_PREDAP                        = 0xf3
SET_PREDAPLANT                    = 0x10f3
SET_INVOKED                       = 0xf4
SET_GANDORA                       = 0xf5
SET_SKYSCRAPER                    = 0xf6
SET_LYRILUSC                      = 0xf7
SET_SUPREME_KING_GATE             = 0x10f8
SET_SUPREME_KING_DRAGON           = 0x20f8
SET_TRUE_DRACO_KING               = 0xf9
SET_PHANTASM_SPIRAL               = 0xfa
SET_TRICKSTAR                     = 0xfb
SET_GOUKI                         = 0xfc
SET_WORLD_CHALICE                 = 0xfd
SET_WORLD_LEGACY                  = 0xfe
SET_CLEAR_WING                    = 0xff
SET_BONDING                       = 0x100
SET_CODE_TALKER                   = 0x101
SET_ROKKET                        = 0x102
SET_ALTERGEIST                    = 0x103
SET_KRAWLER                       = 0x104
SET_METAPHYS                      = 0x105
SET_VENDREAD                      = 0x106
SET_FA                            = 0x107
SET_MAGICAL_MUSKET                = 0x108
SET_THE_WEATHER                   = 0x109
SET_PARSHATH                      = 0x10a
SET_TINDANGLE                     = 0x10b
SET_MEKK_KNIGHT                   = 0x10c
SET_MYTHICAL_BEAST                = 0x10d
SET_EVOLUTION_PILL                = 0x10e
SET_BORREL                        = 0x10f
SET_RELINQUISHED                  = 0x110
SET_EYES_RESTRICT                 = 0x1110
SET_ARMED_DRAGON                  = 0x111
SET_ARMED_DRAGON_THUNDER          = 0x1111
SET_KNIGHTMARE                    = 0x112
SET_ELEMENTAL_LORD                = 0x113
SET_FUR_HIRE                      = 0x114
SET_SKY_STRIKER                   = 0x115
SET_SKY_STRIKER_ACE               = 0x1115
SET_CRUSADIA                      = 0x116
SET_IMPCANTATION                  = 0x117
SET_CYNET                         = 0x118
SET_SALAMANGREAT                  = 0x119
SET_DINOWRESTLER                  = 0x11a
SET_ORCUST                        = 0x11b
SET_THUNDER_DRAGON                = 0x11c
SET_FORBIDDEN                     = 0x11d
SET_DANGER                        = 0x11e
SET_NEPHTHYS                      = 0x11f
SET_PRANK_KIDS                    = 0x120
SET_MAYAKASHI                     = 0x121
SET_VALKYRIE                      = 0x122
SET_ROSE                          = 0x123
SET_ROSE_DRAGON                   = 0x1123
SET_MACHINE_ANGEL                 = 0x124
SET_SMILE                         = 0x125
SET_TIME_THIEF                    = 0x126
SET_INFINITRACK                   = 0x127
SET_WITCHCRAFTER                  = 0x128
SET_EVIL_EYE                      = 0x129
SET_ENDYMION                      = 0x12a
SET_MARINCESS                     = 0x12b
SET_TENYI                         = 0x12c
SET_SIMORGH                       = 0x12d
SET_FORTUNE_FAIRY                 = 0x12e
SET_BATTLEWASP                    = 0x12f
SET_UNCHAINED                     = 0x130
SET_UNCHAINED_SOUL                = 0x1130
SET_DREAM_MIRROR                  = 0x131
SET_MATHMECH                      = 0x132
SET_DRAGONMAID                    = 0x133
SET_GENERAIDER                    = 0x134
SET_IGNISTER                      = 0x135
SET_AI                            = 0x136
SET_ANCIENT_WARRIORS              = 0x137
SET_MEGALITH                      = 0x138
SET_ONOMAT                        = 0x139
SET_PALLADIUM                     = 0x13a
SET_REBELLION                     = 0x13b
SET_CODEBREAKER                   = 0x13c
SET_NEMESES                       = 0x13d
SET_BARBAROS                      = 0x13e
SET_PLUNDER_PATROLL               = 0x13f
SET_ADAMANCIPATOR                 = 0x140
SET_RIKKA                         = 0x141
SET_ELDLICH                       = 0x142
SET_ELDLIXIR                      = 0x143
SET_GOLDEN_LAND                   = 0x144
SET_PHANTASM                      = 0x145
SET_SACRED_BEAST                  = 0x1145
SET_DOGMATIKA                     = 0x146
SET_MELFFY                        = 0x147
SET_POTAN                         = 0x148
SET_ROLAND                        = 0x149
SET_APPLIANCER                    = 0x14a
SET_NUMERON                       = 0x14b
SET_NUMERON_GATE                  = 0x114b
SET_FOSSIL                        = 0x14c
SET_SPIRITUAL_EARTH_ART           = 0x314d
SET_SPIRITUAL_FIRE_ART            = 0x514d
SET_SPIRITUAL_WATER_ART           = 0x614d
SET_SPIRITUAL_WIND_ART            = 0xa14d
SET_DUAL_AVATAR                   = 0x14e
SET_TRI_BRIGADE                   = 0x14f
SET_VIRTUAL_WORLD                 = 0x150
SET_VIRTUAL_WORLD_GATE            = 0x1150
SET_DRYTRON                       = 0x151
SET_MAGISTUS                      = 0x152
SET_KI_SIKIL                      = 0x153
SET_LIL_LA                        = 0x154
SET_EVIL_TWIN                     = 0x155
SET_LIVE_TWIN                     = 0x156
SET_SUNAVALON                     = 0x1157
SET_SUNVINE                       = 0x2157
SET_SUNSEED                       = 0x4157
SET_SPRINGANS                     = 0x158
SET_MYUTANT                       = 0x159
SET_S_FORCE                       = 0x15a
SET_STARRY_KNIGHT                 = 0x15b
SET_DOLL_MONSTER                  = 0x15c
SET_RANK_DOWN_MAGIC               = 0x15d
SET_AMAZEMENT                     = 0x15e
SET_ATTRACTION                    = 0x15f
SET_BRANDED                       = 0x160
SET_WAR_ROCK                      = 0x161
SET_MATERIACTOR                   = 0x162
SET_OGDOADIC                      = 0x163
SET_SOLFACHORD                    = 0x164
SET_GRANSOLFACHORD                = 0x1164
SET_URSARCTIC                     = 0x165
SET_DESPIA                        = 0x166
SET_MAGIKEY                       = 0x167
SET_GUNKAN                        = 0x168
SET_MYSTICAL_BEAST_OF_THE_FOREST  = 0x1169
SET_MYSTICAL_SPIRIT_OF_THE_FOREST = 0x2169
SET_STEALTH_KRAGEN                = 0x16a
SET_NUMEROUNIOUS                  = 0x16b
SET_NUMBER_SPELL_TRAP             = 0x16c
SET_SWORDSOUL                     = 0x16d
SET_ICEJADE                       = 0x16e
SET_FLOOWANDEREEZE                = 0x16f
SET_TOPOLOGIC                     = 0x170
SET_HYPERION                      = 0x171
SET_BEETROOPER                    = 0x172
SET_PUNK                          = 0x173
SET_EXOSISTER                     = 0x174
SET_DINOMORPHIA                   = 0x175
SET_LADY_OF_LAMENT                = 0x176
SET_SEVENTH                       = 0x177
SET_BARIANS                       = 0x1178
SET_BATTLEGUARD                   = 0x2178
SET_KAIRYU_SHIN                   = 0x179
SET_SEA_STEALTH                   = 0x17a
SET_THERION                       = 0x17b
SET_SCARECLAW                     = 0x17c
SET_LIBROMANCER                   = 0x17d
SET_VAYLANTZ                      = 0x17e
SET_LABRYNTH                      = 0x17f
SET_WELCOME_LABRYNTH              = 0x117f
SET_RUNICK                        = 0x180
SET_SPRIGHT                       = 0x181
SET_TEARLAMENTS                   = 0x182
SET_VERNUSYLPH                    = 0x183
SET_MOKEY_MOKEY                   = 0x184
SET_WINGMAN                       = 0x185
SET_DOODLE_BEAST                  = 0x1186
SET_DOODLEBOOK                    = 0x2186
SET_G_GOLEM                       = 0x187
SET_RAINBOW_BRIDGE                = 0x188
SET_BYSTIAL                       = 0x189
SET_GHOTI                         = 0x18b
SET_KASHTIRA                      = 0x18a
SET_GOLD_PRIDE                    = 0x193
SET_KOALA                         = 0x67
SET_RESCUE_ACE                    = 0x18c
SET_PURRELY                       = 0x18d
SET_MIKANKO                       = 0x18e
SET_AQUAMIRROR                    = 0x18f
SET_FIREWALL                      = 0x190
SET_MANNADIUM                     = 0x191
SET_NEMLERIA                      = 0x192
SET_LABYRINTH_WALL                = 0x194
SET_FAVORITE                      = 0x195
SET_VANQUISH_SOUL                 = 0x196
SET_NOUVELLES                     = 0x197
SET_RECIPE                        = 0x198
SET_VISAS                         = 0x199
SET_MEMENTO                       = 0x19a
SET_CENTUR_ION                    = 0x19b
SET_VAALMONICA                    = 0x19c
SET_YUBEL                         = 0x19d
SET_VOICELESS_VOICE               = 0x19e
SET_TOY                           = 0x1a0
SET_TENPAI_DRAGON                 = 0x1a1
SET_SANGEN                        = 0x1a2
SET_RAGNARAIKA                    = 0x1a3
SET_MILLENNIUM                    = 0x1a6
SET_EXODD                         = 0x1a7
SET_FIENDSMITH                    = 0x1a8
SET_WHITE_FOREST                  = 0x1aa
SET_MULCHARMY                     = 0x1ac
SET_EMBLEMA                       = 0x1ad
SET_COUNTER                       = 0x200
SET_BATTLIN_BOXING                = 0x201
SET_VEDA                          = 0x202
SET_DIABELL                       = 0x203
SET_DIABELLSTAR                   = 0x1203
SET_SINFUL_SPOILS                 = 0x204
SET_SNAKE_EYE                     = 0x205
SET_PATISSCIEL                    = 0x206
SET_HEART                         = 0x207
SET_TISTINA                       = 0x208
SET_WHITE_AURA                    = 0x119f
SET_SALAMANDRA                    = 0x1a4
SET_ASHENED                       = 0x1a5
SET_BLUE_TEARS                    = 0x1a9
SET_TACHYON                       = 0x1ab
SET_SHARK                         = 0x1ae
SET_SHARK_DRAKE                   = 0x11ae
SET_WEDJU                         = 0x1af
SET_PRIMITE                       = 0x1b0
SET_SIX_STRIKE                    = 0x1b1
SET_METALMORPH                    = 0x1b2
SET_MORGANITE                     = 0x1b3
SET_AZAMINA                       = 0x1b4
SET_MIMIGHOUL                     = 0x1b5
SET_RYZEAL                        = 0x1b6
SET_SCHOOLWORK                    = 0x1b7
SET_RYU_GE                        = 0x1b8
SET_MALISS                        = 0x1b9
SET_ARGOSTARS                     = 0x1ba
SET_AQUA_JET                      = 0x1bb
SET_DRAGON_RULER                  = 0x1bc
SET_MITSURUGI                     = 0x1bd
SET_DOMINUS                       = 0x1bf
SET_DOMINUS_PURGE                 = 0x11bf
SET_APOPHIS                       = 0x1c2
SET_SERKET                        = 0x1c3
SET_REGENESIS                     = 0x1be
SET_TELEPORT                      = 0x1c5
SET_POWER_PATRON                  = 0x1c6
SET_ARTMAGE                       = 0x1c7
SET_RB                            = 0x1ca
SET_DRACOTAIL                     = 0x1c0
SET_YUMMY                         = 0x1c1
SET_K9                            = 0x1c4
SET_DOOM_KING                     = 0x1c8
SET_RADIANT_TYPHOON               = 0x1c9
SET_DOOMZ                         = 0x1cb
SET_HECAHANDS                     = 0x1cc
SET_ENNEACRAFT                    = 0x1cd
SET_KEWL_TUNE                     = 0x1ce
SET_ECCLESIA                      = 0x1cf
SET_END_OF_THE_WORLD              = 0x1d1
SET_FAIRY_TAIL                    = 0x1d2
SET_ELFNOTE                       = 0x1d0
SET_GMX                           = 0x1d4
SET_CLOWN_CREW                    = 0x1d3
SET_BLITZCLIQUE                   = 0x1d6
SET_THEOREALIZE                   = 0x1d7
SET_ALEISTER                      = 0x1d8
SET_ANGELECHY                     = 0x1dc
SET_ZENET                         = 0x1e1
SET_TRIREALM_RIFT                 = 0x1e3
SET_RAISE_MOON                    = 0x1e4
--Released but the official English name is unconfirmed
SET_DARK_TUNER                    = 0x1d5
SET_WHITE_KNIGHT_NIGHT            = 0x1d9
SET_DAEDALUS                      = 0x1da
SET_ASHTRA                        = 0x1db
SET_ARS_MAGNA                     = 0x1dd
SET_DIACTORUS                     = 0x1de
SET_MEDIUS                        = 0x1df
SET_MASQUERADE                    = 0x1e0
SET_DOMINATORS                    = 0x1e2
--Pre-release archetypes
SET_DRAGON_CARD                   = 0x1e5
SET_SUN_GOD                       = 0x1e6
SET_THE_WINGED_DRAGON_OF_RA       = 0x1e7
SET_REINDSURM                     = 0x1e8
SET_WHITE_CROW                    = 0x1e9
SET_BUNNILLIN                     = 0x1ea

end

EDO_LIBS["card_counter_constants.lua"]=function() local _ENV=EDO_ENV
--Cards with double names
CARD_MARINE_DOLPHIN         = 78734254
CARD_TWINKLE_MOSS           = 13857930

--Commonly used OCG/TCG cards
CARD_ADVANCED_DARK                   = 12644061
CARD_ALBAZ                           = 68468459
CARD_ANCIENT_FAIRY_DRAGON            = 25862681
CARD_ANCIENT_GEAR_GOLEM              = 83104731
CARD_ARGYRO_SYSTEM                   = 21887075
CARD_ASSAULT_MODE                    = 80280737
CARD_ATLANTIS_CITY_OF_THE_SEA_DRAGON = 38391684
CARD_BLACK_ROSE_DRAGON               = 73580471
CARD_BLACK_WINGED_DRAGON             = 9012916
CARD_BLUEEYES_SPIRIT                 = 59822133
CARD_BLUEEYES_W_DRAGON               = 89631139
CARD_BOX_OF_FRIENDS                  = 81587028
CARD_BUSTER_BLADER                   = 78193831
CARD_CALL_OF_THE_HAUNTED             = 97077563
CARD_CARD_ADVANCE                    = 52112003
CARD_CHIMERA_FUSION                  = 63136489
CARD_CHIMERA_MYTHICAL_BEAST          = 4796100
CARD_CLEAR_WORLD                     = 33900648
CARD_CLOCK_LIZARD                    = 51476410
CARD_CRIMSON_DRAGON                  = 63436931
CARD_CRYSTAL_GOD_TISTINA             = 86999951
CARD_CRYSTAL_TREE                    = 47408488
CARD_CYBER_DRAGON                    = 70095154
CARD_DARK_FUSION                     = 94820406
CARD_DARK_MAGICIAN                   = 46986414
CARD_DARK_MAGICIAN_GIRL              = 38033121
CARD_DARK_SANCTUARY                  = 16625614
CARD_DARK_TIME_WIZARD                = 40235813
CARD_DESTINY_BOARD                   = 94212438
CARD_DREAM_MIRROR_JOY                = 74665651
CARD_DREAM_MIRROR_TERROR             = 1050355
CARD_DREAMING_NEMLERIA               = 70155677
CARD_EHERO_BLAZEMAN                  = 63060238
CARD_ENDLESS_DARKNESS                = 101404049
CARD_EVIL_EYE_SELENE                 = 44133040
CARD_EXCHANGE_SPIRIT                 = 17484499
CARD_PRINCE_OF_FAIRIES               = 10000120
CARD_FAIRY_TALE_PROLOGUE             = 43236494
CARD_FLAME_SWORDSMAN                 = 45231177
CARD_FOSSIL_FUSION                   = 59419719
CARD_GAIA_CHAMPION                   = 66889139
CARD_GALAXYEYES_P_DRAGON             = 93717133
CARD_GOLDEN_LORD                     = 95440946
CARD_GRANDPA_DEMETTO                 = 44190146
CARD_HARMONIC_OSCILLATION            = 31531170
CARD_HARPIE_LADY                     = 76812113
CARD_HARPIE_LADY_SISTERS             = 12206212
CARD_HIDEOUT_IN_THE_SKY_COULOMB      = 37654623
CARD_INFERNOBLE_CHARLES              = 77656797
CARD_INVOCATION                      = 74063034
CARD_JACK_KNIGHT                     = 90876561
CARD_JINZO                           = 77585513
CARD_JUNK_SYNCHRON                   = 63977008
CARD_JUNK_WARRIOR                    = 60800381
CARD_KAZEJIN                         = 62340868
CARD_KING_KNIGHT                     = 64788463
CARD_KING_SARCOPHAGUS                = 16528181
CARD_KURIBOH                         = 40640057
CARD_LABRYNTH_LABYRINTH              = 33407125
CARD_LIGHT_AND_DARKNESS_RITUAL       = 33599853
CARD_LIGHT_BARRIER                   = 73206827
CARD_MACRO_COSMOS                    = 30241314
CARD_MAGICAL_MIDBREAKER              = 71650854
CARD_MAX_METALMORPH                  = 89812483
CARD_MEDIUS_THE_PURE                 = 97556336
CARD_MEMENTOAL_TECUHTLICA            = 23288411
CARD_MILLENNIUM_CROSS                = 37613663
CARD_MONSTER_REBORN                  = 83764718
CARD_MYSTICAL_SPACE_TYPHOON          = 5318639
CARD_MYUTANT_ARSENAL                 = 7574904
CARD_MYUTANT_BEAST                   = 34695290
CARD_MYUTANT_MIST                    = 61089209
CARD_NECROVALLEY                     = 47355498
CARD_NEOS                            = 89943723
CARD_NUMERON_NETWORK                 = 41418852
CARD_OBELISK                         = 10000000
CARD_OBSIDIM_ASHENED_CITY            = 3055018
CARD_ORCUSTRATED_BABEL               = 90351981
CARD_POLYMERIZATION                  = 24094653
CARD_PRANKKIDS_MEOWMU                = 25725326
CARD_PRINCESS_COLOGNE                = 75574498
CARD_PSYFRAME_DRIVER                 = 49036338
CARD_PSYFRAME_LAMBDA                 = 8802510
CARD_QUEEN_KNIGHT                    = 25652259
CARD_R_ACE_HYDRANT                   = 37617348
CARD_RA                              = 10000010
CARD_RED_DRAGON_ARCHFIEND            = 70902743
CARD_REDEYES_B_DRAGON                = 74677422
CARD_REGULUS_THE_PRINCE_OF_ENDYMION  = 96228804
CARD_REVEALER_ICEBARRIER             = 18319762
CARD_REVERSAL_OF_FATE                = 36690018
CARD_RIKKA_KONKON                    = 76869711
CARD_SALAMANGREAT_SANCTUARY          = 1295111
CARD_SANCTUARY_SKY                   = 56433456
CARD_SANGA_OF_THE_THUNDER            = 25955164
CARD_SHINING_SARCOPHAGUS             = 79791878
CARD_SKULL_SERVANT                   = 32274490
CARD_SLIFER                          = 10000020
CARD_SPIRIT_ELIMINATION              = 69832741
CARD_SPYRAL_SUPER_AGENT              = 41091257
CARD_STARDUST_DRAGON                 = 44508094
CARD_STROMBERG                       = 72283691
CARD_SUIJIN                          = 98434877
CARD_SUSHIP_SHARI                    = 24639891
CARD_SUMMON_GATE                     = 29724053
CARD_SUMMONED_SKULL                  = 70781052
CARD_SUPER_POLYMERIZATION            = 48130397
CARD_TEMPLE_OF_THE_KINGS             = 29762407
CARD_THE_IMMORTAL_SUN_GOD            = 58406693
CARD_TOON_WORLD                      = 15259703
CARD_TOY_BOX                         = 24878656
CARD_UMI                             = 22702055
CARD_UNKNOWN                         = 10000110
CARD_URSARCTIC_BIG_DIPPER            = 89264428
CARD_VALIANTS_KOENIGWISSEN           = 75952542
CARD_VALIANTS_SHINRABANSHO           = 49568943
CARD_VEIDOS_ERUPTION_DRAGON          = 78783557
CARD_VIJAM                           = 15610297
CARD_VISAS_STARFROST                 = 56099748
CARD_YUBEL                           = 78371393
CARD_ZARC                            = 13331639
CARD_ZEFRAATH                        = 29432356

--Commonly used groups of cards
CARDS_SANGA_KAZEJIN_SUIJIN  = {25955164,62340868,98434877}
CARDS_SPIRIT_MESSAGE        = {31893528,67287533,94772232,30170981}

--Commonly used Tokens
TOKEN_ADVENTURER                     = 3285552
TOKEN_BOMB                           = 22411610
TOKEN_DUAL_AVATAR_SPIRIT             = 87669905
TOKEN_ENGINE                         = 82556059
TOKEN_FIREBALL                       = 23116809
TOKEN_HIPPO                          = 11050416
TOKEN_IGNISTER                       = 11738490
TOKEN_INSECT_MONSTER                 = 91512836
TOKEN_KURIBOH                        = 40703223
TOKEN_LINK                           = 48068379
TOKEN_MECHA_PHANTOM_BEAST            = 31533705
TOKEN_MECHA_PHANTOM_BEAST_DRACOSSACK = 22110648
TOKEN_MECHA_PHANTOM_BEAST_HARRLIARD  = 20368764
TOKEN_MECHA_PHANTOM_BEAST_TETHERWOLF = 67922703
TOKEN_OJAMA                          = 29843092
TOKEN_OJAMA_DUO                      = 14470846
TOKEN_OPTION                         = 93130022
TOKEN_REPTILIANNE                    = 21179144
TOKEN_ROSE                           = 71645243
TOKEN_SHINOBIRD                      = 52900001
TOKEN_SLIME                          = 21770261
TOKEN_SWORDSOUL                      = 20001444
TOKEN_TRICKSTAR                      = 51208047
TOKEN_WORLD_LEGACY                   = 46647145

--Specific Special Summons
SUMMON_WITH_MONSTER_REBORN = 1010

--Commonly used Rush Cards
CARD_AMALILITH                 = 160428037
CARD_ALPHA_BURN_DRAKE          = 160315024
CARD_ALPHA_COUNT               = 160027003
CARD_BIG_UMI                   = 160003050
CARD_BLUETOOTH_B_DRAGON        = 160010101
CARD_CAN_D                     = 160005002
CARD_CELEB_ROSE_MAGICIAN       = 160013012
CARD_CELEB_ROSE_WITCH          = 160013011
CARD_DOOMED_BY_THE_BLACKBLIGHT = 160027066
CARD_FUSION                    = 160204050
CARD_GALACTICA_OBLIVION        = 160009002
CARD_IMAGINARY_ACTOR           = 160204006
CARD_JELLYPLUG                 = 160008006
CARD_KURIBOT                   = 160001017
CARD_LEGACY_OF_ZEIL            = 160027200 --not an actual card
CARD_LIGHTNING_VOLTCONDOR      = 160002017
CARD_MEEEG_CHAN                = 160009006
CARD_NEEDLKYRIE                = 160007001
CARD_OUTERVERSE                = 160022200 --not an actual card
CARD_PRAIME_CALL               = 160016048
CARD_PRIMA_GUITARNA            = 160001028
CARD_PRINTING_PRESSER          = 160003032
CARD_REDBOOT_B_DRAGON          = 160315001
CARD_SCOOP_SCOOTER             = 160003002
CARD_SEVENS_ROAD_MAGICIAN      = 160301001
CARD_SKYSAVIOR_LUA             = 160012021
CARD_SKYSAVIOR_SOLEIL          = 160012020
CARD_SPIRIT_STADIUM            = 160007047
CARD_STRAYNGE_CAT              = 160301010
CARD_TAMABOT                   = 160312023
CARD_TASTE_INSPECTOR           = 160007008
CARD_TRANSAMU_RAINAC           = 160425001
CARD_UNIFORM_39                = 160007028
CARD_UNIFORM_99                = 160007027
CARD_UPDATE_MAINTENANCE        = 160027049
CARD_UPSTART_GOBLIN            = 70368879

--Commonly used Skill Cards
SKILL_DARK_UNITY          = 300306009

--Commonly used counters
COUNTER_A            = 0x100e
COUNTER_BUSHIDO      = 0x3
COUNTER_EC           = 0x217
COUNTER_FEATHER      = 0x10
COUNTER_FOG          = 0x1019
COUNTER_KAIJU        = 0x37
COUNTER_PREDATOR     = 0x1041
COUNTER_RESONANCE    = 0x211
COUNTER_SIGNAL       = 0x1148
COUNTER_SPELL        = 0x1
COUNTER_VENOM        = 0x1009

end

EDO_LIBS["cards_specific_functions.lua"]=function() local _ENV=EDO_ENV
--filter for the immune effect of qli monsters
function Auxiliary.qlifilter(e,te)
	if te:IsActiveType(TYPE_MONSTER) and te:IsActivated() then
		local lv=e:GetHandler():GetLevel()
		local ec=te:GetOwner()
		if ec:IsType(TYPE_LINK) then
			return false
		elseif ec:IsType(TYPE_XYZ) then
			return ec:GetOriginalRank()<lv
		else
			return ec:GetOriginalLevel()<lv
		end
	else
		return false
	end
end
--filter for necro_valley test
function Auxiliary.nvfilter(c)
	return not c:IsHasEffect(EFFECT_NECRO_VALLEY)
end
function Auxiliary.NecroValleyFilter(f)
	return	function(target,...)
				return f(target,...) and not (target:IsHasEffect(EFFECT_NECRO_VALLEY) and Duel.IsChainDisablable(0))
			end
end

--sp_summon condition for "Gladiator Beast" monsters
function Auxiliary.gbspcon(e,tp,eg,ep,ev,re,r,rp)
	local st=e:GetHandler():GetSummonType()
	return st>=(SUMMON_TYPE_SPECIAL+100) and st<(SUMMON_TYPE_SPECIAL+150)
end

--sp_summon condition for "Evolsaur" monsters
function Auxiliary.evospcon(e,tp,eg,ep,ev,re,r,rp)
	local st=e:GetHandler():GetSummonType()
	return st>=(SUMMON_TYPE_SPECIAL+150) and st<(SUMMON_TYPE_SPECIAL+180)
end

--return if Card c was special summoned by the effect of a "Nouvelles" monster
function Card.IsNouvellesSummoned(c)
	return c:HasFlagEffect(c:GetOriginalCode())
end

--check for Spirit Elimination
function Auxiliary.SpElimFilter(c,mustbefaceup,includemzone)
	--includemzone - contains MZONE in original requirement
	--NOTE: Should only check LOCATION_MZONE+LOCATION_GRAVE
	if c:IsMonster() then
		if mustbefaceup and c:IsLocation(LOCATION_MZONE) and c:IsFacedown() then return false end
		if includemzone then return c:IsLocation(LOCATION_MZONE) or not Duel.IsPlayerAffectedByEffect(c:GetControler(),69832741) end
		if Duel.IsPlayerAffectedByEffect(c:GetControler(),69832741) then
			return c:IsLocation(LOCATION_MZONE)
		else
			return c:IsLocation(LOCATION_GRAVE)
		end
	else
		return includemzone or c:IsLocation(LOCATION_GRAVE)
	end
end

--check for Eyes Restrict equip limit
function Auxiliary.AddEREquipLimit(c,con,equipval,equipop,linkedeff,prop,resetflag,resetcount)
	local finalprop=EFFECT_FLAG_CANNOT_DISABLE
	if prop~=nil then
		finalprop=finalprop|prop
	end
	local e1=Effect.CreateEffect(c)
	if con then
		e1:SetCondition(con)
	end
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(finalprop,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
	e1:SetCode(89785779)
	e1:SetLabelObject(linkedeff)
	if resetflag and resetcount then
		e1:SetReset(resetflag,resetcount)
	elseif resetflag then
		e1:SetReset(resetflag)
	end
	e1:SetValue(function(ec,c,tp) return equipval(ec,c,tp) end)
	e1:SetOperation(function(c,e,tp,tc) equipop(c,e,tp,tc) end)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(finalprop&~EFFECT_FLAG_CANNOT_DISABLE,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
	e2:SetCode(89785779+EFFECT_EQUIP_LIMIT)
	if resetflag and resetcount then
		e2:SetReset(resetflag,resetcount)
	elseif resetflag then
		e2:SetReset(resetflag)
	end
	c:RegisterEffect(e2)
	linkedeff:SetLabelObject(e2)
end

--Parameters:
-- c: the card that will receive the effect
-- extracat: optional, eventual extra categories for the effect. Adding CATEGORY_TODECK is not necessary
-- extrainfo: optional, eventual OperationInfo to be set in the target (see Nebula Neos)
-- extraop: optional, eventual operation to be performed if the card is returned to the ED (see Nebula Neos, NOT Magma Neos)
function Auxiliary.EnableNeosReturn(c,extracat,extrainfo,extraop,returneff)
	if not extracat then extracat=0 end
	--return
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_TODECK | extracat)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_F)
	e1:SetCode(EVENT_PHASE+PHASE_END)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCountLimit(1)
	e1:SetCondition(Auxiliary.NeosReturnCondition1)
	e1:SetTarget(Auxiliary.NeosReturnTarget(c,extrainfo))
	e1:SetOperation(Auxiliary.NeosReturnOperation(c,extraop))
	c:RegisterEffect(e1)
	local e2=e1:Clone()
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e2:SetProperty(0)
	e2:SetCondition(Auxiliary.NeosReturnCondition2)
	c:RegisterEffect(e2)
	if returneff then
		e1:SetLabelObject(returneff)
		e2:SetLabelObject(returneff)
	end
end
function Auxiliary.NeosReturnCondition1(e,tp,eg,ep,ev,re,r,rp)
	return not e:GetHandler():IsHasEffect(42015635)
end
function Auxiliary.NeosReturnCondition2(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():IsHasEffect(42015635)
end
function Auxiliary.NeosReturnTarget(c,extrainfo)
	return function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return true end
		Duel.SetOperationInfo(0,CATEGORY_TODECK,e:GetHandler(),1,0,0)
		if extrainfo then extrainfo(e,tp,eg,ep,ev,re,r,rp,chk) end
	end
end
function Auxiliary.NeosReturnSubstituteFilter(c)
	return c:IsCode(14088859) and c:IsAbleToRemoveAsCost()
end
function Auxiliary.NeosReturnOperation(c,extraop)
	return function(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		if not c:IsRelateToEffect(e) or c:IsFacedown() then return end
		local sc=Duel.GetFirstMatchingCard(Auxiliary.NecroValleyFilter(Auxiliary.NeosReturnSubstituteFilter),tp,LOCATION_GRAVE,0,nil)
		if sc and Duel.SelectYesNo(tp,aux.Stringid(14088859,0)) then
			Duel.Remove(sc,POS_FACEUP,REASON_COST)
		else
			Duel.SendtoDeck(c,nil,2,REASON_EFFECT)
		end
		if c:IsLocation(LOCATION_EXTRA) then
			if extraop then
				extraop(e,tp,eg,ep,ev,re,r,rp)
			end
		end
	end
end

--Help functions for the Salamangreats' effects
function Card.IsReincarnationSummoned(c)
	local label=0
	for _,lab in ipairs({c:GetFlagEffectLabel(CARD_SALAMANGREAT_SANCTUARY)}) do
		label = label|lab
	end
	return (label&(c:GetSummonPlayer()+1))~=0
end
local ReincarnationChecked=false
function Auxiliary.EnableCheckReincarnation(c)
	if not ReincarnationChecked then
		ReincarnationChecked=true
		local e1=Effect.GlobalEffect()
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_MATERIAL_CHECK)
		e1:SetValue(Auxiliary.ReincarnationCheckValue)
		local ge1=Effect.GlobalEffect()
		ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
		ge1:SetLabelObject(e1)
		ge1:SetTargetRange(0xff,0xff)
		ge1:SetTarget(Auxiliary.ReincarnationCheckTarget)
		Duel.RegisterEffect(ge1,0)
	end
end
function Auxiliary.ReincarnationCheckTarget(e,c)
	return c:IsType(TYPE_FUSION+TYPE_RITUAL+TYPE_SYNCHRO+TYPE_XYZ+TYPE_LINK)
end
function Auxiliary.ReincarnationRitualFilter(c,rc,id,tp)
	return c:IsSummonCode(rc,SUMMON_TYPE_RITUAL,tp,id) and c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)
end
function Auxiliary.ReincarnationCheckValue(e,c)
	local g=c:GetMaterial()
	local id=c:GetCode()
	local tp=c:GetControler()
	local rc=false
	local label=3
	if c:IsLinkMonster() then
		rc=g:IsExists(Card.IsSummonCode,1,nil,c,SUMMON_TYPE_LINK,tp,id)
	elseif c:IsType(TYPE_FUSION) then
		rc=g:IsExists(Card.IsSummonCode,1,nil,c,SUMMON_TYPE_FUSION,tp,id)
	elseif c:IsType(TYPE_RITUAL) then
		label=0
		if g:IsExists(aux.ReincarnationRitualFilter,1,nil,c,id,0) then
			label=1
		end
		if g:IsExists(aux.ReincarnationRitualFilter,1,nil,c,id,1) then
			label=label+2
		end
		rc=label~=0
	elseif c:IsType(TYPE_SYNCHRO) then
		rc=g:IsExists(Card.IsSummonCode,1,nil,c,SUMMON_TYPE_SYNCHRO,tp,id)
	elseif c:IsType(TYPE_XYZ) then
		rc=g:IsExists(Card.IsSummonCode,1,nil,c,SUMMON_TYPE_XYZ,tp,id)
	end
	if rc then
		c:RegisterFlagEffect(CARD_SALAMANGREAT_SANCTUARY,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD,0,1,label)
	end
end

--Filter for unique on field Malefic monsters
function Auxiliary.MaleficUniqueFilter(cc)
	local mt=cc:GetMetatable()
	local t= mt.has_malefic_unique or {}
	t[cc]=true
	mt.has_malefic_unique=t
	return 	function(c)
				return not Duel.IsPlayerAffectedByEffect(c:GetControler(),75223115) and c:IsSetCard(SET_MALEFIC)
			end
end
--Procedure for Malefic monsters' Special Summon (includes handling of Malefic Paradox Gear)
function Auxiliary.AddMaleficSummonProcedure(c,code,loc,excon)
	--special summon
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_HAND)
	e1:SetCondition(Auxiliary.MaleficSummonCondition(code,loc,excon))
	e1:SetTarget(Auxiliary.MaleficSummonTarget(code,loc))
	e1:SetOperation(Auxiliary.MaleficSummonOperation(code,loc))
	c:RegisterEffect(e1)
end
function Auxiliary.MaleficSummonFilter(c,cd)
	return ((cd and c:IsCode(cd)) or (not cd and c:IsSetCard(SET_MALEFIC))) and c:IsAbleToRemoveAsCost()
end
function Auxiliary.MaleficSummonSubstitute(c,cd,tp)
	return c:IsHasEffect(48829461,tp) and c:IsAbleToRemoveAsCost()
end
function Auxiliary.MaleficSummonCondition(cd,loc,excon)
	return 	function(e,c)
				if excon and not excon(e,c) then return false end
				if c==nil then return true end
				return Duel.GetLocationCount(c:GetControler(),LOCATION_MZONE)>0
					and (Duel.IsExistingMatchingCard(Auxiliary.MaleficSummonFilter,c:GetControler(),loc,0,1,nil,cd)
					or Duel.IsExistingMatchingCard(Auxiliary.MaleficSummonSubstitute,c:GetControler(),LOCATION_ONFIELD+LOCATION_GRAVE,0,1,nil,cd,c:GetControler()))
			end
end
function Auxiliary.MaleficSummonTarget(cd,loc)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c)
				local g=Duel.GetMatchingGroup(Auxiliary.MaleficSummonFilter,tp,loc,0,nil,cd)
				g:Merge(Duel.GetMatchingGroup(Auxiliary.MaleficSummonSubstitute,tp,LOCATION_ONFIELD+LOCATION_GRAVE,0,nil,c:GetControler()))
				local sg=aux.SelectUnselectGroup(g,e,tp,1,1,aux.ChkfMMZ(1),1,tp,HINTMSG_REMOVE,nil,nil,true)
				if #sg>0 then
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				end
				return false
			end
end
function Auxiliary.MaleficSummonOperation(cd,loc)
	return	function(e,tp,eg,ep,ev,re,r,rp,c)
				local g=e:GetLabelObject()
				if not g then return end
				local tc=g:GetFirst()
				if tc:IsHasEffect(48829461,tp) then tc:IsHasEffect(48829461,tp):UseCountLimit(tp) end
				Duel.Remove(tc,POS_FACEUP,REASON_COST)
				g:DeleteGroup()
			end
end

Witchcrafter={}

Witchcrafter.DiscardCost=Cost.Replaceable(Cost.Discard(Card.IsSpell))
Witchcrafter.TributeAndDiscardCost=Cost.AND(Cost.SelfTribute,Witchcrafter.DiscardCost)

function Witchcrafter.CreateCostReplaceEffect(c)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_FIELD)
	e:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e:SetCode(EFFECT_COST_REPLACE)
	e:SetTargetRange(1,0)
	e:SetValue(function(base,extracon,e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then
			local c=e:GetHandler()
			return c:IsSetCard(SET_WITCHCRAFTER) and c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)
		end
		return Chain.IsTriggeringSetcode(0,SET_WITCHCRAFTER) and Chain.IsTriggeringPlayer(0,tp) and Chain.IsTriggeringLocation(0,LOCATION_MZONE)
	end)
	return e
end


--Special Summon limit for "Evil HERO" Fusion monsters
function Auxiliary.EvilHeroLimit(e,se,sp,st)
	return se:GetHandler():IsCode(CARD_DARK_FUSION) or (Duel.IsPlayerAffectedByEffect(e:GetHandlerPlayer(),SKILL_DARK_UNITY) and se:GetHandler():IsCode(CARD_SUPER_POLYMERIZATION))
		or (Duel.IsPlayerAffectedByEffect(e:GetHandlerPlayer(),EFFECT_SUPREME_CASTLE) and st&SUMMON_TYPE_FUSION==SUMMON_TYPE_FUSION)
end

function Card.AddMustBeSpecialSummonedByDarkFusion(c)
	local metatable=Duel.GetMetatable(c:GetOriginalCode())
	metatable.dark_calling=true
	--Must be Special Summoned with "Dark Fusion"
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.EvilHeroLimit)
	c:RegisterEffect(e0)
	--"Clock Lizard" check
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(CARD_CLOCK_LIZARD)
	e1:SetCondition(function(e) return not Duel.IsPlayerAffectedByEffect(e:GetHandlerPlayer(),EFFECT_SUPREME_CASTLE) end)
	e1:SetValue(1)
	c:RegisterEffect(e1)
	return e0
end
--Special Summon limit for "Fossil" Fusion monsters
function Auxiliary.FossilLimit(e,se,sp,st)
	return not e:GetHandler():IsLocation(LOCATION_EXTRA) or se:GetHandler():IsCode(CARD_FOSSIL_FUSION)
end

--Kaiju and Lava Golem-like summon procedures
function Auxiliary.AddLavaProcedure(c,required,position,filter,value,description)
	if not required or required < 1 then
		required = 1
	end
	filter = filter or Card.IsMonster
	value = value or 0
	local e1=Effect.CreateEffect(c)
	if description then
		e1:SetDescription(description)
	end
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_SPSUM_PARAM)
	e1:SetRange(LOCATION_HAND)
	e1:SetTargetRange(position,1)
	e1:SetValue(value)
	e1:SetCondition(Auxiliary.LavaCondition(required,filter))
	e1:SetTarget(Auxiliary.LavaTarget(required,filter))
	e1:SetOperation(Auxiliary.LavaOperation(required,filter))
	c:RegisterEffect(e1)
	return e1
end
function Auxiliary.LavaCheck(sg,e,tp,mg)
	return Duel.GetMZoneCount(1-tp,sg,tp)>0
end
function Auxiliary.LavaCondition(required,filter)
	return function(e,c)
		if c==nil then return true end
		local tp=c:GetControler()
		local mg=Duel.GetMatchingGroup(aux.AND(Card.IsReleasable,filter),tp,0,LOCATION_MZONE,nil)
		return aux.SelectUnselectGroup(mg,e,tp,required,required,Auxiliary.LavaCheck,0)
	end
end
function Auxiliary.LavaTarget(required,filter)
	return function(e,tp,eg,ep,ev,re,r,rp,chk,c)
		local mg=Duel.GetMatchingGroup(aux.AND(Card.IsReleasable,filter),tp,0,LOCATION_MZONE,nil)
		local g=aux.SelectUnselectGroup(mg,e,tp,required,required,Auxiliary.LavaCheck,1,tp,HINTMSG_RELEASE,nil,nil,true)
		if #g > 0 then
			g:KeepAlive()
			e:SetLabelObject(g)
			return true
		else
			return false
		end
	end
end
function Auxiliary.LavaOperation(required,filter)
	return function(e,tp,eg,ep,ev,re,r,rp,c)
		local g=e:GetLabelObject()
		Duel.Release(g,REASON_COST)
		g:DeleteGroup()
	end
end
function Auxiliary.AddKaijuProcedure(c)
	c:SetUniqueOnField(1,0,aux.FilterBoolFunction(Card.IsSetCard,SET_KAIJU),LOCATION_MZONE)
	local e1 = aux.AddLavaProcedure(c,1,POS_FACEUP_ATTACK)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_SPSUMMON_PROC)
	e2:SetRange(LOCATION_HAND)
	e2:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_SPSUM_PARAM)
	e2:SetTargetRange(POS_FACEUP_ATTACK,0)
	e2:SetCondition(Auxiliary.KaijuCondition)
	c:RegisterEffect(e2)
	return e1,e2
end
function Auxiliary.KaijuCondition(e,c)
	if c==nil then return true end
	local tp=c:GetControler()
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
		and Duel.IsExistingMatchingCard(aux.FaceupFilter(Card.IsSetCard,SET_KAIJU),tp,0,LOCATION_MZONE,1,nil)
end
function Auxiliary.CheckStealEquip(c,e,tp)
	if c:IsFacedown() or not c:IsControlerCanBeChanged() or not c:IsControler(1-tp) then return false end
	if e:GetHandler():IsLocation(LOCATION_SZONE) then return true end --Already handled in the core
	if not Duel.IsDuelType(DUEL_TRAP_MONSTERS_NOT_USE_ZONE) and c:IsType(TYPE_TRAPMONSTER) then
		return Duel.GetLocationCount(tp,LOCATION_SZONE,tp,LOCATION_REASON_CONTROL)>0 and Duel.GetLocationCount(tp,LOCATION_SZONE,tp,0)>=2
	end
	return true
end
function Auxiliary.CheckSummonGate(tp,count)
	local tot=nil
	for _,eff in ipairs ({Duel.GetPlayerEffect(tp,CARD_SUMMON_GATE)}) do
		local val=eff:GetValue()
		if val then
			if type(val)=="function" then
				val=val(tp)
			end
			tot=tot and math.min(tot,val) or val
		end
	end
	if count then
		return not tot or tot>=count
	end
	return tot
end

--function related to Clock Lizard
function Auxiliary.addLizardCheck(c)
	--lizard check
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(CARD_CLOCK_LIZARD)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetValue(1)
	c:RegisterEffect(e1)
	return e1
end
--lizard check with a reset
function Auxiliary.createTempLizardCheck(c,filter,reset,tRange,tRange2,resetcount)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(CARD_CLOCK_LIZARD)
	e1:SetTargetRange(tRange or 0xff,tRange2 or 0)
	e1:SetReset(reset or (RESET_PHASE|PHASE_END),resetcount)
	e1:SetTarget(filter or aux.TRUE)
	e1:SetValue(1)
	return e1
end
function Auxiliary.addTempLizardCheck(c,tp,filter,reset,tRange,tRange2,resetcount)
	local e1=aux.createTempLizardCheck(c,filter,reset,tRange,tRange2,resetcount)
	Duel.RegisterEffect(e1,tp)
	return e1
end
--lizard check for cards like Yang Zing Creation
function Auxiliary.createContinuousLizardCheck(c,location,filter,tRange,tRange2)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(CARD_CLOCK_LIZARD)
	e1:SetTargetRange(tRange or 0xff,tRange2 or 0)
	e1:SetRange(location)
	e1:SetTarget(filter or aux.TRUE)
	e1:SetValue(1)
	return e1
end
function Auxiliary.addContinuousLizardCheck(c,location,filter,tRange,tRange2)
	local e1=aux.createContinuousLizardCheck(c,location,filter,tRange,tRange2)
	c:RegisterEffect(e1)
	return e1
end

--Discard and/or send to GY cost for Ice Barrier Monsters, support for Mirror Master of the Ice Barrier
function Auxiliary.IceBarrierDiscardFilter(c,tp)
	return c:IsHasEffect(EFFECT_ICEBARRIER_REPLACE,tp) and c:IsAbleToRemoveAsCost()
end
function Auxiliary.IceBarrierDiscardGroup(minc)
	return function(sg,e,tp,mg)
		return sg:FilterCount(Auxiliary.IceBarrierDiscardFilter,nil,tp)<=1 and #sg>=minc
	end
end
function Auxiliary.IceBarrierDiscardCost(f,discard,minc,maxc)
	local fliter=discard and Card.IsDiscardable or Card.IsAbleToGraveAsCost
	if f then fliter=aux.AND(f,fliter) end
	if not minc then minc=1 end
	if not maxc then maxc=1 end
	local rescon=Auxiliary.IceBarrierDiscardGroup(minc)
	return function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return Duel.IsExistingMatchingCard(fliter,tp,LOCATION_HAND,0,minc,nil) or Duel.IsExistingMatchingCard(Auxiliary.IceBarrierDiscardFilter,tp,LOCATION_GRAVE,0,1,nil,tp) end
		local g=Duel.GetMatchingGroup(fliter,tp,LOCATION_HAND,0,nil)
		g:Merge(Duel.GetMatchingGroup(Auxiliary.IceBarrierDiscardFilter,tp,LOCATION_GRAVE,0,nil,tp))
		local sg=Auxiliary.SelectUnselectGroup(g,e,tp,minc,maxc,rescon,1,tp,Auxiliary.Stringid(CARD_REVEALER_ICEBARRIER,1))
		local rm=0
		if sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_ICEBARRIER_REPLACE,tp) then
			local te=sg:Filter(Card.IsHasEffect,nil,EFFECT_ICEBARRIER_REPLACE)
			te:GetFirst():GetCardEffect(EFFECT_ICEBARRIER_REPLACE):UseCountLimit(tp)
			rm=Duel.Remove(te,POS_FACEUP,REASON_COST)
			sg:Sub(te)
		end
		if #sg>0 then
			if discard then
				return Duel.SendtoGrave(sg,REASON_COST+REASON_DISCARD) + rm
			else
				return Duel.SendtoGrave(sg,REASON_COST) + rm
			end
		else
			return rm
		end
	end
end

-- Description: Checks for whether the equip card still has the equip effect once it reaches SZONE
-- This is used to correct the interaction between Phantom of Chaos (or alike) and any monsters that equip themselves to another
function Auxiliary.ZWEquipLimit(tc,te)
	return function(e,c)
		if c~=tc then return false end
		local effs={e:GetHandler():GetCardEffect(75402014+EFFECT_EQUIP_LIMIT)}
		for _,eff in ipairs(effs) do
			if eff==te then return true end
		end
		return false
	end
end
-- Description: Operation of equipping a card to another by its own effect and registering equip limit, used with aux.AddZWEquipLimit
-- c - equip card
-- e - usually linkedeffect
-- tp - trigger player
-- tc - equip target
-- code - used if a flag effect needs to be registered
-- previousPos - boolean, determine whether the equip card will use its Position from the previous location, default to true
function Auxiliary.EquipAndLimitRegister(c,e,tp,tc,code,previousPos)
	if not Duel.Equip(tp,c,tc,previousPos==nil and true or previousPos) then return false end
	--Add Equip limit
	if code then
		tc:RegisterFlagEffect(code,RESET_EVENT+RESETS_STANDARD,0,0)
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_EQUIP_LIMIT)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD)
	e1:SetValue(Auxiliary.ZWEquipLimit(tc,e:GetLabelObject()))
	c:RegisterEffect(e1)
	return true
end
-- Description: Equip Limit Proc for cards that equip themselves to another card
-- con - condition for when the card can equip to another 'f(e)'
-- equipval - filter for the equip target
-- equipop - what happens when the card is equipped to the target
-- (tc is equip target, c is equip card)
-- linkedeffect - usually the effect of Card c that equips, this ensures Phantom of Chaos handling
-- prop - extra effect properties
-- resetflag/resetcount - resets
function Auxiliary.AddZWEquipLimit(c,con,equipval,equipop,linkedeff,prop,resetflag,resetcount)
	local finalprop=prop and prop|EFFECT_FLAG_CANNOT_DISABLE or EFFECT_FLAG_CANNOT_DISABLE
	local e1=Effect.CreateEffect(c)
	if con then
		e1:SetCondition(con)
	end
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(finalprop,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
	e1:SetCode(75402014)
	e1:SetLabelObject(linkedeff)
	if resetflag and resetcount then
		e1:SetReset(resetflag,resetcount)
	elseif resetflag then
		e1:SetReset(resetflag)
	end
	e1:SetValue(function(tc,c,tp) return equipval(tc,c,tp) end)
	e1:SetOperation(function(c,e,tp,tc) equipop(c,e,tp,tc) end)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(finalprop&~EFFECT_FLAG_CANNOT_DISABLE,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
	e2:SetCode(75402014+EFFECT_EQUIP_LIMIT)
	if resetflag and resetcount then
		e2:SetReset(resetflag,resetcount)
	elseif resetflag then
		e2:SetReset(resetflag)
	end
	c:RegisterEffect(e2)
	linkedeff:SetLabelObject(e2)
end

-- Amazement and Ɐttraction helper functions
AA = {}
function AA.eqtgfilter(c,tp)
	return c:IsFaceup() and (c:IsSetCard(SET_AMAZEMENT) or (not c:IsControler(tp)))
end
function AA.eqtg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and AA.eqtgfilter(chkc,tp) end
	if chk==0 then
		return e:IsHasType(EFFECT_TYPE_ACTIVATE) and
			   Duel.IsExistingTarget(AA.eqtgfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil,tp)
	end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
	Duel.SelectTarget(tp,AA.eqtgfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil,tp)
	Duel.SetOperationInfo(0,CATEGORY_EQUIP,e:GetHandler(),1,0,0)
end
function AA.eqlim(e,c)
	return c:GetControler()==e:GetHandlerPlayer() or e:GetHandler():GetEquipTarget()==c
end
function AA.eqop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if (not c:IsLocation(LOCATION_SZONE)) or (not c:IsRelateToEffect(e)) or c:IsStatus(STATUS_LEAVE_CONFIRMED) then return end
	local tc=Duel.GetFirstTarget()
	if tc and tc:IsRelateToEffect(e) and tc:IsFaceup() then
		Duel.Equip(tp,c,tc)
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_EQUIP_LIMIT)
		e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
		e1:SetValue(AA.eqlim)
		e1:SetReset(RESET_EVENT|RESETS_STANDARD)
		c:RegisterEffect(e1)
	else
		c:CancelToGrave(false)
	end
end
-- Description: Add equip effect that "Ɐttraction" traps share to a card, effect text being:
-- Target 1 "Amazement" monster you control or 1 face-up monster your opponent controls; equip this card to it.
-- Parameter:
-- c - The card to add the effect to.
function Auxiliary.AddAttractionEquipProc(c)
	--Equip this card to 1 monster
	local e1=Effect.CreateEffect(c)
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetCost(aux.RemainFieldCost)
	e1:SetTarget(AA.eqtg)
	e1:SetOperation(AA.eqop)
	c:RegisterEffect(e1)
end
--Returns if the card is equipped and if the equipped monster is controlled by the player (self=true) or by the opponent (self=false)
function Auxiliary.AttractionEquipCon(self)
	return function(e)
		local et=e:GetHandler():GetEquipTarget()
		return et and (et:GetControler()==e:GetHandlerPlayer())==self
	end
end
function AA.eqsfilter(c,tp)
	return c:IsSetCard(SET_ATTRACTION) and c:IsTrap() and c:GetEquipTarget() and
		   Duel.IsExistingMatchingCard(AA.eqmfilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,c:GetEquipTarget(),tp)
end
function AA.eqmfilter(c,tp)
	return c:IsFaceup() and (c:IsSetCard(SET_AMAZEMENT) or (not c:IsControler(tp)))
end
function AA.qeqetg(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	if chkc then return false end
	if chk==0 then return Duel.IsExistingTarget(AA.eqsfilter,tp,LOCATION_SZONE,0,1,nil,tp) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TARGET)
	Duel.SelectTarget(tp,AA.eqsfilter,tp,LOCATION_SZONE,0,1,1,nil,tp)
end
function AA.qeqeop(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetTargetCards(e):GetFirst()
	if not tc then return end
	local mg=Duel.GetMatchingGroup(AA.eqmfilter,tp,LOCATION_MZONE,LOCATION_MZONE,tc:GetEquipTarget(),tp)
	if #mg==0 then return end
	local mc=mg:Select(tp,1,1,nil):GetFirst()
	if tc:IsFaceup() and tc:IsRelateToEffect(e) and
	   mc:IsFaceup() then Duel.Equip(tp,tc,mc) end
end
-- Description: adds the following effect to a card:
--(Quick Effect): You can target 1 of your "Ɐttraction" Traps that is equipped to a monster; equip it to 1 "Amazement" monster you control or 1 face-up monster your opponent controls.
-- c - The card to add the effect to.
-- id - The id of the card used for the HOPT clause.
function Auxiliary.AddAmazementQuickEquipEffect(c,id)
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(aux.Stringid(id,1))
	e2:SetType(EFFECT_TYPE_QUICK_O)
	e2:SetCode(EVENT_FREE_CHAIN)
	e2:SetRange(LOCATION_MZONE)
	e2:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e2:SetCountLimit(1,id)
	e2:SetTarget(AA.qeqetg)
	e2:SetOperation(AA.qeqeop)
	c:RegisterEffect(e2)
end


SForce={}
do
	local function cost_filter(c)
		return c:IsSetCard(SET_S_FORCE) and c:IsAbleToRemoveAsCost()
	end

	SForce.BanishCost=Cost.Replaceable(function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return Duel.IsExistingMatchingCard(cost_filter,tp,LOCATION_HAND,0,1,nil) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_REMOVE)
		local rg=Duel.SelectMatchingCard(tp,cost_filter,tp,LOCATION_HAND,0,1,1,nil)
		Duel.Remove(rg,POS_FACEUP,REASON_COST)
	end)

	local function column_filter(c,tp)
		return c:IsSetCard(SET_S_FORCE) and c:IsMonster() and c:IsControler(tp) and c:IsFaceup()
	end

	function SForce.ColumnTarget(e,cc)
		return cc:GetColumnGroup():IsExists(column_filter,1,cc,e:GetHandlerPlayer())
	end
end

Ursarctic={}
do
	local function spcostfilter(c)
		return c:IsLevelAbove(7) and c:IsLocation(LOCATION_HAND)
	end

	local function spcost(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return Duel.CheckReleaseGroupCost(tp,spcostfilter,1,true,nil,c) end
		local g=Duel.SelectReleaseGroupCost(tp,spcostfilter,1,1,true,nil,c)
		Duel.Release(g,REASON_COST)
	end

	local function sptg(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and c:IsCanBeSpecialSummoned(e,0,tp,false,false) end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,c,1,tp,0)
	end

	local function spop(id)
		return function(e,tp,eg,ep,ev,re,r,rp)
			local c=e:GetHandler()
			if c:IsRelateToEffect(e) then
				Duel.SpecialSummon(c,0,tp,tp,false,false,POS_FACEUP)
			end
			--You cannot Special Summon for the rest of this turn, except monsters with a Level
			local e1=Effect.CreateEffect(c)
			e1:SetDescription(aux.Stringid(id,1))
			e1:SetType(EFFECT_TYPE_FIELD)
			e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CLIENT_HINT)
			e1:SetCode(EFFECT_CANNOT_SPECIAL_SUMMON)
			e1:SetTargetRange(1,0)
			e1:SetTarget(function(e,c) return not c:IsLevelAbove(0) end)
			e1:SetReset(RESET_PHASE|PHASE_END)
			Duel.RegisterEffect(e1,tp)
		end
	end

	function Ursarctic.CreateSpSummonQuickEffect(c,id)
		--During the Main Phase (Quick Effect): You can Tribute 1 other Level 7 or higher monster from your hand; Special Summon this card from your hand, also you cannot Special Summon for the rest of this turn, except monsters with a Level
		local e1=Effect.CreateEffect(c)
		e1:SetDescription(aux.Stringid(id,0))
		e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
		e1:SetType(EFFECT_TYPE_QUICK_O)
		e1:SetCode(EVENT_FREE_CHAIN)
		e1:SetRange(LOCATION_HAND)
		e1:SetCountLimit(1,id)
		e1:SetCondition(function() return Duel.IsMainPhase() end)
		e1:SetCost(Cost.Replaceable(spcost))
		e1:SetTarget(sptg)
		e1:SetOperation(spop(id))
		e1:SetHintTiming(0,TIMING_MAIN_END|TIMINGS_CHECK_MONSTER)
		return e1
	end

	function Ursarctic.AddSpSummonQuickEffect(c,...)
		c:RegisterEffect(Ursarctic.CreateSpSummonQuickEffect(c,...))
	end
end

function Auxiliary.DoubleSnareValidity(c,range,property)
	if c then
		if not property then property=0 end
		local eff=Effect.CreateEffect(c)
		eff:SetType(EFFECT_TYPE_SINGLE)
		eff:SetProperty(EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_SINGLE_RANGE|property)
		eff:SetRange(range)
		eff:SetCode(3682106)
		c:RegisterEffect(eff)
	end
end
--Standard target and operation functions for the "Cyberdark" effects that Trigger on Normal/Special Summon (also see "Cyberdark World")
Cyberdark={}
function Cyberdark.EquipFilter(f)
	return	function(c,tp)
				return c:CheckUniqueOnField(tp) and not c:IsForbidden() and (not f or f(c))
			end
end
function Cyberdark.EquipTarget(f,targets,mandatory)
	f=Cyberdark.EquipFilter(f)
	if targets then
		return Cyberdark.EquipTarget_TG(f,mandatory)
	else
		return Cyberdark.EquipTarget_NTG(f,mandatory)
	end
end
function Cyberdark.EquipOperation(f,op,targets)
	f=Cyberdark.EquipFilter(f)
	if targets then
		return Cyberdark.EquipOperation_TG(f,op)
	else
		return Cyberdark.EquipOperation_NTG(f,op)
	end
end
function Cyberdark.EquipTarget_TG(f,mandatory)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
		local wc=Duel.IsPlayerAffectedByEffect(tp,EFFECT_CYBERDARK_WORLD)
		if chkc then return chkc:IsLocation(LOCATION_GRAVE) and (wc or chkc:IsControler(tp)) and f(chkc,tp) end
		local loc=0
		if wc then loc=LOCATION_GRAVE end
		if chk==0 then return mandatory or (Duel.GetLocationCount(tp,LOCATION_SZONE)>0 and Duel.IsExistingTarget(f,tp,LOCATION_GRAVE,loc,1,nil,tp)) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local g=Duel.SelectTarget(tp,f,tp,LOCATION_GRAVE,loc,1,1,nil,tp)
		Duel.SetOperationInfo(0,CATEGORY_LEAVE_GRAVE,g,1,0,0)
		Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,1,0,0)
	end
end
function Cyberdark.EquipTarget_NTG(f,mandatory)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk)
		local wc=Duel.IsPlayerAffectedByEffect(tp,EFFECT_CYBERDARK_WORLD)
		local loc,player=0,tp
		if wc then
			loc=LOCATION_GRAVE
			player=PLAYER_ALL
		end
		if chk==0 then return mandatory or (Duel.GetLocationCount(tp,LOCATION_SZONE)>0 and Duel.IsExistingMatchingCard(f,tp,LOCATION_GRAVE,loc,1,nil,tp)) end
		Duel.SetOperationInfo(0,CATEGORY_LEAVE_GRAVE,nil,1,player,0)
		Duel.SetOperationInfo(0,CATEGORY_EQUIP,nil,1,player,LOCATION_GRAVE)
	end
end
function Cyberdark.EquipOperation_TG(f,op)
	return	function(e,tp,eg,ep,ev,re,r,rp)
		if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
		local c=e:GetHandler()
		if c:IsFacedown() or not c:IsRelateToEffect(e) then return end
		local tc=Duel.GetFirstTarget()
		if tc and tc:IsRelateToEffect(e) and f(tc,tp) then
			op(c,e,tp,tc)
		end
	end
end
function Cyberdark.EquipOperation_NTG(f,op)
	return	function(e,tp,eg,ep,ev,re,r,rp)
		if Duel.GetLocationCount(tp,LOCATION_SZONE)<=0 then return end
		local c=e:GetHandler()
		if c:IsFacedown() or not c:IsRelateToEffect(e) then return end
		local wc=Duel.IsPlayerAffectedByEffect(tp,EFFECT_CYBERDARK_WORLD)
		local loc=0
		if wc then loc=LOCATION_GRAVE end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local g=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(f),tp,LOCATION_GRAVE,loc,1,1,nil,tp)
		local tc=g:GetFirst()
		if tc then
			op(c,e,tp,tc)
		end
	end
end

Drytron={}
do
	local function tribute_cost_filter(c,tp)
		return ((c:IsSetCard(SET_DRYTRON) and c:IsMonster()) or c:IsRitualMonster()) and (c:IsControler(tp) or c:IsFaceup())
			and Duel.GetMZoneCount(tp,c)>0
	end

	local function tribute_base_cost(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return Duel.CheckReleaseGroupCost(tp,tribute_cost_filter,1,true,nil,c,tp) end
		local sg=Duel.SelectReleaseGroupCost(tp,tribute_cost_filter,1,1,true,nil,c,tp)
		Duel.Release(sg,REASON_COST)
	end

	local function extracon(base,e,tp,eg,ep,ev,re,r,rp)
		return Duel.GetLocationCount(tp,LOCATION_MZONE)>0
	end

	local function tribute_extra_cost(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		local id=c:GetOriginalCode()
		if chk==0 then return Duel.GetCustomActivityCount(id,tp,ACTIVITY_SPSUMMON)==0 end
		--You cannot Special Summon monsters, except monsters that cannot be Normal Summoned/Set, the turn you activate this effect
		local e1=Effect.CreateEffect(c)
		e1:SetDescription(aux.Stringid(id,1))
		e1:SetType(EFFECT_TYPE_FIELD)
		e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_OATH+EFFECT_FLAG_CLIENT_HINT)
		e1:SetCode(EFFECT_CANNOT_SPECIAL_SUMMON)
		e1:SetTargetRange(1,0)
		e1:SetTarget(function(e,c) return c:IsSummonableCard() end)
		e1:SetReset(RESET_PHASE|PHASE_END)
		Duel.RegisterEffect(e1,tp)
	end

	Drytron.TributeCost=Cost.AND(Cost.Replaceable(tribute_base_cost,extracon),tribute_extra_cost)
end

--[[
	Effect.CreateMysteruneQPEffect(c,id,[uniquecat,uniquetg,uniqueop,rmcount,uniqueprop,uniquecode])

	Creates an activation Effect object for the "Mysterune" Quick-Play Spells.

	Card c: the owner of the Effect
	int id: the card ID used for the HOPT restriction and strings
	int uniquecat: the category of the unique effect
	function uniquetg: the unique effect's target function, excluding the banishment handling
	function uniqueop: the unique effect's operation function, excluding the banishment handling,
		the function must return true to proceed to the banishment part
	int|function rmcount: the amount of cards to be banished from the opponent's deck if op is chosen,
		can be a function with the signature (e,tp,eg,ep,ev,re,r,rp)
	int uniqueprop: additional Effect properties if the unique effect is chosen
	int uniquecode: a separate timing where the unique effect can be activated (instead of FREE_CHAIN)
		if provided, the function will return the two Effect objects separately (unique effect first)
--]]
Effect.CreateMysteruneQPEffect = (function()
	local function skipop(e,tp,eg,ep,ev,re,r,rp)
		if not e:IsHasType(EFFECT_TYPE_ACTIVATE) then return end
		-- Skip next Battle Phase
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_FIELD)
		e1:SetCode(EFFECT_SKIP_BP)
		e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		e1:SetTargetRange(1,0)
		if Duel.IsTurnPlayer(tp) and Duel.IsBattlePhase() then
			e1:SetLabel(Duel.GetTurnCount())
			e1:SetCondition(function(e) return Duel.GetTurnCount()~=e:GetLabel() end)
			e1:SetReset(RESET_PHASE+PHASE_BATTLE+RESET_SELF_TURN,2)
		else
			e1:SetReset(RESET_PHASE+PHASE_BATTLE+RESET_SELF_TURN,1)
		end
		Duel.RegisterEffect(e1,tp)
	end

	local function spfilter(c,e,tp)
		return c:IsSetCard(SET_RUNICK) and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
			and Duel.GetLocationCountFromEx(tp,tp,nil,c,ZONES_EMZ)>0
	end

	local function sptg(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return Duel.IsExistingMatchingCard(spfilter,tp,LOCATION_EXTRA,0,1,nil,e,tp) end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_EXTRA)
	end

	local function spop(e,tp,eg,ep,ev,re,r,rp)
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
		local g=Duel.SelectMatchingCard(tp,spfilter,tp,LOCATION_EXTRA,0,1,1,nil,e,tp)
		if #g>0 then
			Duel.SpecialSummon(g,0,tp,tp,false,false,POS_FACEUP,ZONES_EMZ)
		end
		skipop(e,tp,eg,ep,ev,re,r,rp)
	end

	local function rmtg(e,tp,eg,ep,ev,re,r,rp,chk,uniquetg,rmcount)
		local ct=type(rmcount)=="number" and rmcount or rmcount(e,tp,eg,ep,ev,re,r,rp)
		if chk==0 then return (not uniquetg or uniquetg(e,tp,eg,ep,ev,re,r,rp,0)) and ct>0
			and Duel.IsPlayerCanRemove(tp) and Duel.GetFieldGroupCount(tp,0,LOCATION_DECK)>=ct end
		if uniquetg then uniquetg(e,tp,eg,ep,ev,re,r,rp,1) end
		if ct>0 then Duel.SetOperationInfo(0,CATEGORY_REMOVE,nil,ct,1-tp,LOCATION_DECK) end
	end

	local function rmop(e,tp,eg,ep,ev,re,r,rp,uniqueop,rmcount)
		if (not uniqueop or uniqueop(e,tp,eg,ep,ev,re,r,rp)) and Duel.IsPlayerCanRemove(tp) then
			local ct=type(rmcount)=="number" and rmcount or rmcount(e,tp,eg,ep,ev,re,r,rp)
			local rg=Duel.GetDecktopGroup(1-tp,ct)
			if #rg>0 then
				Duel.DisableShuffleCheck()
				if uniqueop then Duel.BreakEffect() end -- don't break effect if we're only banishing
				Duel.Remove(rg,POS_FACEUP,REASON_EFFECT)
			end
		end
		skipop(e,tp,eg,ep,ev,re,r,rp)
	end

	local function choicetg(id,uniquecat,uniquetg,uniqueop,rmcount,uniqueprop)
		return function(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
			if chkc then return uniquetg and uniquetg(e,tp,eg,ep,ev,re,r,rp,chk,chkc) end
			local b1=rmtg(e,tp,eg,ep,ev,re,r,rp,0,uniquetg,rmcount)
			local b2=sptg(e,tp,eg,ep,ev,re,r,rp,0)
			if chk==0 then return b1 or b2 end
			local sel=Duel.SelectEffect(tp,
				{b1,aux.Stringid(id,0)},
				{b2,aux.Stringid(id,1)})
			if sel==1 then
				if uniqueprop then e:SetProperty(uniqueprop) end
				e:SetCategory(uniquecat|CATEGORY_REMOVE)
				rmtg(e,tp,eg,ep,ev,re,r,rp,1,uniquetg,rmcount)
				e:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
					rmop(e,tp,eg,ep,ev,re,r,rp,uniqueop,rmcount)
				end)
			elseif sel==2 then
				e:SetCategory(CATEGORY_SPECIAL_SUMMON)
				e:SetProperty(0)
				sptg(e,tp,eg,ep,ev,re,r,rp,1)
				e:SetOperation(spop)
			else
				e:SetCategory(0)
				e:SetProperty(0)
				e:SetOperation(nil)
			end
		end
	end

	return function(c,id,uniquecat,uniquetg,uniqueop,rmcount,uniqueprop,uniquecode)
		uniquecat=uniquecat or 0
		rmcount=rmcount or 0
		local e1=Effect.CreateEffect(c)
		e1:SetType(EFFECT_TYPE_ACTIVATE)
		e1:SetCode(EVENT_FREE_CHAIN)
		e1:SetHintTiming(0,TIMINGS_CHECK_MONSTER+TIMING_END_PHASE)
		e1:SetCountLimit(1,id,EFFECT_COUNT_CODE_OATH)
		if uniquecode then
			-- have the unique effect as separate
			local e0=Effect.CreateEffect(c)
			e0:SetDescription(aux.Stringid(id,0))
			e0:SetCategory(uniquecat|CATEGORY_REMOVE)
			e0:SetType(EFFECT_TYPE_ACTIVATE)
			e0:SetCode(uniquecode)
			e0:SetCountLimit(1,id,EFFECT_COUNT_CODE_OATH)
			if uniqueprop then
				e0:SetProperty(uniqueprop)
			end
			e0:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
				if chkc then return uniquetg and uniquetg(e,tp,eg,ep,ev,re,r,rp,chk,chkc) end
				if chk==0 then return rmtg(e,tp,eg,ep,ev,re,r,rp,0,uniquetg,rmcount) end
				rmtg(e,tp,eg,ep,ev,re,r,rp,1,uniquetg,rmcount)
			end)
			e0:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
				rmop(e,tp,eg,ep,ev,re,r,rp,uniqueop,rmcount)
			end)
			-- complete the Special Summon effect
			e1:SetDescription(aux.Stringid(id,1))
			e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
			e1:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then return sptg(e,tp,eg,ep,ev,re,r,rp,chk) end
				Duel.Hint(HINT_OPSELECTED,1-tp,e:GetDescription())
				sptg(e,tp,eg,ep,ev,re,r,rp,chk)
			end)
			e1:SetOperation(spop)
			return e0,e1
		else
			e1:SetTarget(choicetg(id,uniquecat,uniquetg,uniqueop,rmcount,uniqueprop))
			return e1
		end
	end
end)()

Vernusylph={}
do
	local stringbase=9350312 -- use strings from "Flourishing Hils" so they don't need to be stored in every card

	local function spcostfilter(c)
		return (c:IsMonster() or c:IsSetCard(SET_VERNUSYLPH)) and c:IsDiscardable()
	end

	local function spcost(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return c:IsDiscardable() and Duel.IsExistingMatchingCard(spcostfilter,tp,LOCATION_HAND,0,1,c) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DISCARD)
		local g=Duel.SelectMatchingCard(tp,spcostfilter,tp,LOCATION_HAND,0,1,1,c)
		Duel.SendtoGrave(g+c,REASON_COST+REASON_DISCARD)
	end

	local function spfilter(c,e,tp,code)
		return c:IsAttribute(ATTRIBUTE_EARTH) and c:IsCanBeSpecialSummoned(e,0,tp,false,false) and not (code and c:IsCode(code))
	end

	local function spop(uniqueop,e,tp,eg,ep,ev,re,r,rp)
		local proceed,exemptID=uniqueop(e,tp,eg,ep,ev,re,r,rp)
		if proceed and Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and Duel.IsExistingMatchingCard(aux.NecroValleyFilter(spfilter),tp,LOCATION_GRAVE,0,1,nil,e,tp,exemptID)
			and Duel.SelectYesNo(tp,aux.Stringid(stringbase,1)) then
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
			local sg=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(spfilter),tp,LOCATION_GRAVE,0,1,1,nil,e,tp,exemptID)
			if #sg>0 then
				Duel.BreakEffect()
				Duel.SpecialSummon(sg,0,tp,tp,false,false,POS_FACEUP)
			end
		end
		-- Cannot activate monster effects, except EARTH monsters'
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetDescription(aux.Stringid(stringbase,2))
		e1:SetType(EFFECT_TYPE_FIELD)
		e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CLIENT_HINT)
		e1:SetCode(EFFECT_CANNOT_ACTIVATE)
		e1:SetTargetRange(1,0)
		e1:SetValue(function(e,re) return re:IsMonsterEffect() and re:GetHandler():IsAttributeExcept(ATTRIBUTE_EARTH) end)
		e1:SetReset(RESET_PHASE|PHASE_END)
		Duel.RegisterEffect(e1,tp)
	end


	--[[
		Creates an ignition Effect object for the "Vernusylph" effects that
		discard themselves and another card from the hand.
		Includes handling for "Vernusylph Corolla" cost replacement.

		Card c: the owner of the Effect
		int id: the card ID used for the HOPT restriction and strings
		int desc: the string ID of the effect description (will also be used for the limitcount code)
		int uniquecat: the category of the unique effect
		function uniquetg: the target function for the effect
		function uniqueop: the unique effect's operation function, excluding the special summoning and lingering restriction,
			the function must return true to proceed to the special summon,
			it can also return an optional passcode (int) which will be excluded from the special summon
	--]]

	function Vernusylph.CreateSpSummonEffect(c,id,desc,uniquecat,uniquetg,uniqueop)
		local e1=Effect.CreateEffect(c)
		e1:SetDescription(aux.Stringid(id,desc))
		e1:SetCategory(uniquecat|CATEGORY_SPECIAL_SUMMON)
		e1:SetType(EFFECT_TYPE_IGNITION)
		e1:SetRange(LOCATION_HAND)
		e1:SetCountLimit(1,{id,desc})
		e1:SetCost(Cost.Replaceable(spcost))
		e1:SetTarget(function(e,tp,eg,ep,ev,re,r,rp,chk)
			if chk==0 then return uniquetg(e,tp,eg,ep,ev,re,r,rp,chk) end
			uniquetg(e,tp,eg,ep,ev,re,r,rp,chk)
			Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_GRAVE)
		end)
		e1:SetOperation(function(...) spop(uniqueop,...) end)
		return e1
	end

	function Vernusylph.AddSpSummonEffect(c,...)
		c:RegisterEffect(Vernusylph.CreateSpSummonEffect(c,...))
	end
end

--[[
	Handles the additional destruction effect for
	"Welcome Labrynth" Normal Traps given by "Labrynth Labyrinth"
--]]
function Auxiliary.WelcomeLabrynthTrapDestroyOperation(e,tp)
	local c=e:GetHandler()
	local addeff=Duel.IsPlayerAffectedByEffect(tp,CARD_LABRYNTH_LABYRINTH)
	if not (addeff and addeff:CheckCountLimit(tp)
		and e:IsHasType(EFFECT_TYPE_ACTIVATE) and e:GetActiveType()==TYPE_TRAP
		and c:IsSetCard(SET_WELCOME_LABRYNTH) and not c:IsStatus(STATUS_ACT_FROM_HAND)
		and Duel.IsExistingMatchingCard(nil,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,1,c)
		and Duel.SelectYesNo(tp,aux.Stringid(CARD_LABRYNTH_LABYRINTH,1))) then return end
	addeff:UseCountLimit(tp)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DESTROY)
	local g=Duel.SelectMatchingCard(tp,nil,tp,LOCATION_ONFIELD,LOCATION_ONFIELD,1,1,c)
	if #g>0 then
		Duel.HintSelection(g,true)
		Duel.BreakEffect()
		Duel.Destroy(g,REASON_EFFECT)
	end
end

-- checks if `c` can be used as cost by `tp` for "Rikka" cards that tribute Plant monsters
function Card.IsRikkaReleasable(c,tp)
	return c:IsRace(RACE_PLANT) or (c:IsControler(1-tp) and c:IsHasEffect(CARD_RIKKA_KONKON))
end


Arcana={}
-- checks if the player is affected by the effect of light barrier, in which case it doens't perform the coin toss
-- but lets the player choose, otherwise it performs a normal coin toss
function Arcana.TossCoin(c,tp)
	if not Duel.IsPlayerAffectedByEffect(tp,CARD_LIGHT_BARRIER) then return Duel.TossCoin(tp,1) end
	local op=Duel.SelectOption(tp,aux.GetCoinEffectHintString(COIN_HEADS),aux.GetCoinEffectHintString(COIN_TAILS))
	if op==0 then return COIN_HEADS end
	return COIN_TAILS
end
function Arcana.RegisterCoinResult(c,coin)
	c:RegisterFlagEffect(CARD_REVERSAL_OF_FATE,RESET_EVENT+RESETS_STANDARD,EFFECT_FLAG_CLIENT_HINT,1,coin,aux.GetCoinEffectHintString(coin))
end
function Arcana.GetCoinResult(c)
	return c:GetFlagEffectLabel(CARD_REVERSAL_OF_FATE)
end
function Arcana.SetCoinResult(c,coin)
	return c:SetFlagEffectLabel(CARD_REVERSAL_OF_FATE,coin)
end

Infernoid={}
local InfernoidInt={}
function InfernoidInt.spfilter(c)
	return c:IsSetCard(SET_INFERNOID) and c:IsMonster() and c:IsAbleToRemoveAsCost()
end
function InfernoidInt.getLocations(c,tp)
	local locations=LOCATION_HAND
	if Duel.IsPlayerAffectedByEffect(tp,69832741) then
		locations=locations|LOCATION_MZONE
	elseif c:IsHasEffect(34822850) then
		locations=locations|LOCATION_GRAVE|LOCATION_MZONE
	else
		locations=locations|LOCATION_GRAVE
	end
	return locations
end
function InfernoidInt.summonCondition(monstersToBanish)
	return function(e,c)
		if c==nil then return true end
		local tp=c:GetControler()
		local sum=Duel.GetMatchingGroup(aux.FaceupFilter(Card.IsType,TYPE_EFFECT),tp,LOCATION_MZONE,0,nil):GetSum(function(c)
			return c:IsType(TYPE_XYZ) and c:GetRank() or c:GetLevel()
		end)
		if sum>8 then return false end
		local locations=InfernoidInt.getLocations(c,tp)
		if (locations&LOCATION_MZONE)==0 then
			local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
			return ft>0 and Duel.IsExistingMatchingCard(InfernoidInt.spfilter,tp,locations,0,monstersToBanish,c)
		else
			return aux.SelectUnselectGroup(Duel.GetMatchingGroup(InfernoidInt.spfilter,tp,locations,0,c),e,tp,monstersToBanish,monstersToBanish,aux.ChkfMMZ(1),0)
		end
	end
end
function InfernoidInt.summonTarget(monstersToBanish)
	return function(e,tp,eg,ep,ev,re,r,rp,c)
		local c=e:GetHandler()
		local locations=InfernoidInt.getLocations(c,tp)
		local mg=Duel.GetMatchingGroup(InfernoidInt.spfilter,tp,locations,0,c)
		local g=aux.SelectUnselectGroup(mg,e,tp,monstersToBanish,monstersToBanish,aux.ChkfMMZ(1),1,tp,HINTMSG_REMOVE,nil,nil,true)
		if #g>0 then
			g:KeepAlive()
			e:SetLabelObject(g)
			return true
		end
		return false
	end
end
function InfernoidInt.summonOperation(e,tp,eg,ep,ev,re,r,rp,c)
	local g=e:GetLabelObject()
	if not g then return end
	Duel.Remove(g,POS_FACEUP,REASON_COST)
	g:DeleteGroup()
end
function Infernoid.RegisterSummonProcedure(c,monstersToBanish)
	--special summon condition
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_SPSUMMON_CONDITION)
	e1:SetValue(aux.FALSE)
	c:RegisterEffect(e1)
	--special summon
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_SPSUMMON_PROC)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e2:SetRange(monstersToBanish>1 and (LOCATION_HAND|LOCATION_GRAVE) or LOCATION_HAND)
	e2:SetCondition(InfernoidInt.summonCondition(monstersToBanish))
	e2:SetTarget(InfernoidInt.summonTarget(monstersToBanish))
	e2:SetOperation(InfernoidInt.summonOperation)
	c:RegisterEffect(e2)
end

DragonRuler={}
do
	local function discard_with_other_cost(filter)
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			local c=e:GetHandler()
			if chk==0 then return Duel.IsExistingMatchingCard(filter,tp,LOCATION_HAND,0,1,c) end
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_DISCARD)
			local g=Duel.SelectMatchingCard(tp,filter,tp,LOCATION_HAND,0,1,1,c)
			Duel.SendtoGrave(g+c,REASON_COST|REASON_DISCARD)
			return false
		end
	end
	--For Level 7 monsters (can only discard to GY, and does not allow Dragons)
	function DragonRuler.SelfDiscardToGraveCost(attr)
		local function other_discard_to_grave_filter(c)
			return c:IsAttribute(attr) and c:IsDiscardable() and c:IsAbleToGraveAsCost()
		end
		return Cost.AND(discard_with_other_cost(other_discard_to_grave_filter),Cost.SelfDiscardToGrave)
	end
	--For lower Level monsters (not limited to discarding to GY, and allows Dragons)
	function DragonRuler.SelfDiscardCost(attr)
		local function other_discard_filter(c)
			return (c:IsAttribute(attr) or c:IsRace(RACE_DRAGON)) and c:IsDiscardable()
		end
		return Cost.AND(discard_with_other_cost(other_discard_filter),Cost.SelfDiscard)
	end
end

end

EDO_LIBS["chain.lua"]=function() local _ENV=EDO_ENV
Chain={}

local CARD_PROPERTIES = {
	"Code",
	"Controler",
	"Location",
	"Sequence",
	"Position",
	"Type",
	"Level",
	"Rank",
	"Scale",
	"Link",
	"Attribute",
	"Race",
	"Attack",
	"Defense",
	"SummonLocation",
	"SummonType",
	"SetCard"
}

local function get_all_current_properties(c)
	local t={}
	for _,prop in ipairs(CARD_PROPERTIES) do
		local fn=Card["Get"..prop]
		if prop=="Code" or prop=="SetCard" then
			t[prop]={fn(c)}
		else
			t[prop]=fn(c)
		end
	end
	return t
end

--[[
	A mechanism for saving any amount of custom values that are strictly associated to a specific Chain Link.
--]]

local data_table={}

local function register_data_reset_effect()
	-- clear data table at the end of chain resolution
	local data_reset=Effect.GlobalEffect()
	data_reset:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	data_reset:SetCode(EVENT_CHAIN_END)
	data_reset:SetCountLimit(1)
	data_reset:SetOperation(function() data_table={} end)
	Duel.RegisterEffect(data_reset,0)
end

local shared_data_key={} -- dummy table to be used as a unique key

function Chain.Data(ch,key)
	local current_link=Chain.GetCurrentLink()
	if current_link==0 then
		return error("Attempted to access Chain Data table while there is currently no Chain",2)
	elseif ch and ch>current_link then
		return error("Attempted to access Chain Link higher than current Chain",2)
	end

	if not ch or ch==0 then ch=current_link end

	local cid=Chain.GetID(ch)
	local chain_link_data=data_table[cid] or {}
	data_table[cid]=chain_link_data

	-- if no key is supplied, use the default key to access shared data table
	key=key or shared_data_key

	chain_link_data[key]=chain_link_data[key] or {}
	return chain_link_data[key]
end

function Effect.GetChainData(e,ch)
	return Chain.Data(ch,e)
end

--[[
	Duel.GetChainInfo split into individual functions.
--]]

local function chaininfo_fn(info)
	return function(ch)
		return Duel.GetChainInfo(ch or 0,info)
	end
end

Chain.GetTargetCards   = chaininfo_fn(CHAININFO_TARGET_CARDS)
Chain.GetTargetPlayer  = chaininfo_fn(CHAININFO_TARGET_PLAYER)
Chain.GetTargetParam   = chaininfo_fn(CHAININFO_TARGET_PARAM)
Chain.GetDisableReason = chaininfo_fn(CHAININFO_DISABLE_REASON)
Chain.GetDisablePlayer = chaininfo_fn(CHAININFO_DISABLE_PLAYER)
Chain.GetID            = chaininfo_fn(CHAININFO_CHAIN_ID)

Chain.GetTriggeringEffect           = chaininfo_fn(CHAININFO_TRIGGERING_EFFECT)
Chain.GetTriggeringPlayer           = chaininfo_fn(CHAININFO_TRIGGERING_PLAYER)
Chain.GetTriggeringControler        = chaininfo_fn(CHAININFO_TRIGGERING_CONTROLER)
Chain.GetTriggeringLocation         = chaininfo_fn(CHAININFO_TRIGGERING_LOCATION)
Chain.GetTriggeringLocationSymbolic = chaininfo_fn(CHAININFO_TRIGGERING_LOCATION_SYMBOLIC)
Chain.GetTriggeringSequence         = chaininfo_fn(CHAININFO_TRIGGERING_SEQUENCE)
Chain.GetTriggeringSequenceSymbolic = chaininfo_fn(CHAININFO_TRIGGERING_SEQUENCE_SYMBOLIC)
Chain.GetTriggeringPosition         = chaininfo_fn(CHAININFO_TRIGGERING_POSITION)
Chain.GetTriggeringType             = chaininfo_fn(CHAININFO_TRIGGERING_TYPE)
Chain.GetTriggeringLevel            = chaininfo_fn(CHAININFO_TRIGGERING_LEVEL)
Chain.GetTriggeringRank             = chaininfo_fn(CHAININFO_TRIGGERING_RANK)
Chain.GetTriggeringScale            = chaininfo_fn(CHAININFO_TRIGGERING_LSCALE) --assume Left and Right Scales are the same
Chain.GetTriggeringLink             = chaininfo_fn(CHAININFO_TRIGGERING_LINK)
Chain.GetTriggeringAttribute        = chaininfo_fn(CHAININFO_TRIGGERING_ATTRIBUTE)
Chain.GetTriggeringRace             = chaininfo_fn(CHAININFO_TRIGGERING_RACE)
Chain.GetTriggeringATK              = chaininfo_fn(CHAININFO_TRIGGERING_ATTACK)
Chain.GetTriggeringDEF              = chaininfo_fn(CHAININFO_TRIGGERING_DEFENSE)
Chain.GetTriggeringStatus           = chaininfo_fn(CHAININFO_TRIGGERING_STATUS)
Chain.GetTriggeringSummonLocation   = chaininfo_fn(CHAININFO_TRIGGERING_SUMMON_LOCATION)
Chain.GetTriggeringSummonType       = chaininfo_fn(CHAININFO_TRIGGERING_SUMMON_TYPE)
Chain.GetTriggeringSetcode          = chaininfo_fn(CHAININFO_TRIGGERING_SETCODES)

Chain.IsTriggeringCardProperlySummoned = chaininfo_fn(CHAININFO_TRIGGERING_SUMMON_PROC_COMPLETE)

function Chain.GetTriggeringCode(ch)
	return Duel.GetChainInfo(ch or 0,CHAININFO_TRIGGERING_CODE,CHAININFO_TRIGGERING_CODE2)
end

function Chain.GetTriggeringSetcode(ch)
	local trig_setcodes=Duel.GetChainInfo(ch or 0,CHAININFO_TRIGGERING_SETCODES)
	if trig_setcodes==nil then return nil end
	return table.unpack(trig_setcodes)
end

local function get_all_triggering_properties(ch)
	local t={}
	for _,prop in ipairs(CARD_PROPERTIES) do
		local fn=Chain["GetTriggering"..prop]
		if prop=="Code" or prop=="SetCard" then
			t[prop]={fn(ch)}
		else
			t[prop]=fn(ch)
		end
	end
	return t
end

--[[
	Boolean check versions for the above ChainInfo functions.
--]]

local function return_equals(fn)
	return function(ch,val)
		local res=fn(ch)
		if res==nil then return nil end
		return res==val
	end
end

local function return_has_common_bits(fn)
	return function(ch,val)
		local res=fn(ch)
		if res==nil then return nil end
		return (res&val)>0
	end
end

local function return_equals_any(fn)
	return function(ch,...)
		local res=fn(ch)
		if res==nil then return nil end
		for _,val in ipairs({...}) do
			if res==val then return true end
		end
		return false
	end
end

Chain.IsDisablePlayer            = return_equals          (Chain.GetDisablePlayer)
Chain.IsTriggeringEffect         = return_equals          (Chain.GetTriggeringEffect)
Chain.IsTriggeringPlayer         = return_equals          (Chain.GetTriggeringPlayer)
Chain.IsTriggeringControler      = return_equals          (Chain.GetTriggeringControler)
Chain.IsTriggeringSequence       = return_equals_any      (Chain.GetTriggeringSequence)
Chain.IsTriggeringPosition       = return_has_common_bits (Chain.GetTriggeringPosition)
Chain.IsTriggeringType           = return_has_common_bits (Chain.GetTriggeringType)
Chain.IsTriggeringLevel          = return_equals_any      (Chain.GetTriggeringLevel)
Chain.IsTriggeringRank           = return_equals_any      (Chain.GetTriggeringRank)
Chain.IsTriggeringScale          = return_equals_any      (Chain.GetTriggeringScale)
Chain.IsTriggeringLink           = return_equals_any      (Chain.GetTriggeringLink)
Chain.IsTriggeringAttribute      = return_has_common_bits (Chain.GetTriggeringAttribute)
Chain.IsTriggeringRace           = return_has_common_bits (Chain.GetTriggeringRace)
Chain.IsTriggeringATK            = return_equals_any      (Chain.GetTriggeringATK)
Chain.IsTriggeringDEF            = return_equals_any      (Chain.GetTriggeringDEF)
Chain.IsTriggeringStatus         = return_has_common_bits (Chain.GetTriggeringStatus)
Chain.IsTriggeringSummonLocation = return_has_common_bits (Chain.GetTriggeringSummonLocation)
Chain.IsTriggeringSummonType     = return_has_common_bits (Chain.GetTriggeringSummonType)

local function code_check(codes,...)
	if codes==nil then return nil end
	for _,code in ipairs({...}) do
		if code==codes[1] or code==codes[2] then return true end
	end
	return false
end

function Chain.IsTriggeringCode(ch,...)
	local trig_code_1,trig_code_2=Chain.GetTriggeringCode(ch)
	if trig_code_1==nil then return nil end
	return code_check({trig_code_1,trig_code_2},...)
end

--integrates symbolic locations to be consistent with Card.IsLocation
Chain.IsTriggeringLocation = aux.OR(
	return_has_common_bits(Chain.GetTriggeringLocation),
	return_has_common_bits(Chain.GetTriggeringLocationSymbolic)
)

local function setcode_check(setcodes_to_match,setcodes)
	if setcodes_to_match==nil then return nil end
	if type(setcodes)=="number" then setcodes={setcodes} end
	for _,sa in ipairs(setcodes_to_match) do
		for _,sb in ipairs(setcodes) do
			if (sa&0xfff)==(sb&0xfff) and (sa&sb)==sb then return true end
		end
	end
	return false
end

function Chain.IsTriggeringSetcode(ch,setcodes)
	--should not use Chain.GetTriggeringSetcode here because it unpacks the table (to be consistent with Card.GetSetCard),
	--making it impossible to tell if there is no triggering property, or the card just happened to not have setcodes
	local trig_setcodes=Duel.GetChainInfo(ch or 0,CHAININFO_TRIGGERING_SETCODES)
	if trig_setcodes==nil then return nil end
	return setcode_check(trig_setcodes,setcodes)
end

function Chain.IsTriggeringRaceExcept(ch,race)
	return Chain.IsTriggeringRace(ch,RACE_ALL&~race)
end

function Chain.IsTriggeringAttributeExcept(ch,attr)
	return Chain.IsTriggeringAttribute(ch,ATTRIBUTE_ALL&~attr)
end

function Chain.IsTriggeringCompositeType(ch,typ)
	local trig_typ=Chain.GetTriggeringType(ch)
	if trig_typ==nil then return nil end
	return (trig_typ&typ)==typ
end

Chain.IsTriggeringExactType = return_equals(Chain.GetTriggeringType)

Chain.GetTriggeringAttack           = Chain.GetTriggeringATK
Chain.GetTriggeringDefense          = Chain.GetTriggeringDEF
Chain.GetTriggeringSetCard          = Chain.GetTriggeringSetcode
Chain.IsTriggeringAttack            = Chain.IsTriggeringATK
Chain.IsTriggeringDefense           = Chain.IsTriggeringDEF
Chain.IsTriggeringSetCard           = Chain.IsTriggeringSetcode

--[[
	Storing card properties at the start of effect resolution.
--]]

local function register_resolving_props_effect()
	-- store the resolving card's properties
	local store_resolving_props=Effect.GlobalEffect()
	store_resolving_props:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	store_resolving_props:SetCode(EVENT_CHAIN_SOLVING)
	store_resolving_props:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
		local rc=re:GetHandler()
		if rc:IsRelateToEffect(re) then
			Chain.Data().resolving_properties=get_all_current_properties(rc)
		end
	end)
	Duel.RegisterEffect(store_resolving_props,0)
end

local function get_all_resolving_properties(ch)
	return Chain.Data(ch).resolving_properties
end

local resolving_fns={}

for _,prop in ipairs(CARD_PROPERTIES) do
	resolving_fns["Get"..prop] = function(ch)
		local res_props=Chain.Data(ch).resolving_properties
		if not res_props then return end
		if prop=="Code" or prop=="SetCard" then
			return table.unpack(res_props[prop])
		end
		return res_props[prop]
	end
end

resolving_fns.IsControler      = return_equals          (resolving_fns.GetControler)
resolving_fns.IsSequence       = return_equals_any      (resolving_fns.GetSequence)
resolving_fns.IsPosition       = return_has_common_bits (resolving_fns.GetPosition)
resolving_fns.IsType           = return_has_common_bits (resolving_fns.GetType)
resolving_fns.IsLevel          = return_equals_any      (resolving_fns.GetLevel)
resolving_fns.IsRank           = return_equals_any      (resolving_fns.GetRank)
resolving_fns.IsScale          = return_equals_any      (resolving_fns.GetScale)
resolving_fns.IsLink           = return_equals_any      (resolving_fns.GetLink)
resolving_fns.IsAttribute      = return_has_common_bits (resolving_fns.GetAttribute)
resolving_fns.IsRace           = return_has_common_bits (resolving_fns.GetRace)
resolving_fns.IsAttack         = return_equals_any      (resolving_fns.GetAttack)
resolving_fns.IsDefense        = return_equals_any      (resolving_fns.GetDefense)
resolving_fns.IsStatus         = return_has_common_bits (resolving_fns.GetStatus)
resolving_fns.IsSummonLocation = return_has_common_bits (resolving_fns.GetSummonLocation)
resolving_fns.IsSummonType     = return_has_common_bits (resolving_fns.GetSummonType)

function resolving_fns.IsCode(ch,...)
	local res_props=Chain.Data(ch).resolving_properties
	if res_props==nil then return nil end
	return code_check(res_props.Code,...)
end

function resolving_fns.IsSetCard(ch,setcodes)
	local res_props=Chain.Data(ch).resolving_properties
	if res_props==nil then return nil end
	return setcode_check(res_props.SetCard,setcodes)
end

--[[
	Table and functions for storing/checking the properties of a card at the time it registers an effect.
	Needs to be defined here to make them visible to the functions that need them.
	(The actual tracking logic is implemented further below, since it relies on a function that is defined later)
--]]

local registering_properties={}

local function get_all_registering_properties(e)
	return registering_properties[tostring(e)]
end

local registering_fns={}

for _,prop in ipairs(CARD_PROPERTIES) do
	registering_fns["Get"..prop] = function(e)
		local reg_props=registering_properties[tostring(e)]
		if prop=="Code" or prop=="SetCard" then
			return table.unpack(reg_props[prop])
		end
		return reg_props[prop]
	end
end

registering_fns.IsControler      = return_equals          (registering_fns.GetControler)
registering_fns.IsSequence       = return_equals_any      (registering_fns.GetSequence)
registering_fns.IsPosition       = return_has_common_bits (registering_fns.GetPosition)
registering_fns.IsType           = return_has_common_bits (registering_fns.GetType)
registering_fns.IsLevel          = return_equals_any      (registering_fns.GetLevel)
registering_fns.IsRank           = return_equals_any      (registering_fns.GetRank)
registering_fns.IsScale          = return_equals_any      (registering_fns.GetScale)
registering_fns.IsLink           = return_equals_any      (registering_fns.GetLink)
registering_fns.IsAttribute      = return_has_common_bits (registering_fns.GetAttribute)
registering_fns.IsRace           = return_has_common_bits (registering_fns.GetRace)
registering_fns.IsAttack         = return_equals_any      (registering_fns.GetAttack)
registering_fns.IsDefense        = return_equals_any      (registering_fns.GetDefense)
registering_fns.IsStatus         = return_has_common_bits (registering_fns.GetStatus)
registering_fns.IsSummonLocation = return_has_common_bits (registering_fns.GetSummonLocation)
registering_fns.IsSummonType     = return_has_common_bits (registering_fns.GetSummonType)

function registering_fns.IsCode(e,...)
	local reg_props=registering_properties[tostring(e)]
	if reg_props==nil then return nil end
	return code_check(reg_props.Code,...)
end

function registering_fns.IsSetCard(e,setcodes)
	local reg_props=registering_properties[tostring(e)]
	if reg_props==nil then return nil end
	return setcode_check(reg_props.SetCard,setcodes)
end

--[[
	Dynamic chain properties:
		* Current properties if the card is still the same copy and face-up.
		* Resolving properties if the card was still the same copy at the start of resolution but no longer is.
		* Triggering properties if the card was no longer the same copy at the start of resolution.
		* Registering Properties if the effect is a Duel effect.
--]]

local function chain_prop(mode)
	return function(prop)
		local triggering_fn = Chain[mode.."Triggering"..prop] or get_all_triggering_properties
		local resolving_fn = resolving_fns[mode..prop] or get_all_resolving_properties
		local registering_fn = registering_fns[mode..prop] or get_all_registering_properties
		return function(ch,...)
			if Chain.GetCurrentLink()==0 then return end
			local eff=Chain.GetTriggeringEffect(ch)

			if eff:IsHasProperty(EFFECT_FLAG_FIELD_ONLY) then
				return registering_fn(eff,...)
			end

			local ec=eff:GetHandler()
			if ec:IsRelateToEffect(eff) and ec:IsFaceup() then
				--retrieve current_fn as late as possible, since it could be overwritten in other utility files
				local current_fn = Card[mode..prop] or get_all_current_properties
				return current_fn(ec,...)
			end

			local res=resolving_fn(ch,...)
			if res~=nil then return res end
			return triggering_fn(ch,...)
		end
	end
end

local get_chain_prop = chain_prop("Get")
local get_all_chain_properties = get_chain_prop("")

Chain.GetCode           = get_chain_prop("Code")
Chain.GetControler      = get_chain_prop("Controler")
Chain.GetLocation       = get_chain_prop("Location")
Chain.GetSequence       = get_chain_prop("Sequence")
Chain.GetPosition       = get_chain_prop("Position")
Chain.GetType           = get_chain_prop("Type")
Chain.GetLevel          = get_chain_prop("Level")
Chain.GetRank           = get_chain_prop("Rank")
Chain.GetScale          = get_chain_prop("Scale")
Chain.GetLink           = get_chain_prop("Link")
Chain.GetAttribute      = get_chain_prop("Attribute")
Chain.GetRace           = get_chain_prop("Race")
Chain.GetATK            = get_chain_prop("Attack")
Chain.GetDEF            = get_chain_prop("Defense")
Chain.GetSummonLocation = get_chain_prop("SummonLocation")
Chain.GetSummonType     = get_chain_prop("SummonType")
Chain.GetSetcode        = get_chain_prop("SetCard")

local is_chain_prop = chain_prop("Is")

Chain.IsCode           = is_chain_prop("Code")
Chain.IsControler      = is_chain_prop("Controler")
Chain.IsLocation       = is_chain_prop("Location")
Chain.IsSequence       = is_chain_prop("Sequence")
Chain.IsPosition       = is_chain_prop("Position")
Chain.IsType           = is_chain_prop("Type")
Chain.IsLevel          = is_chain_prop("Level")
Chain.IsRank           = is_chain_prop("Rank")
Chain.IsScale          = is_chain_prop("Scale")
Chain.IsLink           = is_chain_prop("Link")
Chain.IsAttribute      = is_chain_prop("Attribute")
Chain.IsRace           = is_chain_prop("Race")
Chain.IsATK            = is_chain_prop("Attack")
Chain.IsDEF            = is_chain_prop("Defense")
Chain.IsSummonLocation = is_chain_prop("SummonLocation")
Chain.IsSummonType     = is_chain_prop("SummonType")
Chain.IsSetcode        = is_chain_prop("SetCard")

function Chain.IsRaceExcept(ch,race)
	return Chain.IsRace(ch,RACE_ALL&~race)
end

function Chain.IsAttributeExcept(ch,attr)
	return Chain.IsAttribute(ch,ATTRIBUTE_ALL&~attr)
end

function Chain.IsCompositeType(ch,typ)
	local ch_typ=Chain.GetType(ch)
	if ch_typ==nil then return nil end
	return (ch_typ&typ)==typ
end

Chain.IsExactType = return_equals(Chain.GetType)

Chain.GetAttack           = Chain.GetATK
Chain.GetDefense          = Chain.GetDEF
Chain.GetSetCard          = Chain.GetSetcode
Chain.IsAttack            = Chain.IsATK
Chain.IsDefense           = Chain.IsDEF
Chain.IsSetCard           = Chain.IsSetcode

--[[
	Dynamic effect properties:
		* Registering properties if it's a Duel effect.
		* Dynamic Chain properties as defined above if it's an activated effect that is currently triggering/resolving.
		* Current properties if it's a non-activated effect.
		* Can later add implementation for continuous effects that apply at specific timings
			(needs tracking card properties when the effect starts applying)
--]]

local function effect_card_prop(mode)
	return function(prop)
		local registering_fn = registering_fns[mode..prop] or get_all_registering_properties
		local chain_fn = Chain[mode..prop] or get_all_chain_properties
		return function(e,...)
			if e:IsHasProperty(EFFECT_FLAG_FIELD_ONLY) then
				if e:IsGlobalEffect() then
					return (mode=="Is") and false or nil
				end
				return registering_fn(e,...)
			end
			--retrieve current_fn as late as possible, since it could be overwritten in other utility files
			local current_fn = Card[mode..prop] or get_all_current_properties
			if not e:IsActivated() then
				return current_fn(e:GetOwner(),...)
			end
			if Chain.IsTriggeringEffect(0,e) then
				return chain_fn(0,...)
			end
			--default to current properties
			return current_fn(e:GetOwner(),...)
		end
	end
end

local effect_get_card_prop = effect_card_prop("Get")
local effect_get_all_card_props = effect_get_card_prop("")

Effect.GetCardCode           = effect_get_card_prop("Code")
Effect.GetCardControler      = effect_get_card_prop("Controler")
Effect.GetCardLocation       = effect_get_card_prop("Location")
Effect.GetCardSequence       = effect_get_card_prop("Sequence")
Effect.GetCardPosition       = effect_get_card_prop("Position")
Effect.GetCardType           = effect_get_card_prop("Type")
Effect.GetCardLevel          = effect_get_card_prop("Level")
Effect.GetCardRank           = effect_get_card_prop("Rank")
Effect.GetCardScale          = effect_get_card_prop("Scale")
Effect.GetCardLink           = effect_get_card_prop("Link")
Effect.GetCardAttribute      = effect_get_card_prop("Attribute")
Effect.GetCardRace           = effect_get_card_prop("Race")
Effect.GetCardATK            = effect_get_card_prop("Attack")
Effect.GetCardDEF            = effect_get_card_prop("Defense")
Effect.GetCardSummonLocation = effect_get_card_prop("SummonLocation")
Effect.GetCardSummonType     = effect_get_card_prop("SummonType")
Effect.GetCardSetcode        = effect_get_card_prop("SetCard")

local effect_is_card_prop = effect_card_prop("Is")

Effect.IsCardCode           = effect_is_card_prop("Code")
Effect.IsCardControler      = effect_is_card_prop("Controler")
Effect.IsCardLocation       = effect_is_card_prop("Location")
Effect.IsCardSequence       = effect_is_card_prop("Sequence")
Effect.IsCardPosition       = effect_is_card_prop("Position")
Effect.IsCardType           = effect_is_card_prop("Type")
Effect.IsCardLevel          = effect_is_card_prop("Level")
Effect.IsCardRank           = effect_is_card_prop("Rank")
Effect.IsCardScale          = effect_is_card_prop("Scale")
Effect.IsCardLink           = effect_is_card_prop("Link")
Effect.IsCardAttribute      = effect_is_card_prop("Attribute")
Effect.IsCardRace           = effect_is_card_prop("Race")
Effect.IsCardATK            = effect_is_card_prop("Attack")
Effect.IsCardDEF            = effect_is_card_prop("Defense")
Effect.IsCardSummonLocation = effect_is_card_prop("SummonLocation")
Effect.IsCardSummonType     = effect_is_card_prop("SummonType")
Effect.IsCardSetcode        = effect_is_card_prop("SetCard")

function Effect.IsCardRaceExcept(e,race)
	return e:IsCardRace(RACE_ALL&~race)
end

function Effect.IsCardAttributeExcept(e,attr)
	return e:IsCardAttribute(ATTRIBUTE_ALL&~attr)
end

function Effect.IsCardCompositeType(e,typ)
	return (e:GetCardType()&typ)==typ
end

function Effect.IsCardExactType(e,typ)
	return e:GetCardType()==typ
end

Effect.GetCardAttack  = Effect.GetCardATK
Effect.GetCardDefense = Effect.GetCardDEF
Effect.GetCardSetCard = Effect.GetCardSetcode
Effect.IsCardAttack   = Effect.IsCardATK
Effect.IsCardDefense  = Effect.IsCardDEF
Effect.IsCardSetCard  = Effect.IsCardSetcode

--[[
	Tracking implementation for storing properties of a card at the time it registers an effect.
	Needs to be defined here to since it needs `effect_get_all_card_props` to be defined first.
--]]

do
	local oldfunc=Duel.RegisterEffect
	function Duel.RegisterEffect(e,player,...)
		local registering_effect=Duel.GetReasonEffect()
		if registering_effect and not e:IsGlobalEffect() then
			registering_properties[tostring(e)]=effect_get_all_card_props(registering_effect)
		end
		oldfunc(e,player,...)
	  end
end


--[[
	Aliases for existing chain-related functions.
	These should eventually become the main names.
--]]

Chain.ChangeOperation	 = Duel.ChangeChainOperation
Chain.CanTarget			 = Duel.CheckChainTarget
Chain.HasUniqueCardNames = Duel.CheckChainUniqueness
Chain.GetCurrentLink	 = Duel.GetCurrentChain
Chain.IsDisablable		 = Duel.IsChainDisablable
Chain.IsNegatable		 = Duel.IsChainNegatable
Chain.IsResolving		 = Duel.IsChainSolving
Chain.SetLimit			 = Duel.SetChainLimit
Chain.SetLimitTillEnd	 = Duel.SetChainLimitTillChainEnd

--[[
	Prevent Debug.ReloadFieldBegin from resetting registered global effects.
--]]

do
	local old=Debug.ReloadFieldBegin
	function Debug.ReloadFieldBegin(...)
		old(...)
		register_data_reset_effect()
		register_resolving_props_effect()
	end
end

end

EDO_LIBS["constant.lua"]=function() local _ENV=EDO_ENV
--Locations
LOCATION_DECK    = 0x1
LOCATION_HAND    = 0x2
LOCATION_MZONE   = 0x4
LOCATION_SZONE   = 0x8
LOCATION_GRAVE   = 0x10
LOCATION_REMOVED = 0x20
LOCATION_EXTRA   = 0x40
LOCATION_OVERLAY = 0x80
LOCATION_ONFIELD = LOCATION_MZONE|LOCATION_SZONE
LOCATION_PUBLIC  = LOCATION_ONFIELD|LOCATION_GRAVE|LOCATION_REMOVED
LOCATION_ALL     = 0x3ff
--Symbolic locations
--Usable for functions expecting a location and also in SetRange (not for trigger effects)
LOCATION_FZONE  = 0x100
LOCATION_PZONE  = 0x200
LOCATION_STZONE = 0x400
LOCATION_MMZONE = 0x800
LOCATION_EMZONE = 0x1000
--Locations used for redirecting
LOCATION_DECKBOT = 0x10001
LOCATION_DECKSHF = 0x20001
--Constants used to filter monster zones
ZONE_CENTER_MMZ = 0x4
ZONES_MMZ       = 0x1f
ZONES_EMZ       = 0x60
--Sequences used for SendtoDeck
SEQ_DECKTOP     = 0
SEQ_DECKBOTTOM  = 1
SEQ_DECKSHUFFLE = 2
--Values for coin results
COIN_HEADS = 1
COIN_TAILS = 0
--Positions
POS_FACEUP_ATTACK    = 0x1
POS_FACEDOWN_ATTACK  = 0x2
POS_FACEUP_DEFENSE   = 0x4
POS_FACEDOWN_DEFENSE = 0x8
POS_FACEUP           = 0x5
POS_FACEDOWN         = 0xa
POS_ATTACK           = 0x3
POS_DEFENSE          = 0xc
NO_FLIP_EFFECT       = 0x10000
--Types of cards
TYPE_MONSTER     = 0x1
TYPE_SPELL       = 0x2
TYPE_TRAP        = 0x4
TYPE_NORMAL      = 0x10
TYPE_EFFECT      = 0x20
TYPE_FUSION      = 0x40
TYPE_RITUAL      = 0x80
TYPE_TRAPMONSTER = 0x100
TYPE_SPIRIT      = 0x200
TYPE_UNION       = 0x400
TYPE_GEMINI      = 0x800
TYPE_TUNER       = 0x1000
TYPE_SYNCHRO     = 0x2000
TYPE_TOKEN       = 0x4000
TYPE_MAXIMUM     = 0x8000
TYPE_QUICKPLAY   = 0x10000
TYPE_CONTINUOUS  = 0x20000
TYPE_EQUIP       = 0x40000
TYPE_FIELD       = 0x80000
TYPE_COUNTER     = 0x100000
TYPE_FLIP        = 0x200000
TYPE_TOON        = 0x400000
TYPE_XYZ         = 0x800000
TYPE_PENDULUM    = 0x1000000
TYPE_SPSUMMON    = 0x2000000
TYPE_LINK        = 0x4000000
TYPE_SKILL       = 0x8000000
TYPE_ACTION      = 0x10000000
TYPE_PLUS        = 0x20000000
TYPE_MINUS       = 0x40000000
TYPE_ARMOR       = 0x80000000
TYPES_TOKEN      = TYPE_MONSTER|TYPE_NORMAL|TYPE_TOKEN
TYPE_EXTRA       = TYPE_FUSION|TYPE_SYNCHRO|TYPE_XYZ|TYPE_LINK
TYPE_PLUSMINUS   = TYPE_PLUS|TYPE_MINUS
--Attributes of monsters
ATTRIBUTE_EARTH  = 0x1
ATTRIBUTE_WATER  = 0x2
ATTRIBUTE_FIRE   = 0x4
ATTRIBUTE_WIND   = 0x8
ATTRIBUTE_LIGHT  = 0x10
ATTRIBUTE_DARK   = 0x20
ATTRIBUTE_DIVINE = 0x40
ATTRIBUTE_ALL    = ATTRIBUTE_EARTH|ATTRIBUTE_WATER|ATTRIBUTE_FIRE|ATTRIBUTE_WIND|ATTRIBUTE_LIGHT|ATTRIBUTE_DARK|ATTRIBUTE_DIVINE
--Races, officially called Types
RACE_ALL              = 0x3ffffff --Official races, from RACE_WARRIOR to RACE_ILLUSION
RACE_WARRIOR          = 0x1
RACE_SPELLCASTER      = 0x2
RACE_FAIRY            = 0x4
RACE_FIEND            = 0x8
RACE_ZOMBIE           = 0x10
RACE_MACHINE          = 0x20
RACE_AQUA             = 0x40
RACE_PYRO             = 0x80
RACE_ROCK             = 0x100
RACE_WINGEDBEAST      = 0x200
RACE_PLANT            = 0x400
RACE_INSECT           = 0x800
RACE_THUNDER          = 0x1000
RACE_DRAGON           = 0x2000
RACE_BEAST            = 0x4000
RACE_BEASTWARRIOR     = 0x8000
RACE_DINOSAUR         = 0x10000
RACE_FISH             = 0x20000
RACE_SEASERPENT       = 0x40000
RACE_REPTILE          = 0x80000
RACE_PSYCHIC          = 0x100000
RACE_DIVINE           = 0x200000
RACE_CREATORGOD       = 0x400000
RACE_WYRM             = 0x800000
RACE_CYBERSE          = 0x1000000
RACE_ILLUSION         = 0x2000000
RACE_CYBORG           = 0x4000000
RACE_MAGICALKNIGHT    = 0x8000000
RACE_HIGHDRAGON       = 0x10000000
RACE_OMEGAPSYCHIC     = 0x20000000
RACE_CELESTIALWARRIOR = 0x40000000
RACE_GALAXY           = 0x80000000
RACE_YOKAI            = 0x4000000000000000
RACES_BEAST_BWARRIOR_WINGB = RACE_BEAST|RACE_BEASTWARRIOR|RACE_WINGEDBEAST
--Reasons
REASON_DESTROY     = 0x1
REASON_RELEASE     = 0x2
REASON_TEMPORARY   = 0x4
REASON_MATERIAL    = 0x8
REASON_SUMMON      = 0x10
REASON_BATTLE      = 0x20
REASON_EFFECT      = 0x40
REASON_COST        = 0x80
REASON_ADJUST      = 0x100
REASON_LOST_TARGET = 0x200
REASON_RULE        = 0x400
REASON_SPSUMMON    = 0x800
REASON_DISSUMMON   = 0x1000
REASON_FLIP        = 0x2000
REASON_DISCARD     = 0x4000
REASON_RDAMAGE     = 0x8000
REASON_RRECOVER    = 0x10000
REASON_RETURN      = 0x20000
REASON_FUSION      = 0x40000
REASON_SYNCHRO     = 0x80000
REASON_RITUAL      = 0x100000
REASON_XYZ         = 0x200000
REASON_REPLACE     = 0x1000000
REASON_DRAW        = 0x2000000
REASON_REDIRECT    = 0x4000000
REASON_EXCAVATE    = 0x8000000 --Not defined by the core
REASON_LINK        = 0x10000000
REASON_REVEAL      = REASON_EXCAVATE
--Location Reason
LOCATION_REASON_TOFIELD  = 0x1 --Duel.GetLocationCount()
LOCATION_REASON_CONTROL  = 0x2 --Card.IsControlerCanBeChanged()
LOCATION_REASON_COUNT    = 0x4 --Duel.GetLocationCount() for disablefield check
LOCATION_REASON_RETURN   = 0x8
LOCATION_REASON_SUMMON   = 0x10
LOCATION_REASON_SPSUMMON = 0x11
LOCATION_REASON_SET      = 0x12
--Summon Types
SUMMON_TYPE_NORMAL   = 0x10000000
SUMMON_TYPE_TRIBUTE  = 0x11000000
SUMMON_TYPE_GEMINI   = 0x12000000
SUMMON_TYPE_FLIP     = 0x20000000
SUMMON_TYPE_SPECIAL  = 0x40000000
SUMMON_TYPE_FUSION   = 0x43000000
SUMMON_TYPE_RITUAL   = 0x45000000
SUMMON_TYPE_SYNCHRO  = 0x46000000
SUMMON_TYPE_XYZ      = 0x49000000
SUMMON_TYPE_PENDULUM = 0x4a000000
SUMMON_TYPE_LINK     = 0x4c000000
SUMMON_TYPE_MAXIMUM  = 0x4e000000
--Status
STATUS_DISABLED          = 0x1
STATUS_TO_ENABLE         = 0x2
STATUS_TO_DISABLE        = 0x4
STATUS_PROC_COMPLETE     = 0x8
STATUS_SET_TURN          = 0x10
STATUS_NO_LEVEL          = 0x20
STATUS_BATTLE_RESULT     = 0x40
STATUS_SPSUMMON_STEP     = 0x80
STATUS_FORM_CHANGED      = 0x100
STATUS_SUMMONING         = 0x200
STATUS_EFFECT_ENABLED    = 0x400
STATUS_SUMMON_TURN       = 0x800
STATUS_DESTROY_CONFIRMED = 0x1000
STATUS_LEAVE_CONFIRMED   = 0x2000
STATUS_BATTLE_DESTROYED  = 0x4000
STATUS_COPYING_EFFECT    = 0x8000
STATUS_CHAINING          = 0x10000
STATUS_SUMMON_DISABLED   = 0x20000
STATUS_ACTIVATE_DISABLED = 0x40000
STATUS_EFFECT_REPLACED   = 0x80000
STATUS_FUTURE_FUSION     = 0x100000
STATUS_ATTACK_CANCELED   = 0x200000
STATUS_INITIALIZING      = 0x400000
STATUS_ACTIVATED         = 0x800000 --deprecated
STATUS_JUST_POS          = 0x1000000
STATUS_CONTINUOUS_POS    = 0x2000000
STATUS_FORBIDDEN         = 0x4000000
STATUS_ACT_FROM_HAND     = 0x8000000
STATUS_OPPO_BATTLE       = 0x10000000
STATUS_FLIP_SUMMON_TURN  = 0x20000000
STATUS_SPSUMMON_TURN     = 0x40000000
--Assume
ASSUME_CODE       = 1
ASSUME_TYPE       = 2
ASSUME_LEVEL      = 3
ASSUME_RANK       = 4
ASSUME_ATTRIBUTE  = 5
ASSUME_RACE       = 6
ASSUME_ATTACK     = 7
ASSUME_DEFENSE    = 8
ASSUME_LINK       = 9
ASSUME_LINKMARKER = 10
--Link Markers
LINK_MARKER_BOTTOM_LEFT  = 0x1
LINK_MARKER_BOTTOM       = 0x2
LINK_MARKER_BOTTOM_RIGHT = 0x4
LINK_MARKER_LEFT         = 0x8
LINK_MARKER_RIGHT        = 0x20
LINK_MARKER_TOP_LEFT     = 0x40
LINK_MARKER_TOP          = 0x80
LINK_MARKER_TOP_RIGHT    = 0x100
--Counters
COUNTER_WITHOUT_PERMIT = 0x1000
COUNTER_NEED_ENABLE    = 0x2000
--Phases
PHASE_DRAW         = 0x1
PHASE_STANDBY      = 0x2
PHASE_MAIN1        = 0x4
PHASE_BATTLE_START = 0x8
PHASE_BATTLE_STEP  = 0x10
PHASE_DAMAGE       = 0x20
PHASE_DAMAGE_CAL   = 0x40
PHASE_BATTLE       = 0x80
PHASE_MAIN2        = 0x100
PHASE_END          = 0x200
--Players
PLAYER_NONE    = 2
PLAYER_ALL     = 3
PLAYER_EITHER  = 4 --Not defined by the core
PLAYER_SELFDES = 5
--Chain information
CHAININFO_TRIGGERING_EFFECT               = 1
CHAININFO_TRIGGERING_PLAYER               = 2
CHAININFO_TRIGGERING_CONTROLER            = 3
CHAININFO_TRIGGERING_LOCATION             = 4
CHAININFO_TRIGGERING_LOCATION_SYMBOLIC    = 5
CHAININFO_TRIGGERING_SEQUENCE             = 6
CHAININFO_TRIGGERING_SEQUENCE_SYMBOLIC    = 7
CHAININFO_TARGET_CARDS                    = 8
CHAININFO_TARGET_PLAYER                   = 9
CHAININFO_TARGET_PARAM                    = 10
CHAININFO_DISABLE_REASON                  = 11
CHAININFO_DISABLE_PLAYER                  = 12
CHAININFO_CHAIN_ID                        = 13
CHAININFO_TYPE                            = 14
CHAININFO_EXTTYPE                         = 15
CHAININFO_TRIGGERING_POSITION             = 16
CHAININFO_TRIGGERING_CODE                 = 17
CHAININFO_TRIGGERING_CODE2                = 18
CHAININFO_TRIGGERING_TYPE                 = 19
CHAININFO_TRIGGERING_LEVEL                = 20
CHAININFO_TRIGGERING_RANK                 = 21
CHAININFO_TRIGGERING_ATTRIBUTE            = 22
CHAININFO_TRIGGERING_RACE                 = 23
CHAININFO_TRIGGERING_ATTACK               = 24
CHAININFO_TRIGGERING_DEFENSE              = 25
CHAININFO_TRIGGERING_STATUS               = 26
CHAININFO_TRIGGERING_SUMMON_LOCATION      = 27
CHAININFO_TRIGGERING_SUMMON_TYPE          = 28
CHAININFO_TRIGGERING_SUMMON_PROC_COMPLETE = 29
CHAININFO_TRIGGERING_SETCODES             = 30
CHAININFO_TRIGGERING_LINK                 = 31
CHAININFO_TRIGGERING_LSCALE               = 32
CHAININFO_TRIGGERING_RSCALE               = 33
--Resets
RESET_EVENT       = 0x1000
RESET_CARD        = 0x2000
RESET_CODE        = 0x4000
RESET_COPY        = 0x8000
RESET_DISABLE     = 0x10000
RESET_TURN_SET    = 0x20000
RESET_TOGRAVE     = 0x40000
RESET_REMOVE      = 0x80000
RESET_TEMP_REMOVE = 0x100000
RESET_TOHAND      = 0x200000
RESET_TODECK      = 0x400000
RESET_LEAVE       = 0x800000
RESET_TOFIELD     = 0x1000000
RESET_CONTROL     = 0x2000000
RESET_OVERLAY     = 0x4000000
RESET_MSCHANGE    = 0x8000000
RESET_SELF_TURN   = 0x10000000
RESET_OPPO_TURN   = 0x20000000
RESET_PHASE       = 0x40000000
RESET_CHAIN       = 0x80000000
--Commonly used compost resets
RESETS_STANDARD           = RESET_TOFIELD|RESET_LEAVE|RESET_TODECK|RESET_TOHAND|RESET_TEMP_REMOVE|RESET_REMOVE|RESET_TOGRAVE|RESET_TURN_SET
RESETS_STANDARD_DISABLE   = RESETS_STANDARD|RESET_DISABLE
RESETS_STANDARD_PHASE_END = RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END
RESETS_STANDARD_DISABLE_PHASE_END = RESETS_STANDARD_PHASE_END|RESET_DISABLE
RESETS_REDIRECT           = (RESETS_STANDARD|RESET_OVERLAY|RESET_MSCHANGE)&~(RESET_TOFIELD|RESET_LEAVE) --(EFFECT_LEAVE_FIELD_REDIRECT)
RESETS_CANNOT_ACT         = RESETS_STANDARD&~RESET_LEAVE
RESETS_STANDARD_EXC_GRAVE = RESETS_STANDARD&~(RESET_LEAVE|RESET_TOGRAVE)
--Effect types
EFFECT_TYPE_SINGLE     = 0x1
EFFECT_TYPE_FIELD      = 0x2
EFFECT_TYPE_EQUIP      = 0x4
EFFECT_TYPE_ACTIONS    = 0x8
EFFECT_TYPE_ACTIVATE   = 0x10
EFFECT_TYPE_FLIP       = 0x20
EFFECT_TYPE_IGNITION   = 0x40
EFFECT_TYPE_TRIGGER_O  = 0x80
EFFECT_TYPE_QUICK_O    = 0x100
EFFECT_TYPE_TRIGGER_F  = 0x200
EFFECT_TYPE_QUICK_F    = 0x400
EFFECT_TYPE_CONTINUOUS = 0x800
EFFECT_TYPE_XMATERIAL  = 0x1000
EFFECT_TYPE_GRANT      = 0x2000
EFFECT_TYPE_TARGET     = 0x4000
--Effect flags
EFFECT_FLAG_INITIAL             = 0x1
EFFECT_FLAG_FUNC_VALUE          = 0x2
EFFECT_FLAG_COUNT_LIMIT         = 0x4
EFFECT_FLAG_FIELD_ONLY          = 0x8
EFFECT_FLAG_CARD_TARGET         = 0x10
EFFECT_FLAG_IGNORE_RANGE        = 0x20
EFFECT_FLAG_ABSOLUTE_TARGET     = 0x40
EFFECT_FLAG_IGNORE_IMMUNE       = 0x80
EFFECT_FLAG_SET_AVAILABLE       = 0x100
EFFECT_FLAG_CANNOT_NEGATE       = 0x200
EFFECT_FLAG_CANNOT_DISABLE      = 0x400
EFFECT_FLAG_PLAYER_TARGET       = 0x800
EFFECT_FLAG_BOTH_SIDE           = 0x1000
EFFECT_FLAG_COPY_INHERIT        = 0x2000
EFFECT_FLAG_DAMAGE_STEP         = 0x4000
EFFECT_FLAG_DAMAGE_CAL          = 0x8000
EFFECT_FLAG_DELAY               = 0x10000
EFFECT_FLAG_SINGLE_RANGE        = 0x20000
EFFECT_FLAG_UNCOPYABLE          = 0x40000
EFFECT_FLAG_OATH                = 0x80000
EFFECT_FLAG_SPSUM_PARAM         = 0x100000
EFFECT_FLAG_REPEAT              = 0x200000
EFFECT_FLAG_NO_TURN_RESET       = 0x400000
EFFECT_FLAG_EVENT_PLAYER        = 0x800000
EFFECT_FLAG_OWNER_RELATE        = 0x1000000
EFFECT_FLAG_CANNOT_INACTIVATE   = 0x2000000
EFFECT_FLAG_CLIENT_HINT         = 0x4000000
EFFECT_FLAG_CONTINUOUS_TARGET   = 0x8000000
EFFECT_FLAG_LIMIT_ZONE          = 0x10000000
--EFFECT_FLAG_CVAL_CHECK          = 0x40000000 --deprecated
EFFECT_FLAG_IMMEDIATELY_APPLY   = 0x80000000
EFFECT_FLAG2_CONTINUOUS_EQUIP   = 0x0001
EFFECT_FLAG2_COF                = 0x0002
EFFECT_FLAG2_CHECK_SIMULTANEOUS = 0x0004 --the effect shouldn't trigger if the card was sent in the triggering location at the same time of the event that triggered it
EFFECT_FLAG2_FORCE_ACTIVATE_LOCATION = 0x40000000
EFFECT_FLAG2_MAJESTIC_MUST_COPY = 0x80000000
--Effect codes
EFFECT_IMMUNE_EFFECT                = 1
EFFECT_DISABLE                      = 2
EFFECT_CANNOT_DISABLE               = 3
EFFECT_SET_CONTROL                  = 4
EFFECT_CANNOT_CHANGE_CONTROL        = 5
EFFECT_CANNOT_ACTIVATE              = 6
EFFECT_CANNOT_TRIGGER               = 7
EFFECT_DISABLE_EFFECT               = 8
EFFECT_DISABLE_CHAIN                = 9
EFFECT_DISABLE_TRAPMONSTER          = 10
EFFECT_CANNOT_INACTIVATE            = 12
EFFECT_CANNOT_DISEFFECT             = 13
EFFECT_CANNOT_CHANGE_POSITION       = 14
EFFECT_TRAP_ACT_IN_HAND             = 15
EFFECT_TRAP_ACT_IN_SET_TURN         = 16
EFFECT_REMAIN_FIELD                 = 17
EFFECT_MONSTER_SSET                 = 18
EFFECT_QP_ACT_IN_SET_TURN           = 19
EFFECT_CANNOT_SUMMON                = 20
EFFECT_CANNOT_FLIP_SUMMON           = 21
EFFECT_CANNOT_SPECIAL_SUMMON        = 22
EFFECT_CANNOT_MSET                  = 23
EFFECT_CANNOT_SSET                  = 24
EFFECT_CANNOT_DRAW                  = 25
EFFECT_CANNOT_DISABLE_SUMMON        = 26
EFFECT_CANNOT_DISABLE_SPSUMMON      = 27
EFFECT_SET_SUMMON_COUNT_LIMIT       = 28
EFFECT_EXTRA_SUMMON_COUNT           = 29
EFFECT_SPSUMMON_CONDITION           = 30
EFFECT_REVIVE_LIMIT                 = 31
EFFECT_SUMMON_PROC                  = 32
EFFECT_LIMIT_SUMMON_PROC            = 33
EFFECT_SPSUMMON_PROC                = 34
EFFECT_EXTRA_SET_COUNT              = 35
EFFECT_SET_PROC                     = 36
EFFECT_LIMIT_SET_PROC               = 37
EFFECT_LIGHT_OF_INTERVENTION        = 38
EFFECT_CANNOT_DISABLE_FLIP_SUMMON   = 39
EFFECT_INDESTRUCTABLE               = 40
EFFECT_INDESTRUCTABLE_EFFECT        = 41
EFFECT_INDESTRUCTABLE_BATTLE        = 42
EFFECT_UNRELEASABLE_SUM             = 43
EFFECT_UNRELEASABLE_NONSUM          = 44
EFFECT_DESTROY_SUBSTITUTE           = 45
EFFECT_CANNOT_RELEASE               = 46
EFFECT_INDESTRUCTABLE_COUNT         = 47
EFFECT_UNRELEASABLE_EFFECT          = 48
EFFECT_DESTROY_REPLACE              = 50
EFFECT_RELEASE_REPLACE              = 51
EFFECT_SEND_REPLACE                 = 52
EFFECT_CANNOT_DISCARD_HAND          = 55
EFFECT_CANNOT_DISCARD_DECK          = 56
EFFECT_CANNOT_USE_AS_COST           = 57
EFFECT_CANNOT_PLACE_COUNTER         = 58
EFFECT_CANNOT_TO_GRAVE_AS_COST      = 59
EFFECT_LEAVE_FIELD_REDIRECT         = 60
EFFECT_TO_HAND_REDIRECT             = 61
EFFECT_TO_DECK_REDIRECT             = 62
EFFECT_TO_GRAVE_REDIRECT            = 63
EFFECT_REMOVE_REDIRECT              = 64
EFFECT_CANNOT_TO_HAND               = 65
EFFECT_CANNOT_TO_DECK               = 66
EFFECT_CANNOT_REMOVE                = 67
EFFECT_CANNOT_TO_GRAVE              = 68
EFFECT_CANNOT_TURN_SET              = 69
EFFECT_CANNOT_BE_BATTLE_TARGET      = 70
EFFECT_CANNOT_BE_EFFECT_TARGET      = 71
EFFECT_IGNORE_BATTLE_TARGET         = 72
EFFECT_CANNOT_DIRECT_ATTACK         = 73
EFFECT_DIRECT_ATTACK                = 74
EFFECT_GEMINI_STATUS                = 75
EFFECT_EQUIP_LIMIT                  = 76
EFFECT_GEMINI_SUMMONABLE            = 77
EFFECT_UNION_LIMIT                  = 78
EFFECT_REVERSE_DAMAGE               = 80
EFFECT_REVERSE_RECOVER              = 81
EFFECT_CHANGE_DAMAGE                = 82
EFFECT_REFLECT_DAMAGE               = 83
EFFECT_CANNOT_ATTACK                = 85
EFFECT_CANNOT_ATTACK_ANNOUNCE       = 86
EFFECT_CANNOT_CHANGE_POS_E          = 87
EFFECT_ACTIVATE_COST                = 90
EFFECT_SUMMON_COST                  = 91
EFFECT_SPSUMMON_COST                = 92
EFFECT_FLIPSUMMON_COST              = 93
EFFECT_MSET_COST                    = 94
EFFECT_SSET_COST                    = 95
EFFECT_ATTACK_COST                  = 96
EFFECT_UPDATE_ATTACK                = 100
EFFECT_SET_ATTACK                   = 101
EFFECT_SET_ATTACK_FINAL             = 102
EFFECT_SET_BASE_ATTACK              = 103
EFFECT_UPDATE_DEFENSE               = 104
EFFECT_SET_DEFENSE                  = 105
EFFECT_SET_DEFENSE_FINAL            = 106
EFFECT_SET_BASE_DEFENSE             = 107
EFFECT_REVERSE_UPDATE               = 108
EFFECT_SWAP_AD                      = 109
EFFECT_SWAP_BASE_AD                 = 110
EFFECT_SWAP_ATTACK_FINAL            = 111
EFFECT_SWAP_DEFENSE_FINAL           = 112
EFFECT_ADD_CODE                     = 113
EFFECT_CHANGE_CODE                  = 114
EFFECT_ADD_TYPE                     = 115
EFFECT_REMOVE_TYPE                  = 116
EFFECT_CHANGE_TYPE                  = 117
EFFECT_REMOVE_CODE                  = 118
EFFECT_ADD_RACE                     = 120
EFFECT_REMOVE_RACE                  = 121
EFFECT_CHANGE_RACE                  = 122
EFFECT_ADD_ATTRIBUTE                = 125
EFFECT_REMOVE_ATTRIBUTE             = 126
EFFECT_CHANGE_ATTRIBUTE             = 127
EFFECT_UPDATE_LEVEL                 = 130
EFFECT_CHANGE_LEVEL                 = 131
EFFECT_UPDATE_RANK                  = 132
EFFECT_CHANGE_RANK                  = 133
EFFECT_UPDATE_LSCALE                = 134
EFFECT_CHANGE_LSCALE                = 135
EFFECT_UPDATE_RSCALE                = 136
EFFECT_CHANGE_RSCALE                = 137
EFFECT_SET_POSITION                 = 140
EFFECT_SELF_DESTROY                 = 141
EFFECT_SELF_TOGRAVE                 = 142
EFFECT_DOUBLE_TRIBUTE               = 150
EFFECT_DECREASE_TRIBUTE             = 151
EFFECT_DECREASE_TRIBUTE_SET         = 152
EFFECT_EXTRA_RELEASE                = 153
EFFECT_TRIBUTE_LIMIT                = 154
EFFECT_EXTRA_RELEASE_SUM            = 155
EFFECT_TRIPLE_TRIBUTE               = 156
EFFECT_ADD_EXTRA_TRIBUTE            = 157
EFFECT_EXTRA_RELEASE_NONSUM         = 158
EFFECT_PUBLIC                       = 160
EFFECT_COUNTER_PERMIT               = 0x10000
EFFECT_COUNTER_LIMIT                = 0x20000
EFFECT_RCOUNTER_REPLACE             = 0x30000
EFFECT_LPCOST_CHANGE                = 170
EFFECT_LPCOST_REPLACE               = 171
EFFECT_SKIP_DP                      = 180
EFFECT_SKIP_SP                      = 181
EFFECT_SKIP_M1                      = 182
EFFECT_SKIP_BP                      = 183
EFFECT_SKIP_M2                      = 184
EFFECT_CANNOT_BP                    = 185
EFFECT_CANNOT_M2                    = 186
EFFECT_CANNOT_EP                    = 187
EFFECT_SKIP_TURN                    = 188
EFFECT_SKIP_EP                      = 189
EFFECT_DEFENSE_ATTACK               = 190
EFFECT_MUST_ATTACK                  = 191
EFFECT_FIRST_ATTACK                 = 192
EFFECT_ATTACK_ALL                   = 193
EFFECT_EXTRA_ATTACK                 = 194
--EFFECT_MUST_BE_ATTACKED             = 195 --deprecated
EFFECT_ONLY_BE_ATTACKED             = 196
EFFECT_ATTACK_DISABLED              = 197
EFFECT_CHANGE_BATTLE_STAT           = 198
EFFECT_NO_BATTLE_DAMAGE             = 200
EFFECT_AVOID_BATTLE_DAMAGE          = 201
EFFECT_REFLECT_BATTLE_DAMAGE        = 202
EFFECT_PIERCE                       = 203
EFFECT_BATTLE_DESTROY_REDIRECT      = 204
EFFECT_BATTLE_DAMAGE_TO_EFFECT      = 205
EFFECT_BOTH_BATTLE_DAMAGE           = 206
EFFECT_ALSO_BATTLE_DAMAGE           = 207
EFFECT_CHANGE_BATTLE_DAMAGE         = 208
EFFECT_TOSS_COIN_REPLACE            = 220
EFFECT_TOSS_DICE_REPLACE            = 221
EFFECT_TOSS_COIN_CHOOSE             = 222
EFFECT_TOSS_DICE_CHOOSE             = 223
EFFECT_FUSION_MATERIAL              = 230
EFFECT_CHAIN_MATERIAL               = 231
EFFECT_SYNCHRO_MATERIAL             = 232
EFFECT_XYZ_MATERIAL                 = 233
EFFECT_FUSION_SUBSTITUTE            = 234
EFFECT_CANNOT_BE_FUSION_MATERIAL    = 235
EFFECT_CANNOT_BE_SYNCHRO_MATERIAL   = 236
EFFECT_SYNCHRO_MATERIAL_CUSTOM      = 237
EFFECT_CANNOT_BE_XYZ_MATERIAL       = 238
EFFECT_CANNOT_BE_LINK_MATERIAL      = 239
EFFECT_SYNCHRO_LEVEL                = 240
EFFECT_RITUAL_LEVEL                 = 241
EFFECT_XYZ_LEVEL                    = 242
EFFECT_EXTRA_RITUAL_MATERIAL        = 243
EFFECT_NONTUNER                     = 244
EFFECT_OVERLAY_REMOVE_REPLACE       = 245
--EFFECT_SCRAP_CHIMERA                = 246 --deprecated
--EFFECT_TUNE_MAGICIAN_X              = 247 --deprecated
EFFECT_CANNOT_BE_MATERIAL           = 248
EFFECT_PRE_MONSTER                  = 250
EFFECT_MATERIAL_CHECK               = 251
EFFECT_DISABLE_FIELD                = 260
EFFECT_USE_EXTRA_MZONE              = 261
EFFECT_USE_EXTRA_SZONE              = 262
EFFECT_MAX_MZONE                    = 263
EFFECT_MAX_SZONE                    = 264
EFFECT_FORCE_MZONE                  = 265
EFFECT_BECOME_LINKED_ZONE           = 266
EFFECT_OPPO_CHOOSES_SPSUMMON_ZONE   = 267
EFFECT_HAND_LIMIT                   = 270
EFFECT_DRAW_COUNT                   = 271
EFFECT_SPIRIT_DONOT_RETURN          = 280
EFFECT_SPIRIT_MAYNOT_RETURN         = 281
EFFECT_CHANGE_ENVIRONMENT           = 290
EFFECT_NECRO_VALLEY                 = 291
EFFECT_FORBIDDEN                    = 292
EFFECT_NECRO_VALLEY_IM              = 293
EFFECT_REVERSE_DECK                 = 294
EFFECT_REMOVE_BRAINWASHING          = 295
EFFECT_BP_TWICE                     = 296
EFFECT_UNIQUE_CHECK                 = 297
EFFECT_MATCH_KILL                   = 300
EFFECT_SYNCHRO_CHECK                = 310
EFFECT_QP_ACT_IN_NTPHAND            = 311
EFFECT_MUST_BE_MATERIAL             = 312
EFFECT_TO_GRAVE_REDIRECT_CB         = 313
EFFECT_CHANGE_LEVEL_FINAL           = 314
EFFECT_CHANGE_RANK_FINAL            = 315
EFFECT_MUST_BE_FMATERIAL            = 316
EFFECT_MUST_BE_XMATERIAL            = 317
EFFECT_MUST_BE_LMATERIAL            = 318
EFFECT_SPSUMMON_PROC_G              = 320
EFFECT_SPSUMMON_COUNT_LIMIT         = 330
EFFECT_LEFT_SPSUMMON_COUNT          = 331
EFFECT_CANNOT_SELECT_BATTLE_TARGET  = 332
EFFECT_CANNOT_SELECT_EFFECT_TARGET  = 333
EFFECT_ADD_SETCODE                  = 334
EFFECT_NO_EFFECT_DAMAGE             = 335
EFFECT_UNSUMMONABLE_CARD            = 336
EFFECT_DISCARD_COST_CHANGE          = 338
EFFECT_HAND_SYNCHRO                 = 339
EFFECT_ONLY_ATTACK_MONSTER          = 343
EFFECT_MUST_ATTACK_MONSTER          = 344
EFFECT_PATRICIAN_OF_DARKNESS        = 345
EFFECT_EXTRA_ATTACK_MONSTER         = 346
EFFECT_UNION_STATUS                 = 347
EFFECT_OLDUNION_STATUS              = 348
EFFECT_REMOVE_SETCODE               = 349
EFFECT_CHANGE_SETCODE               = 350
EFFECT_EXTRA_FUSION_MATERIAL        = 352
EFFECT_TUNER_MATERIAL_LIMIT         = 353
EFFECT_EXTRA_MATERIAL               = 358 --not defined by the core
EFFECT_EXTRA_PENDULUM_SUMMON        = 360
EFFECT_IRON_WALL                    = 361
EFFECT_CANNOT_LOSE_DECK             = 400
EFFECT_CANNOT_LOSE_LP               = 401
EFFECT_CANNOT_LOSE_EFFECT           = 402
EFFECT_BP_FIRST_TURN                = 403
EFFECT_UNSTOPPABLE_ATTACK           = 404
EFFECT_ALLOW_NEGATIVE               = 405
EFFECT_SELF_ATTACK                  = 406
EFFECT_BECOME_QUICK                 = 407
EFFECT_LEVEL_RANK                   = 408
EFFECT_RANK_LEVEL                   = 409
EFFECT_LEVEL_RANK_S                 = 410
EFFECT_RANK_LEVEL_S                 = 411
EFFECT_UPDATE_LINK                  = 420
EFFECT_CHANGE_LINK                  = 421
EFFECT_CHANGE_LINK_FINAL            = 422
EFFECT_ADD_LINKMARKER               = 423
EFFECT_REMOVE_LINKMARKER            = 424
EFFECT_CHANGE_LINKMARKER            = 425
EFFECT_FORCE_NORMAL_SUMMON_POSITION = 426
EFFECT_FORCE_SPSUMMON_POSITION      = 427
EFFECT_DARKNESS_HIDE                = 428
EFFECT_NORMAL_SUMMON_FACEUP_DEFENSE = 429
EFFECT_FUSION_MAT_RESTRICTION       = 73941492+TYPE_FUSION
EFFECT_SYNCHRO_MAT_RESTRICTION      = 73941492+TYPE_SYNCHRO
EFFECT_XYZ_MAT_RESTRICTION          = 73941492+TYPE_XYZ
EFFECT_SYNCHRO_MAT_FROM_HAND        = 97682931
EFFECT_XYZ_MAT_FROM_GRAVE           = 511002793
EFFECT_SPELL_XYZ_MAT                = 511000189 --Solid Overlay and similar cards
EFFECT_EQUIP_SPELL_XYZ_MAT          = 511001175
EFFECT_ORICHALCUM_CHAIN             = 511002116
EFFECT_DOUBLE_XYZ_MATERIAL          = 511001225
EFFECT_SATELLARKNIGHT_CAPELLA       = 86466163
EFFECT_STAR_SERAPH_SOVEREIGNTY      = 91110378
EFFECT_COST_REPLACE                 = 84012625
--Events
EVENT_STARTUP              = 1000
EVENT_FLIP                 = 1001
EVENT_FREE_CHAIN           = 1002
EVENT_DESTROY              = 1010
EVENT_REMOVE               = 1011
EVENT_TO_HAND              = 1012
EVENT_TO_DECK              = 1013
EVENT_TO_GRAVE             = 1014
EVENT_LEAVE_FIELD          = 1015
EVENT_CHANGE_POS           = 1016
EVENT_RELEASE              = 1017
EVENT_DISCARD              = 1018
EVENT_LEAVE_FIELD_P        = 1019
EVENT_CHAIN_SOLVING        = 1020
EVENT_CHAIN_ACTIVATING     = 1021
EVENT_CHAIN_SOLVED         = 1022
--EVENT_CHAIN_ACTIVATED      = 1023 --deprecated
EVENT_CHAIN_NEGATED        = 1024
EVENT_CHAIN_DISABLED       = 1025
EVENT_CHAIN_END            = 1026
EVENT_CHAINING             = 1027
EVENT_BECOME_TARGET        = 1028
EVENT_DESTROYED            = 1029
EVENT_MOVE                 = 1030
EVENT_LEAVE_GRAVE          = 1031
EVENT_ADJUST               = 1040
EVENT_BREAK_EFFECT         = 1050
EVENT_SUMMON_SUCCESS       = 1100
EVENT_FLIP_SUMMON_SUCCESS  = 1101
EVENT_SPSUMMON_SUCCESS     = 1102
EVENT_SUMMON               = 1103
EVENT_FLIP_SUMMON          = 1104
EVENT_SPSUMMON             = 1105
EVENT_MSET                 = 1106
EVENT_SSET                 = 1107
EVENT_BE_MATERIAL          = 1108
EVENT_BE_PRE_MATERIAL      = 1109
EVENT_DRAW                 = 1110
EVENT_DAMAGE               = 1111
EVENT_RECOVER              = 1112
EVENT_PREDRAW              = 1113
EVENT_SUMMON_NEGATED       = 1114
EVENT_FLIP_SUMMON_NEGATED  = 1115
EVENT_SPSUMMON_NEGATED     = 1116
EVENT_CONTROL_CHANGED      = 1120
EVENT_EQUIP                = 1121
EVENT_ATTACK_ANNOUNCE      = 1130
EVENT_BE_BATTLE_TARGET     = 1131
EVENT_BATTLE_START         = 1132
EVENT_BATTLE_CONFIRM       = 1133
EVENT_PRE_DAMAGE_CALCULATE = 1134
EVENT_DAMAGE_CALCULATING   = 1135 --deprecated
EVENT_PRE_BATTLE_DAMAGE    = 1136
EVENT_BATTLE_END           = 1137 --deprecated
EVENT_BATTLED              = 1138
EVENT_BATTLE_DESTROYING    = 1139
EVENT_BATTLE_DESTROYED     = 1140
EVENT_DAMAGE_STEP_END      = 1141
EVENT_ATTACK_DISABLED      = 1142
EVENT_BATTLE_DAMAGE        = 1143
EVENT_TOSS_DICE            = 1150
EVENT_TOSS_COIN            = 1151
EVENT_TOSS_COIN_NEGATE     = 1152
EVENT_TOSS_DICE_NEGATE     = 1153
EVENT_LEVEL_UP             = 1200
EVENT_PAY_LPCOST           = 1201
EVENT_DETACH_MATERIAL      = 1202
EVENT_TURN_END             = 1210
EVENT_CONFIRM              = 1211
EVENT_TOHAND_CONFIRM       = 1212
EVENT_PHASE                = 0x1000
EVENT_PHASE_START          = 0x2000
EVENT_ADD_COUNTER          = 0x10000
EVENT_REMOVE_COUNTER       = 0x20000
EVENT_CUSTOM               = 0x10000000
--Categories
CATEGORY_DESTROY        = 0x1
CATEGORY_RELEASE        = 0x2
CATEGORY_REMOVE         = 0x4
CATEGORY_TOHAND         = 0x8
CATEGORY_TODECK         = 0x10
CATEGORY_TOGRAVE        = 0x20
CATEGORY_DECKDES        = 0x40
CATEGORY_HANDES         = 0x80
CATEGORY_SUMMON         = 0x100
CATEGORY_SPECIAL_SUMMON = 0x200
CATEGORY_TOKEN          = 0x400
CATEGORY_FLIP           = 0x800
CATEGORY_POSITION       = 0x1000
CATEGORY_CONTROL        = 0x2000
CATEGORY_DISABLE        = 0x4000
CATEGORY_DISABLE_SUMMON = 0x8000
CATEGORY_DRAW           = 0x10000
CATEGORY_SEARCH         = 0x20000
CATEGORY_EQUIP          = 0x40000
CATEGORY_DAMAGE         = 0x80000
CATEGORY_RECOVER        = 0x100000
CATEGORY_ATKCHANGE      = 0x200000
CATEGORY_DEFCHANGE      = 0x400000
CATEGORY_COUNTER        = 0x800000
CATEGORY_COIN           = 0x1000000
CATEGORY_DICE           = 0x2000000
CATEGORY_LEAVE_GRAVE    = 0x4000000
CATEGORY_LVCHANGE       = 0x8000000
CATEGORY_NEGATE         = 0x10000000
CATEGORY_ANNOUNCE       = 0x20000000
CATEGORY_FUSION_SUMMON  = 0x40000000
CATEGORY_TOEXTRA        = 0x80000000
CATEGORY_SET            = 0x100000000
--Hints
HINT_EVENT        = 1
HINT_MESSAGE      = 2
HINT_SELECTMSG    = 3
HINT_OPSELECTED   = 4
HINT_EFFECT       = 5
HINT_RACE         = 6
HINT_ATTRIB       = 7
HINT_CODE         = 8
HINT_NUMBER       = 9
HINT_CARD         = 10
HINT_ZONE         = 11
HINT_SKILL        = 200
HINT_SKILL_COVER  = 201
HINT_SKILL_FLIP   = 202
HINT_SKILL_REMOVE = 203
--Card Hints
CHINT_TURN        = 1
CHINT_CARD        = 2
CHINT_RACE        = 3
CHINT_ATTRIBUTE   = 4
CHINT_NUMBER      = 5
CHINT_DESC_ADD    = 6
CHINT_DESC_REMOVE = 7
--Player hints
PHINT_DESC_ADD    = 6
PHINT_DESC_REMOVE = 7
--Opcode
OPCODE_ADD           = 0x4000000000000000
OPCODE_SUB           = 0x4000000100000000
OPCODE_MUL           = 0x4000000200000000
OPCODE_DIV           = 0x4000000300000000
OPCODE_AND           = 0x4000000400000000
OPCODE_OR            = 0x4000000500000000
OPCODE_NEG           = 0x4000000600000000
OPCODE_NOT           = 0x4000000700000000
OPCODE_BAND          = 0x4000000800000000
OPCODE_BOR           = 0x4000000900000000
OPCODE_BNOT          = 0x4000001000000000
OPCODE_BXOR          = 0x4000001100000000
OPCODE_LSHIFT        = 0x4000001200000000
OPCODE_RSHIFT        = 0x4000001300000000
OPCODE_ALLOW_ALIASES = 0x4000001400000000
OPCODE_ALLOW_TOKENS  = 0x4000001500000000
OPCODE_ISCODE        = 0x4000010000000000
OPCODE_ISSETCARD     = 0x4000010100000000
OPCODE_ISTYPE        = 0x4000010200000000
OPCODE_ISRACE        = 0x4000010300000000
OPCODE_ISATTRIBUTE   = 0x4000010400000000
OPCODE_GETCODE       = 0x4000010500000000
OPCODE_GETSETCARD    = 0x4000010600000000
OPCODE_GETTYPE       = 0x4000010700000000
OPCODE_GETRACE       = 0x4000010800000000
OPCODE_GETATTRIBUTE  = 0x4000010900000000
--Damage related constants
DOUBLE_DAMAGE      = 0x80000000
HALF_DAMAGE        = 0x80000001
--Hint Messages
HINTMSG_RELEASE         = 500
HINTMSG_DISCARD         = 501
HINTMSG_DESTROY         = 502
HINTMSG_REMOVE          = 503
HINTMSG_TOGRAVE         = 504
HINTMSG_RTOHAND         = 505
HINTMSG_ATOHAND         = 506
HINTMSG_TODECK          = 507
HINTMSG_SUMMON          = 508
HINTMSG_SPSUMMON        = 509
HINTMSG_SET             = 510
HINTMSG_FMATERIAL       = 511
HINTMSG_SMATERIAL       = 512
HINTMSG_XMATERIAL       = 513
HINTMSG_FACEUP          = 514
HINTMSG_FACEDOWN        = 515
HINTMSG_ATTACK          = 516
HINTMSG_DEFENSE         = 517
HINTMSG_EQUIP           = 518
HINTMSG_REMOVEXYZ       = 519
HINTMSG_CONTROL         = 520
HINTMSG_DESREPLACE      = 521
HINTMSG_FACEUPATTACK    = 522
HINTMSG_FACEUPDEFENSE   = 523
HINTMSG_FACEDOWNATTACK  = 524
HINTMSG_FACEDOWNDEFENSE = 525
HINTMSG_CONFIRM         = 526
HINTMSG_TOFIELD         = 527
HINTMSG_POSCHANGE       = 528
HINTMSG_SELF            = 529
HINTMSG_OPPO            = 530
HINTMSG_TRIBUTE         = 531
HINTMSG_DEATTACHFROM    = 532
HINTMSG_LMATERIAL       = 533
HINTMSG_ATTACKTARGET    = 549
HINTMSG_EFFECT          = 550
HINTMSG_TARGET          = 551
HINTMSG_COIN            = 552
HINTMSG_DICE            = 553
HINTMSG_CARDTYPE        = 554
HINTMSG_OPTION          = 555
HINTMSG_RESOLVEEFFECT   = 556
HINTMSG_SELECT          = 560
HINTMSG_POSITION        = 561
HINTMSG_ATTRIBUTE       = 562
HINTMSG_RACE            = 563
HINTMSG_CODE            = 564
HINTMSG_NUMBER          = 565
HINTMSG_EFFACTIVATE     = 566
HINTMSG_LVRANK          = 567
HINTMSG_RESOLVECARD     = 568
HINTMSG_ZONE            = 569
HINTMSG_DISABLEZONE     = 570
HINTMSG_TOZONE          = 571
HINTMSG_COUNTER         = 572
HINTMSG_NEGATE          = 575
HINTMSG_ATKDEF          = 576
HINTMSG_APPLYTO         = 577
HINTMSG_ATTACH          = 578
HINTMSG_RTOGRAVE        = 579
--Selects
SELECT_HEADS = 60
SELECT_TAILS = 61
--Card type declarations
DECLTYPE_MONSTER = 70
DECLTYPE_SPELL   = 71
DECLTYPE_TRAP    = 72
--Timings
TIMING_DRAW_PHASE       = 0x1
TIMING_STANDBY_PHASE    = 0x2
TIMING_MAIN_END         = 0x4
TIMING_BATTLE_START     = 0x8
TIMING_BATTLE_END       = 0x10
TIMING_END_PHASE        = 0x20
TIMING_SUMMON           = 0x40
TIMING_SPSUMMON         = 0x80
TIMING_FLIPSUMMON       = 0x100
TIMING_MSET             = 0x200
TIMING_SSET             = 0x400
TIMING_POS_CHANGE       = 0x800
TIMING_ATTACK           = 0x1000
TIMING_DAMAGE_STEP      = 0x2000
TIMING_DAMAGE_CAL       = 0x4000
TIMING_CHAIN_END        = 0x8000
TIMING_DRAW             = 0x10000
TIMING_DAMAGE           = 0x20000
TIMING_RECOVER          = 0x40000
TIMING_DESTROY          = 0x80000
TIMING_REMOVE           = 0x100000
TIMING_TOHAND           = 0x200000
TIMING_TODECK           = 0x400000
TIMING_TOGRAVE          = 0x800000
TIMING_BATTLE_PHASE     = 0x1000000
TIMING_EQUIP            = 0x2000000
TIMING_BATTLE_STEP_END  = 0x4000000
TIMING_BATTLED          = 0x8000000
TIMINGS_CHECK_MONSTER   = 0x1c0
TIMINGS_CHECK_MONSTER_E = 0x1e0
--Global flags
GLOBALFLAG_DECK_REVERSE_CHECK  = 0x1
GLOBALFLAG_BRAINWASHING_CHECK  = 0x2
GLOBALFLAG_DELAYED_QUICKEFFECT = 0x8
GLOBALFLAG_DETACH_EVENT        = 0x10
GLOBALFLAG_SPSUMMON_COUNT      = 0x40
GLOBALFLAG_SELF_TOGRAVE        = 0x100
GLOBALFLAG_SPSUMMON_ONCE       = 0x200
--Count_codes
EFFECT_COUNT_CODE_OATH   = 0x1
EFFECT_COUNT_CODE_DUEL   = 0x2
EFFECT_COUNT_CODE_SINGLE = 0x4
EFFECT_COUNT_CODE_CHAIN  = 0x8
--Duel Modes
DUEL_TEST_MODE                        = 0x1
DUEL_ATTACK_FIRST_TURN                = 0x2
DUEL_USE_TRAPS_IN_NEW_CHAIN           = 0x4
DUEL_6_STEP_BATLLE_STEP               = 0x8
DUEL_PSEUDO_SHUFFLE                   = 0x10
DUEL_TRIGGER_WHEN_PRIVATE_KNOWLEDGE   = 0x20
DUEL_SIMPLE_AI                        = 0x40
DUEL_RELAY                            = 0x80
DUEL_OCG_OBSOLETE_IGNITION            = 0x100
DUEL_OBSOLETE_IGNITION                = DUEL_OCG_OBSOLETE_IGNITION
DUEL_1ST_TURN_DRAW                    = 0x200
DUEL_1_FIELD                          = 0x400
DUEL_PZONE                            = 0x800
DUEL_SEPARATE_PZONE                   = 0x1000
DUEL_EMZONE                           = 0x2000
DUEL_FSX_MMZONE                       = 0x4000
DUEL_TRAP_MONSTERS_NOT_USE_ZONE       = 0x8000
DUEL_RETURN_TO_DECK_TRIGGERS          = 0x10000
DUEL_TRIGGER_ONLY_IN_LOCATION         = 0x20000
DUEL_SPSUMMON_ONCE_OLD_NEGATE         = 0x40000
DUEL_CANNOT_SUMMON_OATH_OLD           = 0x80000
DUEL_NO_STANDBY_PHASE                 = 0x100000
DUEL_NO_MAIN_PHASE_2                  = 0x200000
DUEL_3_COLUMNS_FIELD                  = 0x400000
DUEL_DRAW_UNTIL_5                     = 0x800000
DUEL_NO_HAND_LIMIT                    = 0x1000000
DUEL_UNLIMITED_SUMMONS                = 0x2000000
DUEL_INVERTED_QUICK_PRIORITY          = 0x4000000
DUEL_EQUIP_NOT_SENT_IF_MISSING_TARGET = 0x8000000
DUEL_0_ATK_DESTROYED                  = 0x10000000
DUEL_STORE_ATTACK_REPLAYS             = 0x20000000
DUEL_SINGLE_CHAIN_IN_DAMAGE_SUBSTEP   = 0x40000000
DUEL_CAN_REPOS_IF_NON_SUMPLAYER       = 0x80000000
DUEL_TCG_SEGOC_NONPUBLIC              = 0x100000000
DUEL_TCG_SEGOC_FIRSTTRIGGER           = 0x200000000
DUEL_TCG_FAST_EFFECT_IGNITION         = 0x400000000
DUEL_EXTRA_DECK_RITUAL                = 0x800000000
DUEL_NORMAL_SUMMON_FACEUP_DEF         = 0x1000000000
--Compost flags for duel modes
DUEL_MODE_SPEED = (DUEL_3_COLUMNS_FIELD | DUEL_NO_MAIN_PHASE_2 | DUEL_TRIGGER_ONLY_IN_LOCATION)
DUEL_MODE_RUSH  = (DUEL_3_COLUMNS_FIELD | DUEL_NO_MAIN_PHASE_2 | DUEL_NO_STANDBY_PHASE | DUEL_1ST_TURN_DRAW | DUEL_INVERTED_QUICK_PRIORITY | DUEL_DRAW_UNTIL_5 | DUEL_NO_HAND_LIMIT | DUEL_UNLIMITED_SUMMONS | DUEL_TRIGGER_ONLY_IN_LOCATION | DUEL_EXTRA_DECK_RITUAL)
DUEL_MODE_MR1   = (DUEL_OCG_OBSOLETE_IGNITION | DUEL_1ST_TURN_DRAW | DUEL_1_FIELD | DUEL_SPSUMMON_ONCE_OLD_NEGATE | DUEL_RETURN_TO_DECK_TRIGGERS | DUEL_CANNOT_SUMMON_OATH_OLD)
DUEL_MODE_GOAT  = (DUEL_MODE_MR1 | DUEL_TCG_FAST_EFFECT_IGNITION | DUEL_USE_TRAPS_IN_NEW_CHAIN | DUEL_6_STEP_BATLLE_STEP | DUEL_TRIGGER_WHEN_PRIVATE_KNOWLEDGE | DUEL_EQUIP_NOT_SENT_IF_MISSING_TARGET | DUEL_0_ATK_DESTROYED | DUEL_STORE_ATTACK_REPLAYS | DUEL_SINGLE_CHAIN_IN_DAMAGE_SUBSTEP | DUEL_CAN_REPOS_IF_NON_SUMPLAYER | DUEL_TCG_SEGOC_NONPUBLIC | DUEL_TCG_SEGOC_FIRSTTRIGGER)
DUEL_MODE_MR2   = (DUEL_1ST_TURN_DRAW | DUEL_1_FIELD | DUEL_SPSUMMON_ONCE_OLD_NEGATE | DUEL_RETURN_TO_DECK_TRIGGERS | DUEL_CANNOT_SUMMON_OATH_OLD)
DUEL_MODE_MR3   = (DUEL_PZONE | DUEL_SEPARATE_PZONE | DUEL_SPSUMMON_ONCE_OLD_NEGATE | DUEL_RETURN_TO_DECK_TRIGGERS | DUEL_CANNOT_SUMMON_OATH_OLD)
DUEL_MODE_MR4   = (DUEL_PZONE | DUEL_EMZONE | DUEL_SPSUMMON_ONCE_OLD_NEGATE | DUEL_RETURN_TO_DECK_TRIGGERS | DUEL_CANNOT_SUMMON_OATH_OLD)
DUEL_MODE_MR5   = (DUEL_PZONE | DUEL_EMZONE | DUEL_FSX_MMZONE | DUEL_TRAP_MONSTERS_NOT_USE_ZONE | DUEL_TRIGGER_ONLY_IN_LOCATION)
DUEL_OBSOLETE_RULING = DUEL_MODE_MR1
--Activity counters
--global: 1-6 (binary: 5,6) ; custom: 1-5,7 (binary: 1-5)
ACTIVITY_SUMMON       = 1
ACTIVITY_NORMALSUMMON = 2
ACTIVITY_SPSUMMON     = 3
ACTIVITY_FLIPSUMMON   = 4
ACTIVITY_ATTACK       = 5
ACTIVITY_BATTLE_PHASE = 6 -- not available in custom counter
ACTIVITY_CHAIN        = 7 -- only available in custom counter
--Announce type
ANNOUNCE_CARD        = 0x7
ANNOUNCE_CARD_FILTER = 0x8
--Commonly used hardcoded effects
EFFECT_ARS_MAGNA_CITRINITAS  = 37279096
EFFECT_CAN_BE_TUNER          = 30765615 --Uses "Ringowurm"'s code, hardcoding effects that treat the card as Tuner only optionally (for a Synchro Summon)
EFFECT_CLEAR_WALL            = 6089145
EFFECT_CLEAR_WORLD_IMMUNE    = 97811903
EFFECT_CYBERDARK_WORLD       = 64753988
EFFECT_FORMUD_SKIPPER        = 50366775
EFFECT_GOLDEN_ALLURE_QUEEN   = 95937545
EFFECT_ICEBARRIER_REPLACE    = 18319762
EFFECT_MULTIPLE_TUNERS       = 21142671
EFFECT_SUPREME_CASTLE        = 72043279
EFFECT_SYNSUB_NORDIC         = 61777313
--Effect markers
EFFECT_MARKER_DETACH_XMAT  = 511002571
EFFECT_MARKER_CARDIAN      = 511001692
EFFECT_MARKER_THUNDRA      = 12081875
EFFECT_MARKER_ALLURE_LVUP  = 511310036
EFFECT_MARKER_TELLAR       = 58858807
EFFECT_MARKER_DRAGON_RULER = 4965193
--Old names for effect markers (deprecated; new ones should NOT be added here)
REGISTER_FLAG_DETACH_XMAT  = EFFECT_MARKER_DETACH_XMAT
REGISTER_FLAG_CARDIAN      = EFFECT_MARKER_CARDIAN
REGISTER_FLAG_THUNDRA      = EFFECT_MARKER_THUNDRA
REGISTER_FLAG_ALLURE_LVUP  = EFFECT_MARKER_ALLURE_LVUP
REGISTER_FLAG_TELLAR       = EFFECT_MARKER_TELLAR
REGISTER_FLAG_DRAGON_RULER = EFFECT_MARKER_DRAGON_RULER
--Flags for the various filters in the fusion procedure
FUSPROC_NOTFUSION  = 0x100
FUSPROC_CONTACTFUS = 0x200
FUSPROC_LISTEDMATS = 0x400
FUSPROC_NOLIMIT    = 0x800
FUSPROC_CANCELABLE = 0X1000
--Flags for the type of ritual sumon
RITPROC_EQUAL      = 0x1
RITPROC_GREATER    = 0x2
--Material types constant
MATERIAL_FUSION    = 0x1<<32
MATERIAL_SYNCHRO   = 0x2<<32
MATERIAL_XYZ       = 0x4<<32
MATERIAL_LINK      = 0x8<<32
--Victory Reasons
WIN_REASON_EXODIA              = 0x10
WIN_REASON_FINAL_COUNTDOWN     = 0x11
WIN_REASON_VENNOMINAGA         = 0x12
WIN_REASON_CREATORGOD          = 0x13
WIN_REASON_EXODIUS             = 0x14
WIN_REASON_DESTINY_BOARD       = 0x15
WIN_REASON_LAST_TURN           = 0x16
WIN_REASON_PUPPET_LEO          = 0x17
WIN_REASON_DISASTER_LEO        = 0x18
WIN_REASON_JACKPOT7            = 0x19
WIN_REASON_RELAY_SOUL          = 0x1a
WIN_REASON_GHOSTRICK_MISCHIEF  = 0x1b
WIN_REASON_PHANTASM_SPIRAL     = 0x1c
WIN_REASON_FA_WINNERS          = 0x1d
WIN_REASON_FLYING_ELEPHANT     = 0x1e
WIN_REASON_EXODIA_DEFENDER     = 0x1f
--WIN_REASON_MATCH_WINNER        = 0x20 -not used by any card due to EFFECT_MATCH_KILL
WIN_REASON_TRUE_EXODIA         = 0x21
WIN_REASON_FINAL_DRAW          = 0x22
WIN_REASON_CREATOR_MIRACLE     = 0x30
--WIN_REASON_EVIL_1              = 0x51 --not used by any card
WIN_REASON_NUMBER_iC1000       = 0x52
WIN_REASON_ZERO_GATE           = 0x53
WIN_REASON_DEUCE               = 0x54
WIN_REASON_DECK_MASTER         = 0x56
WIN_REASON_DRAW_OF_FATE        = 0x57
WIN_REASON_MUSICAL_SUMO        = 0x58
WIN_REASON_SUMMER_SCHOOLWORK   = 0x59
Duel.LoadScript("card_counter_constants.lua")
Duel.LoadScript("archetype_setcode_constants.lua")

end

EDO_LIBS["debug_utility.lua"]=function() local _ENV=EDO_ENV
type=(function()
	local oldf=type
	return function(o)
		local tp=oldf(o)
		if tp~="userdata" then return tp
		elseif o.GetOriginalCode then return "Card"
		elseif o.KeepAlive then return "Group"
		elseif o.SetLabelObject then return "Effect"
		else return "userdata"
		end
	end
end)()

local locations={
	[LOCATION_DECK]='"LOCATION_DECK"',
	[LOCATION_HAND]='"LOCATION_HAND"',
	[LOCATION_MZONE]='"LOCATION_MZONE"',
	[LOCATION_SZONE]='"LOCATION_SZONE"',
	[LOCATION_GRAVE]='"LOCATION_GRAVE"',
	[LOCATION_REMOVED]='"LOCATION_REMOVED"',
	[LOCATION_EXTRA]='"LOCATION_EXTRA"',
	[LOCATION_FZONE]='"LOCATION_FZONE"',
	[LOCATION_PZONE]='"LOCATION_PZONE"'
}

local positions={
	[POS_FACEUP]='"POS_FACEUP"',
	[POS_FACEUP_ATTACK]='"POS_FACEUP_ATTACK"',
	[POS_FACEUP_DEFENSE]='"POS_FACEUP_DEFENSE"',
	[POS_FACEDOWN]='"POS_FACEDOWN"',
	[POS_FACEDOWN_ATTACK]='"POS_FACEDOWN_ATTACK"',
	[POS_FACEDOWN_DEFENSE]='"POS_FACEDOWN_DEFENSE"',
	[POS_ATTACK]='"POS_ATTACK"',
	[POS_DEFENSE]='"POS_DEFENSE"'
}

local types={
	[TYPE_MONSTER]='"TYPE_MONSTER"',
	[TYPE_SPELL]='"TYPE_SPELL"',
	[TYPE_TRAP]='"TYPE_TRAP"',
	[TYPE_NORMAL]='"TYPE_NORMAL"',
	[TYPE_EFFECT]='"TYPE_EFFECT"',
	[TYPE_FUSION]='"TYPE_FUSION"',
	[TYPE_RITUAL]='"TYPE_RITUAL"',
	[TYPE_TRAPMONSTER]='"TYPE_TRAPMONSTER"',
	[TYPE_SPIRIT]='"TYPE_SPIRIT"',
	[TYPE_UNION]='"TYPE_UNION"',
	[TYPE_GEMINI]='"TYPE_GEMINI"',
	[TYPE_TUNER]='"TYPE_TUNER"',
	[TYPE_SYNCHRO]='"TYPE_SYNCHRO"',
	[TYPE_TOKEN]='"TYPE_TOKEN"',
	[TYPE_QUICKPLAY]='"TYPE_QUICKPLAY"',
	[TYPE_CONTINUOUS]='"TYPE_CONTINUOUS"',
	[TYPE_EQUIP]='"TYPE_EQUIP"',
	[TYPE_FIELD]='"TYPE_FIELD"',
	[TYPE_COUNTER]='"TYPE_COUNTER"',
	[TYPE_FLIP]='"TYPE_FLIP"',
	[TYPE_TOON]='"TYPE_TOON"',
	[TYPE_XYZ]='"TYPE_XYZ"',
	[TYPE_PENDULUM]='"TYPE_PENDULUM"',
	[TYPE_SPSUMMON]='"TYPE_SPSUMMON"',
	[TYPE_LINK]='"TYPE_LINK"',
	[TYPE_SKILL]='"TYPE_SKILL"',
	[TYPE_ACTION]='"TYPE_ACTION"',
	[TYPE_PLUS]='"TYPE_PLUS"',
	[TYPE_MINUS]='"TYPE_MINUS"',
	[TYPE_ARMOR]='"TYPE_ARMOR"',
	[TYPE_MAXIMUM]='"TYPE_MAXIMUM"'
}

local attributes={
	[ATTRIBUTE_EARTH]='"ATTRIBUTE_EARTH"',
	[ATTRIBUTE_WATER]='"ATTRIBUTE_WATER"',
	[ATTRIBUTE_FIRE]='"ATTRIBUTE_FIRE"',
	[ATTRIBUTE_WIND]='"ATTRIBUTE_WIND"',
	[ATTRIBUTE_LIGHT]='"ATTRIBUTE_LIGHT"',
	[ATTRIBUTE_DARK]='"ATTRIBUTE_DARK"',
	[ATTRIBUTE_DIVINE]='"ATTRIBUTE_DIVINE"'
}

local races={
	[RACE_WARRIOR]='"RACE_WARRIOR"',
	[RACE_SPELLCASTER]='"RACE_SPELLCASTER"',
	[RACE_FAIRY]='"RACE_FAIRY"',
	[RACE_FIEND]='"RACE_FIEND"',
	[RACE_ZOMBIE]='"RACE_ZOMBIE"',
	[RACE_MACHINE]='"RACE_MACHINE"',
	[RACE_AQUA]='"RACE_AQUA"',
	[RACE_PYRO]='"RACE_PYRO"',
	[RACE_ROCK]='"RACE_ROCK"',
	[RACE_WINGEDBEAST]='"RACE_WINGEDBEAST"',
	[RACE_PLANT]='"RACE_PLANT"',
	[RACE_INSECT]='"RACE_INSECT"',
	[RACE_THUNDER]='"RACE_THUNDER"',
	[RACE_DRAGON]='"RACE_DRAGON"',
	[RACE_BEAST]='"RACE_BEAST"',
	[RACE_BEASTWARRIOR]='"RACE_BEASTWARRIOR"',
	[RACE_DINOSAUR]='"RACE_DINOSAUR"',
	[RACE_FISH]='"RACE_FISH"',
	[RACE_SEASERPENT]='"RACE_SEASERPENT"',
	[RACE_REPTILE]='"RACE_REPTILE"',
	[RACE_PSYCHIC]='"RACE_PSYCHIC"',
	[RACE_DIVINE]='"RACE_DIVINE"',
	[RACE_CREATORGOD]='"RACE_CREATORGOD"',
	[RACE_WYRM]='"RACE_WYRM"',
	[RACE_CYBERSE]='"RACE_CYBERSE"'
}

local link_markers={
	[LINK_MARKER_BOTTOM_LEFT]='"LINK_MARKER_BOTTOM_LEFT"',
	[LINK_MARKER_BOTTOM]='"LINK_MARKER_BOTTOM"',
	[LINK_MARKER_BOTTOM_RIGHT]='"LINK_MARKER_BOTTOM_RIGHT"',
	[LINK_MARKER_LEFT]='"LINK_MARKER_LEFT"',
	[LINK_MARKER_RIGHT]='"LINK_MARKER_RIGHT"',
	[LINK_MARKER_TOP_LEFT]='"LINK_MARKER_TOP_LEFT"',
	[LINK_MARKER_TOP]='"LINK_MARKER_TOP"',
	[LINK_MARKER_TOP_RIGHT]='"LINK_MARKER_TOP_RIGHT"'
}

local function formatProperty(prop,prop_name,table)
	local str=''
	if prop~=0 then
		str=str .. ', "'.. prop_name .. '": [ '
		local need_comma=false
		for _,prop in Auxiliary.BitSplit(prop) do
			if table[prop] then
				if not need_comma then need_comma=true
				else str=str .. ', ' end
				str=str .. table[prop]
			end
		end
		str=str .. ' ]'
	end
	return str
end

local function prettyPrintCardRaw(c,fullInfo)
	local str='{ "code": ' .. c:GetCode() .. ', "original_code": ' ..c:GetOriginalCode()
	local location=c:GetLocation()
	local sequence=c:GetSequence()
	if c:IsLocation(LOCATION_FZONE) then
		location=LOCATION_FZONE
		sequence=0
	elseif c:IsLocation(LOCATION_PZONE) then
		location=LOCATION_PZONE
		if sequence~=6 and sequence>=4 then sequence=1
		else sequence=0 end
	end
	str=str .. ', "controller": ' .. tostring(c:GetControler())
	str=str .. ', "location": ' .. tostring(locations[location])
	str=str .. ', "position": ' .. tostring(positions[c:GetPosition()])
	str=str .. ', "sequence": ' .. tostring(sequence)
	if not fullInfo then
		return str .. ' }'
	end
	str=str .. formatProperty(c:GetType(),'type',types)
	str=str .. formatProperty(c:GetAttribute(),'attribute',attributes)
	str=str .. formatProperty(c:GetRace(),'race',races)
	local monster=c:IsMonster()
	if monster then
		if c:HasLevel() then
			str=str .. ', "level": ' .. c:GetLevel()
		end
		if c:IsType(TYPE_XYZ) then
			str=str .. ', "rank": ' .. c:GetRank()
		end
		if c:IsType(TYPE_LINK) then
			str=str .. ', "link_rating": ' .. c:GetLink()
		end
	end
	str=str .. formatProperty(c:GetLinkMarker(),'link_marker',link_markers)
	if monster then
		str=str .. ', "attack": ' .. c:GetAttack()
		if not c:IsType(TYPE_LINK) then
			str=str .. ', "defense": ' .. c:GetDefense()
		end
	end
	return str .. ' }'
end

function Debug.CardToString(c)
	return 'Card: ' .. prettyPrintCardRaw(c,true)
end

local function prettyPrintGroupRaw(g)
	local len=#g
	local str='{ "size": ' .. len
	if len>0 then
		str=str .. ', "cards": [ '
		local need_comma=false
		for tc in g:Iter() do
			if not need_comma then need_comma=true
			else str=str .. ', ' end
			str=str .. prettyPrintCardRaw(tc,false)
		end
		str=str .. ' ]'
	end
	return str .. ' }'
end

function Group.__tostring(g)
	return 'Group: ' .. prettyPrintGroupRaw(g)
end
end

EDO_LIBS["deprecated_functions.lua"]=function() local _ENV=EDO_ENV
if not load then
	return
end
local function make_deprecated_function_alias(old_funcname,new_funcname)
	load(old_funcname .. [[= function(...)
		Debug.PrintStacktrace()
		Debug.Message("]] .. old_funcname .. [[ is deprecated, use ]] .. new_funcname .. [[ instead.")
		return load("return ]] .. new_funcname .. [[(...)")(...)
	end]],"make_deprecated_function_alias")()
end
local function make_deprecated_function_no_replacement(old_funcname,message)
	load(old_funcname .. [[=
		(function()
			local oldfunc=]] .. old_funcname .. [[
			return function(...)
				Debug.PrintStacktrace()
				Debug.Message("]] .. old_funcname .. [[ is deprecated and will be removed. ]] .. message .. [[")
				return oldfunc(...)
			end
		end)()]],"make_deprecated_function_no_replacement")()
end
local function make_deleted_replaced_function(old_funcname,new_funcname)
	load(old_funcname .. [[= function()
		error("]].. old_funcname ..[[ was deleted. Use ]] .. new_funcname .. [[ instead.",2)
	end]])()
end

local function make_deleted_function(funcname,message)
	load(funcname .. [[= function()
		error("]].. funcname ..[[ was removed. ]] .. message .. [[",2)
	end]])()
end

--Functions deprecated since version 41.0:
make_deprecated_function_no_replacement("Duel.GetEnvironment", "You should use Duel.IsEnvironment to check if a field spell is active on the field.")
make_deprecated_function_no_replacement("Duel.GetTributeCount", "You should use Duel.CheckTribute and relative functions to check if a monster can be tribute summoned.")
make_deprecated_function_alias("Auxiliary.selfbanishcost","Cost.SelfBanish")
make_deprecated_function_alias("Auxiliary.SelfBanishCost","Cost.SelfBanish")
make_deprecated_function_alias("Auxiliary.DiscardCost","Cost.Discard")
make_deprecated_function_alias("Auxiliary.dxmcostgen","Cost.DetachFromSelf")
make_deprecated_function_alias("Auxiliary.selfreleasecost","Cost.SelfRelease")
make_deprecated_function_alias("Auxiliary.SelfReleaseCost","Cost.SelfRelease")
make_deprecated_function_alias("Auxiliary.SelfTributeCost","Cost.SelfRelease")
make_deprecated_function_alias("Auxiliary.SelfToGraveCost","Cost.SelfToGrave")
make_deprecated_function_alias("Auxiliary.SelfToHandCost","Cost.SelfToHand")
make_deprecated_function_alias("Auxiliary.SelfToDeckCost","Cost.SelfToDeck")
make_deprecated_function_alias("Auxiliary.SelfToExtraCost","Cost.SelfToExtra")
make_deprecated_function_alias("Auxiliary.SelfDiscardCost","Cost.SelfDiscard")
make_deprecated_function_alias("Auxiliary.SelfDiscardToGraveCost","Cost.SelfDiscardToGrave")
make_deprecated_function_alias("Auxiliary.SelfRevealCost","Cost.SelfReveal")

--Functions deprecated since version 40.0 and deleted in 41.0:
make_deleted_replaced_function("Auxiliary.AskAny","Duel.AskAny")
make_deleted_replaced_function("Auxiliary.AskEveryone","Duel.AskEveryone")
make_deleted_replaced_function("Auxiliary.AnnounceAnotherAttribute","Duel.AnnounceAnotherAttribute")
make_deleted_replaced_function("Auxiliary.AnnounceAnotherRace","Duel.AnnounceAnotherRace")
make_deleted_replaced_function("Auxiliary.SelectEffect","Duel.SelectEffect")
make_deleted_replaced_function("Auxiliary.PlayFieldSpell","Duel.ActivateFieldSpell")
make_deleted_replaced_function("Auxiliary.CheckPendulumZones","Duel.CheckPendulumZones")
make_deleted_replaced_function("Auxiliary.nzatk","Card.HasNonZeroAttack")
make_deleted_replaced_function("Auxiliary.nzdef","Card.HasNonZeroDefense")
make_deleted_replaced_function("Auxiliary.disfilter1","Card.IsNegatableMonster")
make_deleted_replaced_function("Auxiliary.disfilter2","Card.IsNegatableSpellTrap")
make_deleted_replaced_function("Auxiliary.disfilter3","Card.IsNegatable")
make_deleted_replaced_function("Auxiliary.HasCounterListed","Card.ListsCounter")
make_deleted_replaced_function("Auxiliary.CanPlaceCounter","Card.PlacesCounter")
make_deleted_replaced_function("Auxiliary.EquipByEffectLimit","Card.EquipByEffectLimit")
make_deleted_replaced_function("Auxiliary.EquipByEffectAndLimitRegister","Card.EquipByEffectAndLimitRegister")
make_deleted_replaced_function("Auxiliary.IsMaterialListCode","Card.ListsCodeAsMaterial")
make_deleted_replaced_function("Auxiliary.IsMaterialListSetCard","Card.ListsArchetypeAsMaterial")
make_deleted_replaced_function("Auxiliary.IsArchetypeCodeListed","Card.ListsCodeWithArchetype")
make_deleted_replaced_function("Auxiliary.IsCodeListed","Card.ListsCode")
make_deleted_replaced_function("Auxiliary.IsCardTypeListed","Card.ListsCardType")
make_deleted_replaced_function("Auxiliary.HasListedSetCode","Card.ListsArchetype")
make_deleted_replaced_function("Auxiliary.IsGeminiState","Gemini.EffectStatusCondition")
make_deleted_replaced_function("Auxiliary.IsNotGeminiState","Auxiliary.NOT(Gemini.EffectStatusCondition)")
make_deleted_replaced_function("Auxiliary.GeminiNormalCondition","Gemini.NormalStatusCondition")
make_deleted_replaced_function("Auxiliary.EnableGeminiAttribute","Gemini.AddProcedure")
make_deleted_replaced_function("Auxiliary.EnableSpiritReturn","Spirit.AddProcedure")
make_deleted_replaced_function("Auxiliary.SpiritReturnReg","Spirit.SummonRegister")
make_deleted_replaced_function("Auxiliary.SpiritReturnOperation","Spirit.ReturnOperation")
make_deleted_replaced_function("Auxiliary.FilterFaceupFunction","Auxiliary.FaceupFilter")
make_deleted_replaced_function("Auxiliary.MZFilter","Card.IsInMainMZone")
make_deleted_replaced_function("Card.IsDifferentAttribute","Card.IsAttributeExcept")

--Deleted functions
make_deleted_function("Auxiliary.CallToken","Use Duel.LoadCardScript or Duel.LoadScript instead.")
make_deleted_function("Auxiliary.SpiritReturnCondition","Check Spirit.MandatoryReturnCondition and Spirit.OptionalReturnCondition for more details.")
make_deleted_function("Auxiliary.SpiritReturnTarget","Check Spirit.MandatoryReturnTarget and Spirit.OptionalReturnTarget for more details.")

end

EDO_LIBS["proc_equip.lua"]=function() local _ENV=EDO_ENV
--add procedure to equip spells equipping by rule
function Auxiliary.AddEquipProcedure(c,p,f,eqlimit,cost,tg,op,con,prop)
	--Note: p==0 is check equip spell controler, p==1 for opponent's, PLAYER_ALL for both player's monsters
	local property=prop or 0
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1068)
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET+EFFECT_FLAG_CONTINUOUS_TARGET+property)
	if con then
		e1:SetCondition(con)
	end
	if cost~=nil then
		e1:SetCost(cost)
	end
	e1:SetTarget(Auxiliary.EquipTarget(tg,p,f))
	e1:SetOperation(Auxiliary.EquipOperation(op))
	c:RegisterEffect(e1)
	--Equip limit
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_EQUIP_LIMIT)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	if eqlimit~=nil then
		e2:SetValue(eqlimit)
	else
		e2:SetValue(Auxiliary.EquipLimit(f))
	end
	c:RegisterEffect(e2)
	return e1
end
function Auxiliary.EquipLimit(f)
	return function(e,c)
				return not f or f(c,e,e:GetHandlerPlayer())
			end
end
function Auxiliary.EquipFilter(c,p,f,e,tp)
	return (p==PLAYER_ALL or c:IsControler(p)) and c:IsFaceup() and (not f or f(c,e,tp))
end
function Auxiliary.EquipTarget(tg,p,f)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
				local player=nil
				if p==0 then
					player=tp
				elseif p==1 then
					player=1-tp
				elseif p==PLAYER_ALL or p==nil then
					player=PLAYER_ALL
				end
				if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsFaceup() and Auxiliary.EquipFilter(chkc,player,f,e,tp) end
				if chk==0 then return player~=nil and Duel.IsExistingTarget(Auxiliary.EquipFilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil,player,f,e,tp) end
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
				local g=Duel.SelectTarget(tp,Auxiliary.EquipFilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil,player,f,e,tp)
				if tg then tg(e,tp,eg,ep,ev,re,r,rp,g:GetFirst()) end
				Duel.SetOperationInfo(0,CATEGORY_EQUIP,e:GetHandler(),1,0,0)
			end
end
function Auxiliary.EquipOperation(op)
	return	function(e,tp,eg,ep,ev,re,r,rp)
				local tc=Duel.GetFirstTarget()
				if tc:IsRelateToEffect(e) and tc:IsFaceup() then
					Duel.Equip(tp,e:GetHandler(),tc)
				end
				if op then op(e,tp,eg,ep,ev,re,r,rp) end
			end
end

end

EDO_LIBS["proc_fusion.lua"]=function() local _ENV=EDO_ENV
if not aux.FusionProcedure then
	aux.FusionProcedure = {}
	Fusion = aux.FusionProcedure
end
if not Fusion then
	Fusion = aux.FusionProcedure
end

local ForcedUseZone=nil
local function GetForcedZone(chkfnf)
	local zone=(chkfnf>>40)&0xff
	if zone==0 then zone=0xff end
	return zone
end

--The current reason effect that corresponds to the effect that is performing the fusion summon
Fusion.SummonEffect=nil
local function returnAndClearSummonEffect(value)
	Fusion.SummonEffect=nil
	return value
end

function Fusion.ParseMaterialTable(tab,mat)
	local named_mats={}
	local tmp_extramat_func=function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return (sub2 and c:IsHasEffect(511002961)) end
	local name_func=function(_tab) return function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return c:IsSummonCode(fc,sumtype,fc:GetControler(),table.unpack(_tab)) or (sub and c:CheckFusionSubstitute(fc)) or (sub2 and c:IsHasEffect(511002961)) end end
	local function_func=function(func) return function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return func(c,fc,sumtype,tp,sub,mg,sg,contact) end end
	local func=aux.FALSE
	for _,fmat in ipairs(tab) do
		if type(fmat)=="function" then
			func=aux.OR(func,aux.OR(function_func(fmat),tmp_extramat_func))
		else
			table.insert(named_mats,fmat)
			local addmat=true
			for index,value in ipairs(mat) do
				if value==fmat then
					addmat=false
				end
			end
			if addmat then table.insert(mat,fmat) end
		end
	end
	func=aux.AND(func,function(c) return not c:IsHasEffect(6205579) end)
	if #named_mats>0 then
		func=aux.OR(func,name_func(named_mats))
	end
	return func
end

--material_count: number of different names in material list
--material: names in material list
--Fusion monster, mixed materials
function Fusion.AddProcMix(c,sub,insf,...)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={...}
	local fun={}
	local mat={}
	for i=1,#val do
		if type(val[i])=='function' then
			fun[i]=function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return (val[i](c,fc,sumtype,tp,sub,mg,sg,contact) or (sub2 and c:IsHasEffect(511002961))) and not c:IsHasEffect(6205579) end
		elseif type(val[i])=='table' then
			fun[i]=Fusion.ParseMaterialTable(val[i],mat)
		else
			local addmat=true
			fun[i]=function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return c:IsSummonCode(fc,sumtype,fc:GetControler(),val[i]) or (sub and c:CheckFusionSubstitute(fc)) or (sub2 and c:IsHasEffect(511002961)) end
			for index, value in ipairs(mat) do
				if value==val[i] then
					addmat=false
				end
			end
			if addmat then table.insert(mat,val[i]) end
		end
	end
	if c.material_count==nil then
		local mt=c:GetMetatable()
		if #mat>0 then
			mt.material_count=#mat
			mt.material=mat
		end
		--for cards that check number of required materials (Ultra Poly/ Ancient Gear Chaos Fusion)
		mt.min_material_count=#val
		mt.max_material_count=#val
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Fusion.ConditionMix(insf,sub,table.unpack(fun)))
	e1:SetOperation(Fusion.OperationMix(insf,sub,table.unpack(fun)))
	c:RegisterEffect(e1)
	return {e1}
end
function Fusion.ConditionMix(insf,sub,...)
	--g:Material group(nil for Instant Fusion)
	--gc:Material already used
	--chkf: check field, default:PLAYER_NONE
	local funs={...}
	return	function(e,g,gc,chkfnf,summonEff)
				local mustg=nil
				local c=e:GetHandler()
				local tp=c:GetControler()
				if g==nil then
					mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,nil,REASON_FUSION)
					return insf and #mustg==0
				end
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				local sub=not listedmats and (sub or notfusion) and not contact
				local mg=g:Filter(Fusion.ConditionFilterMix,c,c,sub,sub,contact,sumtype,matcheck,tp,table.unpack(funs))
				mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				if not mg:Includes(mustg) or mustg:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype) then return returnAndClearSummonEffect(false) end
				if gc then
					if gc:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype)
						or gc:IsExists(aux.NOT(Fusion.ConditionFilterMix),1,nil,c,sub,sub,contact,sumtype,matcheck,tp,table.unpack(funs)) then
						return returnAndClearSummonEffect(false)
					end
					mustg:Merge(gc)
				end
				local sg=Group.CreateGroup()
				mg:Merge(mustg)
				return returnAndClearSummonEffect(mg:IsExists(Fusion.SelectMix,1,nil,tp,mg,sg,mustg,c,sub,sub,contact,sumtype,chkf,table.unpack(funs)))
			end
end
function Fusion.OperationMix(insf,sub,...)
	local funs={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkfnf,summonEff)
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local c=e:GetHandler()
				local tp=c:GetControler()
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local cancelable=(chkfnf&(FUSPROC_CONTACTFUS|FUSPROC_CANCELABLE))~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				local sub=not listedmats and (sub or notfusion) and not contact
				local mg=eg:Filter(Fusion.ConditionFilterMix,c,c,sub,sub,contact,sumtype,matcheck,tp,table.unpack(funs))
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,eg,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				local sg=Group.CreateGroup()
				if gc then
					mustg:Merge(gc)
				end
				for tc in aux.Next(mustg) do
					sg:AddCard(tc)
					if not contact and tc:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
						local eff={gc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
						for i=1,#eff do
							local f=eff[i]:GetValue()
							mg:Match(Auxiliary.HarmonizingMagFilter,tc,eff[i],f)
						end
					end
				end
				local p=tp
				local sfhchk=false
				if not contact and Duel.IsPlayerAffectedByEffect(tp,511004008) and Duel.SelectYesNo(1-tp,65) then
					p=1-tp
					Duel.ConfirmCards(1-tp,mg)
					if mg:IsExists(Card.IsLocation,1,nil,LOCATION_HAND) then sfhchk=true end
				end
				while #sg<#funs do
					Duel.Hint(HINT_SELECTMSG,p,HINTMSG_FMATERIAL)
					local tc=Group.SelectUnselect(mg:Filter(Fusion.SelectMix,sg,tp,mg,sg,mustg:Filter(aux.TRUE,sg),c,sub,sub,contact,sumtype,chkf,table.unpack(funs)),sg,p,false,cancelable and #sg==0,#funs,#funs)
					if not tc then break end
					if #mustg==0 or not mustg:IsContains(tc) then
						if not sg:IsContains(tc) then
							sg:AddCard(tc)
						else
							sg:RemoveCard(tc)
						end
					end
				end
				if sfhchk then Duel.ShuffleHand(tp) end
				Duel.SetFusionMaterial(sg)
				Fusion.SummonEffect=nil
			end
end
function Fusion.ConditionFilterMix(c,fc,sub,sub2,contact,sumtype,matcheck,tp,...)
	if matcheck~=0 and not matcheck(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) then return false end
	if not c:IsCanBeFusionMaterial(fc,sumtype) then return false end
	for i,f in ipairs({...}) do
		if f(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) then return true end
	end
	return false
end
function Fusion.CheckMix(c,mg,sg,fc,sub,sub2,contact,sumtype,tp,fun1,fun2,...)
	if fun2 then
		sg:AddCard(c)
		local res=false
		if fun1(c,fc,false,sub2,mg,sg,tp,contact,sumtype) then
			res=mg:IsExists(Fusion.CheckMix,1,sg,mg,sg,fc,sub,sub2,contact,sumtype,tp,fun2,...)
		elseif sub and fun1(c,fc,true,sub2,mg,sg,tp,contact,sumtype) then
			res=mg:IsExists(Fusion.CheckMix,1,sg,mg,sg,fc,false,sub2,contact,sumtype,tp,fun2,...)
		end
		sg:RemoveCard(c)
		return res
	else
		return fun1(c,fc,sub,sub2,mg,sg,tp,contact,sumtype)
	end
end
Fusion.CheckExact=nil
Fusion.CheckMin=nil
Fusion.CheckMax=nil
Fusion.CheckAdditional=nil
--if sg1 is subset of sg2 then not Fusion.CheckAdditional(tp,sg1,fc) -> not Fusion.CheckAdditional(tp,sg2,fc)
function Fusion.CheckMixGoal(tp,sg,fc,sub,sub2,contact,sumtype,chkf,...)
	local g=Group.CreateGroup()
	return sg:IsExists(Fusion.CheckMix,1,nil,sg,g,fc,sub,sub2,contact,sumtype,tp,...) and
		(chkf==PLAYER_NONE or (fc:IsLocation(LOCATION_EXTRA) and Duel.GetLocationCountFromEx(chkf,tp,sg,fc,ForcedUseZone) or Duel.GetMZoneCount(chkf,sg,tp))>0)
		and (not Fusion.CheckAdditional or Fusion.CheckAdditional(tp,sg,fc,sumtype,tp))
end
function Fusion.SelectMix(c,tp,mg,sg,mustg,fc,sub,sub2,contact,sumtype,chkf,...)
	local res
	local totalcount=#{...}
	local mustgcount=#mustg
	if mustgcount>totalcount then return false end
	if (Fusion.CheckExact and (Fusion.CheckExact~=totalcount or mustgcount>Fusion.CheckExact)) then return false end
	if (Fusion.CheckMax and (Fusion.CheckMax<totalcount or mustgcount>Fusion.CheckMax)) then return false end
	if (Fusion.CheckMin and Fusion.CheckMin>totalcount) then return false end
	-- local rg=Group.CreateGroup()
	local mg2=mg:Clone()
	--c has the fusion limit
	if not contact and c:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
		local eff={c:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
		for i,f in ipairs(eff) do
			if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then
				return false
			end
			local sg2=mg2:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
			-- rg:Merge(sg2)
			mg2:Sub(sg2)
			if mustgcount>0 and not mg2:Includes(mustg) then
				return false
			end
		end
	end
	--A card in the selected group has the fusion lmit
	if not contact then
		local g2=sg:Filter(Card.IsHasEffect,nil,EFFECT_FUSION_MAT_RESTRICTION)
		for tc in aux.Next(g2) do
			local eff={tc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
			for i,f in ipairs(eff) do
				if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then
					return false
				end
			end
		end
	end
	-- mg2:Sub(rg)
	sg:AddCard(c)
	if #sg<totalcount then
		res=mg2:IsExists(Fusion.SelectMix,1,sg,tp,mg2,sg,mustg-sg,fc,sub,sub2,contact,sumtype,chkf,...)
	else
		res=Fusion.CheckMixGoal(tp,sg,fc,sub,sub2,contact,sumtype,chkf,...)
		--This is the end of the recursion
		res=res and sg:Includes(mustg)
	end
	sg:RemoveCard(c)
	-- mg2:Merge(rg)
	return res
end
--Fusion monster, mixed material * minc to maxc + material + ...
function Fusion.AddProcMixRep(c,sub,insf,fun1,minc,maxc,...)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={fun1,...}
	local fun={}
	local mat={}
	for i=1,#val do
		if type(val[i])=='function' then
			fun[i]=function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return (val[i](c,fc,sumtype,tp,sub,mg,sg,contact) or (sub2 and c:IsHasEffect(511002961))) and not c:IsHasEffect(6205579) end
		elseif type(val[i])=='table' then
			fun[i]=Fusion.ParseMaterialTable(val[i],mat)
		else
			local addmat=true
			fun[i]=function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return c:IsSummonCode(fc,sumtype,fc:GetControler(),val[i]) or (sub and c:CheckFusionSubstitute(fc)) or (sub2 and c:IsHasEffect(511002961)) end
			for index, value in ipairs(mat) do
				if value==val[i] then
					addmat=false
				end
			end
			if addmat then table.insert(mat,val[i]) end
		end
	end
	if c.material_count==nil then
		local mt=c:GetMetatable()
		if #mat>0 then
			mt.material_count=#mat
			mt.material=mat
		end
		mt.min_material_count=minc+#{...}
		mt.max_material_count=maxc+#{...}
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Fusion.ConditionMixRep(insf,sub,fun[1],minc,maxc,table.unpack(fun,2)))
	e1:SetOperation(Fusion.OperationMixRep(insf,sub,fun[1],minc,maxc,table.unpack(fun,2)))
	c:RegisterEffect(e1)
	return {e1}
end
function Fusion.ConditionMixRep(insf,sub,fun1,minc,maxc,...)
	local funs={...}
	return	function(e,g,gc,chkfnf,summonEff)
				local mustg=nil
				local c=e:GetHandler()
				local tp=c:GetControler()
				if g==nil then
					if not insf then return false end
					return #(Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,nil,REASON_FUSION))==0
				end
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				mustg=Auxiliary.GetMustBeMaterialGroup(tp,eg,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				local sub=not listedmats and (sub or notfusion) and not contact
				local mg=g:Filter(Fusion.ConditionFilterMix,c,c,sub,sub,contact,sumtype,matcheck,tp,fun1,table.unpack(funs))
				if not mg:Includes(mustg) or mustg:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype) then return returnAndClearSummonEffect(false) end
				if gc then
					if gc:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype)
						or gc:IsExists(aux.NOT(Fusion.ConditionFilterMix),1,nil,c,sub,sub,contact,sumtype,matcheck,tp,fun1,table.unpack(funs)) then
						return returnAndClearSummonEffect(false)
					end
					mustg:Merge(gc)
				end
				local sg=Group.CreateGroup()
				mg:Merge(mustg)
				return returnAndClearSummonEffect(mg:IsExists(Fusion.SelectMixRep,1,nil,tp,mg,sg,mustg,c,sub,sub,contact,sumtype,chkf,fun1,minc,maxc,table.unpack(funs)))
			end
end
function Fusion.OperationMixRep(insf,sub,fun1,minc,maxc,...)
	local funs={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkfnf,summonEff)
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local c=e:GetHandler()
				local tp=c:GetControler()
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local cancelable=(chkfnf&(FUSPROC_CONTACTFUS|FUSPROC_CANCELABLE))~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				local sub=not listedmats and (sub or notfusion) and not contact
				local sg=Group.CreateGroup()
				local mg=eg:Filter(Fusion.ConditionFilterMix,c,c,sub,sub,contact,sumtype,matcheck,tp,fun1,table.unpack(funs))
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,eg,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				if not mg:Includes(mustg) or mustg:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype) then return returnAndClearSummonEffect(false) end
				if gc then
					mustg:Merge(gc)
				end
				sg:Merge(mustg)
				local p=tp
				local sfhchk=false
				if not contact and Duel.IsPlayerAffectedByEffect(tp,511004008) and Duel.SelectYesNo(1-tp,65) then
					p=1-tp
					Duel.ConfirmCards(1-tp,mg)
					if mg:IsExists(Card.IsLocation,1,nil,LOCATION_HAND) then sfhchk=true end
				end
				while #sg<maxc+#funs do
					local cg=mg:Filter(Fusion.SelectMixRep,sg,tp,mg,sg,mustg,c,sub,sub,contact,sumtype,chkf,fun1,minc,maxc,table.unpack(funs))
					if #cg==0 then break end
					local finish=Fusion.CheckMixRepGoal(tp,sg,mustg,c,sub,sub,contact,sumtype,chkf,fun1,minc,maxc,table.unpack(funs)) and not Fusion.CheckExact and not (Fusion.CheckMin and #sg<Fusion.CheckMin)
					local cancel=(cancelable and #sg==0)
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FMATERIAL)
					local tc=Group.SelectUnselect(cg,sg,p,finish,cancel)
					if not tc then break end
					if #mustg==0 or not mustg:IsContains(tc) then
						if not sg:IsContains(tc) then
							sg:AddCard(tc)
						else
							sg:RemoveCard(tc)
						end
					end
				end
				if sfhchk then Duel.ShuffleHand(tp) end
				Duel.SetFusionMaterial(sg)
				Fusion.SummonEffect=nil
			end
end
function Fusion.CheckMixRep(sg,fun2Materials,fc,sub,sub2,contact,sumtype,chkf,tp,fun1,minc,maxc,fun2,...)
	if fun2 then
		return sg:IsExists(Fusion.CheckMixRepFilter,1,fun2Materials,sg,fun2Materials,fc,sub,sub2,contact,sumtype,chkf,tp,fun1,minc,maxc,fun2,...)
	else
		local totalMaterials=sg+fun2Materials
		local ct1=sg:FilterCount(fun1,fun2Materials,fc,sub,sub2,totalMaterials,totalMaterials,tp,contact,sumtype)
		local ct2=sg:FilterCount(fun1,fun2Materials,fc,false,sub2,totalMaterials,totalMaterials,tp,contact,sumtype)
		return ct1==#sg-#fun2Materials and ct1-ct2<=1
	end
end
function Fusion.CheckMixRepFilter(c,sg,g,fc,sub,sub2,contact,sumtype,chkf,tp,fun1,minc,maxc,fun2,...)
	if fun2(c,fc,sub,sub2,sg,(g+c),tp,contact,sumtype) then
		g:AddCard(c)
		local sub=sub and fun2(c,fc,false,sub2,sg,g,tp,contact,sumtype)
		local res=Fusion.CheckMixRep(sg,g,fc,sub,sub2,contact,sumtype,chkf,tp,fun1,minc,maxc,...)
		g:RemoveCard(c)
		return res
	end
	return false
end
function Fusion.CheckMixRepGoal(tp,sg,mustg,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	if #sg<minc+#{...} or #sg>maxc+#{...} then return false end
	local g=Group.CreateGroup()
	return Fusion.CheckMixRep(sg,g,fc,sub,sub2,contact,sumtype,chkf,tp,fun1,minc,maxc,...) and (chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(chkf,tp,sg,fc,ForcedUseZone)>0)
		and (not Fusion.CheckAdditional or Fusion.CheckAdditional(tp,sg,fc,sumtype,tp))
end
function Fusion.CheckMixRepTemplate(c,cond,tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	for i,f in ipairs({...}) do
		if f(c,fc,sub,sub2,mg,(g+c),tp,contact,sumtype) then
			g:AddCard(c)
			local sub=sub and f(c,fc,false,sub2,mg,g,tp,contact,sumtype)
			local t={...}
			table.remove(t,i)
			local res=cond(tp,mg,sg,mustg-c,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,table.unpack(t))
			g:RemoveCard(c)
			if res then return true end
		end
	end
	if maxc>0 then
		if fun1(c,fc,sub,sub2,mg,(g+c),tp,contact,sumtype) then
			g:AddCard(c)
			local sub=sub and fun1(c,fc,false,sub2,mg,g,tp,contact,sumtype)
			local res=cond(tp,mg,sg,mustg-c,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc-1,maxc-1,...)
			g:RemoveCard(c)
			if res then return true end
		end
	end
	return false
end
function Fusion.CheckMixRepSelectedCond(tp,mg,sg,mustg,g,...)
	if #g<#sg then
		return sg:IsExists(Fusion.CheckMixRepSelected,1,g,tp,mg,sg,mustg,g,...)
	else
		return Fusion.CheckSelectMixRep(tp,mg,sg,mustg,g,...)
	end
end
function Fusion.CheckMixRepSelected(c,...)
	return Fusion.CheckMixRepTemplate(c,Fusion.CheckMixRepSelectedCond,...)
end
function Fusion.CheckSelectMixRep(tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	if Fusion.CheckAdditional and not Fusion.CheckAdditional(tp,g,fc,sumtype,tp) then return false end
	if chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(chkf,tp,g,fc,ForcedUseZone)>0 then
		if minc<=0 and #{...}==0 and g:Includes(mustg) then return true end
		return mg:IsExists(Fusion.CheckSelectMixRepAll,1,g,tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	else
		return mg:IsExists(Fusion.CheckSelectMixRepM,1,g,tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	end
end
function Fusion.CheckSelectMixRepAll(c,tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,fun2,...)
	if fun2 then
		if fun2(c,fc,sub,sub2,mg,(g+c),tp,contact,sumtype) then
			g:AddCard(c)
			local sub=sub and fun2(c,fc,false,sub2,mg,g,tp,contact,sumtype)
			local res=Fusion.CheckSelectMixRep(tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
			g:RemoveCard(c)
			return res
		end
	elseif maxc>0 and fun1(c,fc,sub,sub2,mg,(g+c),tp,contact,sumtype) then
		g:AddCard(c)
		local sub=sub and fun1(c,fc,false,sub2,mg,g,tp,contact,sumtype)
		local res=Fusion.CheckSelectMixRep(tp,mg,sg,mustg,g,fc,sub,sub2,contact,sumtype,chkf,fun1,minc-1,maxc-1)
		g:RemoveCard(c)
		return res
	end
	return false
end
function Fusion.CheckSelectMixRepM(c,tp,...)
	return c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)
		and Fusion.CheckMixRepTemplate(c,Fusion.CheckSelectMixRep,tp,...)
end
function Fusion.SelectMixRep(c,tp,mg,sg,mustg,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...)
	local mg2=mg:Clone()
	local totalcount=#{...}
	local mustgcount=#mustg
	-- local rg=Group.CreateGroup()
	if Fusion.CheckExact then
		if Fusion.CheckExact<(minc+totalcount) or mustgcount>Fusion.CheckExact then return false end
		maxc=Fusion.CheckExact-totalcount
		minc=Fusion.CheckExact-totalcount
	end
	if Fusion.CheckMax then
		if Fusion.CheckMax<(minc+totalcount) or mustgcount>Fusion.CheckMax then return false end
		maxc=math.min(maxc,Fusion.CheckMax-totalcount)
	end
	if Fusion.CheckMin then
		if Fusion.CheckMin>(maxc+totalcount) then return false end
		minc=math.max(minc,Fusion.CheckMin-totalcount)
	end
	--c has the fusion limit
	if not contact and c:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
		local eff={c:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
		for i,f in ipairs(eff) do
			if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then
				-- mg:Merge(rg)
				return false
			end
			local sg2=mg2:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
			-- rg:Merge(sg2)
			mg2:Sub(sg2)
			if mustgcount>0 and not mg2:Includes(mustg) then
				return false
			end
		end
	end
	--A card in the selected group has the fusion lmit
	if not contact then
		local g2=sg:Filter(Card.IsHasEffect,nil,EFFECT_FUSION_MAT_RESTRICTION)
		for tc in aux.Next(g2) do
			local eff={tc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
			for i,f in ipairs(eff) do
				if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then
					-- mg:Merge(rg)
					return false
				end
			end
		end
	end
	sg:AddCard(c)
	local res=false
	if Fusion.CheckAdditional and not Fusion.CheckAdditional(tp,sg,fc,sumtype,tp) then
		res=false
	elseif Fusion.CheckMixRepGoal(tp,sg,mustg,fc,sub,sub2,contact,sumtype,chkf,fun1,minc,maxc,...) then
		res=true
	else
		local g=Group.CreateGroup()
		res=Fusion.FindMixRep(tp,mg2,sg,mustg,fc,sub,sub2,contact,sumtype,ForcedUseZone,chkf,fun1,minc,maxc,...)
	end
	sg:RemoveCard(c)
	-- mg:Merge(rg)
	return res
end


function Fusion.AddProcMixRepUnfix(c,sub,insf,...)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={...}
	local fun={}
	local mat={}
	local minc=0
	local maxc=0
	for i=1,#val do
		local f=val[i]
		if type(f[1])=='function' then
			fun[i]={function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype)
			return (f[1](c,fc,sumtype,tp,sub,mg,sg,contact) or (sub2 and c:IsHasEffect(511002961))) and not c:IsHasEffect(6205579) end,f[2], f[3]}
		elseif type(f[1])=='table' then
			fun[i]={Fusion.ParseMaterialTable(f[1],mat),f[2],f[3]}
		else
			local addmat=true
			fun[i]={function(c,fc,sub,sub2,mg,sg,tp,contact,sumtype) return c:IsSummonCode(fc,sumtype,fc:GetControler(),f[1]) or (sub and c:CheckFusionSubstitute(fc)) or (sub2 and c:IsHasEffect(511002961)) end,f[2], f[3]}
			for index, value in ipairs(mat) do
				if value==f[1] then
					addmat=false
				end
			end
			if addmat then table.insert(mat,f[1]) end
		end
		minc=minc+f[2]
		maxc=maxc+f[3]
	end
	if c.material_count==nil then
		local mt=c:GetMetatable()
		if #mat>0 then
			mt.material_count=#mat
			mt.material=mat
		end
		mt.min_material_count=#{...}
		mt.max_material_count=#{...}
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_FUSION_MATERIAL)
	e1:SetCondition(Fusion.ConditionMixRepUnfix(insf,sub,minc,maxc,table.unpack(fun)))
	e1:SetOperation(Fusion.OperationMixRepUnfix(insf,sub,minc,maxc,table.unpack(fun)))
	c:RegisterEffect(e1)
end
function Fusion.ConditionMixRepUnfix(insf,sub,minc,maxc,...)
	--g:Material group(nil for Instant Fusion)
	--gc:Material already used
	--chkf: check field, default:PLAYER_NONE
	local funs={...}
	return	function(e,g,gc,chkfnf,summonEff)
				local mustg=nil
				if g==nil then
					mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,nil,REASON_FUSION)
					return insf and #mustg==0
				end
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local c=e:GetHandler()
				local tp=c:GetControler()
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				local sub=not listedmats and (sub or notfusion) and not contact
				local mg=g:Filter(Fusion.ConditionFilterMixRepUnfix,c,c,sub,sub,contact,sumtype,tp,table.unpack(funs))
				mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				if not mg:Includes(mustg) or mustg:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype) then return returnAndClearSummonEffect(false) end
				if gc then
					if gc:IsExists(aux.NOT(Card.IsCanBeFusionMaterial),1,nil,c,sumtype) then return returnAndClearSummonEffect(false) end
					mustg:Merge(gc)
				end
				local sg=Group.CreateGroup()
				mg:Merge(mustg)
				return returnAndClearSummonEffect(mg:IsExists(Fusion.SelectMixRepUnfix,1,nil,tp,mg,sg,mustg,c,sub,sub,minc,maxc,chkf,table.unpack(funs)))
			end
end
function Fusion.OperationMixRepUnfix(insf,sub,minc,maxc,...)
	local funs={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,gc,chkfnf,summonEff)
				Fusion.SummonEffect=summonEff
				local chkf=chkfnf&0xff
				ForcedUseZone=GetForcedZone(chkfnf)
				local c=e:GetHandler()
				local tp=c:GetControler()
				local notfusion=(chkfnf&FUSPROC_NOTFUSION)~=0
				local contact=(chkfnf&FUSPROC_CONTACTFUS)~=0
				local cancelable=(chkfnf&(FUSPROC_CONTACTFUS|FUSPROC_CANCELABLE))~=0
				local listedmats=(chkfnf&FUSPROC_LISTEDMATS)~=0
				local sumtype=SUMMON_TYPE_FUSION|MATERIAL_FUSION
				if listedmats then
					sumtype=0
				elseif contact or notfusion then
					sumtype=MATERIAL_FUSION
				end
				local matcheck=e:GetValue()
				local sub=not listedmats and (sub or notfusion) and not contact
				local mg=eg:Filter(Fusion.ConditionFilterMixRepUnfix,c,c,sub,sub,contact,sumtype,tp,table.unpack(funs))
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,eg,tp,c,mg,REASON_FUSION)
				if contact then mustg:Clear() end
				local sg=Group.CreateGroup()
				if gc then
					mustg:Merge(gc)
				end
				for tc in aux.Next(mustg) do
					sg:AddCard(tc)
					if not contact and tc:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
						local eff={gc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
						for i=1,#eff do
							local f=eff[i]:GetValue()
							mg:Match(aux.NOT(Auxiliary.HarmonizingMagFilter),tc,eff[i],f)
						end
					end
				end
				local p=tp
				local sfhchk=false
				if not contact and Duel.IsPlayerAffectedByEffect(tp,511004008) and Duel.SelectYesNo(1-tp,65) then
					p=1-tp
					Duel.ConfirmCards(1-tp,mg)
					if mg:IsExists(Card.IsLocation,1,nil,LOCATION_HAND) then sfhchk=true end
				end
				while #sg<maxc do
					Duel.Hint(HINT_SELECTMSG,p,HINTMSG_FMATERIAL)
					local cg=mg:Filter(Fusion.SelectMixRepUnfix,sg,tp,mg,sg,mustg:Filter(aux.TRUE,sg),c,sub,sub,minc,maxc,chkf,table.unpack(funs))
					if #cg==0 then break end
					local finish=(sg:IsExists(Fusion.CheckMixRepUnfixSelected,1,nil,tp,sg,sg,mustg,Group.CreateGroup(),c,sub,sub2,chkf,minc,maxc,table.unpack(funs))) and not Fusion.CheckExact
					local cancel=(cancelable and #sg==0) and not Fusion.CheckExact
					local tc=Group.SelectUnselect(cg,sg,p,finish,cancel,minc,maxc)
					if not tc then break end
					if #mustg==0 or not mustg:IsContains(tc) then
						if not sg:IsContains(tc) then
							sg:AddCard(tc)
						else
							sg:RemoveCard(tc)
						end
					end
				end
				if sfhchk then Duel.ShuffleHand(tp) end
				Duel.SetFusionMaterial(sg)
				Fusion.SummonEffect=nil
			end
end
function Fusion.ConditionFilterMixRepUnfix(c,fc,sub,sub,contact,sumtype,tp,...)
	if not c:IsCanBeFusionMaterial(fc,sumtype) then return false end
	for i,f in ipairs({...}) do
		if f[1](c,fc,sub,sub2,mg,sg,tp) then return true end
	end
	return false
end
function Fusion.CheckMixRepUnfixTemplate(c,cond,tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	if maxc==0 then return false end
	for i,f in ipairs({...}) do
		if f[1](c,fc,sub,sub2,mg,sg,tp) then
			g:AddCard(c)
			local sub=sub and f[1](c,fc,false,sub2,mg,sg,tp)
			local t={...}
			local min=f[2]-1
			local max=f[3]-1
			if max>0 then
				t[i]={f[1],min,max}
			else
				table.remove(t,i)
			end
			local mina=minc
			if min>=0 then
				mina=mina-1
			end
			local res=cond(tp,mg,sg,mustg,g,fc,sub,sub2,chkf,mina,maxc-1,table.unpack(t))
			if not res and min<1 then
				if max<1 then
					table.remove(t,i)
				end
				res=cond(tp,mg,sg,mustg,g,fc,sub,sub2,chkf,mina,maxc-1,table.unpack(t))
			end
			g:RemoveCard(c)
			if res then return true end
		end
	end
	return false
end
function Fusion.CheckMixRepUnfixSelectedCond(tp,mg,sg,mustg,g,...)
	if #g<#sg then
		return sg:IsExists(Fusion.CheckMixRepUnfixSelected,1,g,tp,mg,sg,mustg,g,...)
	else
		return Fusion.CheckSelectMixRepUnfix(tp,mg,sg,mustg,g,...)
	end
end
function Fusion.CheckMixRepUnfixSelected(c,...)
	return Fusion.CheckMixRepUnfixTemplate(c,Fusion.CheckMixRepUnfixSelectedCond,...)
end
function Fusion.CheckSelectMixRepUnfix(tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	if Fusion.CheckAdditional and not Fusion.CheckAdditional(tp,g,fc,sumtype,tp) then return false end
	if chkf==PLAYER_NONE or Duel.GetLocationCountFromEx(chkf,tp,g,fc,ForcedUseZone)>0 then
		if minc<=0 and g:Includes(mustg) then return true end
		return mg:IsExists(Fusion.CheckSelectMixRepUnfixAll,1,g,tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	else
		return mg:IsExists(Fusion.CheckSelectMixRepUnfixM,1,g,tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	end
end
function Fusion.CheckSelectMixRepUnfixAll(c,tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	if maxc==0 then return false end
	--Second layer check for harmonizing magician, checking teh possible selected group for the fusion summon
	local mg2=mg:Clone()
	if not contact then
		if c:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
			local eff={c:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
			for _,fun in ipairs(eff) do
				if (sg+g):IsExists(Auxiliary.HarmonizingMagFilter,1,c,fun,fun:GetValue()) then
					return false
				end
				local sg2=mg2:Filter(Auxiliary.HarmonizingMagFilter,nil,fun,fun:GetValue())
				mg2:Sub(sg2)
			end
		end
		local g2=(sg+g):Filter(Card.IsHasEffect,nil,EFFECT_FUSION_MAT_RESTRICTION)
		for tc in aux.Next(g2) do
			local eff={tc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
			for _,fun in ipairs(eff) do
				if Auxiliary.HarmonizingMagFilter(c,fun,fun:GetValue()) then
					return false
				end
			end
		end
	end
	for i,f in ipairs({...}) do
		if f[1](c,fc,sub,sub2,mg2,sg,tp) then
			g:AddCard(c)
			local sub=sub and f[1](c,fc,false,sub2,mg2,sg,tp)
			local t={...}
			local min=f[2]-1
			local max=f[3]-1
			if max>0 then
				t[i]={f[1],min,max}
			else
				table.remove(t,i)
			end
			local mina=minc
			if min>=0 then
				mina=mina-1
			end
			local res=Fusion.CheckSelectMixRepUnfix(tp,mg2,sg,mustg,g,fc,sub,sub2,chkf,mina,maxc-1,table.unpack(t))
			if not res and min<1 then
				if max<1 then
					table.remove(t,i)
				end
				res=Fusion.CheckSelectMixRepUnfix(tp,mg2,sg,mustg,g,fc,sub,sub2,chkf,mina,maxc-1,table.unpack(t))
			end
			g:RemoveCard(c)
			if res then return true end
		end
	end
	return false
end
function Fusion.CheckSelectMixRepUnfixM(c,tp,...)
	return c:IsControler(tp) and c:IsLocation(LOCATION_MZONE)
		and Fusion.CheckMixRepUnfixTemplate(c,Fusion.CheckSelectMixRepUnfix,tp,...)
end
function Fusion.SelectMixRepUnfix(c,tp,mg,sg,mustg,fc,sub,sub2,minc,maxc,chkf,...)
	local rg=Group.CreateGroup()
	if Fusion.CheckExact then
		if Fusion.CheckExact<minc or #mustg>Fusion.CheckExact then return false end
		maxc=Fusion.CheckExact
		minc=Fusion.CheckExact
	end
	--First layer check for harmonizing magician, checking only the selected group given when the function is called
	--c has the fusion limit
	if c:IsHasEffect(EFFECT_FUSION_MAT_RESTRICTION) then
		local eff={c:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
		for i,f in ipairs(eff) do
			if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then
				mg:Merge(rg)
				return false
			end
			local sg2=mg:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
			rg:Merge(sg2)
			mg:Sub(sg2)
		end
	end
	--A card in the selected group has the fusion lmit
	local g2=sg:Filter(Card.IsHasEffect,nil,EFFECT_FUSION_MAT_RESTRICTION)
	for tc in aux.Next(g2) do
		local eff={tc:GetCardEffect(EFFECT_FUSION_MAT_RESTRICTION)}
		for i,f in ipairs(eff) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then
				mg:Merge(rg)
				return false
			end
		end
	end
	sg:AddCard(c)
	local res=false
	if Fusion.CheckAdditional and not Fusion.CheckAdditional(tp,sg,fc,sumtype,tp) then
		res=false
	else
		local g=Group.CreateGroup()
		res=sg:IsExists(Fusion.CheckMixRepUnfixSelected,1,nil,tp,mg,sg,mustg,g,fc,sub,sub2,chkf,minc,maxc,...)
	end
	sg:RemoveCard(c)
	mg:Merge(rg)
	return res
end

Fusion.CreateContactProc = aux.FunctionWithNamedArgs(
function(c,group,op,sumcon,condition,sumtype,desc,cannotBeLizard,summonToPlayer,summonToZones)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return nil end
	local mt=c.__index
	local t={}
	if mt.contactfus then
		t=mt.contactfus
	end
	t[c]=true
	mt.contactfus=t
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	if not desc then
		e1:SetDescription(2)
	else
		e1:SetDescription(desc)
	end
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	local effectFlag=EFFECT_FLAG_UNCOPYABLE
	e1:SetRange(LOCATION_EXTRA)
	if summonToPlayer then
		e1:SetTargetRange(POS_FACEUP,summonToPlayer)
		effectFlag=effectFlag|EFFECT_FLAG_SPSUM_PARAM
	end
	e1:SetProperty(effectFlag)
	if summonToZones then
		sumtype=sumtype or 0
		e1:SetValue(function(e,c)
			return sumtype,summonToZones,true
		end)
	elseif sumtype then
		e1:SetValue(sumtype)
	end
	e1:SetCondition(Fusion.ContactCon(group,condition,summonToPlayer,summonToZones))
	e1:SetTarget(Fusion.ContactTg(group,summonToPlayer,summonToZones))
	e1:SetOperation(Fusion.ContactOp(op))
	local e2=nil
	if sumcon then
		--spsummon condition
		e2=Effect.CreateEffect(c)
		e2:SetType(EFFECT_TYPE_SINGLE)
		e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
		e2:SetCode(EFFECT_SPSUMMON_CONDITION)
		if type(sumcon)=='function' then
			e2:SetValue(sumcon)
		end
	end
	--lizard check
	if cannotBeLizard~=false then
		Auxiliary.addLizardCheck(c)
	end
	return e1,e2
end,"handler","materialFilter","materialOperation","sumcon","condition","sumtype","desc","cannotBeLizard","summonToPlayer","summonToZones")

function Fusion.AddContactProc(c,...)
	local tab=type(c)=="table"
	local e1,e2=Fusion.CreateContactProc(tab and c or c,...)
	c=(tab and c["handler"] or c)
	if e1 then c:RegisterEffect(e1) end
	if e2 then c:RegisterEffect(e2) end
end
function Fusion.ContactCon(f,fcon,summonToPlayer,summonToZones)
	return function(e,c)
		if c==nil then return true end
		local m=f(e:GetHandlerPlayer())
		local chkp=summonToPlayer==1 and (1-c:GetControler()) or c:GetControler()
		local chkf=chkp|FUSPROC_CONTACTFUS|((summonToZones and summonToZones or 0)<<40)
		local res=c:IsFacedown() and c:CheckFusionMaterial(m,nil,chkf) and (not fcon or fcon(e:GetHandlerPlayer()))
		return res
	end
end
function Fusion.ContactTg(f,summonToPlayer,summonToZones)
	return function(e,tp,eg,ep,ev,re,r,rp)
		local m=f(tp)
		local chkp=summonToPlayer==1 and (1-tp) or tp
		local chkf=chkp|FUSPROC_CONTACTFUS|((summonToZones and summonToZones or 0)<<40)
		local sg=Duel.SelectFusionMaterial(tp,e:GetHandler(),m,nil,chkf)
		if #sg>0 then
			e:SetLabelObject(sg)
			return true
		else return false end
	end
end
function Fusion.ContactOp(f)
	return function(e,tp,eg,ep,ev,re,r,rp,c)
		local g=e:GetLabelObject()
		c:SetMaterial(g)
		f(g,tp,c)
	end
end
--Fusion monster, name + name
function Fusion.AddProcCode2(c,code1,code2,sub,insf)
	return Fusion.AddProcMix(c,sub,insf,code1,code2)
end
--Fusion monster, name + name + name
function Fusion.AddProcCode3(c,code1,code2,code3,sub,insf)
	return Fusion.AddProcMix(c,sub,insf,code1,code2,code3)
end
--Fusion monster, name + name + name + name
function Fusion.AddProcCode4(c,code1,code2,code3,code4,sub,insf)
	return Fusion.AddProcMix(c,sub,insf,code1,code2,code3,code4)
end
--Fusion monster, name * n
function Fusion.AddProcCodeRep(c,code1,cc,sub,insf)
	local code={}
	for i=1,cc do
		code[i]=code1
	end
	return Fusion.AddProcMix(c,sub,insf,table.unpack(code))
end
--Fusion monster, name * minc to maxc
function Fusion.AddProcCodeRep2(c,code1,minc,maxc,sub,insf)
	return Fusion.AddProcMixRep(c,sub,insf,code1,minc,maxc)
end
--Fusion monster, name + condition * n
function Fusion.AddProcCodeFun(c,code1,f,cc,sub,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f
	end
	return Fusion.AddProcMix(c,sub,insf,code1,table.unpack(fun))
end
--Fusion monster, condition + condition
function Fusion.AddProcFun2(c,f1,f2,insf)
	return Fusion.AddProcMix(c,false,insf,f1,f2)
end
--Fusion monster, condition * n
function Fusion.AddProcFunRep(c,f,cc,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f
	end
	return Fusion.AddProcMix(c,false,insf,table.unpack(fun))
end
--Fusion monster, condition * minc to maxc
function Fusion.AddProcFunRep2(c,f,minc,maxc,insf)
	return Fusion.AddProcMixRep(c,false,insf,f,minc,maxc)
end
--Fusion monster, condition1 + condition2 * n
function Fusion.AddProcFunFun(c,f1,f2,cc,insf)
	local fun={}
	for i=1,cc do
		fun[i]=f2
	end
	return Fusion.AddProcMix(c,false,insf,f1,table.unpack(fun))
end
--Fusion monster, condition1 + condition2 * minc to maxc
function Fusion.AddProcFunFunRep(c,f1,f2,minc,maxc,insf)
	return Fusion.AddProcMixRep(c,false,insf,f2,minc,maxc,f1)
end
--Fusion monster, name + condition * minc to maxc
function Fusion.AddProcCodeFunRep(c,code1,f,minc,maxc,sub,insf)
	return Fusion.AddProcMixRep(c,sub,insf,f,minc,maxc,code1)
end
--Fusion monster, name + name + condition * minc to maxc
function Fusion.AddProcCode2FunRep(c,code1,code2,f,minc,maxc,sub,insf)
	return Fusion.AddProcMixRep(c,sub,insf,f,minc,maxc,code1,code2)
end
--Fusion monster, any number of name/condition * n - fixed
function Fusion.AddProcMixN(c,sub,insf,...)
	if c:IsStatus(STATUS_COPYING_EFFECT) then return end
	local val={...}
	local t={}
	local n={}
	if #val%2~=0 then return end
	for i=1,#val do
		if i%2~=0 then
			table.insert(t,val[i])
		else
			table.insert(n,val[i])
		end
	end
	if #t~=#n then return end
	local fun={}
	for i=1,#t do
		for j=1,n[i] do
			table.insert(fun,t[i])
		end
	end
	return Fusion.AddProcMix(c,sub,insf,table.unpack(fun))
end
function Fusion.AddUnionFusionProc(c)
	Fusion.AddContactProc(c,Fusion.UnionFusFilter,Fusion.UnionFusOp,nil,nil,SUMMON_TYPE_FUSION,nil,false)
end
function Fusion.UnionFusFilter(tp)
	return Duel.GetMatchingGroup(aux.FaceupFilter(Card.IsAbleToDeckOrExtraAsCost),tp,LOCATION_ONFIELD,0,nil)
end
function Fusion.UnionFusOp(g,tp)
	Duel.SendtoDeck(g,nil,SEQ_DECKBOTTOM,REASON_COST+REASON_MATERIAL)
	local og=Duel.GetOperatedGroup():Filter(Card.IsLocation,nil,LOCATION_DECK)
	if #og>1 then Duel.SortDeckbottom(tp,tp,#og) end
end

end

EDO_LIBS["proc_fusion_spell.lua"]=function() local _ENV=EDO_ENV
--The function generates a default Fusion Summon effect. By default it's usable for Spells/Traps, usage in monsters requires changing type and code afterwards.
--c				card that uses the effect
--fusfilter		filter for the monster to be Fusion Summoned
--matfilter		restriction on the default materials returned by GetFusionMaterial
--extrafil		function that returns a group of extra cards that can be used as fusion materials, and as second optional parameter the additional filter function
--extraop		function called right before sending the monsters to the graveyard as material
--gc			mandatory card or function returning a group to be used (for effects like Soprano)
--stage2		function called after the monster has been summoned
--exactcount
--location		location where to summon fusion monsters from (default LOCATION_EXTRA)
--chkf			FUSPROC flags for the fusion summon
--desc			summon effect description


Fusion.ExtraGroup=nil
local geff=Effect.GlobalEffect()
geff:SetType(EFFECT_TYPE_FIELD)
geff:SetCode(EFFECT_EXTRA_FUSION_MATERIAL)
geff:SetProperty(EFFECT_FLAG_SET_AVAILABLE+EFFECT_FLAG_IGNORE_IMMUNE)
geff:SetTargetRange(0xff,0xff)
geff:SetTarget(function(e,c)
	return Fusion.ExtraGroup and Fusion.ExtraGroup:IsContains(c)
end)
geff:SetValue(aux.TRUE)
Duel.RegisterEffect(geff,0)

Debug.ReloadFieldBegin=(function()
	local old=Debug.ReloadFieldBegin
	return function(...)
			old(...)
			geff=Effect.GlobalEffect()
			geff:SetType(EFFECT_TYPE_FIELD)
			geff:SetCode(EFFECT_EXTRA_FUSION_MATERIAL)
			geff:SetProperty(EFFECT_FLAG_SET_AVAILABLE+EFFECT_FLAG_IGNORE_IMMUNE)
			geff:SetTargetRange(0xff,0xff)
			geff:SetTarget(function(e,c)
				return Fusion.ExtraGroup and Fusion.ExtraGroup:IsContains(c)
			end)
			geff:SetValue(aux.TRUE)
			Duel.RegisterEffect(geff,0)
		end
	end
)()

Duel.GetFusionMaterial=(function()
	local oldfunc=Duel.GetFusionMaterial
	return function(tp)
		local res=oldfunc(tp)
		local g=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_EXTRA,0,nil,EFFECT_EXTRA_FUSION_MATERIAL)
		if #g>0 then
			res:Merge(g)
		end
		return res
	end
end)()

--Returns the first EFFECT_EXTRA_FUSION_MATERIAL applied on Card c.
--If summon_card is provided, it will also check if the effect's value function applies to that card.
--Card.IsHasEffect alone cannot be used because it would return the above effect as well.
local function GetExtraMatEff(c,summon_card)
	local effs={c:IsHasEffect(EFFECT_EXTRA_FUSION_MATERIAL)}
	for _,eff in ipairs(effs) do
		if eff~=geff then
			if not summon_card then
				return eff
			end
			local val=eff:GetValue()
			if (type(val)=="function" and val(eff,summon_card)) or val==1 then
				return eff
			end
		end
	end
end
--Once per turn check for EFFECT_EXTRA_FUSION_MATERIAL effects.
--Removes cards from the material pool group if the OPT of the
--EFFECT_EXTRA_FUSION_MATERIAL effect has already been used.
--Returns the main material group and the extra material group separately, both
--of which are then passed to Fusion.SummonEffFilter.
local function ExtraMatOPTCheck(mg1,e,tp,extrafil,efmg)
	local extra_feff_mg=mg1:Filter(GetExtraMatEff,nil)
	if #extra_feff_mg>0 then
		local extra_feff=GetExtraMatEff(extra_feff_mg:GetFirst())
		--Check if you need to remove materials from the pool if count limit has been used
		if extra_feff and not extra_feff:CheckCountLimit(tp) then
			--If "extrafil" exists and it doesn't return anything in
			--the GY (so that effects like "Dragon's Mirror" are excluded),
			--remove all the EFFECT_EXTRA_FUSION_MATERIAL cards
			--that are in the GY from the material group.
			--Hardcoded to LOCATION_GRAVE since it's currently
			--impossible to get the TargetRange of the
			--EFFECT_EXTRA_FUSION_MATERIAL effect (but the only OPT effect atm uses the GY).
			local extra_feff_loc=extra_feff:GetTargetRange()
			if extrafil then
				local extrafil_g=extrafil(e,tp,mg1)
				if extrafil_g and #extrafil_g>0 and not extrafil_g:IsExists(Card.IsLocation,1,nil,extra_feff_loc) then
					mg1:Sub(extra_feff_mg:Filter(Card.IsLocation,nil,extra_feff_loc))
					efmg:Clear()
				elseif not extrafil_g then
					mg1:Sub(extra_feff_mg:Filter(Card.IsLocation,nil,extra_feff_loc))
					efmg:Clear()
				end
			--If "extrafil" doesn't exist then remove all the
			--EFFECT_EXTRA_FUSION_MATERIAL cards from the material group.
			--A more complete implementation would check for cases where the
			--Fusion Summoning effect can use the whole field (including LOCATION_SZONE),
			--but it's currently not possible to know if that is the case
			--(only relevant for "Fullmetalfoes Alkahest" atm, but he's not OPT).
			else
				mg1:Sub(extra_feff_mg:Filter(Card.IsLocation,nil,extra_feff_loc))
				efmg:Clear()
			end
		end
	elseif #efmg>0 then
		local extra_feff=GetExtraMatEff(efmg:GetFirst())
		if extra_feff and not extra_feff:CheckCountLimit(tp) then
			efmg:Clear()
		end
	end
	return mg1,efmg
end

Fusion.CreateSummonEff = aux.FunctionWithNamedArgs(
function(c,fusfilter,matfilter,extrafil,extraop,gc,stage2,exactcount,value,location,chkf,desc,preselect,nosummoncheck,extratg,mincount,maxcount,sumpos)
	local e1=Effect.CreateEffect(c)
	if desc then
		e1:SetDescription(desc)
	else
		e1:SetDescription(1170)
	end
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON+CATEGORY_FUSION_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(Fusion.SummonEffTG(fusfilter,matfilter,extrafil,extraop,gc,stage2,exactcount,value,location,chkf,preselect,nosummoncheck,extratg,mincount,maxcount,sumpos))
	e1:SetOperation(Fusion.SummonEffOP(fusfilter,matfilter,extrafil,extraop,gc,stage2,exactcount,value,location,chkf,preselect,nosummoncheck,mincount,maxcount,sumpos))
	return e1
end,"handler","fusfilter","matfilter","extrafil","extraop","gc","stage2","exactcount","value","location","chkf","desc","preselect","nosummoncheck","extratg","mincount","maxcount","sumpos")
function Fusion.RegisterSummonEff(c,...)
	local tab=type(c)=="table"
	local e1=Fusion.CreateSummonEff(tab and c or c,...)
	Card.RegisterEffect((tab and c["handler"] or c),e1)
	return e1
end
function Fusion.SummonEffFilter(c,fusfilter,e,tp,mg,gc,chkf,value,sumlimit,nosummoncheck,sumpos,efmg)
	--efmg is the group of Fusion Materials with an EFFECT_EXTRA_FUSION_MATERIAL effect.
	--If any materials in that group with that effect are valid materials for Card c
	--then merge those into mg before performing the check below.
	--Attempt to fix the interaction between an EFFECT_EXTRA_FUSION_MATERIAL effect
	--and Fusion Summoning effects that normally allow you to only use a single location
	--(e.g. with "Flash Fusion" you can normally only use monsters on your field).
	if efmg then
		mg:Merge(efmg:Filter(GetExtraMatEff,nil,c))
	end
	return c:IsType(TYPE_FUSION) and (not fusfilter or fusfilter(c,tp)) and (nosummoncheck or c:IsCanBeSpecialSummoned(e,value,tp,sumlimit,false,sumpos))
			and c:CheckFusionMaterial(mg,gc,chkf)
end

function Fusion.ForcedMatValidity(c,e)
	if c==e:GetHandler() then
		return not c:IsRelateToEffect(e)
	end
	return c:IsImmuneToEffect(e)
end

Fusion.SummonEffTG = aux.FunctionWithNamedArgs(
function(fusfilter,matfilter,extrafil,extraop,gc2,stage2,exactcount,value,location,chkf,preselect,nosummoncheck,extratg,mincount,maxcount,sumpos)
	sumpos = sumpos or POS_FACEUP
	return	function(e,tp,eg,ep,ev,re,r,rp,chk)
				location=location or LOCATION_EXTRA
				if not chkf or ((chkf&PLAYER_NONE)~=PLAYER_NONE) then
					chkf=chkf and chkf|tp or tp
				end
				local sumlimit=(chkf&(FUSPROC_NOTFUSION|FUSPROC_NOLIMIT))~=0
				local notfusion=(chkf&FUSPROC_NOTFUSION)~=0
				if not value then value=0 end
				value = value|MATERIAL_FUSION
				if not notfusion then
					value = value|SUMMON_TYPE_FUSION
				end
				local gc=gc2
				gc=type(gc)=="function" and gc(e,tp,eg,ep,ev,re,r,rp,chk) or gc
				gc=type(gc)=="Card" and Group.FromCards(gc) or gc
				matfilter=matfilter or aux.LimitParams(Card.IsAbleToGrave)
				stage2 = stage2 or aux.TRUE
				if chk==0 then
					--Separate the Fusion Materials filtered by matfilter
					--and the ones with an EFFECT_EXTRA_FUSION_MATERIAL effect.
					--Both will be passed to Fusion.SummonEffFilter later.
					local fmg_all=Duel.GetFusionMaterial(tp)
					local mg1=fmg_all:Filter(matfilter,nil,e,tp,0)
					local efmg=fmg_all:Filter(GetExtraMatEff,nil)
					local checkAddition=nil
					local repl_flag=false
					if #efmg>0 then
						local extra_feff=GetExtraMatEff(efmg:GetFirst())
						if extra_feff and extra_feff:GetLabelObject() then
							local repl_function=extra_feff:GetLabelObject()
							repl_flag=true
							-- no extrafil (Poly):
							if not extrafil then
								local ret = {repl_function[1](e,tp,mg1)}
								if ret[1] then
									ret[1]:Match(matfilter,nil,e,tp,0)
									if repl_function[2] then
										ret[1]:Match(repl_function[2],nil,e,tp)
										efmg:Match(repl_function[2],nil,e,tp)
									end
									Fusion.ExtraGroup=ret[1]:Filter(Card.IsCanBeFusionMaterial,nil,nil,value):Match(aux.NOT(Card.IsImmuneToEffect),nil,e)
									mg1:Merge(ret[1])
								end
								checkAddition=ret[2]
							-- extrafil but no fcheck (Shaddoll Fusion):
							elseif extrafil then
								local ret = {extrafil(e,tp,mg1)}
								local repl={repl_function[1](e,tp,mg1)}
								if ret[1] then
									repl[1]:Match(matfilter,nil,e,tp,0)
									ret[1]:Merge(repl[1])
									Fusion.ExtraGroup=ret[1]:Filter(Card.IsCanBeFusionMaterial,nil,nil,value):Match(aux.NOT(Card.IsImmuneToEffect),nil,e)
									mg1:Merge(ret[1])
								end
								if ret[2] then
									-- extrafil and fcheck (Cynet Fusion):
									checkAddition=aux.AND(ret[2],repl[2])
								else
									checkAddition=repl[2]
								end
							end
						end
					end
					if not repl_flag and extrafil then
						local ret = {extrafil(e,tp,mg1)}
						if ret[1] then
							Fusion.ExtraGroup=ret[1]:Filter(Card.IsCanBeFusionMaterial,nil,nil,value):Match(aux.NOT(Card.IsImmuneToEffect),nil,e)
							mg1:Merge(ret[1])
						end
						checkAddition=ret[2]
					end
					if gc and not mg1:Includes(gc) then
						Fusion.ExtraGroup=nil
						return false
					end
					Fusion.CheckAdditional=checkAddition
					mg1:Match(Card.IsCanBeFusionMaterial,nil,nil,value):Match(aux.NOT(Card.IsImmuneToEffect),nil,e)
					Fusion.CheckExact=exactcount
					Fusion.CheckMin=mincount
					Fusion.CheckMax=maxcount
					--Adjust the main material group and the extra material group accordingly
					--if an OPT EFFECT_EXTRA_FUSION_MATERIAL effect has already been used.
					--Both will be passed to Fusion.SummonEffFilter later.
					mg1,efmg=ExtraMatOPTCheck(mg1,e,tp,extrafil,efmg)
					local res=Duel.IsExistingMatchingCard(Fusion.SummonEffFilter,tp,location,0,1,nil,fusfilter,e,tp,mg1,gc,chkf,value&0xffffffff,sumlimit,nosummoncheck,sumpos,efmg)
					Fusion.CheckAdditional=nil
					Fusion.ExtraGroup=nil
					if not res and not notfusion then
						for _,ce in ipairs({Duel.GetPlayerEffect(tp,EFFECT_CHAIN_MATERIAL)}) do
							local fgroup=ce:GetTarget()
							local mg=fgroup(ce,e,tp,value)
							if #mg>0 and (not Fusion.CheckExact or #mg==Fusion.CheckExact) and (not Fusion.CheckMin or #mg>=Fusion.CheckMin) then
								local mf=ce:GetValue()
								local fcheck=nil
								if ce:GetLabelObject() then fcheck=ce:GetLabelObject():GetOperation() end
								Fusion.CheckAdditional=checkAddition
								if fcheck then
									if checkAddition then Fusion.CheckAdditional=aux.AND(checkAddition,fcheck) else Fusion.CheckAdditional=fcheck end
								end
								Fusion.ExtraGroup=mg
								if Duel.IsExistingMatchingCard(Fusion.SummonEffFilter,tp,location,0,1,nil,aux.AND(mf,fusfilter or aux.TRUE),e,tp,mg,gc,chkf,value,sumlimit,nosummoncheck,sumpos) then
									res=true
									Fusion.CheckAdditional=nil
									Fusion.ExtraGroup=nil
									break
								end
								Fusion.CheckAdditional=nil
								Fusion.ExtraGroup=nil
							end
						end
					end
					Fusion.CheckExact=nil
					Fusion.CheckMin=nil
					Fusion.CheckMax=nil
					return res
				end
				Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,location)
				if extratg then extratg(e,tp,eg,ep,ev,re,r,rp,chk) end
			end
end,"fusfilter","matfilter","extrafil","extraop","gc","stage2","exactcount","value","location","chkf","preselect","nosummoncheck","extratg","mincount","maxcount","sumpos")
function aux.GrouptoCardid(g)
	local res={}
	for card in aux.Next(g) do
		res[card:GetCardID()] = true
	end
	return res
end
function Fusion.ChainMaterialPrompt(effswithgroup,cardID,tp,e)
	local effs = {}
	for i,eff in ipairs(effswithgroup) do
		if eff[2][cardID] ~= nil then
			table.insert(effs,i)
		end
	end
	if #effs == 1 then return effs[1] end
	local desctable = {}
	for _,index in ipairs(effs) do
		table.insert(desctable,effswithgroup[index][1]:GetDescription())
	end
	return effs[Duel.SelectOption(tp,false,table.unpack(desctable)) + 1]
end
Fusion.SummonEffOP = aux.FunctionWithNamedArgs(
function (fusfilter,matfilter,extrafil,extraop,gc2,stage2,exactcount,value,location,chkf,preselect,nosummoncheck,mincount,maxcount,sumpos)
	sumpos = sumpos or POS_FACEUP
	return	function(e,tp,eg,ep,ev,re,r,rp)
				location=location or LOCATION_EXTRA
				if not chkf or ((chkf&PLAYER_NONE)~=PLAYER_NONE) then
					chkf=chkf and chkf|tp or tp
				end
				if not preselect then chkf=chkf|FUSPROC_CANCELABLE end
				local sumlimit=(chkf&(FUSPROC_NOTFUSION|FUSPROC_NOLIMIT))~=0
				local notfusion=(chkf&FUSPROC_NOTFUSION)~=0
				if not value then value=0 end
				if not notfusion then
					value = value|SUMMON_TYPE_FUSION|MATERIAL_FUSION
				end
				local gc=gc2
				gc=type(gc)=="function" and gc(e,tp,eg,ep,ev,re,r,rp,chk) or gc
				gc=type(gc)=="Card" and Group.FromCards(gc) or gc
				matfilter=matfilter or aux.LimitParams(Card.IsAbleToGrave)
				stage2 = stage2 or aux.TRUE
				local checkAddition
				--Same as line 167 above
				local fmg_all=Duel.GetFusionMaterial(tp)
				local mg1=fmg_all:Filter(matfilter,nil,e,tp,1)
				local efmg=fmg_all:Filter(GetExtraMatEff,nil)
				local extragroup=nil
				local repl_flag=false
				local function filter_material_immunity_and_necrovalley(card,fvalue,feffect)
					return card:IsCanBeFusionMaterial(nil,fvalue) and not card:IsImmuneToEffect(feffect) and aux.nvfilter(card)
				end
				if #efmg>0 then
					local extra_feff=GetExtraMatEff(efmg:GetFirst())
					if extra_feff and extra_feff:GetLabelObject() then
						local repl_function=extra_feff:GetLabelObject()
						repl_flag=true
						-- no extrafil (Poly):
						if not extrafil then
							local ret = {repl_function[1](e,tp,mg1)}
							if ret[1] then
								ret[1]:Match(matfilter,nil,e,tp,1)
								if repl_function[2] then
									ret[1]:Match(repl_function[2],nil,e,tp)
									efmg:Match(repl_function[2],nil,e,tp)
								end
								Fusion.ExtraGroup=ret[1]:Filter(filter_material_immunity_and_necrovalley,nil,value,e)
								mg1:Merge(ret[1])
							end
							checkAddition=ret[2]
						-- extrafil but no fcheck (Shaddoll Fusion):
						elseif extrafil then
							local ret = {extrafil(e,tp,mg1)}
							local repl={repl_function[1](e,tp,mg1)}
							if ret[1] then
								repl[1]:Match(matfilter,nil,e,tp,1)
								ret[1]:Merge(repl[1])
								Fusion.ExtraGroup=ret[1]:Filter(filter_material_immunity_and_necrovalley,nil,value,e)
								mg1:Merge(ret[1])
							end
							if ret[2] then
								-- extrafil and fcheck (Cynet Fusion):
								checkAddition=aux.AND(ret[2],repl[2])
							else
								checkAddition=repl[2]
							end
						end
					end
				end
				if not repl_flag and extrafil then
					local ret = {extrafil(e,tp,mg1)}
					if ret[1] then
						Fusion.ExtraGroup=ret[1]:Filter(filter_material_immunity_and_necrovalley,nil,value,e)
						extragroup=ret[1]
						mg1:Merge(ret[1])
					end
					checkAddition=ret[2]
				end
				mg1:Match(filter_material_immunity_and_necrovalley,nil,value,e)
				if gc and (not mg1:Includes(gc) or gc:IsExists(Fusion.ForcedMatValidity,1,nil,e)) then
					Fusion.ExtraGroup=nil
					return false
				end
				Fusion.CheckExact=exactcount
				Fusion.CheckMin=mincount
				Fusion.CheckMax=maxcount
				Fusion.CheckAdditional=checkAddition
				local effswithgroup={}
				--Same as line 191 above
				mg1,efmg=ExtraMatOPTCheck(mg1,e,tp,extrafil,efmg)
				local sg1=Duel.GetMatchingGroup(Fusion.SummonEffFilter,tp,location,0,nil,fusfilter,e,tp,mg1,gc,chkf,value&0xffffffff,sumlimit,nosummoncheck,sumpos,efmg)
				if #sg1>0 then
					table.insert(effswithgroup,{e,aux.GrouptoCardid(sg1)})
				end
				Fusion.ExtraGroup=nil
				Fusion.CheckAdditional=nil
				if not notfusion then
					local extraeffs = {Duel.GetPlayerEffect(tp,EFFECT_CHAIN_MATERIAL)}
					for _,ce in ipairs(extraeffs) do
						local fgroup=ce:GetTarget()
						local mg2=fgroup(ce,e,tp,value)
						if #mg2>0 and (not Fusion.CheckExact or #mg2==Fusion.CheckExact) and (not Fusion.CheckMin or #mg2>=Fusion.CheckMin) then
							local mf=ce:GetValue()
							local fcheck=nil
							if ce:GetLabelObject() then fcheck=ce:GetLabelObject():GetOperation() end
							Fusion.CheckAdditional=checkAddition
							if fcheck then
								if checkAddition then Fusion.CheckAdditional=aux.AND(checkAddition,fcheck) else Fusion.CheckAdditional=fcheck end
							end
							Fusion.ExtraGroup=mg2
							local sg2=Duel.GetMatchingGroup(Fusion.SummonEffFilter,tp,location,0,nil,aux.AND(mf,fusfilter or aux.TRUE),e,tp,mg2,gc,chkf,value,sumlimit,nosummoncheck,sumpos)
							if #sg2 > 0 then
								table.insert(effswithgroup,{ce,aux.GrouptoCardid(sg2)})
								sg1:Merge(sg2)
							end
							Fusion.CheckAdditional=nil
							Fusion.ExtraGroup=nil
						end
					end
				end
				if #sg1>0 then
					local sg=sg1:Clone()
					local mat1=Group.CreateGroup()
					local sel=nil
					local backupmat=nil
					local tc=nil
					local ce=nil
					while #mat1==0 do
						Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
						tc=sg:Select(tp,1,1,nil):GetFirst()
						if preselect and preselect(e,tc)==false then
							return
						end
						sel=effswithgroup[Fusion.ChainMaterialPrompt(effswithgroup,tc:GetCardID(),tp,e)]
						if sel[1]==e then
							Fusion.CheckAdditional=checkAddition
							Fusion.ExtraGroup=extragroup
							mat1=Duel.SelectFusionMaterial(tp,tc,mg1,gc,chkf)
						else
							ce=sel[1]
							local fcheck=nil
							if ce:GetLabelObject() then fcheck=ce:GetLabelObject():GetOperation() end
							Fusion.CheckAdditional=checkAddition
							if fcheck then
								if checkAddition then Fusion.CheckAdditional=aux.AND(checkAddition,fcheck) else Fusion.CheckAdditional=fcheck end
							end
							Fusion.ExtraGroup=ce:GetTarget()(ce,e,tp,value)
							mat1=Duel.SelectFusionMaterial(tp,tc,Fusion.ExtraGroup,gc,chkf)
						end
					end
					if sel[1]==e then
						Fusion.ExtraGroup=nil
						backupmat=mat1:Clone()
						if not notfusion then
							tc:SetMaterial(mat1)
						end
						--Checks for the case that the Fusion Summoning effect has an "extraop"
						local extra_feff_mg=mat1:Filter(GetExtraMatEff,nil,tc)
						if #extra_feff_mg>0 and extraop then
							local extra_feff=GetExtraMatEff(extra_feff_mg:GetFirst(),tc)
							if extra_feff then
								local extra_feff_op=extra_feff:GetOperation()
								--If the operation of the EFFECT_EXTRA_FUSION_MATERIAL effect is different than "extraop",
								--it's not OPT or it hasn't been used yet, and the player
								--chooses to apply the effect, then select which cards
								--the effect will be applied to and execute its operation.
								if extra_feff_op and extraop~=extra_feff_op and extra_feff:CheckCountLimit(tp) then
									local flag=nil
									if extrafil then
										local extrafil_g=extrafil(e,tp,mg1)
										if #extrafil_g>=0 and not extrafil_g:IsExists(Card.IsLocation,1,nil,extra_feff:GetTargetRange()) then
											--The Fusion effect by default does not use the GY
											--so the player is forced to apply this effect.
											mat1:Sub(extra_feff_mg)
											extra_feff_op(e,tc,tp,extra_feff_mg)
											flag=true
										elseif #extrafil_g>=0 and Duel.SelectEffectYesNo(tp,extra_feff:GetHandler()) then
											--Select which cards you'll apply the
											--EFFECT_EXTRA_FUSION_MATERIAL effect to
											--and execute its operation.
											Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RESOLVECARD)
											local g=extra_feff_mg:Select(tp,1,#extra_feff_mg,nil)
											if #g>0 then
												mat1:Sub(g)
												extra_feff_op(e,tc,tp,g)
												flag=true
											end
										end
									else
										--The Fusion effect by default does not use the GY
										--so the player is forced to apply this effect.
										mat1:Sub(extra_feff_mg)
										extra_feff_op(e,tc,tp,extra_feff_mg)
										flag=true
									end
									--If the EFFECT_EXTRA_FUSION_MATERIAL effect is OPT
									--then "use" its count limit.
									if flag and extra_feff:CheckCountLimit(tp) then
										extra_feff:UseCountLimit(tp,1)
									end
								end
							end
						end
						if extraop then
							if extraop(e,tc,tp,mat1)==false then return end
						end
						if #mat1>0 then
							--Split the group of selected materials to
							--"extra_feff_mg" and "normal_mg", send "normal_mg"
							--to the GY, and execute the operation of the
							--EFFECT_EXTRA_FUSION_MATERIAL effect, if it exists.
							--If it doesn't exist then send the extra materials to the GY.
							local extra_feff_mg,normal_mg=mat1:Split(GetExtraMatEff,nil,tc)
							local extra_feff
							if #extra_feff_mg>0 then extra_feff=GetExtraMatEff(extra_feff_mg:GetFirst(),tc) end
							if #normal_mg>0 and (not extra_feff or extra_feff:GetLabel()~=160018042) then
								normal_mg=normal_mg:AddMaximumCheck()
								Duel.SendtoGrave(normal_mg,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
							end
							if extra_feff then
								local extra_feff_op=extra_feff:GetOperation()
								if extra_feff_op then
									extra_feff_op(e,tc,tp,extra_feff_mg)
								else
									extra_feff_mg=extra_feff_mg:AddMaximumCheck()
									Duel.SendtoGrave(extra_feff_mg,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
								end
								--If the EFFECT_EXTRA_FUSION_MATERIAL effect is OPT
								--then "use" its count limit.
								if extra_feff:CheckCountLimit(tp) then
									extra_feff:UseCountLimit(tp,1)
								end
							end
						end
						Duel.BreakEffect()
						Duel.SpecialSummonStep(tc,value,tp,tp,sumlimit,false,sumpos)
					else
						Fusion.CheckAdditional=nil
						Fusion.ExtraGroup=nil
						ce:GetOperation()(sel[1],e,tp,tc,mat1,value,nil,sumpos)
						backupmat=tc:GetMaterial():Clone()
					end
					stage2(e,tc,tp,backupmat,0)
					Duel.SpecialSummonComplete()
					stage2(e,tc,tp,backupmat,3)
					if (chkf&FUSPROC_NOTFUSION)==0 then
						tc:CompleteProcedure()
					end
					stage2(e,tc,tp,backupmat,1)
				end
				stage2(e,nil,tp,nil,2)
				Fusion.CheckMin=nil
				Fusion.CheckMax=nil
				Fusion.CheckExact=nil
				Fusion.CheckAdditional=nil
			end
end,"fusfilter","matfilter","extrafil","extraop","gc","stage2","exactcount","value","location","chkf","preselect","nosummoncheck","mincount","maxcount","sumpos")
function Fusion.BanishMaterial(e,tc,tp,sg)
	Duel.Remove(sg,POS_FACEUP,REASON_EFFECT+REASON_MATERIAL+REASON_FUSION)
	sg:Clear()
end
function Fusion.ShuffleMaterial(e,tc,tp,sg)
	local rg=sg:Filter(Card.IsFacedown,nil)
	local hg=sg:Filter(Card.IsLocation,nil,LOCATION_GRAVE|LOCATION_REMOVED)
	if #rg>0 then Duel.ConfirmCards(1-tp,rg) end
	if #hg>0 then Duel.HintSelection(hg,true) end
	local tg=sg:AddMaximumCheck()
	Duel.SendtoDeck(tg,nil,2,REASON_EFFECT|REASON_MATERIAL|REASON_FUSION)
	sg:Clear()
end
function Fusion.OnFieldMat(filter,...)
	if type(filter) == "Card" then
		--filter is actually the card parameter
		return filter:IsOnField() and filter:IsAbleToGrave()
	end
	local funs={filter,...}
	return function (c,...)
		local res = c:IsOnField()
		if res then
			for i,fil in ipairs(funs) do
				if not fil(c,...) then
					return false
				end
			end
		end
		return res
	end
end
function Fusion.InHandMat(filter,...)
	if type(filter) == "Card" then
		--filter is actually the card parameter
		return filter:IsLocation(LOCATION_HAND) and filter:IsAbleToGrave()
	end
	local funs={filter,...}
	return function (c,...)
		local res = c:IsLocation(LOCATION_HAND)
		if res then
			for i,fil in ipairs(funs) do
				if not fil(c,...) then
					return false
				end
			end
		end
		return res
	end
end
function Fusion.IsMonsterFilter(f1,...)
	local funs={f1,...}
	return	function(c,...)
		local res = c:IsMonster()
		if res then
			for i,fil in ipairs(funs) do
				if not fil(c,...) then
					return false
				end
			end
		end
		return res
	end
end
function Fusion.ForcedHandler(e)
	return e:GetHandler()
end
function Fusion.CheckWithHandler(fun,...)
	local funs={fun,...}
	return function(c,e,...)
		if c==e:GetHandler() then
			return true
		end
		for i,fil in ipairs(funs) do
			if fil(c,e,...) then
				return true
			end
		end
		return false
	end
end

end

EDO_LIBS["proc_gemini.lua"]=function() local _ENV=EDO_ENV
Gemini={}

Card.IsGeminiStatus=Card.IsGeminiState
Card.EnableGeminiStatus=Card.EnableGeminiState

function Gemini.AddProcedure(c)
	--Can be Normal Summoned again
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_GEMINI_SUMMONABLE)
	c:RegisterEffect(e1)
	--Becomes Normal Type if not yet summoned twice
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_IGNORE_IMMUNE)
	e2:SetCode(EFFECT_ADD_TYPE)
	e2:SetRange(LOCATION_MZONE|LOCATION_GRAVE)
	e2:SetCondition(Gemini.NormalStatusCondition)
	e2:SetValue(TYPE_NORMAL)
	c:RegisterEffect(e2)
	local e3=e2:Clone()
	e3:SetCode(EFFECT_REMOVE_TYPE)
	e3:SetValue(TYPE_EFFECT)
	c:RegisterEffect(e3)
end

function Gemini.EffectStatusCondition(effect)
	local c=effect:GetHandler()
	return not c:IsDisabled() and c:IsGeminiStatus()
end

function Gemini.NormalStatusCondition(effect)
	local c=effect:GetHandler()
	return c:IsFaceup() and not c:IsGeminiStatus()
end
end

EDO_LIBS["proc_link.lua"]=function() local _ENV=EDO_ENV
if not aux.LinkProcedure then
	aux.LinkProcedure = {}
	Link = aux.LinkProcedure
end
if not Link then
	Link = aux.LinkProcedure
end
--Link Summon
function Link.AddProcedure(c,f,min,max,specialchk,desc,spcon)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	if desc then
		e1:SetDescription(desc)
	else
		e1:SetDescription(1174)
	end
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetRange(LOCATION_EXTRA)
	if max==nil then max=c:GetLink() end
	e1:SetCondition(Link.Condition(f,min,max,specialchk,spcon))
	e1:SetTarget(Link.Target(f,min,max,specialchk,spcon))
	e1:SetOperation(Link.Operation(f,min,max,specialchk))
	e1:SetValue(SUMMON_TYPE_LINK)
	c:RegisterEffect(e1)
end
function Link.ConditionFilter(c,f,lc,tp)
	local res1=c:IsCanBeLinkMaterial(lc,tp) and (not f or f(c,lc,SUMMON_TYPE_LINK|MATERIAL_LINK,tp))
	local res2=false
	local formud_eff=c:IsHasEffect(EFFECT_FORMUD_SKIPPER)
	if formud_eff then
		local label={formud_eff:GetLabel()}
		for i=1,#label-1,2 do
			c:AssumeProperty(label[i],label[i+1])
		end
		res2=c:IsCanBeLinkMaterial(lc,tp) and (not f or f(c,lc,SUMMON_TYPE_LINK|MATERIAL_LINK,tp))
	end
	return res1 or res2
end
function Link.GetLinkCount(c)
	if c:IsLinkMonster() and c:GetLink()>1 then
		return 1+0x10000*c:GetLink()
	else return 1 end
end
function Link.CheckRecursive(c,tp,sg,mg,lc,minc,maxc,f,specialchk,og,emt,filt)
	if #sg>maxc then return false end
	filt=filt or {}
	sg:AddCard(c)
	for _,filt in ipairs(filt) do
		if not filt[2](c,filt[3],tp,sg,mg,lc,filt[1],1) then
			sg:RemoveCard(c)
			return false
		end
	end
	if not og:IsContains(c) then
		local res=aux.CheckValidExtra(c,tp,sg,mg,lc,emt,filt)
		if not res then
			sg:RemoveCard(c)
			return false
		end
	end
	local res=Link.CheckGoal(tp,sg,lc,minc,f,specialchk,filt)
		or (#sg<maxc and mg:IsExists(Link.CheckRecursive,1,sg,tp,sg,mg,lc,minc,maxc,f,specialchk,og,emt,{table.unpack(filt)}))
	sg:RemoveCard(c)
	return res
end
function Link.CheckRecursive2(c,tp,sg,sg2,secondg,mg,lc,minc,maxc,f,specialchk,og,emt,filt)
	if #sg>maxc then return false end
	sg:AddCard(c)
	for _,filt in ipairs(filt) do
		if not filt[2](c,filt[3],tp,sg,mg,lc,filt[1],1) then
			sg:RemoveCard(c)
			return false
		end
	end
	if not og:IsContains(c) then
		local res=aux.CheckValidExtra(c,tp,sg,mg,lc,emt,filt)
		if not res then
			sg:RemoveCard(c)
			return false
		end
	end
	if #(sg2-sg)==0 then
		if secondg and #secondg>0 then
			local res=secondg:IsExists(Link.CheckRecursive,1,sg,tp,sg,mg,lc,minc,maxc,f,specialchk,og,emt,{table.unpack(filt)})
			sg:RemoveCard(c)
			return res
		else
			local res=Link.CheckGoal(tp,sg,lc,minc,f,specialchk,{table.unpack(filt)})
			sg:RemoveCard(c)
			return res
		end
	end
	local res=Link.CheckRecursive2((sg2-sg):GetFirst(),tp,sg,sg2,secondg,mg,lc,minc,maxc,f,specialchk,og,emt,filt)
	sg:RemoveCard(c)
	return res
end
function Link.CheckGoal(tp,sg,lc,minc,f,specialchk,filt)
	for _,filt in ipairs(filt) do
		if not sg:IsExists(filt[2],1,nil,filt[3],tp,sg,Group.CreateGroup(),lc,filt[1],1) then
			return false
		end
	end
	return #sg>=minc and sg:CheckWithSumEqual(Link.GetLinkCount,lc:GetLink(),#sg,#sg)
		and (not specialchk or specialchk(sg,lc,SUMMON_TYPE_LINK|MATERIAL_LINK,tp)) and Duel.GetLocationCountFromEx(tp,tp,sg,lc)>0
end
function Link.Condition(f,minc,maxc,specialchk,spcon)
	return	function(e,c,must,g,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				if spcon and not spcon(e,e,tp,SUMMON_TYPE_LINK) then
					return false
				end
				if not g then
					g=Duel.GetMatchingGroup(Card.IsFaceup,tp,LOCATION_MZONE,0,nil)
				end
				local mg=g:Filter(Link.ConditionFilter,nil,f,c,tp)
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_LINK)
				if must then mustg:Merge(must) end
				if min and min < minc then return false end
				if max and max > maxc then return false end
				min = min or minc
				max = max or maxc
				if mustg:IsExists(aux.NOT(Link.ConditionFilter),1,nil,f,c,tp) or #mustg>max then return false end
				local emt,tg=aux.GetExtraMaterials(tp,mustg+mg,c,SUMMON_TYPE_LINK)
				tg:Match(Link.ConditionFilter,nil,f,c,tp)
				local mg_tg=mg+tg
				local res=mg_tg:Includes(mustg) and #mustg<=max
				if res then
					if #mustg==max then
						local sg=Group.CreateGroup()
						res=mustg:IsExists(Link.CheckRecursive,1,sg,tp,sg,mg_tg,c,min,max,f,specialchk,mg,emt)
					elseif #mustg<max then
						local sg=mustg
						res=mg_tg:IsExists(Link.CheckRecursive,1,sg,tp,sg,mg_tg,c,min,max,f,specialchk,mg,emt)
					end
				end
				aux.DeleteExtraMaterialGroups(emt)
				return res
			end
end
function Link.Target(f,minc,maxc,specialchk,spcon)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,must,g,min,max)
				if spcon and not spcon(e,e,tp,SUMMON_TYPE_LINK) then
					return false
				end
				if not g then
					g=Duel.GetMatchingGroup(Card.IsFaceup,tp,LOCATION_MZONE,0,nil)
				end
				if min and min < minc then return false end
				if max and max > maxc then return false end
				min = min or minc
				max = max or maxc
				local mg=g:Filter(Link.ConditionFilter,nil,f,c,tp)
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_LINK)
				if must then mustg:Merge(must) end
				local emt,tg=aux.GetExtraMaterials(tp,mustg+mg,c,SUMMON_TYPE_LINK)
				tg:Match(Link.ConditionFilter,nil,f,c,tp)
				local sg=Group.CreateGroup()
				local finish=false
				local cancel=false
				sg:Merge(mustg)
				local mg_tg=mg+tg
				while #sg<max do
					local filters={}
					if #sg>0 then
						Link.CheckRecursive2(sg:GetFirst(),tp,Group.CreateGroup(),sg,mg_tg,mg_tg,c,min,max,f,specialchk,mg,emt,filters)
					end
					local cg=mg_tg:Filter(Link.CheckRecursive,sg,tp,sg,mg_tg,c,min,max,f,specialchk,mg,emt,{table.unpack(filters)})
					if #cg==0 then break end
					finish=#sg>=min and #sg<=max and Link.CheckGoal(tp,sg,c,min,f,specialchk,filters)
					cancel=not og and Duel.IsSummonCancelable() and #sg==0
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_LMATERIAL)
					local tc=Group.SelectUnselect(cg,sg,tp,finish,cancel,1,1)
					if not tc then break end
					if #mustg==0 or not mustg:IsContains(tc) then
						if not sg:IsContains(tc) then
							sg:AddCard(tc)
						else
							sg:RemoveCard(tc)
						end
					end
				end
				if #sg>0 then
					local filters={}
					Link.CheckRecursive2(sg:GetFirst(),tp,Group.CreateGroup(),sg,mg_tg,mg_tg,c,min,max,f,specialchk,mg,emt,filters)
					sg:KeepAlive()
					e:SetLabelObject({sg,filters,emt})
					return true
				else
					aux.DeleteExtraMaterialGroups(emt)
					return false
				end
			end
end
function Link.Operation(f,minc,maxc,specialchk)
	return	function(e,tp,eg,ep,ev,re,r,rp,c,must,g,min,max)
				local g,filt,emt=table.unpack(e:GetLabelObject())
				for _,ex in ipairs(filt) do
					if ex[3]:GetValue() then
						ex[3]:GetValue()(1,SUMMON_TYPE_LINK,ex[3],ex[1]&g,c,tp)
						if ex[3]:CheckCountLimit(tp) then
							ex[3]:UseCountLimit(tp,1)
						end
					end
				end
				for tc in g:Iter() do
					local formud_eff=tc:IsHasEffect(EFFECT_FORMUD_SKIPPER)
					if formud_eff then
						local res1=tc:IsCanBeLinkMaterial(c,tp) and (not f or f(tc,c,SUMMON_TYPE_LINK|MATERIAL_LINK,tp))
						local label={formud_eff:GetLabel()}
						for i=1,#label-1,2 do
							tc:AssumeProperty(label[i],label[i+1])
						end
						local res2=tc:IsCanBeLinkMaterial(c,tp) and (not f or f(tc,c,SUMMON_TYPE_LINK|MATERIAL_LINK,tp))
						if not res2 or (res1 and res2 and not Duel.SelectEffectYesNo(tp,tc)) then
							Duel.AssumeReset()
						end
					end
				end
				c:SetMaterial(g)
				Duel.SendtoGrave(g,REASON_MATERIAL+REASON_LINK)
				g:DeleteGroup()
				aux.DeleteExtraMaterialGroups(emt)
			end
end

end

EDO_LIBS["proc_maximum.lua"]=function() local _ENV=EDO_ENV
--constants
-- TYPE_MAXIMUM=0x8000
-- SUMMON_TYPE_MAXIMUM = 0x4e000000 --to check if it is correct
FLAG_MAXIMUM_CENTER=170000000 --flag for center card maximum mode
FLAG_MAXIMUM_SIDE=170000001 --flag for Left/right maximum card
FLAG_MAXIMUM_CENTER_PREONFIELD=170000002 --those two flag are used to check is the card was a maximum monster while on the field (handling to improve later)
FLAG_MAXIMUM_SIDE_PREONFIELD=170000004
FLAG_MAXIMUM_SIDE_RELATION=180000000 --flag to check the related side pieces of a maximum monster
if not aux.MaximumProcedure then
	aux.MaximumProcedure = {}
	Maximum = aux.MaximumProcedure
end
if not Maximum then
	Maximum = aux.MaximumProcedure
end
function Debug.AddMaximumCard(player,center,left,right)
	local c=Debug.AddCard(center,player,player,LOCATION_MZONE,2,POS_FACEUP_ATTACK,true)
	c:RegisterFlagEffect(FLAG_MAXIMUM_CENTER,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD,0,1)
	c:RegisterFlagEffect(FLAG_MAXIMUM_CENTER_PREONFIELD,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD-RESET_TOGRAVE-RESET_LEAVE,0,1)

	local l=Debug.AddCard(left,player,player,LOCATION_MZONE,1,POS_FACEUP_ATTACK,true)
	local r=Debug.AddCard(right,player,player,LOCATION_MZONE,3,POS_FACEUP_ATTACK,true)
	--side
	for _,tc in ipairs({l,r}) do
		tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD,0,1)
		tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE_PREONFIELD,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD-RESET_TOGRAVE-RESET_LEAVE,0,1)
		tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE_RELATION+c:GetCardID(),RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD-RESET_TOGRAVE-RESET_LEAVE,0,1)
	end
	return c
end
--Maximum Summon
function Maximum.AddProcedure(c,desc,...)
	local mats={...}
	c:GetMetatable().MaximumSet=mats
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	if desc then
		e1:SetDescription(desc)
	else
		e1:SetDescription(1079) --to update, it is the pendulum value. 179 seem free?
	end
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetRange(LOCATION_HAND)
	e1:SetCondition(Maximum.Condition(mats))
	e1:SetOperation(Maximum.Operation(mats))
	e1:SetValue(SUMMON_TYPE_MAXIMUM)
	c:RegisterEffect(e1)
	--cannot be changed to def
	local e2=Effect.CreateEffect(c)
	e2:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_CANNOT_CHANGE_POSITION)
	e2:SetCondition(Maximum.centerCon)
	c:RegisterEffect(e2)
	local e2=Effect.CreateEffect(c)
	e2:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_CANNOT_CHANGE_POS_E)
	e2:SetCondition(Maximum.centerCon)
	c:RegisterEffect(e2)
	--tribute handler
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e3:SetRange(0xff)
	e3:SetCode(EVENT_RELEASE)
	e3:SetProperty(EFFECT_FLAG_DELAY)
	e3:SetCountLimit(1)
	e3:SetCondition(Maximum.tribcon)
	e3:SetOperation(Maximum.tribop)
	c:RegisterEffect(e3)
	--leave
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e4:SetRange(0xff)
	e4:SetCode(EVENT_BATTLE_DESTROYED)
	e4:SetProperty(EFFECT_FLAG_DELAY)
	e4:SetCountLimit(1)
	e4:SetCondition(Maximum.battlecon)
	e4:SetOperation(Maximum.battleop)
	c:RegisterEffect(e4)
	--makes so it virtually cannot have any DEF
	local e5=Effect.CreateEffect(c)
	e5:SetType(EFFECT_TYPE_SINGLE)
	e5:SetCode(EFFECT_UPDATE_DEFENSE)
	e5:SetCondition(Maximum.centerCon)
	e5:SetValue(-1000000)
	c:RegisterEffect(e5)
end
--that function check if you can maximum summon the monster and its other part(s)
function Maximum.Condition(mats)
	local ct=#mats
	return function(e,c,og)
		if c==nil then return true end
		local tp=c:GetControler()
		if not c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_MAXIMUM,tp,false,false,POS_FACEUP_ATTACK) then return false end
		local g=nil
		if og then
			g=og:Filter(Card.IsLocation,nil,LOCATION_HAND)
		else
			g=Duel.GetFieldGroup(tp,LOCATION_HAND,0)
		end
		return Duel.GetMZoneCount(tp,Duel.GetFieldGroup(tp,LOCATION_MZONE,0))>=3 and aux.SelectUnselectGroup(g,e,tp,ct,ct,Maximum.spcheck(mats),0)
	end
end
function Maximum.spcheck(filters)
	return function(sg,e,tp,mg)
		for _,filter in ipairs(filters) do
			if not sg:IsExists(filter,1,nil) then return false end
		end
		return true
	end
end
--operation that do the maximum summon
function Maximum.Operation(mats)
	local ct=#mats
	return function(e,tp,eg,ep,ev,re,r,rp,c,sg,og)
		if c==nil then return true end
		local tp=c:GetControler()
		local g=nil
		if og then
			g=og:Filter(Card.IsLocation,nil,LOCATION_HAND)
		else
			g=Duel.GetFieldGroup(tp,LOCATION_HAND,0)
		end
		--select side monsters
		local tg=aux.SelectUnselectGroup(g,e,tp,ct,ct,Maximum.spcheck(mats),1,tp,HINTMSG_SPSUMMON,nil,nil,false)
		if #tg==0 then return end
		--adding the "maximum mode" flag
		--center
		c:RegisterFlagEffect(FLAG_MAXIMUM_CENTER,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD,0,1)

		--side
		for tc in aux.Next(tg) do
			tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE,RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD,0,1)
			tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE_RELATION+c:GetCardID(),RESET_EVENT+RESETS_STANDARD-RESET_TOFIELD-RESET_TOGRAVE-RESET_LEAVE,0,1)
		end
		g=Duel.GetFieldGroup(tp,LOCATION_MZONE,0)
		Duel.SendtoGrave(g,REASON_RULE)
		Duel.MoveToField(c,tp,tp,LOCATION_MZONE,POS_FACEUP_ATTACK,true)
		for tc in aux.Next(tg) do
			Duel.MoveToField(tc,tp,tp,LOCATION_MZONE,POS_FACEUP_ATTACK,true)
		end

		c:RegisterFlagEffect(FLAG_MAXIMUM_CENTER_PREONFIELD,RESET_EVENT+RESETS_STANDARD-RESET_TOGRAVE-RESET_LEAVE,0,1)
		for tc in aux.Next(tg) do
			tc:RegisterFlagEffect(FLAG_MAXIMUM_SIDE_PREONFIELD,RESET_EVENT+RESETS_STANDARD-RESET_TOGRAVE-RESET_LEAVE,0,1)
		end
	end
end
function Maximum.centerCon(e)
	return e:GetHandler():IsMaximumModeCenter()
end
--function that return if the card is in Maximum Mode or not
function Card.IsMaximumMode(c)
	return c:IsMaximumModeCenter() or c:IsMaximumModeSide()
end
function Card.IsMaximumModeCenter(c)
	return c:HasFlagEffect(FLAG_MAXIMUM_CENTER)
end
function Card.IsMaximumModeLeft(c)
	local m=c:GetMetatable(true)
	if not m then return false end
	return m.MaximumSide=="Left"
end
function Card.IsMaximumModeRight(c)
	local m=c:GetMetatable(true)
	if not m then return false end
	return m.MaximumSide=="Right"
end
function Card.IsMaximumModeSide(c)
	return c:HasFlagEffect(FLAG_MAXIMUM_SIDE)
end
function Card.IsNotMaximumModeSide(c)
	return not c:HasFlagEffect(FLAG_MAXIMUM_SIDE)
end
function Card.WasMaximumModeCenter(c)
	return c:HasFlagEffect(FLAG_MAXIMUM_CENTER_PREONFIELD)
end
function Card.WasMaximumModeSide(c)
	return c:HasFlagEffect(FLAG_MAXIMUM_SIDE_PREONFIELD)
end
function Card.WasMaximumMode(c)
	return c:HasFlagEffect(FLAG_MAXIMUM_SIDE_PREONFIELD) or c:HasFlagEffect(FLAG_MAXIMUM_CENTER_PREONFIELD)
end
--that function add the effect that change the Original atk of the Maximum monster
function Card.AddMaximumAtkHandler(c)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCondition(function(e) return e:GetHandler():IsMaximumMode() end)
	e1:SetCode(EFFECT_SET_BASE_ATTACK)
	e1:SetValue(c:GetMaximumAttack())
	c:RegisterEffect(e1)
end
--function that return the value of the "maximum atk" of the monster
function Card.GetMaximumAttack(c)
	local m=c:GetMetatable(false)
	if not m then return 0 end
	return m.MaximumAttack
end
--function that provide effects of the center piece to the side (mainly used for protection effects)
function Card.AddCenterToSideEffectHandler(c,eff)
	--grant effect to center
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTargetRange(LOCATION_MZONE,0)
	e1:SetCondition(Maximum.centerCon)
	e1:SetTarget(Maximum.eftg)
	e1:SetLabelObject(eff)
	c:RegisterEffect(e1)
end
function Maximum.eftg(e,c)
	return c:IsType(TYPE_EFFECT) and c:IsMaximumModeSide()
end
--function to add everything related to Left/Right Maximum Monster behaviour
--c=card to register
function Card.AddSideMaximumHandler(c,eff)
	--change atk
	local baseeff=Effect.CreateEffect(c)
	baseeff:SetType(EFFECT_TYPE_SINGLE)
	baseeff:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	baseeff:SetRange(LOCATION_MZONE)
	baseeff:SetCondition(Maximum.sideCon)

	local e1=baseeff:Clone()
	e1:SetCode(EFFECT_SET_BASE_ATTACK)
	e1:SetValue(Maximum.maxCenterVal(Card.GetMaximumAttack))
	c:RegisterEffect(e1)

	local e0=baseeff:Clone()
	e0:SetCode(EFFECT_SET_ATTACK_FINAL)
	e0:SetValue(Maximum.maxCenterVal(Card.GetAttack))
	c:RegisterEffect(e0)

	--change level
	local e2=baseeff:Clone()
	e2:SetCode(EFFECT_CHANGE_LEVEL)
	e2:SetValue(Maximum.maxCenterVal(Card.GetLevel))
	c:RegisterEffect(e2)
	--change name
	local e3=baseeff:Clone()
	e3:SetCode(EFFECT_CHANGE_CODE)
	e3:SetValue(Maximum.maxCenterVal(Card.GetCode))
	c:RegisterEffect(e3)
	--change Race
	local e4=baseeff:Clone()
	e4:SetCode(EFFECT_CHANGE_RACE)
	e4:SetValue(Maximum.maxCenterVal(Card.GetRace))
	c:RegisterEffect(e4)
	--change attribute
	local e5=baseeff:Clone()
	e5:SetCode(EFFECT_CHANGE_ATTRIBUTE)
	e5:SetValue(Maximum.maxCenterVal(Card.GetAttribute))
	c:RegisterEffect(e5)
	--grant effect to center
	local e6=Effect.CreateEffect(c)
	e6:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	e6:SetRange(LOCATION_MZONE)
	e6:SetTargetRange(LOCATION_MZONE,0)
	e6:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e6:SetCondition(Maximum.sideCon)
	e6:SetTarget(Maximum.eftgMax)
	e6:SetLabelObject(eff)
	c:RegisterEffect(e6)

	--cannot be battle target
	local e7=baseeff:Clone()
	e7:SetCode(EFFECT_CANNOT_BE_BATTLE_TARGET)
	e7:SetValue(aux.imval1)
	c:RegisterEffect(e7)

	--cannot be changed to def
	local e8=baseeff:Clone()
	e8:SetCode(EFFECT_CANNOT_CHANGE_POSITION)
	c:RegisterEffect(e8)
	local e8=baseeff:Clone()
	e8:SetCode(EFFECT_CANNOT_CHANGE_POS_E)
	c:RegisterEffect(e8)

	--cannot be tributed for a tribute summon
	local e10=Effect.CreateEffect(c)
	e10:SetType(EFFECT_TYPE_SINGLE)
	e10:SetCode(EFFECT_UNRELEASABLE_SUM)
	e10:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e10:SetCondition(Maximum.sideCon)
	e10:SetValue(1)
	c:RegisterEffect(e10)
	--cannot declare attack
	local e11=Effect.CreateEffect(c)
	e11:SetType(EFFECT_TYPE_SINGLE)
	e11:SetCode(EFFECT_CANNOT_ATTACK)
	e11:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e11:SetCondition(Maximum.sideCon)
	c:RegisterEffect(e11)

	--cannot activate effect if side piece
	local e12=baseeff:Clone()
	e12:SetCode(EFFECT_CANNOT_TRIGGER)
	c:RegisterEffect(e12)

	--cannot be used as material
	local e13=Effect.CreateEffect(c)
	e13:SetType(EFFECT_TYPE_SINGLE)
	e13:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e13:SetCode(EFFECT_CANNOT_BE_MATERIAL)
	e13:SetCondition(Maximum.sideCon)
	e13:SetValue(aux.cannotmatfilter(SUMMON_TYPE_FUSION,SUMMON_TYPE_SYNCHRO,SUMMON_TYPE_XYZ,SUMMON_TYPE_LINK))
	c:RegisterEffect(e13)

	--self destroy
	local e14=Effect.CreateEffect(c)
	e14:SetType(EFFECT_TYPE_SINGLE)
	e14:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_CANNOT_DISABLE)
	e14:SetRange(LOCATION_MZONE)
	e14:SetCode(EFFECT_SELF_DESTROY)
	e14:SetCondition(Maximum.SelfDestructCondition)
	c:RegisterEffect(e14)

	--makes so it virtually cannot have any DEF
	local e16=Effect.CreateEffect(c)
	e16:SetType(EFFECT_TYPE_SINGLE)
	e16:SetCode(EFFECT_UPDATE_DEFENSE)
	e16:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e16:SetCondition(Maximum.sideCon)
	e16:SetValue(-1000000)
	c:RegisterEffect(e16)

	--cannot be tributed for a cost or a Ritual Summon
	local e17=Effect.CreateEffect(c)
	e17:SetType(EFFECT_TYPE_SINGLE)
	e17:SetCode(EFFECT_UNRELEASABLE_NONSUM)
	e17:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e17:SetCondition(Maximum.sideCon)
	e17:SetValue(1)
	c:RegisterEffect(e17)

	baseeff:Reset()
end
function Maximum.SelfDestructCondition(e)
	return e:GetHandler():IsMaximumModeSide() and not Duel.IsExistingMatchingCard(Card.IsMaximumModeCenter,e:GetHandlerPlayer(),LOCATION_ONFIELD,0,1,nil)
end
function Maximum.GetMaximumCenter(tp)
	return Duel.GetMatchingGroup(Card.IsMaximumModeCenter,tp,LOCATION_MZONE,0,nil):GetFirst()
end
function Maximum.maxCenterVal(f)
	return function(e,c)
		local tc=Maximum.GetMaximumCenter(e:GetHandlerPlayer())
		return tc and f(tc)
	end
end
function Maximum.eftgMax(e,c)
	return c:IsType(TYPE_EFFECT) and c:IsMaximumMode() and c~=e:GetHandler()
end
function Maximum.sideCon(e)
	local tc=Maximum.GetMaximumCenter(e:GetHandlerPlayer())
	return tc and e:GetHandler():IsMaximumModeSide()
end
--functions to handle counting monsters but without the side Maximum monsters (the L/R max monsters are subtracted from the count)
function Duel.GetMatchingGroupCountRush(f,tp,LOCP1,LOCP2,exclude,...)
	local maxi=Duel.GetMatchingGroupCount(aux.FilterMaximumSideFunction(f,...),tp,LOCP1,LOCP2,exclude)
	return Duel.GetMatchingGroupCount(f,tp,LOCP1,LOCP2,exclude,...)-maxi
end
--function that return only the side monsters
function Auxiliary.FilterMaximumSideFunction(f,...)
	local params={...}
	return function(target)
				return target:IsMaximumModeSide() and f(target,table.unpack(params))
			end
end
--function that exclude L/R Maximum Mode
function Auxiliary.FilterMaximumSideFunctionEx(f,...)
	local params={...}
	return function(target)
				return
				((not target:IsMaximumMode()) or (not (target:IsMaximumMode() and not target:IsMaximumModeCenter())))
				and f(target,table.unpack(params))
			end
end
-- function that return the count of a location P1 et P2 minus the Maximum Side
function Duel.GetFieldGroupCountRush(player, p1, p2)
	return Duel.GetMatchingGroupCount(Card.IsNotMaximumModeSide,player,p1,p2,nil)
end
--Function that returns the same as GetMatchingGroup, but removes L/R Maximum mode monsters from the group
function Duel.GetMatchingGroupRush(f,player,loc1,loc2,exc,...)
	return Duel.GetMatchingGroup(Auxiliary.FilterMaximumSideFunctionEx(f,...),player,loc1,loc2,exc)
end
--function that add every parts of the Maximum Mode monster to the group
function Group.AddMaximumCheck(group)
	local g=group:Clone()
	for tc in aux.Next(group) do
		if tc:IsMaximumMode() then
			local g2=Duel.GetMatchingGroup(Card.IsMaximumMode,tc:GetControler(),LOCATION_MZONE,0,tc)
			g:Merge(g2)
		end
	end
	return g
end
-- summon only in attack
local function summon_pos_target(e,c)
	return c:IsMaximumMode()
end
local function register_spsummon_pos()
	local e1=Effect.GlobalEffect()
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_FORCE_SPSUMMON_POSITION)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetTargetRange(1,1)
	e1:SetTarget(summon_pos_target)
	e1:SetValue(POS_FACEUP_ATTACK)
	Duel.RegisterEffect(e1,0)
	local e2=Effect.GlobalEffect()
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_FORCE_MZONE)
	e2:SetTargetRange(0xff,0xff)
	e2:SetTarget(summon_pos_target)
	e2:SetValue(function(e,c)
					if c:IsMaximumModeCenter() then
						return 0x4
					elseif c:IsMaximumModeLeft() then
						return 0x2
					else return 0x8
					end
				end)
	Duel.RegisterEffect(e2,0)
end
register_spsummon_pos()
Debug.ReloadFieldBegin=(function()
	local old=Debug.ReloadFieldBegin
	return function(...)
			old(...)
			register_spsummon_pos()
		end
	end
)()

--handling for tribute summon (when a Maximum monster is Tributed, its side pieces go at the same place as the center piece for the same reason)
function Maximum.cfilter(c,tp)
	return c:IsReason(REASON_SUMMON) and c:IsPreviousLocation(LOCATION_MZONE) and c:IsPreviousControler(tp) and c:WasMaximumMode()
end
function Maximum.tribcon(e,tp,eg,ep,ev,re,r,rp)
	return eg:IsExists(Maximum.cfilter,1,nil,tp)
end
function Maximum.tribop(e,tp,eg,ep,ev,re,r,rp)
	local c=eg:Filter(Card.WasMaximumMode,nil):GetFirst()
	local g=Duel.GetMatchingGroup(Card.IsMaximumMode,c:GetControler(),LOCATION_MZONE,0,nil)
	Duel.Sendto(g,c:GetDestination(),0)
	for tc in aux.Next(g) do
		tc:SetReason(c:GetReason())
	end
end
--handling for battle destruction (same as above but for battle destruction)
function Maximum.battlecon(e,tp,eg,ep,ev,re,r,rp)
    local c=e:GetHandler()
    return c:IsReason(REASON_BATTLE) and eg:IsContains(c)
end
function Maximum.GetSidePieces(c,tc)
	return c:HasFlagEffect(FLAG_MAXIMUM_SIDE_RELATION+tc:GetCardID())
end
function Maximum.battleop(e,tp,eg,ep,ev,re,r,rp)
	local g=Duel.GetMatchingGroup(Maximum.GetSidePieces,e:GetHandler():GetPreviousControler(),LOCATION_ALL,LOCATION_ALL,nil,e:GetHandler())
	if e:GetHandler():GetDestination()==LOCATION_DECK then
		--We assume that the monsters are placed on the bottom of the Deck. We need to find another way if the monsters should be shuffled into the Deck instead.
		Duel.SendtoDeck(g,nil,SEQ_DECKBOTTOM,REASON_EFFECT)
		Duel.SortDeckbottom(e:GetHandler():GetOwner(),e:GetHandler():GetOwner(),3)
	else
		Duel.Sendto(g,e:GetHandler():GetDestination(),0)
	end
	for tc in aux.Next(g) do
		tc:SetReason(eg:GetFirst():GetReason())
	end
end

end

EDO_LIBS["proc_normal.lua"]=function() local _ENV=EDO_ENV
--tribute
function Auxiliary.AddNormalSummonProcedure(c,ns,opt,min,max,val,desc,f,sumop)
	val = val or SUMMON_TYPE_TRIBUTE
	local e1=Effect.CreateEffect(c)
	if desc then e1:SetDescription(desc) end
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetType(EFFECT_TYPE_SINGLE)
	if ns and opt then
		e1:SetCode(EFFECT_SUMMON_PROC)
	else
		e1:SetCode(EFFECT_LIMIT_SUMMON_PROC)
		local card_metatable=c:GetMetatable()
		if min~=nil and (card_metatable.min_tribute_req==nil or min<card_metatable.min_tribute_req) then
			card_metatable.min_tribute_req=min
		end
		if max~=nil and (card_metatable.max_tribute_req==nil or max>card_metatable.max_tribute_req) then
			card_metatable.max_tribute_req=max
		end
	end
	if ns then
		e1:SetCondition(Auxiliary.NormalSummonCondition1(min,max,f,opt))
		e1:SetTarget(Auxiliary.NormalSummonTarget(min,max,f))
		e1:SetOperation(Auxiliary.NormalSummonOperation(min,max,sumop))
	else
		e1:SetCondition(Auxiliary.NormalSummonCondition2())
	end
	e1:SetValue(val)
	c:RegisterEffect(e1)
	return e1
end
local function maplevel(level)
	if level>=5 and level<=6 then
		return 1
	elseif level>=7 then
		return 2
	end
	return 0
end
function Auxiliary.NormalSummonCondition1(min,max,f,opt)
	return function (e,c,minc,zone,relzone,exeff)
		if c==nil then return true end
		local tp=c:GetControler()
		local mg=Duel.GetTributeGroup(c):Match(Auxiliary.IsZone,nil,relzone,tp)
		if f then
			mg:Match(f,nil,tp)
		end
		local tributes=maplevel(c:GetLevel())
		return (not opt or (tributes>0 and tributes~=max)) and minc<=min and Duel.CheckTribute(c,min,max,mg,tp,zone)
	end
end
function Auxiliary.NormalSummonCondition2()
	return function (e,c,minc,zone,relzone,exeff)
		if c==nil then return true end
		return false
	end
end
function Auxiliary.NormalSummonTarget(min,max,f)
	return function (e,tp,eg,ep,ev,re,r,rp,chk,c,minc,zone,relzone,exeff)
		local mg=Duel.GetTributeGroup(c):Match(Auxiliary.IsZone,nil,relzone,tp)
		if f then
			mg:Match(f,nil,tp)
		end
		local g=Duel.SelectTribute(tp,c,min,max,mg,tp,zone,Duel.IsSummonCancelable())
		if g and #g>0 then
			g:KeepAlive()
			e:SetLabelObject(g)
			return true
		end
		return false
	end
end
function Auxiliary.NormalSummonOperation(min,max,sumop)
	return function (e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
		local g=e:GetLabelObject()
		c:SetMaterial(g)
		Duel.Release(g,REASON_SUMMON+REASON_MATERIAL)
		if sumop then
			sumop(g:Clone(),e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
		end
		g:DeleteGroup()
	end
end
--add normal set
function Auxiliary.AddNormalSetProcedure(c,ns,opt,min,max,val,desc,f,sumop)
	val = val or SUMMON_TYPE_TRIBUTE
	local e1=Effect.CreateEffect(c)
	if desc then e1:SetDescription(desc) end
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetType(EFFECT_TYPE_SINGLE)
	if ns and opt then
		e1:SetCode(EFFECT_SET_PROC)
	else
		e1:SetCode(EFFECT_LIMIT_SET_PROC)
		local card_metatable=c:GetMetatable()
		if min~=nil and (card_metatable.min_tribute_req==nil or min<card_metatable.min_tribute_req) then
			card_metatable.min_tribute_req=min
		end
		if max~=nil and (card_metatable.max_tribute_req==nil or max>card_metatable.max_tribute_req) then
			card_metatable.max_tribute_req=max
		end
	end
	if ns then
		e1:SetCondition(Auxiliary.NormalSetCondition1(min,max,f))
		e1:SetTarget(Auxiliary.NormalSetTarget(min,max,f))
		e1:SetOperation(Auxiliary.NormalSetOperation(min,max,sumop))
	else
		e1:SetCondition(Auxiliary.NormalSetCondition2())
	end
	e1:SetValue(val)
	c:RegisterEffect(e1)
	return e1
end
function Auxiliary.NormalSetCondition1(min,max,f,opt)
	return function (e,c,minc,zone,relzone,exeff)
		if c==nil then return true end
		local tp=c:GetControler()
		local mg=Duel.GetTributeGroup(c):Match(Auxiliary.IsZone,nil,relzone,tp)
		if f then
			mg:Match(f,nil,tp)
		end
		local tributes=maplevel(c:GetLevel())
		return (not opt or (tributes>0 and tributes~=max)) and minc<=min and Duel.CheckTribute(c,min,max,mg,tp,zone)
	end
end
function Auxiliary.NormalSetCondition2()
	return function (e,c,minc,zone,relzone,exeff)
		if c==nil then return true end
		return false
	end
end
function Auxiliary.NormalSetTarget(min,max,f)
	return function (e,tp,eg,ep,ev,re,r,rp,chk,c,minc,zone,relzone,exeff)
		local mg=Duel.GetTributeGroup(c):Match(Auxiliary.IsZone,nil,relzone,tp)
		if f then
			mg:Match(f,nil,tp)
		end
		local g=Duel.SelectTribute(tp,c,min,max,mg,tp,zone,Duel.IsSummonCancelable())
		if g and #g>0 then
			g:KeepAlive()
			e:SetLabelObject(g)
			return true
		end
		return false
	end
end
function Auxiliary.NormalSetOperation(min,max,sumop)
	return function (e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
		local g=e:GetLabelObject()
		c:SetMaterial(g)
		Duel.Release(g,REASON_SUMMON+REASON_MATERIAL)
		if sumop then
			sumop(g:Clone(),e,tp,eg,ep,ev,re,r,rp,c,minc,zone,relzone,exeff)
		end
		g:DeleteGroup()
	end
end

end

EDO_LIBS["proc_pendulum.lua"]=function() local _ENV=EDO_ENV
if not aux.PendulumProcedure then
	aux.PendulumProcedure = {}
	Pendulum = aux.PendulumProcedure
end
if not Pendulum then
	Pendulum = aux.PendulumProcedure
end
--add procedure to Pendulum monster, also allows registeration of activation effect
Pendulum.AddProcedure = aux.FunctionWithNamedArgs(
function(c,reg,desc)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	if desc then
		e1:SetDescription(desc)
	else
		e1:SetDescription(1163)
	end
	e1:SetCode(EFFECT_SPSUMMON_PROC_G)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetRange(LOCATION_PZONE)
	e1:SetCondition(Pendulum.Condition())
	e1:SetOperation(Pendulum.Operation())
	e1:SetValue(SUMMON_TYPE_PENDULUM)
	c:RegisterEffect(e1)
	--register by default
	if reg==nil or reg then
		local e2=Effect.CreateEffect(c)
		e2:SetDescription(1160)
		e2:SetType(EFFECT_TYPE_ACTIVATE)
		e2:SetCode(EVENT_FREE_CHAIN)
		e2:SetRange(LOCATION_HAND)
		c:RegisterEffect(e2)
	end
end,"handler","register","desc")
function Pendulum.Filter(c,e,tp,lscale,rscale,lvchk)
	if lscale>rscale then lscale,rscale=rscale,lscale end
	local lv=0
	if c.pendulum_level then
		lv=c.pendulum_level
	else
		lv=c:GetLevel()
	end
	return (c:IsLocation(LOCATION_HAND) or (c:IsFaceup() and c:IsType(TYPE_PENDULUM)))
		and (lvchk or (lv>lscale and lv<rscale) or c:IsHasEffect(511004423)) and c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_PENDULUM,tp,false,false)
		and not c:IsForbidden()
end
function Pendulum.Condition()
	return	function(e,c,inchain,re,rp)
				if c==nil then return true end
				local tp=c:GetControler()
				local rpz=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
				if rpz==nil or c==rpz or (not inchain and Duel.GetFlagEffect(tp,10000000)>0) then return false end
				local lscale=c:GetLeftScale()
				local rscale=rpz:GetRightScale()
				local loc=0
				if Duel.GetLocationCount(tp,LOCATION_MZONE)>0 then loc=loc+LOCATION_HAND end
				if Duel.GetLocationCountFromEx(tp,tp,nil,TYPE_PENDULUM)>0 then loc=loc+LOCATION_EXTRA end
				if loc==0 then return false end
				local g=nil
				if og then
					g=og:Filter(Card.IsLocation,nil,loc)
				else
					g=Duel.GetFieldGroup(tp,loc,0)
				end
				return g:IsExists(Pendulum.Filter,1,nil,e,tp,lscale,rscale,c:IsHasEffect(511007000) and rpz:IsHasEffect(511007000))
			end
end
function Pendulum.Operation()
	return	function(e,tp,eg,ep,ev,re,r,rp,c,sg,inchain)
				local rpz=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
				local lscale=c:GetLeftScale()
				local rscale=rpz:GetRightScale()
				local ft1=Duel.GetLocationCount(tp,LOCATION_MZONE)
				local ft2=Duel.GetLocationCountFromEx(tp,tp,nil,TYPE_PENDULUM)
				local ft=Duel.GetUsableMZoneCount(tp)
				if Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT) then
					if ft1>0 then ft1=1 end
					if ft2>0 then ft2=1 end
					ft=1
				end
				local loc=0
				if ft1>0 then loc=loc+LOCATION_HAND end
				if ft2>0 then loc=loc+LOCATION_EXTRA end
				local tg=nil
				if og then
					tg=og:Filter(Card.IsLocation,nil,loc):Match(Pendulum.Filter,nil,e,tp,lscale,rscale,c:IsHasEffect(511007000) and rpz:IsHasEffect(511007000))
				else
					tg=Duel.GetMatchingGroup(Pendulum.Filter,tp,loc,0,nil,e,tp,lscale,rscale,c:IsHasEffect(511007000) and rpz:IsHasEffect(511007000))
				end
				ft1=math.min(ft1,tg:FilterCount(Card.IsLocation,nil,LOCATION_HAND))
				ft2=math.min(ft2,tg:FilterCount(Card.IsLocation,nil,LOCATION_EXTRA))
				ft2=math.min(ft2,aux.CheckSummonGate(tp) or ft2)
				while true do
					local ct1=tg:FilterCount(Card.IsLocation,nil,LOCATION_HAND)
					local ct2=tg:FilterCount(Card.IsLocation,nil,LOCATION_EXTRA)
					local ct=ft
					if ct1>ft1 then ct=math.min(ct,ft1) end
					if ct2>ft2 then ct=math.min(ct,ft2) end
					local loc=0
					if ft1>0 then loc=loc+LOCATION_HAND end
					if ft2>0 then loc=loc+LOCATION_EXTRA end
					local g=tg:Filter(Card.IsLocation,sg,loc)
					if #g==0 or ft==0 then break end
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
					local tc=Group.SelectUnselect(g,sg,tp,#sg>0,Duel.IsSummonCancelable())
					if not tc then break end
					if sg:IsContains(tc) then
						sg:RemoveCard(tc)
						if tc:IsLocation(LOCATION_HAND) then
							ft1=ft1+1
						else
							ft2=ft2+1
						end
						ft=ft+1
					else
						sg:AddCard(tc)
						if c:IsHasEffect(511007000)~=nil or rpz:IsHasEffect(511007000)~=nil then
							if not Pendulum.Filter(tc,e,tp,lscale,rscale) then
								local pg=sg:Filter(aux.TRUE,tc)
								local ct0,ct3,ct4=#pg,pg:FilterCount(Card.IsLocation,nil,LOCATION_HAND),pg:FilterCount(Card.IsLocation,nil,LOCATION_EXTRA)
								sg:Sub(pg)
								ft1=ft1+ct3
								ft2=ft2+ct4
								ft=ft+ct0
							else
								local pg=sg:Filter(aux.NOT(Pendulum.Filter),nil,e,tp,lscale,rscale)
								sg:Sub(pg)
								if #pg>0 then
									if pg:GetFirst():IsLocation(LOCATION_HAND) then
										ft1=ft1+1
									else
										ft2=ft2+1
									end
									ft=ft+1
								end
							end
						end
						if tc:IsLocation(LOCATION_HAND) then
							ft1=ft1-1
						else
							ft2=ft2-1
						end
						ft=ft-1
					end
				end
				if #sg>0 then
					if not inchain then
						Duel.RegisterFlagEffect(tp,10000000,RESET_PHASE+PHASE_END+RESET_SELF_TURN,0,1)
					end
					Duel.HintSelection(Group.FromCards(c),true)
					Duel.HintSelection(Group.FromCards(rpz),true)
				end
			end
end
function Pendulum.PlayerCanGainAdditionalPendulumSummon(player,effect_flag)
	return not (Duel.HasFlagEffect(player,CARD_ZEFRAATH) or Duel.HasFlagEffect(player,effect_flag)) and Duel.IsTurnPlayer(player) and not Duel.IsPhase(PHASE_END)
end
function Pendulum.GrantAdditionalPendulumSummon(handler,pendulum_filter,player,pendulum_location,hint_description,effect_description,owner_card_id,reset,reset_count)
	if not Pendulum.PlayerCanGainAdditionalPendulumSummon(player,owner_card_id) then return end
	reset=reset or RESET_PHASE|PHASE_END
	reset_count=reset_count or 1
	aux.RegisterClientHint(handler,0,player,1,0,hint_description,reset,reset_count)
	local flag_id=owner_card_id==CARD_ZEFRAATH and owner_card_id+1 or owner_card_id
	Duel.RegisterFlagEffect(player,flag_id,reset,0,reset_count)
	---Create an extra Pendulum Summon effect
	local extra_pendulum_effect=Pendulum.CreateAdditionalPendulumSummonEffect(handler,pendulum_filter,pendulum_location,effect_description,owner_card_id,reset,reset_count)
	--Grant the above effect to cards in your Pendulum Zones
	local e1=Effect.CreateEffect(handler)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	e1:SetTargetRange(LOCATION_SZONE,0)
	e1:SetTarget(function(e,c) return c:IsLocation(LOCATION_PZONE) end)
	e1:SetLabelObject(extra_pendulum_effect)
	e1:SetReset(reset,reset_count)
	Duel.RegisterEffect(e1,player)
	if pendulum_location&LOCATION_EXTRA==0 then return end
	--Create an equivalent effect for "Harmonic Oscillation"
	local harmonic_effect=Pendulum.CreateHarmonicOscillationEffect(handler,pendulum_filter,effect_description,owner_card_id)
	--Grant the above effect to cards in your opponent's Pendulum Zones
	local e2=e1:Clone()
	e2:SetTargetRange(0,LOCATION_SZONE)
	e2:SetLabelObject(harmonic_effect)
	Duel.RegisterEffect(e2,player)
end
function Pendulum.CreateAdditionalPendulumSummonEffect(handler,pendulum_filter,pendulum_location,effect_description,owner_card_id,reset,reset_count)
	pendulum_filter=pendulum_filter or aux.TRUE
	pendulum_location=pendulum_location or LOCATION_HAND|LOCATION_EXTRA
	effect_description=effect_description or 1163
	reset=reset or RESET_PHASE|PHASE_END
	reset_count=reset_count or 1
	
	local function AdditionalPendulumSummonCondition(pendulum_filter,pendulum_location)
		return function(e,c,inchain,re,rp)
			if c==nil then return true end
			if inchain then return false end
			local tp=c:GetControler()
			if Duel.HasFlagEffect(tp,CARD_ZEFRAATH) then return false end
			local available_zones_count=0
			if pendulum_location&LOCATION_HAND>0 then available_zones_count=Duel.GetLocationCount(tp,LOCATION_MZONE) end
			if pendulum_location&LOCATION_EXTRA>0 then available_zones_count=available_zones_count+Duel.GetLocationCountFromEx(tp) end
			if available_zones_count==0 then return false end
			local right_scale_card=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
			if right_scale_card==nil or c==right_scale_card then return false end
			local left_scale=c:GetLeftScale()
			local right_scale=right_scale_card:GetRightScale()
			if left_scale>right_scale then left_scale,right_scale=right_scale,left_scale end
			return Duel.IsExistingMatchingCard(aux.AND(Pendulum.Filter,pendulum_filter),tp,pendulum_location,0,1,nil,e,tp,left_scale,right_scale)
		end
	end
	local function AdditionalPendulumSummonOperation(pendulum_filter,pendulum_location,owner_card_id)
		return function(e,tp,eg,ep,ev,re,r,rp,c,sg,inchain)
			local right_scale_card=Duel.GetFieldCard(tp,LOCATION_PZONE,1)
			local left_scale=c:GetLeftScale()
			local right_scale=right_scale_card:GetRightScale()
			if left_scale>right_scale then left_scale,right_scale=right_scale,left_scale end
			local mmz_count=0
			local emz_count=0
			if pendulum_location&LOCATION_HAND>0 then mmz_count=Duel.GetLocationCount(tp,LOCATION_MZONE) end
			if pendulum_location&LOCATION_EXTRA>0 then emz_count=Duel.GetLocationCountFromEx(tp) end
			local usable_mzone_count=Duel.GetUsableMZoneCount(tp)
			if Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT) then
				if mmz_count>0 then mmz_count=1 end
				if emz_count>0 then emz_count=1 end
				usable_mzone_count=1
			end
			local available_summon_group=Duel.GetMatchingGroup(aux.AND(Pendulum.Filter,pendulum_filter),tp,pendulum_location,0,nil,e,tp,left_scale,right_scale)
			mmz_count=math.min(mmz_count,available_summon_group:FilterCount(Card.IsLocation,nil,LOCATION_HAND))
			emz_count=math.min(emz_count,available_summon_group:FilterCount(Card.IsLocation,nil,LOCATION_EXTRA))
			emz_count=math.min(emz_count,aux.CheckSummonGate(tp) or emz_count)
			while true do
				if usable_mzone_count==0 then break end
				local temp_location=0
				if mmz_count>0 then temp_location=temp_location|LOCATION_HAND end
				if emz_count>0 then temp_location=temp_location|LOCATION_EXTRA end
				local remaining_summon_group=available_summon_group:Filter(Card.IsLocation,sg,temp_location)
				if #remaining_summon_group==0 then break end
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
				local sc=Group.SelectUnselect(remaining_summon_group,sg,tp,#sg>0,Duel.IsSummonCancelable())
				if not sc then break end
				if sg:IsContains(sc) then
					sg:RemoveCard(sc)
					if sc:IsLocation(LOCATION_HAND) then
						mmz_count=mmz_count+1
					else
						emz_count=emz_count+1
					end
					usable_mzone_count=usable_mzone_count+1
				else
					sg:AddCard(sc)
					if sc:IsLocation(LOCATION_HAND) then
						mmz_count=mmz_count-1
					else
						emz_count=emz_count-1
					end
					usable_mzone_count=usable_mzone_count-1
				end
			end
			if #sg>0 then
				Duel.RegisterFlagEffect(tp,CARD_ZEFRAATH,RESET_PHASE|PHASE_END,0,1)
				Duel.Hint(HINT_CARD,0,owner_card_id)
				Duel.HintSelection(c)
				Duel.HintSelection(right_scale_card)
			end
		end
	end
	
	--This turn, you can conduct 1 Pendulum Summon of a monster(s) in addition to your Pendulum Summon (you can only gain this effect once per turn)
	local e1=Effect.CreateEffect(handler)
	e1:SetDescription(effect_description)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetCode(EFFECT_SPSUMMON_PROC_G)
	e1:SetRange(LOCATION_PZONE)
	e1:SetCondition(AdditionalPendulumSummonCondition(pendulum_filter,pendulum_location))
	e1:SetOperation(AdditionalPendulumSummonOperation(pendulum_filter,pendulum_location,owner_card_id))
	e1:SetValue(SUMMON_TYPE_PENDULUM)
	e1:SetReset(reset,reset_count)
	return e1
end
function Pendulum.CreateHarmonicOscillationEffect(handler,pendulum_filter,effect_description,owner_card_id,pendulum_flag)
	pendulum_filter=pendulum_filter or aux.TRUE
	pendulum_flag=pendulum_flag or CARD_ZEFRAATH
	effect_description=effect_description or aux.Stringid(CARD_HARMONIC_OSCILLATION,2)
	
	local function HarmonicOscillationCondition(pendulum_flag,pendulum_filter)
		return function(e,c,inchain,re,rp)
			if c==nil then return true end
			local tp=e:GetOwnerPlayer()
			if Duel.GetLocationCountFromEx(tp)<=0 or (inchain and tp==1-rp) or (not inchain and Duel.HasFlagEffect(tp,pendulum_flag)) or (inchain and pendulum_flag~=10000000) then return false end
			local right_scale_card=Duel.GetFieldCard(1-tp,LOCATION_PZONE,1)
			if right_scale_card==nil or not c:HasFlagEffect(CARD_HARMONIC_OSCILLATION) or not right_scale_card:HasFlagEffect(CARD_HARMONIC_OSCILLATION)
				or c:GetFlagEffectLabel(CARD_HARMONIC_OSCILLATION)~=right_scale_card:GetFlagEffectLabel(CARD_HARMONIC_OSCILLATION) then return false end
			local left_scale=c:GetLeftScale()
			local right_scale=right_scale_card:GetRightScale()
			if left_scale>right_scale then left_scale,right_scale=right_scale,left_scale end
			return Duel.IsExistingMatchingCard(aux.AND(Pendulum.Filter,pendulum_filter),tp,LOCATION_EXTRA,0,1,nil,e,tp,left_scale,right_scale)
		end
	end
	local function HarmonicOscillationOperation(pendulum_flag,pendulum_filter,owner_card_id)
		return function(e,tp,eg,ep,ev,re,r,rp,c,sg,inchain)
			local tp=e:GetOwnerPlayer()
			local right_scale_card=Duel.GetFieldCard(1-tp,LOCATION_PZONE,1)
			local left_scale=c:GetLeftScale()
			local right_scale=right_scale_card:GetRightScale()
			if left_scale>right_scale then left_scale,right_scale=right_scale,left_scale end
			local ft=Duel.GetLocationCountFromEx(tp)
			if Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT) then ft=1 end
			ft=math.min(ft,aux.CheckSummonGate(tp) or ft)
			Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
			local g=Duel.SelectMatchingCard(tp,aux.AND(Pendulum.Filter,pendulum_filter),tp,LOCATION_EXTRA,0,Duel.IsSummonCancelable() and 0 or 1,ft,nil,e,tp,left_scale,right_scale)
			if g then
				sg:Merge(g)
			end
			if #sg>0 then
				if not inchain then
					Duel.RegisterFlagEffect(tp,pendulum_flag,RESET_PHASE|PHASE_END,0,1)
				end
				if pendulum_flag~=10000000 then
					Duel.Hint(HINT_CARD,0,owner_card_id)
				end
				Duel.Hint(HINT_CARD,0,CARD_HARMONIC_OSCILLATION)
				Duel.HintSelection(c)
				Duel.HintSelection(right_scale_card)
			end
		end
	end
	
	--While both targets are in their Pendulum Zones, you can Pendulum Summon using their Pendulum Scales this turn, but only from the Extra Deck
	local e1=Effect.CreateEffect(handler)
	e1:SetDescription(effect_description)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_BOTH_SIDE)
	e1:SetCode(EFFECT_SPSUMMON_PROC_G)
	e1:SetRange(LOCATION_PZONE)
	e1:SetCondition(HarmonicOscillationCondition(pendulum_flag,pendulum_filter))
	e1:SetOperation(HarmonicOscillationOperation(pendulum_flag,pendulum_filter,owner_card_id))
	e1:SetValue(SUMMON_TYPE_PENDULUM)
	e1:SetReset(RESETS_STANDARD_PHASE_END)
	--Reset the above effect if the right Pendulum Scale leaves the field
	local e2=Effect.CreateEffect(handler)
	e2:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e2:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetCode(EVENT_LEAVE_FIELD_P)
	e2:SetRange(LOCATION_PZONE)
	e2:SetOperation(function() if e1 then e1:Reset() end end)
	e2:SetReset(RESETS_STANDARD_PHASE_END)
	return e1,e2
end
end

EDO_LIBS["proc_persistent.lua"]=function() local _ENV=EDO_ENV

--add procedure to persistent traps
function Auxiliary.AddPersistentProcedure(c,p,f,category,property,hint1,hint2,con,cost,tg,op,anypos)
	--Note: p==0 is check persistent trap controler, p==1 for opponent's, PLAYER_ALL for both player's monsters
	--anypos is check for face-up/any
	--Activate
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1068)
	if category then
		e1:SetCategory(category)
	end
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	if hint1 or hint2 then
		if hint1==hint2 then
			e1:SetHintTiming(hint1)
		elseif hint1 and not hint2 then
			e1:SetHintTiming(hint1,0)
		elseif hint2 and not hint1 then
			e1:SetHintTiming(0,hint2)
		else
			e1:SetHintTiming(hint1,hint2)
		end
	end
	if property then
		e1:SetProperty(EFFECT_FLAG_CARD_TARGET+property)
	else
		e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	end
	if con then
		e1:SetCondition(con)
	end
	if cost then
		e1:SetCost(cost)
	end
	e1:SetTarget(Auxiliary.PersistentTarget(tg,p,f))
	e1:SetOperation(op)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetRange(LOCATION_SZONE)
	e2:SetCode(EVENT_CHAIN_SOLVED)
	e2:SetLabelObject(e1)
	e2:SetCondition(Auxiliary.PersistentTgCon)
	e2:SetOperation(Auxiliary.PersistentTgOp(anypos))
	c:RegisterEffect(e2)
end
function Auxiliary.PersistentFilter(c,p,f,e,tp,tg,eg,ep,ev,re,r,rp)
	return (p==PLAYER_ALL or c:IsControler(p)) and (not f or f(c,e,tp)) and (not tg or tg(e,tp,eg,ep,ev,re,r,rp,c,0))
end
function Auxiliary.PersistentTarget(tg,p,f)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
				local player=nil
				if p==0 then
					player=tp
				elseif p==1 then
					player=1-tp
				elseif p==PLAYER_ALL or p==nil then
					player=PLAYER_ALL
				end
				if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsFaceup() and Auxiliary.PersistentFilter(chkc,player,f,e,tp) end
				if chk==0 then return Duel.IsExistingTarget(Auxiliary.PersistentFilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil,player,f,e,tp,tg,eg,ep,ev,re,r,rp)
					and player~=nil end
				Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_FACEUP)
				local g=Duel.SelectTarget(tp,Auxiliary.PersistentFilter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil,player,f,e,tp)
				if tg then tg(e,tp,eg,ep,ev,re,r,rp,g:GetFirst(),1) end
			end
end
function Auxiliary.PersistentTgCon(e,tp,eg,ep,ev,re,r,rp)
	return re==e:GetLabelObject()
end
function Auxiliary.PersistentTgOp(anypos)
	return function(e,tp,eg,ep,ev,re,r,rp)
			local c=e:GetHandler()
			local tc=Duel.GetChainInfo(ev,CHAININFO_TARGET_CARDS):GetFirst()
			if c:IsRelateToEffect(re) and tc and (anypos or tc:IsFaceup()) and tc:IsRelateToEffect(re) then
				c:SetCardTarget(tc)
				c:CreateRelation(tc,RESET_EVENT+RESETS_STANDARD)
			end
		end
end
function Auxiliary.PersistentTargetFilter(e,c)
	return e:GetHandler():IsHasCardTarget(c)
end

end

EDO_LIBS["proc_ritual.lua"]=function() local _ENV=EDO_ENV
if not aux.RitualProcedure then
	aux.RitualProcedure = {}
	Ritual = aux.RitualProcedure
end
if not Ritual then
	Ritual = aux.RitualProcedure
end
function Ritual.GetMatchingFilterFunction(c)
	local mt=c.__index
	if not mt.ritual_matching_function or not mt.ritual_matching_function[c] then
		return aux.TRUE
	end
	return mt.ritual_matching_function[c]
end
function Ritual.CheckMatFilter(matfilter,e,tp,mg,mg2)
	if matfilter then
		if type(matfilter)=="function" then
			mg:Remove(aux.NOT(matfilter),nil,e,tp)
			mg2:Remove(aux.NOT(matfilter),nil,e,tp)
		else
			local f=function(c)
						return not matfilter:IsContains(c)
					end
			mg:Remove(f,nil)
			mg2:Remove(f,nil)
		end
	end
end
--The current total level to match for the monster being summoned, to be used with monsters that can be used as whole tribute
Ritual.SummoningLevel=nil
function Ritual.AddWholeLevelTribute(c,condition)
	local e=Effect.CreateEffect(c)
	e:SetType(EFFECT_TYPE_SINGLE)
	e:SetCode(EFFECT_RITUAL_LEVEL)
	e:SetValue(Ritual.WholeLevelTributeValue(condition))
	c:RegisterEffect(e)
	return e
end
function Ritual.WholeLevelTributeValue(cond)
	return function(e,c)
		local lv=e:GetHandler():GetLevel()
		if cond(c,e) then
			local clv=Ritual.SummoningLevel or c:GetLevel()
			return (lv<<16)|clv
		else return lv end
	end
end
--Ritual Summon
Ritual.CreateProc = aux.FunctionWithNamedArgs(
function(c,_type,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
	--lv can be a function (like GetLevel/GetOriginalLevel), fixed level, if nil it defaults to GetLevel
	if filter and type(filter)=="function" then
		local mt=c.__index
		if not mt.ritual_matching_function then
			mt.ritual_matching_function={}
		end
		mt.ritual_matching_function[c]=filter
	end
	local e1=Effect.CreateEffect(c)
	if desc then
		e1:SetDescription(desc)
	else
		e1:SetDescription(1171)
	end
	e1:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e1:SetType(EFFECT_TYPE_ACTIVATE)
	e1:SetCode(EVENT_FREE_CHAIN)
	e1:SetTarget(Ritual.Target(filter,_type,lv,extrafil,extraop,matfilter,stage2,location,forcedselection,specificmatfilter,requirementfunc,sumpos,extratg,self))
	e1:SetOperation(Ritual.Operation(filter,_type,lv,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,self))
	return e1
end,"handler","lvtype","filter","lv","desc","extrafil","extraop","matfilter","stage2","location","forcedselection","customoperation","specificmatfilter","requirementfunc","sumpos","extratg","self")

Ritual.AddProc = aux.FunctionWithNamedArgs(
function(c,_type,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
	local e1=Ritual.CreateProc(c,_type,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
	c:RegisterEffect(e1)
	return e1
end,"handler","lvtype","filter","lv","desc","extrafil","extraop","matfilter","stage2","location","forcedselection","customoperation","specificmatfilter","requirementfunc","sumpos","extratg","self")

local function WrapTableReturn(func)
	if func then
		return function(...)
			return {func(...)}
		end
	end
end
local function MergeForcedSelection(f1,f2)
	if f1==nil or f2==nil then
		return f1 or f2
	end
	return function(...)
		local ret1,ret2=f1(...)
		local repl1,repl2=f2(...)
		return ret1 and repl1,ret2 or repl2
	end
end
function Ritual.Filter(c,filter,_type,e,tp,m,m2,forcedselection,specificmatfilter,lv,requirementfunc,sumpos)
	if not (c:IsOriginalType(TYPE_RITUAL) and c:IsOriginalType(TYPE_MONSTER)) or (filter and not filter(c)) or not c:IsCanBeSpecialSummoned(e,SUMMON_TYPE_RITUAL,tp,false,true,sumpos) then return false end
	local lv=(lv and (type(lv)=="function" and lv(c)) or lv) or c:GetLevel()
	lv=math.max(1,lv)
	Ritual.SummoningLevel=lv
	local mg=m:Filter(Card.IsCanBeRitualMaterial,c,c)
	mg:Merge(m2-c)
	if c.ritual_custom_condition then
		return c:ritual_custom_condition(mg,forcedselection,_type)
	end
	if c.mat_filter then
		mg:Match(c.mat_filter,c,tp)
	end
	if specificmatfilter then
		mg:Match(specificmatfilter,nil,c,mg,tp)
	end
	forcedselection=MergeForcedSelection(c.ritual_custom_check,forcedselection)
	local res=aux.SelectUnselectGroup(mg,e,tp,1,lv,Ritual.Check(c,lv,WrapTableReturn(forcedselection),_type,requirementfunc),0)
	Ritual.SummoningLevel=nil
	return res
end
local function ExtraReleaseFilter(c,tp)
	return c:IsControler(1-tp) and c:IsHasEffect(EFFECT_EXTRA_RELEASE)
end
local function ForceExtraRelease(mg)
	return function(e,tp,g,c)
		return g:Includes(mg)
	end
end
local function GetDefaultSummonFromLocation()
	return Duel.IsDuelType(DUEL_EXTRA_DECK_RITUAL) and LOCATION_EXTRA or LOCATION_HAND
end
Ritual.Target = aux.FunctionWithNamedArgs(
function(filter,_type,lv,extrafil,extraop,matfilter,stage2,location,forcedselection,specificmatfilter,requirementfunc,sumpos,extratg,self)
	location = location or GetDefaultSummonFromLocation()
	sumpos = sumpos or POS_FACEUP
	return	function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then
					local mg=Duel.GetRitualMaterial(tp,not requirementfunc)
					local mg2=extrafil and extrafil(e,tp,eg,ep,ev,re,r,rp,chk) or Group.CreateGroup()
					--if an EFFECT_EXTRA_RITUAL_MATERIAL effect has a forcedselection of its own
					--add that forcedselection to the one of the Ritual Spell, if any
					local extra_eff_g=mg:Filter(Card.IsHasEffect,nil,EFFECT_EXTRA_RITUAL_MATERIAL)
					local func=forcedselection
					--if a card controlled by the opponent has EFFECT_EXTRA_RELEASE, then it MUST be
					--used as material
					local extra_mat_g=mg:Filter(ExtraReleaseFilter,nil,tp)
					if #extra_mat_g>0 then
						func=MergeForcedSelection(ForceExtraRelease(extra_mat_g),func)
					end
					if #extra_eff_g>0 then
						local prev_repl_function=nil
						for tmp_c in extra_eff_g:Iter() do
							local effs={tmp_c:IsHasEffect(EFFECT_EXTRA_RITUAL_MATERIAL)}
							for _,eff in ipairs(effs) do
								local repl_function=eff:GetLabelObject()
								if repl_function and prev_repl_function~=repl_function[1] then
									prev_repl_function=repl_function[1]
									func=MergeForcedSelection(func,repl_function[1])
								end
							end
						end
					end
					Ritual.CheckMatFilter(matfilter,e,tp,mg,mg2)
					return Duel.IsExistingMatchingCard(Ritual.Filter,tp,location,0,1,nil,filter,_type,e,tp,mg,mg2,func,specificmatfilter,lv,requirementfunc,sumpos)
				end
				if extratg then extratg(e,tp,eg,ep,ev,re,r,rp,chk) end
				Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,location)
			end
end,"filter","lvtype","lv","extrafil","extraop","matfilter","stage2","location","forcedselection","specificmatfilter","requirementfunc","sumpos","extratg","self")

function Auxiliary.RitualCheckAdditionalLevel(c,rc)
	local raw_level=c:GetRitualLevel(rc)
	local lv1=raw_level&0xffff
	local lv2=raw_level>>16
	if lv2>0 then
		return math.min(lv1,lv2)
	else
		return lv1
	end
end
function Ritual.Check(sc,lv,forcedselection,_type,requirementfunc)
	local chk
	if _type==RITPROC_EQUAL then
		chk=function(g) return g:GetSum(requirementfunc or Auxiliary.RitualCheckAdditionalLevel,sc)<=lv end
	else
		chk=function(g,c) return g:GetSum(requirementfunc or Auxiliary.RitualCheckAdditionalLevel,sc) - (requirementfunc or Auxiliary.RitualCheckAdditionalLevel)(c,sc)<=lv end
	end
	return function(sg,e,tp,mg,c)
		local res=chk(sg,c)
		if not res then return false,true end
		local stop=false
		if forcedselection then
			local ret=forcedselection(e,tp,sg,sc)
			res=ret[1]
			stop=ret[2] or stop
		end
		if res and not stop then
			if _type==RITPROC_EQUAL then
				res=sg:CheckWithSumEqual(requirementfunc or Card.GetRitualLevel,lv,#sg,#sg,sc)
			else
				Duel.SetSelectedCard(sg)
				res=sg:CheckWithSumGreater(requirementfunc or Card.GetRitualLevel,lv,sc)
			end
			local stop=false
			res=res and (sc:IsLocation(LOCATION_EXTRA) and Duel.GetLocationCountFromEx(tp,tp,sg,sc) or Duel.GetMZoneCount(tp,sg,tp))>0
		end
		return res,stop
	end
end
function Ritual.Finishcon(sc,lv,forcedselection,requirementfunc,_type)
	return function(sg,e,tp,mg)
		if forcedselection then
			local ret=forcedselection(e,tp,sg,sc)
			if not ret[1] then return false end
		end
		if _type==RITPROC_EQUAL then
			return sg:CheckWithSumEqual(requirementfunc or Card.GetRitualLevel,lv,#sg,#sg,sc)
		else
			Duel.SetSelectedCard(sg)
			return sg:CheckWithSumGreater(requirementfunc or Card.GetRitualLevel,lv,sc)
		end
	end
end

Ritual.Operation = aux.FunctionWithNamedArgs(
function(filter,_type,lv,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,self)
	location = location or GetDefaultSummonFromLocation()
	sumpos = sumpos or POS_FACEUP
	return	function(e,tp,eg,ep,ev,re,r,rp)
				local c=e:GetHandler()
				if self and not c:IsRelateToEffect(e) then return end
				local mg=Duel.GetRitualMaterial(tp,not requirementfunc)
				local mg2=extrafil and extrafil(e,tp,eg,ep,ev,re,r,rp) or Group.CreateGroup()
				--if an EFFECT_EXTRA_RITUAL_MATERIAL effect has a forcedselection of its own
				--add that forcedselection to the one of the Ritual Spell, if any
				local func=forcedselection
				local extra_eff_g=mg:Filter(Card.IsHasEffect,nil,EFFECT_EXTRA_RITUAL_MATERIAL)
				if #extra_eff_g>0 then
					local prev_repl_function=nil
					for tmp_c in extra_eff_g:Iter() do
						local effs={tmp_c:IsHasEffect(EFFECT_EXTRA_RITUAL_MATERIAL)}
						for _,eff in ipairs(effs) do
							local repl_function=eff:GetLabelObject()
							if repl_function and prev_repl_function~=repl_function[1] then
								prev_repl_function=repl_function[1]
								func=MergeForcedSelection(func,repl_function[1])
							end
						end
					end
				end
				--if a card controlled by the opponent has EFFECT_EXTRA_RELEASE, then it MUST be
				--used as material
				local extra_mat_g=mg:Filter(ExtraReleaseFilter,nil,tp)
				if #extra_mat_g>0 then
					func=MergeForcedSelection(ForceExtraRelease(extra_mat_g),func)
				end
				Ritual.CheckMatFilter(matfilter,e,tp,mg,mg2)
				local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
				local tg=Group.CreateGroup()
				if not self then
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SPSUMMON)
					tg=Duel.SelectMatchingCard(tp,aux.NecroValleyFilter(Ritual.Filter),tp,location,0,1,1,nil,filter,_type,e,tp,mg,mg2,func,specificmatfilter,lv,requirementfunc,sumpos)
				elseif Ritual.Filter(c,filter,_type,e,tp,mg,mg2,func,specificmatfilter,lv,requirementfunc,sumpos) and not c:IsHasEffect(EFFECT_NECRO_VALLEY) then
					tg:AddCard(c)
				end
				if #tg>0 then
					local tc=tg:GetFirst()
					local lv=(lv and (type(lv)=="function" and lv(tc)) or lv) or tc:GetLevel()
					lv=math.max(1,lv)
					Ritual.SummoningLevel=lv
					local mat=nil
					mg:Match(Card.IsCanBeRitualMaterial,tc,tc)
					mg:Merge(mg2-tc)
					if specificmatfilter then
						mg:Match(specificmatfilter,nil,tc,mg,tp)
					end
					if tc.ritual_custom_operation then
						tc:ritual_custom_operation(mg,func,_type)
						mat=tc:GetMaterial()
					else
						func=MergeForcedSelection(tc.ritual_custom_check,func)
						if tc.mat_filter then
							mg:Match(tc.mat_filter,tc,tp)
						end
						if ft>0 and not func then
							Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RELEASE)
							if _type==RITPROC_EQUAL then
								mat=mg:SelectWithSumEqual(tp,requirementfunc or Card.GetRitualLevel,lv,1,#mg,tc)
							else
								mat=mg:SelectWithSumGreater(tp,requirementfunc or Card.GetRitualLevel,lv,tc)
							end
						else
							mat=aux.SelectUnselectGroup(mg,e,tp,1,lv,Ritual.Check(tc,lv,WrapTableReturn(func),_type,requirementfunc),1,tp,HINTMSG_RELEASE,Ritual.Finishcon(tc,lv,WrapTableReturn(func),requirementfunc,_type))
						end
					end
					--check if a card from an "once per turn" EFFECT_EXTRA_RITUAL_MATERIAL effect was selected
					local extra_eff_g=mat:Filter(Card.IsHasEffect,nil,EFFECT_EXTRA_RITUAL_MATERIAL)
					for tmp_c in extra_eff_g:Iter() do
						local effs={tmp_c:IsHasEffect(EFFECT_EXTRA_RITUAL_MATERIAL)}
						for _,eff in ipairs(effs) do
							--if eff is OPT and tmp_c is not returned
							--by the Ritual Spell's exrafil
							--then use the count limit and register
							--the flag to turn the extra eff OFF
							--requires the EFFECT_EXTRA_RITUAL_MATERIAL effect
							--to check the flag in its condition
							local _,max_count_limit=eff:GetCountLimit()
							if max_count_limit>0 and not mg2:IsContains(tmp_c) then
								eff:UseCountLimit(tp,1)
								Duel.RegisterFlagEffect(tp,eff:GetHandler():GetCode(),RESET_PHASE+PHASE_END,0,1)
							end
						end
					end
					if not customoperation then
						tc:SetMaterial(mat)
						if extraop then
							extraop(mat:Clone(),e,tp,eg,ep,ev,re,r,rp,tc)
						else
							Duel.ReleaseRitualMaterial(mat)
						end
						Duel.BreakEffect()
						Duel.SpecialSummon(tc,SUMMON_TYPE_RITUAL,tp,tp,false,true,sumpos)
						tc:CompleteProcedure()
						if tc:IsFacedown() then Duel.ConfirmCards(1-tp,tc) end
						if stage2 then
							stage2(mat,e,tp,eg,ep,ev,re,r,rp,tc)
						end
					else
						customoperation(mat:Clone(),e,tp,eg,ep,ev,re,r,rp,tc)
					end
					Ritual.SummoningLevel=nil
				end
			end
end,"filter","lvtype","lv","extrafil","extraop","matfilter","stage2","location","forcedselection","customoperation","specificmatfilter","requirementfunc","sumpos","self")

--Ritual Summon, geq fixed lv
Ritual.AddProcGreater = aux.FunctionWithNamedArgs(
function(c,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
	return Ritual.AddProc(c,RITPROC_GREATER,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
end,"handler","filter","lv","desc","extrafil","extraop","matfilter","stage2","location","forcedselection","customoperation","specificmatfilter","requirementfunc","sumpos","extratg","self")

function Ritual.AddProcCode(c,_type,lv,desc,...)
	if not c:IsStatus(STATUS_COPYING_EFFECT) and c.fit_monster==nil then
		local mt=c:GetMetatable()
		mt.fit_monster={...}
	end
	return Ritual.AddProc(c,_type,Auxiliary.FilterBoolFunction(Card.IsCode,...),lv,desc)
end

function Ritual.AddProcGreaterCode(c,lv,desc,...)
	return Ritual.AddProcCode(c,RITPROC_GREATER,lv,desc,...)
end

--Ritual Summon, equal to
Ritual.AddProcEqual = aux.FunctionWithNamedArgs(
function(c,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
	return Ritual.AddProc(c,RITPROC_EQUAL,filter,lv,desc,extrafil,extraop,matfilter,stage2,location,forcedselection,customoperation,specificmatfilter,requirementfunc,sumpos,extratg,self)
end,"handler","filter","lv","desc","extrafil","extraop","matfilter","stage2","location","forcedselection","customoperation","specificmatfilter","requirementfunc","sumpos","extratg","self")

function Ritual.AddProcEqualCode(c,lv,desc,...)
	return Ritual.AddProcCode(c,RITPROC_EQUAL,lv,desc,...)
end

end

EDO_LIBS["proc_rush.lua"]=function() local _ENV=EDO_ENV
TributeSub={}
EFFECT_IS_LEGEND=160212041
-- List of Legend cards, to be used with Card.IsLegend
local LEGEND_LIST={160001000,160205001,160418001,160002000,160421015,160404001,160421016,160432004,160003000,
160006000,160417001,160429001,160318004,160417002,160310002,160417003,160011000,160012000,160008000,160005000,
160009000,160007000,160004000,160010000,160318001,160432002,160310001,160318002,160318003,160201009,160202048,
160203018,160203023,160204048,160204049,160205069,160205070,160206025,160310003,160318006,160408003,160411003,
160417004,160417006,160421017,160428099,160428100,160432003,160202019,160318005,160417005,160418003,160434005,
160436005,160437001,160206019,160206002,160206008,160206022,160206028,160013020,160440001,160440002,160440003,
160429002,160208063,160208064,160208065,160014065,160446002,160015056,160210001,160207060,160210032,160210029,
160210058,160440010,160016033,160016034,160440011,160211080,160402039,160017033,160402040,160429003,160320014,
160320038,160018036,160212004,160212003,160402044,160212075,160212001,160402045,160019063,160019064,160019065,
160213078,160213082,160402047,160213084,160020059,160213076,160020001,160020040,160020000,160214052,160323029,
160214020,160021065,160021027,160402052,160215086,160324001,160402055,160324022,160023000,160217058,160024000,
160024029,160402062,160402064,160219001,160402065,160459002,160459004,160459003,160459025,160219053,160219101,
160220049,160459026,160459027,160459028,160459032,160459033,160459035,160028021}
-- Returns if a card is a Legend. Can be updated if a GetOT function is added to the core
function Card.IsLegend(c)
	return c:IsHasEffect(EFFECT_IS_LEGEND) or c:IsOriginalCode(table.unpack(LEGEND_LIST))
end

if Duel.IsDuelType(DUEL_INVERTED_QUICK_PRIORITY) then
	--Traps cannot be chained to each other
	local traprush1=Effect.GlobalEffect()
	traprush1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	traprush1:SetCode(EVENT_CHAINING)
	traprush1:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
							local rc=re:GetHandler()
							if re:IsHasType(EFFECT_TYPE_ACTIVATE) and re:IsTrapEffect() then
								Duel.SetChainLimit(aux.FALSE)
							end
						end)
	Duel.RegisterEffect(traprush1,0)
	--Traps cannot miss timing and can be activated in the Damage Step
	Card.RegisterEffect=(function()
		local oldfunc=Card.RegisterEffect
		return function(card,eff,...)
			if card:IsTrap() and eff:IsHasType(EFFECT_TYPE_ACTIVATE) then
				local prop1,prop2=eff:GetProperty()
				eff:SetProperty(prop1|EFFECT_FLAG_DELAY|EFFECT_FLAG_DAMAGE_STEP,prop2)
			end
			--Detect if "eff" is a Continuous Effect
            local eff_type=eff:GetType()
            if not eff:IsActivated() and eff:GetRange()&LOCATION_MZONE>0 and eff:GetReset()==0
                and not eff:IsHasProperty(EFFECT_FLAG_CANNOT_DISABLE) then
                --Mark "card" as a card with a Continuous Effect
                card:RegisterFlagEffect(FLAG_HAS_CONTINUOUS_EFFECT,0,0,0)
                --Change the effect's condition to return false if it has the "negation" flag
                local prev_cond=eff:GetCondition()
                eff:SetCondition(function(e,...)
                                    return (prev_cond==nil or prev_cond(e,...)) and not e:GetHandler():HasFlagEffect(FLAG_NEGATE_CONTINUOUS_EFFECT)
                                end)
            end
            return oldfunc(card,eff,...)
		end
	end)()
end
function Card.IsCanChangePositionRush(c)
	return c:IsCanChangePosition() and not c:IsMaximumMode()
end
function Card.CanChangeIntoTypeRush(c,type,turnvalue)
	if not c:IsRace(type) then return true end
	if c:IsOriginalRace(type) then return false end
	if not c:IsHasEffect(EFFECT_CHANGE_RACE) then return true end
	if nil==turnvalue then turnvalue=1 end
	local eff={c:GetCardEffect(EFFECT_CHANGE_RACE)}
	for _,te in ipairs(eff) do
		local effType=te:GetType()
		if effType~=EFFECT_TYPE_FIELD and eff_type~=EFFECT_TYPE_EQUIP then
			local _,effectvalue=te:GetReset()
			if effectvalue>=turnvalue then return false end
		end
	end
	return true
end
function Card.CanChangeIntoAttributeRush(c,attribute,turnvalue)
	if not c:IsAttribute(attribute) then return true end
	if c:IsOriginalAttribute(attribute) then return false end
	if not c:IsHasEffect(EFFECT_CHANGE_ATTRIBUTE) then return true end
	if nil==turnvalue then turnvalue=1 end
	local eff={c:GetCardEffect(EFFECT_CHANGE_ATTRIBUTE)}
	for _,te in ipairs(eff) do
		local effType=te:GetType()
		if effType~=EFFECT_TYPE_FIELD and eff_type~=EFFECT_TYPE_EQUIP then
			local _,effectvalue=te:GetReset()
			if effectvalue>=turnvalue then return false end
		end
	end
	return true
end

--Add function to simplify some effect
--c: the card gaining effect
--reset: when the effect should disappear
--rc: the card giving effect
--condition: condition for the effect to be "active"
--properties: properties beside EFFECT_FLAG_CLIENT_HINT
function Card.AddPiercing(c,reset,rc,condition,properties)
	local e1=nil
	if rc then
		e1=Effect.CreateEffect(rc)
	else
		e1=Effect.CreateEffect(c)
	end
	e1:SetDescription(3208)
	if not properties then properties=0 end
	e1:SetProperty(EFFECT_FLAG_CLIENT_HINT+properties)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_PIERCE)
	if condition then e1:SetCondition(condition) end
	if reset then e1:SetReset(reset) end
	c:RegisterEffect(e1)
end

--Double/Triple tribute handler
FLAG_HAS_DOUBLE_TRIBUTE=160015004
FLAG_TRIPLE_TRIBUTE=160012000
FLAG_NO_TRIBUTE=160001029
FLAG_DOUBLE_TRIB=160009052 --Executie up
FLAG_DOUBLE_TRIB_DRAGON=160402002 --righteous dragon
FLAG_DOUBLE_TRIB_FIRE=160007025 --dododo second
FLAG_DOUBLE_TRIB_WINGEDBEAST=160005033 --blasting bird
FLAG_DOUBLE_TRIB_LIGHT=160414001 --ultimate flag beast surge bicorn
FLAG_DOUBLE_TRIB_MACHINE=160414101
FLAG_DOUBLE_TRIB_DARK=160317015 --Voidvelgr Globule
FLAG_DOUBLE_TRIB_GALAXY=160317115
FLAG_DOUBLE_TRIB_WIND=160011022 -- Bluegrass Stealer
FLAG_DOUBLE_TRIB_PSYCHIC=160011122
FLAG_DOUBLE_TRIB_LEVEL7=160205051 -- Double Twin Dragon
FLAG_DOUBLE_TRIB_GREYSTORM=160414002 -- Cosmo Predictor
FLAG_DOUBLE_TRIB_200_DEF=160012015 -- Green-Eyes Star Cat
FLAG_DOUBLE_TRIB_NORMAL=160319014 -- Light Effigy
FLAG_DOUBLE_TRIB_LEVEL8=160015035 -- Darkness Doom Giant
FLAG_DOUBLE_TRIB_WYRM=160015011 -- Demolition Soldier Ashiba Bikke
FLAG_DOUBLE_TRIB_FIEND=160210078 -- Royal Rebel's Guardian
FLAG_DOUBLE_TRIB_SPELLCASTER=160017008 -- Releaslayer
FLAG_DOUBLE_TRIB_0_ATK=160017041 -- Multiply Skull
FLAG_DOUBLE_TRIB_0_DEF=160017141
FLAG_DOUBLE_TRIB_EFFECT=160017241
FLAG_DOUBLE_TRIB_LEGEND=160212047 -- Legend Scout
FLAG_DOUBLE_TRIB_FAIRY=160019009 -- Dice Key Lilith
FLAG_DOUBLE_TRIB_OBLIVION=160020004 -- Chaos Coolstars
FLAG_DOUBLE_TRIB_REQUIEM=160020104
FLAG_DOUBLE_TRIB_EARTH=160021008 --Mamabot
FLAG_DOUBLE_TRIB_OTS_OBLIVION=160022005 --OuTerverSe Needle Maker
FLAG_DOUBLE_TRIB_ZOMBIE=160023012 --Necromaid Guard
FLAG_DOUBLE_TRIB_INSECT=160024025 --Delirium Teega
function Card.AddDoubleTribute(c,id,otfilter,eftg,reset,...)
	for i,flag in ipairs{...} do
		c:RegisterFlagEffect(flag,reset,0,1)
	end
	c:RegisterFlagEffect(FLAG_HAS_DOUBLE_TRIBUTE,reset,0,1)
	local e1=aux.summonproc(c,true,true,1,1,SUMMON_TYPE_TRIBUTE+100,aux.Stringid(id,0),otfilter)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	e2:SetRange(LOCATION_MZONE)
	e2:SetTargetRange(LOCATION_HAND,LOCATION_HAND)
	e2:SetTarget(eftg)
	e2:SetLabelObject(e1)
	if reset~=0 then e2:SetReset(reset) end
	c:RegisterEffect(e2)
	local e3=aux.summonproc3trib(c,aux.Stringid(id,1),otfilter)
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	e4:SetRange(LOCATION_MZONE)
	e4:SetTargetRange(LOCATION_HAND,LOCATION_HAND)
	e4:SetTarget(aux.ThreeTribGrantTarget(eftg))
	e4:SetLabelObject(e3)
	if reset~=0 then e4:SetReset(reset) end
	c:RegisterEffect(e4)
end
function aux.DoubleTributeCon(e,tp,eg,ep,ev,re,r,rp)
	return not Duel.IsPlayerAffectedByEffect(tp,FLAG_NO_TRIBUTE)
end
--function to check if the monster have the flag for double tribute (used in otfilter)
function Card.CanBeDoubleTribute(c,...)
	if c:GetFlagEffect(FLAG_DOUBLE_TRIB)~=0 then return false end
	local totalFlags=0
	for i,flag in ipairs{...} do
		totalFlags=totalFlags+flag
		if c:GetFlagEffect(flag)~=0 then return false end
	end
	if c:GetFlagEffect(totalFlags)~=0 then return false end
	return true
end
--function to check if the monster can get the corresponding double tribute flags
--explanation: you can use Executie up on a monster like Rightous dragon that used its own effect to become a double tribute for dragon, it then become usable as 2 tribute for any monsters not just dragon
--but the opposite scenario don't work, if you used executie up on a Righteous dragon making it a double tribute for any monster, you can't activate righteous dragon effect
function Card.IsDoubleTribute(c,...)
	--check for each individual flag
	for i,flag in ipairs{...} do
		if c:GetFlagEffect(flag)==0 then return false end
	end
	return true
end
function Card.AddNoTributeCheck(c,id,stringid,rangeP1,rangeP2)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(FLAG_NO_TRIBUTE)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CLIENT_HINT)
	e1:SetRange(LOCATION_MZONE)
	e1:SetDescription(aux.Stringid(id,stringid))
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e1:SetReset(RESET_PHASE+PHASE_END+RESET_OPPO_TURN,1)
	e1:SetTargetRange(rangeP1,rangeP2)
	c:RegisterEffect(e1)
end
function Duel.AddNoTributeCheck(c,tp,id,stringid,rangeP1,rangeP2)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(FLAG_NO_TRIBUTE)
	e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CLIENT_HINT)
	e1:SetDescription(aux.Stringid(id,stringid))
	e1:SetTargetRange(rangeP1,rangeP2)
	e1:SetReset(RESET_PHASE+PHASE_END+RESET_OPPO_TURN,1)
	Duel.RegisterEffect(e1,tp)
end
function aux.summonproc(c,ns,opt,min,max,val,desc,f,sumop)
	val = val or SUMMON_TYPE_TRIBUTE
	local e1=Effect.CreateEffect(c)
	if desc then e1:SetDescription(desc) end
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetType(EFFECT_TYPE_SINGLE)
	if ns and opt then
		e1:SetCode(EFFECT_SUMMON_PROC)
	else
		e1:SetCode(EFFECT_LIMIT_SUMMON_PROC)
	end
	if ns then
		e1:SetCondition(Auxiliary.NormalSummonCondition1(min,max,f))
		e1:SetTarget(Auxiliary.NormalSummonTarget(min,max,f))
		e1:SetOperation(Auxiliary.NormalSummonOperation(min,max,sumop))
	else
		e1:SetCondition(Auxiliary.NormalSummonCondition2())
	end
	e1:SetValue(val)
	return e1
end
function aux.ThreeTribGrantTarget(eftg)
	return function(e,c)
		return eftg(e,c) and c:GetFlagEffect(FLAG_TRIPLE_TRIBUTE)~=0
	end
end
function aux.summonproc3trib(c,desc,otfilter)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	if desc then e1:SetDescription(desc) end
	e1:SetCode(EFFECT_SUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCondition(aux.ThreeTributeCondition(otfilter))
	e1:SetTarget(aux.ThreeTributeTarget(otfilter))
	e1:SetOperation(aux.ThreeTributeOperation())
	e1:SetValue(SUMMON_TYPE_TRIBUTE+1)
	c:RegisterEffect(e1)
	return e1
end
function aux.ThreeTributeCondition(otfilter)
	return function (e,c)
		if c==nil then return true end
		if not c:IsLevelAbove(7) then return false end
		local tp=e:GetHandlerPlayer()
		local rg1=Duel.GetTributeGroup(c)
		local rg2=Duel.GetMatchingGroup(otfilter,tp,LOCATION_MZONE,LOCATION_MZONE,nil,tp)
		return aux.SelectUnselectGroup(rg1,e,tp,2,2,aux.ChkfMMZ(1),0)
			and aux.SelectUnselectGroup(rg2,e,tp,1,1,aux.ChkfMMZ(1),0)
	end
end
function aux.ThreeTributeTarget(otfilter)
	return function (e,tp,eg,ep,ev,re,r,rp,c)
		local rg1=Duel.GetMatchingGroup(otfilter,tp,LOCATION_MZONE,LOCATION_MZONE,nil,tp)
		local mg1=aux.SelectUnselectGroup(rg1,e,tp,1,1,aux.ChkfMMZ(1),1,tp,HINTMSG_RELEASE,nil,nil,true)
		if #mg1>0 then
			local sg=mg1:GetFirst()
			local rg2=Duel.GetTributeGroup(e:GetHandler())
			rg2:RemoveCard(sg)
			local mg2=aux.SelectUnselectGroup(rg2,e,tp,1,1,nil,1,tp,HINTMSG_RELEASE,nil,nil,true)
			mg1:Merge(mg2)
		end
		if #mg1==2 then
			mg1:KeepAlive()
			e:SetLabelObject(mg1)
			return true
		end
		return false
	end
end
function aux.ThreeTributeOperation()
	return function (e,tp,eg,ep,ev,re,r,rp,c)
		local g=e:GetLabelObject()
		if not g then return end
		c:SetMaterial(g)
		Duel.Release(g,REASON_COST)
		g:DeleteGroup()
	end
end

--Utility functions for Rush
--Returns true if a monster can get a piercing effect as per Rush rules
function Card.CanGetPiercingRush(c)
	if c:IsHasEffect(EFFECT_CANNOT_ATTACK) or not Duel.IsAbleToEnterBP() then return false end
	local e=c:IsHasEffect(EFFECT_PIERCE)
	if e==nil then return true end
    return e:GetReset()==0
end
-- Checks if the monster would be a valid target for the equip card
-- Needed because Rush cards typically don't need this check after they are equipped
function Card.CheckEquipTargetRush(equip,monster)
	local effect=equip:GetActivateEffect()
	if nil~=effect then
		local filter=effect:GetTarget()
		if nil~=filter then
			return filter(effect,effect:GetHandlerPlayer(),nil,nil,nil,nil,nil,nil,nil,monster)
		end
	end
	return false
end
function Card.GetMaterialCountRush(c)
	if c:GetSummonType()==SUMMON_TYPE_TRIBUTE+100 then return c:GetMaterialCount()+1 end
	return c:GetMaterialCount()
end

FLAG_HAS_CONTINUOUS_EFFECT=160015036
FLAG_NEGATE_CONTINUOUS_EFFECT=160015136
function Card.HasContinuousRushEffect(card)
    if card:HasFlagEffect(FLAG_HAS_CONTINUOUS_EFFECT) then return true end
    --If it doesn't have the flag mark then check if it's in Maximum Mode and any of the other pieces has the flag
    if card:IsMaximumMode() then
        local maximum_pieces=Duel.GetMatchingGroup(Card.IsMaximumMode,card:GetControler(),LOCATION_MZONE,0,nil)
        return maximum_pieces:IsExists(Card.HasFlagEffect,1,nil,FLAG_HAS_CONTINUOUS_EFFECT)
    end
    return false
end
function Card.NegateContinuousRushEffects(card,resets)
    if card:IsMaximumMode() then
        local maximum_pieces=Duel.GetMatchingGroup(Card.IsMaximumMode,card:GetControler(),LOCATION_MZONE,0,nil)
        for tc in maximum_pieces:Iter() do
            tc:RegisterFlagEffect(FLAG_NEGATE_CONTINUOUS_EFFECT,resets,0,1)
        end
    else
        card:RegisterFlagEffect(FLAG_NEGATE_CONTINUOUS_EFFECT,resets,0,1)
    end
end
function Duel.ChangeToFaceupAttackOrFacedownDefense(card,tp)
	if not card:IsCanChangePosition() then return end
	if card:IsAttackPos() then
		return Duel.ChangePosition(card,POS_FACEDOWN_DEFENSE)
	elseif card:IsFacedown() then
		return Duel.ChangePosition(card,POS_FACEUP_ATTACK)
	else
		local op=Duel.SelectOption(tp,aux.Stringid(160018023,2),aux.Stringid(160018023,3))
		if op==0 then
			return Duel.ChangePosition(card,0,0,POS_FACEUP_ATTACK,POS_FACEUP_ATTACK)
		else
			return Duel.ChangePosition(card,POS_FACEDOWN_DEFENSE)
		end
	end
end

TRIBUTE_SUB_FLAG=160020055
--Tribute Substitute ("if you would Tribute Summon a X monster in Attack Position, you can Tribute the chosen opponent's monster instead of 1 monster on your field.")
function Card.AddTributeSubstitute(tc,filter,resets,rc)
	local e1=nil
	local e2=nil
	local e3=nil
	local stringid=TRIBUTE_SUB_FLAG
	if rc then stringid=rc:GetCode() end
	local tp=tc:GetControler()
	if rc then tp=rc:GetControler() end
	--Target flag
	if rc then
		e1=Effect.CreateEffect(rc)
	else
		e1=Effect.CreateEffect(tc)
	end
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetCode(TRIBUTE_SUB_FLAG)
	e1:SetValue(2)
	e1:SetReset(RESET_EVENT|RESETS_STANDARD|resets)
	tc:RegisterEffect(e1)
	--Summon proc for Level 5-6 monsters
	if rc then
		e2=Effect.CreateEffect(rc)
	else
		e2=Effect.CreateEffect(tc)
	end
	e2:SetDescription(aux.Stringid(stringid,1))
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetCode(EFFECT_SUMMON_PROC)
	e2:SetTargetRange(LOCATION_HAND,0)
	e2:SetCondition(TributeSub.otcon1)
	e2:SetTarget(aux.FieldSummonProcTg(TributeSub.ottg1(filter),TributeSub.sumtg1))
	e2:SetOperation(TributeSub.otop)
	e2:SetValue(SUMMON_TYPE_TRIBUTE)
	e2:SetReset(resets)
	Duel.RegisterEffect(e2,tp)
	--Summon proc for Level 7+ monsters
	if rc then
		e3=Effect.CreateEffect(rc)
	else
		e3=Effect.CreateEffect(tc)
	end
	e3:SetDescription(aux.Stringid(stringid,1))
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetCode(EFFECT_SUMMON_PROC)
	e3:SetTargetRange(LOCATION_HAND,0)
	e3:SetCondition(TributeSub.otcon2)
	e3:SetTarget(aux.FieldSummonProcTg(TributeSub.ottg2(filter),TributeSub.sumtg2))
	e3:SetOperation(TributeSub.otop)
	e3:SetValue(SUMMON_TYPE_TRIBUTE)
	e3:SetReset(resets)
	Duel.RegisterEffect(e3,tp)
end
function TributeSub.tgfilter1(c,e)
	return c:IsReleasable(REASON_SUMMON) and c:IsNotMaximumModeSide()
end
function TributeSub.tgfilter2(c,e)
	return c:IsReleasable(REASON_SUMMON) and c:IsNotMaximumModeSide() and c:IsHasEffect(TRIBUTE_SUB_FLAG) and not c:IsHasEffect(EFFECT_UNRELEASABLE_SUM)
end
function TributeSub.tgfilter(c,e,tp)
	if c:IsControler(tp) then return TributeSub.tgfilter1(c,e) end
	return TributeSub.tgfilter2(c,e)
end
function TributeSub.otcon1(e,c)
	if c==nil then return true end
	local tp=c:GetControler()
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>0 and Duel.IsExistingMatchingCard(TributeSub.tgfilter2,tp,0,LOCATION_MZONE,1,nil,e)
end
function TributeSub.ottg1(filter)
	return function(e,c)
		return filter(c) and c:IsLevel(5,6)
	end
end
function TributeSub.sumtg1(e,tp,eg,ep,ev,re,r,rp,c)
	local oppg=Duel.GetMatchingGroup(TributeSub.tgfilter2,tp,0,LOCATION_MZONE,nil,e)
	local g1=oppg:Select(tp,1,1,true,nil)
	if not g1 then return false end
	g1:KeepAlive()
	e:SetLabelObject(g1)
	return true
end
function TributeSub.otop(e,tp,eg,ep,ev,re,r,rp,c)
	local sg=e:GetLabelObject()
	if not sg then return end
	c:SetMaterial(sg)
	Duel.Release(sg,REASON_SUMMON)
	sg:DeleteGroup()
end
function TributeSub.otcon2(e,c)
	if c==nil then return true end
	local tp=c:GetControler()
	return Duel.GetLocationCount(tp,LOCATION_MZONE)>-1
		and Duel.IsExistingMatchingCard(TributeSub.tgfilter,tp,LOCATION_MZONE,LOCATION_MZONE,2,nil,e,tp)
end
function TributeSub.ottg2(filter)
	return function(e,c)
		return filter(c) and c:IsLevelAbove(7)
	end
end
function TributeSub.sumtg2(e,tp,eg,ep,ev,re,r,rp,c)
	local sg=Duel.GetMatchingGroup(TributeSub.tgfilter,tp,LOCATION_MZONE,LOCATION_MZONE,nil,e,tp)
	local g1=aux.SelectUnselectGroup(sg,1,tp,2,2,aux.ChkfMMZ(1),1,tp,HINTMSG_RELEASE,nil,nil,true)
	if #g1<2 then return false end
	g1:KeepAlive()
	e:SetLabelObject(g1)
	return true
end
end

EDO_LIBS["proc_skill.lua"]=function() local _ENV=EDO_ENV
HINT_SKILL = 200
HINT_SKILL_COVER = 201
HINT_SKILL_FLIP  = 202
HINT_SKILL_REMOVE = 203

SKILL_COVER =   300000000
VRAINS_SKILL_COVER  =   300000001

EFFECT_NEGATE_SKILL =   152000015
--c: the card you want the cover (card)
--coverNum: the number of the cover, for ex, for the second cover, you pass 2 as a parameter (int)
function Auxiliary.GetCover(c,coverNum)
 return SKILL_COVER+(coverNum*1000000)+(c:GetOriginalRace())
end

--function that return if the player (tp) can activate the skill
--condition is no chain, it is your turn and it is the Main Phase
function Auxiliary.CanActivateSkill(tp)
	return Duel.GetCurrentChain()==0 and Duel.IsTurnPlayer(tp) and Duel.IsMainPhase()
end
--If the card have an "You draw 1 less card at the beginning of the Duel" condition
Auxiliary.Drawless={}
function Auxiliary.AddDrawless(c,drawless)
	local typ=type(drawless)
	if typ=="number" or (typ=="boolean" and drawless) then
		Auxiliary.Drawless[c]=typ=="number" and drawless or 1
	end
end
function Auxiliary.drawlessop(e)
	e:Reset()
	local t={}
	t[0]=0
	t[1]=0
	for c,val in pairs(aux.Drawless) do
		t[c:GetControler()]=t[c:GetControler()]+val
	end
	for p=0,1 do
		if t[p]~=0 then
			Debug.SetPlayerInfo(p,Duel.GetLP(p),Duel.GetStartingHand(p)-t[p],Duel.GetDrawCount(p))
		end
	end
end
local drawlesseff=Effect.GlobalEffect()
drawlesseff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
drawlesseff:SetCode(EVENT_STARTUP)
drawlesseff:SetOperation(aux.drawlessop)
Duel.RegisterEffect(drawlesseff,0)

-- proc for Field skills
-- c: the skill (card)
-- coverNum: the cover corresponding to the back (int)
-- drawless: if the player draw 1 less card at the start of the duel (bool) or the amount of cards to draw less (int)
function Auxiliary.AddFieldSkillProcedure(c,coverNum,drawless)
	c:Cover(Auxiliary.GetCover(c,coverNum))
	--place in field zone
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_STARTUP)
	e1:SetCountLimit(1)
	e1:SetRange(0x5f)
	e1:SetLabel(0)
	e1:SetOperation(Auxiliary.fieldop)
	c:RegisterEffect(e1)
	--cannot to deck
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e2:SetRange(0xff)
	e2:SetCode(EFFECT_CANNOT_TO_DECK)
	e2:SetValue(1)
	c:RegisterEffect(e2)
	Auxiliary.AddDrawless(c,drawless)
end
function Auxiliary.fieldop(e,tp,eg,ep,ev,re,r,rp)
	Duel.DisableShuffleCheck(true)
	local p=e:GetHandler():GetControler()
	Duel.MoveToField(e:GetHandler(),tp,tp,LOCATION_FZONE,POS_FACEDOWN,true)
	Duel.ChangePosition(e:GetHandler(),POS_FACEUP)
	if e:GetHandler():IsPreviousLocation(LOCATION_HAND) then
		Duel.Draw(p,1,REASON_RULE)
	end
	e:Reset()
end

-- proc for continuous Spell/Trap Skill
-- c: the card (card)
-- coverNum: the Number of the cover (int)
-- drawless: if the player draw 1 less card at the start of the duel (bool) or the amount of cards to draw less (int)
-- flip: if the continuous card get flipped at the start of the duel (bool)
function Auxiliary.AddContinuousSkillProcedure(c,coverNum,drawless,flip)
	c:Cover(Auxiliary.GetCover(c,coverNum))
	--place in correct zone, then if required, flip the skill
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_STARTUP)
	e1:SetCountLimit(1)
	e1:SetRange(0x5f)
	e1:SetLabel(0)
	e1:SetOperation(Auxiliary.continuousOp(flip))
	c:RegisterEffect(e1)
	--cannot to deck
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetProperty(EFFECT_FLAG_SINGLE_RANGE)
	e2:SetRange(0xff)
	e2:SetCode(EFFECT_CANNOT_TO_DECK)
	e2:SetValue(1)
	c:RegisterEffect(e2)
	Auxiliary.AddDrawless(c,drawless)
end
function Auxiliary.continuousOp(flip)
	return function(e,tp,eg,ep,ev,re,r,rp)
		Duel.DisableShuffleCheck(true)
		local p=e:GetHandlerPlayer()
		Duel.MoveToField(e:GetHandler(),tp,tp,LOCATION_SZONE,POS_FACEDOWN,true,(1 << 2))
		if flip then
			Duel.ChangePosition(e:GetHandler(),POS_FACEUP)
		end
		if e:GetHandler():IsPreviousLocation(LOCATION_HAND) then
			Duel.Draw(p,1,REASON_RULE)
		end
		e:Reset()
	end
end

-- Proc for basic skill
-- c: the card (card)
-- coverNum: the Number of the cover (int)
-- drawless: if the player draw 1 less card at the start of the duel (bool) or the amount of cards to draw less (int)
-- flip con: condition to activate the skill (function)
-- flipOp: operation related to the skill activation (function)
function Auxiliary.AddSkillProcedure(c,coverNum,drawless,skillcon,skillop,countlimit)
	--activate
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_STARTUP)
	e1:SetRange(0x5f)
	e1:SetOperation(Auxiliary.SetSkillOp(coverNum,skillcon,skillop,countlimit,EVENT_FREE_CHAIN))
	c:RegisterEffect(e1)
	Auxiliary.AddDrawless(c,drawless)
end

-- Duel.Hint(HINT_SKILL_COVER,1,coverID|(BackEntryID<<32))
-- Duel.Hint(HINT_SKILL,1,FrontID)
function Auxiliary.SetSkillOp(coverNum,skillcon,skillop,countlimit,efftype)
	return function(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		if skillop~=nil then
			local e1=Effect.CreateEffect(c)
			e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
			e1:SetCode(efftype)
			if type(countlimit)=="number" then
				e1:SetCountLimit(countlimit)
			end
			e1:SetCondition(skillcon)
			e1:SetOperation(skillop)
			Duel.RegisterEffect(e1,e:GetHandlerPlayer())
		end
		local coverid = Auxiliary.GetCover(c,coverNum)
		Duel.DisableShuffleCheck(true)
		Duel.SendtoDeck(c,tp,-2,REASON_RULE)
		--generate the skill in the "skill zone"
		Duel.Hint(HINT_SKILL_COVER,c:GetControler(),coverid|(coverid<<32))
		Duel.Hint(HINT_SKILL,c:GetControler(),c:GetCode())
		--send to limbo then draw 1 if the skill was in the hand
		if c:IsPreviousLocation(LOCATION_HAND) then
			Duel.Draw(c:GetControler(),1,REASON_RULE)
		end
		e:Reset()
	end
end

-- Function for the skills that "trigger" at the start of the turn/Before the Draw
-- c: the card (card)
-- coverNum: the Number of the cover (int)
-- drawless: if the player draw 1 less card at the start of the duel (bool) or the amount of cards to draw less (int)
-- flip con: condition to activate the skill (function)
-- flipOp: operation related to the skill activation (function)
function Auxiliary.AddPreDrawSkillProcedure(c,coverNum,drawless,skillcon,skillop,countlimit)
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_STARTUP)
	e1:SetRange(0x5f)
	e1:SetOperation(Auxiliary.SetSkillOp(coverNum,skillcon,skillop,countlimit,EVENT_PREDRAW))
	c:RegisterEffect(e1)
	Auxiliary.AddDrawless(c,drawless)
end

--Proc for Vrains Skills
--flip con: condition to activate the skill (function)
--flipOp: operation related to the skill activation (function)
--efftype: Event to trigger the Skill, default to EVENT_FREE_CHAIN. Additionally accept EFFECT_NEGATE_SKILL for Anti Skill (int)
function Auxiliary.AddVrainsSkillProcedure(c,skillcon,skillop,efftype)
	efftype=efftype or EVENT_FREE_CHAIN
	--activate
	local e1=Effect.CreateEffect(c)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_STARTUP)
	e1:SetRange(0x5f)
	e1:SetOperation(Auxiliary.SetVrainsSkillOp(skillcon,skillop,efftype))
	c:RegisterEffect(e1)
end
function Auxiliary.SetVrainsSkillOp(skillcon,skillop,efftype)
	return function(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		if skillop~=nil then
			local e1=Effect.CreateEffect(c)
			if efftype~=EFFECT_NEGATE_SKILL then
				e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
			else
				e1:SetType(EFFECT_TYPE_FIELD)
				e1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
				e1:SetTargetRange(1,0)
			end
			e1:SetCode(efftype)
			e1:SetCondition(skillcon)
			e1:SetOperation(skillop)
			Duel.RegisterEffect(e1,e:GetHandlerPlayer())
			if efftype==EVENT_FREE_CHAIN then
				local e1=Effect.CreateEffect(c)
				e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
				e1:SetCode(EVENT_CHAIN_END)
				e1:SetCondition(skillcon)
				e1:SetOperation(function(e,tp,eg,ep,ev,re,r,rp) if Duel.SelectYesNo(tp,aux.Stringid(c:GetOriginalCode(),0)) then skillop(e,tp,eg,ep,ev,re,r,rp) end end)
				Duel.RegisterEffect(e1,e:GetHandlerPlayer())
			end
		end
		Duel.DisableShuffleCheck(true)
		Duel.SendtoDeck(c,tp,-2,REASON_RULE)
		Duel.Hint(HINT_SKILL_COVER,c:GetControler(),VRAINS_SKILL_COVER)
		Duel.Hint(HINT_SKILL,c:GetControler(),c:GetCode())
		if c:IsPreviousLocation(LOCATION_HAND) then
			Duel.Draw(c:GetControler(),1,REASON_RULE)
		end
		e:Reset()
	end
end

--Function to check whether the Skill would be negated by Anti Skill
function Auxiliary.CheckSkillNegation(e,tp)
	if Duel.IsPlayerAffectedByEffect(1-tp,EFFECT_NEGATE_SKILL) then
		local eff=Duel.GetPlayerEffect(1-tp,EFFECT_NEGATE_SKILL)
		if eff:GetCondition()(eff,1-tp,e) then
			local chk=eff:GetOperation()(eff,1-tp,e)
			if chk then Duel.Hint(HINT_MESSAGE,tp,aux.Stringid(EFFECT_NEGATE_SKILL,1)) end
			return chk
		else return false end
	else return false end
end

end

EDO_LIBS["proc_spirit.lua"]=function() local _ENV=EDO_ENV
Spirit={}

FLAG_SPIRIT_RETURN=2

function Spirit.AddProcedure(c,...)
	--Return this card to the hand during the End Phase
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1105)
	e1:SetCategory(CATEGORY_TOHAND)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_F)
	e1:SetCode(EVENT_PHASE+PHASE_END)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCondition(Spirit.MandatoryReturnCondition)
	e1:SetTarget(Spirit.MandatoryReturnTarget)
	e1:SetOperation(Spirit.ReturnOperation)
	c:RegisterEffect(e1)
	--Optional return in case of "SPIRIT_MAYNOT_RETURN" effects
	local e2=e1:Clone()
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e2:SetCondition(Spirit.OptionalReturnCondition)
	e2:SetTarget(Spirit.OptionalReturnTarget)
	c:RegisterEffect(e2)
	--Effects that register the flags
	local feffs={}
	for _,event in ipairs{...} do
		local fe1=Effect.CreateEffect(c)
		fe1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
		fe1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
		fe1:SetCode(event)
		fe1:SetOperation(function(e) e:GetHandler():RegisterFlagEffect(FLAG_SPIRIT_RETURN,RESETS_STANDARD_PHASE_END,0,1) end)
		c:RegisterEffect(fe1)
		table.insert(feffs,fe1)
	end
	return e1,e2,table.unpack(feffs)
end

function Spirit.CommonCondition(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:HasFlagEffect(FLAG_SPIRIT_RETURN) and not c:IsHasEffect(EFFECT_SPIRIT_DONOT_RETURN)
end

function Spirit.MandatoryReturnCondition(e,tp,eg,ep,ev,re,r,rp)
	return Spirit.CommonCondition(e) and not e:GetHandler():IsHasEffect(EFFECT_SPIRIT_MAYNOT_RETURN)
end

function Spirit.MandatoryReturnTarget(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	local c=e:GetHandler()
	c:ResetFlagEffect(FLAG_SPIRIT_RETURN)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,c,1,0,0)
end

function Spirit.OptionalReturnCondition(e,tp,eg,ep,ev,re,r,rp)
	return Spirit.CommonCondition(e) and e:GetHandler():IsHasEffect(EFFECT_SPIRIT_MAYNOT_RETURN)
end

function Spirit.OptionalReturnTarget(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToHand() end
	c:ResetFlagEffect(FLAG_SPIRIT_RETURN)
	Duel.SetOperationInfo(0,CATEGORY_TOHAND,c,1,0,0)
end

function Spirit.ReturnOperation(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if c:IsRelateToEffect(e) then
		Duel.SendtoHand(c,nil,REASON_EFFECT)
	end
end
end

EDO_LIBS["proc_synchro.lua"]=function() local _ENV=EDO_ENV
if not aux.SynchroProcedure then
	aux.SynchroProcedure = {}
	Synchro = aux.SynchroProcedure
end
if not Synchro then
	Synchro = aux.SynchroProcedure
end
function Synchro.NonTuner(f,a,b,c)
	return	function(target,scard,sumtype,tp)
				return target:IsNotTuner(scard,tp) and (not f or f(target,a,b,c))
			end
end
function Synchro.NonTunerEx(f,val)
	return	function(target,scard,sumtype,tp)
				return target:IsNotTuner(scard,tp) and f(target,val,scard,sumtype,tp)
			end
end
function Synchro.NonTunerEx2(f,...)
	local params={...}
	return	function(target,scard,sumtype,tp)
				return target:IsNotTuner(scard,tp) and f(target,scard,sumtype,tp,table.unpack(params))
			end
end
function Synchro.NonTunerCode(...)
	local params={...}
	return	function(target,scard,sumtype,tp)
				return target:IsNotTuner(scard,tp) and target:IsSummonCode(scard,sumtype,tp,table.unpack(params))
			end
end
Synchro.CheckAdditional=nil
--Synchro monster, m-n tuners + m-n monsters
function Synchro.AddProcedure(c,...)
	--parameters (f1,min1,max1,f2,min2,max2,sub1,sub2,req1,req2,reqm)
	if c.synchro_type==nil then
		local code=c:GetOriginalCode()
		local mt=c:GetMetatable()
		mt.synchro_type=1
		mt.synchro_parameters={...}
		if type(mt.synchro_parameters[2])=='function' then
			error("Old Synchro Procedure detected in c"..code..".lua",2)
		end
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetDescription(1172)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Synchro.Condition(...))
	e1:SetTarget(Synchro.Target(...))
	e1:SetOperation(Synchro.Operation)
	e1:SetValue(SUMMON_TYPE_SYNCHRO)
	c:RegisterEffect(e1)
	return e1
end
function Synchro.CheckFilterChk(c,f1,f2,sub1,sub2,sc,tp)
	local te=c:GetCardEffect(EFFECT_SYNCHRO_CHECK)
	if not te then return false end
	local f=te:GetValue()
	local reset=false
	if f(te,c) then
		reset=true
	end
	local res=(c:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) and (not f1 or f1(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp))) or not f2 or f2(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) or (sub1 and sub1(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) or (sub2 and sub2(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp))
	if reset then
		Duel.AssumeReset()
	end
	return res
end
function Synchro.TunerFilter(c,f1,sub1,sc,tp)
	return (c:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) and (not f1 or f1(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp))) or (sub1 and sub1(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp))
end
function Synchro.NonTunerFilter(c,f2,sub2,sc,tp)
	return not f2 or f2(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) or (sub2 and sub2(c,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp))
end
function Synchro.Condition(f1,min1,max1,f2,min2,max2,sub1,sub2,req1,req2,reqm)
	return	function(e,c,smat,mg,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local dg
				local lv=c:GetLevel()
				local g
				local mgchk
				if sub1 then
					sub1=aux.OR(sub1,function(_c) return _c:IsHasEffect(EFFECT_CAN_BE_TUNER) and (not f1 or f1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) end)
				else
					sub1=function(_c) return _c:IsHasEffect(EFFECT_CAN_BE_TUNER) and (not f1 or f1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) end
				end
				if mg then
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
					mgchk=true
				else
					local function synchmatfilter(mc)
						local handmatfilter=mc:IsHasEffect(EFFECT_SYNCHRO_MAT_FROM_HAND)
						local handmatvalue=nil
						if handmatfilter then handmatvalue=handmatfilter:GetValue() end
						return (mc:IsLocation(LOCATION_MZONE) and mc:IsFaceup()
							and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))))
							or (handmatfilter and handmatfilter:CheckCountLimit(tp) and handmatvalue(handmatfilter,mc,c))
					end
					dg=Duel.GetMatchingGroup(synchmatfilter,tp,LOCATION_MZONE|LOCATION_HAND,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
					mgchk=false
				end
				g:Remove(function(c,sc)return c:GetSynchroLevel(sc) < 1 end,nil,c)
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if not g:Includes(pg) or pg:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
				if smat then
					if smat:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
					pg:Merge(smat)
					g:Merge(smat)
				end
				if g:IsExists(Synchro.CheckFilterChk,1,nil,f1,f2,sub1,sub2,c,tp) then
					--if there is a monster with EFFECT_SYNCHRO_CHECK (Genomix Fighter/Mono Synchron)
					local g2=g:Clone()
					if not mgchk then
						local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
						for thc in g:Iter() do
							local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
							if te then
								local val=te:GetValue()
								local ag=hg:Filter(function(mc) return val(te,mc,c) end,nil) --tuner
								g2:Merge(ag)
							end
						end
					end
					local res=g2:IsExists(Synchro.CheckP31,1,nil,g2,Group.CreateGroup(),Group.CreateGroup(),Group.CreateGroup(),f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
					local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
					aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
					Duel.AssumeReset()
					return res
				else
					--no race change
					local tg
					local ntg
					if mgchk then
						tg=g:Filter(Synchro.TunerFilter,nil,f1,sub1,c,tp)
						ntg=g:Filter(Synchro.NonTunerFilter,nil,f2,sub2,c,tp)
					else
						tg=g:Filter(Synchro.TunerFilter,nil,f1,sub1,c,tp)
						ntg=g:Filter(Synchro.NonTunerFilter,nil,f2,sub2,c,tp)
						local thg=tg:Filter(Card.IsHasEffect,nil,EFFECT_HAND_SYNCHRO)
						thg:Merge(ntg:Filter(Card.IsHasEffect,nil,EFFECT_HAND_SYNCHRO))
						local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
						for thc in aux.Next(thg) do
							local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
							local val=te:GetValue()
							local thag=hg:Filter(function(mc) return Synchro.TunerFilter(mc,f1,sub1,c,tp) and val(te,mc,c) end,nil) --tuner
							local nthag=hg:Filter(function(mc) return Synchro.NonTunerFilter(mc,f2,sub2,c,tp) and val(te,mc,c) end,nil) --non-tuner
							tg:Merge(thag)
							ntg:Merge(nthag)
						end
					end
					local lv=c:GetLevel()
					local res=tg:IsExists(Synchro.CheckP41,1,nil,tg,ntg,Group.CreateGroup(),Group.CreateGroup(),Group.CreateGroup(),min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
					local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
					aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
					return res
				end
				return false
			end
end
function Synchro.CheckP31(c,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	local res
	local rg=Group.CreateGroup()
	for _,te in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
		local val=te:GetValue()
		local tg=g:Filter(function(mc) return val(te,mc) end,nil)
		rg=tg:Filter(function(mc) return not Synchro.TunerFilter(mc,f1,sub1,sc,tp) and not Synchro.NonTunerFilter(mc,f2,sub2,sc,tp) end,nil)
	end
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg1=g:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		rg:Merge(sg1)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	if not mgchk then
		do
			local hanchk=true
			for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				local tgchk=te:GetTarget()
				local trg,ntrg2
				hanchk,trg,ntrg2=tgchk(te,c,sg,g,g,tsg,ntsg)
				if hanchk then
					rg:Merge(trg)
					break
				end
			end
			if not hanchk then return false end
		end
		for tc in sg:Iter() do
			local hanchk=true
			for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				hanchk=te:GetTarget()(te,nil,sg,g,g,tsg,ntsg)
				if hanchk then break end
			end
			if not hanchk then return false end
		end
	end
	g:Sub(rg)
	tsg:AddCard(c)
	sg:AddCard(c)
	local tsg_count=#tsg
	if max and (tsg_count>max or (max-tsg_count)<min2) then
		res = false
	elseif max and (max-tsg_count)==min2 then
		res=tsg:IsExists(Synchro.TunerFilter,tsg_count,nil,f1,sub1,sc,tp) and (not req1 or req1(tsg,sc,tp))
			and g:IsExists(Synchro.CheckP32,1,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif tsg_count<min1 then
		res=g:IsExists(Synchro.CheckP31,1,sg,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif tsg_count<max1 then
		res=g:IsExists(Synchro.CheckP31,1,sg,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
			or (tsg:IsExists(Synchro.TunerFilter,tsg_count,nil,f1,sub1,sc,tp) and (not req1 or req1(tsg,sc,tp))
				and g:IsExists(Synchro.CheckP32,1,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max))
	else
		res=tsg:IsExists(Synchro.TunerFilter,tsg_count,nil,f1,sub1,sc,tp) and (not req1 or req1(tsg,sc,tp))
			and g:IsExists(Synchro.CheckP32,1,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	end
	g:Merge(rg)
	tsg:RemoveCard(c)
	sg:RemoveCard(c)
	if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
		Duel.AssumeReset()
	end
	return res
end
function Synchro.CheckP32(c,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	local res
	local rg=Group.CreateGroup()
	for _,te in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
		local val=te:GetValue()
		local tg=g:Filter(function(mc) return val(te,mc) end,nil)
		rg=tg:Filter(function(mc) return not Synchro.NonTunerFilter(mc,f2,sub2,sc,tp) end,nil)
	end
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg2=g:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		rg:Merge(sg2)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	if not mgchk then
		do
			local hanchk=true
			for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				local tgchk=te:GetTarget()
				local trg2,ntrg2
				hanchk,trg2,ntrg2=tgchk(te,c,sg,Group.CreateGroup(),g,tsg,ntsg)
				if hanchk then
					rg:Merge(ntrg2)
					break
				end
			end
			if not hanchk then return false end
		end
		for tc in sg:Iter() do
			local hanchk=true
			for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				hanchk=te:GetTarget()(te,nil,sg,Group.CreateGroup(),g,tsg,ntsg)
				if hanchk then break end
			end
			if not hanchk then return false end
		end
	end
	g:Sub(rg)
	ntsg:AddCard(c)
	sg:AddCard(c)
	local tsg_count=#tsg
	local ntsg_count=#ntsg
	if max and (tsg_count+ntsg_count)>max then
		res = false
	elseif ntsg_count<min2 then
		res=g:IsExists(Synchro.CheckP32,1,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif ntsg_count<max2 then
		res=g:IsExists(Synchro.CheckP32,1,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
			or ((not min or (tsg_count+ntsg_count)>=min) and (not req2 or req2(ntsg,sc,tp)) and (not reqm or reqm(sg,sc,tp))
				and ntsg:IsExists(Synchro.NonTunerFilter,ntsg_count,nil,f2,sub2,sc,tp)
				and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,sc,tp))
	else
		res=(not min or (tsg_count+ntsg_count)>=min) and (not req2 or req2(ntsg,sc,tp)) and (not reqm or reqm(sg,sc,tp))
			and ntsg:IsExists(Synchro.NonTunerFilter,ntsg_count,nil,f2,sub2,sc,tp)
			and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,sc,tp)
	end
	g:Merge(rg)
	ntsg:RemoveCard(c)
	sg:RemoveCard(c)
	if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
		Duel.AssumeReset()
	end
	return res
end
function Synchro.CheckP41(c,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	local res
	local trg=Group.CreateGroup()
	local ntrg=Group.CreateGroup()
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg1=tg:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		local sg2=ntg:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		trg:Merge(sg1)
		ntrg:Merge(sg2)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	if not mgchk then
		do
			local hanchk=true
			for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				local tgchk=te:GetTarget()
				local trg2,ntrg2
				hanchk,trg2,ntrg2=tgchk(te,c,sg,tg,ntg,tsg,ntsg)
				if hanchk then
					trg:Merge(trg2)
					ntrg:Merge(ntrg2)
					break
				end
			end
			if not hanchk then return false end
		end
		for tc in sg:Iter() do
			local hanchk=true
			for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				hanchk=te:GetTarget()(te,nil,sg,tg,ntg,tsg,ntsg)
				if hanchk then break end
			end
			if not hanchk then return false end
		end
	end
	tg:Sub(trg)
	ntg:Sub(ntrg)
	tsg:AddCard(c)
	sg:AddCard(c)
	local tsg_count=#tsg
	if max and (tsg_count>max or (max-tsg_count)<min2) then
		res = false
	elseif max and (max-tsg_count)==min2 then
		res=(not req1 or req1(tsg,sc,tp))
			and ntg:IsExists(Synchro.CheckP42,1,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif tsg_count<min1 then
		res=tg:IsExists(Synchro.CheckP41,1,sg,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif tsg_count<max1 then
		res=tg:IsExists(Synchro.CheckP41,1,sg,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
			or ((not req1 or req1(tsg,sc,tp)) and ntg:IsExists(Synchro.CheckP42,1,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max))
	else
		res=(not req1 or req1(tsg,sc,tp))
			and ntg:IsExists(Synchro.CheckP42,1,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	end
	tg:Merge(trg)
	ntg:Merge(ntrg)
	tsg:RemoveCard(c)
	sg:RemoveCard(c)
	return res
end
function Synchro.CheckP42(c,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	local res
	local ntrg=Group.CreateGroup()
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg2=ntg:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		ntrg:Merge(sg2)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	if not mgchk then
		do
			local hanchk=true
			for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				local tgchk=te:GetTarget()
				local trg2,ntrg2
				hanchk,trg2,ntrg2=tgchk(te,c,sg,Group.CreateGroup(),ntg,tsg,ntsg)
				if hanchk then
					ntrg:Merge(ntrg2)
					break
				end
			end
			if not hanchk then return false end
		end
		for tc in sg:Iter() do
			local hanchk=true
			for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
				hanchk=te:GetTarget()(te,nil,sg,Group.CreateGroup(),ntg,tsg,ntsg)
				if hanchk then break end
			end
			if not hanchk then return false end
		end
	end
	ntg:Sub(ntrg)
	ntsg:AddCard(c)
	sg:AddCard(c)
	local tsg_count=#tsg
	local ntsg_count=#ntsg
	if max and (tsg_count+ntsg_count)>max then
		res = false
	elseif ntsg_count<min2 then
		res=ntg:IsExists(Synchro.CheckP42,1,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
	elseif ntsg_count<max2 then
		res=ntg:IsExists(Synchro.CheckP42,1,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,sc,tp,pg,mgchk,min,max)
			or ((not min or (tsg_count+ntsg_count)>=min) and (not req2 or req2(ntsg,sc,tp)) and (not reqm or reqm(sg,sc,tp))
				and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,sc,tp))
	else
		res=(not min or (tsg_count+ntsg_count)>=min) and (not req2 or req2(ntsg,sc,tp)) and (not reqm or reqm(sg,sc,tp))
			and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,sc,tp)
	end
	ntg:Merge(ntrg)
	ntsg:RemoveCard(c)
	sg:RemoveCard(c)
	return res
end
function Synchro.CheckLabel(c,label)
	local eff=c:GetCardEffect(EFFECT_HAND_SYNCHRO)
	return eff and eff:GetLabel()==label
end
function Synchro.CheckHand(c,sg)
	local teg={c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}
	if #teg==0 then return false end
	for _,te in ipairs(teg) do
		if sg:IsExists(Synchro.CheckLabel,1,c,te:GetLabel()) then return false end
	end
	return true
end
function Synchro.CheckP43(tsg,ntsg,sg,lv,sc,tp)
	if sg:IsExists(Synchro.CheckHand,1,nil,sg) then return false end
	local lvchk=false
	for tc in sg:Iter() do
		for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MATERIAL_CUSTOM)}) do
			local op=te:GetOperation()
			local ok,tlvchk=op(te,tsg,ntsg,sg,lv,sc,tp)
			if not ok then return false end
			lvchk=lvchk or tlvchk
		end
	end
	return (not Synchro.CheckAdditional or Synchro.CheckAdditional(tp,sg,sc))
	and (lvchk or sg:CheckWithSumEqual(Card.GetSynchroLevel,lv,#sg,#sg,sc))
	and ((sc:IsLocation(LOCATION_EXTRA) and Duel.GetLocationCountFromEx(tp,tp,sg,sc)>0)
		or (not sc:IsLocation(LOCATION_EXTRA) and Duel.GetMZoneCount(tp,sg,tp)>0))
end
function Synchro.Target(f1,min1,max1,f2,min2,max2,sub1,sub2,req1,req2,reqm)
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,mg,min,max)
				local sg=Group.CreateGroup()
				local lv=c:GetLevel()
				local mgchk
				local g
				local dg
				if sub1 then
					sub1=aux.OR(sub1,function(_c) return _c:IsHasEffect(EFFECT_CAN_BE_TUNER) and (not f1 or f1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) end)
				else
					sub1=function(_c) return _c:IsHasEffect(EFFECT_CAN_BE_TUNER) and (not f1 or f1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) end
				end
				if mg then
					mgchk=true
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
				else
					mgchk=false
					local function synchmatfilter(mc)
						local handmatfilter=mc:IsHasEffect(EFFECT_SYNCHRO_MAT_FROM_HAND)
						local handmatvalue=nil
						if handmatfilter then handmatvalue=handmatfilter:GetValue() end
						return (mc:IsLocation(LOCATION_MZONE) and mc:IsFaceup()
							and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))))
							or (handmatfilter and handmatfilter:CheckCountLimit(tp) and handmatvalue(handmatfilter,mc,c))
					end
					dg=Duel.GetMatchingGroup(synchmatfilter,tp,LOCATION_MZONE|LOCATION_HAND,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
				end
				g:Remove(function(c,sc)return c:GetSynchroLevel(sc) < 1 end,nil,c)
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if smat then
					pg:Merge(smat)
					g:Merge(smat)
				end
				local tg
				local ntg
				if mgchk then
					tg=g:Filter(Synchro.TunerFilter,nil,f1,sub1,c,tp)
					ntg=g:Filter(Synchro.NonTunerFilter,nil,f2,sub2,c,tp)
				else
					tg=g:Filter(Synchro.TunerFilter,nil,f1,sub1,c,tp)
					ntg=g:Filter(Synchro.NonTunerFilter,nil,f2,sub2,c,tp)
					local thg=tg:Filter(Card.IsHasEffect,nil,EFFECT_HAND_SYNCHRO)
					thg:Merge(ntg:Filter(Card.IsHasEffect,nil,EFFECT_HAND_SYNCHRO))
					local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
					for thc in aux.Next(thg) do
						local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
						local val=te:GetValue()
						local thag=hg:Filter(function(mc) return Synchro.TunerFilter(mc,f1,sub1,c,tp) and val(te,mc,c) end,nil) --tuner
						local nthag=hg:Filter(function(mc) return Synchro.NonTunerFilter(mc,f2,sub2,c,tp) and val(te,mc,c) end,nil) --non-tuner
						tg:Merge(thag)
						ntg:Merge(nthag)
					end
				end
				local lv=c:GetLevel()
				local tsg=Group.CreateGroup()
				local selectedastuner=Group.CreateGroup()
				if g:IsExists(Synchro.CheckFilterChk,1,nil,f1,f2,sub1,sub2,c,tp) then
					local ntsg=Group.CreateGroup()
					local tune=true
					local g2=Group.CreateGroup()
					while #ntsg<max2 do
						local cancel=false
						local finish=false
						if tune then
							cancel=not mgchk and Duel.IsSummonCancelable() and #tsg==0
							local g3=ntg:Filter(Synchro.CheckP32,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							g2=g:Filter(Synchro.CheckP31,sg,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g3>0 and #tsg>=min1 and tsg:IsExists(Synchro.TunerFilter,#tsg,nil,f1,sub1,c,tp) and (not req1 or req1(tsg,c,tp)) then
								g2:Merge(g3)
							end
							Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
							local tc=Group.SelectUnselect(g2,sg,tp,false,cancel)
							if not tc then
								if #tsg>=min1 and tsg:IsExists(Synchro.TunerFilter,#tsg,nil,f1,sub1,c,tp) and (not req1 or req1(tsg,c,tp))
									and ntg:Filter(Synchro.CheckP32,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max):GetCount()>0 then tune=false
								else
									return false
								end
							end
							if not sg:IsContains(tc) then
								if g3:IsContains(tc) then
									ntsg:AddCard(tc)
									tune = false
								else
									tsg:AddCard(tc)
								end
								selectedastuner:AddCard(tc)
								sg:AddCard(tc)
								for _, te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
									local val=te:GetValue()
									for mc in g:Iter() do
										val(te,mc)
									end
								end
							else
								selectedastuner:RemoveCard(tc)
								tsg:RemoveCard(tc)
								sg:RemoveCard(tc)
								if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
									Duel.AssumeReset()
								end
							end
							if g:FilterCount(Synchro.CheckP31,sg,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)==0 or #tsg>=max1 then
								tune=false
							end
						else
							if (#ntsg>=min2 and (not req2 or req2(ntsg,c,tp)) and (not reqm or reqm(sg,c,tp))
								and ntsg:IsExists(Synchro.NonTunerFilter,#ntsg,nil,f2,sub2,c,tp)
								and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,c,tp)) then
									finish=true
							end
							cancel = (not mgchk and Duel.IsSummonCancelable()) and #sg==0
							g2=g:Filter(Synchro.CheckP32,sg,g,tsg,ntsg,sg,f2,sub2,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g2==0 then break end
							local g3=g:Filter(Synchro.CheckP31,sg,g,tsg,ntsg,sg,f1,sub1,f2,sub2,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g3>0 and #(ntsg-selectedastuner)==0 and #tsg<max1 then
								g2:Merge(g3)
							end
							Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
							local tc=Group.SelectUnselect(g2,sg,tp,finish,cancel)
							if not tc then
								if #ntsg>=min2 and (not req2 or req2(ntsg,c,tp)) and (not reqm or reqm(sg,c,tp))
									and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,c,tp) then break end
								return false
							end
							if not selectedastuner:IsContains(tc) then
								if not sg:IsContains(tc) then
									ntsg:AddCard(tc)
									sg:AddCard(tc)
									for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
										local val=te:GetValue()
										for mc in g:Iter() do
											val(te,mc)
										end
									end
								else
									ntsg:RemoveCard(tc)
									sg:RemoveCard(tc)
									if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
										Duel.AssumeReset()
									end
								end
							elseif #(ntsg-selectedastuner)==0 then
								tune=true
								selectedastuner:RemoveCard(tc)
								ntsg:RemoveCard(tc)
								tsg:RemoveCard(tc)
								sg:RemoveCard(tc)
							end
						end
					end
					Duel.AssumeReset()
				else
					local ntsg=Group.CreateGroup()
					local tune=true
					local g2=Group.CreateGroup()
					while #ntsg<max2 do
						local cancel=false
						local finish=false
						if tune then
							cancel=not mgchk and Duel.IsSummonCancelable() and #tsg==0
							local g3=ntg:Filter(Synchro.CheckP42,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							g2=tg:Filter(Synchro.CheckP41,sg,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g3>0 and #tsg>=min1 and (not req1 or req1(tsg,c,tp)) then
								g2:Merge(g3)
							end
							Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
							local tc=Group.SelectUnselect(g2,sg,tp,finish,cancel)
							if not tc then
								if #tsg>=min1 and (not req1 or req1(tsg,c,tp))
									and ntg:Filter(Synchro.CheckP42,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max):GetCount()>0 then tune=false
								else
									return false
								end
							else
								if not sg:IsContains(tc) then
									if g3:IsContains(tc) then
										ntsg:AddCard(tc)
										tune = false
									else
										tsg:AddCard(tc)
									end
									selectedastuner:AddCard(tc)
									sg:AddCard(tc)
								else
									selectedastuner:RemoveCard(tc)
									tsg:RemoveCard(tc)
									sg:RemoveCard(tc)
								end
							end
							if tg:FilterCount(Synchro.CheckP41,sg,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)==0 or #tsg>=max1 then
								tune=false
							end
						else
							if #ntsg>=min2 and (not req2 or req2(ntsg,c,tp)) and (not reqm or reqm(sg,c,tp))
								and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,c,tp) then
								finish=true
							end
							cancel=not mgchk and Duel.IsSummonCancelable() and #sg==0
							g2=ntg:Filter(Synchro.CheckP42,sg,ntg,tsg,ntsg,sg,min2,max2,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g2==0 then break end
							local g3=tg:Filter(Synchro.CheckP41,sg,tg,ntg,tsg,ntsg,sg,min1,max1,min2,max2,req1,req2,reqm,lv,c,tp,pg,mgchk,min,max)
							if #g3>0 and #(ntsg-selectedastuner)==0 and #tsg<max1 then
								g2:Merge(g3)
							end
							Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
							local tc=Group.SelectUnselect(g2,sg,tp,finish,cancel)
							if not tc then
								if #ntsg>=min2 and (not req2 or req2(ntsg,c,tp)) and (not reqm or reqm(sg,c,tp))
									and sg:Includes(pg) and Synchro.CheckP43(tsg,ntsg,sg,lv,c,tp) then break end
								return false
							end
							if not selectedastuner:IsContains(tc) then
								if not sg:IsContains(tc) then
									ntsg:AddCard(tc)
									sg:AddCard(tc)
								else
									ntsg:RemoveCard(tc)
									sg:RemoveCard(tc)
								end
							elseif #(ntsg-selectedastuner)==0 then
								tune=true
								selectedastuner:RemoveCard(tc)
								ntsg:RemoveCard(tc)
								tsg:RemoveCard(tc)
								sg:RemoveCard(tc)
							end
						end
					end
				end
				local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				if sg then
					local subtsg=tsg:Filter(function(_c) return sub1 and sub1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) and ((f1 and not f1(_c,c,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) or not _c:IsType(TYPE_TUNER)) end,nil)
					local subc=subtsg:GetFirst()
					while subc do
						local e1=Effect.CreateEffect(c)
						e1:SetType(EFFECT_TYPE_SINGLE)
						e1:SetCode(EFFECT_ADD_TYPE)
						e1:SetValue(TYPE_TUNER)
						e1:SetReset(RESET_EVENT+RESETS_STANDARD)
						subc:RegisterEffect(e1,true)
						subc=subtsg:GetNext()
					end
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				else return false end
			end
end
Synchro.Send=0
function Auxiliary.TatsunecroFilter(c)
	return c:GetFlagEffect(3096468)~=0
end
function Synchro.Operation(e,tp,eg,ep,ev,re,r,rp,c,smat,mg)
	local g=e:GetLabelObject()
	c:SetMaterial(g)
	--Execute the operation function of the Synchro Monster's "EFFECT_MATERIAL_CHECK" effect, if it exists ("Cupid Pitch")
	local mat_check_eff=c:IsHasEffect(EFFECT_MATERIAL_CHECK)
	if mat_check_eff then
		local mat_check_op=mat_check_eff:GetOperation()
		if mat_check_op then mat_check_op(mat_check_eff,c) end
	end
	--Use up the count limit of any "EFFECT_SYNCHRO_MAT_FROM_HAND" effect in the material group ("Revolution Synchron")
	for mc in g:Iter() do
		local handmatfilter=mc:IsHasEffect(EFFECT_SYNCHRO_MAT_FROM_HAND)
		if handmatfilter and handmatfilter:GetValue(handmatfilter,mc,c) then
			handmatfilter:UseCountLimit(tp)
		end
	end
	local tg=g:Filter(Auxiliary.TatsunecroFilter,nil)
	if #tg>0 then
		Synchro.Send=2
		for tc in aux.Next(tg) do tc:ResetFlagEffect(3096468) end
	end
	if Synchro.Send==1 then
		Duel.SendtoGrave(g,REASON_MATERIAL+REASON_SYNCHRO+REASON_RETURN)
	elseif Synchro.Send==2 then
		Duel.Remove(g,POS_FACEUP,REASON_MATERIAL+REASON_SYNCHRO)
	elseif Synchro.Send==3 then
		Duel.Remove(g,POS_FACEDOWN,REASON_MATERIAL+REASON_SYNCHRO)
	elseif Synchro.Send==4 then
		Duel.SendtoHand(g,nil,REASON_MATERIAL+REASON_SYNCHRO)
	elseif Synchro.Send==5 then
		Duel.SendtoDeck(g,nil,SEQ_DECKSHUFFLE,REASON_MATERIAL+REASON_SYNCHRO)
	elseif Synchro.Send==6 then
		Duel.Destroy(g,REASON_MATERIAL+REASON_SYNCHRO)
	else
		Duel.SendtoGrave(g,REASON_MATERIAL+REASON_SYNCHRO)
	end
	Synchro.Send=0
	Synchro.CheckAdditional=nil
	g:DeleteGroup()
end

--Synchro monster, Majestic
function Synchro.AddMajesticProcedure(c,f1,cbt1,f2,cbt2,f3,cbt3,...)
	--parameters: function, can be tuner, reqm
	if c.synchro_type==nil then
		local mt=c:GetMetatable()
		mt.synchro_type=2
		mt.synchro_parameters={f1,cbt1,f2,cbt2,f3,cbt3,...}
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetDescription(1172)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Synchro.MajesticCondition(f1,cbt1,f2,cbt2,f3,cbt3,...))
	e1:SetTarget(Synchro.MajesticTarget(f1,cbt1,f2,cbt2,f3,cbt3,...))
	e1:SetOperation(Synchro.Operation)
	e1:SetValue(SUMMON_TYPE_SYNCHRO)
	c:RegisterEffect(e1)
	return e1
end
function Synchro.MajesticCheck1(c,g,sg,card1,card2,card3,lv,sc,tp,pg,f1,cbt1,f2,cbt2,f3,cbt3,...)
	local res
	local rg=Group.CreateGroup()
	for _,te in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
		local val=te:GetValue()
		local tg=g:Filter(function(mc) return val(te,mc) end,nil)
	end
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg1=g:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		rg:Merge(sg1)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	do
		local hanchk=true
		for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
			local tgchk=te:GetTarget()
			local trg,ntrg2
			hanchk,trg,ntrg2=tgchk(te,c,sg,g,g,sg,sg)
			if hanchk then
				rg:Merge(trg)
				break
			end
		end
		if not hanchk then return false end
	end
	for tc in sg:Iter() do
		local hanchk=true
		for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
			hanchk=te:GetTarget()(te,nil,sg,g,g,sg,sg)
			if hanchk then break end
		end
		if not hanchk then return false end
	end
	g:Sub(rg)
	sg:AddCard(c)
	if not card1 then
		card1=c
	elseif not card2 then
		card2=c
	else
		card3=c
	end
	if #sg<3 then
		res=g:IsExists(Synchro.MajesticCheck1,1,sg,g,sg,card1,card2,card3,lv,sc,tp,pg,f1,cbt1,f2,cbt2,f3,cbt3,...)
	else
		res=sg:Includes(pg) and Synchro.MajesticCheck2(sg,card1,card2,card3,lv,sc,tp,f1,cbt1,f2,cbt2,f3,cbt3,...)
	end
	g:Merge(rg)
	sg:RemoveCard(c)
	if card3 then
		card3=nil
	elseif card2 then
		card2=nil
	else
		card1=nil
	end
	if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
		Duel.AssumeReset()
	end
	return res
end
function Synchro.MajesticCheck2(sg,card1,card2,card3,lv,sc,tp,f1,cbt1,f2,cbt2,f3,cbt3,...)
	if sg:IsExists(Synchro.CheckHand,1,nil,sg) then return false end
	local reqm={...}
	local tunechk=false
	if not f1(card1,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) or not f2(card2,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) or not f3(card3,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) then return false end
	if cbt1 and card1:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) then tunechk=true end
	if cbt2 and card2:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) then tunechk=true end
	if cbt3 and card3:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) then tunechk=true end
	if not tunechk then return false end
	local lvchk=false
	for _,reqmat in ipairs(reqm) do
		if not reqmat(sg,sc,tp) then return false end
	end
	for tc in sg:Iter() do
		for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MATERIAL_CUSTOM)}) do
			local op=te:GetOperation()
			local ok,tlvchk=op(te,Group.CreateGroup(),Group.CreateGroup(),sg,lv,sc,tp)
			if not ok then return false end
			lvchk=lvchk or tlvchk
		end
	end
	if (not lvchk and not sg:CheckWithSumEqual(Card.GetSynchroLevel,lv,#sg,#sg,sc))
		or (Synchro.CheckAdditional and not Synchro.CheckAdditional(tp,sg,sc)) then return false end
	if sc:IsLocation(LOCATION_EXTRA) then
		return Duel.GetLocationCountFromEx(tp,tp,sg,sc)>0
	else
		return Duel.GetLocationCount(tp,LOCATION_MZONE)>0 or Duel.GetMZoneCount(tp,sg,tp)>0
	end
end
function Synchro.MajesticCondition(f1,cbt1,f2,cbt2,f3,cbt3,...)
	local t={...}
	return	function(e,c,smat,mg,min,max)
				if c==nil then return true end
				if (min and min>3) or (max and max<3) then return false end
				local tp=c:GetControler()
				local lv=c:GetLevel()
				local g
				local mgchk
				local dg
				if mg then
					mgchk=true
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
				else
					mgchk=false
					dg=Duel.GetMatchingGroup(function(mc) return mc:IsFaceup() and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))) end,tp,LOCATION_MZONE,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
				end
				g:Remove(function(c,sc)return c:GetSynchroLevel(sc) < 1 end,nil,c)
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if not g:Includes(pg) or pg:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
				if smat then
					if smat:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
					pg:Merge(smat)
					g:Merge(smat)
				end
				if not mgchk then
					local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
					local thg=Group.CreateGroup()
					for thc in g:Iter() do
						local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
						if te then
							local val=te:GetValue()
							local ag=hg:Filter(function(mc) return val(te,mc,c) end,nil) --tuner
							thg:Merge(ag)
						end
					end
					g:Merge(thg)
				end
				local res=g:IsExists(Synchro.MajesticCheck1,1,nil,g,Group.CreateGroup(),card1,card2,card3,lv,c,tp,pg,f1,cbt1,f2,cbt2,f3,cbt3,table.unpack(t))
				local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				Duel.AssumeReset()
				return res
			end
end
function Synchro.MajesticTarget(f1,cbt1,f2,cbt2,f3,cbt3,...)
	local t={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,mg,min,max)
				if (min and min>3) or (max and max<3) then return false end
				local sg=Group.CreateGroup()
				local lv=c:GetLevel()
				local mgchk
				local dg
				local g
				if mg then
					mgchk=true
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
				else
					mgchk=false
					dg=Duel.GetMatchingGroup(function(mc) return mc:IsFaceup() and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))) end,tp,LOCATION_MZONE,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
				end
				g:Remove(function(c,sc)return c:GetSynchroLevel(sc) < 1 end,nil,c)
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if smat then
					pg:Merge(smat)
					g:Merge(smat)
				end
				if not mgchk then
					local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
					local thg=Group.CreateGroup()
					for thc in g:Iter() do
						local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
						if te then
							local val=te:GetValue()
							local ag=hg:Filter(function(mc) return val(te,mc,c) end,nil)
							thg:Merge(ag)
						end
					end
					g:Merge(thg)
				end
				local lv=c:GetLevel()
				local card1=nil
				local card2=nil
				local card3=nil
				local cancel=not mgchk and Duel.IsSummonCancelable()
				while #sg<3 do
					local g2=g:Filter(Synchro.MajesticCheck1,sg,g,sg,card1,card2,card3,lv,c,tp,pg,f1,cbt1,f2,cbt2,f3,cbt3,table.unpack(t))
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
					local tc=Group.SelectUnselect(g2,sg,tp,false,cancel)
					if not tc then return false end
					if not sg:IsContains(tc) then
						sg:AddCard(tc)
						for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
							local val=te:GetValue()
							for mc in g:Iter() do
								val(te,mc)
							end
						end
						if not card1 then
							card1=tc
						elseif not card2 then
							card2=tc
						else
							card3=tc
						end
					else
						local rem=false
						if card3 and tc==card3 then
							card3=nil
							rem=true
						elseif not card3 and card2 and tc==card2 then
							card2=nil
							rem=true
						elseif not card3 and not card2 and card1 and tc==card1 then
							card1=nil
							rem=true
						end
						if rem then
							sg:RemoveCard(tc)
							if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
								Duel.AssumeReset()
							end
						end
					end
				end
				Duel.AssumeReset()
				local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				if sg then
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				else return false end
			end
end

--Dark Synchro monster
function Synchro.AddDarkSynchroProcedure(c,f1,f2,plv,nlv,...)
	--functions, default/dark wave level, reqm
	if c.synchro_type==nil then
		local mt=c:GetMetatable()
		mt.synchro_type=3
		mt.synchro_parameters={f1,f2,plv,nlv,...}
	end
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetDescription(1172)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Synchro.DarkCondition(f1,f2,plv,nlv,...))
	e1:SetTarget(Synchro.DarkTarget(f1,f2,plv,nlv,...))
	e1:SetOperation(Synchro.Operation)
	e1:SetValue(SUMMON_TYPE_SYNCHRO)
	c:RegisterEffect(e1)
	return e1
end
function Synchro.DarkCheck1(c,g,sg,card1,card2,plv,nlv,sc,tp,pg,f1,f2,...)
	local res
	local rg=Group.CreateGroup()
	for _,te in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
		local val=te:GetValue()
		for mc in g:Iter() do
			val(te,mc)
		end
	end
	--c has the synchro limit
	for _,f in ipairs({c:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
		if sg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then return false end
		local sg1=g:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		rg:Merge(sg1)
	end
	--A card in the selected group has the synchro lmit
	for tc in sg:Iter() do
		for _,f in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then return false end
		end
	end
	do
		local hanchk=true
		for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
			local tgchk=te:GetTarget()
			local trg,ntrg2
			hanchk,trg,ntrg2=tgchk(te,c,sg,g,g,sg,sg)
			if hanchk then
				rg:Merge(trg)
				break
			end
		end
		if not hanchk then return false end
	end
	for tc in sg:Iter() do
		local hanchk=true
		for _,te in ipairs({tc:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}) do
			hanchk=te:GetTarget()(te,nil,sg,g,g,sg,sg)
			if hanchk then break end
		end
		if not hanchk then return false end
	end
	g:Sub(rg)
	sg:AddCard(c)
	if not card1 then
		card1=c
	else
		card2=c
	end
	if #sg<2 then
		res=g:IsExists(Synchro.DarkCheck1,1,sg,g,sg,card1,card2,plv,nlv,sc,tp,pg,f1,f2,...)
	else
		res=sg:Includes(pg) and Synchro.DarkCheck2(sg,card1,card2,plv,nlv,sc,tp,f1,f2,...)
	end
	g:Merge(rg)
	sg:RemoveCard(c)
	if card2 then
		card2=nil
	else
		card1=nil
	end
	if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
		Duel.AssumeReset()
	end
	return res
end
function Synchro.DarkCheck2(sg,card1,card2,plv,nlv,sc,tp,f1,f2,...)
	if sg:IsExists(Synchro.CheckHand,1,nil,sg) then return false end
	local reqm={...}
	if (f1 and not f1(card1,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) or (f2 and not f2(card2,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp)) or not card2:IsType(TYPE_TUNER,sc,SUMMON_TYPE_SYNCHRO|MATERIAL_SYNCHRO,tp) or not card2:IsSetCard(0x600) then return false end
	local lvchk=false
	for _,reqmat in ipairs(reqm) do
		if not reqmat(sg,sc,tp) then return false end
	end
	for tc in sg:Iter() do
		for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_MATERIAL_CUSTOM)}) do
			local op=te:GetOperation()
			local ok,tlvchk=op(te,Group.CreateGroup(),Group.CreateGroup(),sg,plv,sc,tp,nlv,card1,card2)
			if not ok then return false end
			lvchk=lvchk or tlvchk
		end
	end
	if Synchro.CheckAdditional and not Synchro.CheckAdditional(tp,sg,sc) then return false end
	if sc:IsLocation(LOCATION_EXTRA) then
		if Duel.GetLocationCountFromEx(tp,tp,sg,sc)<=0 then return false end
	else
		if Duel.GetMZoneCount(tp,sg,tp)<=0 then return false end
	end
	if lvchk then return true end
	local ntlv=card1:GetSynchroLevel(sc)
	local ntlv1=ntlv&0xffff
	local ntlv2=ntlv>>16
	local tlv=card2:GetSynchroLevel(sc)
	local tlv1=tlv&0xffff
	local tlv2=tlv>>16
	if card1:GetFlagEffect(100000147)>0 then
		if tlv1==nlv-ntlv1 then return true end
		if (tlv2>0 or card2:IsStatus(STATUS_NO_LEVEL)) and (ntlv2>0 or card1:IsStatus(STATUS_NO_LEVEL)) then
			return tlv2==nlv-ntlv1 or tlv1==nlv-ntlv2 or tlv2==nlv-ntlv2
		elseif tlv2>0 or card2:IsStatus(STATUS_NO_LEVEL) then
			return tlv2==nlv-ntlv1
		elseif ntlv2>0 or card1:IsStatus(STATUS_NO_LEVEL) then
			return tlv1==nlv-ntlv2
		end
		return false
	else
		if tlv1==plv+ntlv1 then return true end
		if (tlv2>0 or card2:IsStatus(STATUS_NO_LEVEL)) and (ntlv2>0 or card1:IsStatus(STATUS_NO_LEVEL)) then
			return tlv2==plv+ntlv1 or tlv1==plv+ntlv2 or tlv2==plv+ntlv2
		elseif tlv2>0 or card2:IsStatus(STATUS_NO_LEVEL) then
			return tlv2==nlv-ntlv1
		elseif ntlv2>0 or card1:IsStatus(STATUS_NO_LEVEL) then
			return tlv1==nlv-ntlv2
		end
		return false
	end
end
function Synchro.DarkCondition(f1,f2,plv,nlv,...)
	local t={...}
	return	function(e,c,smat,mg,min,max)
				if c==nil then return true end
				if (min and min>2) or (max and max<2) then return false end
				local plv=plv
				local nlv=nlv
				if plv==nil then
					plv=c:GetLevel()
				end
				if nlv==nil then
					nlv=plv
				end
				local tp=c:GetControler()
				local g
				local mgchk
				local dg
				if mg then
					mgchk=true
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
				else
					mgchk=false
					dg=Duel.GetMatchingGroup(function(mc) return mc:IsFaceup() and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))) end,tp,LOCATION_MZONE,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
				end
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if not g:Includes(pg) or pg:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
				if smat then
					if smat:IsExists(aux.NOT(Card.IsCanBeSynchroMaterial),1,nil,c) then return false end
					pg:Merge(smat)
					g:Merge(smat)
				end
				if not mgchk then
					local thg=Group.CreateGroup()
					local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
					for thc in g:Iter() do
						local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
						if te then
							local val=te:GetValue()
							local ag=hg:Filter(function(mc) return val(te,mc,c) end,nil) --tuner
							thg:Merge(ag)
						end
					end
					g:Merge(thg)
				end
				local res=g:IsExists(Synchro.DarkCheck1,1,nil,g,Group.CreateGroup(),card1,card2,plv,nlv,c,tp,pg,f1,f2,table.unpack(t))
				local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				Duel.AssumeReset()
				return res
			end
end
function Synchro.DarkTarget(f1,f2,plv,nlv,...)
	local t={...}
	return	function(e,tp,eg,ep,ev,re,r,rp,chk,c,smat,mg,min,max)
				if (min and min>2) or (max and max<2) then return false end
				local sg=Group.CreateGroup()
				local plv=plv
				local nlv=nlv
				if plv==nil then
					plv=c:GetLevel()
				end
				if nlv==nil then
					nlv=plv
				end
				local mgchk
				local g
				local dg
				if mg then
					mgchk=true
					dg=mg
					g=mg:Filter(Card.IsCanBeSynchroMaterial,c,c)
				else
					mgchk=false
					dg=Duel.GetMatchingGroup(function(mc) return mc:IsFaceup() and (mc:IsControler(tp) or (mc:IsHasEffect(EFFECT_SYNCHRO_MATERIAL) and mc:IsCanBeSynchroMaterial(c))) end,tp,LOCATION_MZONE,LOCATION_MZONE,c)
					g=dg:Filter(Card.IsCanBeSynchroMaterial,nil,c)
				end
				local pg=Auxiliary.GetMustBeMaterialGroup(tp,dg,tp,c,g,REASON_SYNCHRO)
				if smat then
					pg:Merge(smat)
					g:Merge(smat)
				end
				if not mgchk then
					local thg=Group.CreateGroup()
					local hg=Duel.GetMatchingGroup(Card.IsCanBeSynchroMaterial,tp,LOCATION_HAND+LOCATION_GRAVE,0,c,c)
					for thc in g:Iter() do
						local te=EDO_HAND_FILTER(thc:GetCardEffect(EFFECT_HAND_SYNCHRO))
						if te then
							local val=te:GetValue()
							local ag=hg:Filter(function(mc) return val(te,mc,c) end,nil)
							thg:Merge(ag)
						end
					end
					g:Merge(thg)
				end
				local lv=c:GetLevel()
				local card1=nil
				local card2=nil
				local cancel=not mgchk and Duel.IsSummonCancelable()
				while #sg<2 do
					local g2=g:Filter(Synchro.DarkCheck1,sg,g,sg,card1,card2,plv,nlv,c,tp,pg,f1,f2,table.unpack(t))
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_SMATERIAL)
					local tc=Group.SelectUnselect(g2,sg,tp,false,cancel)
					if not tc then return false end
					if not sg:IsContains(tc) then
						sg:AddCard(tc)
						for _,te in ipairs({tc:GetCardEffect(EFFECT_SYNCHRO_CHECK)}) do
							local val=te:GetValue()
							for mc in g:Iter() do
								val(te,mc)
							end
						end
						if not card1 then
							card1=tc
						else
							card2=tc
						end
					else
						local rem=false
						if card2 and tc==card2 then
							card2=nil
							rem=true
						elseif not card2 and card1 and tc==card1 then
							card1=nil
							rem=true
						end
						if rem then
							sg:RemoveCard(tc)
							if not sg:IsExists(Card.IsHasEffect,1,nil,EFFECT_SYNCHRO_CHECK) then
								Duel.AssumeReset()
							end
						end
					end
				end
				Duel.AssumeReset()
				local hg=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_GRAVE,0,nil,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				aux.ResetEffects(hg,EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
				if sg then
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				else return false end
			end
end

function Synchro.CreateHandMaterialEffect(c,id,material_filter,synchro_filter,banish_mats,rc)
	local function matfilter1(c)
		local effs={c:GetCardEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)}
		for _,te in ipairs(effs) do
			if te:GetLabel()~=id then return false end
		end
		return #effs>0
	end

	local function matfilter2(c)
		if c:IsHasEffect(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK) then return false end
		for _,te in ipairs({c:GetCardEffect(EFFECT_HAND_SYNCHRO)}) do
			if te:GetLabel()==id then return true end
		end
		return false
	end

	local function synchktg(e,c,sg,tg,ntg,tsg,ntsg)
		if not c then return true end
		if sg:IsExists(matfilter1,1,c) then return false end
		if not (tg:IsExists(matfilter2,1,c) or ntg:IsExists(matfilter2,1,c) or sg:IsExists(matfilter2,1,c)) then return false end
		local trg=tg:Filter(matfilter1,nil)
		local ntrg=ntg:Filter(matfilter1,nil)
		return true,trg,ntrg
	end

	local function synval(e,c,sc)
		if not c:IsLocation(LOCATION_HAND)
			or (material_filter and not material_filter(c))
			or (synchro_filter and not synchro_filter(sc)) then return false end
		local e1=Effect.CreateEffect(e:GetHandler())
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_HAND_SYNCHRO+EFFECT_SYNCHRO_CHECK)
		e1:SetLabel(id)
		e1:SetTarget(synchktg)
		c:RegisterEffect(e1)
		if banish_mats then c:RegisterFlagEffect(id,RESET_EVENT|RESETS_STANDARD,0,1) end
		return true
	end

	local e1=Effect.CreateEffect(rc or c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetCode(EFFECT_HAND_SYNCHRO)
	e1:SetRange(LOCATION_MZONE)
	e1:SetLabel(id)
	e1:SetValue(synval)
	return e1
end

function Synchro.AddHandMaterialEffect(c,...)
	local e1=Synchro.CreateHandMaterialEffect(c,...)
	c:RegisterEffect(e1)
	return e1
end

end

EDO_LIBS["proc_union.lua"]=function() local _ENV=EDO_ENV
--Procedure for Union monster equip/unequip
--c: Union monster
--f: Potential targets
--oldequip: Uses old rules for number of monster equiped (A monster can only by equipped with 1 Union monster at a time.)
--oldprotect: Uses old rules for destroy replacement (If the equipped monster would be destroyed, destroy this card instead.)
function Auxiliary.AddUnionProcedure(c,f,oldequip,oldprotect)
	if oldprotect == nil then oldprotect = oldequip end
	--equip
	local e1=Effect.CreateEffect(c)
	e1:SetDescription(1068)
	e1:SetCategory(CATEGORY_EQUIP)
	e1:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e1:SetType(EFFECT_TYPE_IGNITION)
	e1:SetRange(LOCATION_MZONE)
	e1:SetTarget(Auxiliary.UnionTarget(f,oldequip))
	e1:SetOperation(Auxiliary.UnionOperation(f))
	c:RegisterEffect(e1)
	--unequip
	local e2=Effect.CreateEffect(c)
	e2:SetDescription(2)
	e2:SetCategory(CATEGORY_SPECIAL_SUMMON)
	e2:SetType(EFFECT_TYPE_IGNITION)
	e2:SetRange(LOCATION_SZONE)
	if oldequip then
		e2:SetCondition(Auxiliary.IsUnionState)
	else
		e2:SetCondition(function(e) return e:GetHandler():GetEquipTarget()end)
	end
	e2:SetTarget(Auxiliary.UnionSumTarget(oldequip))
	e2:SetOperation(Auxiliary.UnionSumOperation(oldequip))
	c:RegisterEffect(e2)
	--destroy sub
	local e3=Effect.CreateEffect(c)
	e3:SetType(EFFECT_TYPE_EQUIP)
	e3:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	e3:SetCode(EFFECT_DESTROY_SUBSTITUTE)
	if oldprotect then
		e3:SetCondition(Auxiliary.IsUnionState)
	else
		e3:SetCondition(function(e) return e:GetHandler():GetEquipTarget()end)
	end
	e3:SetValue(Auxiliary.UnionReplace(oldprotect))
	c:RegisterEffect(e3)
	--eqlimit
	local e4=Effect.CreateEffect(c)
	e4:SetType(EFFECT_TYPE_SINGLE)
	e4:SetCode(EFFECT_UNION_LIMIT)
	e4:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e4:SetValue(Auxiliary.UnionLimit(f))
	c:RegisterEffect(e4)
	--auxiliary function compatibility
	if oldequip then
		local m=c:GetMetatable()
		m.old_union=true
	end
end
function Auxiliary.UnionFilter(c,f,oldrule)
	local ct1,ct2=c:GetUnionCount()
	if c:IsFaceup() and (not f or f(c)) then
		if oldrule then
			return ct1==0
		else
			return ct2==0
		end
	else
		return false
	end
end
function Auxiliary.UnionTarget(f,oldrule)
	return function (e,tp,eg,ep,ev,re,r,rp,chk,chkc)
		local c=e:GetHandler()
		local code=c:GetOriginalCode()
		if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and Auxiliary.UnionFilter(c,f,oldrule) end
		if chk==0 then return e:GetHandler():GetFlagEffect(code)==0 and Duel.GetLocationCount(tp,LOCATION_SZONE)>0
			and Duel.IsExistingTarget(Auxiliary.UnionFilter,tp,LOCATION_MZONE,0,1,c,f,oldrule) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_EQUIP)
		local g=Duel.SelectTarget(tp,Auxiliary.UnionFilter,tp,LOCATION_MZONE,0,1,1,c,f,oldrule)
		Duel.SetOperationInfo(0,CATEGORY_EQUIP,g,1,0,0)
		c:RegisterFlagEffect(code,RESET_EVENT+(RESETS_STANDARD-RESET_TOFIELD-RESET_LEAVE)+RESET_PHASE+PHASE_END,0,1)
	end
end
function Auxiliary.UnionOperation(f)
	return function (e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		local tc=Duel.GetFirstTarget()
		if not c:IsRelateToEffect(e) or c:IsFacedown() then return end
		if not tc:IsRelateToEffect(e) or (f and not f(tc)) then
			Duel.SendtoGrave(c,REASON_EFFECT)
			return
		end
		if not Duel.Equip(tp,c,tc,false) then return end
		aux.SetUnionState(c)
	end
end
function Auxiliary.UnionSumTarget(oldrule)
	return function (e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		local code=c:GetOriginalCode()
		local pos=POS_FACEUP
		if oldrule then pos=POS_FACEUP_ATTACK end
		if chk==0 then return c:GetFlagEffect(code)==0 and Duel.GetLocationCount(tp,LOCATION_MZONE)>0
			and e:GetHandler():IsCanBeSpecialSummoned(e,0,tp,true,false,pos) end
		Duel.SetOperationInfo(0,CATEGORY_SPECIAL_SUMMON,c,1,0,0)
		c:RegisterFlagEffect(code,RESET_EVENT+(RESETS_STANDARD-RESET_TOFIELD-RESET_LEAVE)+RESET_PHASE+PHASE_END,0,1)
	end
end
function Auxiliary.UnionSumOperation(oldrule)
	return function (e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		if not c:IsRelateToEffect(e) then return end
		local pos=POS_FACEUP
		if oldrule then pos=POS_FACEUP_ATTACK end
		if Duel.SpecialSummon(c,0,tp,tp,true,false,pos)==0 and Duel.GetLocationCount(tp,LOCATION_MZONE)<=0
			and c:IsCanBeSpecialSummoned(e,0,tp,true,false,pos) then
			Duel.SendtoGrave(c,REASON_RULE)
		end
	end
end
function Auxiliary.UnionReplace(oldrule)
	return function (e,re,r,rp)
		if oldrule then
			return (r&REASON_BATTLE)~=0
		else
			return (r&REASON_BATTLE)~=0 or (r&REASON_EFFECT)~=0
		end
	end
end
function Auxiliary.UnionLimit(f)
	return function (e,c)
		return (not f or f(c)) or e:GetHandler():GetEquipTarget()==c
	end
end
function Auxiliary.IsUnionState(effect)
	local c=effect:GetHandler()
	return c:IsHasEffect(EFFECT_UNION_STATUS)
end
function Auxiliary.SetUnionState(c)
	local eset={c:GetCardEffect(EFFECT_UNION_LIMIT)}
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetCode(EFFECT_EQUIP_LIMIT)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e0:SetValue(eset[1]:GetValue())
	e0:SetReset(RESET_EVENT+RESETS_STANDARD)
	c:RegisterEffect(e0)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UNION_STATUS)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD)
	c:RegisterEffect(e1)
	if c.old_union then
		local e2=e1:Clone()
		e2:SetCode(EFFECT_OLDUNION_STATUS)
		c:RegisterEffect(e2)
	end
end
function Auxiliary.CheckUnionEquip(uc,tc)
	local ct1,ct2=tc:GetUnionCount()
	if uc.old_union then return ct1==0
	else return ct2==0 end
end

end

EDO_LIBS["proc_workaround.lua"]=function() local _ENV=EDO_ENV
--Utilities to be added to the core

--[[
	also consider the minimum and maximum Tribute requirements set by the Normal Summon procedures
--]]
Card.GetTributeRequirement=(function()
	local oldfunc=Card.GetTributeRequirement
	return function(c,...)
		if c.min_tribute_req and c.max_tribute_req then
			return c.min_tribute_req,c.max_tribute_req
		else
			return oldfunc(c,...)
		end
	end
end)()

--[[
	update 'Card.IsRelateToEffect' to use 'Card.IsRelateToChain' instead if an activated effect is currently resolving
	fixes the effect relation issues with cards such as "Dramaturge of Despia", "Sacred Fire King Garunix", etc
--]]
Card.IsRelateToEffect=(function()
	local oldfunc=Card.IsRelateToEffect
	return function(c,e,...)
		--use the regular handling if a chain isn't currently resolving or the effect in question isn't an activated effect
		if not (Duel.IsChainSolving() and e:IsActivated()) then
			return oldfunc(c,e,...)
		end
		--if the effect in question is what the core considers the "current effect" then check if the card is related to the current chain link
		if Duel.GetReasonEffect()==e then
			return c:IsRelateToChain(0)
		else
			--otherwise go through all the effects in the chain to find out which one it is
			for chain_link=0,Duel.GetCurrentChain()-1 do
				if Duel.GetChainInfo(chain_link,CHAININFO_TRIGGERING_EFFECT)==e then
					return c:IsRelateToChain(chain_link)
				end
			end
		end
		--if no match is found just use the regular handling
		return oldfunc(c,e,...)
	end
end)()

--[[
	'Duel.GetMatchingGroup' that also filters for 'Card.IsCanBeEffectTarget' using 'Duel.GetReasonEffect()'
--]]
function Duel.GetTargetGroup(filter,player,loc1,loc2,exclusion,...)
	return Duel.GetMatchingGroup(filter,player,loc1,loc2,exclusion,...):Match(Card.IsCanBeEffectTarget,nil,Duel.GetReasonEffect())
end

--[[
	update the "Card.IsAbleToX" functions for location changes to return false if the card is already in that location
--]]
local function card_isableto_update(func,loc)
	return function(card,...)
		return not card:IsLocation(loc) and func(card,...)
	end
end
Card.IsAbleToHand=card_isableto_update(Card.IsAbleToHand,LOCATION_HAND)
Card.IsAbleToDeck=card_isableto_update(Card.IsAbleToDeck,LOCATION_DECK)
Card.IsAbleToExtra=card_isableto_update(Card.IsAbleToExtra,LOCATION_EXTRA)
Card.IsAbleToGrave=card_isableto_update(Card.IsAbleToGrave,LOCATION_GRAVE)
Card.IsAbleToRemove=card_isableto_update(Card.IsAbleToRemove,LOCATION_REMOVED)

--[[
	allow EFFECT_EXTRA_RELEASE_NONSUM effects to work on cards in the Extra Deck
	used by "Duel Evolution - Assault Zone"
	possibly to be expanded on to also include other locations such as the Deck

	will add more comments later
--]]
Duel.GetReleaseGroup=(function()
	local oldfunc=Duel.GetReleaseGroup
	return function(player,use_hand,use_oppo,reason)
		use_hand=use_hand or false
		use_oppo=use_oppo or false
		reason=reason or REASON_COST
		local g=oldfunc(player,use_hand,use_oppo,reason)
		local exg=Duel.GetMatchingGroup(function(c) return c:IsHasEffect(EFFECT_EXTRA_RELEASE_NONSUM) and c:IsReleasable(reason) end,player,LOCATION_EXTRA,0,nil)
		if #exg>0 then
			local re=Duel.GetReasonEffect()
			for exc in exg:Iter() do
				local effs={exc:IsHasEffect(EFFECT_EXTRA_RELEASE_NONSUM)}
				for _,eff in ipairs(effs) do
					local value=eff:GetValue()
					if value==1 or value(eff,re,reason,player) then
						g:AddCard(exc)
					end
				end
			end
		end
		return g
	end
end)()

--[[
	If a non-activated effect allows a monster to be Special Summoned with a different property (e.g. "as a Level X monster") then that different property should be considered when any "cannot summon" type of effects are checked
	("Cockadoodledoo" vs "Evilswarm Ophion" workaround)
--]]
Card.RegisterEffect=(function()
	local oldf=Card.RegisterEffect
	return function(c,e,forced,...)
		local reg_e=oldf(c,e,forced)
		if not reg_e or reg_e<=0 then return reg_e end
		local eff_code=e:GetCode()
		if eff_code==EFFECT_CANNOT_SUMMON or eff_code==EFFECT_CANNOT_SPECIAL_SUMMON then
			local base_tg=e:GetTarget()
			--if there's no target function in the effect then return early
			if not base_tg then return reg_e end
			--change the "cannot (special) summon" effect's target function to execute the specialised "assume" function, if it exists, before returning its regular check
			--as a result when the base target function is executed the relevant assume property call has already happened
			e:SetTarget(function(e,c,sump,sumtype,sumpos,targetp,sum_eff,sum_proc_eff)
						--'sum_proc_eff' exists only if it's a proc effect
						if sum_proc_eff then
							--the label object of the SS proc effect is a table containing a function that when executed calls "Card.AssumeProperty" on the passed card
							local assume_func=sum_proc_eff:GetLabelObject()
							--safety checks incase an SS proc effect has a label object for a different reason
							if assume_func and type(assume_func)=="table"
								and type(assume_func[1])=="function" then
								assume_func[1](c)
							end
						end
						--the summoning effects are always nil for the Normal Summon case
						--manually grab the proc effect and check the sumtype (added a '1' value in the cards' scripts to differentiate it from regular/other Normal Summons)
						if eff_code==EFFECT_CANNOT_SUMMON and sumtype==SUMMON_TYPE_NORMAL+1 then
							local ns_eff=c:IsHasEffect(EFFECT_SUMMON_PROC)
							if ns_eff then
								local assume_func=ns_eff:GetLabelObject()
								--safety checks same as above
								if assume_func and type(assume_func)=="table"
									and type(assume_func[1])=="function" then
									assume_func[1](c)
								end
							end
						end
						--execute the base target function at the end
						return base_tg(e,c,sump,sumtype,sumpos,targetp,sum_eff,sum_proc_eff)
					end)
		end
		return reg_e
	end
end)()
--same functionality as the 'Card' version above but for 'Duel' effects
Duel.RegisterEffect=(function()
	local oldf=Duel.RegisterEffect
	return function(e,player,...)
		local reg_e=oldf(e,player,...)
		local eff_code=e:GetCode()
		if eff_code==EFFECT_CANNOT_SUMMON or eff_code==EFFECT_CANNOT_SPECIAL_SUMMON then
			local base_tg=e:GetTarget()
			if not base_tg then return reg_e end
			e:SetTarget(function(e,c,sump,sumtype,sumpos,targetp,sum_eff,sum_proc_eff)
						if sum_proc_eff then
							local assume_func=sum_proc_eff:GetLabelObject()
							if assume_func and type(assume_func)=="table"
								and type(assume_func[1])=="function" then
								assume_func[1](c)
							end
						end
						if eff_code==EFFECT_CANNOT_SUMMON and sumtype==SUMMON_TYPE_NORMAL+1 then
							local ns_eff=c:IsHasEffect(EFFECT_SUMMON_PROC)
							if ns_eff then
								local assume_func=ns_eff:GetLabelObject()
								if assume_func and type(assume_func)=="table"
									and type(assume_func[1])=="function" then
									assume_func[1](c)
								end
							end
						end
						return base_tg(e,c,sump,sumtype,sumpos,targetp,sum_eff,sum_proc_eff)
					end)
		end
		return reg_e
	end
end)()

--[[
	Allow only 1 Chain to be built if an effect meets its activation condition during hand size adjustment at the end of the End Phase
--]]
do
	--Track if a card is discarded for hand size adjustment
	local hand_adjust_eff=Effect.GlobalEffect()
	hand_adjust_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	hand_adjust_eff:SetCode(EVENT_DISCARD)
	hand_adjust_eff:SetCountLimit(1)
	hand_adjust_eff:SetCondition(function(e,tp,eg,ep,ev,re,r,rp) return (r&REASON_ADJUST)>0 end)
	hand_adjust_eff:SetOperation(function()
				--Track the moment that the Chain starts resolving
				local chain_solving_eff=Effect.GlobalEffect()
				chain_solving_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
				chain_solving_eff:SetCode(EVENT_CHAIN_SOLVING)
				chain_solving_eff:SetCountLimit(1)
				chain_solving_eff:SetOperation(function()
							chain_solving_eff:Reset()
							--Neither player can activate another effect after the first Chain built during hand size adjustment starts resolving
							local cannot_act_eff=Effect.GlobalEffect()
							cannot_act_eff:SetType(EFFECT_TYPE_FIELD)
							cannot_act_eff:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
							cannot_act_eff:SetCode(EFFECT_CANNOT_ACTIVATE)
							cannot_act_eff:SetTargetRange(1,1)
							cannot_act_eff:SetValue(1)
							cannot_act_eff:SetReset(RESET_PHASE|PHASE_END)
							Duel.RegisterEffect(cannot_act_eff,0)
						end)
				chain_solving_eff:SetReset(RESET_PHASE|PHASE_END)
				Duel.RegisterEffect(chain_solving_eff,0)
			end)
	Duel.RegisterEffect(hand_adjust_eff,0)
end

--[[
	If a monster in the Monster Zone is flipped face-down and back up again it shouldn't be treated as a monster that was Summoned that turn
--]]
do
	local function summon_status_filter(c)
		return c:IsFacedown() and c:IsPreviousPosition(POS_FACEUP) and c:IsLocation(LOCATION_MZONE) and c:IsStatus(STATUS_SUMMON_TURN|STATUS_FLIP_SUMMON_TURN|STATUS_SPSUMMON_TURN)
	end

	--Manually set the summon turn statuses to 'false' when a monster is flipped face-down
	local sum_status_eff=Effect.GlobalEffect()
	sum_status_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	sum_status_eff:SetCode(EVENT_CHANGE_POS)
	sum_status_eff:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
				local g=eg:Filter(summon_status_filter,nil)
				for c in g:Iter() do
					c:SetStatus(STATUS_SUMMON_TURN,false)
					c:SetStatus(STATUS_FLIP_SUMMON_TURN,false)
					c:SetStatus(STATUS_SPSUMMON_TURN,false)
					--need to set it to 'true' otherwise it can change its position or be Flip Summoned even though it was Summoned that same turn
					--(probably cuz it's tied to the summon turn statuses)
					c:SetStatus(STATUS_FORM_CHANGED,true)
				end
			end)
	Duel.RegisterEffect(sum_status_eff,0)

	--set the summon turn status to 'false' for any monster that is Normal Set
	--normally that status would cover both Normal Summons and Normal Sets
	--however there's currently no card (that I can find) that cares for a monster that was Normal Set that specific turn
	--until an eventual proper split happens this should fix cases such as "Raidraptor - Vanishing Lanius" or Rush cards
	--that care about being Normal Summoned that turn but not about being Normal Set that turn (e.g. Normal Set --> "Book of Taiyou" --> shouldn't be able to use its effect)
	local set_turn_status_split=Effect.GlobalEffect()
	set_turn_status_split:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	set_turn_status_split:SetCode(EVENT_MSET)
	set_turn_status_split:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
				for c in eg:Iter() do
					c:SetStatus(STATUS_SUMMON_TURN,false)
					--same reason as above
					c:SetStatus(STATUS_FORM_CHANGED,true)
				end
			end)
	Duel.RegisterEffect(set_turn_status_split,0)
end

--[[
	Phase and step functions
	If the optional 'player' parameter is provided it will also check that it's that player's turn
--]]
local function make_base_phase_function(phase)
	return function(player)
		return Duel.GetCurrentPhase()==phase and (player==nil or Duel.IsTurnPlayer(player))
	end
end

Duel.IsDrawPhase=make_base_phase_function(PHASE_DRAW)

Duel.IsStandbyPhase=make_base_phase_function(PHASE_STANDBY)

Duel.IsMainPhase1=make_base_phase_function(PHASE_MAIN1)

Duel.IsStartOfBattlePhase=make_base_phase_function(PHASE_BATTLE_START)
Duel.IsStartStep=Duel.IsStartOfBattlePhase

Duel.IsBattleStep=make_base_phase_function(PHASE_BATTLE_STEP)

Duel.IsDamageCalculation=make_base_phase_function(PHASE_DAMAGE_CAL)

Duel.IsEndOfBattlePhase=make_base_phase_function(PHASE_BATTLE)
Duel.IsEndStep=Duel.IsEndOfBattlePhase

Duel.IsMainPhase2=make_base_phase_function(PHASE_MAIN2)

Duel.IsEndPhase=make_base_phase_function(PHASE_END)

function Duel.IsMainPhase(player)
	local current_phase=Duel.GetCurrentPhase()
	return (current_phase==PHASE_MAIN1 or current_phase==PHASE_MAIN2) and (player==nil or Duel.IsTurnPlayer(player))
end

function Duel.IsBattlePhase(player)
	local current_phase=Duel.GetCurrentPhase()
	return current_phase>=PHASE_BATTLE_START and current_phase<=PHASE_BATTLE and (player==nil or Duel.IsTurnPlayer(player))
end

function Duel.IsDamageStep(player)
	local current_phase=Duel.GetCurrentPhase()
	return (current_phase==PHASE_DAMAGE or current_phase==PHASE_DAMAGE_CAL) and (player==nil or Duel.IsTurnPlayer(player))
end

--[[
	Automatically shuffle a player's hand when the effect of a card that they activated in the hand begins resolving, but only if that same card is still in the hand on resolution
	Fixes cases such as the "Enneacraft" monsters where the opponent shouldn't know if the player Special Summoned the monster whose effect was activated or not
--]]
do
	local function check_opinfo(ev,category,rc)
		local ex,tg=Duel.GetOperationInfo(ev,category)
		local possible_ex,possible_tg=Duel.GetPossibleOperationInfo(ev,category)
		return (ex and tg and tg:IsContains(rc)) or (possible_ex and possible_tg and possible_tg:IsContains(rc))
	end

	--to keep track of a player whose hand has already been shuffled earlier during the current Chain
	local player_table={}
	player_table[0]=false
	player_table[1]=false

	--shuffle the player's hand at the beginning of an effect's resolution if all the checks are passed
	local shuffle_eff=Effect.GlobalEffect()
	shuffle_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	shuffle_eff:SetCode(EVENT_CHAIN_SOLVING)
	shuffle_eff:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
					if Duel.GetChainInfo(ev,CHAININFO_TRIGGERING_LOCATION)~=LOCATION_HAND then return end
					local rc=re:GetHandler()
					local player=rc:GetControler()
					--if this player's hand was already shuffled earlier in this Chain then don't shuffle it again
					if player_table[player] then return end
					--if it's not the same card in the hand anymore then don't shuffle
					if not (rc:IsRelateToEffect(re) and rc:IsLocation(LOCATION_HAND)) then return end
					--if there's opinfo that would (even potentially) move rc then don't shuffle, e.g. the "Subterror Behemoth" monsters
					if check_opinfo(ev,CATEGORY_SPECIAL_SUMMON,rc) then return end
					if check_opinfo(ev,CATEGORY_SUMMON,rc) then return end
					if check_opinfo(ev,CATEGORY_TOGRAVE,rc) then return end
					if check_opinfo(ev,CATEGORY_DESTROY,rc) then return end
					if check_opinfo(ev,CATEGORY_REMOVE,rc) then return end
					if check_opinfo(ev,CATEGORY_TODECK,rc) then return end
					if check_opinfo(ev,CATEGORY_TOEXTRA,rc) then return end
					if check_opinfo(ev,CATEGORY_EQUIP,rc) then return end
					if check_opinfo(ev,CATEGORY_RELEASE,rc) then return end
					--otherwise, shuffle
					Duel.ShuffleHand(player)

					--if the activating card itself ends up moving then shuffle the hand after the current Chain Link finishes resolving
					--this will make it so it matches the behaviour of the core which automatically shuffles the hand if the activating card is still there at the end of the resolution
					local move_eff=Effect.CreateEffect(rc)
					move_eff:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
					move_eff:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
					move_eff:SetCode(EVENT_MOVE)
					move_eff:SetOperation(function()
								local eff=Effect.CreateEffect(rc)
								eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
								eff:SetCode(EVENT_CHAIN_SOLVED)
								eff:SetOperation(function() Duel.ShuffleHand(player) eff:Reset() end)
								eff:SetReset(RESET_CHAIN)
								Duel.RegisterEffect(eff,player)
								--
								move_eff:Reset()
							end)
					move_eff:SetReset(RESET_CHAIN)
					rc:RegisterEffect(move_eff)

					player_table[player]=true
				end)
	Duel.RegisterEffect(shuffle_eff,0)

	--reset the player tracking at the end of each Chain
	local tracking_eff=Effect.GlobalEffect()
	tracking_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	tracking_eff:SetCode(EVENT_CHAIN_END)
	tracking_eff:SetOperation(function()
					player_table[0]=false
					player_table[1]=false
				end)
	Duel.RegisterEffect(tracking_eff,0)
end

--[[
	Have all the effects that grant an additional Tribute Summon share "Card Advance" as the flag effect's ID
	If "Duel.RegisterEffect" detects such an effect is being registered then it'll automatically register said flag effect as well
--]]
function Duel.IsPlayerCanAdditionalTributeSummon(player)
	return not Duel.HasFlagEffect(player,CARD_CARD_ADVANCE)
end
Duel.RegisterEffect=(function()
	local oldfunc=Duel.RegisterEffect
	return function(effect,player,...)
		if effect:GetCode()==EFFECT_EXTRA_SUMMON_COUNT and effect:GetValue()==0x1 then
			local reset,reset_count=effect:GetReset()
			Duel.RegisterFlagEffect(player,CARD_CARD_ADVANCE,reset,0,reset_count)
		end
		oldfunc(effect,player,...)
	end
end)()

--[[
	Registers a flag effect on each monster that is Normal or Special Summoned, with the current phase being the flag effect's label
	The flag will reset if the monster stops being face-up in the Monster Zone
	Intended to be used with Rush cards like "Wicked Dragon of Darkness" [160214042] that require having been Normal/Special Summoned during a specific phase
	If the monster is Summoned again (e.g. a Gemini Monster) the previous value will be overwritten (could be improved by adding such handling but it's not needed for Rush anyways)

	Also added basic "get" and "is" functions:
		- Card.GetSummonPhase: Returns the flag effect's label, or 0 if the flag effect doesn't exist
		- Card.IsSummonPhase: Returns 'true' or 'false' depending on the passed phase
		- Card.IsSummonPhaseMain: Returns 'true' if the card was summoned during the Main Phase (1 or 2)
		- Card.IsSummonPhaseBattle: Returns 'true' if the card was summoned during the Battle Phase
--]]
do
	--Store each monster's summon phase
	local ns_eff=Effect.GlobalEffect()
	ns_eff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	ns_eff:SetCode(EVENT_SUMMON_SUCCESS)
	ns_eff:SetOperation(function(e,tp,eg,ep,ev,re,r,rp)
				for sc in eg:Iter() do
					--"Wicked Dragon of Darkness"
					sc:RegisterFlagEffect(160214042,RESET_EVENT|RESETS_STANDARD,0,1,Duel.GetCurrentPhase())
				end
			end)
	Duel.RegisterEffect(ns_eff,0)
	local sp_eff=ns_eff:Clone()
	sp_eff:SetCode(EVENT_SPSUMMON_SUCCESS)
	Duel.RegisterEffect(sp_eff,0)
end
function Card.GetSummonPhase(c)
	--same ID as above
	return c:HasFlagEffect(160214042) and c:GetFlagEffectLabel(160214042) or 0
end
function Card.IsSummonPhase(c,phase)
	return c:GetSummonPhase()==phase
end
function Card.IsSummonPhaseMain(c)
	local summon_phase=c:GetSummonPhase()
	return summon_phase==PHASE_MAIN1 or summon_phase==PHASE_MAIN2
end
function Card.IsSummonPhaseBattle(c)
	local summon_phase=c:GetSummonPhase()
	return summon_phase>=PHASE_BATTLE_START and summon_phase<=PHASE_BATTLE
end

--[[
	Raise "EVENT_MOVE" when a card(s) is attached as Xyz Material
	Fixes "Guiding Quem, the Virtuous" [45883110] and "Despian Luluwalilith" [53971455] not triggering if a card is attached directly from the Extra Deck
--]]
Duel.Overlay=(function()
	local oldfunc=Duel.Overlay
	return function(xyz_monster,xyz_mats,send_to_grave)
		local eg=Group.CreateGroup():AddCard(xyz_mats)
		local re=nil
		local r=REASON_RULE
		local rp=PLAYER_NONE
		local core_reason_effect=Duel.GetReasonEffect()
		if Duel.IsChainSolving() or (core_reason_effect and not core_reason_effect:IsHasProperty(EFFECT_FLAG_CANNOT_DISABLE)) then
			re=Duel.GetReasonEffect()
			r=REASON_EFFECT
			rp=Duel.GetReasonPlayer()
		end
		if not send_to_grave then
			if type(xyz_mats)=="Card" then
				eg:Merge(xyz_mats:GetOverlayGroup())
			elseif type(xyz_mats)=="Group" then
				for c in xyz_mats:Iter() do
					eg:Merge(c:GetOverlayGroup())
				end
			end
		end
		local res=oldfunc(xyz_monster,xyz_mats,send_to_grave)
		for ec in eg:Iter() do
			ec:SetReasonPlayer(rp)
		end
		Duel.RaiseEvent(eg,EVENT_MOVE,re,r,rp,0,0)
		return res
	end
end)()

--Overwritten because it does not set the Reason Player properly, which is required by cards like "Raise Moon Hope Squeeze - Jackpot" (DBGV-JP023)
Duel.MoveToField=(function()
	local oldfunc=Duel.MoveToField
	return function(card,move_player,target_player,destination,position,enabled,zone)
		local rp=Duel.GetReasonEffect() and Duel.GetReasonPlayer() or PLAYER_NONE
		card:SetReasonPlayer(rp)
		local res=oldfunc(card,move_player,target_player,destination,position,enabled,zone)
		return res
	end
end)()


--[[
	Return false by default if the card to attach and the Xyz Monster to attach the card to are the same card
--]]
Card.IsCanBeXyzMaterial=(function()
	local oldfunc=Card.IsCanBeXyzMaterial
	return function(card,xyz_monster,player,reason)
		if xyz_monster and card==xyz_monster then
			return false
		end
		player=player or Duel.GetReasonPlayer()
		reason=reason or REASON_XYZ|REASON_MATERIAL
		return oldfunc(card,xyz_monster,player,reason)
	end
end)()

function Auxiliary.ReleaseNonSumCheck(c,tp,e)
	if c:IsControler(tp) then return false end
	local chk=false
	for _,eff in ipairs({c:GetCardEffect(EFFECT_EXTRA_RELEASE_NONSUM)}) do
		local val=eff:GetValue()
		if type(val)=="number" then chk=val~=0
		else chk=val(eff,e,REASON_COST,tp) end
		if chk then return true end
	end
	return chk
end
function Auxiliary.ZoneCheckFunc(c,tp,zone)
	if c:IsLocation(LOCATION_EXTRA) then
		return function(sg) return Duel.GetLocationCountFromEx(tp,tp,sg,c) end
	end
	return function(sg) return Duel.GetMZoneCount(tp,sg,zone) end
end

function Auxiliary.CheckZonesReleaseSummonCheck(must,oneof,checkfunc)
	return function(sg,e,tp,mg)
		local count=#(oneof&sg)
		return checkfunc(sg+must)>0 and count<2,count>=2
	end
end

function Duel.CheckReleaseGroupSummon(c,tp,e,fil,minc,maxc,last,...)
	local zone=0xff
	local params={...}
	local ex=last
	if type(last)=="number" then
		zone=last
		ex=params[1]
		table.remove(params,1)
	end
	local checkfunc=aux.ZoneCheckFunc(c,tp,zone)
	local rg,rgex=Duel.GetReleaseGroup(tp,false):Match(aux.TRUE,ex):Split(fil,nil,table.unpack(params))
	if #rg<minc or rgex:IsExists(Card.IsHasEffect,nil,EFFECT_EXTRA_RELEASE) then return false end
	local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
	local must,nonmust=rg:Split(Card.IsHasEffect,nil,EFFECT_EXTRA_RELEASE)
	local mustc=#must
	if mustc>maxc then return false end
	if (mustc-minc>=0) and checkfunc(must)>0 then return true end
	local extraoneof,nonmust=nonmust:Split(aux.ReleaseNonSumCheck,nil,tp,e)
	local count=mustc+#nonmust+(#extraoneof>0 and 1 or 0)
	return count>=minc and aux.SelectUnselectGroup(nonmust,e,tp,minc-mustc,maxc-mustc,aux.CheckZonesReleaseSummonCheck(must,extraoneof,checkfunc),0)
end
function Auxiliary.CheckZonesReleaseSummonCheckSelection(must,oneof,checkfunc)
	return function(sg,e,tp,mg)
		local count=#(oneof&sg)
		return sg:Includes(must) and checkfunc(sg)>0 and count<2,count>=2
	end
end
function Duel.SelectReleaseGroupSummon(c,tp,e,fil,minc,maxc,last,...)
	local cancelable=false
	local zone=0xff
	local ex=last
	local params={...}
	if type(last)=="boolean" then
		cancelable=last
		zone=params[1]
		table.remove(params,1)
		ex=params[1]
		table.remove(params,1)
	end
	local checkfunc=aux.ZoneCheckFunc(c,tp,zone)
	local rg,rgex=Duel.GetReleaseGroup(tp,false):Match(aux.TRUE,ex):Split(fil,nil,...)
	if #rg<minc or rgex:IsExists(Card.IsHasEffect,nil,EFFECT_EXTRA_RELEASE) then return nil end
	local ft=Duel.GetLocationCount(tp,LOCATION_MZONE)
	local must,nonmust=rg:Split(Card.IsHasEffect,nil,EFFECT_EXTRA_RELEASE)
	local mustc=#must
	if mustc>maxc then return nil end
	if (mustc-maxc>=0) and checkfunc(must)>0 then return must:Select(tp,mustc,mustc,true) end
	local extraoneof,nonmust=nonmust:Split(aux.ReleaseNonSumCheck,nil,tp,e)
	local count=mustc+#nonmust+(#extraoneof>0 and 1 or 0)
	local res=count>=minc and aux.SelectUnselectGroup(rg,e,tp,minc,maxc,aux.CheckZonesReleaseSummonCheckSelection(must,extraoneof,checkfunc),1,tp,500,function(sg,e,tp,g) return sg:Includes(must) and Duel.GetMZoneCount(tp,sg,zone)>0 end,nil,cancelable)
	return #res>0 and res or nil
end


--Lair of Darkness
function Auxiliary.ReleaseCheckSingleUse(sg,tp,exg)
	local ct=#sg-#(sg-exg)
	return ct<=1,ct>1
end
function Auxiliary.ReleaseCheckMMZ(sg,tp)
	return Duel.GetMZoneCount(tp,sg)>0
end
function Auxiliary.ReleaseCheckTarget(sg,tp,exg,dg)
	return dg:IsExists(aux.TRUE,1,sg)
end
function Auxiliary.RelCheckRecursive(c,tp,sg,mg,exg,mustg,ct,minc,maxc,specialchk)
	sg:AddCard(c)
	ct=ct+1
	local res,stop=Auxiliary.RelCheckGoal(tp,sg,exg,mustg,ct,minc,maxc,specialchk)
	if not res and not stop then
		res=(ct<maxc and mg:IsExists(Auxiliary.RelCheckRecursive,1,sg,tp,sg,mg,exg,mustg,ct,minc,maxc,specialchk))
	end
	sg:RemoveCard(c)
	return res
end
function Auxiliary.RelCheckGoal(tp,sg,exg,mustg,ct,minc,maxc,specialchk)
	if ct<minc or ct>maxc then return false,ct>maxc end
	local res,stop=specialchk(sg)
	return (res and sg:Includes(mustg)),stop
end
function Auxiliary.ReleaseCostFilter(c,tp)
	local eff=c:IsHasEffect(EFFECT_EXTRA_RELEASE_NONSUM)
	return not (c:IsControler(1-tp) and eff and eff:CheckCountLimit(tp)) and not c:IsHasEffect(EFFECT_EXTRA_RELEASE)
end
function Auxiliary.MakeSpecialCheck(check,tp,exg,...)
	local params={...}
	if not check then return
		function(sg)
			return Auxiliary.ReleaseCheckSingleUse(sg,tp,exg)
		end
	end
	return function(sg)
		local res,stop=check(sg,tp,exg,table.unpack(params))
		local res2,stop2=Auxiliary.ReleaseCheckSingleUse(sg,tp,exg)
		return res and res2,stop or stop2
	end
end
function Duel.CheckReleaseGroupCost(tp,f,minc,maxc,use_hand,check,ex,...)
	local params={...}
	if type(maxc)~="number" then
		table.insert(params,1,ex)
		maxc,use_hand,check,ex=minc,maxc,use_hand,check
	end
	if not ex then ex=Group.CreateGroup() end
	local mg=Duel.GetReleaseGroup(tp,use_hand):Match(f or aux.TRUE,ex,table.unpack(params))
	local g,exg=mg:Split(Auxiliary.ReleaseCostFilter,nil,tp)
	local specialchk=Auxiliary.MakeSpecialCheck(check,tp,exg,table.unpack(params))
	local mustg=g:Match(function(c,tp)return c:IsHasEffect(EFFECT_EXTRA_RELEASE) and c:IsControler(1-tp)end,nil,tp)
	local sg=Group.CreateGroup()
	return mg:Includes(mustg) and mg:IsExists(Auxiliary.RelCheckRecursive,1,nil,tp,sg,mg,exg,mustg,0,minc,maxc,specialchk)
end
function Duel.SelectReleaseGroupCost(tp,f,minc,maxc,use_hand,check,ex,...)
	if not ex then ex=Group.CreateGroup() end
	local mg=Duel.GetReleaseGroup(tp,use_hand):Match(f or aux.TRUE,ex,...)
	local g,exg=mg:Split(Auxiliary.ReleaseCostFilter,nil,tp)
	local specialchk=Auxiliary.MakeSpecialCheck(check,tp,exg,...)
	local mustg=g:Match(function(c,tp)return c:IsHasEffect(EFFECT_EXTRA_RELEASE) and c:IsControler(1-tp)end,nil,tp)
	local sg=Group.CreateGroup()
	local cancel=false
	sg:Merge(mustg)
	while #sg<maxc do
		local cg=mg:Filter(Auxiliary.RelCheckRecursive,sg,tp,sg,mg,exg,mustg,#sg,minc,maxc,specialchk)
		if #cg==0 then break end
		cancel=Auxiliary.RelCheckGoal(tp,sg,exg,mustg,#sg,minc,maxc,specialchk)
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RELEASE)
		local tc=Group.SelectUnselect(cg,sg,tp,cancel,cancel,1,1)
		if not tc then break end
		if #mustg==0 or not mustg:IsContains(tc) then
			if not sg:IsContains(tc) then
				sg=sg+tc
			else
				sg=sg-tc
			end
		end
	end
	if #sg==0 then return sg end
	if  #(sg&exg)>0 then
		local eff=(sg&exg):GetFirst():IsHasEffect(EFFECT_EXTRA_RELEASE_NONSUM)
		if eff then
			eff:UseCountLimit(tp,1)
			Duel.Hint(HINT_CARD,0,eff:GetHandler():GetCode())
		end
	end
	return sg
end

do
	local oldf=Duel.SwapSequence
	function Duel.SwapSequence(c1,c2)
		local seq1=c1:GetSequence()
		local seq2=c2:GetSequence()
		oldf(c1,c2)
		return c1:IsOnField() and c2:IsOnField() and c1:IsSequence(seq2) and c2:IsSequence(seq1)
	end
end

end

EDO_LIBS["proc_xyz.lua"]=function() local _ENV=EDO_ENV
if not aux.XyzProcedure then
	aux.XyzProcedure = {}
	Xyz = aux.XyzProcedure
end
if not Xyz then
	Xyz = aux.XyzProcedure
end
local infToken={}
Xyz.InfiniteMats=infToken
Xyz.ProcCancellable=false
function Xyz.EffectXyzMaterialChk(c,xyz,tp)
	local eff_xyzmat={c:GetCardEffect(EFFECT_XYZ_MATERIAL)}
	for _,eff in ipairs(eff_xyzmat) do
		local val=eff:GetValue()
		if val==0 or val(eff,c,xyz,tp) then return true end
	end
	return false
end
function Xyz.AlterFilter(c,alterf,xyzc,e,tp,op)
	if not alterf(c,tp,xyzc) or not c:IsCanBeXyzMaterial(xyzc,tp)
		or (c:IsControler(1-tp) and not Xyz.EffectXyzMaterialChk(c,xyzc,tp))
		or (op and not op(e,tp,0,c)) then return false end
	if xyzc:IsLocation(LOCATION_EXTRA) then
		return Duel.GetLocationCountFromEx(tp,tp,c,xyzc)>0
	else
		return Duel.GetMZoneCount(tp,c,tp)>0
	end
end
--Xyz monster, lv k*n
function Xyz.AddProcedure(c,f,lv,ct,alterf,desc,maxct,op,mustbemat,exchk)
	--exchk for special xyz, checking other materials
	--mustbemat for Startime Magician
	if not maxct then maxct=ct end
	if maxct==99 then
		maxct=Xyz.InfiniteMats
		Debug.PrintStacktrace()
		Debug.Message("Using 99 to represent any number of Xyz materials is deprecated, use the value Xyz.InfiniteMats instead")
	end
	if c.xyz_filter==nil then
		local mt=c:GetMetatable()
		mt.xyz_filter=function(mc,ignoretoken,xyz,tp) return mc and (not f or f(mc,xyz,SUMMON_TYPE_XYZ|MATERIAL_XYZ,tp)) and (not lv or mc:IsXyzLevel(c,lv)) and (not mc:IsType(TYPE_TOKEN) or ignoretoken) end
		mt.xyz_parameters={mt.xyz_filter,lv,ct,alterf,desc,maxct,op,mustbemat,exchk}
		mt.minxyzct=ct
		mt.maxxyzct=maxct
	end

	local chk1=Effect.CreateEffect(c)
	chk1:SetType(EFFECT_TYPE_SINGLE)
	chk1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_IGNORE_IMMUNE+EFFECT_FLAG_SET_AVAILABLE)
	chk1:SetCode(946)
	chk1:SetCondition(Xyz.Condition(f,lv,ct,maxct,mustbemat,exchk))
	chk1:SetTarget(Xyz.Target(f,lv,ct,maxct,mustbemat,exchk))
	chk1:SetOperation(Xyz.Operation(f,lv,ct,maxct,mustbemat,exchk))
	c:RegisterEffect(chk1)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetDescription(1173)
	e1:SetCode(EFFECT_SPSUMMON_PROC)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e1:SetRange(LOCATION_EXTRA)
	e1:SetCondition(Xyz.Condition(f,lv,ct,maxct,mustbemat,exchk))
	e1:SetTarget(Xyz.Target(f,lv,ct,maxct,mustbemat,exchk))
	e1:SetOperation(Xyz.Operation(f,lv,ct,maxct,mustbemat,exchk))
	e1:SetValue(SUMMON_TYPE_XYZ)
	e1:SetLabelObject(chk1)
	c:RegisterEffect(e1)
	if alterf then
		local chk2=chk1:Clone()
		chk2:SetDescription(desc)
		chk2:SetCondition(Xyz.Condition2(alterf,op))
		chk2:SetTarget(Xyz.Target2(alterf,op))
		chk2:SetOperation(Xyz.Operation2(alterf,op))
		c:RegisterEffect(chk2)
		local e2=e1:Clone()
		e2:SetDescription(desc)
		e2:SetCondition(Xyz.Condition2(alterf,op))
		e2:SetTarget(Xyz.Target2(alterf,op))
		e2:SetOperation(Xyz.Operation2(alterf,op))
		c:RegisterEffect(e2)
	end
end
--Xyz Summon(normal)
function Xyz.MatFilter2(c,f,lv,xyz,tp)
	if f and not f(c,xyz,SUMMON_TYPE_XYZ|MATERIAL_XYZ,tp) then return false end
	if lv and not c:IsXyzLevel(xyz,lv) then return false end
	return c:IsCanBeXyzMaterial(xyz,tp)
end
function Xyz.GetMaterials(tp,xyz)
	return Duel.GetMatchingGroup(function(c)
		if c:IsLocation(LOCATION_GRAVE) and not c:IsHasEffect(EFFECT_XYZ_MAT_FROM_GRAVE) then return false end
		if c:IsLocation(LOCATION_MZONE) and c:IsFacedown() then return false end
		return (c:IsControler(tp) or Xyz.EffectXyzMaterialChk(c,xyz,tp))
	end,tp,LOCATION_MZONE|LOCATION_GRAVE,LOCATION_MZONE,nil)
end
function Xyz.MatFilter(c,f,lv,xyz,tp)
	return (c:IsControler(tp) or Xyz.EffectXyzMaterialChk(c,xyz,tp)) and Xyz.MatFilter2(c,f,lv,xyz,tp)
end
function Xyz.SubMatFilter(c,lv,xyz,tp)
	if not lv then return false end
	local te=c:GetCardEffect(EFFECT_SPELL_XYZ_MAT)
	if not te then return false end
	local f=te:GetValue()
	if type(f)=='function' then
		if f(te)~=lv then return false end
	else
		if f~=lv then return false end
	end
	return true
end
function Xyz.CheckValidMultiXyzMaterial(effs,xyz,matg)
	for i,te in ipairs(effs) do
		local tgf=te:GetOperation()
		if not tgf or tgf(te,xyz,matg) then return true end
	end
	return false
end
function Xyz.MatNumChk(matct,ct,comp)
	if (comp&0x1)==0x1 and matct>ct then return true end
	if (comp&0x2)==0x2 and matct==ct then return true end
	if (comp&0x4)==0x4 and matct<ct then return true end
	return false
end
function Xyz.MatNumChkF(tg)
	for chkc in tg:Iter() do
		for _,te in ipairs({chkc:GetCardEffect(EFFECT_STAR_SERAPH_SOVEREIGNTY)}) do
			local rct=te:GetValue()&0xffff
			local comp=(te:GetValue()>>16)&0xffff
			if not Xyz.MatNumChk(tg:FilterCount(Card.IsMonster,nil),rct,comp) then return false end
		end
	end
	return true
end
function Xyz.MatNumChkF2(tg,lv,xyz)
	for chkc in tg:Iter() do
		local rev={}
		for _,te in ipairs({chkc:GetCardEffect(EFFECT_SATELLARKNIGHT_CAPELLA)}) do
			local rct=te:GetValue()&0xffff
			local comp=(te:GetValue()>>16)&0xffff
			if not Xyz.MatNumChk(tg:FilterCount(Card.IsMonster,nil),rct,comp) then
				local con=te:GetLabelObject():GetCondition()
				if not con then con=aux.TRUE end
				if not rev[te] then
					table.insert(rev,te)
					rev[te]=con
					te:GetLabelObject():SetCondition(aux.FALSE)
				end
			end
		end
		if #rev>0 then
			local islv=chkc:IsXyzLevel(xyz,lv)
			for _,te in ipairs(rev) do
				local con=rev[te]
				te:GetLabelObject():SetCondition(con)
			end
			if not islv then return false end
		end
	end
	return true
end
function Xyz.CheckMaterialSet(matg,xyz,tp,exchk,mustg,lv)
	if not matg:Includes(mustg) then return false end
	if not Xyz.MatNumChkF(matg) then
		return false
	end
	if lv and not Xyz.MatNumChkF2(matg,lv,xyz) then
		return false
	end
	if exchk and #matg>0 and not exchk(matg,tp,xyz) then
		return false
	end
	if xyz:IsLocation(LOCATION_EXTRA) then
		return Duel.GetLocationCountFromEx(tp,tp,matg,xyz)>0
	end
	return Duel.GetMZoneCount(tp,matg,tp)>0
end
function Xyz.RecursionChk(c,mg,xyz,tp,min,max,minc,maxc,sg,matg,ct,matct,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse)
	local addToMatg=true
	if eqmg and eqmg:IsContains(c) then
		if not sg:IsContains(c:GetEquipTarget()) then return false end
		addToMatg=false
	end
	local xct=ct
	local rg=Group.CreateGroup()
	if not c:IsHasEffect(EFFECT_ORICHALCUM_CHAIN) then
		xct=xct+1
	else
		addToMatg=true
	end
	local xmatct=matct+1
	if (max and xct>max) or (maxc~=infToken and xmatct>maxc) then mg:Merge(rg) return false end
	for i,f in ipairs({c:GetCardEffect(EFFECT_XYZ_MAT_RESTRICTION)}) do
		if matg:IsExists(Auxiliary.HarmonizingMagFilter,1,c,f,f:GetValue()) then
			mg:Merge(rg)
			return false
		end
		local sg2=mg:Filter(Auxiliary.HarmonizingMagFilter,nil,f,f:GetValue())
		rg:Merge(sg2)
		mg:Sub(sg2)
	end
	for tc in sg:Iter() do
		for i,f in ipairs({tc:GetCardEffect(EFFECT_XYZ_MAT_RESTRICTION)}) do
			if Auxiliary.HarmonizingMagFilter(c,f,f:GetValue()) then
				mg:Merge(rg)
				return false
			end
		end
	end
	if addToMatg then
		matg:AddCard(c)
	end
	sg:AddCard(c)
	local eqg=nil
	local res=(function()
		if (xct>=min and xmatct>=minc) and Xyz.CheckMaterialSet(matg,xyz,tp,exchk,mustg,lv) then return true end
		if equips_inverse then
			eqg=equips_inverse[c]
			if eqg then
				mg:Merge(eqg)
			end
		end
		if mg:IsExists(Xyz.RecursionChk,1,sg,mg,xyz,tp,min,max,minc,maxc,sg,matg,xct,xmatct,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse) then return true end
		if not mustbemat then
			local retchknum={}
			for i,te in ipairs({c:IsHasEffect(EFFECT_DOUBLE_XYZ_MATERIAL,tp)}) do
				local tgf=te:GetOperation()
				local val=te:GetValue()
				if val>0 and not retchknum[val] and (not maxc or maxc==infToken or xmatct+val<=maxc) and (not tgf or tgf(te,xyz,matg)) then
					retchknum[val]=true
					te:UseCountLimit(tp)
					local chk=(xct+val>=min and xmatct+val>=minc and Xyz.CheckMaterialSet(matg,xyz,tp,exchk,mustg,lv))
								or mg:IsExists(Xyz.RecursionChk,1,sg,mg,xyz,tp,min,max,minc,maxc,sg,matg,xct,xmatct+val,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse)
					te:RestoreCountLimit(tp)
					if chk then return true end
				end
			end
		end
		return false
	end)()
	if addToMatg then
		matg:RemoveCard(c)
	end
	sg:RemoveCard(c)
	if eqg then
		mg:Sub(eqg)
	end
	mg:Merge(rg)
	return res
end
function Auxiliary.HarmonizingMagFilterXyz(c,e,f)
	return not f or f(e,c) or c:IsHasEffect(EFFECT_ORICHALCUM_CHAIN) or c:IsHasEffect(EFFECT_EQUIP_SPELL_XYZ_MAT)
end
function Xyz.Condition(f,lv,minc,maxc,mustbemat,exchk)
	--og: use specific material
	return function(e,c,must,og,min,max)
				if c==nil then return true end
				if (maxc~=infToken and min and min>maxc) then return false end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local mg
				local g
				local eqmg
				local equips_inverse
				if og then
					g=og
					mg=og:Filter(Xyz.MatFilter,nil,f,lv,c,tp)
				else
					g=Xyz.GetMaterials(tp,c)
					mg=g:Filter(Xyz.MatFilter2,nil,f,lv,c,tp)
					if not mustbemat then
						for tc in aux.Next(mg) do
							local eq=tc:GetEquipGroup():Filter(Card.IsHasEffect,nil,EFFECT_EQUIP_SPELL_XYZ_MAT)
							if #eq~=0 then
								if not equips_inverse then
									eqmg=Group.CreateGroup()
									equips_inverse={}
								end
								equips_inverse[tc]=eq
								eqmg:Merge(eq)
							end
						end
						if eqmg then
							mg:Merge(eqmg)
						end
						if not f then
							mg:Merge(Duel.GetMatchingGroup(Xyz.SubMatFilter,tp,LOCATION_ONFIELD+LOCATION_GRAVE,0,nil,lv,c,tp))
						end
					end
				end
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_XYZ)
				if must then mustg:Merge(must) end
				if not mg:Includes(mustg) then return false end
				if not mustbemat then
					mg:Merge(Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,0,nil,EFFECT_ORICHALCUM_CHAIN))
				end
				min=min or 0
				return mg:IsExists(Xyz.RecursionChk,1,nil,mg,c,tp,min,max,minc,maxc,Group.CreateGroup(),Group.CreateGroup(),0,0,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse)
			end
end
function Xyz.Target(f,lv,minc,maxc,mustbemat,exchk)
	return function(e,tp,eg,ep,ev,re,r,rp,chk,c,must,og,min,max)
				local cancel=not og and Duel.IsSummonCancelable()
				local g
				local mg
				local eqmg
				local equips_inverse
				if og then
					g=og
					mg=og:Filter(Xyz.MatFilter,nil,f,lv,c,tp)
				else
					g=Xyz.GetMaterials(tp,c)
					mg=g:Filter(Xyz.MatFilter2,nil,f,lv,c,tp)
					if not mustbemat then
						for tc in aux.Next(mg) do
							local eq=tc:GetEquipGroup():Filter(Card.IsHasEffect,nil,EFFECT_EQUIP_SPELL_XYZ_MAT)
							if #eq~=0 then
								if not equips_inverse then
									eqmg=Group.CreateGroup()
									equips_inverse={}
								end
								equips_inverse[tc]=eq
								eqmg:Merge(eq)
							end
						end
						if eqmg then
							mg:Merge(eqmg)
						end
						if not f then
							mg:Merge(Duel.GetMatchingGroup(Xyz.SubMatFilter,tp,LOCATION_ONFIELD+LOCATION_GRAVE,0,nil,lv,c,tp))
						end
					end
				end
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,g,tp,c,mg,REASON_XYZ)
				if must then mustg:Merge(must) end
				local orichalcumGroup
				if not mustbemat then
					orichalcumGroup=Duel.GetMatchingGroup(Card.IsHasEffect,tp,LOCATION_HAND+LOCATION_ONFIELD+LOCATION_GRAVE+LOCATION_REMOVED,0,nil,EFFECT_ORICHALCUM_CHAIN)
					mg:Merge(orichalcumGroup)
				end
				if (not orichalcumGroup or #orichalcumGroup==0) and (must and #must==min and #must==max) then
					e:SetLabelObject(mustg:Clone():KeepAlive())
					return true
				end
				do
					local extra_mats=0
					min=min or 0
					local matg=Group.CreateGroup()
					local sg=Group.CreateGroup()
					local multiXyzSelectedCards={}
					local finishable=false
					while true do
						local ct=#matg
						local matct=ct+extra_mats
						if not ((not max or #matg<max) and (maxc==infToken or matct<maxc)) then break end
						local selg=mg:Filter(Xyz.RecursionChk,sg,mg,c,tp,min,max,minc,maxc,sg,matg,ct,matct,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse)
						if #selg==0 then break end
						Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
						local cancelable=not og and Duel.IsSummonCancelable() and #sg==0
						local sc=Group.SelectUnselect(selg,sg,tp,finishable,cancelable)
						if not sc then
							if not finishable then return false end
							break
						end
						if not sg:IsContains(sc) then
							sg:AddCard(sc)
							if equips_inverse and equips_inverse[sc] then
								mg:Merge(equips_inverse[sc])
							end
							local multiXyz={sc:IsHasEffect(EFFECT_DOUBLE_XYZ_MATERIAL,tp)}
							if #multiXyz>0 and Xyz.CheckValidMultiXyzMaterial(multiXyz,c,matg) and ct<minc then
								matg:AddCard(sc)
								local multi={}
								if mg:IsExists(Xyz.RecursionChk,1,sg,mg,c,tp,min,max,minc,maxc,sg,matg,ct+1,matct+1,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse) then
									multi[1]={}
								end
								for i=1,#multiXyz do
									local te=multiXyz[i]
									local tgf=te:GetOperation()
									local val=te:GetValue()
									if val>0 and (not tgf or tgf(te,c,matg)) then
										local newCount=matct+1+val
										te:UseCountLimit(tp)
										local chk=(minc<=newCount and (maxc==infToken or newCount<=maxc) and sg:Includes(mustg))
													or mg:IsExists(Xyz.RecursionChk,1,sg,mg,c,tp,min,max,minc,maxc,sg,matg,ct+1,newCount,mustbemat,exchk,f,mustg,lv,eqmg,equips_inverse)
										if chk then
											if not multi[1+val] then
												multi[1+val]={}
											end
											table.insert(multi[1+val],te)
										end
										te:RestoreCountLimit(tp)
									end
								end
								local availableNumbers={}
								for k in pairs(multi) do
									table.insert(availableNumbers,k)
								end
								if #availableNumbers>0 then
									local chosen=availableNumbers[1]
									if #availableNumbers~=1 then
										table.sort(availableNumbers)
										Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
										chosen=Duel.AnnounceNumber(tp,availableNumbers)
									end
									if chosen>1 then
										local eff=multi[chosen][1]
										extra_mats=extra_mats+chosen-1
										eff:UseCountLimit(tp)
										multiXyzSelectedCards[sc]={eff,chosen}
									end
								end
							elseif sc:IsHasEffect(EFFECT_ORICHALCUM_CHAIN) then
								extra_mats=extra_mats+1
							else
								matg:AddCard(sc)
							end
						else
							if equips_inverse and equips_inverse[sc] then
								local equips=equips_inverse[sc]
								if sg:Includes(equips) then
									goto continue
								end
								mg:Sub(equips)
							end
							sg:RemoveCard(sc)
							if sc:IsHasEffect(EFFECT_ORICHALCUM_CHAIN) then
								extra_mats=extra_mats-1
							else
								matg:RemoveCard(sc)
								local multiXyzSelection=multiXyzSelectedCards[sc]
								if multiXyzSelection then
									multiXyzSelectedCards[sc]=nil
									local eff,num=table.unpack(multiXyzSelection)
									eff:RestoreCountLimit(tp)
									extra_mats=extra_mats-(num-1)
								end
							end
						end
						finishable=#matg+extra_mats>=minc and Xyz.CheckMaterialSet(matg,c,tp,exchk,mustg,lv)
						::continue::
					end
					sg:KeepAlive()
					e:SetLabelObject(sg)
					return true
				end
				return false
			end
end
function Xyz.Operation(f,lv,minc,maxc,mustbemat,exchk)
	return  function(e,tp,eg,ep,ev,re,r,rp,c,must,og,min,max)
				local g=e:GetLabelObject()
				if not g then return end
				local remg=g:Filter(Card.IsHasEffect,nil,EFFECT_ORICHALCUM_CHAIN)
				remg:ForEach(function(c) c:RegisterFlagEffect(511002115,RESET_EVENT+RESETS_STANDARD,0,0) end)
				g:Remove(Card.IsHasEffect,nil,EFFECT_ORICHALCUM_CHAIN):Remove(Card.IsHasEffect,nil,511002115)
				c:SetMaterial(g)
				Duel.Overlay(c,g,true)
				g:DeleteGroup()
			end
end
--Xyz summon(alterf)
function Xyz.Condition2(alterf,op)
	return  function(e,c,must,og,min,max)
				if c==nil then return true end
				if c:IsType(TYPE_PENDULUM) and c:IsFaceup() then return false end
				local tp=c:GetControler()
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,LOCATION_MZONE)
				end
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,og,tp,c,mg,REASON_XYZ)
				if must then mustg:Merge(must) end
				if #mustg>1 or (min and min>1) or not mg:Includes(mustg) then return false end
				local mustc=mustg:GetFirst()
				if mustc then
					return Xyz.AlterFilter(mustc,alterf,c,e,tp,op)
				else
					return mg:IsExists(Xyz.AlterFilter,1,nil,alterf,c,e,tp,op)
				end
			end
end
function Xyz.Target2(alterf,op)
	return  function(e,tp,eg,ep,ev,re,r,rp,chk,c,must,og,min,max)
				local cancelable=not og and Duel.IsSummonCancelable()
				Xyz.ProcCancellable=cancelable
				local mg=nil
				if og then
					mg=og
				else
					mg=Duel.GetFieldGroup(tp,LOCATION_MZONE,LOCATION_MZONE)
				end
				local mustg=Auxiliary.GetMustBeMaterialGroup(tp,og,tp,c,mg,REASON_XYZ)
				if must then mustg:Merge(must) end
				local oc
				if must and #must==min and #must==max then
					oc=mustg:GetFirst()
				elseif #mustg>0 then
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
					local ocg=mustg:Select(tp,1,1,cancelable,nil)
					if ocg then
						oc=ocg:GetFirst()
					end
				else
					Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_XMATERIAL)
					local ocg=mg:FilterSelect(tp,Xyz.AlterFilter,1,1,cancelable,nil,alterf,c,e,tp,op)
					if ocg then
						oc=ocg:GetFirst()
					end
				end
				if not oc or (op and not op(e,tp,1,oc)) then return false end
				e:SetLabelObject(oc)
				return true
			end
end
function Xyz.Operation2(alterf,op)
	return  function(e,tp,eg,ep,ev,re,r,rp,c,must,og,min,max)
				local oc=e:GetLabelObject()
				c:SetMaterial(oc)
				Duel.Overlay(c,oc)
			end
end

end

EDO_LIBS["utility.lua"]=function() local _ENV=EDO_ENV
Auxiliary={}
aux=Auxiliary

function GetID()
	return self_table,self_code
end

function Auxiliary.NULL()
end

function Auxiliary.TRUE()
	return true
end

function Auxiliary.FALSE()
	return false
end

function Auxiliary.AND(...)
	local funs={...}
	return	function(...)
				for _,f in ipairs(funs) do
					if not f(...) then return false end
				end
				return true
			end
end

function Auxiliary.OR(...)
	local funs={...}
	return	function(...)
				for _,f in ipairs(funs) do
					if f(...) then return true end
				end
				return false
			end
end

function Auxiliary.tableAND(...)
	local funs={...}
	return	function(...)
				local ret={}
				for _,f in ipairs(funs) do
					local res={f(...)}
					for _,val in pairs(res) do
						ret[_]=val and (ret[_]==nil or ret[_])
					end
				end
				return ret
			end
end

function Auxiliary.tableOR(...)
	local funs={...}
	return	function(...)
				local ret={}
				for _,f in ipairs(funs) do
					local res={f(...)}
					for _,val in pairs(res) do
						ret[_]=val or not (ret[_]==nil or not ret[_])
					end
				end
				return ret
			end
end

function Auxiliary.NOT(f)
	return	function(...)
				return not f(...)
			end
end

function Auxiliary.TargetEqualFunction(f,value,...)
	local params={...}
	return	function(effect,target)
				return f(target,table.unpack(params))==value
			end
end

function Auxiliary.TargetBoolFunction(f,...)
	local params={...}
	return	function(effect,target)
				return f(target,table.unpack(params))
			end
end

function Auxiliary.FilterEqualFunction(f,value,...)
	local params={...}
	return	function(target)
				return f(target,table.unpack(params))==value
			end
end

function Auxiliary.FilterBoolFunctionEx(f,value)
	return	function(target,scard,sumtype,tp)
				return f(target,value,scard,sumtype,tp)
			end
end

function Auxiliary.FilterBoolFunctionEx2(f,...)
	local params={...}
	return	function(target,scard,sumtype,tp)
				return f(target,scard,sumtype,tp,table.unpack(params))
			end
end

function Auxiliary.FilterBoolFunction(f,...)
	local params={...}
	return	function(target)
				return f(target,table.unpack(params))
			end
end

--Multi purpose token
if not c946 then
	c946 = {}
	setmetatable(c946, Card)
	c946.__tostring=Debug.CardToStringWrapper
	rawset(c946,"__index",c946)
	c946.initial_effect=function()end
end

Card.IsCompositeType = Card.IsExactType

function Card.IsExactType(c,typ,...)
	return c:GetType(...)==typ
end

Card.IsMonster   = aux.FilterBoolFunction(Card.IsType,TYPE_MONSTER)
Card.IsSpell     = aux.FilterBoolFunction(Card.IsType,TYPE_SPELL)
Card.IsTrap      = aux.FilterBoolFunction(Card.IsType,TYPE_TRAP)
Card.IsSpellTrap = aux.FilterBoolFunction(Card.IsType,TYPE_SPELL|TYPE_TRAP)

local function make_composite_type_check(type)
	return aux.FilterBoolFunction(Card.IsCompositeType,type)
end

Card.IsQuickPlaySpell  = make_composite_type_check(TYPE_SPELL|TYPE_QUICKPLAY)
Card.IsContinuousSpell = make_composite_type_check(TYPE_SPELL|TYPE_CONTINUOUS)
Card.IsEquipSpell      = make_composite_type_check(TYPE_SPELL|TYPE_EQUIP)
Card.IsFieldSpell      = make_composite_type_check(TYPE_SPELL|TYPE_FIELD)
Card.IsRitualSpell     = make_composite_type_check(TYPE_SPELL|TYPE_RITUAL)
Card.IsLinkSpell       = make_composite_type_check(TYPE_SPELL|TYPE_LINK)

Card.IsContinuousTrap  = make_composite_type_check(TYPE_TRAP|TYPE_CONTINUOUS)
Card.IsCounterTrap     = make_composite_type_check(TYPE_TRAP|TYPE_COUNTER)

Card.IsFusionMonster   = make_composite_type_check(TYPE_MONSTER|TYPE_FUSION)
Card.IsRitualMonster   = make_composite_type_check(TYPE_MONSTER|TYPE_RITUAL)
Card.IsSynchroMonster  = make_composite_type_check(TYPE_MONSTER|TYPE_SYNCHRO)
Card.IsXyzMonster      = make_composite_type_check(TYPE_MONSTER|TYPE_XYZ)
Card.IsPendulumMonster = make_composite_type_check(TYPE_MONSTER|TYPE_PENDULUM)
Card.IsLinkMonster     = make_composite_type_check(TYPE_MONSTER|TYPE_LINK)

function Card.IsNormalSpell(c)
	return c:GetType()==TYPE_SPELL
end

function Card.IsNormalTrap(c)
	return c:GetType()==TYPE_TRAP
end

function Card.IsNormalSpellTrap(c)
	return c:IsNormalSpell() or c:IsNormalTrap()
end

function Card.IsContinuousSpellTrap(c)
	return c:IsContinuousSpell() or c:IsContinuousTrap()
end

Card.IsEquipCard=aux.FilterBoolFunction(Card.IsType,TYPE_EQUIP)

Card.IsMonsterCard=aux.FilterBoolFunction(Card.IsOriginalType,TYPE_MONSTER)
Card.IsSpellCard=aux.FilterBoolFunction(Card.IsOriginalType,TYPE_SPELL)
Card.IsTrapCard=aux.FilterBoolFunction(Card.IsOriginalType,TYPE_TRAP)
Card.IsSpellTrapCard=aux.FilterBoolFunction(Card.IsOriginalType,TYPE_SPELL|TYPE_TRAP)

function Card.IsTrapMonster(c)
	return c:IsTrapCard() and (c:GetOriginalLevel()>0 or c:GetOriginalAttribute()>0 or c:GetOriginalRace()>0)
end

function Card.IsEquipTrap(c)
	if not c:IsTrap() then return false end
	if c.self_equip_trap then return true end
	local activate_eff=c:GetActivateEffect()
	return activate_eff and activate_eff:HasRemainFieldCost()
end

function Card.GetMainCardType(c)
	return c:GetType()&(TYPE_MONSTER|TYPE_SPELL|TYPE_TRAP)
end

function Card.IsEffectMonster(c)
	return c:IsMonster() and c:IsType(TYPE_EFFECT)
end

function Card.IsNonEffectMonster(c)
	return c:IsMonster() and not c:IsType(TYPE_EFFECT)
end

function Card.IsBaseAttack(c,atk)
	return c:GetBaseAttack()==atk
end
function Card.IsTextAttack(c,atk)
	return c:GetTextAttack()==atk
end
function Card.IsPreviousAttackOnField(c,atk)
	return c:GetPreviousAttackOnField()==atk
end

function Card.IsBaseDefense(c,def)
	return c:HasDefense() and c:GetBaseDefense()==def
end
function Card.IsTextDefense(c,def)
	return c:HasDefense() and c:GetTextDefense()==def
end
function Card.IsPreviousDefenseOnField(c,def)
	return c:HasDefense() and c:GetPreviousDefenseOnField()==def
end

--Returns true if the Level of "c" is between the 2 provided Levels (inclusive)
function Card.IsLevelBetween(c,first_lv,second_lv)
	if first_lv>second_lv then first_lv,second_lv=second_lv,first_lv end
	return c:IsLevelAbove(first_lv) and c:IsLevelBelow(second_lv)
end

function Card.IsOriginalLevel(c,lvl)
	return c:HasLevel() and c:GetOriginalLevel()==lvl
end
function Card.IsPreviousLevelOnField(c,lvl)
	return c:HasLevel() and c:GetPreviousLevelOnField()==lvl
end

function Card.IsOriginalRank(c,rank)
	return c:HasRank() and c:GetOriginalRank()==rank
end
function Card.IsPreviousRankOnField(c,rank)
	return c:HasRank() and c:GetPreviousRankOnField()==rank
end

function Card.IsScale(c,...)
	for _,scale in ipairs({...}) do
		if c:GetScale()==scale then return true end
	end
	return false
end

function Card.IsNormalSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_NORMAL)
end
function Card.IsTributeSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_TRIBUTE)
end
function Card.IsFlipSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_FLIP)
end
function Card.IsGeminiSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_GEMINI)
end
function Card.IsSpecialSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_SPECIAL)
end
function Card.IsRitualSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_RITUAL)
end
function Card.IsFusionSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_FUSION)
end
function Card.IsSynchroSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_SYNCHRO)
end
function Card.IsXyzSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_XYZ)
end
function Card.IsPendulumSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_PENDULUM)
end
function Card.IsLinkSummoned(c)
	return c:IsSummonType(SUMMON_TYPE_LINK)
end

function Card.IsPreviousAttributeOnField(c,attr)
	return c:GetPreviousAttributeOnField()&attr>0
end
function Card.IsPreviousRaceOnField(c,race)
	return c:GetPreviousRaceOnField()&race>0
end
function Card.IsPreviousTypeOnField(c,card_type)
	return c:GetPreviousTypeOnField()&card_type>0
end
function Card.IsPreviousCodeOnField(c,...)
	local code1,code2=c:GetPreviousCodeOnField()
	local codes={...}
	for _,code in ipairs(codes) do
		if code1==code or code2==code then
			return true
		end
	end
	return false
end
function Card.IsPreviousSequence(c,seq)
	return c:GetPreviousSequence()==seq
end

function Card.IsOwner(c,player)
	return c:GetOwner()==player
end

function Card.IsBattlePosition(c,pos)
	return c:GetBattlePosition()==pos
end

function Card.HasCounter(c,counter)
	return c:GetCounter(counter)>0
end
function Card.HasEquipCard(c)
	return c:GetEquipCount()>0
end
function Card.IsCoLinked(c,count)
	count=count or 1
	return c:GetMutualLinkedGroupCount()>=count
end

function Card.IsDestination(c,dest)
	return c:GetDestination()==dest
end
function Card.IsLeaveFieldDest(c,dest)
	return c:GetLeaveFieldDest()==dest
end

function Card.IsFieldID(c,fid)
	return c:GetFieldID()==fid
end
function Card.IsRealFieldID(c,fid)
	return c:GetRealFieldID()==fid
end

--Returns true if the reason card of "c" is "rc"
function Card.IsReasonCard(rc,c)
	return c:GetReasonCard()==rc
end
function Card.IsReasonEffect(c,eff)
	return c:GetReasonEffect()==eff
end
function Card.IsReasonPlayer(c,player)
	return c:GetReasonPlayer()==player
end

local function setcodecondition(e)
	local c=e:GetHandler()
	local label=e:GetLabel()
	if label>0 and c:GetOriginalCodeRule()==label then
		return c:IsCode(c:GetOriginalCodeRule())
	else
		return true
	end
end

function Card.AddSetcodesRule(c,code,copyable,...)
	local prop=0
	if not copyable then prop=EFFECT_FLAG_UNCOPYABLE end
	local t={}
	for _,setcode in pairs({...}) do
		local e=Effect.CreateEffect(c)
		e:SetType(EFFECT_TYPE_SINGLE)
		e:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+prop)
		e:SetCode(EFFECT_ADD_SETCODE)
		e:SetValue(setcode)
		e:SetLabel(code)
		e:SetCondition(setcodecondition)
		c:RegisterEffect(e)
		table.insert(t,e)
	end
	return t
end

function Card.CheckAdjacent(c)
	local p=c:GetControler()
	local seq=c:GetSequence()
	if seq>4 then return false end
	return (seq>0 and Duel.CheckLocation(p,LOCATION_MZONE,seq-1))
		or (seq<4 and Duel.CheckLocation(p,LOCATION_MZONE,seq+1))
end

function Card.SelectAdjacent(c,sel_player)
	local seq=c:GetSequence()
	if seq>4 then return end
	local flag=0
	local targ_player=c:GetControler()
	if seq>0 and Duel.CheckLocation(targ_player,LOCATION_MZONE,seq-1) then flag=flag|(0x1<<seq-1) end
	if seq<4 and Duel.CheckLocation(targ_player,LOCATION_MZONE,seq+1) then flag=flag|(0x1<<seq+1) end
	if flag==0 then return end
	local sel_player=sel_player==nil and targ_player or sel_player
	local loc1=targ_player==sel_player and LOCATION_MZONE or 0
	local loc2=loc1==0 and LOCATION_MZONE or 0
	local shift=loc2*4
	Duel.Hint(HINT_SELECTMSG,sel_player,HINTMSG_TOZONE)
	local zone=(Duel.SelectDisableField(sel_player,1,loc1,loc2,~(flag<<shift)))>>shift
	Duel.Hint(HINT_ZONE,targ_player,zone)
	return math.log(zone,2)
end

function Card.MoveAdjacent(c,sel_player)
	local seq=c:GetSequence()
	if seq>4 then return end
	local flag=0
	local targ_player=c:GetControler()
	if seq>0 and Duel.CheckLocation(targ_player,LOCATION_MZONE,seq-1) then flag=flag|(0x1<<seq-1) end
	if seq<4 and Duel.CheckLocation(targ_player,LOCATION_MZONE,seq+1) then flag=flag|(0x1<<seq+1) end
	if flag==0 then return end
	local sel_player=sel_player==nil and targ_player or sel_player
	local loc1=targ_player==sel_player and LOCATION_MZONE or 0
	local loc2=loc1==0 and LOCATION_MZONE or 0
	local shift=loc2*4
	Duel.Hint(HINT_SELECTMSG,sel_player,HINTMSG_TOZONE)
	local zone=Duel.SelectDisableField(sel_player,1,loc1,loc2,~(flag<<shift))
	Duel.MoveSequence(c,math.log(zone>>shift,2))
end

function Card.IsColumn(c,seq,tp,loc)
	if not c:IsOnField() then return false end
	local cseq=c:GetSequence()
	local seq=seq
	local loc=loc or c:GetLocation()
	local tp=tp or c:GetControler()
	if c:IsLocation(LOCATION_MZONE) then
		if cseq==5 then cseq=1 end
		if cseq==6 then cseq=3 end
	else
		if cseq==6 then cseq=5 end
	end
	if loc==LOCATION_MZONE then
		if seq==5 then seq=1 end
		if seq==6 then seq=3 end
	else
		if seq==6 then seq=5 end
	end
	if c:IsControler(tp) then
		return cseq==seq
	else
		return cseq==4-seq
	end
end

function Card.UpdateAttack(c,amt,reset,rc,reset_count)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	reset_count=reset_count or 1
	local atk=c:GetAttack()
	--Increase or decrease its ATK by the given value
	local e1=Effect.CreateEffect(rc)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_ATTACK)
	e1:SetValue(amt)
	e1:SetReset(reset,reset_count)
	c:RegisterEffect(e1)
	return c:GetAttack()-atk
end

function Card.UpdateDefense(c,amt,reset,rc,reset_count)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	reset_count=reset_count or 1
	local def=c:GetDefense()
	--Increase or decrease its DEF by the given value
	local e1=Effect.CreateEffect(rc)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_UPDATE_DEFENSE)
	e1:SetValue(amt)
	e1:SetReset(reset,reset_count)
	c:RegisterEffect(e1)
	return c:GetDefense()-def
end

function Card.UpdateLevel(c,amt,reset,rc)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	local lv=c:GetLevel()
	if c:IsLevelBelow(2147483647) then
		if lv+amt<=0 then amt=-(lv-1) end --Unlike ATK, if amt is too much should reduce as much as possible
		local e1=Effect.CreateEffect(rc)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_LEVEL)
		e1:SetValue(amt)
		e1:SetReset(reset)
		c:RegisterEffect(e1)
		return c:GetLevel()-lv
	end
	return 0
end

function Card.UpdateRank(c,amt,reset,rc)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	local rk=c:GetRank()
	if c:IsRankBelow(2147483647) then
		if rk+amt<=0 then amt=-(rk-1) end --See Card.UpdateLevel
		local e1=Effect.CreateEffect(rc)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_RANK)
		e1:SetValue(amt)
		e1:SetReset(reset)
		c:RegisterEffect(e1)
		return c:GetRank()-rk
	end
	return 0
end

function Card.UpdateLink(c,amt,reset,rc)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	local lk=c:GetLink()
	if c:IsLinkBelow(2147483647) then
		if lk+amt<=0 then amt=-(lk-1) end --See Card.UpdateLevel
		local e1=Effect.CreateEffect(rc)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_LINK)
		e1:SetValue(amt)
		e1:SetReset(reset)
		c:RegisterEffect(e1)
		return c:GetLink()-lk
	end
	return 0
end

function Card.UpdateScale(c,amt,reset,rc)
	rc=rc or c
	local r=(c==rc) and RESETS_STANDARD_DISABLE or RESETS_STANDARD
	reset=reset or RESET_EVENT+r
	local scl=c:GetLeftScale()
	if scl then
		if scl+amt<=0 then amt = -(scl-1) end --See Card.UpdateLevel
		local e1=Effect.CreateEffect(rc)
		e1:SetType(EFFECT_TYPE_SINGLE)
		e1:SetCode(EFFECT_UPDATE_LSCALE)
		e1:SetValue(amt)
		e1:SetReset(reset)
		c:RegisterEffect(e1)
		local e2=e1:Clone()
		e2:SetCode(EFFECT_UPDATE_RSCALE)
		c:RegisterEffect(e2)
		return c:GetLeftScale()-scl
	end
	return 0
end

function Card.GetToBeLinkedZone(tc,c,tp,clink,emz)
	local zone=0
	local seq=tc:GetSequence()
	if tc:IsLocation(LOCATION_MZONE) and tc:IsControler(tp) then
		if c:IsLinkMarker(LINK_MARKER_LEFT) and seq < 4 and (not clink or tc:IsLinkMarker(LINK_MARKER_RIGHT)) then zone=zone|(1<<seq+1) end
		if c:IsLinkMarker(LINK_MARKER_RIGHT) and seq > 0 and seq <= 4 and (not clink or tc:IsLinkMarker(LINK_MARKER_LEFT)) then zone=zone|(1<<seq-1) end
		if c:IsLinkMarker(LINK_MARKER_TOP_RIGHT) and (seq == 5 or seq == 6) and (not clink or tc:IsLinkMarker(LINK_MARKER_BOTTOM_LEFT)) then zone=zone|(1<<2*(seq-5)) end
		if c:IsLinkMarker(LINK_MARKER_TOP) and (seq == 5 or seq == 6) and (not clink or tc:IsLinkMarker(LINK_MARKER_BOTTOM)) then zone=zone|(1<<2*(seq-5)+1) end
		if c:IsLinkMarker(LINK_MARKER_TOP_LEFT) and (seq == 5 or seq == 6) and (not clink or tc:IsLinkMarker(LINK_MARKER_BOTTOM_RIGHT)) then zone=zone|(1<<2*(seq-5)+2) end
		if emz and c:IsLinkMarker(LINK_MARKER_BOTTOM_LEFT) and (seq == 0 or seq == 2) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_RIGHT)) then zone=zone|(1<<5+seq/2) end
		if emz and c:IsLinkMarker(LINK_MARKER_BOTTOM) and (seq == 1 or seq == 3) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP)) then zone=zone|(1<<5+(seq-1)/2) end
		if emz and c:IsLinkMarker(LINK_MARKER_BOTTOM_RIGHT) and (seq == 2 or seq == 4) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_LEFT)) then zone=zone|(1<<5+(seq-2)/2) end
	elseif tc:IsLocation(LOCATION_MZONE) then
		if c:IsLinkMarker(LINK_MARKER_TOP_RIGHT) and (seq == 5 or seq == 6 or (emz and (seq == 0 or seq == 2))) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_RIGHT)) then
			if seq == 5 or seq == 6 then
				zone=zone|(1<<-2*(seq-5)+2)
			else
				zone=zone|(1<<-seq/2+6)
			end
		end
		if c:IsLinkMarker(LINK_MARKER_TOP) and (seq == 5 or seq == 6 or (emz and (seq == 1 or seq == 3))) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP)) then
			if seq == 5 or seq == 6 then
				zone=zone|(1<<-2*(seq-5)+3)
			else
				zone=zone|(1<<-(seq-1)/2+6)
			end
		end
		if c:IsLinkMarker(LINK_MARKER_TOP_LEFT) and (seq == 2 or seq == 4 or (emz and (seq == 2 or seq == 4))) and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_LEFT)) then
			if seq == 5 or seq == 6 then
				zone=zone|(1<<-2*(seq-5)+4)
			else
				zone=zone|(1<<-(seq-2)/2+6)
			end
		end
	elseif tc:IsLocation(LOCATION_SZONE) and tc:IsControler(tp) then
		if c:IsLinkMarker(LINK_MARKER_BOTTOM_LEFT) and seq < 4 and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_RIGHT)) then zone=zone|(1<<(seq+1)) end
		if c:IsLinkMarker(LINK_MARKER_BOTTOM) and seq <= 4 and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP)) then zone=zone|(1<<seq) end
		if c:IsLinkMarker(LINK_MARKER_BOTTOM_RIGHT) and seq > 0 and seq <= 4 and (not clink or tc:IsLinkMarker(LINK_MARKER_TOP_LEFT)) then zone=zone(1<<(seq-1)) end
	end
	return zone
end

function Card.GetScale(c)
	if not c:IsType(TYPE_PENDULUM) then return 0 end
	local sc=0
	if c:IsLocation(LOCATION_PZONE) then
		local seq=c:GetSequence()
		if seq==0 --mr4+ pzones
		or seq==1 --three columns field pzones
		or seq==6 --mr3 pzones
		then sc=c:GetLeftScale() else sc=c:GetRightScale() end
	else
		sc=c:GetLeftScale()
	end
	return sc
end

function Card.IsOddScale(c)
	if not c:IsType(TYPE_PENDULUM) then return false end
	return c:GetScale() % 2 ~= 0
end

function Card.IsEvenScale(c)
	if not c:IsType(TYPE_PENDULUM) then return false end
	return c:GetScale() % 2 == 0
end

function Card.CanSummonOrSet(...)
	return Card.IsSummonable(...) or Card.IsMSetable(...)
end

function Card.IsBattleDestroyed(c)
	return c:IsStatus(STATUS_BATTLE_DESTROYED) and c:IsReason(REASON_BATTLE)
end

function Card.IsInMainMZone(c,tp)
	return c:IsLocation(LOCATION_MMZONE) and (not tp or c:IsControler(tp))
end

function Card.IsInExtraMZone(c,tp)
	return c:IsLocation(LOCATION_EMZONE) and (not tp or c:IsControler(tp))
end

function Card.AnnounceAnotherAttribute(c,tp)
	local att=c:GetAttribute()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATTRIBUTE)
	return Duel.AnnounceAttribute(tp,1,att&(att-1)==0 and (~att&ATTRIBUTE_ALL) or ATTRIBUTE_ALL)
end

function Card.IsAttributeExcept(c,att,scard,sumtype,playerid)
	sumtype=sumtype==nil and 0 or sumtype
	playerid=playerid==nil and PLAYER_NONE or playerid
	local _att=c:GetAttribute(scard,sumtype,playerid)
	return (_att&att)~=_att
end

function Card.AnnounceAnotherRace(c,tp)
	local race=c:GetRace()
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RACE)
	return Duel.AnnounceRace(tp,1,race&(race-1)==0 and (~race&RACE_ALL) or RACE_ALL)
end

function Card.IsRaceExcept(c,race,scard,sumtype,playerid)
	sumtype=sumtype==nil and 0 or sumtype
	playerid=playerid==nil and PLAYER_NONE or playerid
	local _race=c:GetRace(scard,sumtype,playerid)
	return (_race&race)~=_race
end

--Checks whether the card is located at any of the sequences passed as arguments.
function Card.IsSequence(c,...)
	local arg={...}
	local seq=c:GetSequence()
	for _,v in ipairs(arg) do
		if seq==v then return true end
	end
	return false
end

--Checks wheter a card has a level or not
--For Links: false. For Xyzs: false, except if affected by  "EFFECT_RANK_LEVEL..." effects
--For Dark Synchros: true, because they have a negative level. For level 0: true, because 0 is a value
function Card.HasLevel(c)
	if c:IsMonster() then
		return c:GetType()&TYPE_LINK~=TYPE_LINK
			and (c:GetType()&TYPE_XYZ~=TYPE_XYZ and not (c:IsHasEffect(EFFECT_RANK_LEVEL) or c:IsHasEffect(EFFECT_RANK_LEVEL_S)))
			and not c:IsStatus(STATUS_NO_LEVEL)
	elseif c:IsOriginalType(TYPE_MONSTER) then
		return not (c:IsOriginalType(TYPE_XYZ+TYPE_LINK) or c:IsStatus(STATUS_NO_LEVEL))
	end
	return false
end
--Returns true if the card "c" has a Rank
function Card.HasRank(c)
	if c:IsMonster() then
		return c:IsType(TYPE_XYZ) or (c:HasLevel() and (c:IsHasEffect(EFFECT_LEVEL_RANK) or c:IsHasEffect(EFFECT_LEVEL_RANK_S)))
	elseif c:IsOriginalType(TYPE_MONSTER) then
		return c:IsOriginalType(TYPE_XYZ)
	end
	return false
end
--Returns true if the card "c" has DEF
function Card.HasDefense(c)
	if c:IsMonster() then
		return not (c:IsType(TYPE_LINK) or c:IsMaximumMode())
	elseif c:IsOriginalType(TYPE_MONSTER) then
		return not c:IsOriginalType(TYPE_LINK)
	end
	return false
end

--Returns true if the Card "c" has the flag effect with code "id"
function Card.HasFlagEffect(c,id,ct)
	return c:GetFlagEffect(id)>=(ct or 1)
end
--Returns true if the player "tp" has the flag effect with code "id"
function Duel.HasFlagEffect(tp,id,ct)
	return Duel.GetFlagEffect(tp,id)>=(ct or 1)
end

--Negates the effect of the selected card.
--Useful to reduce clutter with effects like "but its effects are negated".
function Card.NegateEffects(tc,c,reset,negates_cards,ct)
	if not reset then reset=RESET_EVENT|RESETS_STANDARD end
	reset=reset|(RESET_EVENT|RESETS_STANDARD)
	local trap_monster_chk=negates_cards and tc:IsType(TYPE_TRAPMONSTER)
	if trap_monster_chk then reset=reset&~(RESET_TOFIELD|RESET_LEAVE|RESET_TURN_SET) end
	if not ct then ct=1 end
	Duel.NegateRelatedChain(tc,RESET_TURN_SET)
	--Negate its effects
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetCode(EFFECT_DISABLE)
	e1:SetReset(reset,ct)
	tc:RegisterEffect(e1)
	local e2=e1:Clone()
	e2:SetCode(EFFECT_DISABLE_EFFECT)
	e2:SetValue(RESET_TURN_SET)
	tc:RegisterEffect(e2)
	if trap_monster_chk then
		local e3=e1:Clone()
		e3:SetCode(EFFECT_DISABLE_TRAPMONSTER)
		tc:RegisterEffect(e3)
	end
end

function Card.GetMetatable(c,currentCode)
	if currentCode then return _G["c" .. c:GetCode()] end
	return c.__index
end

function Duel.GetMetatable(code)
	return _G["c" .. code]
end

-- Load the target's card metatable in the duel, and makes so that
-- the current loaded one gets replaced by it.
-- This will basically make the script that called this function behave
-- like script loading for alt arts work
function Duel.LoadCardScriptAlias(code)
	for key in pairs(self_table) do
		if key~="__index" and key~="__tostring" then
			error("Duel.LoadCardScriptAlias must be called in an empty script context",2)
		end
	end
	local newtable=Duel.LoadCardScript(code)
	rawset(self_table,"__index",newtable)
	_G["c"..self_code] = newtable
end

function Duel.LoadCardScript(code)
	if type(code)=="number" then
		code="c"..code..".lua"
	elseif type(code)~="string" then
		error("Parameter 1 should be \"number\" or \"string\"",2)
	end
	local card=string.sub(code,0,string.len(code)-4)
	if not _G[card] then
		local oldtable,oldcode=GetID()
		_G[card] = {}
		self_table=_G[card]
		setmetatable(self_table, Card)
		rawset(self_table,"__index",self_table)
		self_table.__tostring=Debug.CardToStringWrapper
		self_code=tonumber(string.sub(card,2))
		Duel.LoadScript(code)
		self_table=oldtable
		self_code=oldcode
	end
	return _G[card]
end


function Effect.IsMonsterEffect(e)
	return e:IsActiveType(TYPE_MONSTER)
end

function Effect.IsSpellEffect(e)
	return e:IsActiveType(TYPE_SPELL)
end

function Effect.IsTrapEffect(e)
	return e:IsActiveType(TYPE_TRAP)
end

function Effect.IsSpellTrapEffect(e)
	return e:IsActiveType(TYPE_SPELL|TYPE_TRAP)
end

function Effect.IsGlobalEffect(e)
	return e:GetOwner():IsCode(0)
end


bit={}
function bit.band(a,b)
	return a&b
end
function bit.bor(a,b)
	return a|b
end
function bit.bxor(a,b)
	return a~b
end
function bit.lshift(a,b)
	return a<<b
end
function bit.rshift(a,b)
	return a>>b
end
function bit.bnot(a)
	return ~a
end

local function fieldargs(f,width)
	local w=width or 1
	assert(f>=0,"field cannot be negative")
	assert(w>0,"width must be positive")
	assert(f+w<=64,"trying to access non-existent bits")
	return f,~(-1<<w)
end

function bit.extract(r,field,width)
	local f,m=fieldargs(field,width)
	return (r>>f)&m
end

function bit.replace(r,v,field,width)
	local f,m=fieldargs(field,width)
	return (r&~(m<<f))|((v&m)<< f)
end

function Auxiliary.Stringid(code,id)
	return (code*16+id)&0xffffffff --our engine's numbering (build_bundle.py); EDOPro: (id&0xfffff)|code<<20
end

function Group.ForEach(g,f,...)
	for tc in aux.Next(g) do
		f(tc,...)
	end
end

function Auxiliary.Next(g)
	local first=true
	return	function()
				if first then first=false return g:GetFirst()
				else return g:GetNext() end
			end
end
Group.Iter=Auxiliary.Next

--used for Material Types Filter Bool (works for IsRace, IsAttribute, IsType)
function Auxiliary.FilterSummonCode(...)
	local params={...}
	return	function(c,scard,sumtype,tp)
				return c:IsSummonCode(scard,sumtype,tp,table.unpack(params))
			end
end

local function GetMulti(tab,key,...)
	if not key then return nil end
	return (tab[key]~=nil and tab[key]) or GetMulti(tab,...)
end
function Auxiliary.ParamsFromTable(tab,key,...)
	if key then
		local val
		if type(key)=="table" then
			val=GetMulti(tab,table.unpack(key))
		else
			val=tab[key]
		end
		if ... then
			return val,Auxiliary.ParamsFromTable(tab,...)
		else
			if key == "vaargs" and type(val)=="table" then
				return table.unpack(val)
			end
			return val
		end
	end
end
function aux.FunctionWithNamedArgs(f,...)
	local args={...}
	return function(tab,...)
		if type(tab)=="table" then
			return f(Auxiliary.ParamsFromTable(tab,table.unpack(args)))
		else
			return f(tab,...)
		end
	end
end
function Auxiliary.GetExtraMaterials(tp,mustg,sc,summon_type)
	local tg=Group.CreateGroup()
	mustg = mustg or Group.CreateGroup()
	local eff={Duel.GetPlayerEffect(tp,EFFECT_EXTRA_MATERIAL)}
	local t={}
	for _,te in ipairs(eff) do
		if te:CheckCountLimit(tp) then
			local eg=te:GetValue()(0,summon_type,te,tp,sc)-mustg
			eg:KeepAlive()
			tg=tg+eg
			local efun=te:GetOperation() or aux.TRUE
			table.insert(t,{eg,efun,te})
		end
	end
	return t,tg
end
function Auxiliary.CheckValidExtra(c,tp,sg,mg,lc,emt,filt)
	local res=false
	filt=filt or {}
	for _,ex in ipairs(emt) do
		if ex[1]:IsContains(c) and ex[2](c,ex[3],tp,sg,mg,lc,ex[1],0) then
			res=true
			table.insert(filt,ex)
		end
	end
	return res
end
function Auxiliary.DeleteExtraMaterialGroups(emt)
	for _,ex in ipairs(emt) do
		if ex[3]:GetValue() then
			ex[3]:GetValue()(2,nil,ex[3],ex[1])
		end
		ex[1]:DeleteGroup()
	end
end
function Auxiliary.GetMustBeMaterialGroup(tp,eg,sump,sc,g,r)
	--- eg all default materials, g - valid materials
	local eff={Duel.GetPlayerEffect(tp,EFFECT_MUST_BE_MATERIAL)}
	local sg=Group.CreateGroup()
	for _,te in ipairs(eff) do
		local val=type(te:GetValue())=='function' and te:GetValue()(te,eg,sump,sc,g) or te:GetValue()
		if val&r>0 then
			sg:AddCard(te:GetHandler())
		end
	end
	return sg
end

--for additional registers
Card.RegisterEffect=(function()
	local oldf=Card.RegisterEffect
	return function(c,e,forced,...)
		local reg_e=oldf(c,e,forced)
		if not reg_e or reg_e<=0 then return reg_e end
		local prop=EFFECT_FLAG_CANNOT_DISABLE|EFFECT_FLAG_IGNORE_IMMUNE|EFFECT_FLAG_SET_AVAILABLE
		if e:IsHasProperty(EFFECT_FLAG_UNCOPYABLE) then prop=prop|EFFECT_FLAG_UNCOPYABLE end
		local resetflag,resetcount=e:GetReset()
		for _,code in ipairs({...}) do
			local e2=Effect.CreateEffect(c)
			e2:SetType(EFFECT_TYPE_SINGLE)
			e2:SetProperty(prop,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
			e2:SetCode(code)
			e2:SetLabelObject(e)
			e2:SetLabel(c:GetOriginalCode())
			if resetflag and resetcount then
				e2:SetReset(resetflag,resetcount)
			elseif resetflag then
				e2:SetReset(resetflag)
			end
			c:RegisterEffect(e2)
		end
		return reg_e
	end
end)()

function Card.GetMarkedEffects(c,code)
	local effs={}
	for _,flag_eff in ipairs({c:GetOwnEffects()}) do
		if flag_eff:GetCode()==code and flag_eff:IsHasType(EFFECT_TYPE_SINGLE) then
			local eff=flag_eff:GetLabelObject()
			if eff then table.insert(effs,eff) end
		end
	end
	return effs
end

function Card.ListsCodeAsMaterial(c,...)
	if not c.material then return false end
	local codes={...}
	for _,code in ipairs(codes) do
		for _,mcode in ipairs(c.material) do
			if code==mcode then return true end
		end
	end
	return false
end
local function MatchSetcode(set_code,to_match)
	return (set_code&0xfff)==(to_match&0xfff) and (set_code&to_match)==set_code;
end
function Card.ListsArchetypeAsMaterial(c,...)
	if not c.material_setcode then return false end
	local setcodes={...}
	for _,setcode in ipairs(setcodes) do
		if type(c.material_setcode)=='table' then
			for _,v in ipairs(c.material_setcode) do
				if MatchSetcode(setcode,v) then return true end
			end
		else
			if MatchSetcode(setcode,c.material_setcode) then return true end
		end
	end
	return false
end
--Returns true if the Card "c" specifically lists any of the card IDs in "..."
function Card.ListsCode(c,...)
	if c.listed_names then
		local codes={...}
		for _,wanted in ipairs(codes) do
			for _,cardcode in ipairs(c.listed_names) do
				if wanted==cardcode then return true end
			end
		end
	elseif c.fit_monster then
		local codes={...}
		for _,wanted in ipairs(codes) do
			for _,listed in ipairs(c.fit_monster) do
				if wanted==listed then return true end
			end
		end
	end
	return false
end
--Returns true if the Card "c" specifically lists the name of a card that is part of an archetype in "..."
function Card.ListsCodeWithArchetype(c,...)
	if not c.listed_names then return false end
	local setcodes={...}
	for _,cardcode in ipairs(c.listed_names) do
		local match_setcodes={Duel.GetCardSetcodeFromCode(cardcode)}
		if #match_setcodes>0 then
			for _,setcode in ipairs(setcodes) do
				for _,to_match in ipairs(match_setcodes) do
					if MatchSetcode(setcode,to_match) then return true end
				end
			end
		end
	end
	return false
end
--Returns true if the Card "c" specifically lists any of the card types in "..."
function Card.ListsCardType(c,...)
	if not c.listed_card_types then return false end
	local card_types={...}
	for _,typ in ipairs(card_types) do
		for _,typp in ipairs(c.listed_card_types) do
			if (typ&typp)~=0 then return true end
		end
	end
	return false
end
--Returns true if the Card "c" lists any of the setcodes passed in "..."
function Card.ListsArchetype(c,...)
	if not c.listed_series then return false end
	local listed_archetypes={...}
	for _,wanted in ipairs(listed_archetypes) do
		for _,listed in ipairs(c.listed_series) do
			if wanted==listed then return true end
		end
	end
	return false
end
--"Can be negated" check for monsters
function Card.IsNegatableMonster(c)
	return c:IsFaceup() and not c:IsDisabled() and (not c:IsNonEffectMonster() or c:GetOriginalType()&TYPE_EFFECT~=0)
end
--"Can be negated" check for Spells/Traps
function Card.IsNegatableSpellTrap(c)
	return c:IsFaceup() and not c:IsDisabled() and c:IsSpellTrap()
end
--"Can be negated" check for cards
function Card.IsNegatable(c)
	return c:IsNegatableMonster() or c:IsNegatableSpellTrap()
end
--condition of EVENT_BATTLE_DESTROYING
function Auxiliary.bdcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:IsRelateToBattle()
end
--condition of EVENT_BATTLE_DESTROYING + opponent monster
function Auxiliary.bdocon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:IsRelateToBattle() and c:IsStatus(STATUS_OPPO_BATTLE)
end
--condition of EVENT_BATTLE_DESTROYING + to_grave
function Auxiliary.bdgcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local bc=c:GetBattleTarget()
	return c:IsRelateToBattle() and bc:IsLocation(LOCATION_GRAVE) and bc:IsMonster()
end
--condition of EVENT_BATTLE_DESTROYING + opponent monster + to_grave
function Auxiliary.bdogcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local bc=c:GetBattleTarget()
	return c:IsRelateToBattle() and c:IsStatus(STATUS_OPPO_BATTLE) and bc:IsLocation(LOCATION_GRAVE) and bc:IsMonster()
end
--condition of EVENT_TO_GRAVE + destroyed_by_opponent_from_field
function Auxiliary.dogcon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	return c:IsPreviousControler(tp) and c:IsReason(REASON_DESTROY) and rp==1-tp
end
--condition of "except the turn this card was sent to the Graveyard"
function Auxiliary.exccon(e)
	return Duel.GetTurnCount()~=e:GetHandler():GetTurnID() or e:GetHandler():IsReason(REASON_RETURN)
end
--flag effect for spell counter
function Auxiliary.chainreg(e,tp,eg,ep,ev,re,r,rp)
	if e:GetHandler():GetFlagEffect(1)==0 then
		e:GetHandler():RegisterFlagEffect(1,RESET_EVENT+RESETS_STANDARD-RESET_TURN_SET+RESET_CHAIN,0,1)
	end
end
--default filter for EFFECT_CANNOT_BE_BATTLE_TARGET
function Auxiliary.imval1(e,c)
	return not c:IsImmuneToEffect(e)
end
--default filter for EFFECT_CANNOT_BE_BATTLE_TARGET + opponent
function Auxiliary.imval2(e,c)
	return Auxiliary.imval1(e,c) and c:GetControler()~=e:GetHandlerPlayer()
end
--filter for EFFECT_CANNOT_BE_EFFECT_TARGET + opponent
function Auxiliary.tgoval(e,re,rp)
	return rp~=e:GetHandlerPlayer()
end
--filter for EFFECT_INDESTRUCTABLE_EFFECT + self
function Auxiliary.indsval(e,re,rp)
	return rp==e:GetHandlerPlayer()
end
--filter for EFFECT_INDESTRUCTABLE_EFFECT + opponent
function Auxiliary.indoval(e,re,rp)
	return rp==1-e:GetHandlerPlayer()
end
--filter for non-zero ATK monsters
function Card.HasNonZeroAttack(c)
	return c:IsFaceup() and c:GetAttack()>0
end
--filter for non-zero DEF monsters
function Card.HasNonZeroDefense(c)
	return c:IsFaceup() and c:GetDefense()>0
end
--flag effect for summon/sp_summon turn
function Auxiliary.sumreg(e,tp,eg,ep,ev,re,r,rp)
	local code=e:GetLabel()
	for tc in aux.Next(eg) do
		if tc:GetOriginalCode()==code then
			tc:RegisterFlagEffect(code,RESETS_STANDARD_PHASE_END,0,1)
		end
	end
end
function Auxiliary.sumlimit(sumtype)
	return function(e,se,sp,st)
		return (st&sumtype)==sumtype
	end
end
--sp_summon condition for fusion monster
function Auxiliary.fuslimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_FUSION)(e,se,sp,st)
end
--sp_summon condition for ritual monster
function Auxiliary.ritlimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_RITUAL)(e,se,sp,st)
end
--sp_summon condition for synchro monster
function Auxiliary.synlimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_SYNCHRO)(e,se,sp,st)
end
--sp_summon condition for xyz monster
function Auxiliary.xyzlimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_XYZ)(e,se,sp,st)
end
--sp_summon condition for pendulum monster
function Auxiliary.penlimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_PENDULUM)(e,se,sp,st)
end
--sp_summon condition for link monster
function Auxiliary.lnklimit(e,se,sp,st)
	return aux.sumlimit(SUMMON_TYPE_LINK)(e,se,sp,st)
end

--Registers a "Cannot be Normal Summoned" Summoning condition to card "c"
function Card.AddCannotBeNormalSummoned(c)
	--Cannot be Normal Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_SUMMON)
	c:RegisterEffect(e0)
	return e0
end

--Registers a "Cannot be Flip Summoned" Summoning condition to card "c"
function Card.AddCannotBeFlipSummoned(c)
	--Cannot be Flip Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_CANNOT_FLIP_SUMMON)
	c:RegisterEffect(e0)
	return e0
end

--Registers a "Cannot be Special Summoned" Summoning condition to card "c"
function Card.AddCannotBeSpecialSummoned(c)
	--Cannot be Special Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	c:RegisterEffect(e0)
	return e0
end

--Registers a "Must be X Summoned" Summoning condition to card "c"
Card.AddMustBeSpecialSummoned=Card.AddCannotBeSpecialSummoned

function Card.AddMustBeSpecialSummonedByCardEffect(c)
	--Must be Special Summoned by card effect
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return sum_eff:IsHasType(EFFECT_TYPE_ACTIONS) end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBeRitualSummoned(c)
	--Must be Ritual Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.ritlimit)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBeFusionSummoned(c)
	--Must be Fusion Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.fuslimit)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBeSynchroSummoned(c)
	--Must be Synchro Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.synlimit)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBeXyzSummoned(c)
	--Must be Xyz Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.xyzlimit)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBePendulumSummoned(c)
	--Must be Pendulum Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.penlimit)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustBeLinkSummoned(c)
	--Must be Link Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(aux.lnklimit)
	c:RegisterEffect(e0)
	return e0
end
--Registers a "Must first be X Summoned" Summoning condition to card "c"
function Card.AddMustFirstBeRitualSummoned(c)
	--Must first be Ritual Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return e:GetHandler():IsStatus(STATUS_PROC_COMPLETE) or (sum_type&SUMMON_TYPE_RITUAL)==SUMMON_TYPE_RITUAL end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustFirstBeFusionSummoned(c)
	--Must first be Fusion Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return not e:GetHandler():IsLocation(LOCATION_EXTRA) or (sum_type&SUMMON_TYPE_FUSION)==SUMMON_TYPE_FUSION end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustFirstBeSynchroSummoned(c)
	--Must first be Synchro Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return not e:GetHandler():IsLocation(LOCATION_EXTRA) or (sum_type&SUMMON_TYPE_SYNCHRO)==SUMMON_TYPE_SYNCHRO end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustFirstBeXyzSummoned(c)
	--Must first be Xyz Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return not e:GetHandler():IsLocation(LOCATION_EXTRA) or (sum_type&SUMMON_TYPE_XYZ)==SUMMON_TYPE_XYZ end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustFirstBePendulumSummoned(c)
	--Must first be Pendulum Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return e:GetHandler():IsStatus(STATUS_PROC_COMPLETE) or (sum_type&SUMMON_TYPE_PENDULUM)==SUMMON_TYPE_PENDULUM end)
	c:RegisterEffect(e0)
	return e0
end
function Card.AddMustFirstBeLinkSummoned(c)
	--Must first be Link Summoned
	local e0=Effect.CreateEffect(c)
	e0:SetType(EFFECT_TYPE_SINGLE)
	e0:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	e0:SetCode(EFFECT_SPSUMMON_CONDITION)
	e0:SetValue(function(e,sum_eff,sum_p,sum_type) return not e:GetHandler():IsLocation(LOCATION_EXTRA) or (sum_type&SUMMON_TYPE_LINK)==SUMMON_TYPE_LINK end)
	c:RegisterEffect(e0)
	return e0
end

--value for EFFECT_CANNOT_BE_MATERIAL
function Auxiliary.cannotmatfilter(val1,...)
	local allowed=val1
	if type(val1)~="table" then allowed={val1,...} end
	local tot=0
	for _,val in pairs(allowed) do
		tot = tot|val
	end
	return function(e,c,sumtype,tp)
		local sum=tot&sumtype
		for _,val in pairs(allowed) do
			if sum==val then return true end
		end
		return false
	end
end
--effects inflicting damage to tp
function Auxiliary.damcon1(e,tp,eg,ep,ev,re,r,rp)
	local e1=Duel.IsPlayerAffectedByEffect(tp,EFFECT_REVERSE_DAMAGE)
	local e2=Duel.IsPlayerAffectedByEffect(tp,EFFECT_REVERSE_RECOVER)
	local rd=e1 and not e2
	local rr=not e1 and e2
	local ex,cg,ct,cp,cv=Duel.GetOperationInfo(ev,CATEGORY_DAMAGE)
	if ex and (cp==tp or cp==PLAYER_ALL) and not rd and not Duel.IsPlayerAffectedByEffect(tp,EFFECT_NO_EFFECT_DAMAGE) then
		return true
	end
	ex,cg,ct,cp,cv=Duel.GetOperationInfo(ev,CATEGORY_RECOVER)
	return ex and (cp==tp or cp==PLAYER_ALL) and rr and not Duel.IsPlayerAffectedByEffect(tp,EFFECT_NO_EFFECT_DAMAGE)
end

function Auxiliary.BeginPuzzle()
	local e1=Effect.GlobalEffect()
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_TURN_END)
	e1:SetCountLimit(1)
	e1:SetOperation(Auxiliary.PuzzleOp)
	Duel.RegisterEffect(e1,0)
	local e2=Effect.GlobalEffect()
	e2:SetType(EFFECT_TYPE_FIELD)
	e2:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e2:SetCode(EFFECT_SKIP_DP)
	e2:SetTargetRange(1,0)
	Duel.RegisterEffect(e2,0)
	local e3=Effect.GlobalEffect()
	e3:SetType(EFFECT_TYPE_FIELD)
	e3:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	e3:SetCode(EFFECT_SKIP_SP)
	e3:SetTargetRange(1,0)
	Duel.RegisterEffect(e3,0)
end
function Auxiliary.PuzzleOp(e,tp)
	Duel.SetLP(0,0)
end

function Auxiliary.StatChangeDamageStepCondition()
	return not (Duel.IsPhase(PHASE_DAMAGE) and Duel.IsDamageCalculated())
end

--Functions for commonly used costs:
Cost={}

local cost_tables={}

function Cost.SelfBanish(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToRemoveAsCost() end
	Duel.Remove(c,POS_FACEUP,REASON_COST)
end

function Cost.SelfTribute(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsReleasable() end
	Duel.Release(c,REASON_COST)
end

cost_tables.self_tograve={}
function Cost.SelfToGrave(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToGraveAsCost() end
	Duel.SendtoGrave(c,REASON_COST)
end
cost_tables.self_tograve[Cost.SelfToGrave]=true

function Cost.SelfToHand(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToHandAsCost() end
	Duel.SendtoHand(c,nil,REASON_COST)
end

function Cost.SelfToDeck(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToDeckAsCost() end
	Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_COST)
end

function Cost.SelfToExtra(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsAbleToExtraAsCost() end
	Duel.SendtoDeck(c,nil,SEQ_DECKSHUFFLE,REASON_COST)
end

function Cost.SelfReveal(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return not c:IsPublic() end
	Duel.ConfirmCards(1-tp,c)
end

cost_tables.self_discard={}
function Cost.SelfDiscard(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsDiscardable() end
	Duel.SendtoGrave(c,REASON_DISCARD|REASON_COST)
end
cost_tables.self_discard[Cost.SelfDiscard]=true

function Cost.SelfDiscardToGrave(e,tp,eg,ep,ev,re,r,rp,chk)
	local c=e:GetHandler()
	if chk==0 then return c:IsDiscardable() and c:IsAbleToGraveAsCost() end
	Duel.SendtoGrave(c,REASON_DISCARD|REASON_COST)
end
cost_tables.self_tograve[Cost.SelfDiscardToGrave]=true
cost_tables.self_discard[Cost.SelfDiscardToGrave]=true

--Aliases for historical reasons:
Cost.SelfRelease=Cost.SelfTribute
Auxiliary.bfgcost=Cost.SelfBanish

function Cost.RemoveCounterFromSelf(counter_type,count)
	return function(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return c:IsCanRemoveCounter(tp,counter_type,count,REASON_COST) end
		c:RemoveCounter(tp,counter_type,count,REASON_COST)
	end
end

function Cost.RemoveCounterFromField(counter_type,count)
	return function(e,tp,eg,ep,ev,re,r,rp,chk)
		if chk==0 then return Duel.IsCanRemoveCounter(tp,1,0,counter_type,count,REASON_COST) end
		Duel.RemoveCounter(tp,1,0,counter_type,count,REASON_COST)
	end
end

cost_tables.self_changepos={}
function Cost.SelfChangePosition(position)
	local function cost_func(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return c:IsCanChangePosition() and not c:IsPosition(position) and (position&POS_FACEDOWN==0 or c:IsCanTurnSet()) end
		local fd_chk=c:IsPosition(POS_FACEDOWN) and position&POS_FACEUP>0
		Duel.ChangePosition(c,position)
		if fd_chk then c:SetStatus(STATUS_EFFECT_ENABLED,true) end
	end
	cost_tables.self_changepos[cost_func]=true
	return cost_func
end

function Cost.HintSelectedEffect(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	Duel.Hint(HINT_OPSELECTED,1-tp,e:GetDescription())
end

function Cost.Discard(filter,other,min,max,op)
	local min_type=type(min)
	local max_type=type(max)

	local function filter_final(c,e,tp)
		return (not filter or filter(c,e,tp)) and c:IsDiscardable()
	end

	local function cost_func(e,tp,eg,ep,ev,re,r,rp,chk)
		local min_count=(min_type=="function" and min(e,tp))
			or (min==nil and 1)
			or min
		local max_count=(max_type=="function" and max(e,tp))
			or (max==nil and min_count)
			or max
		local exclude=other and e:GetHandler() or nil
		if chk==0 then return min_count>0 and max_count>=min_count
			and Duel.IsExistingMatchingCard(filter_final,tp,LOCATION_HAND,0,min_count,exclude,e,tp) end
		Duel.DiscardHand(tp,filter_final,min_count,max_count,REASON_COST|REASON_DISCARD,exclude,e,tp)
		local cd=e:GetChainData()
		cd.cost_discarded_cards=Duel.GetOperatedGroup()
		if op then
			op(e,tp,cd.cost_discarded_cards)
		end
	end
	return cost_func
end

function Cost.Reveal(filter,other,min,max,op,location)
	local min_type=type(min)
	local max_type=type(max)
	location=location or LOCATION_HAND

	local function filter_final(c,e,tp)
		return (not filter or filter(c,e,tp)) and not c:IsPublic()
	end

	local function cost_func(e,tp,eg,ep,ev,re,r,rp,chk)
		local min_count=(min_type=="function" and min(e,tp))
			or (min==nil and 1)
			or min
		local max_count=(max_type=="function" and max(e,tp))
			or (max==nil and min_count)
			or max
		local exclude=other and e:GetHandler() or nil
		if chk==0 then return min_count>0 and max_count>=min_count
			and Duel.IsExistingMatchingCard(filter_final,tp,location,0,min_count,exclude,e,tp) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_CONFIRM)
		local g=Duel.SelectMatchingCard(tp,filter_final,tp,location,0,min_count,max_count,exclude,e,tp)
		Duel.ConfirmCards(1-tp,g)
		if g:IsExists(Card.IsLocation,1,nil,LOCATION_HAND) then Duel.ShuffleHand(tp) end
		if g:IsExists(Card.IsLocation,1,nil,LOCATION_DECK) then Duel.ShuffleDeck(tp) end
		if g:IsExists(Card.IsLocation,1,nil,LOCATION_EXTRA) then Duel.ShuffleExtra(tp) end
		if op then op(e,tp,g) end
	end
	return cost_func
end

cost_tables.detach={}
function Cost.DetachFromSelf(min,max,op)
	max=max or min

	local min_type=type(min)
	local max_type=type(max)

	do --Perform some sanity checks, simplifies debugging
		local op_type=type(op)
		if min_type~="number" and min_type~="function" then
			error("Parameter 1 should be an Integer|function",2)
		end
		if max_type~="number" and max_type~="function" then
			error("Parameter 2 should be Integer|function",2)
		end
		if op_type~="nil" and op_type~="function" then
			error("Parameter 3 should be nil|function",2)
		end
	end

	local function cost_func(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		local min_count=min_type=="function" and min(e,tp) or min
		local max_count=max_type=="function" and max(e,tp) or max
		if chk==0 then return min_count>0 and max_count>=min_count and c:CheckRemoveOverlayCard(tp,min_count,REASON_COST) end
		if c:RemoveOverlayCard(tp,min_count,max_count,REASON_COST)>0 then
			local cd=e:GetChainData()
			cd.cost_detached_materials=Duel.GetOperatedGroup()
			if op then
				op(e,cd.cost_detached_materials)
			end
		end
	end

	cost_tables.detach[cost_func]=true
	return cost_func
end

function Cost.DetachChoiceFromSelf(choices,op)
	local choices_type=type(choices)

	do --Perform some sanity checks, simplifies debugging
		if choices_type~="table" and choices_type~="function" then
			error("Parameter 1 should be table|function",2)
		end
		local op_type=type(op)
		if op_type~="nil" and op_type~="function" then
			error("Parameter 2 should be nil|function",2)
		end
	end

	local function cost_func(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		local final_choices={}
		for _,ct in ipairs(choices_type=="function" and choices(e,tp) or choices) do
			if c:CheckRemoveOverlayCard(tp,ct,REASON_COST) then
				table.insert(final_choices,ct)
			end
		end
		if chk==0 then return #final_choices>0 end
		local amt=final_choices[1]
		if #final_choices>1 then
			--Duel.Hint(HINT_SELECTMSG,tp,) --needs global string
			amt=Duel.AnnounceNumber(tp,final_choices)
		end
		if c:RemoveOverlayCard(tp,amt,amt,REASON_COST)>0 then
			local cd=e:GetChainData()
			cd.cost_detached_materials=Duel.GetOperatedGroup()
			if op then
				op(e,cd.cost_detached_materials)
			end
		end
	end

	cost_tables.detach[cost_func]=true
	return cost_func
end

--check for cards that can stay on the field, but not always
function Auxiliary.RemainFieldCost(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	local c=e:GetHandler()
	local cid=Duel.GetChainInfo(0,CHAININFO_CHAIN_ID)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_REMAIN_FIELD)
	e1:SetProperty(EFFECT_FLAG_OATH)
	e1:SetReset(RESET_CHAIN)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetCode(EVENT_CHAIN_DISABLED)
	e2:SetOperation(Auxiliary.RemainFieldDisabled)
	e2:SetLabel(cid)
	e2:SetReset(RESET_CHAIN)
	Duel.RegisterEffect(e2,tp)
end

cost_tables.remain_field={}
function Auxiliary.RemainFieldDisabled(e,tp,eg,ep,ev,re,r,rp)
	local cid=Duel.GetChainInfo(ev,CHAININFO_CHAIN_ID)
	if cid~=e:GetLabel() then return end
	if e:GetOwner():IsLocation(LOCATION_ONFIELD) then
		e:GetOwner():CancelToGrave(false)
	end
end
cost_tables.remain_field[aux.RemainFieldCost]=true

local function cost_table_check(key)
	return function(eff) return cost_tables[key][eff:GetCost()] end
end

Effect.HasSelfToGraveCost        = cost_table_check("self_tograve")
Effect.HasSelfDiscardCost        = cost_table_check("self_discard")
Effect.HasDetachCost             = cost_table_check("detach")
Effect.HasSelfChangePositionCost = cost_table_check("self_changepos")
Effect.HasRemainFieldCost        = cost_table_check("remain_field")

--Default cost for "You can pay X LP;"
function Cost.PayLP(lp_value,pay_until)
	if not pay_until then
		if lp_value>=1 then
			--Pay X LP, where X is any number equal to or higher than 1
			return function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then return Duel.CheckLPCost(tp,lp_value) end
				Duel.PayLPCost(tp,lp_value)
				e:GetChainData().cost_lp_paid=lp_value
			end
		else
			--Pay a fraction of your LP (half, one third, etc)
			return function(e,tp,eg,ep,ev,re,r,rp,chk)
				if chk==0 then return true end
				local cost_lp_paid=math.floor(Duel.GetLP(tp)*lp_value)
				Duel.PayLPCost(tp,cost_lp_paid)
				e:GetChainData().cost_lp_paid=cost_lp_paid
			end
		end
	else
		--Pay LP so that you have X left
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			local pay_lp_value=math.floor(Duel.GetLP(tp)-lp_value)
			if chk==0 then return pay_lp_value>0 and Duel.CheckLPCost(tp,pay_lp_value) end
			Duel.PayLPCost(tp,pay_lp_value)
			e:GetChainData().cost_lp_paid=pay_lp_value
		end
	end
end

local function use_limit_cost(reset,soft)
	return function(flag,ct)
		ct=ct or 1
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			local c=e:GetHandler()
			if chk==0 then return (soft and not c:HasFlagEffect(flag,ct)) or (not soft and not Duel.HasFlagEffect(tp,flag,ct)) end
			if soft then
				c:RegisterFlagEffect(flag,RESET_EVENT|RESETS_STANDARD|reset,0,1)
			else
				Duel.RegisterFlagEffect(tp,flag,reset,0,1)
			end
		end
	end
end

Cost.SoftUseLimitPerChain=use_limit_cost(RESET_CHAIN,true)
Cost.SoftUseLimitPerBattle=use_limit_cost(RESET_PHASE|PHASE_DAMAGE,true)

Cost.HardUseLimitPerChain=use_limit_cost(RESET_CHAIN)
Cost.HardUseLimitPerBattle=use_limit_cost(RESET_PHASE|PHASE_DAMAGE)

--since the ct defaults to one, the "once per chain" variants can be aliases
Cost.SoftOncePerChain=Cost.SoftUseLimitPerChain
Cost.SoftOncePerBattle=Cost.SoftUseLimitPerBattle
Cost.HardOncePerChain=Cost.HardUseLimitPerChain
Cost.HardOncePerBattle=Cost.HardUseLimitPerBattle

function Cost.AND(...)
	local fns={...}

	local function full_cost(e,tp,eg,ep,ev,re,r,rp,chk)
		--when checking, stop at the first falsy value
		if chk==0 then
			for _,fn in ipairs(fns) do
				if not fn(e,tp,eg,ep,ev,re,r,rp,0) then return false end
			end
			return true
		end
		--when executing, stop if a function returns 'false' specifically
		for _,fn in ipairs(fns) do
			if fn(e,tp,eg,ep,ev,re,r,rp,1)==false then
				return false
			end
		end
	end

	for _,t in pairs(cost_tables) do
		for _,fn in ipairs(fns) do
			if t[fn] then t[full_cost]=true end
		end
	end

	return full_cost
end

function Cost.Choice(...)
    --{ { cost_function, desc, additional_check } }
    local choices={...}

    local function full_cost(e,tp,eg,ep,ev,re,r,rp,chk)
        local ops={}
        local has_choice=false
        for _,choice in ipairs(choices) do
            local fn,desc,additional_check=table.unpack(choice)
            local check=fn(e,tp,eg,ep,ev,re,r,rp,0) and (not additional_check or additional_check(e,tp,eg,ep,ev,re,r,rp,0))
            table.insert(ops,{check,desc})
            has_choice=has_choice or check
        end

        if chk==0 then return has_choice end

        local cd=e:GetChainData()
        cd.cost_choice=Duel.SelectEffect(tp,table.unpack(ops))
        choices[cd.cost_choice][1](e,tp,eg,ep,ev,re,r,rp,1)
    end

	for _,t in pairs(cost_tables) do
		t[full_cost]=true
		for _,choice in ipairs(choices) do
			local fn=choice[1]
			if not t[fn] then t[full_cost]=false end
		end
	end

    return full_cost
end

local function check_cost_replace_effect(eff,extracon,e,tp,...)
	if not eff:CheckCountLimit(tp) then return false end
	local val=eff:GetValue()
	return val==1 or (type(val)=="function" and val(eff,extracon,e,tp,...))
end

local function select_cost_replace_effect(tp,effs)
	if #effs==1 then return effs[1] end
	local desctable={}
	for _,_eff in ipairs(effs) do
		table.insert(desctable,_eff:GetDescription())
	end
	local op=Duel.SelectOption(tp,false,table.unpack(desctable))
	return effs[op+1]
end

--if this function returns nil, then the base cost should be used
local function get_cost_replace_effect_to_apply(base_chk,extracon,e,tp,...)
	local effs={}
	for _,eff in ipairs({Duel.GetPlayerEffect(tp,EFFECT_COST_REPLACE)}) do
		if check_cost_replace_effect(eff,extracon,e,tp,...) then table.insert(effs,eff) end
	end

	if #effs==0 then return end

	if #effs==1 then
		if base_chk and not Duel.SelectEffectYesNo(tp,effs[1]:GetHandler()) then return end
		return effs[1]
	end

	local effs_per_card={}
	local eff_handlers=Group.CreateGroup()
	for _,eff in ipairs(effs) do
		local ec=eff:GetHandler()
		eff_handlers:AddCard(ec)
		if not effs_per_card[ec] then effs_per_card[ec]={} end
		table.insert(effs_per_card[ec],eff)
	end

	if #eff_handlers==1 then
		if base_chk and not Duel.SelectEffectYesNo(tp,eff_handlers:GetFirst()) then return end
		return select_cost_replace_effect(tp,effs)
	end

	local g=nil
	while true do
		if base_chk and not Duel.SelectYesNo(tp,98) then return end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RESOLVEEFFECT)
		g=eff_handlers:Select(tp,1,1,base_chk,nil)
		if g and #g>0 then
			return select_cost_replace_effect(tp,effs_per_card[g:GetFirst()])
		end
	end
end

function Cost.Replaceable(base,extracon)
	extracon=extracon or aux.TRUE

	return function(e,tp,eg,ep,ev,re,r,rp,chk)
		local base_chk=base(e,tp,eg,ep,ev,re,r,rp,0)

		if chk==0 then
			if base_chk then return true end
			for _,eff in ipairs({Duel.GetPlayerEffect(tp,EFFECT_COST_REPLACE)}) do
				if check_cost_replace_effect(eff,extracon,e,tp,eg,ep,ev,re,r,rp,chk) then return true end
			end
			return false
		end

		local eff=get_cost_replace_effect_to_apply(base_chk,extracon,e,tp,eg,ep,ev,re,r,rp,chk)
		if not eff then return base(e,tp,eg,ep,ev,re,r,rp,1) end

		Duel.Hint(HINT_CARD,0,eff:GetHandler():GetOriginalCode())
		local operation=eff:GetOperation()
		if not operation then return eff:UseCountLimit(tp) end
		local res={operation(eff,extracon,e,tp,eg,ep,ev,re,r,rp,chk)}
		eff:UseCountLimit(tp)
		return table.unpack(res)
	end
end

--temporary alias, to be moved to deprecated aliases
Auxiliary.CostWithReplace=Cost.Replaceable

function Card.EquipByEffectLimit(e,c)
	if e:GetOwner()~=c then return false end
	local eff={c:GetCardEffect(89785779+EFFECT_EQUIP_LIMIT)}
	for _,te in ipairs(eff) do
		if te==e:GetLabelObject() then return true end
	end
	return false
end
--register for "Equip to this card by its effect"
function Card.EquipByEffectAndLimitRegister(c,e,tp,tc,code,mustbefaceup)
	local up=false or mustbefaceup
	if not Duel.Equip(tp,tc,c,up) then return false end
	--Add Equip limit
	if code then
		tc:RegisterFlagEffect(code,RESET_EVENT+RESETS_STANDARD,0,0)
	end
	local te=e:GetLabelObject()
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetProperty(EFFECT_FLAG_OWNER_RELATE)
	e1:SetCode(EFFECT_EQUIP_LIMIT)
	e1:SetReset(RESET_EVENT+RESETS_STANDARD)
	e1:SetValue(Card.EquipByEffectLimit)
	e1:SetLabelObject(te)
	tc:RegisterEffect(e1)
	return true
end

--add a anounce digit by digit
function Auxiliary.ComposeNumberDigitByDigit(tp,min,max)
	if min>max then min,max=max,min end
	local mindc=#tostring(min)
	local maxdc=#tostring(max)
	local dbdmin={}
	local dbdmax={}
	local mi=maxdc-1
	local aux=min
	for i=1,maxdc do
		dbdmin[i]=aux//(10^mi)
		aux=aux%(10^mi)
		mi=mi-1
	end
	aux=max
	mi=maxdc-1
	for i=1,maxdc do
		dbdmax[i]=aux//(10^mi)
		aux=aux%(10^mi)
		mi=mi-1
	end
	local chku=true
	local chkl=true
	local dbd={}
	mi=maxdc-1
	for i=1,maxdc do
		local maxval=9
		local minval=0
		if chku and i>1 and dbd[i-1]<dbdmax[i-1] then
			chku=false
		end
		if chkl and i>1 and dbd[i-1]>dbdmin[i-1] then
			chkl=false
		end
		if chku then
			maxval=dbdmax[i]
		end
		if chkl then
			minval=dbdmin[i]
		end
		local r={}
		local j=1
		for k=minval,maxval do
			r[j]=k
			j=j+1
		end
		dbd[i]=Duel.AnnounceNumber(tp,table.unpack(r))
		mi=mi-1
	end
	local number=0
	mi=maxdc-1
	for i=1,maxdc do
		number=number+dbd[i]*10^mi
		mi=mi-1
	end
	return number
end

function Group.GetLinkedZone(g,tp)
	return g:GetBitwiseOr(Card.GetLinkedZone,tp)
end

function Group.GetToBeLinkedZone(g,c,tp,clink,emz)
	return g:GetBitwiseOr(Card.GetToBeLinkedZone,c,tp,clink,emz)
end

function Duel.AnnounceAnotherAttribute(g,tp)
	local att=g:GetBitwiseOr(Card.GetAttribute)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATTRIBUTE)
	return Duel.AnnounceAttribute(tp,1,att&(att-1)==0 and (~att&ATTRIBUTE_ALL) or ATTRIBUTE_ALL)
end

function Duel.AnnounceAnotherRace(g,tp)
	local race=g:GetBitwiseOr(Card.GetRace)
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_RACE)
	return Duel.AnnounceRace(tp,1,race&(race-1)==0 and (~race&RACE_ALL) or RACE_ALL)
end

function Auxiliary.ResetEffects(g,eff)
	for c in aux.Next(g) do
		local effs={c:GetCardEffect(eff)}
		for _,v in ipairs(effs) do
			v:Reset()
		end
	end
end

--utility entry for SelectUnselect loops
--returns bool if chk==0, returns Group if chk==1
function Auxiliary.SelectUnselectLoop(c,sg,mg,e,tp,minc,maxc,rescon)
	local res=not rescon
	if #sg>=maxc then return false end
	sg:AddCard(c)
	if rescon then
		local stop
		res,stop=rescon(sg,e,tp,mg,c)
		if stop then
			sg:RemoveCard(c)
			return false
		end
	end
	if #sg<minc then
		res=mg:IsExists(Auxiliary.SelectUnselectLoop,1,sg,sg,mg,e,tp,minc,maxc,rescon)
	elseif #sg<maxc and not res then
		res=mg:IsExists(Auxiliary.SelectUnselectLoop,1,sg,sg,mg,e,tp,minc,maxc,rescon)
	end
	sg:RemoveCard(c)
	return res
end
function Auxiliary.SelectUnselectGroup(g,e,tp,minc,maxc,rescon,chk,seltp,hintmsg,finishcon,breakcon,cancelable)
	local minc=minc or 1
	local maxc=maxc or #g
	if chk==0 then
		if #g<minc then return false end
		local eg=g:Clone()
		for c in g:Iter() do
			if Auxiliary.SelectUnselectLoop(c,Group.CreateGroup(),eg,e,tp,minc,maxc,rescon) then return true end
			eg:RemoveCard(c)
		end
		return false
	end
	local hintmsg=hintmsg or 0
	local sg=Group.CreateGroup()
	while true do
		local finishable = #sg>=minc and (not finishcon or (finishcon(sg,e,tp,g)))
		local mg=g:Filter(Auxiliary.SelectUnselectLoop,sg,sg,g,e,tp,minc,maxc,rescon)
		if (breakcon and breakcon(sg,e,tp,mg)) or #mg<=0 or #sg>=maxc then break end
		Duel.Hint(HINT_SELECTMSG,seltp,hintmsg)
		local tc=mg:SelectUnselect(sg,seltp,finishable,finishable or (cancelable and #sg==0),minc,maxc)
		if not tc then break end
		if sg:IsContains(tc) then
			sg:RemoveCard(tc)
		else
			sg:AddCard(tc)
		end
	end
	return sg
end
--check for Free Monster Zones
function Auxiliary.ChkfMMZ(sumcount)
	return	function(sg,e,tp,mg)
				return Duel.GetMZoneCount(tp,sg)>=sumcount
			end
end

--autocheck for Summoning a Group containing Extra Deck/non-Extra Deck monsters to avoid zone issues
function Auxiliary.MainAndExtraSpSummonLoop(func,sumtype,sump,targetp,nocheck,nolimit,pos,mmz,emz)
	return	function(e,tp,eg,ep,ev,re,r,rp,sg)
				local pos=pos or POS_FACEUP
				local summonp=math.abs(sump-tp)
				local targettp=math.abs(targetp-tp)
				if Duel.GetMasterRule()>=4 then
					local cardtable={}
					local cc=sg:GetFirst()
					while cc do
						table.insert(cardtable,cc)
						cc=sg:GetNext()
					end
					local cardtableclone={table.unpack(cardtable)}
					local mmz=mmz
					if not mmz then
						mmz=0
						for i=0,4 do
							if Duel.GetLocationCount(targettp,LOCATION_MZONE,targettp,LOCATION_REASON_TOFIELD,0x1<<i)>0 then
								mmz=mmz|(0x1<<i)
							end
						end
					end
					if mmz<=0 then return false end
					local emz=emz
					if not emz then
						emz=Duel.GetLinkedZone(tp)
						if Duel.CheckLocation(targettp,LOCATION_MZONE,5) then
							emz=emz|0x20
						end
						if Duel.CheckLocation(targettp,LOCATION_MZONE,6) then
							emz=emz|0x40
						end
					end
					for _,tc in ipairs(cardtableclone) do
						table.remove(cardtable,1)
						local zone=Auxiliary.MainAndExtraGetSummonZones(tc,mmz,emz,e,sumtype,summonp,targettp,nocheck,nolimit,pos,table.unpack(cardtable))
						if zone==0 then return false end
						if not Duel.SpecialSummonStep(tc,sumtype,summonp,targettp,nocheck,nolimit,pos,zone) then return false end
						emz=emz&~(0x1<<tc:GetSequence())
						mmz=mmz&~(0x1<<tc:GetSequence())
						if func then
							func(e,tp,eg,ep,ev,re,r,rp,tc)
						end
					end
					Duel.SpecialSummonComplete()
					return true,sg
				else
					local mmz=mmz
					if not mmz then
						mmz=0x1f
					end
					local emz=emz
					if not emz then
						emz=0x1f
					end
					local tc=sg:GetFirst()
					while tc do
						local zone=tc:IsLocation(LOCATION_EXTRA) and emz or mmz
						if not Duel.SpecialSummonStep(tc,sumtype,summonp,targettp,nocheck,nolimit,pos,zone) then return false end
						if func then
							func(e,tp,eg,ep,ev,re,r,rp,tc)
						end
						tc=sg:GetNext()
					end
					Duel.SpecialSummonComplete()
					return true,sg
				end
			end
end
function Auxiliary.MainAndExtraGetSummonZones(c,mmz,emz,e,sumtype,sump,targetp,nocheck,nolimit,pos,nc,...)
	local zones=0
	if c:IsLocation(LOCATION_EXTRA) then
		for i=0,6 do
			local zone=0x1<<i
			if emz&zone==zone and c:IsCanBeSpecialSummoned(e,sumtype,sump,nocheck,nolimit,pos,targetp,zone)
				and Auxiliary.MainAndExtraZoneCheckBool(nc,mmz&~zone,emz&~zone,e,sumtype,sump,targetp,nocheck,nolimit,pos,...) then
				zones=zones|zone
			end
		end
	else
		for i=0,4 do
			local zone=0x1<<i
			if mmz&zone==zone and c:IsCanBeSpecialSummoned(e,sumtype,sump,nocheck,nolimit,pos,targetp,zone)
				and Auxiliary.MainAndExtraZoneCheckBool(nc,mmz&~zone,emz&~zone,e,sumtype,sump,targetp,nocheck,nolimit,pos,...) then
				zones=zones|zone
			end
		end
	end
	return zones
end
function Auxiliary.MainAndExtraZoneCheckBool(c,mmz,emz,e,sumtype,sump,targetp,nocheck,nolimit,pos,nc,...)
	if not c then return true end
	if c:IsLocation(LOCATION_EXTRA) then
		for i=0,6 do
			local zone=0x1<<i
			if emz&zone==zone and c:IsCanBeSpecialSummoned(e,sumtype,sump,nocheck,nolimit,pos,targetp,zone)
				and Auxiliary.MainAndExtraZoneCheckBool(nc,mmz&~zone,emz&~zone,e,sumtype,sump,targetp,nocheck,nolimit,pos,...) then
				return true
			end
		end
	else
		for i=0,4 do
			local zone=0x1<<i
			if mmz&zone==zone and c:IsCanBeSpecialSummoned(e,sumtype,sump,nocheck,nolimit,pos,targetp,zone)
				and Auxiliary.MainAndExtraZoneCheckBool(nc,mmz&~zone,emz&~zone,e,sumtype,sump,targetp,nocheck,nolimit,pos,...) then
				return true
			end
		end
	end
	return false
end
--condition for effects that make the monster change its current sequence
function Auxiliary.seqmovcon(e,tp,eg,ep,ev,re,r,rp)
	return e:GetHandler():CheckAdjacent()
end
--operation for effects that make the monster change its current sequence
--where the new sequence is choosen during resolution
function Auxiliary.seqmovop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsRelateToEffect(e) or c:IsControler(1-tp) then return end
	c:MoveAdjacent()
end
--target for effects that make the monster change its current sequence
--where the new sequence is choosen at target time
function Auxiliary.seqmovtg(e,tp,eg,ep,ev,re,r,rp,chk)
	if chk==0 then return true end
	e:SetLabel(e:GetHandler():SelectAdjacent())
end
--operation for effects that make the monster change its current sequence
--where the new sequence is choosen at target time
function Auxiliary.seqmovtgop(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	local seq=e:GetLabel()
	if not c:IsRelateToEffect(e) or c:IsControler(1-tp) or not Duel.CheckLocation(tp,LOCATION_MZONE,seq) then return end
	Duel.MoveSequence(c,seq)
end


function Duel.MoveToDeckTop(obj)
	local typ=type(obj)
	if typ=="Group" then
		for c in aux.Next(obj:Filter(Card.IsLocation,nil,LOCATION_DECK)) do
			Duel.MoveSequence(c,SEQ_DECKTOP)
		end
	elseif typ=="Card" then
		if obj:IsLocation(LOCATION_DECK) then
			Duel.MoveSequence(obj,SEQ_DECKTOP)
		end
	else
		error("Parameter 1 should be \"Card\" or \"Group\"",2)
	end
end

function Duel.MoveToDeckBottom(obj,tp)
	local typ=type(obj)
	if typ=="number" then
		if type(tp)~="number" then
			error("Parameter 2 should be \"number\"",2)
		end
		for i=1,obj do
			local mg=Duel.GetDecktopGroup(tp,1)
			Duel.MoveSequence(mg:GetFirst(),SEQ_DECKBOTTOM)
		end
	elseif typ=="Group" then
		for c in aux.Next(obj:Filter(Card.IsLocation,nil,LOCATION_DECK)) do
			Duel.MoveSequence(c,SEQ_DECKBOTTOM)
		end
	elseif typ=="Card" then
		if obj:IsLocation(LOCATION_DECK) then
			Duel.MoveSequence(obj,SEQ_DECKBOTTOM)
		end
	else
		error("Parameter 1 should be \"Card\" or \"Group\" or \"number\"",2)
	end
end

function Duel.GetTargetCards(e)
	local tg=Duel.GetChainInfo(0,CHAININFO_TARGET_CARDS)
	return tg and tg:Filter(Card.IsRelateToEffect,nil,e) or nil
end

--for zone checking (zone is the zone, tp is referencial player)
function Auxiliary.IsZone(c,zone,tp)
	local rzone = c:IsControler(tp) and (1 <<c:GetSequence()) or (1 << (16+c:GetSequence()))
	if c:IsSequence(5,6) then
		rzone = rzone | (c:IsControler(tp) and (1 << (16 + 11 - c:GetSequence())) or (1 << (11 - c:GetSequence())))
	end
	return (rzone & zone) > 0
end

--Helpers to print hints for attribute-related cards such as Cynet Codec
function Auxiliary.BitSplit(v)
	local res={}
	local i=0
	while 2^i<=v do
		local p=2^i
		if v & p~=0 then
			table.insert(res,p)
		end
		i=i+1
	end
	return pairs(res)
end

function Auxiliary.GetAttributeStrings(v)
	local t = {
		[ATTRIBUTE_EARTH] = 1010,
		[ATTRIBUTE_WATER] = 1011,
		[ATTRIBUTE_FIRE] = 1012,
		[ATTRIBUTE_WIND] = 1013,
		[ATTRIBUTE_LIGHT] = 1014,
		[ATTRIBUTE_DARK] = 1015,
		[ATTRIBUTE_DIVINE] = 1016
	}
	local res={}
	local ct=0
	for _,att in Auxiliary.BitSplit(v) do
		if t[att] then
			table.insert(res,t[att])
			ct=ct+1
		end
	end
	return pairs(res)
end

function Auxiliary.GetRaceStrings(v)
	local t = {
		[RACE_WARRIOR] = 1020,
		[RACE_SPELLCASTER] = 1021,
		[RACE_FAIRY] = 1022,
		[RACE_FIEND] = 1023,
		[RACE_ZOMBIE] = 1024,
		[RACE_MACHINE] = 1025,
		[RACE_AQUA] = 1026,
		[RACE_PYRO] = 1027,
		[RACE_ROCK] = 1028,
		[RACE_WINGEDBEAST] = 1029,
		[RACE_PLANT] = 1030,
		[RACE_INSECT] = 1031,
		[RACE_THUNDER] = 1032,
		[RACE_DRAGON] = 1033,
		[RACE_BEAST] = 1034,
		[RACE_BEASTWARRIOR] = 1035,
		[RACE_DINOSAUR] = 1036,
		[RACE_FISH] = 1037,
		[RACE_SEASERPENT] = 1038,
		[RACE_REPTILE] = 1039,
		[RACE_PSYCHIC] = 1040,
		[RACE_DIVINE] = 1041,
		[RACE_CREATORGOD] = 1042,
		[RACE_WYRM] = 1043,
		[RACE_CYBERSE] = 1044,
		[RACE_ILLUSION] = 1045
	}
	local res={}
	local ct=0
	for _,att in Auxiliary.BitSplit(v) do
		if t[att] then
			table.insert(res,t[att])
			ct=ct+1
		end
	end
	return pairs(res)
end

function Auxiliary.GetCoinEffectHintString(coin)
	if coin==COIN_HEADS then
		return 62
	elseif coin==COIN_TAILS then
		return 63
	end
end
function Auxiliary.GetCoinCountFromEv(ev)
	return ev&0xff
end
function Auxiliary.GetCoinHeadsFromEv(ev)
	return (ev>>8)&0xff
end
function Auxiliary.GetCoinTailsFromEv(ev)
	return (ev>>16)&0xff
end
function Auxiliary.GetDiceCountSelfFromEv(ev)
	return ev&0xffff
end
function Auxiliary.GetDiceCountOppoFromEv(ev)
	return (ev>>16)&0xffff
end

--Returns the zones, on the specified player's field, pointed by the specified number of Link markers. Includes Extra Monster Zones.
function Duel.GetZoneWithLinkedCount(count,tp)
	local g = Duel.GetMatchingGroup(Card.IsType,tp,LOCATION_MZONE,LOCATION_MZONE,nil,TYPE_LINK)
	local zones = {}
	local z = {0x1,0x2,0x4,0x8,0x10,0x20,0x40}
	for _,zone in ipairs(z) do
		local ct = 0
		for tc in aux.Next(g) do
			if (zone&tc:GetLinkedZone(tp))~= 0 then
				ct = ct + 1
			end
		end
		zones[zone] = ct
	end
	local rzone = 0
	for i,ct in pairs(zones) do
		if ct >= count then
			rzone = rzone | i
		end
	end
	return rzone
end
--Checks whether a card (c) has an effect that mentions a certain type of counter
--This includes adding, removing, gaining ATK/DEF per counter, etc.
function Card.ListsCounter(c,counter_type)
	if c.counter_list then
		for _,ccounter in ipairs(c.counter_list) do
			if counter_type==ccounter then return true end
		end
	elseif c.counter_place_list then
		--if it places counters, it always lists them
		for _,ccounter in ipairs(c.counter_place_list) do
			if counter_type==ccounter then return true end
		end
	end
	return false
end
--Checks whether a card (c) has an effect that places a certain type of counter
function Card.PlacesCounter(c,counter_type)
	if not c.counter_place_list then return false end
	for _,ccounter in ipairs(c.counter_place_list) do
		if counter_type==ccounter then return true end
	end
	return false
end

--Checks for cards with different properties (to be used with Aux.SelectUnselectGroup)
function Auxiliary.dpcheck(fun)
	return function(sg,e,tp,mg)
		local c1=sg:GetClassCount(fun)
		local c2=#sg
		return c1==c2,c1~=c2
	end
end
--Checks for cards with different names (to be used with Aux.SelectUnselectGroup)
Auxiliary.dncheck=Auxiliary.dpcheck(Card.GetCode)

--Shortcut for functions that also check whether a card is face-up
function Auxiliary.FaceupFilter(f,...)
	local params={...}
	return 	function(target)
				return target:IsFaceup() and f(target,table.unpack(params))
			end
end
--Filter for "If a [filter] monster is Special Summoned to a zone this card points to"
--Includes non-trivial handling of self-destructing Burning Abyss monsters
function Auxiliary.zptgroup(eg,filter,c,tp)
	local fil=eg:Filter(function(cc)return not filter or filter(cc,tp) end,nil)
	return (fil&c:GetLinkedGroup()) + eg:Filter(Auxiliary.zptfilter,nil,c)
end
function Auxiliary.zptgroupcon(eg,filter,c,tp)
	local fil=eg:Filter(function(cc)return not filter or filter(cc,tp) end,nil)
	return #(fil&c:GetLinkedGroup())>0 or eg:IsExists(Auxiliary.zptfilter,1,nil,c)
end
function Auxiliary.zptfilter(c,ec)
	return not c:IsLocation(LOCATION_MZONE) and (ec:GetLinkedZone(c:GetPreviousControler())&(1<<c:GetPreviousSequence()))~=0
end
--Condition for "If a [filter] monster is Special Summoned to a zone this card points to"
--Includes non-trivial handling of self-destructing Burning Abyss monsters
--Passes tp so you can check control
function Auxiliary.zptcon(filter)
	return function(e,tp,eg,ep,ev,re,r,rp)
		return Auxiliary.zptgroupcon(eg,filter,e:GetHandler(),tp)
	end
end
--function to check if all the cards in a group have a common property
function Group.CheckSameProperty(g,f,...)
	local prop=nil
	for tc in aux.Next(g) do
		prop = prop and (prop&f(tc,...)) or f(tc,...)
		if prop==0 then return false,0 end
	end
	return prop~=0, prop
end
local function checkrecbin(c,g,val,f,...)
	local prop=f(c,...)&(~val)
	if prop==0 then return false end
	local i=1
	while i<=prop do
		if prop&i~=0 then
			if #g<2 or g:IsExists(checkrecbin,1,c,g-c,val|i,f,...) then return true end
		end
		i=i<<1
	end
	return false
end
--function to check if every card in a group has at least a different property from the others
--with a function that stores the properties in binary form
function Group.CheckDifferentPropertyBinary(g,f,...)
	if #g<2 then return true end
	return g:IsExists(checkrecbin,1,nil,g,0,f,...)
end
local function checkrec(c,g,t,f,...)
	for _,prop in ipairs({f(c,...)}) do
		if not t[prop] then
			t[prop]=true
			if #g<2 or g:IsExists(checkrec,1,c,g-c,t,f,...) then return true end
			t[prop]=nil
		end
	end
	return false
end
--function to check if every card in a group has at least a different property from the others
--with a function that stores the properties in multiple returns form
function Group.CheckDifferentProperty(g,f,...)
	if #g<2 then return true end
	return g:IsExists(checkrec,1,nil,g,{},f,...)
end
function Auxiliary.PropertyTableFilter(f,...)
	local cachetab={}
	local truthtable={}
	for _,elem in pairs({...}) do
		truthtable[elem]=true
	end
	return function(c,...)
		if not cachetab[c] then
			cachetab[c]={}
			for _,val in pairs({f(c,...)}) do
				if truthtable[val] then
					table.insert(cachetab[c],val)
				end
			end
		end
		return table.unpack(cachetab[c])
	end
end
function Duel.AskEveryone(stringid)
	local count0 = Duel.GetPlayersCount(0)
	local count1 = Duel.GetPlayersCount(1)
	--check if people want to duel
	local stop=not Duel.SelectYesNo(0,stringid)
	if not stop then
		for i=2,count0 do
			Duel.TagSwap(0)
			stop=stop or not Duel.SelectYesNo(0,stringid)
		end
		Duel.TagSwap(0)
	end
	if not stop then
			stop=not Duel.SelectYesNo(1,stringid)
			if not stop then
			for i=2,count1 do
				Duel.TagSwap(1)
				stop=stop or not Duel.SelectYesNo(1,stringid)
			end
			Duel.TagSwap(1)
		end
	end
	return not stop
end

function Duel.AskAny(stringid)
	local count0 = Duel.GetPlayersCount(0)
	local count1 = Duel.GetPlayersCount(1)
	--check if people want to duel
	local ok=Duel.SelectYesNo(0,stringid)
	if not ok then
		for i=2,count0 do
			Duel.TagSwap(0)
			ok=ok or Duel.SelectYesNo(0,stringid)
		end
		Duel.TagSwap(0)
	end
	if not ok then
			ok=Duel.SelectYesNo(1,stringid)
			if not ok then
			for i=2,count1 do
				Duel.TagSwap(1)
				ok=ok or Duel.SelectYesNo(1,stringid)
			end
			Duel.TagSwap(1)
		end
	end
	return ok
end

--Functions to automate consistent start-of-duel activations for Duel Modes like Speed Duel, Sealed Duel
function Auxiliary.EnableExtraRules(c,card,init,...)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_ADJUST)
	e1:SetProperty(EFFECT_FLAG_UNCOPYABLE+EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetOperation(Auxiliary.EnableExtraRulesOperation(card,init,...))
	Duel.RegisterEffect(e1,0)
end
function Auxiliary.EnableExtraRulesOperation(card,init,...)
	local arg = {...}
	return function(e,tp,eg,ep,ev,re,r,rp)
		local c = e:GetOwner()
		local p = c:GetControler()
		Duel.DisableShuffleCheck()
		Duel.SendtoDeck(c,nil,-2,REASON_RULE)
		local ct = Duel.GetMatchingGroupCount(nil,p,LOCATION_HAND+LOCATION_DECK,0,c)
		if (Duel.IsDuelType(DUEL_MODE_SPEED) and ct < 20 or ct < 40) and Duel.SelectYesNo(1-p, aux.Stringid(4014,5)) then
			Duel.Win(1-p,0x55)
		end
		if c:IsPreviousLocation(LOCATION_HAND) then Duel.Draw(p, 1, REASON_RULE) end
		if not card.global_active_check then
			Duel.ConfirmCards(1-p, c)
			if Duel.SelectYesNo(p,aux.Stringid(4014,6)) and Duel.SelectYesNo(1-p,aux.Stringid(4014,6)) then
				Duel.Hint(HINT_CARD,tp,c:GetCode())
				Duel.Hint(HINT_OPSELECTED,tp,aux.Stringid(4014,7))
				Duel.Hint(HINT_OPSELECTED,1-tp,aux.Stringid(4014,7))
				init(c,table.unpack(arg))
			else
				Duel.Hint(HINT_OPSELECTED,tp,aux.Stringid(4014,8))
				Duel.Hint(HINT_OPSELECTED,1-tp,aux.Stringid(4014,8))
			end
			card.global_active_check = true
		end
		e:Reset()
	end
end
--[[
Function to perform "Either add it to the hand or do X"
-card: affected card or group of cards to be moved;
-player: player performing the operation
-check: condition for the secondary action, if not provided the default action is "Send it to the GY";
oper: secondary action;
str: string to be used in the secondary option
]]
function Auxiliary.ToHandOrElse(card,player,check,oper,str,...)
	if card then
		if not check then check=Card.IsAbleToGrave end
		if not oper then oper=aux.thoeSend end
		if not str then str=574 end
		local b1,b2=true,true
		if type(card)=="Group" then
			for ctg in aux.Next(card) do
				if not ctg:IsAbleToHand() then
					b1=false
				end
				if not check(ctg,...) then
					b2=false
				end
			end
		else
			b1=card:IsAbleToHand()
			b2=check(card,...)
		end
		local opt
		if b1 and b2 then
			opt=Duel.SelectOption(player,573,str)
		elseif b1 then
			opt=Duel.SelectOption(player,573)
		else
			opt=Duel.SelectOption(player,str)+1
		end
		if opt==0 then
			local res=Duel.SendtoHand(card,nil,REASON_EFFECT)
			if res>0 then
				local og=Duel.GetOperatedGroup():Filter(Card.IsPreviousLocation,nil,LOCATION_DECK)
				if #og>0 then
					Duel.ConfirmCards(1-player,og)
				end
			end
			return res
		else
			return oper(card,...)
		end
	end
end
function Auxiliary.thoeSend(card)
	return Duel.SendtoGrave(card,REASON_EFFECT)
end

--Helper function to use with cards that normal summon or set a monster
function Duel.SummonOrSet(tp,...)
	local s1=Card.IsSummonable(...)
	local s2=Card.IsMSetable(...)
	if (s1 and s2 and Duel.SelectPosition(tp,(...),POS_FACEUP_ATTACK+POS_FACEDOWN_DEFENSE)==POS_FACEUP_ATTACK) or not s2 then
		Duel.Summon(tp,...)
	else
		Duel.MSet(tp,...)
	end
end
--[[
Function to simplify registering EFFECT_FLAG_CLIENT_HINT to players
-card: card that creates the hintmsg;
-property: additional properties like EFFECT_FLAG_OATH
-tp: the player registering the effect;
-player1,player2: the players to whom the hint is registered
-str: the string called;
-reset: additional resets, other than RESET_PHASE+PHASE_END
]]
function Auxiliary.RegisterClientHint(card,property,tp,player1,player2,str,reset,ct)
	if not card then return end
	property=property or 0
	reset=reset or 0
	local eff=Effect.CreateEffect(card)
	eff:SetProperty(EFFECT_FLAG_PLAYER_TARGET+EFFECT_FLAG_CLIENT_HINT|property)
	eff:SetTargetRange(player1,player2)
	if str then
		eff:SetDescription(str)
	else
		eff:SetDescription(aux.Stringid(card:GetOriginalCode(),1))
	end
	eff:SetReset(RESET_PHASE+PHASE_END|reset,ct or 1)
	Duel.RegisterEffect(eff,tp)
	return eff
end
function Auxiliary.FieldSummonProcTg(fun1,fun2)
	return function(e,tp,eg,ep,ev,re,r,rp,chk,c,...)
		if not c then
			return not fun1 or fun1(e,tp)
		end
		return not fun2 or fun2(e,tp,eg,ep,ev,re,r,rp,chk,c,...)
	end
end
function Auxiliary.AddValuesReset(resetfunc)
	if not Auxiliary.ToResetFuncTable then
		Auxiliary.ToResetFuncTable = {resetfunc}
		local ge=Effect.GlobalEffect()
		ge:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
		ge:SetCode(EVENT_TURN_END)
		ge:SetCountLimit(1)
		ge:SetCondition(Auxiliary.ValuesReset)
		Duel.RegisterEffect(ge,0)
	else
		table.insert(Auxiliary.ToResetFuncTable,resetfunc)
	end
end
function Auxiliary.ValuesReset()
	for _,v in pairs(Auxiliary.ToResetFuncTable) do
		v()
	end
	return false
end
function Auxiliary.GlobalCheck(s,func)
	if not s.global_check then
		s.global_check=true
		func()
	end
end
function Auxiliary.HarmonizingMagFilter(c,e,f)
	return f and not f(e,c)
end
function Duel.PlaceFieldSpell(c,tp,target_p)
	if not target_p then target_p=tp end
	local fc=Duel.GetFieldCard(target_p,LOCATION_FZONE,0)
	if Duel.IsDuelType(DUEL_1_FIELD) then
		if fc then Duel.Destroy(fc,REASON_RULE) end
	else
		if fc and Duel.SendtoGrave(fc,REASON_RULE)==0 then
			Duel.SendtoGrave(c,REASON_RULE)
			return false
		end
	end
	Duel.BreakEffect()
	local res=Duel.MoveToField(c,tp,target_p,LOCATION_FZONE,POS_FACEUP,true)
	if res and Duel.IsDuelType(DUEL_1_FIELD) then
		fc=Duel.GetFieldCard(1-target_p,LOCATION_FZONE,0)
		if fc and Duel.Destroy(fc,REASON_RULE)==0 then
			Duel.SendtoGrave(c,REASON_RULE)
			return false
		end
	end
	return res
end
function Duel.ActivateFieldSpell(c,e,tp,eg,ep,ev,re,r,rp,target_p)
	if not target_p then target_p=tp end
	if c and Duel.PlaceFieldSpell(c,tp,target_p) then
		local te=c:GetActivateEffect()
		te:UseCountLimit(tp,1,true)
		local tep=c:GetControler()
		local cost=te:GetCost()
		if cost then cost(te,tep,eg,ep,ev,re,r,rp,1) end
		Duel.RaiseEvent(c,4179255,te,0,tp,target_p,Duel.GetCurrentChain())
		return true
	end
	return false
end

function Duel.GoatConfirm(tp,loc)
	local dg,hg=Duel.GetFieldGroup(tp,loc&(LOCATION_HAND|LOCATION_DECK),0):Split(Card.IsLocation,nil,LOCATION_DECK)
	Duel.ConfirmCards(tp,dg)
	Duel.ConfirmCards(1-tp,hg)
	if #hg>0 then
		Duel.ShuffleHand(tp)
	end
	if #dg>0 then
		Duel.ShuffleDeck(tp)
	end
end

function Auxiliary.ChangeBattleDamage(player,value)
	return function(e,damp)
				if player==0 then
					if e:GetOwnerPlayer()==damp then
						return value
					else
						return -1
					end
				elseif player==1 then
					if e:GetOwnerPlayer()==1-damp then
						return value
					else
						return -1
					end
				end
		end
end
--Helper function to choose 1 among possible effects
--In input it takes tables of the form of {condition,stringid}
--and makes the player choose among the strings whose conditions are met
--it returns the index of the choosen element starting from 1, nil if none was selected
function Duel.SelectEffect(tp,...)
	local eff,sel={},{}
	for i,val in ipairs({...}) do
		if val[1] then
			table.insert(eff,val[2])
			table.insert(sel,i)
		end
	end
	if #eff==0 then return nil end
	return sel[Duel.SelectOption(tp,table.unpack(eff))+1]
end

--Makes the player call a coin and then toss a coin
--returns true if the player guessed right, false if he didn't
function Duel.CallCoin(tp)
	return Duel.AnnounceCoin(tp)==Duel.TossCoin(tp,1)
end

--Return the number of COIN_HEADS among the passed values
function Duel.CountHeads(result,...)
	if not ... then return (result==COIN_HEADS and 1 or 0) end
	return (result==COIN_HEADS and 1 or 0) + Duel.CountHeads(...)
end

--Return the number of COIN_TAILS among the passed values
function Duel.CountTails(result,...)
	if not ... then return (result==COIN_TAILS and 1 or 0) end
	return (result==COIN_TAILS and 1 or 0) + Duel.CountTails(...)
end

function Duel.CheckPendulumZones(player)
	return Duel.CheckLocation(player,LOCATION_PZONE,0) or Duel.CheckLocation(player,LOCATION_PZONE,1)
end

--[[
Returns the zone values (bitfield mask) of the Main Monster Zones on the field of "target_player"
that are pointed to by any Link Cards, which match the "by_filter" function/filter, in the locations "player_location"
and "oppo_location", from the perspective of "player".

- The first parameter, "player", is mandatory, all other parameters are optional, to use the default value of a parameter just pass it as nil.
- The filter by default checks that the card is face-up and is a Link Card, any additional check (e.g. archetype) is added onto that.
- Both locations default to LOCATION_MZONE if not provided since most cards care about zones that any Link Monster points to, if you want to
include Link Spells then use LOCATION_ONFIELD, or LOCATION_SZONE to exclude Link Monsters and check for Link Spells only.
- The second location defaults to the first one if not provided, if you want to not count a side of the field then you need to specifically pass 0 for that location.
- "target_player" defaults to "player" if not provided.
- Any additional parameters that "by_filter" might need can be passed to this function as "..." after "target_player".
--]]
local function link_card_filter(c,f,...)
	return c:IsFaceup() and c:IsType(TYPE_LINK) and (not f or f(c,...))
end
function Auxiliary.GetMMZonesPointedTo(player,by_filter,player_location,oppo_location,target_player,...)
	local loc1=player_location==nil and LOCATION_MZONE or player_location
	local loc2=oppo_location==nil and loc1 or oppo_location
	target_player=target_player==nil and player or target_player
	return Duel.GetMatchingGroup(link_card_filter,player,loc1,loc2,nil,by_filter,...):GetLinkedZone(target_player)&ZONES_MMZ
end

--[[
	Performs an operation to a card(s) each time a given phase is entered.
	Returns the effect that would perform the operation, or nil if no card/group or an empty group is passed.

		Card|Group card_or_group: the cards that will be affected
		int phase: the phase when `oper` will be applied to the banished cards
		int flag: a unique integer to be registered as a flag on the affected cards
		Effect e: the effect performing the banishment
		int tp: the player performing the banishment, and will later perform `oper`
		function oper: a function with the signature (ag,e,tp,eg,ep,ev,re,r,rp)
			where `ag` is the group of affected cards
		function|nil cond: an additional condition function with the signature (ag,e,tp,eg,ep,ev,re,r,rp).
			`ag` is already checked if it's not empty.
		int|nil reset: the reset value. If not passed, the reset will be `RESET_PHASE+phase`.
		int|nil reset_count: how many times the reset value must happen.
			If not passed, the count will be 1.
		int|nil hint: a string to show on the affected cards
		int|nil effect_desc: a string to be used as the description of the delayed effect (useful when the same effect registers multiple different delayed effects)
--]]
local delayed_operation_id=0
function Auxiliary.DelayedOperation(card_or_group,phase,flag,e,tp,oper,cond,reset,reset_count,hint,effect_desc)
	local g=(type(card_or_group)=="Group" and card_or_group or Group.FromCards(card_or_group))
	if #g==0 then return end

	reset=reset or (RESET_PHASE|phase)
	reset_count=reset_count or 1

	delayed_operation_id=delayed_operation_id+1
	local fid=delayed_operation_id

	local function agfilter(c,lbl) return c:GetFlagEffectLabel(flag)==lbl end
	local function get_affected_group(e) return e:GetLabelObject():Filter(agfilter,nil,e:GetLabel()) end

	--Apply operation
	local c=e:GetHandler()
	local e1=Effect.CreateEffect(c)
	if effect_desc then e1:SetDescription(effect_desc) end
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	e1:SetCode(EVENT_PHASE|phase)
	e1:SetReset(reset,reset_count)
	e1:SetCountLimit(1)
	e1:SetLabel(fid)
	e1:SetLabelObject(g)
	e1:SetCondition(function(e,...)
		local ag=get_affected_group(e)
		return #ag>0 and (not cond or cond(ag,e,...))
	end)
	e1:SetOperation(function(e,...)
		if oper then oper(get_affected_group(e),e,...) end
	end)
	Duel.RegisterEffect(e1,tp)

	--Flag cards
	local flagprop=hint and EFFECT_FLAG_CLIENT_HINT or 0
	local function flagcond() return not e1:IsDeleted() end
	for tc in g:Iter() do
		tc:RegisterFlagEffect(flag,RESET_EVENT+RESETS_STANDARD,flagprop,1,fid,hint):SetCondition(flagcond)
	end

	return e1
end

--[[
	Banishes card(s) and performs an operation to them in a given phase (usually return them to their current location).
	Returns the effect that would perform the operation if a card is successfully banished, otherwise returns nil.

		Card|Group card_or_group: the cards to banish
		int|nil pos: the cards' position when banished. `nil` will use their current position
		int reason: the reason for banishing
		int phase: the phase when `oper` will be applied to the banished cards
		int flag: a unique integer to be registered as a flag on the affected cards
		Effect e: the effect performing the banishment
		int tp: the player performing the banishment, and will later perform `oper`
		function oper: a function with the signature (rg,e,tp,eg,ep,ev,re,r,rp)
			where `rg` is the group of cards that can be returned
		function|nil cond: an additional condition function with the signature (rg,e,tp,eg,ep,ev,re,r,rp).
			`rg` is already checked if it's not empty
		int|nil reset: the reset value. If not passed, the reset will be `RESET_PHASE+phase`.
		int|nil reset_count: how many times the reset value must happen.
			If not passed, the count will be 1.
		int|nil hint: a string to show on the affected cards
		int|nil effect_desc: a string to be used as the description of the delayed effect (useful when the same effect registers multiple different delayed effects)
--]]
function Auxiliary.RemoveUntil(card_or_group,pos,reason,phase,flag,e,tp,oper,cond,reset,reset_count,hint,effect_desc)
	local g=(type(card_or_group)=="Group" and card_or_group or Group.FromCards(card_or_group))
	if #g>0 and Duel.Remove(g,pos,reason|REASON_TEMPORARY)>0 and #g:Match(Card.IsLocation,nil,LOCATION_REMOVED)>0 then
		local re=aux.DelayedOperation(g,phase,flag,e,tp,oper,cond,reset,reset_count,hint,effect_desc)
		g:ForEach(Card.SetReasonEffect,re)
		return re
	end
end

local function select_field_return_cards(p,g)
	if #g==0 then return end
	local ft=Duel.GetLocationCount(p,LOCATION_MZONE)
	if ft>0 and #g>ft then
		Duel.Hint(HINT_SELECTMSG,p,HINTMSG_TOFIELD)
		local tg=g:Select(p,ft,ft,nil)
		for tc in tg:Iter() do
			Duel.ReturnToField(tc)
		end
		g:Sub(tg)
	end
	for tc in g:Iter() do
		Duel.ReturnToField(tc)
	end
end

--[[
	An operation function to be used with `aux.RemoveUntil`.
	Will return the banished cards to the monster zone, starting with the turn player.
	Makes each player select cards to return if they have fewer available zones than returnable cards.
--]]
function Auxiliary.DefaultFieldReturnOp(rg)
	if #rg==0 then return end
	local turn_p=Duel.GetTurnPlayer()
	local g0,g1=rg:Split(Card.IsPreviousControler,nil,turn_p)
	select_field_return_cards(turn_p,g0)
	select_field_return_cards(1-turn_p,g1)
end

function Auxiliary.LimitParams(f,n)
	n=n or 1
	return function(...)
		local to_unpack=math.min(n, select('#',...))
		return f(table.unpack({...},1,to_unpack))
	end
end

function Auxiliary.popcount(value)
	local count=0
	while value>0 do
		value=value&(value-1)
		count=count+1
	end
	return count
end


Duel.LoadScript("debug_utility.lua")
Duel.LoadScript("chain.lua")
Duel.LoadScript("cards_specific_functions.lua")
Duel.LoadScript("proc_fusion.lua")
Duel.LoadScript("proc_fusion_spell.lua")
Duel.LoadScript("proc_ritual.lua")
Duel.LoadScript("proc_synchro.lua")
Duel.LoadScript("proc_union.lua")
Duel.LoadScript("proc_xyz.lua")
Duel.LoadScript("proc_pendulum.lua")
Duel.LoadScript("proc_link.lua")
Duel.LoadScript("proc_equip.lua")
Duel.LoadScript("proc_persistent.lua")
Duel.LoadScript("proc_workaround.lua")
Duel.LoadScript("proc_normal.lua")
Duel.LoadScript("proc_skill.lua")
Duel.LoadScript("proc_rush.lua")
Duel.LoadScript("proc_maximum.lua")
Duel.LoadScript("proc_gemini.lua")
Duel.LoadScript("proc_spirit.lua")
Duel.LoadScript("proc_unofficial.lua")
Duel.LoadScript("deprecated_functions.lua")

end

EDO_LIBS["proc_unofficial.lua"]=function() local _ENV=EDO_ENV
--Constants
SET_NUMBER_S	= 0x2048
SET_SUPREME_KING	= 0xf8


-------------------------------------------------------------
--Rank-Up related functions
FLAG_RANKUP =   511001822
EFFECT_RANKUP_EFFECT	=   511001822
--Works similar to EFFECT_TYPE_GRANT
--Register the actual effects upon rankup
--Implemented as such due to rankup effects can be copied by certain effects ignoring rankup conditions
--SetLabel is Reset, defaults to RESET_EVENT|RESETS_STANDARD

function Auxiliary.EnableCheckRankUp(c,condition,operation,...)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e1:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e1:SetCode(EVENT_SPSUMMON_SUCCESS)
	e1:SetCondition(Auxiliary.RankUpCheckCondition(condition,...))
	e1:SetOperation(Auxiliary.RankUpCheckOperation(operation,...))
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_MATERIAL_CHECK)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetValue(Auxiliary.RankUpCheckValue(...))
	e2:SetLabelObject(e1)
	c:RegisterEffect(e2)
end

function Auxiliary.RankUpCheckValue(...)
	local monsterFilter={...}
	return function(e,c)
		e:GetLabelObject():SetLabel(0)
		local g=c:GetMaterial():Filter(Auxiliary.RankUpBaseFilter,nil,c)
		if #g==0 then return end
		if #monsterFilter==0 and #g>0 then e:GetLabelObject():SetLabel(1) return end
		for _,filter in ipairs(monsterFilter) do
			if type(filter)=="function" and g:IsExists(filter,1,nil) then
				e:GetLabelObject():SetLabel(1) return
			elseif type(filter)=="number" then
				if g:IsExists(Card.IsSummonCode,1,nil,c,c:GetSummonType(),c:GetSummonPlayer(),filter) then
					e:GetLabelObject():SetLabel(1) return
				end
			end
		end
	end
end

function Auxiliary.RankUpCheckCondition(condition,...)
	local monsterFilter={...}
	local nameFilter={}
	for _,filter in ipairs(monsterFilter) do
		if type(filter)=="number" then
			nameFilter[filter]=true
		end
	end
	return function(e,tp,eg,ep,ev,re,r,rp)
		if e:GetHandler():GetFlagEffect(511015134)>0 then return true end
		local flagLabels={e:GetHandler():GetFlagEffectLabel(511000685)}
		for _,flagLabel in ipairs(flagLabels) do
			if nameFilter[flagLabel] then return true end
		end
		return e:GetLabel()==1 and e:GetHandler():IsXyzSummoned()
			and (not condition or condition(e,tp,eg,ep,ev,re,r,rp))
	end
end

function Auxiliary.RankUpCheckOperation(operation,...)
	return function(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		local rankupEffects={c:GetCardEffect(EFFECT_RANKUP_EFFECT)}
		for _,rankupEffect in ipairs(rankupEffects) do
			local reset=rankupEffect:GetLabel()
			local te=rankupEffect:GetLabelObject():Clone()
			te:SetReset(reset>0 and reset or (RESET_EVENT|RESETS_STANDARD))
			c:RegisterEffect(te)
		end
		if operation then operation(e,tp,eg,ep,ev,re,r,rp) end
	end
end

function Auxiliary.RankUpBaseFilter(c,sc)
	return not c:IsPreviousLocation(LOCATION_OVERLAY) and c:GetRank()<sc:GetRank()
end

function Auxiliary.RankUpUsing(cg,id,hint)
	if type(cg)=="Group" then
		for c in cg:Iter() do
			c:RegisterFlagEffect(511000685,RESET_EVENT|RESETS_STANDARD&(~RESET_TOFIELD),hint and EFFECT_FLAG_CLIENT_HINT or 0,1,id,hint)
		end
	else
		cg:RegisterFlagEffect(511000685,RESET_EVENT|RESETS_STANDARD&(~RESET_TOFIELD),hint and EFFECT_FLAG_CLIENT_HINT or 0,1,id,hint)
	end
end

function Auxiliary.RankUpComplete(cg,hint)
	if type(cg)=="Group" then
		for c in cg:Iter() do
			c:RegisterFlagEffect(511015134,RESET_EVENT|RESETS_STANDARD&(~RESET_TOFIELD),hint and EFFECT_FLAG_CLIENT_HINT or 0,1,nil,hint)
		end
	else
		cg:RegisterFlagEffect(511015134,RESET_EVENT|RESETS_STANDARD&(~RESET_TOFIELD),hint and EFFECT_FLAG_CLIENT_HINT or 0,1,nil,hint)
	end
end


-------------------------------------------------------------
--Number battle protection
function Auxiliary.AddNumberBattleIndes(c)
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	e1:SetValue(aux.NOT(aux.TargetBoolFunction(Card.IsSetCard,SET_NUMBER)))
	c:RegisterEffect(e1)
end


-------------------------------------------------------------
--Armor monsters
FLAG_ARMOR  =   110000103
if not aux.ArmorProcedure then
	aux.ArmorProcedure={}
	Armor=aux.ArmorProcedure
end

if not Armor then
	Armor=aux.ArmorProcedure
end

function Armor.AddProcedure(c)
--  c:Type(c:Type()|TYPE_ARMOR)
	--You can only attack with 1 Armor monster per turn.
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_SINGLE)
	e1:SetCode(EFFECT_CANNOT_ATTACK_ANNOUNCE)
	e1:SetCondition(Armor.CannotAttack)
	c:RegisterEffect(e1)
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	e2:SetCode(EVENT_ATTACK_ANNOUNCE)
	e2:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
	e2:SetOperation(Armor.AttackRegister)
	c:RegisterEffect(e2)
	--When your Armor monster is targeted for an attack: You can target 1 other Armor monster you control with a different name; change the attack target to it.
	local e3=Effect.CreateEffect(c)
	e3:SetDescription(549)
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_TRIGGER_O)
	e3:SetCode(EVENT_BE_BATTLE_TARGET)
	e3:SetProperty(EFFECT_FLAG_CARD_TARGET)
	e3:SetRange(LOCATION_MZONE)
	e3:SetCondition(Armor.RedirectAttackCondition)
	e3:SetTarget(Armor.RedirectAttackTarget)
	e3:SetOperation(Armor.RedirectAttackOperation)
	c:RegisterEffect(e3)
end

function Armor.CannotAttack(e)
	return Duel.HasFlagEffect(e:GetHandlerPlayer(),FLAG_ARMOR) and Duel.GetFlagEffectLabel(e:GetHandlerPlayer(),FLAG_ARMOR)~=e:GetHandler():GetFieldID()
end

function Armor.AttackRegister(e,tp,eg,ep,ev,re,r,rp)
	Duel.RegisterFlagEffect(tp,FLAG_ARMOR,RESET_PHASE|PHASE_END,0,1,e:GetHandler():GetFieldID())
end

function Armor.RedirectAttackCondition(e,tp,eg,ep,ev,re,r,rp)
	local at=Duel.GetAttackTarget()
	return r~=REASON_REPLACE and at:IsFaceup() and at:IsControler(tp) and at:IsType(TYPE_ARMOR)
end

function Armor.RedirectAttackFilter(c,code)
	return c:IsFaceup() and c:IsType(TYPE_ARMOR) and not c:IsCode(code)
end

function Armor.RedirectAttackTarget(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
	local at=Duel.GetAttackTarget()
	local code=at:GetCode()
	if chkc then return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and chkc~=at
		and Armor.RedirectAttackFilter(chkc,code) end
	if chk==0 then return Duel.IsExistingTarget(Armor.RedirectAttackFilter,tp,LOCATION_MZONE,0,1,at,code) end
	Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_ATTACKTARGET)
	Duel.SelectTarget(tp,Armor.RedirectAttackFilter,tp,LOCATION_MZONE,0,1,1,at,code)
end

function Armor.RedirectAttackOperation(e,tp,eg,ep,ev,re,r,rp)
	local tc=Duel.GetFirstTarget()
	if tc:IsRelateToEffect(e) then
		Duel.ChangeAttackTarget(tc)
	end
end


-------------------------------------------------------------
--Plus and Minus monsters
function Card.IsPlusOrMinus(c)
	local tpe=c:GetType()&TYPE_PLUSMINUS
	return tpe~=0 and tpe~=TYPE_PLUSMINUS
end

if not aux.PlusMinusProcedure then
	aux.PlusMinusProcedure={}
	PlusMinus=aux.PlusMinusProcedure
end

if not PlusMinus then
	PlusMinus=aux.PlusMinusProcedure
end

function PlusMinus.AddMagneticProcedure(c)
	--Negate attack
	local e1=Effect.CreateEffect(c)
	e1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e1:SetCode(EVENT_ADJUST)
	e1:SetRange(LOCATION_MZONE)
	e1:SetCondition(PlusMinus.nacon)
	e1:SetOperation(PlusMinus.naop)
	c:RegisterEffect(e1)
	--Must attack
	local e2=Effect.CreateEffect(c)
	e2:SetType(EFFECT_TYPE_SINGLE)
	e2:SetCode(EFFECT_MUST_ATTACK)
	e2:SetCondition(PlusMinus.attractcon)
	c:RegisterEffect(e2)
	local e3=e2:Clone()
	e3:SetCode(EFFECT_MUST_ATTACK_MONSTER)
	e3:SetValue(PlusMinus.attract)
	c:RegisterEffect(e3)
end

function PlusMinus.nacon(e,tp,eg,ep,ev,re,r,rp)
	local c=e:GetHandler()
	if not c:IsPlusOrMinus() then return false end
	local bc=c:GetBattleTarget()
	return bc and bc:IsFaceup() and bc:IsType(c:GetType()&TYPE_PLUSMINUS)
		and (Duel.GetCurrentPhase()<PHASE_DAMAGE or Duel.GetCurrentPhase()>PHASE_DAMAGE_CAL)
		and not Duel.GetAttacker():IsStatus(STATUS_ATTACK_CANCELED)
end

function PlusMinus.naop(e,tp,eg,ep,ev,re,r,rp)
	Duel.Hint(HINT_CARD,1-tp,e:GetHandler():GetOriginalCode())
	Duel.NegateAttack()
end

function PlusMinus.attractcon(e)
	local c=e:GetHandler()
	return c:IsPlusOrMinus() and c:CanAttack()
		and Duel.IsExistingMatchingCard(aux.FaceupFilter(Card.IsType,(~c:GetType())&TYPE_PLUSMINUS),c:GetControler(),0,LOCATION_MZONE,1,nil)
end

function PlusMinus.attract(e,c)
	return c:IsFaceup() and c:IsType((~e:GetHandler():GetType())&TYPE_PLUSMINUS)
end


-------------------------------------------------------------
Cardian={}
function Cardian.CheckSpCondition(c)
	if not (c:IsSetCard(SET_FLOWER_CARDIAN) and c:IsMonster()) then return false end
	local effs={c:GetOwnEffects()}
	for _,eff in ipairs(effs) do
		if eff:GetCode()&EFFECT_SPSUMMON_PROC==EFFECT_SPSUMMON_PROC then
			local con=eff:GetCondition()
			if con==nil or con(eff,c) then
				return true
			end
		end
	end
	return false
end


-------------------------------------------------------------
function Duel.EnableUnofficialRace(race)
	RACE_ALL=(RACE_ALL|race)
end

function Duel.EnableUnofficialAttribute(att)
	ATTRIBUTE_ALL=(ATTRIBUTE_ALL|att)
end


-------------------------------------------------------------
--Global handlings
UnofficialProc={}
PROC_STATS_CHANGED   =   1
PROC_CANNOT_BATTLE_INDES	=   2
PROC_EVENT_LP0  =   3
PROC_ICE_PILLAR =   4
PROC_RA_DEFUSION   =   5
PROC_DIVINE_HIERARCHY   =   6


Duel.EnableUnofficialProc=function(...)
	for _,proc in ipairs({...}) do
		if proc==PROC_STATS_CHANGED and not UnofficialProc[PROC_STATS_CHANGED] then
			UnofficialProc[PROC_STATS_CHANGED]=true
			UnofficialProc.statsChanged()
		elseif proc==PROC_CANNOT_BATTLE_INDES and not UnofficialProc[PROC_CANNOT_BATTLE_INDES] then
			UnofficialProc[PROC_CANNOT_BATTLE_INDES]=true
			UnofficialProc.cannotBattleIndes()
		elseif proc==PROC_EVENT_LP0 and not UnofficialProc[PROC_EVENT_LP0] then
			UnofficialProc[PROC_EVENT_LP0]=true
			UnofficialProc.onLP0Trigger()
		elseif proc==PROC_ICE_PILLAR and not UnofficialProc[PROC_ICE_PILLAR] then
			UnofficialProc[PROC_ICE_PILLAR]=true
			UnofficialProc.icePillar()
		elseif proc==PROC_RA_DEFUSION and not UnofficialProc[PROC_RA_DEFUSION] then
			UnofficialProc[PROC_RA_DEFUSION]=true
			UnofficialProc.raDefusion()
		elseif proc==PROC_DIVINE_HIERARCHY and not UnofficialProc[PROC_DIVINE_HIERARCHY] then
			UnofficialProc[PROC_DIVINE_HIERARCHY]=true
			UnofficialProc.divineHierarchy()
		end
	end
end


function UnofficialProc.statsChanged()
	local function op5(e,tp,eg,ep,ev,re,r,rp)
		--ATK = 285, prev ATK = 284
		--LVL = 585, prev LVL = 584
		--DEF = 385, prev DEF = 384
		local g=Duel.GetMatchingGroup(nil,tp,0xff,0xff,nil)
		for tc in g:Iter() do
			if tc:GetFlagEffect(285)==0 and tc:GetFlagEffect(585)==0 then
				local atk=tc:GetAttack()
				local def=tc:GetDefense()
				if atk<0 then atk=0 end
				if def<0 then def=0 end
				tc:RegisterFlagEffect(285,0,0,1,atk)
				tc:RegisterFlagEffect(284,0,0,1,atk)
				tc:RegisterFlagEffect(385,0,0,1,def)
				tc:RegisterFlagEffect(384,0,0,1,def)
				local lv=tc:GetLevel()
				tc:RegisterFlagEffect(585,0,0,1,lv)
				tc:RegisterFlagEffect(584,0,0,1,lv)
			end
		end
	end
	local function atkcfilter(c)
		if c:GetFlagEffect(285)==0 then return false end
		return c:GetAttack()~=c:GetFlagEffectLabel(285)
	end
	local function defcfilter(c)
		if c:GetFlagEffect(385)==0 then return false end
		return c:GetDefense()~=c:GetFlagEffectLabel(385)
	end
	local function lvcfilter(c)
		if c:GetFlagEffect(585)==0 then return false end
		return c:GetLevel()~=c:GetFlagEffectLabel(585)
	end
	local function atkraiseeff(e,tp,eg,ep,ev,re,r,rp)
		local g=Duel.GetMatchingGroup(atkcfilter,tp,0x7f,0x7f,nil)
		local g1=Group.CreateGroup() --change atk
		local g2=Group.CreateGroup() --gain atk
		local g3=Group.CreateGroup() --lose atk
		local g4=Group.CreateGroup() --gain atk from original
		local g9=Group.CreateGroup() --lose atk from original

		local dg=Duel.GetMatchingGroup(defcfilter,tp,0x7f,0x7f,nil)
		local g5=Group.CreateGroup() --change def
		local g6=Group.CreateGroup() --gain def
		--local g7=Group.CreateGroup() --lose def
		--local g8=Group.CreateGroup() --gain def from original
		for tc in g:Iter() do
			local prevatk=0
			if tc:GetFlagEffect(285)>0 then prevatk=tc:GetFlagEffectLabel(285) end
			g1:AddCard(tc)
			if prevatk>tc:GetAttack() then
				g3:AddCard(tc)
			else
				g2:AddCard(tc)
				if prevatk<=tc:GetBaseAttack() and tc:GetAttack()>tc:GetBaseAttack() then
					g4:AddCard(tc)
				end
				if prevatk>=tc:GetBaseAttack() and tc:GetAttack()<tc:GetBaseAttack() then
					g9:AddCard(tc)
				end
			end
			tc:ResetFlagEffect(284)
			tc:ResetFlagEffect(285)
			if prevatk>0 then
				tc:RegisterFlagEffect(284,0,0,1,prevatk)
			else
				tc:RegisterFlagEffect(284,0,0,1,0)
			end
			if tc:GetAttack()>0 then
				tc:RegisterFlagEffect(285,0,0,1,tc:GetAttack())
			else
				tc:RegisterFlagEffect(285,0,0,1,0)
			end
		end

		for dc in dg:Iter() do
			local prevdef=0
			if dc:GetFlagEffect(385)>0 then prevdef=dc:GetFlagEffectLabel(385) end
			g5:AddCard(dc)
			if prevdef>dc:GetDefense() then
				--g7:AddCard(dc)
			else
				g6:AddCard(dc)
				if prevdef<=dc:GetBaseDefense() and dc:GetDefense()>dc:GetBaseDefense() then
					--g8:AddCard(dc)
				end
			end
			dc:ResetFlagEffect(384)
			dc:ResetFlagEffect(385)
			if prevdef>0 then
				dc:RegisterFlagEffect(384,0,0,1,prevdef)
			else
				dc:RegisterFlagEffect(384,0,0,1,0)
			end
			if dc:GetDefense()>0 then
				dc:RegisterFlagEffect(385,0,0,1,dc:GetDefense())
			else
				dc:RegisterFlagEffect(385,0,0,1,0)
			end
		end

		if #g1>0 then
			Duel.RaiseEvent(g1,511001265,re,REASON_EFFECT,rp,ep,0)
			Duel.RaiseEvent(g1,511001441,re,REASON_EFFECT,rp,ep,0)
		end
		if #g2>0 then
			Duel.RaiseEvent(g2,511000377,re,REASON_EFFECT,rp,ep,0)
			Duel.RaiseEvent(g2,511001762,re,REASON_EFFECT,rp,ep,0)
		end
		if #g3>0 then
			Duel.RaiseEvent(g3,511000883,re,REASON_EFFECT,rp,ep,0)
			Duel.RaiseEvent(g3,511009110,re,REASON_EFFECT,rp,ep,0)
		end
		if #g4>0 then
			Duel.RaiseEvent(g4,511002546,re,REASON_EFFECT,rp,ep,0)
		end
		if #g5>0 then
			Duel.RaiseEvent(g5,511009053,re,REASON_EFFECT,rp,ep,0)
			Duel.RaiseEvent(g5,511009565,re,REASON_EFFECT,rp,ep,0)
		end
		if #g9>0 then
			Duel.RaiseEvent(g9,511010103,re,REASON_EFFECT,rp,ep,0)
		end
		--Duel.RaiseEvent(g6,,re,REASON_EFFECT,rp,ep,0)

		local lvg=Duel.GetMatchingGroup(lvcfilter,tp,0x7f,0x7f,nil)
		if #lvg>0 then
			for lvc in lvg:Iter() do
				local prevlv=lvc:GetFlagEffectLabel(585)
				lvc:ResetFlagEffect(584)
				lvc:ResetFlagEffect(585)
				lvc:RegisterFlagEffect(584,0,0,1,prevlv)
				lvc:RegisterFlagEffect(585,0,0,1,lvc:GetLevel())
			end
			Duel.RaiseEvent(lvg,511002524,re,REASON_EFFECT,rp,ep,0)
		end

		Duel.RegisterFlagEffect(tp,285,RESET_CHAIN,0,1)
		Duel.RegisterFlagEffect(1-tp,285,RESET_CHAIN,0,1)
	end
	local function atkraiseadj(e,tp,eg,ep,ev,re,r,rp)
		if Duel.GetFlagEffect(tp,285)~=0 or Duel.GetFlagEffect(1-tp,285)~=0 then return end
		local g=Duel.GetMatchingGroup(atkcfilter,tp,0x7f,0x7f,nil)
		local g1=Group.CreateGroup() --change atk
		local g2=Group.CreateGroup() --gain atk
		local g3=Group.CreateGroup() --lose atk
		local g4=Group.CreateGroup() --gain atk from original
		local g9=Group.CreateGroup() --lose atk from original

		local dg=Duel.GetMatchingGroup(defcfilter,tp,0x7f,0x7f,nil)
		local g5=Group.CreateGroup() --change def
		--local g6=Group.CreateGroup() --gain def
		--local g7=Group.CreateGroup() --lose def
		--local g8=Group.CreateGroup() --gain def from original
		for tc in g:Iter() do
			local prevatk=0
			if tc:GetFlagEffect(285)>0 then prevatk=tc:GetFlagEffectLabel(285) end
			g1:AddCard(tc)
			if prevatk>tc:GetAttack() then
				g3:AddCard(tc)
			else
				g2:AddCard(tc)
				if prevatk<=tc:GetBaseAttack() and tc:GetAttack()>tc:GetBaseAttack() then
					g4:AddCard(tc)
				end
				if prevatk>=tc:GetBaseAttack() and tc:GetAttack()<tc:GetBaseAttack() then
					g9:AddCard(tc)
				end
			end
			tc:ResetFlagEffect(284)
			tc:ResetFlagEffect(285)
			if prevatk>0 then
				tc:RegisterFlagEffect(284,0,0,1,prevatk)
			else
				tc:RegisterFlagEffect(284,0,0,1,0)
			end
			if tc:GetAttack()>0 then
				tc:RegisterFlagEffect(285,0,0,1,tc:GetAttack())
			else
				tc:RegisterFlagEffect(285,0,0,1,0)
			end
		end

		for dc in dg:Iter() do
			local prevdef=0
			if dc:GetFlagEffect(385)>0 then prevdef=dc:GetFlagEffectLabel(385) end
			g5:AddCard(dc)
			if prevdef>dc:GetDefense() then
				--g7:AddCard(dc)
			else
				--g6:AddCard(dc)
				if prevdef<=dc:GetBaseDefense() and dc:GetDefense()>dc:GetBaseDefense() then
					--g8:AddCard(dc)
				end
			end
			dc:ResetFlagEffect(284)
			dc:ResetFlagEffect(285)
			if prevdef>0 then
				dc:RegisterFlagEffect(284,0,0,1,prevdef)
			else
				dc:RegisterFlagEffect(284,0,0,1,0)
			end
			if dc:GetAttack()>0 then
				dc:RegisterFlagEffect(285,0,0,1,dc:GetAttack())
			else
				dc:RegisterFlagEffect(285,0,0,1,0)
			end
		end

		if #g1>0 then
			Duel.RaiseEvent(g1,511001265,e,REASON_EFFECT,rp,ep,0)
		end
		if #g2>0 then
			Duel.RaiseEvent(g2,511001762,e,REASON_EFFECT,rp,ep,0)
		end
		if #g3>0 then
			Duel.RaiseEvent(g3,511009110,e,REASON_EFFECT,rp,ep,0)
		end
		if #g4>0 then
			Duel.RaiseEvent(g4,511002546,e,REASON_EFFECT,rp,ep,0)
		end
		if #g5>0 then
			Duel.RaiseEvent(g5,511009053,e,REASON_EFFECT,rp,ep,0)
		end
		if #g9>0 then
			Duel.RaiseEvent(g9,511010103,e,REASON_EFFECT,rp,ep,0)
		end
		local lvg=Duel.GetMatchingGroup(lvcfilter,tp,0x7f,0x7f,nil)
		if #lvg>0 then
			for lvc in lvg:Iter() do
				local prevlv=lvc:GetFlagEffectLabel(585)
				lvc:ResetFlagEffect(584)
				lvc:ResetFlagEffect(585)
				lvc:RegisterFlagEffect(584,0,0,1,prevlv)
				lvc:RegisterFlagEffect(585,0,0,1,lvc:GetLevel())
			end
			Duel.RaiseEvent(lvg,511002524,e,REASON_EFFECT,rp,ep,0)
		end
	end

	local e5=Effect.GlobalEffect()
	e5:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e5:SetCode(EVENT_ADJUST)
	e5:SetOperation(op5)
	Duel.RegisterEffect(e5,0)
	local atkeff=Effect.GlobalEffect()
	atkeff:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	atkeff:SetCode(EVENT_CHAIN_SOLVED)
	atkeff:SetOperation(atkraiseeff)
	Duel.RegisterEffect(atkeff,0)
	local atkadj=Effect.GlobalEffect()
	atkadj:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	atkadj:SetCode(EVENT_ADJUST)
	atkadj:SetOperation(atkraiseadj)
	Duel.RegisterEffect(atkadj,0)
end


function UnofficialProc.cannotBattleIndes()
	local IndesTable={}
	EFFECT_CANNOT_BATTLE_INDES = 511010508
	local regeff=Card.RegisterEffect
	function Card.RegisterEffect(c,e,forced,...)
		if e:GetCode()==EFFECT_DESTROY_REPLACE then
			local resetflag,resetcount=e:GetReset()
			local prop=EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_IGNORE_IMMUNE+EFFECT_FLAG_SET_AVAILABLE
			if e:IsHasProperty(EFFECT_FLAG_UNCOPYABLE) then prop=prop|EFFECT_FLAG_UNCOPYABLE end
			local e2=Effect.CreateEffect(c)
			e2:SetType(EFFECT_TYPE_SINGLE)
			e2:SetProperty(prop,EFFECT_FLAG2_MAJESTIC_MUST_COPY)
			e2:SetCode(EFFECT_DESTROY_REPLACE+EFFECT_CANNOT_BATTLE_INDES)
			e2:SetLabelObject(e)
			e2:SetLabel(c:GetOriginalCode())
			if resetflag and resetcount then
				e2:SetReset(resetflag,resetcount)
			elseif resetflag then
				e2:SetReset(resetflag)
			end
			c:RegisterEffect(e2)
		end
		return regeff(c,e,forced,table.unpack({...}))
	end

	local function newBatConSingle(con)
		return function(e)
			if not e then return false end
			local c=e:GetHandler()
			if c:IsHasEffect(EFFECT_CANNOT_BATTLE_INDES) and (c:IsReason(REASON_BATTLE) or e:GetCode()==EFFECT_INDESTRUCTABLE_BATTLE) then
				local effs={c:GetCardEffect(EFFECT_CANNOT_BATTLE_INDES)}
				for _,eff in ipairs(effs) do
					local val=eff:GetValue()
					if not val then
						error("val in EFFECT_CANNOT_BATTLE_INDES cannot be nil",2)
					end
					if val==1 or (type(val)=='function' and val(eff,e,c)) then return false end
				end
			end
			return not con or con(e)
		end
	end
	local function newBatConEquip(con)
		return function(e,c)
			if not e then return false end
			local c=e:GetHandler()
			local ec=c:GetEquipTarget()
			if not ec then return false end
			if ec:IsHasEffect(EFFECT_CANNOT_BATTLE_INDES) and (ec:IsReason(REASON_BATTLE) or e:GetCode()==EFFECT_INDESTRUCTABLE_BATTLE) then
				local effs={ec:GetCardEffect(EFFECT_CANNOT_BATTLE_INDES)}
				for _,eff in ipairs(effs) do
					local val=eff:GetValue()
					if not val then
						error("val in EFFECT_CANNOT_BATTLE_INDES cannot be nil",2)
					end
					if val==1 or (type(val)=='function' and val(eff,e,ec)) then return false end
				end
			end
			return not con or con(e)
		end
	end
	local function newBatTg(tg)
		return function(e,c)
			if not e or not c then return false end
			if c:IsHasEffect(EFFECT_CANNOT_BATTLE_INDES) and (c:IsReason(REASON_BATTLE) or e:GetCode()==EFFECT_INDESTRUCTABLE_BATTLE) then
				local effs={c:GetCardEffect(EFFECT_CANNOT_BATTLE_INDES)}
				for _,eff in ipairs(effs) do
					local val=eff:GetValue()
					if not val then
						error("val in EFFECT_CANNOT_BATTLE_INDES cannot be nil",2)
					end
					if val==1 or val(eff,e,c) then return false end
				end
			end
			return not tg or tg(e,c)
		end
	end
	local function newBatNotRepReg(eff)
		if not IndesTable[eff] then
			IndesTable[eff]=true
			if eff:IsHasType(EFFECT_TYPE_SINGLE) then
				local con=eff:GetCondition()
				eff:SetCondition(newBatConSingle(con))
			elseif eff:IsHasType(EFFECT_TYPE_EQUIP) then
				local con=eff:GetCondition()
				eff:SetCondition(newBatConEquip(con))
			elseif eff:IsHasType(EFFECT_TYPE_FIELD) then
				local tg=eff:GetTarget()
				eff:SetTarget(newBatTg(tg))
			end
		end
	end
	local function replaceFilter(c,e)
		if c:IsHasEffect(EFFECT_CANNOT_BATTLE_INDES) then
			local effs={c:GetCardEffect(EFFECT_CANNOT_BATTLE_INDES)}
			for _,eff in ipairs(effs) do
				local val=eff:GetValue()
				if not val then
					error("val in EFFECT_CANNOT_BATTLE_INDES cannot be nil",2)
				end
				if val==1 or val(eff,e,c) then return false end
			end
		end
		return true
	end
	local function newBatTgReplaceField(tg)
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			if r&REASON_BATTLE==REASON_BATTLE then
				return tg(e,tp,eg:Filter(replaceFilter,nil,e),ep,ev,re,r,rp,chk)
			else
				return tg(e,tp,eg,ep,ev,re,r,rp,chk)
			end
		end
	end
	local function newBatTgReplaceFieldVal(val)
		return function(e,c)
			return (not c:IsReason(REASON_BATTLE) or replaceFilter(c,e)) and val(e,c)
		end
	end
	local function newBatTgReplaceSingle(tg)
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			return (not e:GetHandler():IsReason(REASON_BATTLE) or replaceFilter(e:GetHandler(),e))
				and tg(e,tp,eg,ep,ev,re,r,rp,chk)
		end
	end
	local function newBatTgReplaceEquip(tg)
		return function(e,tp,eg,ep,ev,re,r,rp,chk)
			return (not e:GetHandler():GetEquipTarget():IsReason(REASON_BATTLE)
				or replaceFilter(e:GetHandler():GetEquipTarget(),e))
				and tg(e,tp,eg,ep,ev,re,r,rp,chk)
		end
	end
	local function batregop(e,tp,eg,ep,ev,re,r,rp)
		local tg=Duel.GetMatchingGroup(nil,tp,LOCATION_ONFIELD|LOCATION_GRAVE,LOCATION_ONFIELD|LOCATION_GRAVE,nil)
		for tc in tg:Iter() do
			local indes={tc:GetCardEffect(EFFECT_INDESTRUCTABLE)}
			local indesBattle={tc:GetCardEffect(EFFECT_INDESTRUCTABLE_BATTLE)}
			local indesCount={tc:GetCardEffect(EFFECT_INDESTRUCTABLE_COUNT)}
			local desSubstitude={tc:GetCardEffect(EFFECT_DESTROY_SUBSTITUTE)}
			local desReplace={tc:GetCardEffect(EFFECT_DESTROY_REPLACE+EFFECT_CANNOT_BATTLE_INDES)}
			for _,eff in ipairs(indes) do
				newBatNotRepReg(eff)
			end
			for _,eff in ipairs(indesBattle) do
				newBatNotRepReg(eff)
			end
			for _,eff in ipairs(indesCount) do
				newBatNotRepReg(eff)
			end
			for _,eff in ipairs(desSubstitude) do
				newBatNotRepReg(eff)
			end
			for _,tempe in ipairs(desReplace) do
				local eff=tempe:GetLabelObject()
				if not IndesTable[eff] then
					IndesTable[eff]=true
					if eff:IsHasType(EFFECT_TYPE_SINGLE) then
						local tg=eff:GetTarget()
						eff:SetTarget(newBatTgReplaceSingle(tg))
					elseif eff:IsHasType(EFFECT_TYPE_EQUIP) then
						local tg=eff:GetTarget()
						eff:SetTarget(newBatTgReplaceEquip(tg))
					elseif eff:IsHasType(EFFECT_TYPE_FIELD) then
						local tg=eff:GetTarget()
						local val=eff:GetValue()
						eff:SetTarget(newBatTgReplaceField(tg))
						eff:SetValue(newBatTgReplaceFieldVal(val))
					end
				end
			end
		end
	end

	--Ignore Battle Indestructability
	local batIndes=Effect.GlobalEffect()
	batIndes:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	batIndes:SetCode(EVENT_ADJUST)
	batIndes:SetOperation(batregop)
	Duel.RegisterEffect(batIndes,0)
end


function UnofficialProc.onLP0Trigger()
	EVENT_LP0 = EVENT_CUSTOM|511002521
	function Auxiliary.LP0ActivationValidity(eff)
		local ge1=Effect.GlobalEffect()
		ge1:SetType(EFFECT_TYPE_FIELD)
		ge1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
		ge1:SetTargetRange(1,0)
		ge1:SetCode(511000793)
		ge1:SetCondition(function(e) return eff:IsActivatable(e:GetHandlerPlayer()) end)
		Duel.RegisterEffect(ge1,0)
		local ge2=ge1:Clone()
		Duel.RegisterEffect(ge2,1)
	end

	local function relayop(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		for p=0,1 do
			if Duel.GetLP(p)<=0 and not Duel.IsPlayerAffectedByEffect(p,EFFECT_CANNOT_LOSE_LP)
				and Duel.GetFlagEffect(p,511002521)==0 and Duel.IsPlayerAffectedByEffect(p,511000793) then
				local ct=0
				local ge1=Effect.GlobalEffect()
				ge1:SetType(EFFECT_TYPE_FIELD)
				ge1:SetCode(EFFECT_CANNOT_LOSE_LP)
				ge1:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
				ge1:SetTargetRange(1,0)
				Duel.RegisterEffect(ge1,p)
				local ge2=Effect.GlobalEffect()
				ge2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
				ge2:SetCode(EVENT_ADJUST)
				ge2:SetOperation(function()
					if Duel.GetCurrentChain()==0 or ct>0 then
						ct=ct+1
					end
					if (ct==2 and Duel.GetCurrentPhase()&PHASE_DAMAGE==0) or ct==3 then
						Duel.ResetFlagEffect(p,511002521)
						ge1:Reset()
						ge2:Reset()
					end
				end)
				Duel.RegisterEffect(ge2,p)
				Duel.RaiseEvent(Duel.GetMatchingGroup(nil,p,LOCATION_ALL,0,nil),EVENT_LP0,nil,0,0,p,0)
				Duel.RegisterFlagEffect(p,511002521,0,0,0)
			end
		end
	end

	--Relay Soul/Zero Gate
	local rs1=Effect.GlobalEffect()
	rs1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	rs1:SetCode(EVENT_ADJUST)
	rs1:SetOperation(relayop)
	Duel.RegisterEffect(rs1,0)
	local rs2=rs1:Clone()
	rs2:SetCode(EVENT_CHAIN_SOLVED)
	Duel.RegisterEffect(rs2,0)
	local rs3=rs2:Clone()
	rs3:SetCode(EVENT_DAMAGE)
	Duel.RegisterEffect(rs3,0)
end


--Ice Pillar Mechanic
--edo9300 and Larry126
function UnofficialProc.icePillar()
	IcePillarZone = {}
	IcePillarZone[1]=0
	IcePillarZone[2]=0
	--disable field
	local e1=Effect.GlobalEffect()
	e1:SetType(EFFECT_TYPE_FIELD)
	e1:SetCode(EFFECT_DISABLE_FIELD)
	e1:SetCondition(function()return IcePillarZone[1]|(IcePillarZone[2]<<16)>0 end)
	e1:SetValue(function()
		return IcePillarZone[1]|(IcePillarZone[2]<<16)
	end)
	Duel.RegisterEffect(e1,0)
	--negate attack
	local e2=Effect.GlobalEffect()
	e2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e2:SetCode(EVENT_ADJUST)
	e2:SetOperation(function(e,tp)
		if Duel.CheckEvent(EVENT_ATTACK_ANNOUNCE) then
			local tc=Duel.GetAttacker()
			if IcePillarZone.CheckPillars(tp,1) and tc and tc:GetControler()~=tp
				and tc:IsRelateToBattle() and not tc:IsStatus(STATUS_ATTACK_CANCELED)
				and Duel.SelectYesNo(tp,aux.Stringid(422,0)) then
				IcePillarZone[tp+1]=IcePillarZone[tp+1] & ~Duel.SelectFieldZone(tp,1,LOCATION_MZONE,LOCATION_MZONE,~IcePillarZone[tp+1])
				Duel.NegateAttack()
			end
		end
	end)
	Duel.RegisterEffect(e2,0)
	Duel.RegisterEffect(e2:Clone(),1)
	local e3=Effect.GlobalEffect()
	e3:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	e3:SetCode(EVENT_ATTACK_ANNOUNCE)
	e3:SetOperation(function(e,tp)
		local tc=Duel.GetAttacker()
		if IcePillarZone.CheckPillars(tp,1) and tc and tc:GetControler()~=tp and Duel.SelectYesNo(tp,aux.Stringid(422,0)) then
			IcePillarZone[tp+1]=IcePillarZone[tp+1] & ~Duel.SelectFieldZone(tp,1,LOCATION_MZONE,LOCATION_MZONE,~IcePillarZone[tp+1])
			Duel.NegateAttack()
		end
	end)
	Duel.RegisterEffect(e3,0)
	Duel.RegisterEffect(e3:Clone(),1)
	IcePillarZone.CheckPillars=function(tp,c,zone)
		local chkzone = zone and zone&IcePillarZone[1+tp] or IcePillarZone[1+tp]
		local seq=0
		for seq=0,7 do
			if(chkzone&(1<<seq))>0 then
				c=c-1
			end
		end
		return c<1
	end
end


--Ra and De-Fusion handling
function UnofficialProc.raDefusion()
	FLAG_RA_DEFUSION	=   513000134+511000987

	local function filter(c)
		return c:IsFaceup() and c:IsType(TYPE_FUSION) and (c:IsAbleToExtra() or c:IsCode(CARD_RA))
	end
	local function target(e,tp,eg,ep,ev,re,r,rp,chk,chkc)
		if chkc then return chkc:IsLocation(LOCATION_MZONE) and filter(chkc) end
		if chk==0 then return Duel.IsExistingTarget(filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,nil) end
		Duel.Hint(HINT_SELECTMSG,tp,HINTMSG_TODECK)
		local tc=Duel.SelectTarget(tp,filter,tp,LOCATION_MZONE,LOCATION_MZONE,1,1,nil):GetFirst()
		if not tc:IsCode(CARD_RA) then
			e:SetCategory(CATEGORY_TODECK+CATEGORY_SPECIAL_SUMMON)
			Duel.SetOperationInfo(0,CATEGORY_TODECK,tc,1,0,0)
			Duel.SetPossibleOperationInfo(0,CATEGORY_SPECIAL_SUMMON,nil,1,tp,LOCATION_GRAVE)
		else
			e:SetCategory(CATEGORY_ATKCHANGE+CATEGORY_DEFCHANGE+CATEGORY_RECOVER)
			Duel.SetOperationInfo(0,CATEGORY_RECOVER,nil,0,tc:GetControler(),tc:GetAttack())
		end
	end
	local function mgfilter(c,e,tp,fusc,mg)
		return c:IsControler(tp) and c:IsLocation(LOCATION_GRAVE)
			and (c:GetReason()&0x40008)==0x40008 and c:GetReasonCard()==fusc
			and c:IsCanBeSpecialSummoned(e,0,tp,false,false)
			and fusc:CheckFusionMaterial(mg,c,PLAYER_NONE|FUSPROC_NOTFUSION)
	end
	local function activate(e,tp,eg,ep,ev,re,r,rp)
		local tc=Duel.GetFirstTarget()
		if not tc:IsRelateToEffect(e) or tc:IsFacedown() then return end
		if not tc:IsCode(CARD_RA) then
			local mg=tc:GetMaterial()
			local ct=#mg
			local sumtype=tc:GetSummonType()
			if Duel.SendtoDeck(tc,nil,0,REASON_EFFECT)~=0 and (sumtype&SUMMON_TYPE_FUSION)==SUMMON_TYPE_FUSION
				and ct>0 and ct<=Duel.GetLocationCount(tp,LOCATION_MZONE)
				and mg:FilterCount(aux.NecroValleyFilter(mgfilter),nil,e,tp,tc,mg)==ct
				and not Duel.IsPlayerAffectedByEffect(tp,CARD_BLUEEYES_SPIRIT)
				and Duel.SelectYesNo(tp,aux.Stringid(95286165,0)) then
				Duel.BreakEffect()
				Duel.SpecialSummon(mg,0,tp,tp,false,false,POS_FACEUP)
			end
		else
			local atk=tc:GetAttack()
			if tc:RegisterFlagEffect(FLAG_RA_DEFUSION,RESET_EVENT|RESETS_STANDARD|RESET_PHASE|PHASE_END,0,1) then
				Duel.Recover(tc:GetControler(),atk,REASON_EFFECT)
			end
		end
	end

	local function dffilter(c)
		return c:IsOriginalCode(95286165) and not c:HasFlagEffect(FLAG_RA_DEFUSION)
	end
	local function op1(e,tp,eg,ep,ev,re,r,rp)
		for tc in Duel.GetMatchingGroup(dffilter,tp,LOCATION_ALL,LOCATION_ALL,nil):Iter() do
			local te=tc:GetActivateEffect()
			te:SetCategory(0)
			te:SetTarget(target)
			te:SetOperation(activate)
			tc:RegisterFlagEffect(FLAG_RA_DEFUSION,0,0,0)
		end
	end
	local function op2(e,tp,eg,ep,ev,re,r,rp)
		for tc in eg:Filter(dffilter,nil):Iter() do
			local te=tc:GetActivateEffect()
			te:SetCategory(0)
			te:SetTarget(target)
			te:SetOperation(activate)
			tc:RegisterFlagEffect(FLAG_RA_DEFUSION,0,0,0)
		end
	end

	local ge1=Effect.GlobalEffect()
	ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	ge1:SetCode(EVENT_STARTUP)
	ge1:SetOperation(op1)
	Duel.RegisterEffect(ge1,0)
	local ge2=Effect.GlobalEffect()
	ge2:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	ge2:SetCode(EVENT_MOVE)
	ge2:SetOperation(op2)
	Duel.RegisterEffect(ge2,0)
end


--Divine Hierarchy Rules
--Scripted by Larry126
FLAG_DIVINE_HIERARCHY = 513000065
function UnofficialProc.divineHierarchy()
	local function rank1(c)
		return not c:HasFlagEffect(FLAG_DIVINE_HIERARCHY)
			and (c:IsOriginalCode(513000135) or c:IsOriginalCode(513000136)
			or c:IsOriginalCode(513000137) or c:IsOriginalCode(513000139)
			or c:IsOriginalCode(513000134) or c:IsOriginalCode(513000138))
	end
	local function rank2(c)
		return c:IsOriginalCode(513000134) or c:IsOriginalCode(513000138)
	end
	local function hrcon(e,tp,eg,ev,ep,re,r,rp)
		return Duel.IsExistingMatchingCard(rank1,tp,0xff,0xff,1,nil)
	end
	local function rankop(e,tp,eg,ev,ep,re,r,rp)
		local g=Duel.GetMatchingGroup(rank1,tp,0xff,0xff,nil)
		for c in g:Iter() do
			c:RegisterFlagEffect(FLAG_DIVINE_HIERARCHY,0,0,0,1)
		end
		for c in g:Filter(rank2,nil):Iter() do
			c:ResetFlagEffect(FLAG_DIVINE_HIERARCHY)
			c:RegisterFlagEffect(FLAG_DIVINE_HIERARCHY,0,0,0,2)
		end
	end
	local function leaveChk(c,category)
		local ex,tg=Duel.GetOperationInfo(0,category)
		return ex and tg~=nil and tg:IsContains(c)
	end
	local function hrfilter(e,te,c)
		if not te then return false end
		local tc=te:GetOwner()
		return (te:IsMonsterEffect() and c~=tc
			and (not tc:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY) or c:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY)>tc:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY)))
			or (te:IsSpellTrapEffect() and ((c:GetDestination()>0 and c:GetReasonEffect()==te)
			or (leaveChk(c,CATEGORY_TOHAND) or leaveChk(c,CATEGORY_DESTROY) or leaveChk(c,CATEGORY_REMOVE)
			or leaveChk(c,CATEGORY_TODECK) or leaveChk(c,CATEGORY_RELEASE) or leaveChk(c,CATEGORY_TOGRAVE))))
	end
	local function rellimit(e,c,tp,sumtp)
		return c:HasFlagEffect(FLAG_DIVINE_HIERARCHY) and c:IsFaceup() and c:IsControler(1-tp)
	end
	local function spsop(e,tp,eg,ep,ev,re,r,rp)
		eg:Filter(function(c) return c:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY) end,nil):ForEach(function(c)
			local prevCtrl=c:GetPreviousControler()
			aux.DelayedOperation(c,PHASE_END,FLAG_DIVINE_HIERARCHY+c:GetOriginalCode(),e,tp,function()
				if c:IsPreviousLocation(LOCATION_GRAVE) then
					Duel.SendtoGrave(c,REASON_EFFECT,prevCtrl)
				elseif c:IsPreviousLocation(LOCATION_DECK) then
					Duel.SendtoDeck(c,prevCtrl,SEQ_DECKSHUFFLE,REASON_EFFECT)
				elseif c:IsPreviousLocation(LOCATION_HAND) then
					Duel.SendtoHand(c,prevCtrl,REASON_EFFECT)
				elseif c:IsPreviousLocation(LOCATION_REMOVED) then
					Duel.Remove(c,c:GetPreviousPosition(),REASON_EFFECT,prevCtrl)
				elseif c:GetPreviousLocation()==0 then
					Duel.RemoveCards(c)
				end
			end,nil,0)
		end)
	end
	local function sumlimit(e,c)
		if not c then return false end
		return e:GetHandler():HasFlagEffect(FLAG_DIVINE_HIERARCHY) and e:GetHandler():IsFaceup() and not c:IsControler(e:GetHandlerPlayer())
	end
	local function reptg(e,tp,eg,ep,ev,re,r,rp,chk)
		local c=e:GetHandler()
		if chk==0 then return c:IsReason(REASON_EFFECT) and r&REASON_EFFECT~=0 and re and re:IsSpellTrapEffect()
			and c:HasFlagEffect(FLAG_DIVINE_HIERARCHY) end
		return true
	end
	local function tglimit(e,c)
		return c and c:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY)
			and e:GetHandler():GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY)>c:GetFlagEffectLabel(FLAG_DIVINE_HIERARCHY) or false
	end
	local function stgcon(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		if not c:HasFlagEffect(FLAG_DIVINE_HIERARCHY) then return false end
		local effs={c:GetCardEffect()}
		for _,eff in ipairs(effs) do
			if (eff:GetOwner()~=c and not eff:GetOwner():IsCode(0)
				and not eff:IsHasProperty(EFFECT_FLAG_IGNORE_IMMUNE) and eff:GetCode()~=EFFECT_SPSUMMON_PROC
				and (eff:GetTarget()==aux.PersistentTargetFilter or not eff:IsHasType(EFFECT_TYPE_GRANT+EFFECT_TYPE_FIELD))) then
				return true
			end
		end
		return false
	end
	local function stgop(e,tp,eg,ep,ev,re,r,rp)
		local c=e:GetHandler()
		local effs={c:GetCardEffect()}
		for _,eff in ipairs(effs) do
			if eff:GetOwner()~=c and not eff:GetOwner():IsCode(0)
				and not eff:IsHasProperty(EFFECT_FLAG_IGNORE_IMMUNE) and eff:GetCode()~=EFFECT_SPSUMMON_PROC
				and (eff:GetTarget()==aux.PersistentTargetFilter or not eff:IsHasType(EFFECT_TYPE_GRANT+EFFECT_TYPE_FIELD)) then
				eff:Reset()
			end
		end
	end

	--rank
	local rank=Effect.GlobalEffect()
	rank:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	rank:SetCode(EVENT_ADJUST)
	rank:SetCondition(hrcon)
	rank:SetOperation(rankop)
	Duel.RegisterEffect(rank,0)
	--immunes
	local control=Effect.GlobalEffect()
	control:SetType(EFFECT_TYPE_FIELD)
	control:SetCode(EFFECT_CANNOT_CHANGE_CONTROL)
	control:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	control:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	control:SetTarget(aux.TargetBoolFunction(aux.FaceupFilter(Card.HasFlagEffect,FLAG_DIVINE_HIERARCHY)))
	Duel.RegisterEffect(control,0)
	local immunity=control:Clone()
	immunity:SetCode(EFFECT_IMMUNE_EFFECT)
	immunity:SetValue(hrfilter)
	Duel.RegisterEffect(immunity,0)
	local rel=Effect.GlobalEffect()
	rel:SetType(EFFECT_TYPE_FIELD)
	rel:SetCode(EFFECT_CANNOT_RELEASE)
	rel:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
	rel:SetTargetRange(1,1)
	rel:SetTarget(rellimit)
	Duel.RegisterEffect(rel,0)
	local sps=Effect.GlobalEffect()
	sps:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	sps:SetCode(EVENT_SPSUMMON_SUCCESS)
	sps:SetOperation(spsop)
	Duel.RegisterEffect(sps,0)
	--last 1 turn
	local ep=Effect.GlobalEffect()
	ep:SetDescription(aux.Stringid(421,15))
	ep:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_CONTINUOUS)
	ep:SetProperty(EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	ep:SetRange(LOCATION_MZONE)
	ep:SetCode(EVENT_TURN_END)
	ep:SetCondition(stgcon)
	ep:SetOperation(stgop)
	 --release limit
	local r1=Effect.GlobalEffect()
	r1:SetType(EFFECT_TYPE_SINGLE)
	r1:SetCode(EFFECT_UNRELEASABLE_SUM)
	r1:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	r1:SetRange(LOCATION_MZONE)
	r1:SetValue(sumlimit)
	--battle
	local dg=r1:Clone()
	dg:SetCode(EFFECT_AVOID_BATTLE_DAMAGE)
	dg:SetValue(tglimit)
	local bt=dg:Clone()
	bt:SetCode(EFFECT_INDESTRUCTABLE_BATTLE)
	-- immune to leaving
	local im=Effect.GlobalEffect()
	im:SetCode(EFFECT_SEND_REPLACE)
	im:SetType(EFFECT_TYPE_SINGLE+EFFECT_TYPE_CONTINUOUS)
	im:SetProperty(EFFECT_FLAG_SINGLE_RANGE+EFFECT_FLAG_CANNOT_DISABLE+EFFECT_FLAG_UNCOPYABLE)
	im:SetRange(LOCATION_MZONE)
	im:SetTarget(reptg)
	im:SetValue(function(e,c) return false end)
	local ge1=Effect.GlobalEffect()
	ge1:SetType(EFFECT_TYPE_FIELD+EFFECT_TYPE_GRANT)
	ge1:SetTargetRange(LOCATION_MZONE,LOCATION_MZONE)
	ge1:SetProperty(EFFECT_FLAG_IGNORE_IMMUNE)
	ge1:SetTarget(aux.TargetBoolFunction(aux.FaceupFilter(Card.HasFlagEffect,FLAG_DIVINE_HIERARCHY)))
	ge1:SetLabelObject(ep)
	Duel.RegisterEffect(ge1,0)
	local ge2=ge1:Clone()
	ge2:SetLabelObject(r1)
	Duel.RegisterEffect(ge2,0)
	local ge3=ge1:Clone()
	ge3:SetLabelObject(dg)
	Duel.RegisterEffect(ge3,0)
	local ge4=ge1:Clone()
	ge4:SetLabelObject(bt)
	Duel.RegisterEffect(ge4,0)
	local ge5=ge1:Clone()
	ge5:SetLabelObject(im)
	Duel.RegisterEffect(ge5,0)
end
end

EDO_LIBS["c420.lua"]=function() local _ENV=EDO_ENV
local _ENV=EDO_BOOT();--Anime Archtype
if not AnimeArchetype then
	AnimeArchetype = {}

	local MakeCheck=function(setcodes,archtable,extrafuncs)
		return function(c,sc,sumtype,playerid)
			sumtype=sumtype or 0
			playerid=playerid or PLAYER_NONE
			if extrafuncs then
				for _,func in pairs(extrafuncs) do
					if Card[func](c,sc,sumtype,playerid) then return true end
				end
			end
			if setcodes then
				for _,setcode in pairs(setcodes) do
					if c:IsSetCard(setcode,sc,sumtype,playerid) then return true end
				end
			end
			if archtable then
				if c:IsSummonCode(sc,sumtype,playerid,table.unpack(archtable)) then return true end
			end
			return false
		end
	end

	-- Alligator (Checked 13/05/2024)
	-- アリゲーター
	-- Graydle Alligator/Spawn Alligator/Dark Alligator/Toon Alligator/Lion Alligator
	AnimeArchetype.OCGAlligator={
		39984786,4611269,34479658,59383041,66451379
	}
	Card.IsAlligator=MakeCheck({0x502},AnimeArchetype.OCGAlligator)

	-- Angel (archetype) list to update
	-- 天使
	-- てんし
	-- Injection Fairy Lily/Machine Angel Ritual/Machine Angel Absolute Ritual
	-- Mechquipped Angineer/Ghostrick Angel of Mischief/Doma The Angel of Silence
	-- Angel of Zera/Winged Egg of New Life/Archlord Kristya
	-- Archlord Zerato/Rosaria, the Stately Fallen Angel/Harvest Angel of Wisdom/
	-- Soul of the Pure/Graceful Dice/Fairy's Hand Mirror
	-- Graceful Tear/Graceful Charity/Numinous Healer
	-- Cherubini, Black Angel of the Burning Abyss
	-- Fallen Angel of Roses/Muse-A/Queen Angel of Roses
	-- Tellus the Little Angel
	AnimeArchetype.OCGAngel={
		79575620,39996157,15914410,53334641,16972957,42216237,
		42418084,18378582,59509952,81146288,85399281,47852924,
		74137509,17653779,9032529,79571449,2130625,49674183,
		69992868,96470883,11398951,19280589
	}
	Card.IsAngel=MakeCheck({0x154a,0xef},AnimeArchetype.OCGAngel)

	-- Anti アンチ (Checked 13/05/2024)
	-- Dystopia the Despondent/Fortune Fairy Ann/Delta Crow - Anti Reverse/Anti-Alian
	Card.IsAnti=MakeCheck({0x503},{43583400,31683874,52085072,59839761})

	-- Assassin アサシン (Checked 13/05/2024)
	-- Ansatsu/Dark Hunter/Night Assailant
	-- Night Papilloperative/Gravekeeper's Assailant/Photon Papilloperative
	-- Raiden, Hand of the Lightsworn
	AnimeArchetype.OCGAssassin={
		48365709,19357125,16226786,
		2191144,25262697,28150174,
		77558536
	}
	Card.IsAssassin=MakeCheck({0x504},AnimeArchetype.OCGAssassin)

	-- Astral アストラル (Checked 13/05/2024)
	-- Astral Kuriboh/Astral Barrier/Astraltopia/RUM Astral Force
	Card.IsAstral=MakeCheck({0x505},{64591429,37053871,69852487,45950291})

	-- Atlandis アトランタル (Checked 13/05/2024)
	-- Number C6: Chronomaly Chaos Atlandis/Number 6: Chronomaly Atlandis
	Card.IsAtlandis=MakeCheck({0x506},{9161357,6387204})

	-- Blackwing Tamer (Checked 13/05/2024)
	-- ＢＦＴ
	-- ブラックフェザーテイマー
	-- Blackwing Tamer - Obsidian Hawk Joe
	Card.IsBlackwingTamer=MakeCheck({0x2033},{81983656})

	-- Butterfly (Checked 13/05/2024)
	-- 蝶
	-- ちょう
	-- Blazewing Butterfly/Flower Cardian Boardefly/Flower Cardian Peony with Butterfly
	-- Butterfly Dagger - Elma
	AnimeArchetype.OCGButterfly={
		16984449,69243953,57261568,3966653
	}
	Card.IsButterfly=MakeCheck({0x50c},AnimeArchetype.OCGButterfly,{"IsPhantomButterfly"})

	-- Phantom Butterfly (Checked 13/05/2024)
	-- 幻蝶
	-- げんちょう
	-- Butterspy Protection
	AnimeArchetype.OCGPhantomButterfly={
		63630268
	}
	Card.IsPhantomButterfly=MakeCheck({0x150c,0x6a},AnimeArchetype.OCGPhantomButterfly)

	-- C (archetype) (Checked 13/05/2024)
	-- Ｃ
	-- カオス
	-- is "C" or Cxyz or Cnumber
	-- Number iC1000: Numeronius Numeronia
	AnimeArchetype.OCGC={
		15862758
	}
	Card.IsC=MakeCheck({0x1048,0x1073,0x568},AnimeArchetype.OCGC)

	-- Cat キャット (Checked 13/05/2024)
	-- Advanced Crystal Beast Amethyst Cat/Infernity Wildcat
	-- Cat Shark/Nekogal #2/Mimicat
	-- Nine-Lives Cat/Number 29/Watch Cat
	-- Fluffal Cat/
	-- Bellcat Fighter
	-- Crystal Beast Amethyst Cat/Majespecter Cat - Nekomata
	-- Magicat/Catnipped Kitty/Lunalight Cat Dancer
	-- Lunalight Blue Cat/Rescue Cat/Lock Cat
	AnimeArchetype.OCGCat={
		19963185,74148483,28981598,54191698,70975131,
		84224627,43352213,88032456,2729285,
		22953211,32933942,5506791,25531465,
		96501677,51777272,11439455,14878871,52346240
	}
	Card.IsCat=MakeCheck({0x50e},AnimeArchetype.OCGCat)

	-- Celestial (Checked 13/05/2024)
	-- 天輪
	-- てんりん
	-- Celestial Double Star Shaman/Guiding Light
	Card.IsCelestial=MakeCheck({0x254a},{69865139,25472513})

	-- Cicada (Checked 13/05/2024)
	-- 蝉
	-- せみ
	-- Number 3: Cicada King, Oily Cicada, Dream Cicada
	Card.IsCicada=MakeCheck({0x50f},{4997565,79663524,5068132})

	-- Champion (Checked 13/05/2024)
	-- 王者
	-- おうじゃ
	-- Champion's Vigilance, Absolute King - Megaplunder
	Card.IsChampion=MakeCheck({0x152f},{82382815,27553701})

	-- Clear クリアー (checked 07/29/2024)
	-- Clear Vice Dragon/Clear World/Clear Wall
	-- Clear Cube/Clear Phantom/Clear Rage Golem/Clear Vicious Knight
	AnimeArchetype.OCGClear={
		97811903,82044279,33900648,6089145,33506331,
		70717628,7102732,70095046
	}
	Card.IsClear=MakeCheck({0x510},AnimeArchetype.OCGClear)

	-- Comics Hero (Checked 13/05/2024)
	-- ＣＨ
	-- コミックヒーロー
	-- CXyz Comics Hero Legend Arthur/Comics Hero King Arthur
	Card.IsComicsHero=MakeCheck({0x511},{77631175,13030280})

	-- Cubic Seed (Checked 13/05/2024)
	-- 方界胤
	-- ほうかいいん
	-- Vijam the cubic seed
	Card.IsCubicSeed=MakeCheck({0x10e3},{CARD_VIJAM})

	-- Dart ダーツ (Checked 13/05/2024)
	-- Fire Darts
	Card.IsDart=MakeCheck({0x513},{43061293})

	-- Dice (archetype)
	-- ダイス
	-- Speedroid Red-Eyed Dice/Speedroid Tri-Eyed Dice/Dice Armadillo
	-- Dice Try!/Dice Jar/Dice Roll Battle
	-- Dice Re-Roll
	AnimeArchetype.OCGDice={
		16725505,27660735,69893315,59905358,3549275,88482761,
		83241722
	}
	Card.IsDice=MakeCheck({0x514},AnimeArchetype.OCGDice)

	-- Darkness  (Checked 13/05/2024)
	-- ダークネス
	-- Cyberdarkness Dragon/Darkness Metal, the Dragon of Dark Steel/Malevolent Mech - Goku En/Simorgh of Darkness
	-- Umbral Soul/Darkness Destroyer/Darkness Neosphere/Hunter of Black Feathers
	-- D/D/D Super Doom King Dark Armageddon/F.A. Dark Dragster/Light and Darkness Dragon/Light and Darkness Dragon Lord
	-- Red-Eyes Darkness Dragon Red-Eyes Darkness Metal Dragon
	AnimeArchetype.OCGDarkness={
		18967507,79266769,31571902,22586618,
		86229493,93709215,60417395,73018302,
		18897163,6764709,47297616,19652159,
		96561011,88264978
	}
	Card.IsDarkness=MakeCheck({0x316},AnimeArchetype.OCGDarkness)

	-- Dog ドッグ (Checked 13/05/2024)
	-- Assault Dog/Mad Dog of Darkness/Ancient Gear Hunting Hound
	-- Performapal Bubblebowwow/Alien Dog/Guard Dog
	-- Kozmo DOG Fighter/G Golem Pebble Dog/Skull Dog Marron/
	-- S-Force Dog Tag/Wind-Up Dog/Chain Dog
	-- D/D Dog/Nin-Ken Dog/Watch Dog
	-- Fluffal Dog/Flamvell Firedog/Wroughtweiler
	-- Magidog/Mecha-Dog Marron
	AnimeArchetype.OCGDog={
		72714226,79182538,42878636,34379489,15475415,57346400,
		29491334,25273572,86652646,65479980,12076263,96930127,
		32349062,11987744,86889202,39246582,23297235,6480253,
		47929865,94667532
	}
	Card.IsDog=MakeCheck({0x516},AnimeArchetype.OCGDog)

	-- Doll ドール (Checked 13/05/2024)
	-- Aqua Madoor/Tribute Doll/Conquistador of the Golden Land
	-- Malice Doll of Demise/Gimmick Puppet Chimera Doll/Gimmick Puppet Gigantes Doll
	-- Gimmick Puppet Dreary Doll/Gimmick Puppet Bisque Doll/Gimmick Puppet Bloody Doll
	-- Gimmick Puppet Magnet Doll/Tindangle Dholes/Impcantation Candoll
	-- Neo Aqua Madoor/Glacier Aqua Madoor/Rogue Doll
	-- Lightray Madoor
	AnimeArchetype.OCGDoll={
		85639257,2903036,20590515,
		72657739,97520532,7593748,
		92418590,79086452,63825486,
		39806198,12678601,53303460,
		49563947,11449436,91939608,
		82579942
	}
	Card.IsDoll=MakeCheck({0x517,0x9d,0x15c},AnimeArchetype.OCGDoll)

	-- Drone (Checked 13/05/2024)
	-- ドローン
	--Star Drawing/Doron/SPYRAL GEAR - Drone
	AnimeArchetype.OCGDrone={
		24610207,756652,4474060
	}
	Card.IsDrone=MakeCheck({0x581},AnimeArchetype.OCGDrone)

	-- Druid ドルイド (Checked 13/05/2024)
	-- Secret Sect Druid Wid/Secret Sect Druid Dru/Bystial Druiswurm/Aurkus, Lightsworn Druid
	AnimeArchetype.OCGDruid={
		24062258,97064649,6637331,7183277
	}
	Card.IsDruid=MakeCheck({0x8c},AnimeArchetype.OCGDruid)

	-- Dyson ダイソン (Checked 13/05/2024)
	-- Number C9: Chaos Dyson Sphere/Number 9: Dyson Sphere
	Card.IsDyson=MakeCheck({0x519},{1992816,32559361})

	-- Earth (archetype) (to do)
	-- 地
	AnimeArchetype.OCGEarth={
		42685062,76052811,71564150,77827521,75375465,70595331,94773007,45042329,22082163,37970940,82140600,
		78783370,99426834,32360466,66500065,24294108,28120197,62966332,67494157,46372010,48934760,88696724,
		59820352,67105242,29934351,60866277,54407825,66788016,53778229,46181000,14258627,67113830,61468779,
		15545291,60229110,90502999,33970665,35762283,12247206,54109233,9628664,79109599,95993388,54976796,
		3136426,64681263,97612389,86016245,91020571,58601383,97204936,63465535,4587638,38296564,60627999,
		79569173,97169186,26381750,70156997,20590784,77428945,54762426,46918794,95220856,2084239,77754944,
		7443908,4997565
	}
	Card.IsEarth=MakeCheck({0x51a,SET_EARTHBOUND},AnimeArchetype.OCGEarth,{"IsHell"})

	--Earthbound Servant 地縛戒隷
	--Earthbound Servant Geo Gremlina/Earthbound Servant Geo Gremlina/Earthbound Servant Geo Gryphon/Earthbound Servant Geo Kraken
	--Earthbound Servant Geo Grasha
	AnimeArchetype.OCGEarthboundServant={
		8690387,33202303,44094981,45716579,71101678
	}
	Card.IsEarthboundServant=MakeCheck({0x2021},AnimeArchetype.OCGEarthboundServant)

	-- Elf エルフ
	-- Ghost Fairy Elfobia/Wing Egg Elf/Elf's Light
	-- Ancient Elf/ Kozmoll Dark Lady/Shining Elf/
	-- Mystical Fairy Elfuria/Prediction Princess Petalelf/Dancing Elf
	-- Dark Elf /Gemini Elf/Toon Gemini Elf/ Flelf
	-- Blackwing - Elphin the Raven/Mystical Elf/Gift of The Mystical Elf
	AnimeArchetype.OCGElf={
		44663232,98582704,39897277,93221206,97170107,85239662,
		68625727,59983499,21417692,69140098,42386471,61807040,
		11613567,15025844,98299011
	}
	Card.IsElf=MakeCheck({0x51b,0xe4},AnimeArchetype.OCGElf)

	-- Emissary of Darkness  (Checked 26/04/2025)
	-- 冥府の使者
	-- めいふのししゃ
	-- Gorz the Emissary of Darkness/Emissary of Darkness Token
	Card.IsEmissaryOfDarkness=MakeCheck({0x51c},{44330098,44330099})

	-- Fairy (archetype) フェアリー
	-- Ancient Fairy Dragon/CXyz Dark Fairy Cheer Girl/Nekogal #1
	-- Dancing Fairy/Fairy Archer/Fairy Cheer Girl
	-- Fairy Tail - Luna/Fairy Tail - Snow/Fairy Tail - Rella
	-- Fairy Tail - Sleeper/Fairy Dragon/Little Fairy
	-- Woodland Sprite
	AnimeArchetype.OCGFairy={
		25862681,23454876,1761063,90925163,48742406,51960178,
		86937530,55623480,52022648,42921475,20315854,45939611,
		6979239
	}
	Card.IsFairy=MakeCheck({0x51d},AnimeArchetype.OCGFairy)

	-- Forest (archetype)
	-- 森
	-- もり
	-- Ancient Forest/Witch of the Black Forest/Naturia Forest
	-- Forest/Yellow Baboon, Archer of the Forest/Murmur of the Forest
	-- Wood Remains/Wodan the Resident of the Forest
	-- Green Baboon, Defender of the Forest
	-- Wonko, Noble Knight of the Forest/Bat, the Forest Ninja
	AnimeArchetype.OCGForest={
		87624166,14015067,87430998,46668237,65303664,
		60398723,37322745,78010363,42883273,17733394,
		17832359,80447641
	}
	Card.IsForest=MakeCheck({0x51f,SET_MYSTICAL_BEAST_OF_THE_FOREST,SET_MYSTICAL_SPIRIT_OF_THE_FOREST,SET_WHITE_FOREST},AnimeArchetype.OCGForest)

	-- Gem-Knight Lady ジェムナイトレディ (Checked 13/05/2024)
	-- Gem-Knight Lady Brilliant Diamond/Gem-Knight Lady Lapis Lazuli/Gem-Knight Lady Rose Diamond
	Card.IsGemKnightLady=MakeCheck({0x3047},{47611119,19355597,55610199})

	-- Gorgonic (Checked 13/05/2024)
	-- ゴルゴニック
	-- Gorgonic Gargoyle/Gorgonic Guardian/Gorgonic Ghoul
	-- Gorgonic Cerberus/Gorgonic Golem
	AnimeArchetype.OCGGorgonic={
		64379261,84401683,37984162,37168514,90764875
	}
	Card.IsGorgonic=MakeCheck({0x522},AnimeArchetype.OCGGorgonic)
	-- Goyo ゴヨウ (Checked 13/05/2024)
	-- Brotherhood of the Fire Fist - Coyote/Goyo Emperor/Goyo Guardian
	-- Goyo King/Goyo Chaser/Goyo Defender
	-- Goyo Predator
	AnimeArchetype.OCGGoyo={
		49785720,59255742,7391448,84305651,63364266,58901502,
		98637386
	}
	Card.IsGoyo=MakeCheck({0x523},AnimeArchetype.OCGGoyo)

	-- Granel (Checked 13/05/2024)
	-- グランエル
	Card.IsGranel=MakeCheck({0x524},{2137678,4545683})

	-- Hand (archetype) ハンド
	-- Ice Hand/Ancient Gear Fist/Performapal Sleight Hand Magician
	-- Number C106: Giant Red Hand/Koa'ki Meiru Powerhand/Comic Hand
	-- Kaminote Blow/The Judgement Hand/Number 106: Giant Hand
	-- Phantom Hand/Fire Hand/Prominence Hand
	-- Magic Hand/Rocket Hand/Hundred Eyes Dragon
	-- Left-Hand Shark/Right-Hand Shark

	AnimeArchetype.OCGHand={
		95929069,40830387,20403123,55888045,19642889,33453260,
		97570038,28003512,63746411,40555959,68535320,21414674,
		22530212,13317419,95453143,47840168,11845050
	}
	Card.IsHand=MakeCheck({0x527},AnimeArchetype.OCGHand)

	-- Heavy Industry  (Checked 13/05/2024)
	-- 重機
	-- じゅうき
	-- Digvorzhak, King of Heavy Industry/Heavy Freight Train Derricrane/Jumbo Drill
	AnimeArchetype.OCGHeavyIndustry={
		42851643,29515122,13647631
	}
	Card.IsHeavyIndustry=MakeCheck({0x529},AnimeArchetype.OCGHeavyIndustry)

	-- Hell
	-- 地獄
	-- ヘル
	-- Hundred-Footed Horror/Chthonian Soldier/Mefist the Infernal General
	-- Hellfire Spearsman - Ghost Lancer/Ghost Sleeper/Ghost Wyvern
	AnimeArchetype.OCGHell={
		36029076,46820049,50916353,64104037,99370594,61103515
	}
	Card.IsHell=MakeCheck({0x567},AnimeArchetype.OCGHell)

	-- Heraldic (Checked 13/05/2024)
	-- 紋章
	-- もんしょう
	-- Number 18: Heraldry Patriarch/Number 8: Heraldic King Genom-Heritage/Medallion of the Ice Barrier

	-- Heraldic
	Card.IsHeraldic=MakeCheck({0x566,0x76},{23649496,47387961})


	-- Hunder サンダー
	-- Ally of Justice Thunder Armor/Evilswarm Thunderbird/Elemental HERO Thunder Giant
	-- Mahunder/Pahunder/Brohunder
	-- Sishunder/Phantom Beast Thunder-Pegasus/Gouki Thunder Ogre/
	-- Thunder End Dragon/Thunder Kid/Thunder Crash/
	-- Thunder Short/ Thunder Sea Horse/Thunder Dragon/
	-- Raigeki Break/Raigeki Bottle/Raigeki
	-- Thunder Unicorn/Twin-Headed Thunder Dragon/D/D/D Gust King Alexander /
	-- D/D/D Gust High King Alexander / Number 91: Thunder Spark Dragon/ Black Thunder
	-- Blizzard Thunderbird/Blue Thunder T-45 Mega Thunderball/
	-- Thunder King, the Lightningstrike Kaiju
	AnimeArchetype.OCGHunder={
		71438011,78663366,21524779,84530620,27217742,57019473,
		34961968,15510988,69196160,20264508,48049769,31786629,
		52833089,50920465,14089428,21817254,48770333,61204971,
		30010480,698785,77506119,54752875,6766208,987311,
		84417082,4178474,11741041,12580477
	}
	Card.IsHunder=MakeCheck({0x565},AnimeArchetype.OCGHunder)

	-- Inu 犬 (Checked 13/05/2024)
	-- Mad Dog of Darkness/Ancient Gear Hunting Hound/Bownty/Caninetaur
	-- Skull Dog Marron/Don't Slip, the Dogs of War/Nin-Ken Dog/Watch Dog
	-- Zombowwow/Doomdog Octhros/Outstanding Dog Marron

	-- Outstanding Dog Mary/Mecha-Dog Marron/Yokotuner
	AnimeArchetype.OCGInu={
		79182538,42878636,55351724,91754175,
		86652646,65938950,11987744,86889202,
		27971137,58616392,11548522,
		71583486,94667532,27750191
	}
	Card.IsInu=MakeCheck({0x52a},AnimeArchetype.OCGInu)

	-- Ivy アイヴィ (Checked 13/05/2024)
	-- Wall of Ivy/Ivy Shackles/Ivy Token
	AnimeArchetype.OCGIvy={
		30069398,14730606,30069399
	}
	Card.IsIvy=MakeCheck({0x52b},AnimeArchetype.OCGIvy)

	-- Jester ジェスター (Checked 13/05/2024)
	-- Cluster Congester/Majester Paladin, the Ascending Dracoslayer/Jester Confit/Jester Lord
	AnimeArchetype.OCGJester={
		94703021,72992744,8487449,88722973,
	}
	Card.IsJester=MakeCheck({0x52c},AnimeArchetype.OCGJester)

	-- Jutte ジュッテ (Checked 13/05/2024)
	-- Jutte Fighter
	Card.IsJutte=MakeCheck({0x52d},{60410769})

	-- King (not finished)
	-- 王
	-- おう
	-- Brron, Mad King of Dark World/The Furious Sea King/Zeman the Ape King
	-- Hot Red Dragon Archfiend King Calamity/Royal Decree
	-- Royal Decree/Royal Decree/Royal Writ of Taxation
	-- Royal Oppression/Imperial Order/Imperial Iron Wall
	-- Royal Prison/Royal Tribute/Pharaoh's Treasure
	-- Pharaonic Protector/Temple of the Kings/Necrovalley
	-- Curse of Royal/King Tiger Wanghu/King's Consonance
	-- King's Consonance/Protector of the Throne/Invader of the Throne
	-- Guardian of the Throne Room/Trial of the Princesses
	-- Royal Keeper/Trap of the Imperial Tomb/Royal Magical Library
	-- Brotherhood of the Fire Fist - Tiger King/Gash the Dust Lord
	-- Number C65: King Overfiend/The Twin Kings, Founders of the Empire/Machine King
	-- Machine King - 3000 B.C./Machine King Prototype/Magical King Moonstar
	-- Barbaroid, the Ultimate Battle Machine/Unformed Void/Amorphactor Pain, the Imagination Dracoverlord
	-- Phantom King Hydride/Gazelle the King of Mythical Beasts/Queen of Autumn Leaves
	-- Ice Queen/Pumpking the King of Ghosts/Lich Lord, King of the Underworld
	-- King Pyron/Demise, King of Armageddon
	-- Dark King of the Abyss/Abyssal Kingshark/Machine Lord Ür
	-- Alector, Sovereign of Birds/Beast King Barbaros/Leo, the Keeper of the Sacred Tree
	-- Sacred Noble Knight of King Artorigus/Endymion, the Master Magician/Digvorzhak, King of Heavy Industry
	-- Beast Machine King Barbaros Ür/Queen's Bodyguard/Queen's Bodyguard
	-- Queen's Pawn/Skull Archfiend of Lightning/Emperor of the Land and Sea
	-- Artorigus, King of the Noble Knights/Gwenhwyfar, Queen of Noble Arms/Hieratic Dragon King of Atum
	-- Absolute King Back Jack/Big Eye/Superancient Deepsea King Coelacanth
	-- Super Quantal Mech King Great Magnus/Princess of Tsurugi
	-- Shinato, King of a Higher Plane/Dark Highlander/Celestial Wolf Lord, Blue Sirius
	-- D/D/D Destiny King Zero Laplace
	-- D/D/D Oblivion King Abyss Ragnarok
	-- D/D/D Chaos King Apocalypse
	-- D/D/D Dragonbane King Beowulf
	-- D/D/D Doom King Armageddon
	-- D/D/D Gust High King Executive Alexander
	-- D/D/D Oracle King d'Arc
	-- D/D/D Cursed King Siegfried
	-- D/D/D Supreme King Kaiser
	-- D/D/D Duo-Dawn King Kali Yuga
	-- D/D/D Marksman King Tell
	-- D/D/D Superdoom King Purplish Armageddon
	-- D/D/D Wave King Caesar
	-- D/D/D Wave Oblivion King Caesar Ragnarok
	-- D/D/D Wave High King Executive Caesar
	-- D/D/D Dragon King Pendragon
	-- D/D/D Rebel King Leonidas
	-- D/D/D Stone King Darius
	-- D/D/D Flame King Genghis
	-- D/D/D Flame High King Executive Genghis
	-- D/D/D Gust King Alexander
	-- Vennominon the King of Poisonous Snakes/Number 8: Heraldic King Genom-Heritage/Rise to Full Height
	-- King of the Swamp/Beastking of the Swamps/Imperial Tombs of Necrovalley
	-- Coach King Giantrainer/Coach Captain Bearman
	-- Morph King Stygi-Gel/Number 3: Cicada King
	-- Red Lotus King, Flame Crime

	-- archtype:Fire King/Supreme King/Monarch (spell/trap)/Dracoverlord
	AnimeArchetype.OCGKing={
		60990740,13662809,44223284,17573739,89832901,41925941,78651105,19028307,99426834,16768387,6214884,67136033,
		2926176,21686473,47198668,56619314,74069667,92536468,73360025,53375573,53982768,72426662,29424328,11250655,
		68400115,40732515,57274196,45425051,10833828,18710707,30646525,19012345,5818798,22910685,47879985,19748583,
		64514622,14462257,30459350,61740673,90434657,3056267,20438745,83986578,79109599,24590232,55818463,46700124,
		70406920,89222931,96938777,21223277,54702678,34408491,96381979,32995007,30741334,44852429,8463720,15939229,
		74583607,987311,71612253,82956492,51497409,3758046,75326861,70583986,29515122,28290705,27337596,62242678,
		35058857,CARD_NECROVALLEY,47387961,6901008,18891691,63571750,89959682,43791861,51371017,82213171,10071456,29155212,
		4179849,71411377,5901497,58477767,19254117,33950246,51452091,16509093,93016201,26586849,56058888,72405967,
		86742443,86327225,61370518,88307361,29762407,80955168,72709014,24857466,52589809,5309481,10613952,84025439,
		38180759,22858242,85457355,4997565,19299793
	}
	Card.IsKing=MakeCheck({0x52f,0xf8,0x81,0xda},AnimeArchetype.OCGKing,{"IsChampion"})

	-- Knight (not finished) ナイト
	-- Arcana Knight Joker/Dark Titan of Terror/Ancient Gear Knight
	-- Arma Knight/Arcanite Magician/ Arcanite Magician/Assault Mode
	-- D.D. Unicorn Knight/Insect Knight/Infernity Knight
	-- Evilswarm Nightmare/Serpent Night Dragon/Elemental HERO Neos Knight
	-- Airknight Parshath/Alien Ammonite/Ojama Knight
	-- Chronomaly Gordian Knot/Number C101: Silent Honor DARK/Kagemucha Knight
	-- Ganbara Knight/King's Knight/Gimmick Puppet Twilight Joker
	-- Gimmick Puppet Nightmare/Galaxy Knight/King's Knight
	-- Quick-Span Knight/Mirage Knight/Koa'ki Meiru Urnight
	-- Cockroach Knight/Dark Flare Knight/Copy Knight
	-- Command Knight/Ghostrick Night/Cipher Mirror Knight
	-- Succubus Knight/Big Belly Knight/Shine Knight
	-- Shadowknight Archfiend/Doomcaliber Knight/Night Express Knight
	-- Jade Knight/Jack's Knight/Jutte Fighter
	-- Skull Knight #2/Zubaba Knight/Divine Knight Ishzark
	-- Wind-Up Knight/Tasuke Knight/Tatakawa Knight
	-- Gaia Knight, the Force of Earth/XX-Saber Fulhelmknight/XX-Saber Boggart Knight
	-- D/D Nighthowl/Toy Knight/Dragunity Knight - Vajrayana
	-- Dragunity Knight - Gae Dearg/Dragunity Knight - Gae Bulg/Dragunity Knight - Trident
	-- Dragunity Knight - Barcha/Dragonic Knight/Night Assailant
	-- Night's End Sorcerer/Paladin of Photon Dragon/Paladin of Dark Dragon
	-- Paladin of White Dragon/Night Beam/Knight Day Grepher
	-- Night Dragolich/Night Papilloperative/Nightmare Scorpion
	-- Theban Nightmare/Nightmare Archfiends/Nightmare Horse
	-- Reaper on the Nightmare/Night Lizard/Twilight Rose Knight
	-- Number 101: Silent Honor ARK/Number 47: Nightmare Shark/
	-- Supreme Arcanite Magician/Valkyrian Knight/Royal Knight of the Ice Barrier
	-- Vivid Knight/Pixie Knight/Familiar Knight
	-- Paladin of the Cursed Dragon/Dark Magician Knight/Blade Knight
	-- Penguin Knight/Nightmare Penguin/Seiyaryu/Avenging Knight Parshath
	-- Dragon Master Knight/Mermaid Knight/Midnight Fiend
	-- Super Roboyarou/Red-Eyes Metal Knight Gearfried/Fossil Warrior Skull Knight


	-- Shell Knight/Ice Knight

	-- TellarKnight/Igknight/Gem-Knight
	AnimeArchetype.OCGKnight={
		24435369,83678433,1412158,85651167,89494469,39303359,36151751,14553285,95291684,35052053,
		71341529,66516792,18036057,652362,72837335,19353570,24291651,64788463,92821268,55204071,
		35950025,11287364,49217579,30936186,33413638,21843307,10375182,85827713,58383100,62873545,
		55291359,32696942,86952477,9603356,78700060,51126152,44364207,90876561,60410769,15653824,
		97896503,57902462,80538728,86039057,18444902,78422252,5998840,48210156,1826676,38109772,
		16226786,36107810,85346853,71408082,73398797,89882100,15767889,88724332,88643173,51838385,
		42956963,59290628,78402798,6150044,31924889,359563,72926163,40391316,12744567,97204936,
		21249921,34116027,900787,80159717,25682811,2191144,85684223,48739166,2986553,31320433,
		99348756,66661678,52575195,35429292,89731911,68670547,50725996,39507162,36039163,81306586,
		6740720,69514125,59531356,10163855,99328137
	}
	Card.IsKnight=MakeCheck({0x530,0x1047,0x9c,0xc8},AnimeArchetype.OCGKnight)

	-- Lamp ランプ (Checked 13/05/2024, need id to be ordered)
	-- Epurrely Plump/Performapal Trump Witch/Performapal Trump Girl/Mech Mole Zombie
	-- Dracoon Lamp/Fish Lamp/F.A. Circuit OFf-road grand Prix
	-- F.A. Circuit Grand Prix/F.A. City Grand Prix
	-- Prank-Kids Lampsies /Ancient Lamp/Mystic Lamp
	-- Lord of the Lamp/La Jinn the Mystical Genie of the Lamp
	AnimeArchetype.OCGLamp={
		24434049,54912977,97590747,98049915,
		42596828,35834119,2144946,
		39838559,1061200,
		99510761,91584698,
		42002073,63545455,18236002
	}
	Card.IsLamp=MakeCheck({0x532},AnimeArchetype.OCGLamp)

	-- Landstar ランドスター (Checked 13/05/2024)
	-- Comrade Swordsman of Landstar/Swordsman of Landstar
	Card.IsLandstar=MakeCheck({0x533},{3573512,83602069})

	-- Line Monster ラインモンスター (Checked 13/05/2024)
	-- Number 72: Shogi Rook/Shogi Knight/Shogi Lance
	AnimeArchetype.OCGLineMonster={
		32476434,41493640,75253697
	}
	Card.IsLineMonster=MakeCheck({0x564},AnimeArchetype.OCGLineMonster)

	-- Mantis カマキリ (need to be discussed, cards used with it in the manga don't have the mantis string)
	-- Empress Mantis,Praying Mantis,Guard Mantis
	AnimeArchetype.OCGMantis={
		58818411,31600513,53754104
	}
	Card.IsMantis=MakeCheck({0x535},AnimeArchetype.OCGMantis)

	-- Mask  (Checked 13/05/2024)
	-- 仮面 (base)
	-- かめん (ruby)
	-- Mask of Restrict/Grand Tiki Elder/Masked Clown
	-- Masked Beast Des Gardius/Curse of the Masked Beast/The Masked Beast
	-- Masked Sorcerer/Mask of Brutality/Mask of Weakness
	-- Mask of the Accursed/Tutan Mask/Toon Masked Sorcerer
	-- Mask of Dispel/Mask of Darkness/The Mask of Remnants
	AnimeArchetype.OCGMask={
		29549364,13676474,77581312,48948935,94377247,
		49064413,10189126,82432018,57882509,56948373,
		3149764,16392422,20765952,28933734,22610082
	}
	Card.IsMask=MakeCheck({0x583},AnimeArchetype.OCGMask)

	-- Melodious Songstress (Checked 13/05/2024)
	-- 幻奏の歌姫
	-- げんそうのうたひめ
	-- Couplet the Melodious Songstress/Soprano the Melodious Songstress/Solo the Melodious Songstress/Refrain the Melodious Songstress
	Card.IsMelodiousSongtress=MakeCheck({0x209b},{90276649,14763299,62895219,64881644})

	-- Motor モーター (Checked 13/05/2024)
	-- Fiendish Engine Ω/Battlin' Boxer Promoter/Motor Shell/Motor Frenzy
	Card.IsMotor=MakeCheck({0x537},{82556058,83315222,78394032,77672444})

	-- Neko 猫
	-- Dark Cat with White Tail/Kinka-byo/Black Cat-astrophe
	-- Ghostrick Nekomusume/Nine-Lives Cat/Watch Cat/A Cat of Ill Omen/
	-- Lunalight Cat Dancer/Lunalight Blue Cat/Quantum Cat/Shamisen Samsara Sorrowcat
	AnimeArchetype.OCGNeko={
		8634636,45452224,67381587,
		24101897,28981598,70975131,24140059,
		51777272,11439455,87772572,46057733
	}
	Card.IsNeko=MakeCheck({0x538},AnimeArchetype.OCGNeko)

	-- Number 39: Utopia (archetype)
	-- Ｎｏ．３９ 希望皇ホープ
	-- ナンバーズ３９ きぼうおうホープ
	-- Number S39: Utopia the Lightning/Number S39: Utopia Prime/Number 39: Utopia
	-- Number 39: Utopia Double/Number 39: Utopia Rising/Number 39: Utopia Roots
	AnimeArchetype.OCGN39Utopia={
		56832966,86532744,84013237,
		62517849,93777634,84124261
	}
	Card.IsN39Utopia=MakeCheck({0x539},AnimeArchetype.OCGN39Utopia,{"IsCN39UtopiaRay"})

	-- Number C39: Utopia (archetype)
	-- ＣＮｏ．３９ 希望皇ホープレイ
	-- カオスナンバーズ３９ きぼうおうホープレイ
	-- Number C39: Utopia Ray/Number C39: Utopia Ray Victory/Number C39: Utopia Ray V
	AnimeArchetype.OCGCN39UtopiaRay={
		56840427,87911394,66970002
	}
	Card.IsCN39UtopiaRay=MakeCheck({0x1539},AnimeArchetype.OCGCN39UtopiaRay)

	-- Papillon パピヨン (Checked 13/05/2024)
	-- Starlit Papillon/Seraphim Papillon
	-- Moonlit Papillon/Rose Papillon
	Card.IsPapillon=MakeCheck({0x53c},{92341815,91140491,16366944,8910240})

	-- Parasite パラサイト (Checked 13/05/2024)
	-- Graydle Parasite/Fusion Parasite
	Card.IsParasite=MakeCheck({0x53d},{49966595,6205579})

	-- Pixie (not finished)
	-- 妖精
	-- ようせい
	-- Ghost Fairy Elfobia/Fairy of the Fountain/Prickle Fairy
	-- Dreamsprite/Mystical Fairy Elfuria/Star Grail Fairy Ries
	-- Super Quantal Fairy Alphan/Rose Fairy/Fairy King Albverdich
	-- Fairy King Truesdale/Fairy Knight Ingunar/Fairy's Gift/
	-- Fairy Wind/Ancient Pixie Dragon
	AnimeArchetype.OCGPixie={
		44663232,81563416,91559748,8687195,85239662,21893603,
		90925163,58753372,44125452,42921475,52022648,55623480,
		86937530,45425051,28290705,19684740,68401546,73507661,
		4179255
	}
	Card.IsPixie=MakeCheck({0x53e},AnimeArchetype.OCGPixie)

	-- Priestess (Checked 13/05/2024,id to order)
	-- 巫女
	-- みこ
	-- Priestess with Eyes of Blue/Maiden of the Aqua/Winda, Priestess of Gusto
	-- Time Maiden/Star Grail-Bearing Priestess/Ariel, Priestess of the Nekroz/
	-- Gravekeeper's Priestess/Shinonome the Vaylantz Priestess
	AnimeArchetype.OCGPriestess={
		95511642,56827051,3381441,
		27107590,36734924,54455435,
		17214465,49131917
	}
	Card.IsPriestess=MakeCheck({0x53f},AnimeArchetype.OCGPriestess)

	-- Raccoon (not finished) 狸
	-- Baby Raccoon Tantan/Baby Raccoon Ponpoko/Turtle Raccoon
	-- Number 64: Ronin Raccoon Sandayu/Kagemusha Raccoon Token
	AnimeArchetype.OCGRacoon={
		92729410,28118128,39972130,39972129,17441953
	}
	Card.IsRaccoon=MakeCheck({0x542},AnimeArchetype.OCGRacoon)

	-- Red (archetype) レッド   (Last updated on 16th Apr 2020)
	-- Sub-archetype: Red-Eyes/Red Dragon Archfiend
	-- U.A. Dreadnought Dunker/Vampire Red Baron/Xtra HERO Dread Decimator/Eternal Dread
	-- Ojama Red/Number C106: Giant Red Hand/Construction Train Signal Red/The Wicked Dreadroot
	-- Red Carpet/Red Cocoon/Red Supernova Dragon/Red Nova Dragon
	-- Red Familiar/Red Rain/Red Screen/SPYRAL GEAR - Big Red
	-- Noble Knight Medraut/Dark Red Enchanter/Super Quantum Red Layer/Destiny HERO - Dreadmaster
	-- Destiny HERO - Dread Servant/Dread Dragon/Number 27: Dreadnought Dreadnoid/Red Warg
	-- Akakieisu/Red Gadget/Red Gardna/Opticlops
	-- Red Sprinter/Red Supremacy/Red Duston/Tyhone #2
	-- Crimson Ninja/Red Nova/Red Medicine/Red Mirror
	-- Red Rising Dragon/Red Resonator/Red Reboot/Emergeroid Call
	-- Red Rose Dragon/Red Wyvern/Lord of the Red/Hundred Eyes Dragon
	AnimeArchetype.OCGRed={
		71279983,6917479,63813056,35787450,
		37132349,55888045,34475451,62180201,
		41197012,2542230,99585850,97489701,
		8372133,5376159,18634367,30979619,
		59057152,45462639,59975920,40591390,
		36625827,51925772,8387138,45313993,
		38035986,86445415,72318602,14531242,
		14886469,50584941,61019812,56789759,
		14618326,21142671,38199696,8706701,
		66141736,40975574,23002292,70628672,
		26118970,76547525,19025379,95453143
	}
	Card.IsRed=MakeCheck({0x543,0x3b,0x1045},AnimeArchetype.OCGRed)

	-- Seal (Checked 13/05/2024)
	-- 封じ
	-- ふうじ
	-- Mask of Restrict/Block Attack/Stop Defense
	-- Anti-Spell Fragrance
	AnimeArchetype.OCGSeal={
		63102017,29549364,25880422,58921041,
	}
	Card.IsSeal=MakeCheck({0x545},AnimeArchetype.OCGSeal)

	-- Shaman シャーマン (Checked 13/05/2024)
	-- Amazoness Spiritualist/Elemental HERO Necroid Shaman/Sylvan Sagequoia/The Legendary Fisherman
	-- The Legendary Fisherman III/The Legendary Fisherman II/Lumina, Twilightsworn Shaman
	-- Neo Flamvell Shaman/Rose Shaman
	AnimeArchetype.OCGShaman={
		97870394,81003500,10530913,3643300,44968687,19801646,56166150,
		39761138,2752099
	}
	Card.IsShaman=MakeCheck({0x546},AnimeArchetype.OCGShaman)

	-- Shark (archetype)  (Last updated by 23rd Apr 2020)
	-- シャーク
	-- Eagle Shark/Valiant Shark Lancer/Hyper-Ancient Shark Megalodon
	-- Number C32: Shark Drake Veiss/Buzzsaw Shark
	-- Shark Caesar/Cat Shark/Gazer Shark
	-- Cyber Shark/Shark Stickers/Shark Cruiser
	-- Shark Fortress/Sharkraken/Abyssal Kingshark
	-- Scrap Shark/Spear Shark/Saber Shark
	-- Submersible Carrier Aero Shark/Brandish Mecha Shark Cannon/Wind-Up Shark
	-- Double Fin Shark/Double Shark/Corroding Shark
	-- Depth Shark/Number 37: Hope Woven Dragon Spider Shark/Number 32: Shark Drake
	-- Number 71: Rebarian Shark/Number 47: Nightmare Shark/Hammer Shark
	-- Bahamut Shark/Panther Shark/Mermaid Shark
	-- Metabo-Shark/Left-Hand Shark/Lantern Shark/Right-Hand Shark
	AnimeArchetype.OCGShark={
		7500772,23672629,10532969,49221191,7150545,14306092,
		84224627,23536866,32393580,20838380,20358953,50449881,
		71923655,44223284,69155991,70655556,63193879,5014629,
		51227866,25484449,64319467,17643265,34290067,37798171,
		37279508,65676461,59479050,31320433,17201174,440556,
		70101178,87047161,37792478,47840168,70156946,11845050
	}
	Card.IsShark=MakeCheck({0x547},AnimeArchetype.OCGShark)

	-- Shining (not finished) シャイニング
	-- Elemental HERO The Shining/Elemental HERO Shining Phoenix Enforcer/Elemental HERO Shining Flare Wingman
	-- Leeching the Light/SZW - Fenrir Sword/Shining Hope Road
	-- Radiant Mirror Force/Number 104: Masquerade/Blue-Eyes Shining Dragon
	AnimeArchetype.OCGShining={
		22061412,88820235,25366484,62829077,53347303,90263923,12927849,21481146,2061963
		-- Number S
	}
	Card.IsShining=MakeCheck({0x548,0x2048},AnimeArchetype.OCGShining)

	-- Skiel (Checked 13/05/2024)
	-- スキエル
	Card.IsSkiel=MakeCheck({0x549},{31930787,75733063})

	-- Sky (not finished)
	-- 天
	-- てん
	-- Fire Formation - Tenki/Fire Formation - Tenken/Fire Formation - Tensu
	-- Fire Formation - Tensen/Slifer the Sky Dragon/Injection Fairy Lily
	-- Number C9: Chaos Dyson Sphere/Crow Goblin/Absorbing Kid from the Sky
	-- Earthshattering Event/Great Long Nose/Phantasm Spiral Assault
	-- Cyber Angel Idaten/Cyber Angel Benten/Balance of Judgment
	-- Grand Horn of Heaven/Horn of Heaven/Black Horn of Heaven
	-- A Wild Monster Appears!/Gaia Drake, the Universal Force/Needle Ceiling
	-- Unification/Tenkabito Shien/Ascension Sky Dragon
	-- The Fountain in the Sky/Sky Iris/Zeradias, Herald of Heaven
	-- The Sanctuary in the Sky/Cards from the Sky/Goblin Fan
	-- Dark Highlander/Sky Galloping Gaia the Dragon Champion/Lullaby of Obedience
	-- Beginning of Heaven and Earth/Ehther the Heavenly Monarch/Edea the Heavenly Squire
	-- Divine Wrath/Convulsion of Nature/Sky Scourge Invicil
	-- Sky Scourge Enrise/Sky Scourge Norleras/Tenmataitei
	-- Noble Arms of Destiny/Card of Sanctity/Celestial Wolf Lord, Blue Sirius
	-- Number 9: Dyson Sphere/Number 44: Sky Pegasus/Blustering Winds
	-- Blackwing - Jetstream the Blue Sky/Blackwing - Hillen the Tengu-wind
	-- Ancient Brain/World of Prophecy/Reborn Tengu/Rose Bell of Revelation
	-- Nordic Ascendant/Skyscraper/Tenma the Sky Star/Kaiki the Unity Star
	-- Crow Tengu/Piri Reis Map

	AnimeArchetype.OCGSky={
		49771608,42431843,67443336,32360466,50323155,3072808,87390067,22346472,42664989,54977057,62966332,77998771,
		77235086,3629090,49010598,54407825,95457011,96570609,92223641,4149689,1637760,39238953,38411870,7452945,
		97795930,10028593,86327225,27813661,11458071,48453776,74841885,10000020,41589166,90122655,95352218,23587624,
		29146185,37910722,32995007,75326861,58601383,1992816,80764541,23085002,32559361,2519690,12171659,80196387,
		33837653,60822251,64806765,33907039
	}
	Card.IsSky=MakeCheck({0x54a,0xf6,0x3042},AnimeArchetype.OCGSky,{"IsCelestial","IsAngel"})

	-- Slime スライム
	-- Slime Toad/Graydle Slime/Graydle Slime Jr.
	-- Jam Breeding Machine/Slime Token/Change Slime
	-- Jam Defender/D/D Swirl Slime/D/D Necro Slime
	-- Humanoid Slime/Magical Reflect Slime/Metal Reflect Slime
	-- Revival Jam/Egyptian God Slime/Reactor Slime
	-- Impcantation Chalislime
	AnimeArchetype.OCGSlime={
		68638985,20056760,80250319,21770260,21770261,79387393,18914778,
		21558682,45206713,72291412,46821314,3918345,26905245,31709826,
		42166000,79387392,65877963
	}
	Card.IsSlime=MakeCheck({0x54b},AnimeArchetype.OCGSlime)

	-- Sphere スフィア
	-- Abyss-sphere/Vylon Sphere/Number C9: Chaos Dyson Sphere
	-- The Atmosphere/Sphere of Chaos/Blast Sphere
	-- Daigusto Sphreez/Darkness Neosphere/Troposphere
	-- Transforming Sphere/Number 9: Dyson Sphere/Heliosphere Dragon
	-- Thought Ruler Archfiend/The Winged Dragon of Ra - Sphere Mode
	AnimeArchetype.OCGSphere={
		60202749,75886890,32559361,14466224,82693042,26302522,
		29552709,60417395,72144675,66094973,1992816,51043053,
		70780151,10000080
	}
	Card.IsSphere=MakeCheck({0x54c},AnimeArchetype.OCGSphere)

	--- Spirit (archetype) (Checked 13/05/2024)
	--- 精霊
	--- スピリット
	--- Blue-Eyes Spirit Dragon
	Card.IsSpirit=MakeCheck({0x54e},{CARD_BLUEEYES_SPIRIT})

	-- Starship スターシップ (Checked 13/05/2024)
	-- Starship Spy Plane
	-- Number 42: Galaxy Tomahawk
	Card.IsStarship=MakeCheck({0x54f},{15458892,10389142})

	-- Starving Venemy (Checked 13/05/2024)
	-- スターヴ・ヴェネミー
	-- Starving Venemy Lethal Dose Dragon/Starving Venemy Dragon
	Card.IsStarvingVenemy=MakeCheck({0x576},{22070401,93729065})

	-- Statue スタチュー (Checked 13/05/2024)
	-- Angel Statue - Azurune/Tiki Curse/Guardian Statue/Tiki Soul
	-- Dragon Statue
	AnimeArchetype.OCGStatue={
		44822037,75209824,3129635,49514333,9197735
	}
	Card.IsStatue=MakeCheck({0x550},AnimeArchetype.OCGStatue)

	-- Stone (Checked 13/05/2024)
	-- 岩石
	-- がんせき
	-- Boulder Tortoise/Giant Soldier of Stone/Rock Spirit/Sentry Soldier of Stone
	AnimeArchetype.OCGStone={
		9540040,13039848,82818645,57354389
	}
	Card.IsStone=MakeCheck({0x551},AnimeArchetype.OCGStone)

	-- Superheavy
	-- 超重
	-- ちょうじゅう

	-- Tachyon タキオン
	AnimeArchetype.OCGTachyon={
		-- Tachyon Transmigration, Tachyon Chaos Hole
		8038143,59650656
	}
	Card.IsTachyon=MakeCheck({0x555},AnimeArchetype.OCGTachyon,{"IsTachyonDragon"})

	-- Tachyon Dragon
	-- 時空竜
	-- タキオン・ドラゴン
	AnimeArchetype.OCGTachyonDragon={
		-- N107, CN107
		88177324,68396121
	}
	Card.IsTachyonDragon=MakeCheck({0x1555},AnimeArchetype.OCGTachyonDragon)

	-- Toy トイ
	-- Performapal Parrotrio/Stoic Challenge/Toy Knight/
	-- Divine Knight Ishzark/Toy Vendor/Toy Magician/
	-- Light Laser/Toy Parade


	AnimeArchetype.OCGToy={
		56675280,37364101,1826676,57902462,70245411,58132856,
		11471117,92607427
	}
	Card.IsToy=MakeCheck({0x559},AnimeArchetype.OCGToy)

	-- Toy (ARC-V archetype) トーイ (Checked 13/05/2024)
	Card.IsToyArcV=MakeCheck({0x558,0xad})

	--V (GX Archetype)
	AnimeArchetype.OCGV={
		97574404,62017867,96746083,51638941,21208154,62180201,57793869,88581108,58859575,84243274
		--LV, Vision HERO
	}
	Card.IsV=MakeCheck({0x55a,0x41,0x5008},AnimeArchetype.OCGV,{"Is_V_"})

	-- V (Zexal archetype)
	-- V
	-- ブイ

	-- Number C39: Utopia Ray V/V Salamander/V－LAN Hydra/V-LAN Token/Vain Betrayer
	Card.Is_V_=MakeCheck({0x155a},{33725002,66970002,13536606,13536607,94933468})

	--W
	-- Arcana Force XXI - The World/VW-Tiger Catapult/VWXYZ-Dragon Catapult Cannon
	-- Malefic Claw Stream/Malefic World/Earthbound Immortal Wiraqocha Rasca/
	-- W Nebula Meteorite/Ride of the Valkyries
	AnimeArchetype.OCGW={
		23846921,41181774,27564031,90075978,96300057,58859575,
		84243274,65687442
		--Windwitch/ ZW
	}
	Card.IsW=MakeCheck({0x56b,0xf0,0x107e},AnimeArchetype.OCGW)

	-- White ホワイト
	-- Great White/Cyberse Whitehat/Malefic Blue-Eyes White Dragon
	-- The All-Seeing White Tiger/Deep-Eyes White Dragon/ Paladin of White Dragon/
	-- Naturia White Oak/White Night Dragon/Blue-Eyes Alternative White Dragon/
	-- Blue-Eyes White Dragon/ The White Stone of Ancients/The White Stone of Legend/
	-- White Aura Dolphin/White Aura Biphamet/White Aura Whale/
	-- White Aura Monoceros/Whitefish Salvage/White Magical Hat/
	-- White Stingray/White Duston/White Dolphin/
	-- White Night Queen/White Ninja/White Howling/
	-- White Hole/White-Horned Dragon /White Potan
	-- White Moray/Lunalight White Rabbit
	-- White Mirror/White Sunfish/White Sardine/
	-- White Aura Porpoise/White Circle Reef/Arbitration of White
	AnimeArchetype.OCGWhite={
		13429800,46104361,9433350,
		32269855,22804410,73398797,
		24644634,79473793,38517737,
		CARD_BLUEEYES_W_DRAGON,71039903,79814787,
		78229193,89907227,5614808,
		63731062,63509474,15150365,
		49930315,3557275,92409659,
		20193924,1571945,62487836,
		43487744,73891874,98024118,
		84812868,32825095,84335863,
		19885332,52596406,98684051,
		46956301,21579049,57964143
	}
	Card.IsWhite=MakeCheck({0x55d},AnimeArchetype.OCGWhite)

	-- Wisel (Checked 13/05/2024)
	-- ワイゼル
	-- Meklord Emperor Wisel/Meklord Emperor Wisel - Synchro Absorption/Meklord Army of Wisel
	Card.IsWisel=MakeCheck({0x560},{68140974,30221870,39648965})

	--X
	AnimeArchetype.OCGX={
		18000338,69831560,5861892,61156777,55410871,87526784,98535702,21598948,71525232,5257687,37745919,81823360,81913510,
		46008667,40253382,11264180,3868277,58258899,48605591,12181376,93130021,62651957,86559484,30562585,28912357,19891310,
		84243274,2111707,91998119,99724761
		--CXyz, X-Saber
	}
	Card.IsX=MakeCheck({0x56c,0x1073,0x100d},AnimeArchetype.OCGX)

	--Y
	AnimeArchetype.OCGY={
		23915499,76895648,56111151,3912064,911883,14731897,65622692,81332143,84243274,2111707,91998119,25119460
		--PSYFrame
	}
	Card.IsY=MakeCheck({0x56d,0xc1},AnimeArchetype.OCGY)

	-- Yomi 黄泉 (Checked 13/05/2024)
	-- Treeborn Frog
	-- Yomi Ship
	AnimeArchetype.OCGYomi={
		12538374,51534754
	}
	Card.IsYomi=MakeCheck({0x563},AnimeArchetype.OCGYomi)


	--Z
	AnimeArchetype.OCGZ={
		50319138,95027497,29389368,64500000,62499965,30562585,51865604,65172015,40854197,27134689,84243274,91998119,99724761,25119460
		--ZW -
	}
	Card.IsZ=MakeCheck({0x56e,0x7e},AnimeArchetype.OCGZ)

	-- ∞ (Infinity)
	-- ∞
	-- インフィニティ
	-- Meklord Astro Mekanikle/Meklord Emperor Granel/Meklord Emperor Skiel/
	-- Meklord Emperor Wisel/Meklord Emperor Wisel - Synchro Absorption
	AnimeArchetype.OCGInfinity={
		63468625,4545683,31930787,68140974,30221870
	}
	Card.IsInfinity=MakeCheck({0x562},AnimeArchetype.OCGInfinity)

	-- Monarch
	-- 帝
	-- てい
	-- Mobius the Frost Monarch/Strike of the Monarchs/The First Monarch/Thestalos the Shadowfire Monarch
	-- Caius the Shadow Monarch/Granmarg the Mega Monarch/Escalation of the Monarchs
	-- March of the Monarchs/Pantheism of the Monarchs/Erebus the Underworld Monarch
	-- Mobius the Mega Monarch/Thestalos the Firestorm Monarch/The Monarchs Awaken
	-- Tenacity of the Monarchs/The Monarchs Erupt/Zaborg the Thunder Monarch
	-- The Prime Monarch/Kuraz the Light Monarch/Granmarg the Rock Monarch
	-- Return of the Monarchs/Angmarl the Fiendish Monarch/Thestalos the Mega Monarch
	-- Raiza the Mega Monarch/Raiza the Storm Monarch/The Monarchs Stormforth
	-- Domain of the True Monarchs/Delg the Dark Monarch/Caius the Mega Monarch
	-- Zaborg the Mega Monarch/Ehther the Heavenly Monarch/Frost Blast of the Monarchs
	-- Edea the Heavenly Squire/Eidos the Underworld Squire/Tenmataitei
	-- Emperor of the Land and Sea/Garum the Storm Vassal/Mithra the Thunder Vassal
	-- Escher the Frost Vassal/Lucius the Shadow Vassal/Berlineth the Firestorm Vassal
	-- Landrobe the Rock Vassal/Bujintei Kagutsuchi/Indiora Doom Volt the Cubic Emperor
	-- Meklord Emperor Granel/Meklord Emperor Skiel/Meklord Emperor Wisel
	-- Boon of the Meklord Emperor/The Great Emperor Penguin/Shark Caesar
	-- Empress Judge/Starliege Lord Galaxion/Geira Guile the Cubic King
	-- Royal Firestorm Guards/Empress Mantis/Bujintei Tsukuyomi
	-- Vulcan Dragni the Cubic King/Bujintei Susanowo/Mausoleum of the Emperor
	-- Odin, Father of the Aesir/Cyber Angel Natasha/Chaos Emperor Dragon - Envoy of the End
	-- Amazoness Empress/Vampire Kingdom/Susa Soldier/Musician King
	AnimeArchetype.OCGMonarch={
	4929256,5795980,8522996,9748752,15545291,18235309,77832858,
	9870120,22842126,23064604,23689697,26205777,26822796,
	33609262,48716527,51945556,54241725,57666212,60229110,
	61466310,65612386,69230391,69327790,73125233,79844764,
	84171830,85718645,87288189,87602890,96570609,99940363,
	95457011,59463312,90122655,11250655,22382087,22404675,
	24326617,58786132,59808784,95993388,1855932,3775068,
	4545683,31930787,68140974,12986778,6836211,14306092,
	15237615,40390147,40392714,54040221,58818411,73289035,
	75840616,77387463,80921533,93483212,99427357,82301904,
	04591250,62188962,40473581,56907389
	}
	Card.IsMonarch=MakeCheck({0x571,0xbe},AnimeArchetype.OCGMonarch)

	-- Cenozoic
	-- 新生代
	-- しんせいだい
	-- Fossil Dragon Skullgar/Fossil Machine Skull Buggy/Fossil Warrior Skull Bone
	Card.IsCenozoic=MakeCheck({0x57c},{12015000,10040267,86520461})

	-- Mesozoic
	-- 中生代
	-- ちゅうせいだい
	-- Fossil Machine Skull Wagon/Fossil Warrior Skull Knight
	Card.IsMesozoic=MakeCheck({0x57d},{83656563,59531356})

	-- Paleozoic
	-- 古生代
	-- こせいだい
	-- Fossil Dragon Skullgios/Fossil Machine Skull Convoy/Fossil Warrior Skull King
	Card.IsPaleozoic=MakeCheck({0x57e},{21225115,57157964,96897184})

	-- Mosquito  (Checked 13/05/2024)
	-- 軍蚊 (Army Mosquito)
	-- Ninjitsu Art of Mosquito Marching
	Card.IsMosquito=MakeCheck({0x536},{94113093})

-----------------------------------------
	-- Speed Duel exclusive archetypes

	-- Gaia the Dragon Champion (Archetype)
	-- Gaia the Dragon Champion/Sky Galloping Gaia the Dragon Champion
	Card.IsGaiatheDragonChampion=MakeCheck({0x580},{66889139,2519690})

	-- Ancient Gear Golem (Archetype)
	-- Ancient Gear Golem/Ancient Gear Golem - Ultimate Pound
	-- Toon Ancient Gear Golem/Ultimate Ancient Gear Golem
	Card.IsAncientGearGolem=MakeCheck({0x581},{83104731,95735217,7171149,12652643})

	-- Insect Queen (Archetype)
	-- Insect Queen/Metamorphosed Insect Queen
	Card.IsInsectQueen=MakeCheck({0x582},{91512835,41456841})

	-- Fortress Whale (Archetype)
	-- Fortress Whale/Fortress Whale's Oath/Mega Fortress Whale
	Card.IsFortressWhale=MakeCheck({0x583},{62337487,77454922,96546575})

	-- The Winged Dragon of Ra (Archetype)
	-- The Winged Dragon of Ra/The Winged Dragon of Ra - Sphere Mode/The Winged Dragon of Ra - Immortal Phoenix
	Card.IsTheWingedDragonofRa=MakeCheck({0x584},{10000010,10000080,10000090})
	
	--Harpie Lady Sisters (Archetype)
	--Harpie Lady Sisters
	Card.IsHarpieLadySisters=MakeCheck({0x1064},{12206212})
	
	--Helios (Archetype)
	--Helios - The Primordial Sun/Helios Duo Megistus/Helios Trice Megistus
	--Heliosphere Dragon/Elemental HERO Heliosphere
	Card.IsHelios=MakeCheck(nil,{54493213,80887952,17286057,51043053,160214029})
	
	--Kangaroo (Archetype)
	--Des Kangaroo/Kangaroo Champ
	--Junk Robot Teapot Kangaroo
	Card.IsKangaroo=MakeCheck(nil,{78613627,95789089,511001684})
end

end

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

-- END EDOPRO BUNDLE
