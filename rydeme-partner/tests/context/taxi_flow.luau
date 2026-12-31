-- Real phone, sign-in, dispatch, route planning, party boarding and payment.
-- As in demand_flow, the host, road timings and passenger world are simulated.
local cfg=require("rydeme/core/config")
local group=require("rydeme/dispatch/group")
local pref=require("rydeme/storage/preferences")
cfg.groups.enabled=true -- drive.luau otherwise restricts the fixture to Solo
pref.values.group=true
pref.values.taxiVoice=true
local calls={}
vise.audio={
    play_at=function(path)
        table.insert(calls,string.match(path,"/([a-z]+)_%d+%.wav$"))
        return #calls
    end,
    playing=function() return false end,
    stop=function() return true end,
}
model="0xBF0A70C52349C98F"
local raw=vise.native.call
local reads,blockedRider=0,nil
local kit=0xC9034744
local speed=0
local roster,positions,seatOf,occupants,exits,releases,goals={},{},{},{},{},{},{}
local empty=string.rep("\0",16)
-- The fake world supplies walkers before a hail. Only the game logic may
-- choose, claim and transfer them. Count forbidden calls even inside pcall.
local H=loaded.vise_helpers
local realPeds=loaders["rydeme/passengers/peds"]()
local passenger=require("rydeme/passengers/manager")
local cleanup=require("rydeme/passengers/cleanup")
local crowd,actors,claimed={},{},{}
local preview,serial,forbidden=nil,0,0
local function forbiddenCall()
    forbidden+=1
    error("Street must not create, clone, reposition or delete a rider")
end
H.create_ped_tracked,H.create_result,H.create_release=forbiddenCall,forbiddenCall,forbiddenCall
local function walkers(q,count)
    table.clear(crowd)
    local models={"0xD9A837F1D496EC8B","0x11CE72690BB236BC","0x18D8BBD5CD2EBEB3"}
    for i=1,count do
        serial+=1
        local ped=string.format("street%010d",serial)
        local actor={ped=ped,model=models[i],visible=true,since=U.clock,dx=.65,flags={}}
        actors[ped]=actor
        crowd[i]=ped
        positions[ped]={x=q.x+.6*(i-1),y=q.y,z=q.z}
    end
    preview=actors[crowd[1]]
