-- Taxi gates and local route selection using the in-memory VISE and road proxy.
local Pref=require("rydeme/storage/preferences")
local Profiles=require("rydeme/career/profiles")
local Group=require("rydeme/dispatch/group")
local Cabs=require("rydeme/vehicles/cabs")
local Donor=require("rydeme/passengers/donor")
local kit,kitReads,roadState,free=0,0,false,3
local modules=loaded
local far,loaded,height,slope=false,true,0,1
local bodyHealth=1
local engineHealth=1
local base=vise.native.call
vise.native.call=function(name,sig,a,b,c,d,e,...)
    if name=="VEHICLE::GET_VEHICLE_ENGINE_HEALTH" then return engineHealth end
    if name=="VEHICLE::GET_VEHICLE_BODY_HEALTH" then return bodyHealth end
    if name=="VISE::_GET_VEHICLE_MOD_KIT_HASH" then
        assert(a==cab and sig=="h->u32")
        kitReads+=1
        if kit=="error" then error("kit unavailable") end
        return kit
    elseif name=="VEHICLE::IS_VEHICLE_SEAT_FREE" then return b<free
    elseif name=="PATH::GET_SAFE_COORD_FOR_PED" then
        buffer.writef32(e,0,a+(if far then 50 else 0))
        buffer.writef32(e,4,b)
        buffer.writef32(e,8,c)
        return true
    elseif name=="PATH::IS_NAVMESH_LOADED_IN_AREA" then return loaded
    elseif name=="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD" then
        buffer.writef32(d,0,c-(if buffer.len(e)==24 and not far then 2.5 else 1.5)+height)
        buffer.writef32(e,8,slope)
        return true
    elseif name=="PATH::IS_POINT_ON_ROAD" then return roadState end
    return base(name,sig,a,b,c,d,e,...)
end
local stanier,sojourn="0xBF0A70C52349C98F","0xAFB9906D03F76A66"
do
    local previous,lights,fail=vise.native.call,0,false
    vise.native.call=function(name,sig,...)
        local v,x,y,z=...
        if name=="ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS" then
            if fail then error("offset unavailable") end
            assert(v==cab and x==0 and z==(if y>0 then 1.21 else 1.25))
            return 10,20+y,30
        elseif name=="GRAPHICS::DRAW_LIGHT_WITH_RANGE" then
            local a,b,c,r,g,blue,range,intensity=...
            assert(a==10 and c==30 and math.abs(b-(if lights==0 then 18.79 else 20.32))<0.001)
            assert(r==255 and g==178 and blue==35 and range==(if b>20 then 0.24 else 0.20) and intensity==8)
            lights+=1
        else return previous(name,sig,...) end
    end
    Cabs.drawTaxiSign(cab,stanier)
    Cabs.drawTaxiSign(cab,nil)
    check(lights==0,"skip uncalibrated sign")
    Cabs.drawTaxiSign(cab,string.lower(sojourn))
    check(lights==2,"two Sojourn panels")
    fail=true
    Cabs.drawTaxiSign(cab,sojourn)
    check(lights==2,"no light on failed coordinates")
    vise.native.call=previous
end
-- A closer person on departures or a protected actor must not mask an arrivals rider.
do
    local H=require("vise_helpers")
    local P=require("rydeme/passengers/peds")
    local scan,pos,api=P.scan,H.entity_coords,vise.native.call
    local q={x=0,y=0,z=2}
    local people={"upper","mission","inCar","combat","flee","ragdoll","visitor"}
    P.scan=function() return {handles=people} end
    H.entity_coords=function(ped) return true,table.find(people,ped),0,if ped=="upper" then 9 else 2 end
    vise.native.call=function(k,s,ped,...)
        if not table.find(people,ped) then return api(k,s,ped,...) end
        if k=="ENTITY::GET_ENTITY_MODEL" then return "0xD9A837F1D496EC8B" end
        if k=="ENTITY::IS_ENTITY_A_PED" or k=="PED::IS_PED_HUMAN" or k=="ENTITY::IS_ENTITY_VISIBLE" then return true end
        if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return ped=="mission" end
        if k=="PED::IS_PED_IN_ANY_VEHICLE" then return ped=="inCar" end
        if k=="PED::IS_PED_IN_COMBAT" then return ped=="combat" end
        if k=="PED::IS_PED_FLEEING" then return ped=="flee" end
        if k=="PED::IS_PED_RAGDOLL" then return ped=="ragdoll" end
        if k=="PED::IS_PED_USING_ANY_SCENARIO" then return ped=="visitor" end
        return false
    end
    check(P.standWalker(q,{rideId="RydeTaxi"})=="visitor","stand recruits waiting visitor on same floor")
    table.remove(people)
    check(P.standWalker(q,{rideId="RydeTaxi"})==nil,"no eligible walker")
    P.scan,H.entity_coords,vise.native.call=scan,pos,api
end

