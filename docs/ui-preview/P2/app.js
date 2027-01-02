const $=id=>document.getElementById(id)
const classes=['All','Motorcycle','Economy','Executive','XL','Luxury','Vans']
const root='assets/'

const viewTemplates={
'0x0969E976D376E60B':[['S1Land',565,318,246,64,215,69,178]],
'0x503D4B6178ED53FF':[['S1V12',535,301,242,61,204,87,150]],
'0xFC18BB001EEEAB2F':[['S1Schafter',535,301,243,62,203,88,148]],
'0xDFEDAFE6AF0544CA':[['S1Jubilee',515,290,231,59,199,66,160]],
'0x334A71C4C0F2E29E':[['P1Primo',700,394,261,91,244,133,173]],
'0x736D06980A834213':[['P1BikeLeft',650,366,223,75,245,91,225],['S1Bike2',620,349,310,70,240,73,230],['S1Bike',780,439,420,89,298,92,280]],
'0xC38702A78B32861B':[['P1Shuttle2',750,422,228,86,279,102,220],['P1Shuttle0',750,422,275,86,280,101,246],['P1Shuttle1',750,422,314,86,280,103,223]]
}
const views=window.showroomViews || (window.useReviewCaptures ? viewTemplates : {})
const order=['Carbon RS','Primo','Schafter V12','Landstalker XL','Schafter S','Jubilee','Shuttle','Aleutian']
const sortValue=v=>v.rate?order.indexOf(v.name):10+classes.indexOf(v.category)
const rows=fleet.slice().sort((a,b)=>sortValue(a)-sortValue(b))
let cat='All',selected=rows[3],page=0,angle=0,timer
const resize=()=>document.body.style.setProperty('--scale',Math.min(innerWidth/1780,innerHeight/1000))
window.addEventListener('resize',resize);resize()
const filtered=()=>rows.filter(v=>cat==='All'||v.category===cat)
const icon=(name,size)=>'<i aria-hidden="true" class="sprite" style="--sz:'+size+'px;--sx:'+(-assets.icons[name][0]*size/64)+'px"></i>'
const chevron=(d=1)=>icon(d===1?'right':'left',21)
const visible=new Map(),failedTiles=new Set()
function syncTiles(){
 const slots=document.querySelectorAll('[data-model]')
 const keys=new Set([...slots].map(el=>el.dataset.model))
 for(const key of failedTiles)if(!keys.has(key))failedTiles.delete(key)
 for(const [k,img] of visible)if(!keys.has(k)){img.onerror=null;img.removeAttribute('src');visible.delete(k)}
 for(const slot of slots){
  const key=slot.dataset.model
  if(failedTiles.has(key)){slot.outerHTML=missing(true,false);continue}
  let img=visible.get(key)
  if(!img){
   img=new Image();img.className='model';img.alt='';img.decoding='async'
   img.onerror=()=>{if(visible.get(key)!==img)return;failedTiles.add(key);if(img.parentElement){img.parentElement.classList.remove('cached');img.outerHTML=missing(true,false)}visible.delete(key)}
   visible.set(key,img);img.src=window.nativePics[key]
  }
  slot.parentElement.classList.add('cached');slot.replaceWith(img)
 }
}
function missing(ready,large){
 const label=ready?(large?'Preview unavailable':'No photo'):'Unavailable'
 return '<span class="'+(large?'emptyshot':'noart')+'">'+icon(ready?'car':'lock',large?65:32)+label+'</span>'
}
const act=(action,n,html,title,attrs='')=>'<button type="button" aria-label="'+title+'" data-a="'+action+'" data-n="'+n+'" '+attrs+'>'+html+'</button>'
function picture(v,large=false){
 if(!large)return window.nativePics?.[v.key]?'<span data-model="'+v.key+'"></span>':missing(v.rate,false)
 const source=views[v.key]
 if(!source)return studio(v)
 const [file,w,h,c,top,height,tt,th]=source[large?angle%source.length:0]
 let bh=large?height:th, bw=bh*(large?962/612:233/107), x=c-bw/2, y=large?top:tt
 let limit=file.startsWith('P1')?w*.697:w
 x=Math.max(0,Math.min(x,limit-bw))
 if(bw>limit){bw=limit;x=0}
 return '<svg class="'+(large?'hero':'')+'" viewBox="'+[x,y,bw,bh].join(' ')+'" preserveAspectRatio="xMidYMid meet" role="img" aria-label="'+v.make+' '+v.name+'"><svg x="'+x+'" y="'+y+'" width="'+bw+'" height="'+bh+'" overflow="hidden"><image x="'+(-x)+'" y="'+(-y)+'" width="'+w+'" height="'+h+'" href="'+root+file+'.png"/></svg></svg>'
}
document.addEventListener('error',event=>{
 const img=event.target
 if(img?.tagName!=='image'||!img.isConnected)return
 const hero=img.closest('.hero')
 if(hero)hero.outerHTML=missing(selected?.rate,true)
},true)
function catalogue(){
 let list=filtered(),count=list.length,n=Math.ceil(count/9),start=page*9,shown=list.slice(start,start+9),v=selected
 let viewCount=views[v?.key]?.length||0
 const total=list.filter(z=>z.rate).length
 const title=v?v.name:'No matches'
 const meta=v&&v.rate?'<strong>$'+v.rate+'</strong> every 30 min <i class="dot"></i>'+v.category+'<i class="dot"></i><span style="color:var(--mint)">Ready</span>':v?v.category+' <i class="dot"></i> Unavailable':'Choose another vehicle class.'
 $('stage').innerHTML=(v?picture(v,true):'')+'<div class="title"><div class="eyebrow">'+(v?v.make:'Fleet Centre')+'</div><h1>'+title+'</h1><div class="meta">'+meta+'</div></div>'+
 '<div class="stagefoot"><div><div class="label">'+(v?'Eligible services':'Catalogue')+'</div><div id="services">'+(v?v.services.join(' · '):'No vehicles found')+'</div></div>'+act('continue',0,v?.rate?'Choose add-ons '+chevron():'Unavailable','Choose add-ons','class="cta" '+(v?.rate?'':'disabled'))+'</div>'+
 (viewCount>1?'<div class="camera">'+icon('camera',26)+act('view',-1,chevron(-1),'Previous angle')+'<b>View '+(angle%viewCount+1)+' of '+viewCount+'</b>'+act('view',1,chevron(),'Next angle')+'</div>':'')+
 '<div id="hint"><span class="inline"><kbd>Q / E</kbd> Category</span>'+
 (count>1?'<span class="inline"><kbd>← ↑ ↓ →</kbd> Browse</span>':'')+'<span class="grow"></span>'+act('rent',0,'<kbd>Y</kbd> My Rental','My Rental')+act('close',0,'<kbd>Esc</kbd> Close','Close')+'</div>'
 const classTabs=classes.map((v,i)=>act('cat',i,v,v,'class="'+(cat===v?'on':'')+'" aria-pressed="'+(cat===v)+'"')).join('')
 let tiles=shown.map((o,i)=>act('tile',i,'<span class="thumb">'+picture(o)+(o===v?'<span class="pin">'+icon('check',19)+'</span>':'')+'</span><span class="text"><b>'+o.name+'</b><small>'+o.make+(o.rate?'<em>$'+o.rate+'</em>':'<span class="locked">'+icon('lock',17)+'Locked</span>')+'</small></span>',o.make+' '+o.name,'class="tile '+(v===o?'selected':'')+'" aria-pressed="'+(v===o)+'"')).join('')
 if(!count)tiles='<div class="blank"><b>No vehicles in this class</b>'+act('reset',0,'Show all vehicles','Show all vehicles')+'</div>'
 let pages=''
 if(n>1)pages=act('page',page-1,chevron(-1),'Previous page',page?'':'disabled')+Array.from({length:n},(_,i)=>act('page',i,i+1,'Page '+(i+1),'class="'+(i===page?'active':'')+'"')).join('')+act('page',page+1,chevron(),'Next page',page+1===n?'disabled':'')
 $('menu').innerHTML='<div class="top"><h2>Fleet Centre</h2><img class="wordmark" src="assets/word.png" alt="RydeME Partner"></div>'+
 '<nav id="filters" aria-label="Vehicle class">'+classTabs+'</nav><div class="summary" aria-live="polite"><strong>'+total+ ' ready</strong>'+(count>1?'<i class="dot"></i>'+count+' vehicles':'')+'<span class="grow"></span>Rates per 30 min</div>'+
 '<div id="grid">'+tiles+'</div><div id="pages"><span>Demo balance &nbsp;<b>'+money(balance)+'</b></span><span class="grow"></span>'+pages+'</div>'
 syncTiles()
 document.querySelectorAll('.tile b,.title h1').forEach(el=>{let s=parseFloat(getComputedStyle(el).fontSize);let w=el.matches('h1')?855:el.clientWidth;while(el.scrollWidth>w&&s>16)el.style.fontSize=--s+'px'})
}
function pick(o){selected=o;angle=0}
function refilter(){
 const a=filtered()
 if(!a.includes(selected))pick(a[0])
 page=Math.max(0,Math.floor(a.indexOf(selected)/9))
}

