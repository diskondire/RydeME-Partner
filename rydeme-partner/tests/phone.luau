-- Use the real layout and glyph renderer on all tabs, with a simulated screen.
local original=vise.native.call
local sprites, count, page={},0,0
local paths={}
local tinted={}
local rentalArt={rdyeme_vivanite=1201/847,rdyeme_sojourn=1201/847,rdyeme_granger=1201/847,rdyeme_allander=1201/847,rdyeme_stanier=1201/847}
vise.gameui.picture_load=function(path,name)
    if rentalArt[name] then
        check(path=="rydeme/media/rentals/"..name:sub(8)..".png","rental image path")
        sprites[name]=true
        return name
    end
    local icons={rdyeme_icon=true,rdyeme_partnerlogo=true,rdyeme_menu=true,rdyeme_ui=true,rdyeme_timer=true}
    local sub=if icons[name] then "icons/" elseif name=="rdyeme_mark" or name=="rdyeme_taxi" then "branding/" else ""
    check(path=="rydeme/media/"..sub..name..".png","unexpected picture path for "..name)
    paths[name]=path
    if name=="rdyeme_labels" and noLabels then return nil end
    sprites[name]=true
    return name
end
vise.native.call=function(n,sig,...)
    if n=="GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV" then
        local key,hash,x,y,w,h,rot,r,g,b,a,u,v,uu,vv=...
        assert(sprites[key] and w>0 and h>0 and u>=0 and v>=0 and uu<=1 and vv<=1,table.concat({key,w,h,u,v,uu,vv}," "))
        if key~="rdyeme_ui" then
            assert(x-w/2>=-0.001 and x+w/2<=1.001 and y-h/2>=-0.001 and y+h/2<=1.001,"content exceeds screen")
        end
        count+=1
        if rentalArt[key] then
            sprites.rental=key
            check(math.abs(w*690/(h*1206)-rentalArt[key])<0.01 and u==0 and v==0 and uu==1 and vv==1,"uncropped rental photo")
            check(w*690<=312.01 and h*1206<=220.01 and math.abs(x*690-345)<0.01 and math.abs(y*1206-383)<0.01,"photo centred in rental frame")
            check(r==104 and g==r and b==r and a==255,"rental photo exposure")
        end
        if page==150 and w*690>90 and (key=="rdyeme_taxi" or key=="rdyeme_mark") then
            sprites[key.."_landing"]=true
            local cy=if key=="rdyeme_taxi" then 381 else 579
            check(math.abs(x*690-116)<0.01 and math.abs(y*1206-cy)<0.01
                and math.abs(w*690-100)<0.01 and math.abs(h*1206-100)<0.01,"matching service badges")
        end
        if key=="rdyeme_menu" then
            if v==1220/1632 or v==1480/1632 then sprites.brand=true end
            if v==196/1632 then sprites.portrait=true end
            if u==1328/1536 then
                sprites.vehicles=(sprites.vehicles or 0)+1
                if w>0.25 then
                    assert(r==158 and g==r and b==r and a==255,"opaque neutral Ride Types tint")
                    if page==13 and sprites.vehicles==2 then
                        check(v==780/1632,"RydeVans uses the RydeXL placeholder")
                    end
                    tinted[v]=true
                end
            end
            if v==1257/1632 then sprites.lettering=true end
        end
        if key=="rdyeme_mark" then
            assert(u==0 and v==0 and uu==1 and vv==1 and r==255 and g==255 and b==255)
            sprites.brand=true
        end
        if recordScreens then
            print("SPRITE "..page.." "..table.concat({key,x,y,w,h,r,g,b,a,u,v,uu,vv}," "))
        end
        return
    end
    return original(n,sig,...)
end
loaded["rydeme/ui/phone"]=nil
loaded["rydeme/notifications/card"]=nil
local phoneDraw=require("rydeme/ui/phone")
phoneDraw.frame=function(_,paint) paint() return true end
-- Replay the two reference half discs only for the two audited request captures.
if referenceGeometry then
    local circle=phoneDraw.circle
    phoneDraw.circle=function(x,y,r,c,a)
        if (page==48 or page==49) and x==85 and r==18 then
            phoneDraw.round_rect(x-r,y-r,r*2,r*2,r,c,a)
        else circle(x,y,r,c,a) end
    end