end
realPeds.scan=function(x,y,z,radius,kind)
    local handles={}
    if kind==realPeds.PED_TYPE then
        for _,ped in crowd do
            local p=positions[ped]
            if p and (p.x-x)^2+(p.y-y)^2+(p.z-z)^2<=radius^2 then table.insert(handles,ped) end
        end
    end
    return {handles=handles,size=#handles,count=#handles}
end
local voice=loaded["rydeme/passengers/voice"]
voice.FARE_HAILS={0xA5AE8870,0x9CC6B259,0x9C023ECA}
voice.say=function(ped,context,delay,target,hand)
    if preview and ped==preview.ped and preview.visible and context==voice.FARE_HAILS and target=="player"
        and hand==true and not Ride.trip() and not Offer.pending() then
        preview.hailed=true
    end
end
local function exit(p)
    if seatOf[p]~=nil then occupants[seatOf[p]]=nil end
    seatOf[p]=nil
    positions[p]=point
end
local exists=H.entity_exists
H.entity_exists=function(p)
    if actors[p] then return not actors[p].gone end
    return exists(p)
end
loaded.vise_helpers.entity_coords=function(p)
    local actor=actors[p]
    if actor and not claimed[p] then
        if actor.gone or not positions[p] then return false end
        positions[p].x+=actor.dx*(U.clock-actor.since)
        actor.since=U.clock
    end
    local at=if seatOf[p] then point else positions[p] or point
    return true,at.x,at.y,at.z
end
local peds=loaded["rydeme/passengers/peds"]
local pedestrians={}
peds.streetWalkers=realPeds.streetWalkers
peds.streetSafe=realPeds.streetSafe
peds.standWalker=function(q)
    local ped=table.remove(pedestrians,1)
    if not ped then return nil end
    positions[ped]={x=q.x+6,y=q.y,z=q.z}
    return ped,"0xD9A837F1D496EC8B"
end
peds.ordinary=function(ped)
    if actors[ped] then return realPeds.ordinary(ped) end
    return not claimed[ped]
end
peds.of_model=function() return roster end
peds.scan=function() return {size=0} end
local clear=loaded["rydeme/passengers/clear"]
clear.look=function() return false end
clear.release,clear.stands_on=noop,noop
local settle=loaders["rydeme/locations/spot"]().settle
loaded["rydeme/locations/spot"].settle=function(j,d,companion)
    if companion then return settle(j,d,true) end
    j.spot=j.pickup j.door_done=true return "done"
end
Pick.pavement=function(q) return q end
Pick.fare_spot=Pick.pavement
local nav=loaded["rydeme/locations/nav"]
nav.ask=function(a,b) return {a,b} end
nav.read=function(q) return "found",{points=q,length=U.distance(q[1],q[2])} end
local board=loaders["rydeme/passengers/boarding"]()
for _,key in {"atDoor","groupRoute","seen_from","groupDoor","groupDistance"} do
    loaded["rydeme/passengers/boarding"][key]=board[key]
end
loaded["rydeme/locations/doors"].offset=function(_,r,f,z) return {x=point.x+r,y=point.y+f,z=point.z+z} end
local walk=loaded["rydeme/passengers/walk"]
walk.start=function(p,q) goals[p]=q return true end
walk.tick=function(p) positions[p]=goals[p] return "there" end
loaded["rydeme/passengers/exit"].start=function(p)
    exits[p]=(exits[p] or 0)+1
    exit(p)
end
local fare=loaded["rydeme/passengers/fare"]
local actualFare=loaders["rydeme/passengers/fare"]()
fare.detach,fare.flee,fare.lost=actualFare.detach,actualFare.flee,actualFare.lost
fare.release=function(p)
    if actors[p] then
        check(not actors[p].gone,"no release against a lost handle")
        exit(p)
        actualFare.own(p)
        return
    end
    require("rydeme/passengers/cleanup").handoff(p,false)
    releases[p]=(releases[p] or 0)+1
    exit(p)
end
vise.native.call=function(k,s,...)
    local a,b,c,d=...
    if k=="ENTITY::SET_PED_AS_NO_LONGER_NEEDED" then
        local ped=buffer.readstring(a,0,16)
        if not actors[ped] or actors[ped].gone or not claimed[ped] or cleanup.guard(ped) then forbiddenCall() end
        releases[ped]=(releases[ped] or 0)+1
        claimed[ped]=nil
        return
    end
    local actor=actors[a]
    if actor then
        if k=="PED::IS_PED_SITTING_IN_VEHICLE" and actor.unconfirmed then return false end
        if k=="TASK::TASK_ENTER_VEHICLE" then
            actor.entries=(actor.entries or 0)+1
            if actor.skipRetry and actor.entries>1 then return end
        end
        if k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" then
            actor.claims=(actor.claims or 0)+1
            if c~=false or claimed[a] or actor.gone then forbiddenCall() end
            if actor.refuse then return end
            claimed[a]=true
            table.insert(roster,a)
            return
        elseif k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return claimed[a]==true or actor.mission==true
        elseif k=="ENTITY::GET_ENTITY_MODEL" then return actor.model
        elseif k=="ENTITY::DOES_ENTITY_EXIST" then return not actor.gone
        elseif k=="ENTITY::IS_ENTITY_VISIBLE" then return actor.visible
        elseif actor.unreadable==k then error("status unavailable")
        elseif k=="ENTITY::IS_ENTITY_A_PED" or k=="PED::IS_PED_HUMAN" then return true
        elseif k=="PED::SET_PED_CAN_PLAY_GESTURE_ANIMS" and b==true then
            if not Offer.pending() and not Ride.trip() then actor.gesture=true end
            return
        elseif k=="ENTITY::SET_ENTITY_VISIBLE" or k=="ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY"
            or k:find("SET_ENTITY_COORDS") or k:find("COPY_PED") or k:find("CLONE_PED") then forbiddenCall()
        elseif actor.flags[k] then return true
        elseif k=="PED::IS_PED_A_PLAYER" or k=="PED::IS_PED_DEAD_OR_DYING" or k=="PED::IS_PED_IN_COMBAT"
            or k=="PED::IS_PED_FLEEING" or k=="PED::IS_PED_RAGDOLL" or k=="PED::IS_PED_USING_ANY_SCENARIO" then
            return false
        end
    end
    if k=="ENTITY::DELETE_ENTITY" or k=="PED::DELETE_PED" then forbiddenCall() end
    if type(a)=="string" and a:sub(1,4)=="walk" then
        if k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" then
            assert(c==false and not claimed[a])
            claimed[a]=true
            table.insert(roster,a)
            return
        elseif k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return claimed[a]==true
        elseif k=="ENTITY::GET_ENTITY_MODEL" then return "0xD9A837F1D496EC8B"
        elseif k=="ENTITY::DOES_ENTITY_EXIST" then return true
        elseif k=="ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY" then error("moved stand walker") end
    end
    if k=="VISE::_GET_VEHICLE_MOD_KIT_HASH" then
        assert(s=="h->u32" and select(1,...)==cab)
        reads+=1
        return kit
    elseif k=="ENTITY::GET_ENTITY_FORWARD_VECTOR" then return 0,1,0
    elseif k=="ENTITY::GET_ENTITY_SPEED" and a==cab then return speed
    elseif k=="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD" then
        -- Spawn.lead casts from the candidate pavement altitude plus 2.5 m.
        if select(5,...) then buffer.writef32(select(5,...),8,1) end
        buffer.writef32(d,0,if Ride.trip() then pickup.z else c-2.5)
        return true
    elseif k=="ENTITY::DOES_ENTITY_EXIST" and a=="donor" then return true
    elseif k=="PED::IS_PED_HUMAN" and a=="donor" then return true
    elseif k=="VEHICLE::IS_VEHICLE_SEAT_FREE" then return not occupants[b]
    elseif k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return if b==-1 then "player" else occupants[b] or empty
    elseif k=="PED::IS_PED_IN_ANY_VEHICLE" then return seatOf[a]~=nil
    elseif k=="PED::GET_VEHICLE_PED_IS_USING" then return if seatOf[a] then cab else empty
    elseif k=="PED::IS_PED_SITTING_IN_VEHICLE" or k=="PED::IS_PED_IN_VEHICLE" then return a=="player" or seatOf[a]~=nil
    elseif k=="VISE::_CREATE_PED" then
        if #crowd>0 then forbiddenCall() end
        local ped=string.char(65+#roster)
        table.insert(roster,ped)
        positions[ped]={x=b,y=c,z=d}
        return 1
    elseif k=="TASK::TASK_ENTER_VEHICLE" then
        check(not occupants[d] and not seatOf[a] and d>=0 and d<=2,"distinct seat assignment")
        if blockedRider==a then return end
        occupants[d],seatOf[a]=a,d
        return
    end
    return raw(k,s,...)
end
-- Exercise the real Group draw with a deterministic high popularity roll.
local wanted=2
local source,refuse,marker,lastStreet
local size=group.taxiSize
group.taxiSize=function(kind,capacity,roll)
    if source=="Street" then return size(kind,capacity,roll) end
    return size(kind,capacity,if wanted==3 then 0.9 else 0.1)
end
local draw=group.draw
group.draw=function(name,stats,roll,purpose)
    if source=="Street" then return draw(name,stats,roll,purpose) end
    return draw(name,stats,if wanted==1 then 0.01 else 0.99,purpose)
end
open()
local vehicle=Tiers.check(cab,true)
check(not vehicle.taxi and vehicle.rows[9] and not vehicle.rows[9].on,"default off before shift")
tabs(1)
for _=1,8 do table.clear(lines) move(40) end
check(lines["RydeTaxi"] and lines["End   /   9 of 9"],"fitted taxi appears on Ride Types")
selectRow()
frame(.2)
check(Tiers.check(cab,true).taxi,"selection in current profile")
tabs(-1)
selectRow()
close()
check(Ride.on_shift() and Ride.standMapActive(),"signed in with taxi stands")
check(calls[1]=="shift","Maria signs in")
do
    local idle=reads
    for _=1,20 do frame(.1) end
    check(reads==idle and not Offer.pending(),"idle taxi shift does not poll kit")
end
local curb=require("rydeme/dispatch/curb")
local taxi=require("rydeme/economy/taxi")
local scan,budget=curb.tick,taxi.offer
do
    local oldSite,oldPoint,oldNative=C.curb,point,vise.native.call
    local scans,flags=0,0
    C.curb=function() scans+=1 return nil end
    vise.native.call=function(k,s,...)
        if k=="PATH::GET_VEHICLE_NODE_PROPERTIES" then
            local _,_,_,_,out=...
            buffer.writeu32(out,0,flags)
            return true
        end
        return oldNative(k,s,...)
    end
    local function probe(kmh,at)
        point,speed=at,kmh/3.6
        local before=scans
        local sh={cab=cab,standHint=U.clock+100}
        scan(sh,0.1)
        return scans-before
    end
    local central=C.taxiStand(5585)
    local function offset(n) return {x=central.x+n,y=central.y,z=central.z} end
    check(probe(80,offset(36))==1 and probe(81,offset(36))==0,"80 km/h upper limit")
    check(probe(40,offset(34))==0 and probe(40,offset(36))==1,"35 metre exclusion")
    check(probe(40,C.taxiHub)==0,"no hails in hub")
    flags=64
    check(probe(45,offset(36))==0,"no highway hails")
    flags=0
    C.curb,point,vise.native.call,speed=oldSite,oldPoint,oldNative,0
end
check(pref.values.taxiMode==nil,"no dispatch filter")
local cooldownEnd
local startStreet=passenger.streetStart
passenger.streetStart=function(vehicle,origin,...)
    if source=="Street" then walkers(origin.wait,wanted) end
    return startStreet(vehicle,origin,...)
end
curb.tick=function(sh,dt)
    -- Independent scenarios skip only the wait left by the prior synthetic trip.
    if source=="Street" and not marker and not sh.curb then sh.hailAt=nil end
    if source=="Street" and not cooldownEnd then
        cooldownEnd=U.clock+40
        sh.offer_at=cooldownEnd
    end
    local busy,origin,channel,lead=scan(sh,dt)
    if sh.curb and not marker and (source~="Street" or (preview and preview.visible and preview.hailed)) then
        marker=sh.curb.origin
        check(not Offer.pending() and not Ride.trip(),"no parallel app offer or booking")
        if source=="Street" then
            local interval=sh.hailAt-U.clock
            check(interval>=10 and interval<=90,"next hail timed from visibility")
            check(preview.gesture and #roster==wanted and roster[1]==preview.ped,"one gesturing lead on approach")
            check(U.distance(positions[preview.ped],marker)<=10 and U.distance(point,marker)>12,"lead at curb before stop")
        else check(not preview and #roster==0,"stand cue has no pre-booking rider") end
    end
    return busy,origin,channel,lead
end
taxi.offer=function()
    math.randomseed(if refuse then 4 else 1)
    return budget()
end
for _,scenario in {
    {"App",2},{"App",3},{"App",1},{"App",3,"blocked"},
    {"Stand",2,5585},{"Stand",1,6185,"counter"},{"Stand",3,5609},
    {"Street",1,6265,"refuse"},{"Street",3,6289,"counter"},
    {"Street",2,6657},{"Street",1,6665},{"Street",3,6305,nil,"vanish"},{"Street",1,6313,"depart"},
    {"Street",2,6313,nil,"flicker"},{"Street",2,6313,nil,"outside"},
    {"Street",2,6313,nil,"conflict"},{"Street",2,6313,nil,"noReturn"},
    {"Street",2,6313,nil,"neverConfirmed"},
    {"App",1,"loseKit"},
} do
    local n=scenario[2]
    wanted=n
    blockedRider=if scenario[3]=="blocked" then "C" else nil
    source=scenario[1]
    if scenario[5] then cooldownEnd=nil end
    refuse=scenario[4]=="refuse"
    lastStreet,marker=marker,nil
    preview=nil
    table.clear(crowd)
    local paid=credits
    local slot=scenario[3]
    pedestrians=if slot==5609 then {"walk1","walk2"} elseif slot==6185 then {"walk3"} else {}
    local row=source=="Street" and C.resolve(slot)
    point=if source=="Stand" then C.taxiStand(slot)
        elseif source=="Street" then {x=row[2]/10-3,y=row[3]/10-65,z=row[4]/10} else dense
    if slot==5585 then
        check(not C.curb(C.taxiHub,nil,-1),"hub is not a stand")
        local yard=C.taxiStand(-3)
        check(C.curb(yard,nil,-3).name=="VCIA Taxi Yard","yard pickup has an offer log name")
        check(yard.x==-1933.259 and yard.y==-588.966 and yard.wait.y==-585.895,"VCIA yard curb and sidewalk")
        for _,bay in {9473,6529,7129,8929,-3} do
            local site=C.taxiStand(bay)
            check(site and not C.surveyStop(bay),"taxi-only bay "..bay)
            local origin=C.curb(site,nil,bay)
            check(origin and origin.slot==bay and origin.wait,"walkable taxi bay "..bay)
            check(not C.curb(C.taxiHub,nil,bay),"remote hub cannot trigger bay "..bay)
        end
        check(not C.taxiStand(9481),"neighboring transit bay excluded")
        local south=C.taxiStand(5617)
        check(south.x==-2222.362 and south.y==-902.497 and south.wait.y==-904.497,"VCIA South owner bay")
        check(C.curb(south,nil,5617) and not C.curb(C.surveyStop(5617),nil,5617),"South stand moved")
        check(point.x==-2307.015 and point.y==-782.151 and point.wait.x==-2311.015,"VCIA Central owner bay")
    elseif slot==5609 then
        check(point.x==-2156.15 and point.y==-621.37 and point.wait.y==-617.37,"VCIA North owner bay")
        check(not C.curb(C.surveyStop(slot),nil,slot),"old van stop no longer triggers taxi")
    end
    speed=if source=="Street" then 7 else 0
    for _,t in {roster,positions,seatOf,occupants,exits,releases,goals} do table.clear(t) end
    -- Replay the same curb across fault cases without the previous
    -- pickup's freshness penalty. Destination checks stay unchanged.
    local place=Pick.contextPlace
    if scenario[5] and n==2 then
        Pick.contextPlace=function(row,drop,repeatTest)
            return place(row,drop,not drop or repeatTest)
        end
    end
    local offer
    for _=1,600 do
        frame()
        if marker and source=="Street" then point=marker speed=0 end
        offer=Offer.peek()
        if offer and offer.started then break end
    end
    Pick.contextPlace=place
    check(forbidden==0,"no tracked creation or clone during search")
    check(offer and offer.started and not Ride.trip(),"explicit response required")
    if source=="App" and n==2 then
        local showing=reads
        for _=1,25 do frame() end
        check(Offer.peek()==offer and reads==showing,"displayed offer does not poll kit")
    end
    if source=="Street" and refuse then
        check(U.clock<cooldownEnd,"street negotiation during app cooldown")
    end
    local info=offer.info
    check(calls[#calls]==(if source=="Stand" then "stand" elseif n>1 then "group" else "pickup"),"correct radio call "..tostring(calls[#calls]))
    check(info.rideId=="RydeTaxi" and info.taxiSource==source,"expected "..source.." got "..tostring(info.taxiSource).." for "..tostring(scenario[5] or slot))
    if source~="App" then
        check(marker and offer.pickup==marker and marker.slot==slot,"exact curb")
        check(info.supplement==(if n>1 then 6 else 0),"no local approach fee")
    end
    check(info.kind==(if n==1 then "Solo" else "Group") and info.pax==n,"expected party size")
    check(not info.via and not info.via3 and not info.drops and offer.pickup.slot~=offer.dest.slot,"one pickup and one drop")
    check(credits==paid and info.surge==demand.at(demand.current(),offer.pickup).rate,"locked local quote")
    if source=="Street" then
        check(preview and preview.visible and #roster==n and forbidden==0,"actual Street walkers only")
        for _,ped in crowd do
            local guard=cleanup.guard(ped)
            check(table.find(roster,ped) and actors[ped].claims==1 and guard and guard.ambient
                and not seatOf[ped] and not releases[ped],"guard each waiting walker without replacement")
        end
    else
        check(not preview and #roster==0,"App and Stand remain actor-free until acceptance")
    end
    local before=reads
    pickup,dest=offer.pickup,offer.dest
    local original,declines=info.gross,Stats.now.declined
    check((info.clue~=nil)==(source~="App"),"one speaker per curb offer")
    local native=require("rydeme/ui/prompt")
    check(native.hasFare()==(source~="App"),"native fare controls on curb offers")
    if scenario[4]=="depart" then
        speed=7
        Offer.respond(offer,"accept")
        frame()
        check(not Ride.trip() and not Offer.pending() and not native.hasFare(),"moving cab cannot accept a stale hail")
        check(releases[preview.ped]==1 and not seatOf[preview.ped] and forbidden==0,"withdrawn lead released once")
        check(credits==paid and Stats.now.declined==declines and Ride.on_shift(),"drive-away safe withdrawal")
        continue
    end
    if source=="Street" and n==2 and scenario[5] then preview.unconfirmed=true end
    if refuse or (source~="App" and n==2 and not scenario[5]) then
        local function tap(key)
            buttons[key]=true frame(.05) frame(.05)
            buttons[key]=false frame(.05)
        end
        frame(.05)
        check(words[0xBF03BCA5]=="Change fare (D-pad L/R)" and words[0x26806143]=="Select meter (+0%)" and offer.card.info.note:find(if source=="Stand" then "Taxi stand" else "Street pickup",1,true),"right side only")
        local connected,edge=vise.input.pad_connected,vise.input.pad_just_pressed
        vise.input.pad_connected=function() return true end
        if slot==5585 or slot==6657 then
            -- The label registry updates before the native prompt text. Break
            -- the second write in both directions, then hold Accept through
            -- failed registration and recovery. Only a new press can submit.
            if slot==5585 then
                vise.input.pad_just_pressed=function(k) return k=="DPAD_RIGHT" end
                frame(.05)
                check(offer.fareStep==1,"fixed fare before failed decrease")
            end
            local old,t=vise.native.call,offer.t
            vise.native.call=function(k,...)
                if k=="HUD::UI_PROMPT_SET_TEXT" then
                    if slot==6657 then return false end
                    error("HUD label unavailable")
                end
                return old(k,...)
            end
            vise.input.pad_just_pressed=function(k) return k==(if slot==5585 then "DPAD_LEFT" else "DPAD_RIGHT") end
            frame(.05)
            check(not offer.shortcuts and not native.hasFare() and not words[0x26806143],"failed write disarms conflicting fare")
            vise.input.pad_just_pressed=function() return false end
            buttons[1]=true
            for _=1,13 do frame(.1) end
            check(not offer.shortcuts and not Ride.trip() and Offer.peek()==offer,"persistent HUD failure blocks stale acceptance")
            vise.native.call=old
            for _=1,13 do frame(.1) end
            check(Offer.peek()==offer and offer.t>t+2 and native.hasFare() and not Ride.trip(),"recover without held acceptance or timer reset")
            check((offer.fareStep or 0)==0 and words[0x26806143]=="Select meter (+0%)","fresh prompts agree on meter")
            buttons[1]=false
            frame(.05)
        end
        for _,key in {"DPAD_RIGHT","DPAD_LEFT"} do
            vise.input.pad_just_pressed=function(k) return k==key end
            frame(.05)
            check(offer.fareStep==(if key=="DPAD_RIGHT" then 1 else 0) and Offer.pending(),"D-pad "..key)
        end
        vise.input.pad_connected,vise.input.pad_just_pressed=connected,edge
        for i=1,3 do
            tap(5)
            check(offer.fareStep==i and words[0x26806143]==string.format("Select $%d fixed (+%.1f%%)",original+i*5,500*i/original),"native fixed step "..i)
            check(not Ride.trip() and Offer.pending(),"cycling does not submit")
        end
        if not refuse then
            tap(5)
            check(offer.fareStep==0 and words[0x26806143]=="Select meter (+0%)","cycle back to meter")
        end
        buttons[1]=true
    elseif scenario[4]=="counter" then
        table.clear(lines)
        open()
        frame(.4)
        check(lines[info.clue] and lines["Use meter"],"curb passenger and metered choice on phone")
        for i=1,3 do
            move(39)
            frame(.1)
            check(offer.taxiChoice==i and lines["Ask $"..(original+i*5).." fixed"],"price step "..i)
        end
        selectRow()
        close()
    elseif scenario[4] then
        Offer.respond(offer,"counter",15)
        Offer.respond(offer,"counter",5)
    else
        Offer.respond(offer,"accept")
    end
    frame()
    buttons[1]=false
    check(not native.hasFare(),"native controls released after response")
    local job=Ride.trip()
    if job then check(not Ride.standMapActive(),"stand map hidden while assigned") end
    check(calls[#calls]==(if refuse then "cancel" else "accepted"),"Maria confirms response")
    if refuse then
        check(not job and not Offer.pending() and credits==paid and #roster==1,"refusal no payment or replacement")
        check(releases[preview.ped]==1 and not seatOf[preview.ped] and forbidden==0,"visible lead handed back once")
        check(Stats.now.declined==declines and Ride.on_shift(),"refusal preserves shift")
        continue
    end
    -- A waiting street lead can begin boarding on the acceptance tick.
    check(reads>before and job,"fresh fitted kit on acceptance")
    if source=="App" then check(reads==before+1,"single fresh kit read on App acceptance") end
    if source=="Street" then
        check((job.phase=="wait" or job.phase=="board") and job.fare==preview.ped
            and require("rydeme/passengers/cleanup").matches(job.fare,cab,job.ticket),"street lead transfers to the paid ticket")
    else
        check(job.phase=="pickup" or (source=="Stand" and (job.phase=="find" or job.phase=="wait")),"ordinary pickup phase")
    end
    check(job.info.pax==info.pax and job.ticket.pair==(n>1) and job.ticket.name=="RydeTaxi","accepted party")
    local extra=if source~="App" then (if scenario[4] then 15 else 0) else nil
    check(job.ticket.counter==extra and job.ticket.gross==original+(extra or 0) and table.isfrozen(job.ticket),"first response locked")
    check(job.ticket.rate==1 and job.ticket.gross==Pay.estimate(job.ticket.meters,info.surge)+info.supplement+(extra or 0),"standard base and one supplement")
    local function drive(to)
        local start=point
        local prior=reads
        for i=1,80 do
            point={x=start.x+(to.x-start.x)*i/80,y=start.y+(to.y-start.y)*i/80,z=to.z}
            frame()
            if i==40 then check(reads==prior,"no kit polling en route") end
        end
    end
    if source=="App" then drive(pickup) end
    if scenario[5]=="vanish" then actors[crowd[3]].gone=true end
    -- Session 205: the companion confirms first. While the lead boards,
    -- the companion stops reporting seated for more than two seconds.
    if source=="Street" and n==2 and scenario[5] then
        local mode=scenario[5]
        local ped=crowd[2]
        local rider=actors[ped]
        for _=1,80 do
            if job.party.confirmed~=nil and seatOf[job.fare]~=nil then break end
            frame(.1)
        end
        local seat=job.party.confirmed
        check(seat~=nil and seat==seatOf[ped] and not job.confirmed,"rider 2 confirmed first")
        preview.unconfirmed=false
        if mode=="flicker" or mode=="neverConfirmed" then
            rider.unconfirmed=true
        else
            exit(ped)
            rider.skipRetry=mode=="noReturn"
            if mode=="conflict" then occupants[seat]="unrelated" end
        end
        if mode=="flicker" then
            for _=1,32 do frame(.1) end
            check(Ride.trip()==job and job.phase=="wait" and credits==paid,"hold during 3.2s sitting flag gap")
            check(job.confirmed~=nil and rider.entries==1,"retain lead progress without re-entering an occupied seat")
            rider.unconfirmed=false
        elseif mode=="outside" then
            speed=4
            for _=1,17 do frame(.1) end
            check(rider.entries==1,"no re-entry while moving")
            speed=0
        end
        for _=1,320 do if job.phase=="ride" or not Ride.trip() then break end frame(.1) end
        if mode=="conflict" or mode=="neverConfirmed" or mode=="noReturn" then
            check(not Ride.trip() and credits==paid and job.record.row.total==0,"unresolved party cannot ride or pay: "..mode)
            check(rider.entries==(if mode=="noReturn" then 2 else 1),"bounded retries with verified vacancy only: "..mode)
            check(releases[ped]==1 and releases[preview.ped]==1 and not cleanup.pending(job.ticket),"release both on failed recovery")
            continue
        end
        check(job.phase=="ride" and seatOf[ped]==seat and rider.entries==(if mode=="outside" then 2 else 1),
            "both original riders verified after "..mode)
    end
    for _=1,350 do if job.phase=="ride" or not Ride.trip() then break end frame() end
    if scenario[5]=="vanish" then
        actualFare.tick(.1)
        check(not Ride.trip() and credits==paid and job.record.row.total==0,"lost Street companion cancels without payment")
        check(#roster==3 and forbidden==0 and not cleanup.pending(job.ticket),"no replacement or stale claim")
        check(releases[crowd[1]]==1 and releases[crowd[2]]==1 and not releases[crowd[3]],"only remaining walkers released")
        continue
    end
    if blockedRider then
        check(not Ride.trip() and #roster==3 and credits==paid and job.record.row.total==0,"failed trio never paid")
        for _,ped in roster do check(releases[ped]==1,"failed party release once") end
        continue
    end
    if job.phase~="ride" then print(table.concat(logs," | ",math.max(1,#logs-12))) end
    check(job.phase=="ride" and #roster==info.pax and (if n>1 then group.together(job) else group.confirmed(cab,job.fare)~=nil),"full party seated")
    if slot==5609 or slot==6185 then
        local first=if slot==5609 then "walk1" else "walk3"
        check(goals[first] and seatOf[first]~=nil and require("rydeme/passengers/cleanup").guard(first).ambient,"same walker boarded")
        if slot==5609 then check(goals.walk2 and seatOf.walk2~=nil and roster[3]=="C","two walkers with one fallback") end
    end
    if source=="Street" then
        for _,ped in crowd do
            check(actors[ped].claims==1 and seatOf[ped]~=nil and cleanup.matches(ped,cab,job.ticket)
                and cleanup.guard(ped).ambient,"original Street party boarded on one confirmed ticket")
        end
        check(job.fare==preview.ped and seatOf[preview.ped]~=nil and not releases[preview.ped],"same lead seated without replacement")
    end
    check((job.localLead==true)==(source~="App"),"checked local lead for every curb pickup")
    check(job.record.row.riders==info.pax and credits==paid,"no early credit")
    local boarded=reads
    if slot=="loseKit" then kit=0 end
    drive(dest)
    for _=1,25 do if not Ride.trip() then break end frame() end
    if slot=="loseKit" then
        check(reads==boarded+1 and not Ride.trip() and credits==paid,"kit lost in transit blocks payment")
        check(not Pay.finish(job.ticket,cab,0,job.record,true),"unfitted taxi cannot replay settlement")
        check(releases[job.fare]==1,"failed kit verification releases rider")
        kit=0xC9034744
        marker=lastStreet
        continue
    end
    check(not Ride.trip() and credits==paid+1 and money>0,"one payment after arrival")
    check(reads==boarded+1,"one fresh taxi kit verification for settlement")
    check(job.record.row.gross==info.gross and not Pay.finish(job.ticket,cab,0,job.record,true),"no replay")
    for _,ped in roster do check(exits[ped]==1 and releases[ped]==1,"one exit and release per rider") end
    print("taxi",source,"to payment",checks,"checks",info.pax,"riders")
end
-- Exercise the production selector and handoff independently of route timing.
passenger.streetStart=startStreet
group.draw,group.taxiSize=draw,size
point={x=marker.x-3,y=marker.y-65,z=marker.z}
do
    local function prepare(count)
        for _,t in {roster,positions,seatOf,occupants,releases,goals} do table.clear(t) end
        walkers(marker.wait,count)
    end
    local function invite()
        local token=passenger.streetStart(cab,marker)
        check(token~=nil,"start a new ambient search")
        local state=passenger.streetTick(token,point)
        if state=="busy" then
            U.clock+=.6
            state=passenger.streetTick(token,point)
        end
        return token,state
    end
    for _,reason in {"empty","mission","hidden","PED::IS_PED_DEAD_OR_DYING","PED::IS_PED_A_PLAYER",
        "PED::IS_PED_IN_ANY_VEHICLE","PED::IS_PED_IN_COMBAT","PED::IS_PED_FLEEING",
        "PED::IS_PED_RAGDOLL","PED::IS_PED_USING_ANY_SCENARIO","unreadable","outside","otherFloor","claimFailed"} do
        prepare(if reason=="empty" then 0 else 1)
        if reason=="mission" then preview.mission=true
        elseif reason=="hidden" then preview.visible=false
        elseif reason=="unreadable" then preview.unreadable="PED::IS_PED_IN_COMBAT"
        elseif reason=="outside" then positions[preview.ped].x+=11
        elseif reason=="otherFloor" then positions[preview.ped].z+=4
        elseif reason=="claimFailed" then preview.refuse=true
        elseif preview then preview.flags[reason]=true end
        local token,state=invite()
        passenger.streetCancel(token)
        check(state=="blocked" and #roster==0 and not next(releases),"no claim or substitute: "..reason)
        if preview then
            check(not cleanup.guard(preview.ped) and (reason=="claimFailed" or not preview.claims),"unsafe actor untouched: "..reason)
        end
    end
    for _,mode in {"stationary","opposite","distant","duplicate","unsafe"} do
        prepare(2)
        if mode=="stationary" then preview.dx=0 actors[crowd[2]].dx=0
        elseif mode=="opposite" then actors[crowd[2]].dx=-.65
        elseif mode=="distant" then positions[crowd[2]].x+=3
        elseif mode=="duplicate" then crowd[2]=crowd[1]
        else actors[crowd[2]].flags["PED::IS_PED_FLEEING"]=true end
        local token,state=invite()
        check(state=="ready" and #token.members==1 and #roster==1,"no false group: "..mode)
        passenger.streetCancel(token)
        passenger.streetCancel(token)
        check(releases[roster[1]]==1 and not cleanup.guard(roster[1]),"single handoff after repeated cancellation")
    end
    for capacity=0,2 do
        prepare(3)
        for seat=capacity,2 do occupants[seat]="unrelated" end
        local token,state=invite()
        check(#roster==capacity and (if capacity==0 then state=="blocked" else state=="ready"
            and #token.members==capacity),"reserve only free seats before offer")
        passenger.streetCancel(token)
        for _,ped in roster do check(releases[ped]==1,"release seat-limited walkers") end
    end
    prepare(2)
    actors[crowd[2]].refuse=true
    local partial,status=invite()
    check(status=="blocked" and releases[crowd[1]]==1 and not releases[crowd[2]]
        and not cleanup.pending(partial.ticket),"failed companion claim unwinds only owned pedestrians")
    prepare(1)
    local changing=passenger.streetStart(cab,marker)
    check(passenger.streetTick(changing,point)=="busy","first observation never claims")
    U.clock+=.4
    check(passenger.streetTick(changing,point)=="busy" and #roster==0,"wait for two spaced observations")
    preview.model="0x11CE72690BB236BC"
    U.clock+=.2
    check(passenger.streetTick(changing,point)=="blocked" and not preview.claims,"reused handle rejected")
    prepare(3)
    local token,state=invite()
    check(state=="ready" and #token.members==3 and #roster==3,"three walkers observed moving together")
    actors[crowd[2]].gone=true
    check(not passenger.streetValid(token),"lost companion invalidates invitation")
    passenger.streetCancel(token)
    for _,ped in crowd do
        check(not cleanup.guard(ped) and (actors[ped].gone or releases[ped]==1),"aborted group releases verified walkers")
    end
    local j={info={taxiSource="Street",kind="Group",pax=2},ordinal=2,cab=cab,spot=marker.wait,tries=0}
    check(not passenger.make_fare(j) and not j.fare and #roster==3,"missing companion cannot enter passenger fallback")
    check(forbidden==0,"no Street creation, deletion or relocation")
    table.clear(crowd)
    preview=nil
end
do
    local p=require("rydeme/passengers/peds")
    local pilot=require("rydeme/passengers/pilot")
    local old,begin,blocked,call=p.passer_by,pilot.begin,pilot.blocked,vise.native.call
    local found,spawns=true,0
    p.passer_by=function(x,y,z,r) assert(r==30) return if found then "donor" else nil,1 end
    pilot.begin=function() spawns+=1 return true end
    pilot.blocked=function() return false end
    vise.native.call=function(name,sig,a,...)
        if name=="ENTITY::GET_ENTITY_MODEL" and a=="donor" then return "0x1234567812345678" end
        return call(name,sig,a,...)
    end
    local j={info={taxiSource="Stand",purpose="Standard"},spot=marker,tries=0,spawn_decided=true,checkPlacement=function() return true end}
    passenger.make_fare(j)
    check(j.source=="donor" and spawns==0,"local stand donor first")
    found=false
    j.source=nil
    check(passenger.make_fare(j) and spawns==1,"empty stand uses spawner")
    p.passer_by,pilot.begin,pilot.blocked,vise.native.call=old,begin,blocked,call
end
unload()
check(credits==11 and not next(roads),"clean unload")
print("taxi flow including ambient hail, refusal, drive-away and group cleanup",checks,"checks")