// Private fixtures only. No game, network or wallet bindings.
const params=new URLSearchParams(location.search),scenario=params.get('state')||'fleet'
const goal=Math.max(1,Math.floor(Number(params.get('goal'))||10))
const money=x=>'$'+x.toLocaleString('en-US')
const studio=v=>'<img class="studio" src="'+nativePics[v.key]+'" alt="">'
const models=rows.map((v,i)=>Object.assign(v,{base:[9000,14500,34000,28000,37500,49000,32000,41000][i],paid:i===3?Math.max(0,goal-2):0,credit:i===3?Math.max(0,goal-2)*30:0,upgrade:i===3?1200:0}))
let balance=36000,rental=null,garage=[],owned=null,screen='fleet',away=false,failure=false,blocked=false,origin='fleet',focusIndex=-1,pad=false
const row=(a,b,c='')=>'<div class="row '+c+'"><span>'+a+'</span><b>'+b+'</b></div>'
const btn=(a,label,c='',off=false,tail='')=>act(a,0,label+(tail?'<small>'+tail+'</small>':off?'':chevron()),label,'class="btn '+c+'" '+(off?'disabled':''))
const pair=(a,b)=>'<div class="actions">'+a+b+'</div>'
const note=(s,w=false)=>'<div class="note '+(w?'warn':'')+'">'+s+'</div>'
const price=v=>Math.max(0,v.base-v.credit)
const ready=v=>v.paid>=goal
const assetFor=v=>garage.find(x=>x.v===v)
const makeAsset=(v,status)=>({v,status})
const head=(a,b)=>'<div class="head"><h2>'+a+'</h2><span class="badge">'+b+'</span></div>'
const label=s=>'<div class="label">'+s+'</div>'
const spacer='<div class="grow"></div>'
function progress(v){
 return '<div class="offer">'+row('Qualifying rental payments',Math.min(goal,v.paid)+' / '+goal,ready(v)?'credit':'')+'<div class="progress '+(ready(v)?'done':'')+'"><div style="width:'+Math.min(100,100*v.paid/goal)+'%"></div></div>'+row('Purchase credit · '+money(v.credit),(ready(v)?'Purchase ':'Est. price ')+money(price(v)),ready(v)?'credit':'')+'</div>'
}
function sale(v){
 const other=rental&&rental!==v
 return pair(btn(rental===v?'rental':'checkout',rental===v?'Keep renting':'Rent','primary',!!other,money(v.rate)+' / 30 min'),btn('quote','Purchase','',!ready(v)||!!other,ready(v)?money(price(v)):icon('lock',20)+' Locked'))
}
function tabs(g){
 return '<div class="top">'+act('fleet',0,'Fleet Centre','Fleet Centre','class="'+(!g?'on':'')+'"')+act('garage',0,'My Vehicles','My Vehicles','class="'+(g?'on':'')+'"')+'<img class="wordmark" src="assets/word.png" alt="RydeME Partner"></div>'
}
function hints(){
 const k=(key,s)=>'<span class="inline"><kbd>'+key+'</kbd>'+s+'</span>'
 return '<div id="hint">'+(screen==='fleet'?k(pad?'LB/RB':'Q/E','Class')+k(pad?'D-pad':'↑ ↓','Browse')+k(pad?'A':'Enter','Details'):k(pad?'D-pad':'↑ ↓','Move')+k(pad?'A':'Enter','Select'))+spacer+act('garage',0,k(pad?'X':'G','My Vehicles'),'My Vehicles')+act('rental',0,k('Y',garage.some(x=>x.status==='In Use')?'Active vehicle':'My Rental'),'Active vehicle')+act('back',0,k(pad?'B':'Esc',screen==='fleet'?'Close':'Back'),'Back')+'</div>'
}
function hero(v,status,foot){
 return (v?picture(v,true):'<img class="scene" src="../../../rydeme-partner/scripts/rydeme/media/rentals/stanier.png" alt="">')+'<div class="title"><div class="eyebrow">'+(v?v.make:'RydeME Partner')+'</div><h1>'+(v?v.name:'My Vehicles')+'</h1><div class="meta">'+status+'</div></div><div class="stagefoot">'+foot+'</div>'+hints()
}
const services=v=>label('Eligible services')+'<div id="services">'+v.services.join(' · ')+'</div>'
const garageScreens=['protection','garage','owned','store','retrieve','success']
function render(){
 $('notice').hidden=true
 const g=garageScreens.includes(screen),v=g?owned?.v:screen==='rental'?rental:selected
 $('stage').className=screen==='fleet'?'':'detail'
 if(screen==='fleet'){
  catalogue()
  document.querySelector('.top').outerHTML=tabs(false)
  document.querySelector('#hint').outerHTML=hints()
  const foot=document.querySelector('.stagefoot')
  if(v.rate){
   foot.innerHTML=assetFor(v)?pair(btn('mine','View owned vehicle','primary'),btn('details','Vehicle details')):progress(v)+pair(btn('details','Vehicle details','primary',false,chevron()),ready(v)?btn('quote','Purchase','',!!rental&&rental!==v,money(price(v))):btn(rental===v?'rental':'checkout',rental===v?'My Rental':'Rent','',!!rental&&rental!==v,money(v.rate)+' / 30 min'))
   document.querySelector('.meta').innerHTML=v.category+' · '+v.services.join(' · ')+' <i class="dot"></i><strong>'+(assetFor(v)?'Owned':rental===v?'On rent':money(v.rate)+' / 30 min')+'</strong>'
  }
 }else{
  let content='',status=v?v.category+' · '+(g?'Owned':rental===v?'On rent':'Rental Office'):'Virtual garage'
  let foot=v?services(v):label('Rental Office')+'Retrieve and store owned vehicles here.'
  const back=btn('back','Cancel'),funds=row('Available balance',money(balance))
  if(screen==='details'){
   content=head('Vehicle details',assetFor(v)?'OWNED':ready(v)?'PURCHASE UNLOCKED':'RENT TO OWN')+row('Rental rate',money(v.rate)+' / 30 min')+row('Vehicle class',v.category)+row('Eligible services',v.services.join(' · '))+ '<hr>'+ (assetFor(v)?btn('mine','View in My Vehicles','primary'):progress(v)+note(ready(v)?'You can keep renting. Your purchase offer stays in the catalogue.':'Each successful qualifying payment counts, including renewals. No return required.')+spacer+funds+(rental&&rental!==v?note('Manage your current rental first.',true):'')+sale(v))
  }else if(screen==='checkout'){
   content=head('Rental review','DEMO')+row('Vehicle',v.name)+row('Protection','Base rental')+row('Optional add-ons','None selected')+row('Every 30 minutes',money(v.rate))+'<hr>'+funds+row('Due now',money(v.rate),'total')+note('This preview uses the base rental. The existing add-ons and review steps stay in place in game.')+spacer+pair(back,btn('start','Confirm rental','primary',balance<v.rate))
  }else if(screen==='rental'){
   content=head('My Rental',v?'ACTIVE':'')+(v?row('Every 30 minutes',money(v.rate))+row('Time remaining','30 min')+row('Insurance','Base rental')+progress(v)+btn('pay','Simulate next payment','primary',balance<v.rate,money(v.rate))+btn('details','Vehicle details','',false,ready(v)?'Purchase unlocked':'View progress')+['Upgrades','Repairs','Insurance'].map(t=>btn('existing',t)).join('')+btn('return','Return rental','',away,'Rental Office'):'<p>No current rental.</p>'+btn('fleet','Browse Fleet','primary'))
   if(!v)status='No active rental'
  }else if(['quote','failed','pending'].includes(screen)){
   const due=price(v),low=balance<due,failed=screen==='failed',pending=screen==='pending'
   status='Purchase offer · '+v.paid+' qualifying payments'
   foot=label('After purchase')+(rental===v?'This rental ends. Keep driving your vehicle.':'Find your vehicle in My Vehicles under Stored.')
   content=head('Confirm purchase','DEMO QUOTE')+row('Base vehicle price',money(v.base))+row('Installed upgrades','+ '+money(v.upgrade))+row('Rental credits','− '+money(v.credit),'credit')+row('Previously paid upgrades','− '+money(v.upgrade),'credit')+row('Final purchase price',money(due),'total')+'<hr>'+funds+row(low?'Short by':'Remaining balance',money(Math.abs(balance-due)),low?'':'credit')+spacer+
   note(low?'Insufficient funds. Your credits are saved.':failed?'Purchase failed. No charge was made. Your offer is still available.':pending?'Payment status unknown. Purchase is paused until the transaction is verified.':'Your paid upgrades are credited in full. You will only pay the final price.',low||failed||pending)+
   (pending?btn('back','Back to Fleet'):pair(back,btn(failed?'quote':'confirm',failed?'Refresh quote':'Confirm purchase','primary',low)))
  }else if(screen==='garage'){
   content=head('Virtual garage',garage.length+' OWNED')
   if(!v)content+='<p>You don’t own any vehicles yet.</p>'+note('Make '+goal+' qualifying rental payments on a vehicle to unlock its purchase offer in Fleet Centre.')+spacer+btn('fleet','Browse Fleet','primary')
   else{
    content+='<div class="list">'+garage.map(({v:m,status:s},i)=>act('asset',i,'<img src="'+nativePics[m.key]+'" alt=""><span><strong>'+m.name+'</strong>'+m.make+' · '+m.category+'</span><b class="'+(s==='Stored'?'mint':s==='In Use'?'rose':'amber')+'">'+s+'</b>',m.name,'class="item '+(m===v?'selected':'')+'"')).join('')+'</div>'+spacer+row('Installed upgrades',money(v.upgrade))+locationNote()+pair(btn('owned','Vehicle details'),storageAction())
    status='Owned · '+owned.status
   }
  }else if(screen==='protection'){
   content=protectionView();status='Owned · '+owned.status;foot=label('Demo balance')+'<h2>'+money(balance)+'</h2>'
  }else{
   const storing=screen==='store',retrieving=screen==='retrieve'
   status='Owned · '+owned.status
   content=head(storing?'Return to Storage':retrieving?'Retrieve vehicle':screen==='success'?'Purchase complete':'Owned vehicle','MY VEHICLES')+row('Vehicle',v.name)+row('Ownership','Owned','credit')+row('Status',owned.status)+row('Installed upgrades',money(v.upgrade))+'<hr>'+row('Storage location','Rental Office')+row('Insurance',policyLabel(),owned.insured?'credit':'')+(screen==='success'?row('Amount paid',money(price(v)))+row('Remaining balance',money(balance)):'')+spacer+
   (storing||retrieving?note(storing?'Store this vehicle in your virtual garage? You can retrieve it here later.':'Collect this vehicle from the Rental Office bay?')+pair(back,btn('transition',storing?'Confirm storage':'Confirm retrieval','primary',!!reason())):(!incident()&&owned.status!=='Recovery Required'?btn('protection',owned.insured?'View insurance':'Add insurance'):'')+locationNote()+pair(btn('garage','My Vehicles'),storageAction()))
  }
  $('stage').innerHTML=hero(v,status,foot)
  if(screen==='rental'&&!v)document.querySelector('.title h1').textContent='My Rental'
  $('menu').innerHTML=tabs(g)+'<div class="panel '+(screen==='rental'?'compact':'')+'">'+content+'</div>'
 }
 if(pad)highlight()
}
function reason(){
 if(owned.status==='Recovery Required')return 'Recovery required. Retrieval is paused until the vehicle’s status is verified.'
 if(away)return 'Visit the Rental Office to retrieve or store your vehicle.'
 if(owned.status==='Stored'&&(rental||garage.some(x=>x.status==='In Use')))return 'Return your active vehicle first.'
 if(blocked)return 'The office bay is blocked. Clear the bay and try again.'
 return ''
}
function locationNote(){if(incident())return note(owned.status==='Impounded'?'Release required at the Rental Office. Insurance does not cover this fee.':'Total loss confirmed. Review restoration at the Rental Office.',true);if(owned.last&&!reason())return note(owned.last);return note(reason()||'You’re at the Rental Office.',!!reason())}
function storageAction(){if(incident())return btn('protection',owned.status==='Impounded'?'Review release':owned.insured?'Review claim':'Review restoration','primary');return btn(owned.status==='In Use'?'store':'retrieve',owned.status==='In Use'?'Return to Storage':'Retrieve','primary',!!reason())}