end
phoneDraw.game_image=noop
phoneDraw.game_ready=noop
-- Use the reference vehicle and a saved opt-out only in the visual fixture.
if recordScreens then
    model="0x334A71C4C0F2E29E"
    -- Keep text runs for SVG export. PNG replay uses the actual textures.
    local draw=phoneDraw.line
    phoneDraw.line=function(x,y,words,face,size,c,a,align,group)
        local width=draw(x,y,words,face,size,c,a,align,group)
        if recordScreens and width>0 then
            print("TEXT "..page.." "..table.concat({x,y,width,size,c[1],c[2],c[3],a or 1,face,align or "left",words}," "))
        end
        return width
    end
    hour=18
    assert(Tiers.toggle(Tiers.check(cab).rows[2]))
end
local Screen=require("rydeme/ui/screen")
Screen.show(true,false)

local capture=recordScreens
recordScreens=false
local function key(k)
    U.clock+=.5
    keys[k]=true Screen.tick() table.clear(keys)
end
local function select()
    U.clock+=.5
    Screen.select(noop)
    Screen.tick()
end
local peak=0
local function snapshot(n)
    page=n
    count=0
    sprites.brand,sprites.vehicles,sprites.lettering=false,0,false
    recordScreens=capture and (if landingCapture then n>=77 elseif toolsCapture then n>=52 and n<77 else n<52)
    local draw,rendered=phoneDraw.line,{}
    phoneDraw.line=function(x,y,s,...) rendered[s]=true return draw(x,y,s,...) end
    Screen.tick()
    phoneDraw.line=draw
    recordScreens=false
    check(count>10 and (if n==1 or n==14 or n==15 or n==33 then sprites.portrait else sprites.brand),"approved art on page "..n)
    if n==3 or n==12 or n==13 then
        check(sprites.vehicles==(if n==13 then 2 else 3) and sprites.lettering,"paged vehicle cards and wordmark")
        local rates=if n==3 then {"0.75x fare","0.85x fare","1.0x fare"}
            elseif n==12 then {"1.3x fare","1.65x fare","2.0x fare"} else {"2.4x fare","1.0x fare"}
        for _,rate in rates do check(rendered[rate],"Ride Types renders the exact fare multiplier "..rate) end
    end
    check(count<480,"sprite budget exceeded for page "..n..": "..count)
    peak=math.max(count,peak)
end
local function down(n)
    for i=1,n do key(40) end
