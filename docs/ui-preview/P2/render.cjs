const {chromium}=require('playwright'),path=require('path'),fs=require('fs'),url=require('url')
const scenes='fleet locked checkout rental renewed unlocked details quote activeQuote low failed pending success garage inuse owned retrieve store away blocked recovery empty insurance insured impound release shortfall claim uninsured restored'.split(' ')
;(async()=>{
const b=await chromium.launch({executablePath:process.env.P2_BROWSER})
try{
const p=await b.newPage({viewport:{width:1780,height:1000}})
p.on('pageerror',e=>console.log('ERROR',e.message))
const go=async s=>{await p.goto(url.pathToFileURL(path.resolve('index.html')).href+'?state='+s);await p.evaluate(async()=>{await document.fonts.ready;await Promise.all([...document.images].map(i=>i.decode()))})}
for(const s of scenes){
await go(s)
const problems=await p.evaluate(()=>[...document.querySelectorAll('.row,.btn,.item,.top,.panel,#hint,.meta,#pages,.tile b,.actions')].filter(e=>e.scrollWidth>e.clientWidth+2||e.scrollHeight>e.clientHeight+2||e.getBoundingClientRect().bottom>1000).map(e=>[e.className,e.scrollHeight-e.clientHeight,e.scrollWidth-e.clientWidth]))
if(problems.length)console.log(s,problems)
await p.screenshot({path:'renders/'+s+'.png'})

}
const click=a=>p.locator('[data-a="'+a+'"]').first().click({timeout:2500})
for(const s of ['insurance','release','claim','uninsured','shortfall']){
 await go(s)
 if(s==='shortfall'){console.log('shortfall',await p.locator('[data-a=settle]').isDisabled());continue}
 await click('settle')
 console.log(s,await p.evaluate(()=>[screen,balance,owned.status,owned.insured]))
}
await go('fleet')
for(let a of ['details','checkout','start','pay','details','quote','back','quote','confirm','store','transition','retrieve','transition'])await click(a)
console.log(await p.evaluate(()=>[screen,garage.length,owned.status,balance,selected.paid]))
await go('locked&goal=4')
await p.keyboard.press('ArrowDown');await p.keyboard.press('Enter');await p.keyboard.press('ArrowDown');await p.keyboard.press('ArrowDown');await p.keyboard.press('Enter');await p.keyboard.press('ArrowDown');await p.keyboard.press('Enter')
console.log('keyboard',await p.evaluate(()=>[screen,goal,selected.paid]))
await go('low');console.log('low',await p.locator('[data-a=confirm]').isDisabled())
await go('away');console.log('away',await p.locator('[data-a=retrieve]').isDisabled())
await go('pending');await click('back');await click('quote');console.log('pending',await p.evaluate(()=>screen))
await go('fleet')
for(let i=0;i<8;i++){
await p.evaluate(i=>{pick(rows[i]);render()},i)
const errors=await p.evaluate(()=>[...document.querySelectorAll('#hint,.meta,.stagefoot,.row')].filter(e=>e.scrollWidth>e.clientWidth+2||e.scrollHeight>e.clientHeight+2||e.getBoundingClientRect().right>962).map(e=>[e.className,e.scrollHeight-e.clientHeight,e.scrollWidth-e.clientWidth]))
if(errors.length)console.log(i,errors)
}
await go('fail');await click('confirm');console.log(await p.evaluate(()=>[screen,balance,garage.length]))
await p.goto(url.pathToFileURL(path.resolve("Review.html")).href)
console.log("gallery",await p.evaluate(async()=>Promise.all([...document.images].map(i=>{i.loading="eager";return i.decode()})).then(()=>document.images.length)))
await p.setViewportSize({width:1536,height:1050});await p.setContent("<body style=margin:0>"+fs.readFileSync("Flow.svg","utf8")+"</body>")
await p.screenshot({path:"Flow.png",fullPage:false})

for(let [width,height] of [[1280,720],[2560,1080],[1280,960]]){
await p.setViewportSize({width,height});await go("garage")
console.log(width,height,await p.evaluate(()=>{const r=document.querySelector("main").getBoundingClientRect();return [r.x,r.y,r.right,r.bottom]}))
}
}finally{await b.close()}
})()
