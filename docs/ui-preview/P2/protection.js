// UI fixtures only. Amounts and rules await owner approval.
const examples={
 insurance:['Stored',false],insured:['Stored',true],impound:['Impounded',true,'garage'],
 release:['Impounded',true],claim:['Destroyed',true],uninsured:['Destroyed',false],
 shortfall:['Impounded',false],restored:['Stored',false,'owned']
}
function setupProtection(){
 const entry=examples[scenario]
 if(!entry)return
 const [status,insured,view]=entry
 owned=makeAsset(selected,status)
 owned.insured=insured
 garage=[owned]
 screen=view||'protection'
 if(scenario==='shortfall')balance=115
 if(scenario==='restored'){owned.last='Claim settled. Your upgrades are intact. Insurance has ended.';balance-=500}
}
function incident(){return ['Impounded','Destroyed'].includes(owned.status)}
function policyLabel(){return owned.insured?'Active · 1 claim':'Uninsured'}
function serviceQuote(){
 const imp=owned.status==='Impounded',loss=owned.status==='Destroyed'
 const cost=imp?250:loss?(owned.insured?500:5600):1400
 const title=imp?'Impound release':loss?(owned.insured?'Insurance claim':'Vehicle restoration'):'Vehicle insurance'
 const action=imp?'Pay release fee':loss?(owned.insured?'Confirm claim':'Restore vehicle'):'Buy insurance'
 const info=imp?'Insurance excludes impound fees. Release sends your vehicle to storage.':loss?(owned.insured?'Your claim restores the vehicle and its upgrades to storage. Coverage ends after this claim.':'Restore the vehicle and its upgrades to storage. New insurance cannot cover an existing loss.'):'Covers the next verified destruction, including submersion. Excludes routine repairs and impound fees. No automatic renewal.'
 return {imp,loss,cost,title,action,info}
}
function protectionView(){
 const {imp,loss,cost,title,action,info}=serviceQuote()
 const active=!incident()&&owned.insured,low=balance<cost
 let fields=row('Vehicle',owned.v.name)+row('Status',owned.status)+row('Insurance',policyLabel(),owned.insured?'credit':'')+'<hr>'
 if(imp)fields+=row('Release point','Rental Office')+row('Impound fee',money(cost))
 else if(loss)fields+=row('Restoration cost','$5,600')+row('Insurance contribution',owned.insured?'− $5,100':'$0','credit')
 else fields+=row('Coverage','One total loss')+row('Claim deductible','$500')+row(active?'Premium paid':'One-time premium',money(cost))
 if(!active)fields+=row('Due now',money(cost),'total')+row(low?'Short by':'Balance after payment',money(Math.abs(balance-cost)),low?'':'credit')
 const lock=away&&incident()||low||owned.status==='Recovery Required'
 return head(title,'DEMO TERMS')+fields+spacer+note(away&&incident()?'Visit the Rental Office to settle this case.':low&&!active?'Insufficient funds. Your vehicle remains yours. '+info:info,lock&&!active)+(active?btn('back','Back to vehicle'):pair(btn('back','Cancel'),btn('settle',action,'primary',lock)))
}
function settle(){
 if(screen!=='protection'||!owned)return
 const {cost,imp,loss}=serviceQuote()
 if(balance<cost||away&&incident()||owned.status==='Recovery Required'||!incident()&&owned.insured)return
 balance-=cost
 if(imp||loss){
  owned.status='Stored'
  if(loss)owned.insured=false
 }else owned.insured=true
 owned.last=(imp?'Released to storage.':loss?'Restored to storage with upgrades intact.':'Insurance activated for one claim.')+' Paid '+money(cost)+' · Balance '+money(balance)
 screen='owned';render()
}