end
snapshot(0)
U.clock+=2.7
snapshot(1)
do
    -- A shift can already have a live offer on first handset attachment.
    local offers=require("rydeme/dispatch/offer")
    local peek,visible,respond=offers.peek,offers.visible,offers.respond
    local ticket={info={rideId="RydeTaxi",amount="$77",gross=77,pax=1,clue="Can we leave right away?",
        pickup="Beach Please",near="0.0 km",destination="Catalan Island",far="1.7 km"}}
    local draw,words,answers=phoneDraw.line,{},{}
    offers.peek=function() return ticket end
    offers.visible=function() return 23 end
    offers.respond=function(b,choice,amount) table.insert(answers,{b,choice,amount}) end
    phoneDraw.line=function(x,y,s,...) words[s]=true return draw(x,y,s,...) end
    Screen.show(false,false)
    Screen.show(true,true)
    U.clock+=3
    Screen.tick()
    check(words["Use meter"] and words["Counteroffer"] and not words["Select Driver"],"first attachment must paint actual offer")
    Screen.select(noop)
    check(#answers==0,"ignore opening input")
    key(39)
    check(words["Ask $82 fixed"],"right selects visible fixed amount")
    for _,amount in {87,92,92} do
        table.clear(words)
        key(39)
        check(words["Ask $"..amount.." fixed"],"counter step and cap")
    end
    key(37) key(37)
    select()
    check(#answers==1 and answers[1][1]==ticket and answers[1][2]=="counter" and answers[1][3]==5,"only selected counter submitted")
    offers.peek,offers.visible,offers.respond=peek,visible,respond
    table.clear(words)
    Screen.tick()
    check(words["Select Driver"],"restore pending driver selection")
    phoneDraw.line=draw
    Screen.show(false,false)
    Screen.show(true,false)
end
down(2) snapshot(14)
select() snapshot(15)
Screen.back() key(38) key(38)
select() select() snapshot(2)
key(38) snapshot(16)
select() snapshot(17)
Screen.back()
down(1) snapshot(21)
key(39) snapshot(22)
down(1) snapshot(18)
key("RB") snapshot(3)
down(7) key("RB") snapshot(4)
key(39) snapshot(19)
key(39) snapshot(20)
down(2) key("RB")
if not capture then
    snapshot(150)
    check(sprites.rdyeme_taxi_landing and sprites.rdyeme_mark_landing,"both service brands rendered")
    select()
    for i,photo in {"rdyeme_sojourn","rdyeme_granger","rdyeme_vivanite","rdyeme_allander","rdyeme_stanier"} do
        sprites.rental=false
        snapshot(150+i)
        check(sprites.rental==photo,"rental gallery image or fallback "..i)
        key(39)
    end
end
key("RB") snapshot(5)
select() snapshot(6)
do
    local driver=require("rydeme/storage/stats").now
    local prefs=require("rydeme/storage/preferences").values
    local rides,length=driver.rides,prefs.length
    driver.rides=0
    Screen.back() down(3) select() snapshot(38)
    driver.rides,prefs.length=30,"Short"
    down(2) snapshot(39)
    -- Capture a known unavailable balance independently of the host clock.
    local stats=require("rydeme/storage/stats")
    local allowances=stats.allowances
    stats.allowances=function() return nil,"Unavailable" end
    down(1) select() snapshot(40)
    stats.allowances=allowances
    Screen.back() down(2) select() snapshot(41)
    Screen.back() Screen.back()
    driver.rides,prefs.length=rides,length
end
key(38) key(38) snapshot(7)
select() snapshot(8)
Screen.back() key(40) select() snapshot(9)
Screen.back() down(5) select() snapshot(10)
Screen.back() Screen.back()
key(38) key(38) select() snapshot(11)
key(40) key(40) select() snapshot(35)
if not capture then
    local draw,words=phoneDraw.line,{}
    phoneDraw.line=function(x,y,s,...) words[s]=true return draw(x,y,s,...) end
    key(39) select() down(2) select() snapshot(119) key(39)
    snapshot(120)
    check(words["Vehicle Eligibility Guide"] and words["1 / 8"],"guide from Help")
    key(37) snapshot(121)
    check(words["Vapid Shuttle"] and words["Shuttle / 5 verified passenger seats"],"wrap to Shuttle")
    key(39) key(39) key(39) select()
    snapshot(122)
    check(words["3 / 8"] and words["Page 2 / "..math.ceil(#Tiers.guide()[3].models/5)],"model pagination")
    key(38) key(40)
    Screen.back() Screen.back() key(37)
    phoneDraw.line=draw
end
select() select() snapshot(36)
Screen.back() Screen.back() key(40) select() snapshot(37)
Screen.back()
Screen.back() key("RB")
for i=1,3 do key(40) end
snapshot(12)
for i=1,3 do key(40) end
snapshot(13)
local number=0
for _ in tinted do number+=1 end
check(number==7,"seven Ride Types images checked")
local journal=require("rydeme/notifications/journal")
local savedCount,savedRead=journal.count,journal.read
journal.count=3
journal.read=function(n)
    return {id=n,drop=({"Leonida Fruit Market","Capri","Gellhorn"})[n],service="Economy XL",
        date="2019-07-31  20:04",km=2.5,stars=5,status="Completed",total=32}
end
key("RB") snapshot(31)
key(39) select() snapshot(32)
key(39) snapshot(42) key(37)
journal.read=function(n)
    return {id=n,service="Saver",kind="Shared",riders=3,total=135,rate=0.85,km=9.75,
        pickup="Fircroft Capital",via="Lombank",via3="Bayfront Station",stop1="Hotel",
        stop2="Gellhorn",drop="ShoreFront HQ",wait=98,boardSeconds=22,duration=643,
        date="2019-08-05  08:40",car="Vapid Aleutian",stars=5,comfort=100,minimum=93,arrival="On time",impacts=0,loss=0,corners=0,fast=0,status="Completed",
        surge=1.35,bonus=16,tip=17,gross=88,reward=10,incentive=10,distanceBonus=10,late=0,damage=0}
end
Screen.back() select() snapshot(43) select() snapshot(44) select() snapshot(47) Screen.back() Screen.back() Screen.back()
journal.count,journal.read=savedCount,savedRead
key("RB") -- Rentals
key("RB") key(40)
select() snapshot(45) down(1) snapshot(46) key(38) Screen.back()
local C=require("rydeme/career/career")
local stats=require("rydeme/storage/stats")
local originalProgress=stats.progress
local savedStats=stats.now
stats.now=table.clone(savedStats)
local driver=stats.now
driver.rides,driver.accepted,driver.declined,driver.expired,driver.cancelled=29,40,17,0,9
driver.best,driver.meters=3,63000
stats.progress=function() return 0,25 end
down(3) select() snapshot(23)
down(1) snapshot(24)
driver.rides,driver.best,driver.meters=150,12,340000
key(38) snapshot(25)
stats.now,stats.progress=savedStats,originalProgress
Screen.back() down(1) select()
local previousHistory=C.history
C.history=function() return {"Wanted level / 60s","Wanted level / 60s"} end
snapshot(26)
C.history=previousHistory
local helpers=require("vise_helpers")
local oldWanted=helpers.get_wanted_level
helpers.get_wanted_level=function() return true,2 end
assert(C.poll(true,true)=="wanted")
snapshot(27)
helpers.get_wanted_level=function() return true,0 end
assert(C.poll(true,true)=="cooldown")
snapshot(28)
C.suspend("Vehicle destroyed")
snapshot(29)
down(1) snapshot(30)
helpers.get_wanted_level=oldWanted
Screen.back() down(1) select()
snapshot(33)
key(40) key(40) select() select()
check(require("rydeme/career/profiles").dev(),"developer screen rendered")
local menu=phoneDraw.menu
if toolsCapture or landingCapture or not capture then
    local P=require("rydeme/career/profiles")
    if missingMenu then
        -- Reject both optional atlases, retaining the base glyphs and brand.
        local load=vise.gameui.picture_load
        vise.gameui.picture_load=function(path,name)
            if name=="rdyeme_menu" then error("menu unavailable") end
            return load(path,name)
        end
        local missing=loaders["rydeme/ui/phone"]()
        missing.load()
        assert(missing.ready())
        phoneDraw.menu=missing.menu
        vise.gameui.picture_load=load
    end
    if landingCapture or not capture then
        local pending,reason=false,nil
        Screen.bindDispatch(function() return reason end,function() return pending end)
        snapshot(77)
        if not capture then
            local vans=require("rydeme/vans/control")
            local load,draw=vise.gameui.picture_load,phoneDraw.line
            vise.gameui.picture_load=function(path,name)
                if name=="rdyeme_menu" or name=="rdyeme_labels" then return nil end
                return load(path,name)
            end
            local bare=loaders["rydeme/ui/phone"]()
            bare.load()
            vise.gameui.picture_load=load
            local fallback=false
            local captions={}
            phoneDraw.line=function(x,y,text,...)
                captions[text]=true
                return (if fallback then bare.line else draw)(x,y,text,...)
            end
            local function has(n,...)
                table.clear(captions)
                snapshot(n)
                fallback,phoneDraw.menu=true,bare.menu
                table.clear(captions)
                snapshot(n)
                fallback,phoneDraw.menu=false,menu
                for _,text in {...} do check(captions[text],"effective filter missing "..text) end
                check(not captions["Short"] and not captions["Solo"],"override hides saved choices")
            end
            P.choose(3,2)
            P.choose(5,3)
            vans.toggle()
            has(112,"RydeVans / Group","Airport / hotel","View filters")
            key("DPAD_RIGHT")
            has(113,"RydeVans","Group / 1 drop","0.5 - 7 km","Airport transfer","Both ways")
            down(1) select() -- preset locked
            down(1) select() -- booking locked
            has(114,"RydeVans only","Group / 1 drop")
            key(38) key(38) key(38) select()
            has(115,"RydeVans only / Filters locked","Group / 1 drop","Airport / hotel","Live")
            Screen.back() Screen.back()
            vans.toggle()
            check(P.value(3)=="Solo" and P.value(5)=="Short","saved filters intact")
            table.clear(captions)
            snapshot(116)
            check(captions["Solo"] and not captions["RydeVans / Group"],"saved booking visible again")
            phoneDraw.line=draw
            P.defaults()
        end
        down(1) snapshot(78)
        key("DPAD_DOWN") snapshot(79)
        down(1) snapshot(80)
        select() snapshot(81)
        Screen.back() key(38) key(38) key(38)
        pending=true
        Screen.show(true,true) snapshot(82)
        pending=false
        snapshot(83)
        select() snapshot(84)
        key(38) snapshot(85)
        Screen.back()
        down(3) snapshot(86)
        select() snapshot(87)
        Screen.back() key(38) key(38) key(38)
        Screen.show(true,false)
        local text=require("rydeme/ui/text")
        local cjk=text.cjk
        local get=text.get
        text.get=function(label) return if label==text.DRIVER_SEAT then "请坐到驾驶座上" else get(label) end
        for i,why in {"Lose your wanted level","Wanted status unavailable","Mission in progress",
            "Get in the driver seat","No accessible free seat","Véhicule non éligible","请坐到驾驶座上"} do
            reason=why
            if i==7 then text.cjk=function() return "sc" end end
            U.clock+=1
            snapshot(87+i)
        end
        text.cjk=cjk
        text.get=get
        reason="This vehicle has no accessible seats for the selected group size"
        U.clock+=1 snapshot(109)
        local services=require("rydeme/economy/services")
        services.active={point={name="Fuel"}}
        snapshot(95)
        services.active=nil
        reason=nil
        local old=stats.now
        stats.now=table.clone(old)
        stats.now.reviews=0
        U.clock+=1 snapshot(96)
        for i,value in {"Silver","4.49","Pool 3P / 3D","Premium XL","Short","Normal","Off","Transport connection","Outbound","Instant","Detailed","Unrestricted"} do
            P.choose(i,assert(table.find(P.tools[i][2],value)))
        end
        P.choose(3,11)
        P.seed(stats.now)
        stats.now.money,stats.now.rides=123456789,999999
        reason="Enable RydeLite in Ride Types"
        U.clock+=1 snapshot(97)
        down(3) snapshot(98)
        key(38) key(38) key(38)
        local ride=require("rydeme/rides/ride")
        local offers=require("rydeme/dispatch/offer")
        local peek,visible,trip=offers.peek,offers.visible,ride.trip
        local info={rideId="Saver",amount="$135",pax=1,title="Test request",pickup="Avery Pawn",near="0.7 km",destination="Ambrosia",far="4.3 km"}
        local offer={info=info}
        local active={phase="ride",ticket={name="Economy"},info=info,record={row={riders=1},arrived=true,comfort=100,damage=0,late=0}}
        Screen.show(true,true)
        offers.peek=function() return offer end
        offers.visible=function() return 23 end
        Screen.tick() Screen.back() snapshot(99)
        offers.peek,offers.visible=peek,visible
        ride.trip=function() return active end
        Screen.tick() Screen.back() snapshot(100)
        text.cjk=function() return "sc" end
        info.destination="市中心"
        snapshot(103)
        text.cjk=cjk
        info.destination="Very long city boulevard"
        snapshot(110)
        active.record.pull=true
        snapshot(101)
        ride.trip=trip
        Screen.tick()
        local paused=services.paused
        services.paused=yes snapshot(102)
        services.paused=paused
        Screen.show(true,false)
        stats.now.money,stats.now.rides=999999,99999
        P.choose(3,8)
        U.clock+=1 snapshot(104)
        down(2) snapshot(105)
        key(38) key(38)
        reason=nil
        P.defaults()
        -- Reproduce the owner's two native views and the same setup with Start focused.
        P.choose(1,5) P.choose(3,2) P.choose(8,7) P.choose(11,2)
        P.seed(stats.now)
        stats.now.money=0
        U.clock+=1
        snapshot(106)
        key(38) key(38) key(38) key(38) snapshot(107)
        key(40) key(40) key(40) key(40) down(2) snapshot(108)
        key(38) key(38)
        P.defaults()
        Screen.bindDispatch(nil,nil)
        stats.now=old
        phoneDraw.menu=menu
    end
end
if toolsCapture or not capture then
    local P=require("rydeme/career/profiles")
    down(1) select()
    snapshot(52)
    key("DPAD_RIGHT") snapshot(53)
    key(39) snapshot(54)
    key(38) select() snapshot(55)
    Screen.back() down(4) select() down(1) snapshot(56)
    Screen.back() key(39) key(39) down(1) select() snapshot(57)
    down(2) select() snapshot(58)
    down(1) select() snapshot(59)
    Screen.back() down(1) select() snapshot(60)
    Screen.back() down(1) select() snapshot(61)
    Screen.back() down(1) select() snapshot(62)
    Screen.back() down(1) select() snapshot(63)
    Screen.back() down(1) select() snapshot(64)
    Screen.back() down(1) select() snapshot(65)
    Screen.back() key(39) down(1) select() snapshot(66)
    Screen.back() down(1) select() snapshot(67)
    Screen.back() key(39) down(1) select() snapshot(68)
    Screen.back() down(1) select() snapshot(69)
    Screen.back() down(1) select() snapshot(70)
    Screen.back() down(1) select() snapshot(71)
    Screen.back() key(39) key(39)
    Screen.show(true,true) snapshot(72)
    Screen.show(true,false)
    for i,value in {"Platinum","4.49","Pool 3P / 3D","Premium XL","Short","Normal","Off","Transport connection","Outbound","Instant","Detailed","Unrestricted"} do
        P.choose(i,assert(table.find(P.tools[i][2],value)))
    end
    P.choose(3,11) -- Set the range after the mutually exclusive airport filter.
    P.seed(stats.now)
    down(1) snapshot(73)
    key(38) key(38) select() snapshot(74)
    Screen.show(true,true) snapshot(75)
    Screen.show(true,false)
    Screen.back()
    key(39) down(1) select()
    check(P.value(1)=="Platinum","no immediate membership mutation")
    Screen.show(true,true) snapshot(76)
    select()
    check(P.value(1)=="Platinum","lock cancels open sheet")
    Screen.show(true,false)
    phoneDraw.menu=menu
    P.defaults()
    P.seed(stats.now)
end
local ride=require("rydeme/rides/ride")
local originalTrip=ride.trip
local trip={phase="ride",ticket={name="Economy XL",gross=83},info={kind="Group",pax=2,rideId="Economy XL",title="RydeXL  Est. $83",
    pickup="Avery Pawn",destination="Ambrosia",near="0.7 km",far="4.3 km"},
    record={row={riders=2},arrived=true,late=0,damage=0,comfort=100,journey={status="On time",traffic=0}}}
local originalCancel=ride.cancelReason
ride.trip=function() return trip end
ride.cancelReason=function() return "Stop safely to cancel" end
snapshot(34)
if not capture then
    local draw,rect,art,preview=phoneDraw.line,phoneDraw.rect,phoneDraw.menu,ride.cancelPreview
    local load=vise.gameui.picture_load
    vise.gameui.picture_load=function(path,name)
        if name=="rdyeme_menu" or name=="rdyeme_labels" then return nil end
        return load(path,name)
    end
    local bare=loaders["rydeme/ui/phone"]()
    bare.load()
    vise.gameui.picture_load=load
    local fallback=false
    local words,focus={}
    phoneDraw.line=function(x,y,s,...) words[s]=true return (if fallback then bare.line else draw)(x,y,s,...) end
    phoneDraw.rect=function(x,y,w,h,...)
        if x==43 and w==6 then focus=y end
        rect(x,y,w,h,...)
    end
    local function shows(n,...)
        table.clear(words)
        focus=nil
        snapshot(n)
        for _,s in {...} do check(words[s],"ride page "..n.." missing "..s) end
    end
    local info=trip.info
    shows(123,"$83","Group of 2","Stop safely to cancel","On time")
    trip.phase,info.pax,info.kind,trip.record.row.riders="pickup",1,"Solo",1
    trip.record.left,trip.record.arrived=28,false
    shows(137,"1 rider","Pickup in 00:28")
    trip.record.arrived=true
    trip.phase,trip.ticket.gross,trip.ticket.simulated="pickup",173,true
    info.kind,info.pax,info.purpose,info.surge="Shared",3,"Business",1.75
    trip.record.row.riders=3
    info.pickup="Vice City International Airport / Central Terminal"
    info.via,info.via3,info.leg,info.leg3="Ocean Beach","Leonida Keys","1.2 km","3.4 km"
    info.drops={{name="Ambrosia",km="4.3 km"},{name="Port Gellhorn",km="6.1 km"},{name="Vice Beach",km="2.5 km"}}
    ride.cancelReason=function() return nil end
    ride.cancelPreview=function() return {early=true,covered=true,balance={daily=1,weekly=3}} end
    shows(124,"Head to pickup","Pickup 1 / Current stop",info.pickup,"$173","Surge 1.75x","No payout")
    key(39) shows(125,"Drop 3","Vice Beach")
    key(37)
    key("RB") key("LB") shows(126,"Pickup 1 / Current stop")
    fallback,phoneDraw.menu=true,bare.menu
    key(40) shows(127,"Cancel ride")
    check(focus==1031,"cancel focus without artwork")
    select() shows(128,"Keep ride","Use 1 protection. No review or cancellation count.")
    check(focus==950,"safe default confirmation")
    Screen.back()
    trip.first,trip.phase=true,"find"
    shows(129,"Pickup 1 completed","Pickup 2 / Current stop","Finding your rider")
    trip.third,trip.phase=true,"wait"
    shows(130,"Pickup 3 / Current stop","Wait for your rider")
    trip.phase="board"
    ride.cancelReason=function() return "Wait for boarding" end
    key(40) shows(131,"Passengers boarding","Wait for boarding")
    check(focus==950,"boarding lock")
    trip.phase="choose_dest"
    shows(132,"Planning your route","Drop 1 / Current stop")
    trip.phase,trip.stopIndex,trip.record.comfort="ride",2,72
    shows(133,"Ride in progress","Drop 1 completed","Drop 2 / Current stop","Passenger comfort")
    trip.record.damage,trip.record.late=12,10
    for _,d in info.drops do d.name="Vice City International Airport / Central Terminal" end
    info.displayPurpose,info.bonus="Transport connection",74
    shows(138,"Late -10% / Damage -12%","Surge 1.75x +$74",info.pickup,"Vice Ci... Terminal")
    local short=require("rydeme/ui/text").stopName
    check(short("ABCDEF\195\169".."Q123456789012345",19)=="ABCDEF\195\169...789012345","whole accented glyphs")
    trip.exiting=true
    shows(134,"Passengers exiting","Wait for passenger exit.")
    trip.exiting,trip.phase=nil,"leave"
    shows(135,"Drop 3 completed","Passengers exiting")
    trip.record.pull=true
    shows(136,"Ride cancelled / Pull over safely","Allow riders to exit safely.")
    phoneDraw.line,phoneDraw.rect,phoneDraw.menu,ride.cancelPreview=draw,rect,art,preview
end
do
    local offers=require("rydeme/dispatch/offer")
    local peek,visible=offers.peek,offers.visible
    local info={rideId="Saver",amount="$135",pax=3,purpose="Shopping",note="Surge 1.50x +$45",
        pickup="Avery Pawn",near="0.7 km",drops={{name="Ambrosia",km="4.3 km"},{name="Port Gellhorn",km="6.1 km"},{name="Vice Beach",km="2.5 km"}}}
    local offer={info=info}
    ride.trip=function() return nil end
    offers.peek=function() return offer end
    offers.visible=function() return 23 end
    snapshot(48)
    info.via,info.via3,info.leg,info.leg3="Leonida Keys","Ocean Beach","1.2 km","3.4 km"
    snapshot(49)
    if not capture then
        -- Exercise the real glyph fallback with menu artwork unavailable.
        local load,draw,rect,decline=vise.gameui.picture_load,phoneDraw.line,phoneDraw.rect,ride.declineBalance
        local balance
        ride.declineBalance=function() return balance end
        for _,labels in {true,false} do
            vise.gameui.picture_load=function(path,name)
                if name=="rdyeme_menu" or (not labels and name=="rdyeme_labels") then return nil end
                return load(path,name)
            end
            local bare=loaders["rydeme/ui/phone"]()
            bare.load()
            phoneDraw.menu,phoneDraw.line=bare.menu,bare.line
            local marks={}
            phoneDraw.rect=function(x,y,w,h,...)
                if y==1085 and h==6 then table.insert(marks,{x,w}) end
                rect(x,y,w,h,...)
            end
            local function focused(x,w)
                table.clear(marks)
                snapshot(117)
                check(#marks==1 and marks[1][1]==x and marks[1][2]==w,"missing artwork focus "..x)
            end
            offer.previewSecond=nil
            focused(305,345)
            key("DPAD_LEFT") focused(40,251)
            key(39) focused(305,345)
            balance={declines=1}
            offer.previewSecond=nil
            focused(482,168)
            key(37) focused(190,283)
            key(37) focused(40,141)
            key(39) key(39) focused(482,168)
            offer.previewSecond,balance=nil,nil
        end
        vise.gameui.picture_load,phoneDraw.line,phoneDraw.rect,phoneDraw.menu,ride.declineBalance=load,draw,rect,menu,decline
        info.test=true
        info.note="TEST / No payout / Surge 1.50x +$45 / Distance up to +$12 / Stop +30s"
        snapshot(50)
        offer.info={rideId="Economy",amount="$43",pax=1,pickup="Vice Beach Hotel",near="1.2 km",
            destination="Little Haiti",far="4.8 km"}
        offers.visible=function() return 2 end
        snapshot(51)
        for _,party in {"Tourists","Family","Business"} do
            offer.info={rideId="RydeVans",amount="$167",pax=5,party=party,test=true,
                displayPurpose="Airport departure",pickup="Kowaachobee Hotel",near="0.0 km",
                destination="VCIA Central Terminal",far="4.1 km",note="TEST / No payout / Surge 2.00x +$80"}
            snapshot(111)
        end
    end
    offers.peek,offers.visible=peek,visible
end
ride.trip,ride.cancelReason=originalTrip,originalCancel
-- Same width for both renderers. Only the original exact run can opt in.
local function verifyLabel(text,face,size,align,group,expected)
    count=0
    local advance=phoneDraw.line(300,300,text,face,size,{100,90,80},0.5,align,group)
    check(count==expected and advance==phoneDraw.width(text,face,size),"label path "..text)
end
verifyLabel("Home","semibold",23,"center","tabs",if noLabels then 4 else 1)
verifyLabel("Home","semibold",23,"center",nil,4)
verifyLabel("Home","bold",23,"center","tabs",4)
verifyLabel("Home","semibold",22,"center","tabs",4)
verifyLabel("Home","semibold",23,"left","tabs",4)
verifyLabel("Café","semibold",23,"center","tabs",4)
phoneDraw.language("sc")
verifyLabel("中Home","semibold",23,"center","tabs",5)
phoneDraw.language(nil)
local brand=require("rydeme/core/config").rideName
for id,words in {Moto="RydeBike",Saver="RydeLite",Economy="RydeGo",Comfort="RydeGo",["Economy XL"]="RydeXL",
    Premium="RydePlus",["Premium XL"]="RydePlus XL",Executive="RydeBlack",Shared="RydePool"} do
    check(brand(id)==words,"service ID and display name")
    local ink=if noLabels then #words:gsub(" ","") else 1
    verifyLabel(words,"semibold",28,"left","rideType",ink)
    verifyLabel(words,"semibold",29,"left","request",ink)
    verifyLabel(words,"semibold",26,"left","history",ink)
    verifyLabel(words,"bold",19,"left","offer",ink)
end
verifyLabel(brand("Custom"),"bold",19,"left","offer",6)
verifyLabel("RydeLite (RydePool)","semibold",26,"left","history",18)
-- The locale atlas loads only on demand.
local lang=next(require("rydeme/ui/cjk").languages)
phoneDraw.language(lang)
check(paths.rdyeme_cjk=="rydeme/media/rdyeme_cjk.png","localized atlas loaded")
phoneDraw.language(nil)
-- If the host rejects the full-resolution mark, retain the atlas fallback.
local fallback=false
vise.gameui.picture_load=function(_,name) if name~="rdyeme_mark" then return name end end
vise.native.call=function(_,_,key,_,_,_,_,_,_,_,_,_,_,u,v)
    fallback=key=="rdyeme_menu"
end
local oldDraw=loaders["rydeme/ui/phone"]()
oldDraw.load()
oldDraw.drawing("mark",0,0,40,40,{255,255,255})
check(fallback,"generic symbol if partner logo fails")
print("Phone sprite checks",checks,"peak",peak)