-- Exercise the actual hub loop without spawning, touching the player's bank or claiming ambient actors.
do
    local U=require("rydeme/core/util")
    local H=require("vise_helpers")
    local Peds=require("rydeme/passengers/peds")
    local C=require("rydeme/dispatch/context")
    local Marks=require("rydeme/locations/marks")
    local oldNative,oldPos,oldSpeed,oldExists,oldModel=vise.native.call,U.position,U.speed,U.exists,U.model_of
    local oldCab,oldKey,oldPad,oldScan,oldMark=H.current_vehicle,vise.input.just_pressed,vise.input.pad_just_pressed,Peds.scan,Marks.second
    local now,oldBody,oldKit,oldModelId,reads=U.clock,bodyHealth,kit,model,kitReads
    local held=false
    local marker=nil
    local priorUI=modules.game_ui
    modules.game_ui={}
    local ui=modules.game_ui
    local prompt,rows,selectRow=nil,nil,nil
    local lock,personal,fail=7,true,true
    local hotwire,starts=true,0
    local exiting,park=false,C.taxiHub
    -- Observe the actual issue/refund path. A write acknowledgement alone is
    -- insufficient, so the double can independently lose the next balance read.
    local ledger={balance=1000,entries={},generation=91,reads=0}
    local backupCab="0x9901"
    local generation,currentSave=Stats.generation,Stats.current
    Stats.generation=function() return ledger.generation end
    Stats.current=function(expected) return expected==ledger.generation end
    local function cash(key,delta)
        assert(key==0x545AA73A)
        if delta==0 then
            ledger.reads+=1
            if ledger.onRead then
                local fn=ledger.onRead
                ledger.onRead=nil
                fn()
            end
            if ledger.unreadable then ledger.unreadable=nil return nil end
            return ledger.balance
        end
        table.insert(ledger.entries,{delta=delta,driver=Profiles.id,generation=ledger.generation,
            unlocked=lock==1 and not personal and not hotwire,marked=marker~=nil})
        if (ledger.mode=="ignoreRefund" and delta>0) or (ledger.mode=="ignoreDebit" and delta<0) then return ledger.balance end
        ledger.balance+=delta
        if (ledger.mode=="wrongDebit" and delta<0) or (ledger.mode=="wrongRefund" and delta>0) then
            ledger.balance+=1
        end
        if (ledger.mode=="uncertainDebit" and delta<0) or (ledger.mode=="uncertainRefund" and delta>0) then
            ledger.unreadable=true
        end
        return ledger.balance
    end
    ui.group=function(q)
        prompt=q.options[1]
        return {remove=function() prompt=nil end}
    end
    ui.menu=function(q,opts) rows=q selectRow=opts.on_select return true end
    ui.close_menu=function() rows=nil end
    ui.is_menu_open=function() return rows~=nil end
    local function press(n)
        if n==-1 then prompt.on_select() prompt=nil
        elseif n>0 then rows=nil selectRow(n) end
        U.clock+=.4
        Tiers.hubTick(.1,true,false)
    end
    model,kit,bodyHealth=sojourn,0x000EFAC4,1
    vise.input.pad_just_pressed=function() return false end
    H.current_vehicle=function() return if held then cab else nil end
    U.position=function() return park end
    U.speed=function() return 0 end
    U.exists=function() return true end
    U.model_of=function() return model end
    Peds.scan=function() return {handles={cab},count=1} end
    Marks.second=function(pt) marker=pt end
    vise.native.call=function(k,s,...)
        if select(1,...)==backupCab then
            if k=="ENTITY::GET_ENTITY_MODEL" then return model end
            if k=="VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS" then ledger.alternate=true end
        end
        if k=="ENTITY::GET_ENTITY_MODEL" and select(1,...)==cab then return model end
        if k=="TASK::TASK_LEAVE_VEHICLE" then assert(select(2,...)==cab) exiting=true return end
        if k=="VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED" then
            local c,value=...
            assert(c==cab and s=="h,b->")
            hotwire=value return
        end
        if k=="VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING" then return starts>0 end
        if k=="VEHICLE::SET_VEHICLE_ENGINE_ON" then
            local c,value=...
            assert(c==cab and held and value and not hotwire)
            starts+=1 return
        end
        if k=="VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS" then return lock end
        if k=="VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED" then return personal end
        if k=="VEHICLE::SET_VEHICLE_DOORS_LOCKED" then
            local c,value=...
            assert(c==cab)
            if not fail then lock=value end
            return
        end
        if k=="VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED" then personal=select(3,...) return end
        if k=="VEHICLE::IS_VEHICLE_SEAT_FREE" and select(2,...)==-1 then return not held end
        if k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" then return end
        if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return false end
        if k=="VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS" then return 0 end
        if k=="VEHICLE::IS_VEHICLE_DRIVEABLE" or k=="VEHICLE::IS_VEHICLE_SEAT_FREE" then return true end
        if k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return if held then H.player_ped() else nil end
        if k=="VISE::_ADD_CASH" then return cash(...) end
        return oldNative(k,s,...)
    end
    Tiers.clearRental()
    for _,office in {C.gellhornHub,C.rentalOffice} do
        local scan,spawn,api=Peds.scan,H.spawn_vehicle_tracked,vise.native.call
        local calls=0
        park=office
        local bay=if office==C.gellhornHub then C.gellhornBay else C.officeBay
        H.spawn_vehicle_tracked=function(m,x,y,z,h)
            check(m==sojourn and x==bay.x and y==bay.y and math.abs(z-(bay.z-0.82))<0.01 and h==bay.heading,"surveyed Sojourn")
            calls+=1
            return nil
        end
        vise.native.call=function(k,s,...)
            if k=="MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD" then
                local x,y,z,g,n=...
                buffer.writef32(g,0,bay.z-1)
                buffer.writef32(n,8,1)
                return true
            end
            return api(k,s,...)
        end
        press(0)
        check(prompt.text=="Rent a taxi" and Tiers.rentalSummary().destination==park,"nearest rental desk")
        press(-1)
        check(rows[1].enabled and not rows[2].enabled,"desk prepares only Sojourn")
        press(1) press(1)
        check(calls==0 and not marker,"occupied rental bay")
        Peds.scan=function() return {handles={},count=0} end
        press(0) press(-1) press(1) press(1)
        check(calls==1 and not marker and not Tiers.rentalSummary().vehicle,"failed spawn no lease")
        -- Exercise real preparation and refund paths with a single occupied bay.
        do
            local beforeDriver,wasFail,api2=Profiles.id,fail,vise.native.call
            local exists,oldPosition=U.exists,U.position
            local present,owner,passenger,removed=false,true,false,0
            local delayed=false
            local empty=string.rep("\0",16)
            local pin,clears,blind=nil,0,false
            Profiles.id,fail=3,false
            U.position=function(a) return if a==cab then bay else park end
            U.exists=function(a) return if a==cab then present else exists(a) end
            Peds.scan=function(_,_,_,_,kind)
                local blocked=present and kind==2
                return {count=if blocked then 1 else 0,handles=if blocked then {cab} else {}}
            end
            H.spawn_vehicle_tracked=function()
                assert(not present,"no stacked spawns")
                present=true
                return {entity=cab,done=true}
            end
            vise.native.call=function(k,s,a,b,...)
                if k=="MAP::IS_WAYPOINT_ACTIVE" then return pin~=nil end
                if k=="MAP::_GET_WAYPOINT_COORDS" then
                    if blind or not pin then return nil end
                    return pin.x,pin.y,pin.z
                end
                if k=="MAP::SET_WAYPOINT_OFF" then clears+=1 pin=nil return end
                if k=="HUD::_SET_NEW_WAYPOINT_AT_COORD" then pin={x=a,y=b,z=select(1,...)} return end
                if k=="0x6641A3E95C5A9BCF" then return end
                if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return owner end
                if k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then
                    return if held and b==-1 then H.player_ped() elseif passenger and b==0 then "foreign" else empty
                end
                if k=="ENTITY::DELETE_ENTITY" then
                    assert(owner and not passenger and not held and buffer.readstring(a,0,#cab)==cab)
                    removed+=1
                    if not delayed then present=false end
                    return
                end
                return api2(k,s,a,b,...)
            end
            local function book()
                local readsBefore=kitReads
                Tiers.requestRental(1,sojourn)
                for _=1,12 do press(0) if marker then break end end
                check(kitReads-readsBefore==1,"one fresh kit check per prepared checkout")
                check(marker and present and Tiers.rentalSummary().reserved,"office checkout after cleanup")
            end
            book()
            Tiers.cancelReservation()
            press(0)
            check(not present and removed==1 and not marker,"cancelled office spawn vacates only bay")
            book()
            U.clock+=121 press(0) press(0)
            check(not present and removed==2 and not marker,"expired office spawn vacates only bay")
            book()
            passenger=true
            Tiers.cancelReservation() press(0)
            check(present and removed==2,"hidden passenger blocks cancellation cleanup")
            passenger=false
            Tiers.clearRental()
            present,owner=false,false
            book()
            Tiers.cancelReservation() press(0)
            check(present and removed==2,"never delete after loss of mission ownership")
            Tiers.clearRental()
            present,owner=false,true
            book()
            delayed=true
            Tiers.cancelReservation() press(0)
            check(present and removed==3,"deferred native removal")
            held=true
            U.clock+=1 press(0)
            check(removed==3,"player entry blocks removal retry")
            held,delayed=false,false
            U.clock+=1 press(0)
            check(not present and removed==4,"vacated delayed spawn cleared")
            book()
            Tiers.cancelReservation()
            kit=0
            press(0)
            check(present and removed==4,"changed kit blocks cleanup")
            kit=0x000EFAC4
            Tiers.clearRental()
            present=false
            Tiers.routeRental(3)
            check(pin and pin.x==C.taxiLot.x,"browse yard-only vehicle routes to VCIA")
            Tiers.routeRental(1)
            check(pin and pin.x==office.x,"switch between owned rental routes")
            Tiers.requestRental(3,"0xBCAF15C845737BDD")
            Tiers.routeRental(3)
            check(pin and pin.x==C.taxiLot.x,"yard request replaces old office route")
            Tiers.cancelRequest()
            check(not pin,"cancel pending route")
            book()
            Tiers.routeRental(1)
            check(pin and pin.x==bay.x,"route to prepared cab")
            Tiers.cancelReservation() press(0)
            check(not pin and not present,"clear pickup on refund")
            book()
            Tiers.routeRental(1)
            U.clock+=121 press(0) press(0)
            check(not pin and not present,"clear pickup on timeout")
            book()
            Tiers.routeRental(1)
            held=true press(0)
            check(not pin,"pickup clears reservation pin")
            held=false press(0)
            Tiers.routeRental(1)
            held=true press(0)
            check(not pin,"re-enter clears locate pin")
            held=false
            Tiers.clearRental()
            present=false
            local changed={x=bay.x+.5,y=bay.y,z=bay.z}
            pin=changed
            Tiers.routeRental(1)
            check(pin==changed,"never replace existing player route")
            pin=nil
            book()
            Tiers.routeRental(1)
            pin=changed
            local prior=clears
            Tiers.cancelReservation() press(0)
            check(pin==changed and clears==prior,"nearby player replacement survives refund")
            pin=nil
            book()
            Tiers.routeRental(1)
            blind=true
            Tiers.cancelReservation() press(0)
            check(pin and clears==prior,"unreadable waypoint survives cancellation")
            blind=false
            pin=nil
            starts=0
            Tiers.clearRental()
            U.exists,U.position,Profiles.id,fail,vise.native.call=exists,oldPosition,beforeDriver,wasFail,api2
            lock,personal,hotwire=7,true,true
        end
        Peds.scan,H.spawn_vehicle_tracked,vise.native.call=scan,spawn,api
        park=C.taxiHub
    end
    press(0)
    check(prompt.text=="Rent a taxi","information counter interaction")
    local terms=Tiers.rentalSummary()
    check(terms.rate==50 and terms.minutes==30 and terms.minimum==85 and terms.repair==250,"phone terms match desk")
    Tiers.requestRental(1,terms.fleet[1].model)
    press(0)
    check(not prompt and not rows and Tiers.rentalSummary().pending=="Sojourn","phone request hides desk")
    Tiers.cancelRequest()
    press(0)
    check(prompt.text=="Rent a taxi","desk resumes after app cancellation")
    press(-1) press(0)
    check(rows[1].text:find("Sojourn") and not rows[2].enabled,"native list and unavailable fleet")
    press(1)
    check(Tiers.requestRental(1,terms.fleet[1].model)=="Rental already in progress" and not Tiers.rentalSummary().pending,"desk blocks app while confirming")
    check(#rows==3 and rows[1]=="Pay $50 now  /  Sojourn" and rows[2]=="Pay $65 now  /  With waiver" and rows[3]=="Back" and not marker and lock==7,"upfront terms before confirmation")
    press(1)
    check(not marker and lock==7 and personal and hotwire,"failed unlock rolls back")
    check(#ledger.entries==0,"no payment for an unconfirmed, failed spawn or failed unlock")
    fail=false
    press(0) press(-1) press(0) press(1) press(1)
    check(marker==C.taxiHub and lock==1 and not personal and not hotwire and starts==0,"only verified unlocked cab is marked")
    local issue=ledger.entries[1]
    check(#ledger.entries==1 and issue.delta==-50 and issue.unlocked and not issue.marked and ledger.balance==950,
        "desk charges once between key verification and marking")
    check(Tiers.rentalSummary().canCancel and Tiers.rentalSummary().vehicle=="Sojourn","desk reservation visible on phone")
    lock=7 U.clock+=1 press(0)
    check(lock==1,"auto relock before boarding corrected")
    local stableReads=kitReads
    for _=1,9 do press(0) end
    check(kitReads==stableReads,"unlocked parked rental does not poll kit")
    hotwire=true held=true press(0) press(0)
    check(kitReads>stableReads,"verify kit on driver handoff")
    stableReads=kitReads
    for _=1,30 do U.clock+=.4 Tiers.hubTick(.1,false,true) end
    check(kitReads==stableReads,"driving a verified rental does not poll kit")
    press(0)
    check(not hotwire and starts==1,"ignition ready once on driver entry")
    check(not Tiers.rentalSummary().canCancel and Tiers.cancelReservation()=="Reservation no longer available","no cancel after entry")
    check(#ledger.entries==1 and ledger.balance==950,"driver entry neither charges again nor permits a refund")
    check(not marker and prompt and prompt.text=="Return taxi","driver within 8m sees return only, never rent")
    for _,bay in {C.officeBay,C.gellhornBay,C.taxiReturn} do
        local outside={x=bay.x+8.01,y=bay.y,z=bay.z}
        park=outside
        check(Tiers.rentalSummary().collectionFee==100 and Tiers.requestCollection(false):find("$100",1,true),"paid pickup outside return bay")
        check(Tiers.rentalSummary().confirmCollection,"outside confirmation active")
        park={x=bay.x+8,y=bay.y,z=bay.z}
        local q=Tiers.rentalSummary()
        check(q.inReturnBay and not q.collectionFee and not q.confirmCollection,"free return at 8 m, discard paid confirmation")
        park=outside
        check(not Tiers.rentalSummary().confirmCollection and Tiers.requestCollection(true):find("$100",1,true),"crossing out requires fresh confirmation")
        park=bay
        press(0)
        check(prompt and prompt.text=="Return taxi","free world prompt inside bay")
        park=outside
        check(not Tiers.rentalSummary().confirmCollection,"bay entry invalidates confirmation with phone closed")
    end
    park={x=C.taxiReturn.x+8.01,y=C.taxiReturn.y,z=C.taxiReturn.z}
    press(0)
    check(not prompt,"no return outside bay")
    do
        local api,fix,stats=vise.native.call,H.repair_vehicle,require("rydeme/storage/stats")
        local current,bank,writes,repairs,blocked=stats.current,600,0,0,true
        stats.current=function() return true end
        vise.native.call=function(k,s,b,d,...)
            if k=="VISE::_ADD_CASH" then
                if d~=0 and not blocked then bank+=d writes+=1 end
                return bank
            end
            return api(k,s,b,d,...)
        end
        H.repair_vehicle=function(c) assert(c==cab) bodyHealth=1 repairs+=1 return true end
        check(not Tiers.rentalSummary().autoRepair,"auto repair defaults off")
        engineHealth=.72
        check(Tiers.toggleAutoRepair():find("On") and Tiers.rentalSummary().repair==325,"auto repair premium")
        for i=1,10 do U.clock+=.4 Tiers.hubTick(.1,false,false) end
        check(repairs==0 and writes==0,"no automatic repair online")
        local oldSpeed=U.speed
        U.speed=function() return 5 end
        for i=1,10 do press(0) end
        U.speed=oldSpeed
        check(repairs==0 and writes==0,"no repair in motion")
        blocked=false
        H.repair_vehicle=function() repairs+=1 return true end
        for i=1,7 do press(0) end
        check(repairs==1 and writes==0 and Tiers.rentalRefusal()=="Confirming repair.","verify engine before billing")
        engineHealth=nil press(0)
        check(writes==0 and Tiers.rentalRefusal()=="Confirming repair.","missing engine cannot confirm payment")
        engineHealth=1
        press(0) press(0)
        check(bank==275 and writes==1 and repairs==1 and Tiers.repairDue(cab)==0,"single automatic $325 debit")
        engineHealth=.72
        for i=1,9 do press(0) end
        check(writes==1 and repairs==1 and not Tiers.rentalSummary().autoRepair,"low balance stops retries")
        engineHealth=1
        bank,writes,repairs,blocked=600,0,0,true
        H.repair_vehicle=function(c) assert(c==cab) bodyHealth=1 repairs+=1 return true end
        bodyHealth=0.72 press(0)
        check(not prompt and not Tiers.requestCollection(false):find("Return here"),"no roadside repair or damaged collection")
        park=C.taxiReturn press(0)
        check(prompt and prompt.text:find("Repair"),"VCIA workshop")
        press(-1) press(1)
        check(repairs==1 and writes==0 and Tiers.repairDue(cab)==250,"failed payment retains invoice")
        blocked=false
        press(0) press(-1) press(1) press(0)
        check(writes==1 and bank==350 and repairs==1 and Tiers.repairDue(cab)==0,"one debit and one repair on retry")
        check(Tiers.requestCollection(false):find("free"),"no fee in return bay")
        park=require("rydeme/economy/services").nearest(park).Repair.point
        bodyHealth=0.6 press(0)
        local _,bay=C.nearestTaxiHub(park)
        check(Tiers.rentalSummary().destination==bay,"route to taxi bay even at a closer garage")
        check(prompt and prompt.text:find("Repair"),"Pay n Spray workshop")
        H.repair_vehicle=function() bodyHealth=1 bank-=250 writes+=1 return true end
        press(-1) press(1) press(0)
        check(writes==2 and bank==100 and Tiers.repairDue(cab)==0,"no duplicate shop charge")
        vise.native.call,H.repair_vehicle,stats.current=api,fix,current
    end
    park={x=C.taxiReturn.x+8,y=C.taxiReturn.y,z=C.taxiReturn.z}
    press(0)
    check(prompt and prompt.text=="Return taxi","return at 8m boundary")
    press(-1)
    check(rows[1]=="Return Sojourn","return confirmation")
    kit=0
    check(Tiers.check(cab,true).reason,"unfitted rental never falls through to ordinary dispatch")
    press(1)
    check(not exiting and lock==1 and not Tiers.canReserve(),"changed kit blocks return before driver exit")
    kit=0x000EFAC4
    press(0) press(-1)
    press(1)
    check(exiting and lock==1 and not Tiers.canReserve(),"exit before locking and releasing")
    U.clock+=11 press(0)
    check(lock==1 and not Tiers.canReserve(),"blocked exit retains lease")
    press(0) press(-1) press(1)
    local oldCreate,oldResult,oldRelease=H.create_ped_tracked,H.create_result,H.create_release
    local worker="abcdefghijklmnop"
    local emptySeat=string.rep("\0",16)
    local Voice=require("rydeme/passengers/voice")
    local savedSay,hellos=Voice.say,0
    Voice.say=function(who,line,delay,target)
        assert(who==worker and target==H.player_ped() and line==Voice.FARE_GREET)
        hellos+=1
    end
    local valetModel,entered,driving,departed,released=nil,false,false,false,false
    H.create_ped_tracked=function(m,x,y,z)
        assert(x==-1892.336 and y==-589.555 and z==2.151)
        check(m=="0x6C7F0ABD02029174","Maria 02 collects VCIA returns")
        valetModel=m return 78
    end
    H.create_result=function(id) assert(id==78) return 2,worker end
    H.create_release=function(id) assert(id==78) released=true return true end
    local savedNative=vise.native.call
    local yardClaimed=false
    vise.native.call=function(k,s,...)
        local target,vehicle=...
        if k=="TASK::TASK_ENTER_VEHICLE" then
            assert(target==worker and vehicle==cab and lock==1 and personal)
            entered=true return
        end
        if k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return if vehicle==-1 and entered then worker else emptySeat end
        if k=="VEHICLE::IS_VEHICLE_SEAT_FREE" then return vehicle~=-1 or not entered end
        if k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" and target==cab then yardClaimed=true return end
        if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return target==worker or yardClaimed end
        if k=="VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED" and vehicle==worker then return end
        if k=="VEHICLE::SET_VEHICLE_ENGINE_ON" and entered then return end
        if k=="TASK::TASK_VEHICLE_DRIVE_WANDER" then
            assert(target==worker and vehicle==cab and entered)
            driving=true return
        end
        if k=="PED::SET_PED_KEEP_TASK" then return end
        if k=="ENTITY::SET_PED_AS_NO_LONGER_NEEDED" then departed=true return end
        return savedNative(k,s,...)
    end
    U.model_of=function(c) return if c==worker then valetModel else model end
    held=false press(0)
    check(lock==2 and personal and hotwire and Tiers.canReserve(),"return locks after exit")
    check(#ledger.entries==1 and ledger.balance==950,"normal return keeps the first paid period")
    press(0) press(0)
    check(hellos==1,"attendant greets player once")
    Voice.say=savedSay
    check(entered and released and driving and not departed and personal,"tracked attendant takes locked return")
    local savedPark=park
    park={x=park.x+65,y=park.y,z=park.z}
    press(0)
    check(not departed,"keep collection until 30 seconds")
    U.clock+=30 press(0)
    check(not departed,"never delete with driver seated")
    entered=false
    press(0)
    check(departed,"release worker after exit")
    park=savedPark
    vise.native.call=savedNative
    H.create_ped_tracked,H.create_result,H.create_release=oldCreate,oldResult,oldRelease
    local fleet=Tiers.rentalSummary().fleet
    Tiers.requestRental(5,fleet[1].model)
    check(Tiers.canReserve(),"reject wrong model for selected index")
    Tiers.requestRental(5,fleet[5].model)
    Tiers.requestRental(1,fleet[1].model)
    check(Tiers.rentalSummary().pending=="Stanier G2" and not Tiers.canReserve(),"only one request")
    press(0) press(0)
    check(not Tiers.canReserve() and not marker,"wait for parked stock to stream")
    U.clock+=11 press(0) press(0)
    check(Tiers.canReserve() and not marker,"no Sojourn substitute")
    local yardCab="0x9900"
    Peds.scan=function() return {handles={yardCab},count=1} end
    local previousCab=cab
    cab=yardCab
    model,kit=stanier,0xC9034744
    -- This is separate, locked yard stock, not the attendant's last cab.
    lock,personal,hotwire=7,true,true
    Tiers.requestRental(5,fleet[5].model)
    press(0) press(0)
    check(marker and Tiers.rentalSummary().vehicle=="Stanier G2" and not Tiers.canReserve(),"exact model issued at yard without counter")
    check(#ledger.entries==2 and ledger.entries[2].delta==-40 and ledger.balance==910,"phone reservation charges once on issue")
    local originalDriver=Profiles.id
    Profiles.id=originalDriver+1
    check(Tiers.rentalSummary().otherDriver and not Tiers.canReserve(),"profile switch cannot duplicate rental")
    Tiers.cancelReservation()
    check(#ledger.entries==2 and ledger.balance==910,"other driver cannot refund")
    Profiles.id=originalDriver
    Tiers.requestRental(1,fleet[1].model)
    check(not Tiers.rentalSummary().pending,"reserved cab blocks second request")
    check(Tiers.rentalSummary().canCancel and Tiers.cancelReservation()=="Reservation cancelled. $40 refunded.","app cancellation")
    Tiers.cancelReservation()
    check(#ledger.entries==3 and ledger.entries[3].delta==40 and ledger.balance==950,"repeat cancel never duplicates refund")
    check(lock==7 and personal and hotwire and not marker and Tiers.canReserve(),
        "cancellation restores parked keys and clears marker")
    Tiers.requestRental(5,fleet[5].model)
    press(0) press(0)
    U.clock+=121 press(0)
    check(Tiers.canReserve() and not marker,"expired reservation released")
    U.clock+=121 press(0)
    check(#ledger.entries==5 and ledger.entries[4].delta==-40 and ledger.entries[5].delta==40 and ledger.balance==950,
        "uncollected rental expires and refunds exactly once")
    do
        -- Each case starts a new mocked world. Never reset a live payment
        -- guard within the case, including after repeat inputs and timeouts.
        local scan,exists=Peds.scan,U.exists
        local function reserve(balance,mode,waiver,alternate)
            Tiers.clearRental()
            marker,held,lock,personal,hotwire=nil,false,7,true,true
            ledger={balance=balance,entries={},generation=91,reads=0,mode=mode}
            Peds.scan=if alternate then function() return {handles={backupCab,cab},count=2} end else scan
            Tiers.requestRental(5,model,waiver)
            check(#ledger.entries==0 and not marker,"request alone never bills")
            press(0) press(0)
            if alternate then press(0) end
            Peds.scan=scan
        end
        local function paid(rate)
            local entry=ledger.entries[1]
            check(marker and #ledger.entries==1 and entry.delta==-rate and entry.unlocked and not entry.marked
                and ledger.balance==500-rate,"one verified prepaid issue")
        end
        local function refunded(rate)
            local entry=ledger.entries[2]
            check(#ledger.entries==2 and entry.delta==rate and entry.driver==originalDriver and entry.generation==91
                and ledger.balance==500 and Tiers.canReserve() and not marker,"full refund to original driver and save only")
        end
        reserve(39,nil,false,true)
        check(#ledger.entries==0 and ledger.balance==39 and not marker and not Tiers.rentalSummary().vehicle
            and not ledger.alternate and lock==7 and personal and hotwire,"insufficient funds restores keys and stops checkout")
        reserve(500,"ignoreDebit",false,true)
        check(#ledger.entries==1 and ledger.balance==500 and not marker and not Tiers.rentalSummary().vehicle
            and not ledger.alternate and lock==7 and personal and hotwire,"confirmed failed debit does not try a second vehicle")
        reserve(500,nil,true)
        paid(52)
        ledger.onRead=function() Tiers.cancelReservation() end
        Tiers.cancelReservation()
        check(not ledger.onRead and ledger.balance==500 and #ledger.entries==2,"nested cancellation during refund cannot pay twice")
        refunded(52)
        reserve(500)
        paid(40)
        Tiers.hubUnload()
        Tiers.hubUnload()
        refunded(40)
        reserve(500)
        paid(40)
        U.exists=function(c) return c~=cab end
        press(0) press(0)
        U.exists=exists
        refunded(40)
        reserve(500)
        paid(40)
        lock,fail=7,true
        U.clock+=2 press(0) press(0)
        fail=false
        refunded(40)
        reserve(500)
        paid(40)
        Profiles.id=2
        U.clock+=121 press(0) press(0)
        check(#ledger.entries==1 and not Tiers.canReserve(),"inactive driver retains a pending refund")
        Profiles.id=originalDriver
        press(0) press(0)
        refunded(40)
        reserve(500)
        paid(40)
        ledger.generation=92
        Tiers.cancelReservation()
        press(0)
        check(#ledger.entries==1 and not Tiers.canReserve(),"new save cannot receive old refund")
        ledger.generation=91
        Tiers.cancelReservation()
        refunded(40)
        reserve(500)
        paid(40)
        local revision=Profiles.revision
        Profiles.revision=function(driver) return revision(driver)+1 end
        Tiers.cancelReservation()
        check(#ledger.entries==1 and Tiers.rentalSummary().refundPending==40,"reset profile cannot receive predecessor's refund")
        Profiles.revision=revision
        Tiers.cancelReservation()
        refunded(40)
        reserve(500,"ignoreRefund")
        paid(40)
        Tiers.cancelReservation()
        check(#ledger.entries==2 and ledger.balance==460 and not Tiers.canReserve(),"confirmed failed refund retained")
        check(Tiers.rentalSummary().canCancel and Tiers.rentalSummary().refundPending==40,"retry pending refund in Rentals")
        ledger.mode=nil
        Tiers.cancelReservation()
        Tiers.cancelReservation()
        check(#ledger.entries==3 and ledger.entries[3].delta==40 and ledger.balance==500 and Tiers.canReserve(),
            "explicit retry of known failure credits once")
        for _,mode in {"uncertainDebit","uncertainRefund","wrongDebit","wrongRefund"} do
            reserve(500,mode,false,true)
            local refund=mode:find("Refund")~=nil
            if refund then paid(40) Tiers.cancelReservation()
            else check(not marker and not Tiers.rentalSummary().vehicle,"no delivery after unconfirmed debit") end
            check(Tiers.rentalSummary().uncertain and not Tiers.rentalSummary().canCancel,"unknown payment status cannot be retried")
            for _=1,3 do
                U.clock+=121
                Tiers.cancelReservation()
                Tiers.requestRental(5,model)
                press(0) press(0) press(0)
            end
            check(#ledger.entries==(if refund then 2 else 1) and not Tiers.canReserve()
                and not ledger.alternate,"unknown outcome blocks automatic, alternate and manual retries: "..mode)
        end
        Profiles.id=3
        reserve(500,nil,true)
        check(marker and Tiers.cancelReservation()=="Reservation cancelled. Simulated refund."
            and ledger.reads==0 and #ledger.entries==0,"developer issue and refund never access bank")
        Profiles.id=originalDriver
        reserve(500)
        paid(40)
        U.clock+=100 press(0)
        held=true press(0)
        for _=1,1799 do assert(not Tiers.rentalTime(1,true)) end
        check(#ledger.entries==1 and ledger.balance==460,"pickup delay does not shorten first paid period")
        check(Tiers.rentalTime(1,true) and #ledger.entries==2 and ledger.balance==420,"second debit after 30 minutes at wheel")
        held=false
        U.exists=function(c) return c~=cab end
        press(0)
        U.exists=exists
        check(#ledger.entries==2 and Tiers.canReserve(),"lost vehicle after driving never refunded")
        Tiers.clearRental()
        lock,personal,hotwire=7,true,true
        ledger={balance=1000,entries={},generation=91,reads=0}
    end
    do
        local stats=require("rydeme/storage/stats")
        local current,api,fix=stats.current,vise.native.call,H.repair_vehicle
        local bank,writes=1000,0
        stats.current=function() return true end
        vise.native.call=function(k,s,b,d,...)
            if k=="VISE::_ADD_CASH" then
                if d~=0 then writes+=1 bank+=d end
                return bank
            end
            return api(k,s,b,d,...)
        end
        H.repair_vehicle=function() bodyHealth=1 return true end
        Tiers.requestRental(5,model,true)
        check(Tiers.rentalSummary().rate==52,"covered Stanier price before handoff")
        press(0) press(0)
        check(bank==948 and writes==1 and marker,"waiver charged at issue")
        held=true press(0)
        check(Tiers.rentalSummary().waiver and Tiers.rentalSummary().rate==52,"waiver locked on lease")
        check(bank==948 and writes==1,"single combined rent and premium")
        check(not Tiers.rentalSummary().autoRepair,"new lease does not inherit auto repair")
        Tiers.toggleAutoRepair()
        bodyHealth=.6
        for i=1,8 do press(0) end
        check(bodyHealth==1 and writes==1 and bank==948,"automatic waiver repair remains free")
        Tiers.toggleAutoRepair()
        park=C.taxiReturn
        H.repair_vehicle=function() return true end
        bodyHealth=.50 press(0)
        check(prompt and prompt.text=="Repair taxi  $0","50 percent covered")
        press(-1) press(1)
        check(Tiers.rentalRefusal()=="Confirming repair." and writes==1,"wait for physics confirmation")
        bodyHealth=1 press(0)
        H.repair_vehicle=function() bodyHealth=1 return true end
        check(bodyHealth==1 and bank==948 and writes==1,"covered repair no write")
        bodyHealth=.49 press(0)
        check(prompt and prompt.text=="Repair taxi  $250","below 50 not covered")
        press(-1) press(1)
        check(bank==698 and writes==2,"below threshold charged once")
        park={x=park.x+45,y=park.y,z=park.z}
        bodyHealth=.70 press(0)
        local info=Tiers.rentalSummary()
        check(not Tiers.requestMechanic and not info.canCall and not info.roadside and writes==2,"no mobile mechanic or charge")
        for _,pair in {{C.taxiHub,C.taxiReturn},{C.gellhornHub,C.gellhornBay},{C.rentalOffice,C.officeBay}} do
            park=pair[1]
            press(0)
            local repair=Tiers.rentalSummary()
            check(repair.destination==pair[2] and repair.location==park.label,"repair route to "..park.label)
        end
        bodyHealth=1 held=false park=savedPark
        Tiers.clearRental()
        stats.current,vise.native.call,H.repair_vehicle=current,api,fix
    end
    local prices={50,65,60,55,40}
    for i,row in fleet do check(row.rate==prices[i],"price "..row.name) end
    for i,k in {[2]=0x9AC32B0F,[3]=0xD147010D,[4]=0x44D11AD0} do
        model,kit=fleet[i].model,k
        Tiers.requestRental(i,model)
        if i==2 then
            local stream=Peds.scan
            Peds.scan=function() return {handles={},count=0} end
            press(0) U.clock+=2 press(0)
            check(Tiers.rentalSummary().pending=="Granger","wait for delayed Granger")
            Peds.scan=stream
            U.clock+=2
        end
        press(0) press(0)
        check(Tiers.rentalSummary().rate==prices[i],"locked price "..fleet[i].name)
        check(marker and Tiers.rentalSummary().vehicle==fleet[i].name,"yard issue "..fleet[i].name)
        U.clock+=121 press(0)
    end
    local donorCabClaimed=false
    vise.native.call=function(k,s,...)
        if k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" and select(1,...)==cab then donorCabClaimed=true return end
        if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return donorCabClaimed end
        return savedNative(k,s,...)
    end
    Tiers.requestRental(4,fleet[4].model)
    press(0) press(0)
    held=true press(0) press(-1) press(1)
    local pass,ordinary=Peds.passer_by,Peds.ordinary
    Peds.passer_by=function() return worker end
    Peds.ordinary=function(p) return p==worker end
    local donorEntered,deleted=false,false
    local attempts=0
    vise.native.call=function(k,s,...)
        if k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then return donorCabClaimed end
        if k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then return emptySeat end
        if k=="TASK::TASK_ENTER_VEHICLE" then donorEntered=select(1,...)==worker return end
        if k=="ENTITY::DELETE_ENTITY" then attempts+=1 deleted=true return end
        return savedNative(k,s,...)
    end
    H.create_ped_tracked=function() return 0 end
    H.create_result=function() return 3 end
    H.create_release=function() return true end
    held=false press(0) press(0)
    check(donorEntered and not deleted,"donor fallback on failed creation")
    U.clock+=28 press(0)
    check(not deleted,"no early removal")
    U.clock+=2 press(0)
    check(deleted and attempts==1,"empty return removal requested after 30s")
    U.clock+=1 press(0)
    check(attempts==2,"retry when vehicle still exists")
    U.exists=function(c) return c~=cab end
    U.clock+=1 press(0)
    check(attempts==2,"stop when removal verified")
    Peds.passer_by,Peds.ordinary=pass,ordinary
    H.create_ped_tracked,H.create_result,H.create_release=oldCreate,oldResult,oldRelease
    do
        local stats=require("rydeme/storage/stats")
        local current,bank,writes=stats.current,164,0
        stats.current=function() return true end
        vise.native.call=function(k,s,b,d,...)
            if k=="VISE::_ADD_CASH" then
                if d~=0 then bank+=d writes+=1 end
                return bank
            end
            return savedNative(k,s,b,d,...)
        end
        U.exists=function() return true end
        cab="0x9922"
        Peds.scan=function() return {handles={cab},count=1} end
        park=C.taxiHub
        model,kit=fleet[2].model,0x9AC32B0F
        Tiers.requestRental(2,model)
        press(0) press(0) held=true press(0)
        park={x=park.x+55,y=park.y,z=park.z}
        exiting=false
        check(Tiers.requestCollection(false):find("$100",1,true) and writes==1 and bank==99,"price shown after first Granger charge")
        Tiers.requestCollection(true) press(0)
        check(not exiting and writes==1,"insufficient funds")
        bank=500
        Tiers.requestCollection(false) Tiers.requestCollection(true)
        Tiers.hubTick(.1,false,true)
        check(not exiting and writes==1,"no collection on shift")
        local clearScan=Peds.scan
        for _,obstacle in {
            {count=2,size=2,handles={cab,"traffic"}},
            {count=-1,handles={},err="offline"},
            {count=2,handles={cab}},
            {count=1,size=2,handles={cab}},
        } do
            Tiers.requestCollection(false) Tiers.requestCollection(true)
            Peds.scan=function() return obstacle end
            press(0)
            Peds.scan=clearScan
            check(not exiting and writes==1 and bank==500,"traffic or unknown clearance prevents exit and debit")
        end
        Tiers.requestCollection(false) Tiers.requestCollection(true) press(0)
        U.clock+=11 press(0)
        check(writes==1 and Tiers.rentalSummary().vehicle=="Granger","no fee after failed exit")
        Tiers.billingTest(3)
        check(bank==435 and writes==2,"Granger subsequent debit")
        Tiers.requestCollection(false) Tiers.requestCollection(true) press(0)
        check(exiting and writes==2,"wait until empty before charging")
        held=false press(0) press(0)
        Tiers.requestCollection(true) press(0)
        check(Tiers.canReserve() and lock==2 and writes==3 and bank==335,"remote collection paid once")
        stats.current=current
    end
    cab=previousCab
    check(not Tiers.rentalGate(cab,model,60) and not Tiers.returnRental(cab),"return clears registration")
    -- Office collection waits 50 s. Inject failures on the same outstanding
    -- return, then prove the healthy path still deletes exactly the empty cab.
    local function officeReturn(persistent,nearbyCollection,handoff)
        Tiers.clearRental()
        park,model,kit,held=C.taxiHub,sojourn,0x000EFAC4,false
        local empty=string.rep("\0",16)
        local other="externaldriver01"
        local failure,claimed,claims,deletes,wrong="",false,0,0,0
        local atWheel,officeEntry,officeDrive,workerReleased=false,nil,false,0
        local handbacks,exitTasks=0,0
        local function changed(kind) return claimed and failure==kind end
        H.current_vehicle=function() return if held or changed("player") then cab else nil end
        local scanBefore=Peds.scan
        H.create_ped_tracked=function(m,x,y,z)
            if handoff=="far" or handoff=="traffic" then
                check(m==valetModel and math.abs(x-park.x-14)<.01 and math.abs(z-park.z)<.01,"remote pavement")
                return 79
            end
            check(m==valetModel and x==C.officeWorker.x and y==C.officeWorker.y and z==C.officeWorker.z-1,"office worker start")
            return 79
        end
        H.create_result=function(id) assert(id==79) return 2,worker end
        H.create_release=function(id) assert(id==79) return true end
        U.model_of=function(c)
            if c==worker then return valetModel end
            return if changed("model") then stanier else model
        end
        vise.native.call=function(k,s,a,b,...)
            if k=="VEHICLE::GET_PED_IN_VEHICLE_SEAT" then
                if b~=-1 then return if b==0 and failure=="hidden passenger" then other else empty end
                if failure=="unreadable driver" then return nil end
                if failure=="conflict" or changed("new driver") then return other end
                return if held then H.player_ped() elseif atWheel then worker else empty
            elseif k=="VEHICLE::IS_VEHICLE_SEAT_FREE" then
                if failure=="unknown seat" then return nil end
                if b==-1 then return failure=="worker conflict" or (not held and not atWheel) end
                return true
            elseif k=="VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS" then
                return if changed("new passenger") then 1 else 0
            elseif k=="PED::IS_PED_A_PLAYER" and a==worker then return failure=="player worker"
            elseif k=="ENTITY::IS_ENTITY_A_MISSION_ENTITY" then
                if a==worker then return failure~="worker lost" end
                if changed("unknown claim") then return nil end
                return claimed and failure~="no-op"
            elseif k=="ENTITY::SET_ENTITY_AS_MISSION_ENTITY" then
                if a==cab and (handoff or failure~="") then
                    claims+=1
                    if failure=="claim error" then error("office claim failed") end
                    claimed=true
                end
                return
            elseif k=="TASK::TASK_LEAVE_VEHICLE" and a==worker then exitTasks+=1 return
            elseif k=="TASK::TASK_ENTER_VEHICLE" then
                assert(a==worker and b==cab)
                officeEntry=select(1,...)
                atWheel=true
                return
            elseif k=="TASK::TASK_VEHICLE_DRIVE_WANDER" then officeDrive=true return
            elseif k=="VEHICLE::SET_VEHICLE_ENGINE_ON" and atWheel then return
            elseif k=="VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED" and b==worker then return
            elseif k=="ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED" then handbacks+=1 return
            elseif k=="ENTITY::SET_PED_AS_NO_LONGER_NEEDED" then
                if buffer.readstring(a,0,16)==worker then workerReleased+=1 else wrong+=1 end
                return
            elseif k=="ENTITY::DELETE_ENTITY" then
                if buffer.readstring(a,0,#cab)==cab then deletes+=1 else wrong+=1 end
                return
            end
            return savedNative(k,s,a,b,...)
        end
        Tiers.requestRental(1,model)
        press(0) press(0) held=true press(0)
        if nearbyCollection then
            park={x=C.officeBay.x,y=C.officeBay.y-12,z=C.officeBay.z}
            if handoff=="far" or handoff=="traffic" then
                park={x=park.x+160,y=park.y,z=park.z}
                Peds.scan=function() return {count=0,handles={}} end
                local before=vise.native.call
                vise.native.call=function(k,s,...)
                    if k=="PATH::GET_SAFE_COORD_FOR_PED" then
                        local x,y,z,_,out,flags=...
                        assert(flags==13)
                        buffer.writef32(out,0,x) buffer.writef32(out,4,y) buffer.writef32(out,8,z)
                        return true
                    end
                    if k=="PATH::IS_POINT_ON_ROAD" then return false end
                    return before(k,s,...)
                end
            end
            press(0)
            check(Tiers.requestCollection(false):find("$100",1,true),"paid collection outside office bay")
            Tiers.requestCollection(true) press(0)
        else
            park=C.officeBay
            press(0) press(-1) press(1)
        end
        held=false press(0) press(0) press(0)
        check(officeEntry==40000 and officeDrive and Tiers.canReserve(),"office worker collects returned cab")
        if handoff then
            local start=park
            if handoff=="traffic" then U.clock+=51 else park={x=start.x+75,y=start.y,z=start.z} end
            failure="hidden passenger"
            press(0)
            check(workerReleased==0 and handbacks==0 and exitTasks==0,"unverified occupant blocks handoff")
            failure=""
            press(0)
            check(handbacks==1 and workerReleased==1 and deletes==0 and exitTasks==0,"departing collection released to traffic")
            U.clock+=60 press(0)
            Peds.scan=scanBefore
            check(handbacks==1 and workerReleased==1 and deletes==0,"no later delete after release")
            H.create_ped_tracked,H.create_result,H.create_release=oldCreate,oldResult,oldRelease
            return
        end
        U.clock+=30 press(0)
        check(deletes==0 and wrong==0 and workerReleased==0,"office extends deadline")
        U.clock+=21
        for _,case in {"worker conflict","player worker","worker lost"} do
            failure=case
            press(0)
            check(exitTasks==0 and deletes==0 and wrong==0 and workerReleased==0,"unsafe worker task: "..case)
        end
        failure=""
        press(0)
        check(exitTasks==1 and deletes==0 and wrong==0 and workerReleased==0,"only request a seated worker's exit")
        atWheel=false
        H.create_ped_tracked,H.create_result,H.create_release=oldCreate,oldResult,oldRelease
        if persistent then
            failure=persistent
            for _=1,12 do U.clock+=1 press(0) end
            check(claims>0 and claims<=4 and workerReleased==1,"bounded claim and worker release: "..failure)
            check(handbacks==0 and deletes==0 and wrong==0,"unverified vehicle left alone: "..failure)
            return
        end
        for _,case in {"conflict","unreadable driver","unknown seat","hidden passenger","claim error","no-op",
            "unknown claim","player","new passenger","new driver","model"} do
            failure,claimed=case,false
            local before=claims
            U.clock+=1 press(0)
            check(deletes==0 and wrong==0,"unsafe office return: "..case)
            if case=="claim error" or case=="no-op" or case=="unknown claim" then
                check(claims==before+1,"attempted claim: "..case)
            end
        end
        failure,claimed="empty",false
        U.clock+=1 press(0)
        check(claimed and deletes==1 and wrong==0 and workerReleased==1,"verified office cleanup")
        failure="conflict"
        U.clock+=1 press(0)
        check(deletes==1 and wrong==0,"new driver blocks removal retry")
    end
    officeReturn(nil)
    officeReturn(nil,true)
    officeReturn(nil,true,true)
    officeReturn(nil,true,"far")
    officeReturn(nil,true,"traffic")
    for _,case in {"claim error","no-op","unknown claim"} do officeReturn(case) end
    modules.game_ui=priorUI
    Stats.generation,Stats.current=generation,currentSave
    vise.native.call,U.position,U.speed,U.exists,U.model_of=oldNative,oldPos,oldSpeed,oldExists,oldModel
    H.current_vehicle,vise.input.just_pressed,vise.input.pad_just_pressed,Peds.scan,Marks.second=oldCab,oldKey,oldPad,oldScan,oldMark
    U.clock,bodyHealth,kit,model,kitReads=now,oldBody,oldKit,oldModelId,reads
    Tiers.clearRental()
end
local function profile() return Tiers.check(cab,true) end
check(not profile().taxi and kitReads==0,"ordinary vehicle skips kit native")
local fleet={{"0xBCAF15C845737BDD",0xD147010D},{"0xF6A2671DB763F034",0x44D11AD0},{"0x1226EFAFEE3CCE80",0x9AC32B0F}}
for _,pair in fleet do
    for _,other in fleet do
        kit=other[2]
        check(Cabs.taxiFit(cab,pair[1])==(pair==other),"airport kit pairing")
    end
end
for _,pair in {fleet[1],fleet[2],fleet[3],{stanier,0xC9034744},{sojourn,0x000EFAC4}} do
    model,kit=pair[1],pair[2]
    local p=profile()
    check(p.rows[9].name=="RydeTaxi" and not p.rows[9].on and not p.taxi,"default off")
    check(Tiers.toggle(p.rows[9]) and kv.pro_disabled.RydeTaxi==false,"explicit opt in")
    p=profile()
    local quote=Tiers.choose(p)
    check(#p.enabled==1 and p.taxi and quote.name=="RydeTaxi" and quote.rate==1,"dedicated standard")
    check(kv.pro_disabled.Saver and not kv.pro_disabled.Economy,"preserve standard choices")
    check(loaders["rydeme/dispatch/tiers"]().check(cab,true).taxi,"retained after reload")
    Profiles.id=2
    check(not profile().taxi and kv.rdyeme_second_services.RydeTaxi==nil,"profile isolation")
    Profiles.id=1
    model=string.lower(model)
    check(profile().taxi,"lowercase model hash")
    model=pair[1]
    if model==sojourn then
        local task={entity=cab,done=true,status="ready"}
        bodyHealth=0.84
        check(Tiers.valid(cab,quote,nil,true),"personal cab exempt")
        check(not Tiers.registerHubRental(task),"damaged cab cannot be issued")
        bodyHealth=0.85
        check(Tiers.registerHubRental(task),"hub checkout at threshold")
        local observed=kitReads
        check(Tiers.check(cab,true,true).taxi and kitReads==observed,"same cab preview reuses last inspection")
        Cabs.forget_world()
        check(Tiers.check(cab,true,true).taxi and kitReads==observed+1,"world reset expires inspection")
        model=stanier
        check(not Tiers.check(cab,true,true).taxi and kitReads==observed+2,"reused handle with new model inspected")
        model=sojourn
        check(not Tiers.registerHubRental(task),"no duplicate checkout")
        -- No live bank calls. Fail closed on an insufficient or ambiguous debit.
        do
            local original,bank,writes=vise.native.call,49,0
            local stats=require("rydeme/storage/stats")
            local current=stats.current
            stats.current=function() return true end
            vise.native.call=function(name,sig,...)
                if name=="VISE::_ADD_CASH" then
                    local path,delta=...
                    assert(path==0x545AA73A)
                    if delta~=0 then writes+=1 bank+=delta end
                    return bank
                end
                return original(name,sig,...)
            end
            for _=1,1799 do assert(not Tiers.rentalTime(1,true)) end
            check(not Tiers.rentalTime(1,false) and not Tiers.rentalTime(5,true),"out of car and pause excluded")
            check(Tiers.rentalTime(1,true) and not Tiers.rentalTime(1,true),"bill once at 30 minutes")
            check(not Tiers.returnRental(cab) and not Tiers.valid(cab,quote,nil,true),"bill blocks return and new fares")
            check(not Tiers.payRental() and writes==0,"insufficient balance")
            bank=500
            Profiles.id=2
            check(not Tiers.payRental() and writes==0,"cannot charge another driver")
            Profiles.id=1
            kit="error"
            check(not Tiers.payRental() and writes==0,"unreadable kit blocks rental debit")
            kit=pair[2]
            check(Tiers.payRental() and not Tiers.payRental() and bank==450 and writes==1,"one confirmed debit")
            check(Tiers.valid(cab,quote,nil,true),"settled bill unlocks new jobs")
            for _=1,1799 do assert(not Tiers.rentalTime(1,true)) end
            check(Tiers.rentalTime(1,true) and not Tiers.payRental() and bank==400 and writes==2,"second interval")
            Tiers.billingTest(2)
            for _=1,59 do assert(not Tiers.rentalTime(1,true)) end
            check(not Tiers.rentalTime(1,false) and Tiers.rentalTime(1,true) and writes==3,"60 second test auto debit")
            check(not Tiers.payRental() and bank==350 and writes==3,"test bill paid once")
            Tiers.billingTest(3)
            check(bank==300 and writes==4,"instant auto debit")
            local msg=require("rydeme/notifications/journal").messages[1]
            check(msg.title=="RydeTaxi rental" and msg.body:find("$50 deducted",1,true),"driver receipt for verified charge")
            check(not Tiers.payRental() and bank==300 and writes==4,"instant confirmation")
            Tiers.billingTest(2) Tiers.billingTest(1)
            for _=1,60 do assert(not Tiers.rentalTime(1,true)) end
            vise.native.call,stats.current=original,current
        end

        check(Tiers.valid(cab,quote,nil,true),"85 percent valid")
        bodyHealth,engineHealth=1,.849
        check(Tiers.rentalRefusal() and not Tiers.valid(cab,quote,nil,true),"engine alone blocks service below 85")
        check(Tiers.repairDue(cab)==250 and not Tiers.returnRental(cab),"engine damage requires repair")
        engineHealth=.85
        check(Tiers.valid(cab,quote,nil,true),"engine at threshold is eligible")
        engineHealth=nil
        check(not Tiers.valid(cab,quote,nil,true) and Tiers.rentalRefusal(),"unknown engine cannot qualify")
        engineHealth=1
        bodyHealth=0.849
        check(Tiers.rentalRefusal() and Tiers.rentalRefusal():find("85%% required"),"damaged rental blocks sign-in")
        check(not Tiers.valid(cab,quote,nil,true) and not Tiers.choose(profile()),"withdraw damaged rental")
        check(not Tiers.rentalGate("different",model,70),"same model different cab exempt")
        Profiles.id=2
        check(not Tiers.returnRental(cab) and Tiers.rentalGate(cab,model,100),"other driver")
        Profiles.id=1
        bodyHealth=nil
        check(not Tiers.valid(cab,quote,nil,true),"missing rental body reading")
        check(Tiers.repairDue(cab)==250 and not Tiers.returnRental(cab),"unpaid repair cannot be bypassed")
        bodyHealth=1
        check(Tiers.repairDue(cab)==0 and not Tiers.settleRepair(cab,function() error("external repair") end),"no double invoice after outside repair")
        check(Tiers.valid(cab,quote,nil,true) and Tiers.returnRental(cab),"repair and return")
        check(Tiers.registerHubRental(task),"second lease")
        Tiers.clearRental()
        check(not Tiers.rentalGate(cab,model,70),"world reset")
    end
    for _,bad in {0,0xFA671EFE,0x15F4283D,0x1456E9C9,0xEFA1BC7E,0x4F76927A,0xE94C8542,0xAF55A8FB,"error","0xC9034744",
        if model==stanier then 0x000EFAC4 else 0xC9034744} do
        kit=bad
        check(not Tiers.valid(cab,quote,nil,true),"changed or unreadable kit")
    end
    kit=pair[2]
    Stats.now.rides,Stats.now.reviews,Stats.now.stars=12,12,12
    check(not Tiers.valid(cab,quote,nil,true),"standard rating floor")
    Stats.now.rides,Stats.now.reviews,Stats.now.stars=0,0,0
    warp=true
    check(not Tiers.valid(cab,quote,nil,true),"warp-only seats rejected")
    warp=false
    for i=0,3 do
        free=i
        check(Tiers.valid(cab,quote,nil,true)==(i>0),"seat gate")
        check(Group.capacity(cab)==(if i<2 then 0 else i),"capacity")
    end
    blocked=true
    check(not Tiers.valid(cab,quote,nil,true),"law enforcement")
    blocked=false
    class=18
    check(not Tiers.valid(cab,quote,nil,true),"emergency class")
    class=1
    check(Tiers.toggle(profile().rows[9]) and not profile().taxi,"opt out")
    check(not Tiers.valid(cab,quote,nil,true),"withdraw after opt out")
end
Profiles.id=3
local saved=kv.pro_disabled
check(not profile().taxi and Tiers.toggle(profile().rows[9]) and profile().taxi,"Developer opt in")
check(kv.pro_disabled==saved and not loaders["rydeme/dispatch/tiers"]().check(cab,true).taxi,"Developer selection is session only")
Profiles.id=1
check(Tiers.toggle(profile().rows[9]),"select before reset")
check(Tiers.switch(1,true) and kv.pro_disabled.RydeTaxi==nil and not profile().taxi,"reset clears opt in")
Pref.values.group=true
for purpose=1,9 do
    check(Group.draw("RydeTaxi",Stats.now,0,purpose)=="Solo","Solo draw")
    check(Group.draw("RydeTaxi",Stats.now,0.99,purpose)=="Group","Group draw")
end
check(Group.taxiSize("Solo",1,0)==1 and not Group.taxiSize("Shared",3,0),"no pool")
check(Group.taxiSize("Group",2,0.99)==2 and not Group.taxiSize("Group",1,0),"seat count")
check(Group.taxiSize("Group",3,0.1)==2 and Group.taxiSize("Group",3,0.9)==3,"independent party size")
Pref.values.group=false
check(not Group.taxiSize("Group",3,0.5),"Group opt out")
Pref.values.group=true
local quote={name="RydeTaxi",model=stanier,rate=1}
local app=C.new(dense,12,true,"Group",500,3500,1800)
app.quote,app.stopSeats,app.maxRide=quote,3,7000
app.dropRange={1,3}
app.sample,app.history=require("rydeme/dispatch/demand").current(),{}
local planned=run(app)
check(not planned.reason and planned.pick.length>=200 and not planned.chain,"ordinary app pickup and one destination")
check(planned.dest.result and planned.dest.length>=500 and planned.dest.length<=7000,"checked app destination")
local index=require("rydeme/locations/index")
local previous=-math.huge
for i=1,#index.data,8 do
    assert(index.data[i+1]>=previous,"curb cell order")
    previous=index.data[i+1]
end
local at=C.taxiStand(5585)
check(not C.curb(at,nil,0) and not C.curb(at,nil,5586),"invalid stand slots")
check(not C.curb({x=at.x,y=at.y,z=at.z+4},nil,5585),"wrong level")
roadState=true
check(not C.curb(at,nil,5585),"crossing")
roadState=nil
check(not C.curb(at,nil,5585),"road check unavailable")
roadState=false
far=true
check(C.curb(at,nil,5585)~=nil,"surveyed stand fallback")
loaded=false
check(not C.curb(at,nil,5585),"streaming required")
loaded,height=true,2
check(not C.curb(at,nil,5585),"wrong floor")
height,slope=0,0.3
check(not C.curb(at,nil,5585),"steep surface")
slope,roadState=1,true
check(not C.curb(at,nil,5585),"unsafe road")
far,roadState=false,false
local approach={x=-550,y=0,z=2}
local heading={x=0,y=1}
far=true
local city=C.curb(approach,heading)
check(city and city.slot==8009,"downtown recorded sidewalk")
loaded=false
check(not C.curb(approach,heading),"unloaded street")
loaded,roadState=true,true
check(not C.curb(approach,heading),"street roadway")
roadState=false
check(not C.curb({x=-543,y=0,z=2},heading),"street opposite side")
far=false
height=-0.97
local snapped=C.curb(approach,heading)
check(snapped and math.abs(snapped.wait.z-snapped.z+0.97)<0.4,"street lead snapped to collision floor")
height=-3
check(not C.curb(approach,heading),"no cross-level street snap")
height,slope=0,0.1
check(not C.curb(approach,heading),"no steep street snap")
slope=1
local place=C.curb(at,nil,5585)
check(place and place.slot==5585 and place.tag==1,"fixed stand")
check(not place.home,"central stand allows spawner fallback")
local home=table.clone(place)
home.home=true
check(not C.taxi(at,quote,home,"Solo",1),"home needs donor")
Donor.get=function() return "actor" end
check(not C.taxi(at,quote,place,"Group",4) and not C.taxi(at,quote,place,"Shared",2),"reject unsupported loads")
math.randomseed(918)
for n=1,3 do
    local p=C.taxi(at,quote,place,if n==1 then "Solo" else "Group",n)
    check(p and p.partySize==n and p.sample and p.bookingRevision==Pref.bookingRevision,"ready for planner")
    check(p.pick.length==0 and p.curbDistance==0,"zero local pickup supplement")
    p.stopSeats=3
    p.dropRange={1,3}
    local ready=run(p)
    check(ready.pick.result==place and ready.dest and ready.dest.length and not ready.reason and not ready.chain,"pinned destination")
    check(ready.dest.length>=500 and ready.dest.length<=ready.maxRide,"checked length")
    check(C.donorOK(ready,false),"stand without donor")
    ready.pick.result=home
    check(not C.donorOK(ready,false) and C.donorOK(ready,true),"donor loss")
    ready.pick.result=place
end
local street
for slot=1,#index.data,8 do
    local r=C.resolve(slot)
    local here={x=r[2]/10-3,y=r[3]/10-65,z=r[4]/10}
    street=C.curb(here,{x=0,y=1})
    if street then
        check(street.wait.x>here.x and street.y-here.y>=25 and street.y-here.y<=100,"street direction")
        break
    end
end
check(street~=nil,"catalogue street candidate")
do
    local nativeBefore=vise.native.call
    local north=C.taxiStand(5609)
    local attempts={}
    local trip
    vise.native.call=function(name,sig,x,y,z,out,...)
        if name=="PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING" then
            local upper=math.abs(x-north.x)<1 and math.abs(y-north.y)<1
            buffer.writef32(out,0,if upper then -2157.4 else -2152.9)
            buffer.writef32(out,4,if upper then -622.8 else -645.7)
            buffer.writef32(out,8,if upper then 9 else 2)
            return true
        elseif name=="PATH::_SIMULATED_ROUTE_CREATE" then
            table.insert(attempts,{trip.seconds,z})
            if #attempts<=2 then return -1 end
        end
        return nativeBefore(name,sig,x,y,z,out,...)
    end
    trip=C.taxi(north,quote,C.curb(north,nil,5609),"Solo",1)
    run(trip)
    vise.native.call=nativeBefore
    check(attempts[1][2]==2 and trip.pick.result.slot==5609,"lower road, original curb")
    check(not trip.gpsFailures,"successful allocation resets GPS refusals")
    check(attempts[3][1]-attempts[1][1]>=0.74 and trip.dest.length and not trip.reason,"paced allocation recovery")
end
do
    local restore=Pick.isolate()
    local saved=vise.time
    local clock=100
    vise.time={clock=function() return clock end}
    fault="missing"
    for i=1,3 do
        local failed=run(C.taxi(at,quote,place,"Solo",1))
        check(failed.reason,"no unchecked fare")
        if i==1 then
            check(not Pick.routingAdvice({done=true,reason="pick: no candidate"}),"quiet without demand")
            check(not Pick.routingAdvice({done=true,reason=failed.reason,gpsFailures={count=2,since=clock}}),"below threshold")
            check(Pick.routingAdvice(failed),"distinct native refusals "..failed.reason.." "..tostring(failed.probes))
            local repeatFailure={done=true,reason=failed.reason,gpsFailures={count=3,since=clock}}
            check(not Pick.routingAdvice(repeatFailure),"advice cooldown")
            clock+=181
            check(not Pick.routingAdvice(repeatFailure),"stale refusals")
            repeatFailure.gpsFailures.since=clock
            check(Pick.routingAdvice(repeatFailure),"fresh outage after cooldown")
        end
    end
    fault=nil
    local before=issued
    check(run(C.taxi(at,quote,place,"Solo",1)).reason and issued==before,"planner backs off")
    clock+=12
    local points=require("rydeme/dispatch/curb").standPoints()
    check(#points==14,"all stands")
    for _,site in points do
        local origin=C.curb(site,nil,site.slot)
        local trip=run(C.taxi(site,quote,origin,"Solo",1))
        check(trip.probes>0 and trip.dest and trip.dest.length and not trip.reason,"route after outage "..site.slot)
    end
    vise.time=saved
    restore()
end
fault="missing"
local bad=run(C.taxi(at,quote,place,"Solo",1))
check(bad.reason and bad.pick.result==place and bad.attempt==1,"failure never changes origin")
do
    local restore=Pick.isolate()
    local saved=vise.time
    vise.time={clock=function() return 100 end}
    local north=C.taxiStand(5609)
    local function stand(site,source)
        local t=C.taxi(site,quote,C.curb(site,nil,site.slot or 5609),"Solo",1)
        t.taxiSource=source
        return run(t)
    end
    fault="missing"
    local first=stand(north,"Stand")
    check(first.dest.length==2300 and first.dest.result.slot==5969 and first.probes==2,"North recorded road")
    local second=stand(north,"Stand")
    check(second.dest.length==2000 and second.dest.result.slot==7937,"rotate backup")
    check(stand(north,"Street").reason,"street cannot borrow stand roads")
    check(stand(north,"Stand").dest.length==2300,"North during planner cooldown")
    check(stand({x=at.x,y=at.y,z=at.z,slot=5585},"Stand").reason,"no borrowing another stand")
    local api=vise.native.call
    vise.native.call=function(k,s,x,y,z,out,...)
        if k=="PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING" then
            buffer.writef32(out,0,x)
            buffer.writef32(out,4,y)
            buffer.writef32(out,8,z)
            return true
        end
        return api(k,s,x,y,z,out,...)
    end
    local hail=stand(north,"Street")
    check(hail.distanceEstimated and hail.dest.length and not hail.dest.result.home,"hail survives allocation outage")
    -- A catalogue coordinate alone isn't a road node. Let only destination
    -- queries succeed, keeping the origin and its search ring unavailable.
    local nodes=vise.native.call
    vise.native.call=function(k,s,x,y,z,...)
        if k=="PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING"
            and math.abs(x-north.x)<60 and math.abs(y-north.y)<60 then return false end
        return nodes(k,s,x,y,z,...)
    end
    local noOrigin=stand(north,"Street")
    check(noOrigin.reason and not noOrigin.distanceEstimated,"no street estimate without an origin road")
    vise.native.call=api
    restore()
    local reset=Pick.isolate()
    fault="timeout"
    local delayed=stand(north,"Stand")
    check(delayed.reason and not delayed.distanceEstimated,"granted handles timed out")
    local paused=stand(north,"Stand")
    check(paused.reason and not paused.distanceEstimated,"timeout cooldown is not allocation refusal")
    reset()
    vise.time=saved
end
print("taxi vehicle and routing",checks,"checks")