let pendingKey=null,from='fleet'
function tell(s){clearTimeout(timer);$('notice').textContent=s;$('notice').hidden=false;timer=setTimeout(()=>$('notice').hidden=true,2600)}
function run(a,k=0){
 const list=filtered()
 focusIndex=-1
 if(a==='settle')return settle()
 if(a==='back')a=({protection:'owned',fleet:'close',details:origin,checkout:from,quote:from,failed:from,pending:'fleet',owned:'garage',success:'garage',store:'owned',retrieve:'owned'})[screen]||'fleet'
 if(a==='close')return tell('End of preview · In game this closes Fleet Centre.')
 if(a==='existing')return tell('Existing rental controls stay unchanged in game.')
 if(a==='cat'){cat=classes[(k+classes.length)%classes.length];refilter()}
 if(a==='tile')pick(list[page*9+k])
 if(a==='page')page=Math.max(0,Math.min(k,Math.ceil(list.length/9)-1))
 if(a==='view'){const n=views[selected?.key]?.length;if(n)angle=(angle+k+n)%n}
 if(a==='asset'){owned=garage[k];angle=0}
 if(a==='garage')angle=0
 if(a==='mine'){owned=assetFor(selected);a='owned'}
 if(a==='rental'&&!rental&&garage.some(x=>x.status==='In Use')){owned=garage.find(x=>x.status==='In Use');a='owned'}
 if(a==='rental'&&rental){pick(rental);cat='All';refilter()}
 if(a==='details'&&screen!=='checkout'&&screen!=='quote'&&screen!=='failed')origin=screen
 if((a==='checkout'||a==='quote')&&garage.some(x=>x.status==='In Use'))return tell('Store your active vehicle at the Rental Office first.')
 if(a==='checkout'||a==='quote'){
  if(!selected.rate||assetFor(selected)||rental&&rental!==selected)return
  if(a==='quote'&&!ready(selected))return
  if(pendingKey){pick(rows.find(x=>x.key===pendingKey));screen='pending';render();return}
  if(screen!=='failed')from=screen
  if(pendingKey===selected.key)a='pending'
 }
 if(a==='start'||a==='pay'){
  if(balance<selected.rate||!selected.rate||a==='start'&&rental||a==='pay'&&rental!==selected)return
  rental=selected;balance-=rental.rate;rental.paid++;rental.credit+=Math.round(rental.rate*.6);a='rental'
 }
 if(a==='return'&&pendingKey)return tell('Payment verification pending.')
 if(a==='return'){rental=null;a='fleet'}
 if(a==='confirm'){
  if(screen!=='quote'||balance<price(selected)||assetFor(selected)||pendingKey||!ready(selected))return
  if(failure){failure=false;a='failed'}
  else{
   balance-=price(selected)
   owned=makeAsset(selected,rental===selected?'In Use':'Stored')
   garage.unshift(owned);rental=null;a='success'
  }
 }
 if(a==='transition'){
  if(reason()||!['store','retrieve'].includes(screen))return
  owned.last='';owned.status=screen==='store'?'Stored':'In Use';a='garage'
 }
 if(['fleet','rental','details','quote','checkout','failed','pending',...garageScreens].includes(a))screen=a
 render()
}
const actions=()=>[...document.querySelectorAll('.panel button:not(:disabled)')]
function highlight(){const buttons=actions();if(!buttons.length)return;focusIndex=Math.max(0,Math.min(focusIndex,buttons.length-1));buttons[focusIndex].scrollIntoView({block:'nearest'});buttons[focusIndex].focus({preventScroll:true});buttons[focusIndex].classList.add('focus')}
function key(k){
 if(k==='escape')return run('back')
 if(k==='g'||k==='y')return run(k==='g'?'garage':'rental')
 if(k==='enter'){
  if(screen==='fleet')return selected.rate&&run('details')
  if(focusIndex<0)return highlight()
  return actions()[focusIndex]?.click()
 }
 if(screen!=='fleet'){
  if(k.startsWith('arrow')){
   const n=actions().length;if(!n)return
   const d=['arrowright','arrowdown'].includes(k)?1:-1
   focusIndex=focusIndex<0?0:(focusIndex+d+n)%n
   actions().forEach(b=>b.classList.remove('focus'));highlight()
   const b=actions()[focusIndex]
   if(b.dataset.a==='asset'){owned=garage[+b.dataset.n];render();highlight()}
  }
  return
 }
 if(k.startsWith('arrow')){
  const a=filtered(),n=a.indexOf(selected),d={arrowup:-3,arrowdown:3,arrowright:1,arrowleft:-1}[k]
  let j=Math.floor(n/9)===page?Math.max(0,Math.min(n+d,a.length-1)):page*9
  page=Math.floor(j/9);pick(a[j]);render()
 }else if(k==='q'||k==='e')run('cat',classes.indexOf(cat)+(k==='q'?-1:1))
 else if(k==='pageup'||k==='pagedown')run('page',page+(k==='pageup'?-1:1))
 else if(k==='['||k===']')run('view',k==='['?-1:1)
}
document.addEventListener('click',e=>{const b=e.target.closest('button');if(b)run(b.dataset.a,+b.dataset.n)})
document.addEventListener('keydown',e=>{
 if(e.ctrlKey||e.altKey||e.metaKey)return
 let k=e.key.toLowerCase()
 if(pad){pad=false;render()}
 if(k==='enter'&&document.activeElement.matches('button')){if(e.repeat)e.preventDefault();return}
 if(k==='enter'||k.startsWith('arrow'))e.preventDefault()
 if(!e.repeat||k.startsWith('arrow'))key(k)
})
let tick=0,last=[]
$('menu').addEventListener('wheel',e=>{if(screen==='fleet'&&e.deltaY&&Date.now()-tick>240){tick=Date.now();run('page',page+Math.sign(e.deltaY))}},{passive:true})
function poll(){
 const gp=navigator.getGamepads?.()?.find(x=>x?.mapping==='standard')
 if(gp){const now=gp.buttons.map(b=>b.pressed)
 ;['enter','escape','g','y','q','e','pageup','pagedown',null,null,'[',']','arrowup','arrowdown','arrowleft','arrowright'].forEach((k,i)=>{if(k&&now[i]&&!last[i]){if(!pad){pad=true;render()}key(k)}})
 last=now}
 requestAnimationFrame(poll)
}
if(['locked','unlocked','details','quote','low','failed','pending','success','checkout','rental'].includes(scenario)){
 screen=({locked:'details',unlocked:'fleet',low:'quote'})[scenario]||scenario
 if(!['locked','checkout','rental'].includes(scenario)){selected.paid=goal;selected.credit=goal*30}
 if(scenario==='rental'){rental=selected;selected.paid=goal-1;selected.credit=selected.paid*30}
 if(scenario==='low')balance=24000
 if(scenario==='pending')pendingKey=selected.key
 if(scenario==='success'){balance-=100;balance-=price(selected);garage=[owned=makeAsset(selected,'In Use')]}
}
if(scenario==='renewed'){rental=selected;screen='rental';selected.paid=goal;selected.credit=goal*30;balance-=100}
if(scenario==='activeQuote'){rental=selected;screen='quote';selected.paid=goal;selected.credit=goal*30;balance-=100}
if(scenario==='fail'){screen='quote';selected.paid=goal;selected.credit=goal*30;failure=true}
if(['empty','garage','away','blocked','owned','recovery','retrieve','store','inuse'].includes(scenario)){
 screen=['owned','store','retrieve'].includes(scenario)?scenario:'garage'
 away=scenario==='away';blocked=scenario==='blocked'
 if(scenario!=='empty'){
 garage=[makeAsset(selected,['owned','store','inuse'].includes(scenario)?'In Use':'Stored'),makeAsset(rows[1],'Stored'),makeAsset(rows[2],'Recovery Required')]
 owned=garage[scenario==='recovery'?2:0]
 }
}
setupProtection();render();poll()
