--!nonstrict
-- One group at one stop. Only the parent job owns a ticket, quote and receipt.
local U=require("rydeme/core/util")
local C=require("rydeme/core/config").groups
local Group=require("rydeme/dispatch/group")
local Cabs=require("rydeme/vehicles/cabs")
local H=require("vise_helpers")
local Cleanup=require("rydeme/passengers/cleanup")
local Board=require("rydeme/passengers/boarding")
local Fare=require("rydeme/passengers/fare")
local Walk=require("rydeme/passengers/walk")
local Journal=require("rydeme/notifications/journal")
local Spawn=require("rydeme/passengers/spawn")
local Pilot=require("rydeme/passengers/pilot")
local NO_ROUTE_WAIT=12
local Profiles=require("rydeme/career/profiles")
local Party={}

function Party.release(ped,cab)
    if not ped or Pilot.dismiss(ped) then return end
    Board.forget(ped)
    Walk.forget(ped)
    if U.exists(ped) then
        local guard=Cleanup.guard(ped)
        if not guard or not guard.street or Cleanup.location(ped,cab)=="outside" then
            U.call("TASK::CLEAR_PED_TASKS","h,b->",ped,false)
        end
        Fare.release(ped,if U.exists(cab) then cab else nil,nil,nil,nil,nil,true)
    else Fare.lost(ped) end
end

local function discardPreview(p)
    if p.previewThird then
        Spawn.close(p.previewThird)
        p.previewThird=nil
    end
end

function Party.close(j)
    if j.party then
        discardPreview(j.party)
        if j.party.lead then Spawn.close(j.party.lead) j.checkPlacement=nil end
        for i=2,#j.party.members do
            local r=j.party.members[i]
            Spawn.close(r)
            if r.fare and r.fare~=j.fare and r.fare~=j.first and r.fare~=j.third then
                Party.release(r.fare,j.cab)
            end
        end
        j.party=nil
    end
end

local function endWalk(r)
    if r.walkAt then
        U.log(string.format("group #%d rider %d approach walk=%.2fs",r.ticket.id,r.ordinal or 1,U.clock-r.walkAt))
        r.walkAt=nil
    end
end

local function stopWalk(r)
    if r.walking then
        endWalk(r)
        Walk.forget(r.fare)
        U.call("TASK::CLEAR_PED_TASKS","h,b->",r.fare,false)
        r.walking=false
    end
    return Fare.unwait(r.fare)
end

local function walking(r,dt)
    if r.walking and Walk.tick(r.fare,dt)~="walking" then
        endWalk(r)
        r.walking=false
        Walk.forget(r.fare)
        if r.meetGoal then
            -- Do not restart a phone scenario just as the driver parks.
            U.call("TASK::CLEAR_PED_TASKS","h,b->",r.fare,false)
        else Fare.wait(r.fare,true) end
    end
end

local function delayed(r,reason)
    r.path=nil
    r.delayed=true
    Walk.forget(r.fare)
    U.log(string.format("group #%d rider %d delayed: %s",r.ticket.id,r.ordinal or 1,reason))
end

local function leg(r)
    r.walkBest,r.noGain=nil,0
    if not Walk.start(r.fare,r.path[r.legIndex],0.15,false,nil,1.75) then
        delayed(r,"walk unavailable")
    end
end

-- armaku-mods/OberDriver scripts/lib/ober_ride.luau (0.5.0):
-- meet the slowing cab, but never send enter while it is moving.
local function meet(r,at,speed,clearSpot)
    if r.meetGoal then
        if not r.meetEnded and (speed>=10 or U.distance(at,r.meetGoal)>5 or U.clock-r.meetAt>14) then
            r.meetEnded=true
            if r.walking then stopWalk(r) end
            Fare.wait(r.fare,true)
        end
        return
    end
    if r.walking or (speed<1 and not clearSpot) or speed>=10 then return end
    local pos=U.position(r.fare)
    if not pos or math.abs(pos.z-at.z)>3 then return end
    local d=U.distance(pos,at)
    if d>=25 or d<=4 or not Fare.unwait(r.fare) then return end
    r.meetGoal,r.meetAt=at,U.clock
    if Walk.start(r.fare,at,3,false,nil,1.5) then
        r.walking=true
        if r.readyAt then r.walkAt=U.clock end
        U.log(string.format("group #%d rider %d early approach %.1fm",r.ticket.id,r.ordinal or 1,d))
    else r.meetEnded=true Fare.wait(r.fare,true) end
end

-- Only sample while a Developer entry is pending, at the existing Group
-- polling cadence. An already open or unreadable door has no measured onset.
local function doorState(cab,door)
    local ok,angle=U.call("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO","h,i32->f32",cab,door)
    if not ok or type(angle)~="number" or not (angle>=0) then return nil end
    return angle>0.05
end

local function entryTrace(r)
    if not Profiles.dev() or Profiles.value(11)=="Off" then return nil end
    local door=if r.seat==0 then 1 elseif Cabs.side_of_seat(r.cab,r.seat)=="left" then 2 else 3
    local open=doorState(r.cab,door)
    return {at=U.clock,door=door,status=if open==nil then "unavailable" elseif open then "already_open" else nil}
end

local function sampleEntry(r,seated)
    local e=r.entryTrace
    if not e then return end
    local elapsed=U.clock-e.at
    if not e.status then
        local opened=doorState(r.cab,e.door)
        if opened then
            e.status=string.format("%.2f",elapsed)
            U.log(string.format("group #%d rider %d door %d opened %.2fs after entry command",
                r.ticket.id,r.ordinal or 1,e.door,elapsed))
        elseif opened==nil then e.status="unavailable" end
    end
    if seated then
        U.log(string.format("group #%d rider %d seat=%d door=%d command_s=%.2f open_after_s=%s seated_after_s=%.2f",
            r.ticket.id,r.ordinal or 1,r.seat,e.door,e.at,e.status or "unobserved",elapsed))
        r.entryTrace=nil
    end
end

local function enter(r,walkingNow)
    -- A walk to the door can span several polls. Recheck the original
    -- reservation before issuing the one permitted re-entry command.
    if r.reentryTried then
        if r.reentryIssued or not Cleanup.matches(r.fare,r.cab,r.ticket)
            or Cleanup.location(r.fare,r.cab,r.seat)~="outside"
            or not require("rydeme/passengers/peds").streetSafe(r.fare) then return end
        r.reentryIssued=true
    end
    if not Group.available(r.cab,r.seat,nil) or not Pilot.reserve(r.fare,r.cab,r.seat) then
        delayed(r,"reserved seat unavailable") return
    end
    r.path=nil
    Walk.forget(r.fare)
    if walkingNow then U.call("TASK::CLEAR_PED_TASKS","h,b->",r.fare,false) end
    local trace=entryTrace(r)
    local ok=U.call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",r.fare,r.cab,30000,r.seat,C.enterSpeed,0)
    if not ok then delayed(r,"entry failed") return end
    r.entryTrace=trace
    if r.assignedAt then
        U.log(string.format("group #%d rider %d door approach=%.2fs",r.ticket.id,r.ordinal or 1,U.clock-r.assignedAt))
        r.assignedAt=nil
    end
    U.log(string.format("group #%d rider %d at door, entering seat %d",r.ticket.id,r.ordinal or 1,r.seat))
end

local function assign(r,index)
    if r.readyAt then r.assignedAt=U.clock end
    r.routeBlocked=nil
    if not Pilot.reserve(r.fare,r.cab,index) then delayed(r,"seat lost") return end
    r.delayed=nil
    r.seat=index
    if Board.atDoor(r.cab,r.fare,index) then
        enter(r,false)
        return
    end
    r.path=Board.groupRoute(r.cab,r.fare,index,r.walkRecovery)
    if not r.path then delayed(r,"no door route") return end
    r.legIndex=1
    U.log(string.format("group #%d rider %d reserved seat %d via %s",r.ticket.id,r.ordinal or 1,index,
        if #r.path<=1 then "same side" elseif r.walkRecovery then "front corners" else "rear corners"))
    leg(r)
end

local function recoverWalk(r,why)
    if not r.progressive or r.walkRecovery or not r.path or r.confirmed~=nil or r.entryTrace then return false end
    if Board.on_seat(r.fare,r.cab) or not Group.available(r.cab,r.seat,nil)
        or not Cleanup.matches(r.fare,r.cab,r.ticket) or Cleanup.location(r.fare,r.cab,r.seat)~="outside" then return false end
    r.walkRecovery=true
    r.routeRetried=true
    U.log(string.format("group #%d rider %d walking recovery seat=%d reason=%s stopped=%.2fs",
        r.ticket.id,r.ordinal or 1,r.seat,why,r.boardWait or 0))
    Walk.forget(r.fare)
    assign(r,r.seat)
    return true
end

local function approach(r,dt)
    if not r.path then return end
    -- Hand over as soon as the rider reaches the correct door zone;
    -- do not wait for the nav task to stop at its exact waypoint.
    if r.legIndex==#r.path and Board.atDoor(r.cab,r.fare,r.seat) then
        enter(r,true)
        return
    end
    -- The ordinary 0.95 m walk radius can leave a rider beside the
    -- pillar. Use a 0.50 m radius on the last leg for every door.
    local final=r.legIndex==#r.path
    -- One reroute within the original stopped budget. Repeated vehicle
    -- movement cannot reset the budget or grant another recovery.
    if r.progressive and not r.walkRecovery then
        local pos=U.position(r.fare)
        local gap=pos and U.distance(pos,r.path[r.legIndex])
        if gap and (not r.walkBest or gap<r.walkBest-0.5) then
            r.walkBest,r.noGain=gap,0
        elseif gap then
            r.noGain+=dt
            if r.noGain>=4 and recoverWalk(r,"stalled") then return end
        end
    end
    local state,_,noRoute=Walk.tick(r.fare,dt,if final then 0.35 else nil)
    if state=="stuck" and recoverWalk(r,"no progress") then return end
    if state=="stuck" and noRoute then
        -- A real route failure is distinct from a slow walk or an entry
        -- in progress. Replan once, from live geometry, to the same seat.
        if Board.on_seat(r.fare,r.cab) then r.path=nil return end
        if not Group.available(r.cab,r.seat,nil) then delayed(r,"reserved seat unavailable") return end
        if r.routeRetried then
            r.routeBlocked=true
            delayed(r,"no route after retry")
        else
            r.routeRetried=true
            U.log(string.format("group #%d rider %d no route / retry seat=%d",r.ticket.id,r.ordinal or 1,r.seat))
            assign(r,r.seat)
        end
        return
    end
    if state=="walking" then return end
    if state~="there" then delayed(r,"walk "..tostring(state)) return end
    if r.legIndex<#r.path then
        r.legIndex+=1
        leg(r)
        return
    end
    if not Board.atDoor(r.cab,r.fare,r.seat) then
        -- Walk completion is not proof of door alignment. Rebuild once
        -- from the live position, including rear corners if sides changed.
        -- The normal parked timer, reservation and entry checks still apply.
        if r.doorRetry then delayed(r,"wrong door after retry") return end
        if Board.on_seat(r.fare,r.cab) then r.path=nil return end
        if not Group.available(r.cab,r.seat,nil) then delayed(r,"reserved seat unavailable") return end
        r.doorRetry=true
        U.log(string.format("group #%d rider %d door retry seat=%d",r.ticket.id,r.ordinal or 1,r.seat))
        assign(r,r.seat)
        return
    end
    enter(r,true)
end

local function order(j)
    if j.info and (j.info.pax or 0)>3 then
        return Cabs.free_seats(j.cab,Cabs.vanOrder(j.info.pax),true)
    end
    local side=Board.side_of(j.cab,j.fare)
    return Cabs.free_seats(j.cab,if side=="left" then {1,2,0} else {2,1,0},true)
end

-- At most 120 permutations for a five-rider booking. Read geometry once per seat, never per permutation.
local function seatsFor(j,p)
    local seats=p.seats or p.holds or order(j)
    local n=if p.holds then #p.holds else #p.members
    if n==2 and #seats==3 then table.remove(seats,table.find(seats,0)) end
    if (not p.fare and not p.holds) or #seats<n then return seats end
    local positions,doors={},{}
    for i=1,n do
        local r=p.members[i]
        local at=if r and r.fare then U.position(r.fare) else (r and r.spot) or j.spot
        positions[i]=at and Board.seen_from(j.cab,at)
        if not positions[i] then return seats end
    end
    for _,s in seats do
        doors[s]=Board.groupDoor(j.cab,s)
    end
    local costs={}
    for i,at in positions do
        local row={}
        for _,s in seats do
            local cost=Board.groupDistance(at,doors[s])
            if p.holds then
                -- Prefer the rider's own side. The cost already includes
                -- the corner walk. Avoid ties that strand a front rider
                -- across the bus, especially for a late arrival.
                if at.r*doors[s].goal.r<0 then cost+=if s==0 then 3 else 1 end
                local r=p.members[i]
                -- A predicted wait point should only break close decisions.
                if not r or not r.fare then cost*=0.35 end
                if r and r.seat~=nil then cost=0 end
            end
            row[s]=cost
        end
        costs[i]=row
    end
    -- Minimize the longest walk first. Break ties by total distance.
    local longest,best,result=math.huge,math.huge,seats
    local assigned,used={},{}
    local function visit(i,total,peak)
        if peak>longest or (peak==longest and total>=best) then return end
        if i>n then longest,best,result=peak,total,table.clone(assigned) return end
        for _,s in seats do
            local r=p.members[i]
            if used[s] or (p.holds and r and r.seat~=nil and r.seat~=s) then continue end
            assigned[i],used[s]=s,true
            local length=costs[i][s]
            visit(i+1,total+length,math.max(peak,length))
            used[s]=nil
        end
    end
    visit(1,0,0)
    return result
end

-- Usually both walks start together. If the only remaining spot belongs
-- to the first rider, let them board while the second seat stays reserved.
local function waiting(p)
    return string.format("Waiting for rider 2, %ds left",math.ceil(Spawn.limit(p)-p.waited))
end

local function lateBoard(j,p,a)
    if not stopWalk(p) then return end
    local index=p.lateSeat
    p.lateSeat=nil
    if index==j.seat or not Group.available(j.cab,index,a) then
        index=nil
        for _,n in order(j) do
            if n~=j.seat and n~=a then index=n break end
        end
    end
    if not index then delayed(p,"reserved seat unavailable") return end
    U.log(string.format("group #%d recovered rider 2, boarding seat %d",j.ticket.id,index))
    assign(p,index)
end

local function companion(j,ordinal)
    return {pickup=j.pickup,cab=j.cab,ticket=j.ticket,info=j.info,ordinal=ordinal,
        placementV2=j.info.rideId=="RydeVans" or j.info.taxiSource=="Stand" or j.info.taxiSource=="Street",
        phase="pickup",timer=0,tries=0,waited=0,requests=0,
        spawn_decided=true,nextAt=U.clock+0.05,stage=1}
end

-- Start the creation gap from the previous request, never from the preview.
local function activate(j,r,previous)
    r.first,r.excludeModel=j.fare,j.model
    r.createAt=(previous.groupQueuedAt or U.clock)+C.spawnGap
end

local function beginParty(j)
    local p=companion(j,2)
    p.members=if j.info.survey and j.info.pax==1 then {j} else {j,p}
    j.party=p
    return p
end

-- Street arrives with all actors accounted for. Reuse the boarding and
-- seat assignment logic without requesting a single pavement placement.
function Party.street(j,seats)
    local p=beginParty(j)
    if j.info.pax==3 then table.insert(p.members,companion(j,3)) end
    while #seats>j.info.pax do table.remove(seats) end
    p.holds=seats
    return p.members
end

-- Reserve the full manifest before any actor is requested. As each
-- handle arrives Pilot.reserve binds it to its share of this seat list.
function Party.plan(j,at)
    -- A curb rider is already waiting nearby. Use the same checked lead
    -- position without creating a group or taking over solo seat selection.
    if j.info.pax==1 and (j.info.taxiSource=="Street" or j.info.taxiSource=="Stand") then
        if j.localLead then return if j.placementFailure then "blocked" else "done" end
        j.curbLead=j.curbLead or companion(j,1)
        return Spawn.lead(j,j.curbLead,at)
    end
    local p=j.party or beginParty(j)
    if not p.placementV2 then return "done" end
    if not p.holds then
        if (j.info.survey or j.info.taxiSource) and j.info.pax<=3 then
            p.holds=Cabs.free_seats(j.cab,{2,1,0},true)
            while #p.holds>j.info.pax do table.remove(p.holds) end
        else
            p.holds=order(j)
        end
        if #p.holds~=j.info.pax then return "blocked" end
        U.log(string.format("group #%d seats held %s",j.ticket.id,table.concat(p.holds,",")))
        p.lead=companion(j,1)
    end
    if j.localLead then return if j.placementFailure then "blocked" else "done" end
    local state=Spawn.lead(j,p.lead,at)
    if state=="done" then p.origin=j.spot end
    return state
end

-- Keep searching during recovery. While rider 2 has no new destination,
-- protect the lead's waiting point as its possible final fallback.
local function previewThird(j,p,at,ready)
    local recovering=p.stage>2
    local anchor=p.spot or (if recovering then j.spot else p.aim or p.seed)
    local third=p.previewThird
    -- Only horizontal separation affects the sibling reservation. A ground
    -- height correction on the same XY must not discard a completed walk.
    if third and (not anchor or U.distance(third.siblingSpot,anchor)>0.05) then
        discardPreview(p)
        third=nil
    end
    if not anchor or (p.placementV2 and not p.spot) then return end
    if not third then
        third=companion(j,3)
        third.recovery=recovering
        p.previewThird=third
    end
    third.siblingSpot=anchor
    -- Only use spare navigation slots. Active rider 2 has first refusal.
    local available=p.spot or (p.plan and p.plan.spot_ask~=nil)
        or (recovering and (not p.aim or p.query~=nil))
    Spawn.preview(j,third,at,ready and available)
end

-- The lead's candidate can move when its walk resolves. Until then, only
-- probe the two sides. All walking requests share Nav.ask's native rate limit.
function Party.prepare(j,at)
    if j.info.taxiSource=="Street" then return end
    local anchor=j.spot or j.spot_cand
    if not anchor or (j.info.pax or 0)<3 or U.distance(at,j.pickup)>C.approach then return end
    local p=j.party or beginParty(j)
    if p.origin and p.origin~=anchor and (U.distance(p.origin,anchor)>0.05 or math.abs(p.origin.z-anchor.z)>0.05) then
        Party.close(j)
        p=beginParty(j)
    end
    p.origin=anchor
    if p.placementV2 and not j.localLead then return end
    local ready=j.spot~=nil and j.door_done
    Spawn.preview(j,p,at,ready)
    previewThird(j,p,at,ready)
end

-- Only the current member can create a ped. Search the next pavement while
-- verifying the current rider without charging its stopped deadline.
local function acquire(j,p,at,parked,dt,make,find)
    local r=p.members[#p.members]
    if r.fare or r.failed then return end
    if parked and j.record and j.record.arrived then
        if (not r.placementV2 and not r.recovering) or r.phase~="find" then
            r.waited+=dt
            local limit=Spawn.limit(r)
            if r.waited>=limit-1e-6 then r.waited=limit end
        end
    end
    local surveying=Spawn.surveying(r)
    Spawn.tick(j,r,dt,make,find,at,parked)
    if r.appearanceFailed then p.appearanceFailed=true return end
    if r==p and j.info and (j.info.pax or 0)>=3 then
        if p.failed or (p.started and not p.holds) then discardPreview(p) return end
        if not p.fare then
            if not surveying then previewThird(j,p,at,true) end
            return
        end
        if not p.holds and #order(j)<3 then
            discardPreview(p)
            p.issue="Third seat unavailable"
            return
        end
        local third=p.previewThird or companion(j,3)
        if not p.previewThird then third.recovery=p.stage>2 end
        p.previewThird=nil
        activate(j,third,p)
        third.sibling,third.siblingSpot,third.otherModel=p.fare,p.spot,p.model
        table.insert(p.members,third)
    elseif r~=p and r.fare and #p.members<j.info.pax then
        -- Continue the same sequential search on the next pavement band.
        -- Keep one request in flight and start a fresh stopped clock per rider.
        local extra=companion(j,#p.members+1)
        activate(j,extra,r)
        extra.sibling,extra.siblingSpot,extra.otherModel=r.fare,r.spot,r.model
        extra.prior,extra.band=table.clone(p.members),if extra.placementV2 then 1 else 2
        table.insert(p.members,extra)
    elseif r~=p and r.failed then
        p.issue=r.failed
        table.remove(p.members)
    end
end

-- Transfer only confirmed riders to the ride. Unconfirmed handles stay
-- owned by Party.close, including when a companion replaces the lead.
function Party.finish(j)
    local p=j.party
    local seated={}
    for _,r in p.members do
        if r.confirmed~=nil then table.insert(seated,r) end
    end
    local lead=seated[1]
    if lead~=j then
        Party.release(j.fare,j.cab)
        j.fare,j.model,j.seat=lead.fare,lead.model,lead.confirmed
        lead.fare=nil
    end
    for i=2,#seated do
        local r=seated[i]
        if i==2 then j.first,j.firstSeat=r.fare,r.confirmed
        elseif i==3 then j.third=r.fare
        else
            j.extras=j.extras or {}
            table.insert(j.extras,r.fare)
        end
        U.call("PED::SET_PED_CAN_RAGDOLL","h,b->",r.fare,false)
        r.fare=nil
    end
    if j.info.pax and #seated<j.info.pax then
        U.log(string.format("group #%d partial pickup / %d of %d confirmed, original fare kept / %s",
            j.ticket.id,#seated,j.info.pax,p.issue or p.failed or "boarding incomplete"))
    end
    return #seated
end

-- Each rider can wait independently while others board.
local function readiness(j,r,i,reason,gap)
    if r.gate==reason then return end
    U.log(string.format("group #%d rider %d gate=%s cab_m=%.1f previous=%s duration=%.2fs",
        j.ticket.id,i,reason,gap or -1,r.gate or "acquired",U.clock-(r.gateAt or r.readyAt or U.clock)))
    r.gate,r.gateAt=reason,U.clock
end

local function progress(j,p)
    local approaching,seated=0,0
    for _,r in p.members do
        if r.confirmed~=nil then seated+=1
        elseif r.walking or r.path or (r.seat~=nil and not r.delayed) then approaching+=1 end
    end
    j.tracker=string.format("%d approaching / %d seated",approaching,seated)
end

-- An ambient rider may lose the sitting flag while another door is
-- opening. Keep checking each rider independently. Neither the previous
-- seat nor a vehicle handle alone is enough to start the trip.
local STREET_RECHECK, OUTSIDE_STABLE=10,0.8
local function streetGap(r,i,reason,parked,at)
    local where=Cleanup.location(r.fare,r.cab,r.seat)
    if not r.gapAt then
        r.gapAt=U.clock
        U.log(string.format("group #%d rider %d seat %d unconfirmed / %s / %s",
            r.ticket.id,i,r.seat,reason or "seat unreadable",where))
    end
    local age=U.clock-r.gapAt
    if where=="lost" or age>=STREET_RECHECK then
        U.log(string.format("group #%d rider %d seat %d recovery stopped / %s / %.1fs",
            r.ticket.id,i,r.seat,where,age))
        return false
    end
    if not parked or where~="outside" or reason~="sitting unconfirmed" then
        r.outsideAt=nil
        return true
    end
    r.outsideAt=r.outsideAt or U.clock
    if r.reentryTried or U.clock-r.outsideAt<OUTSIDE_STABLE then return true end
    local pos=U.position(r.fare)
    if not pos or U.distance(pos,at)>12 or math.abs(pos.z-at.z)>2
        or not require("rydeme/passengers/peds").streetSafe(r.fare)
        or not Group.available(r.cab,r.seat,nil) or not Cleanup.matches(r.fare,r.cab,r.ticket)
        or Cleanup.location(r.fare,r.cab,r.seat)~="outside" then return true end
    r.reentryTried=true
    U.log(string.format("group #%d rider %d reboarding original seat %d",r.ticket.id,i,r.seat))
    assign(r,r.seat)
    return true
end

function Party.tick(j,at,inCab,dt,make,find,keep)
    local p=j.party or beginParty(j)
    if not p.createAt then activate(j,p,j) end
    walking(j,dt)
    -- Sample vehicle speed at the normal 5 Hz cadence. Only time spent
    -- stopped at the pickup counts towards the missing rider deadline.
    local poll=U.clock>=(p.nextPoll or 0)
    if poll then
        p.speed=if inCab then U.speed(j.cab) else 99
        p.near=U.distance(at,j.spot)<=30
    end
    local speed,near=p.speed,p.near
    local parked=inCab and speed<1 and near
    if j.info.taxiSource=="Street" then
        if not p.holds or #p.members~=j.info.pax then return "blocked" end
        for _,r in p.members do
            if not r.fare or not Cleanup.matches(r.fare,j.cab,j.ticket) then return "lost" end
        end
    else
        acquire(j,p,at,parked,dt,make,find)
    end
    if p.appearanceFailed then return "blocked" end
    if p.placementV2 and not p.allReady and #p.members==j.info.pax and p.members[#p.members].fare then
        p.allReady=U.clock
        U.log(string.format("group #%d all acquired after lead=%.2fs",j.ticket.id,U.clock-(j.readyAt or U.clock)))
    end
    local third=p.members[3]
    local large=(j.info.pax or 0)>3
    -- Taxi quotes commit to the whole party. Never transfer a partial
    -- roster to the ride or substitute a different passenger seat.
    local fullParty=large or j.info.taxiSource~=nil
    if fullParty and (p.failed or p.issue) then return "blocked" end
    for i=2,#p.members do
        local r=p.members[i]
        if r.fare then
            if r.fare==j.fare or r.fare==r.sibling or not U.exists(r.fare) then return "lost" end
            if fullParty then
                for k=1,i-1 do if r.fare==p.members[k].fare then return "lost" end end
            end
            walking(r,dt)
        end
    end
    if not poll then return nil end
    p.nextPoll=U.clock+0.2
    for i=2,#p.members do
        local r=p.members[i]
        if r.fare then
            local ok,dead=U.call("PED::IS_PED_DEAD_OR_DYING","h,b->b",r.fare,true)
            if ok and dead then return "lost" end
        end
    end
    if not p.started and not parked then
        local v=if near then speed else 99
        for _,r in p.members do if r.fare then meet(r,at,v) end end
    end
    if p.holds then
        local delta=math.min(0.5,U.clock-(p.sampleAt or U.clock))
        p.sampleAt=U.clock
        if parked then
            -- Re-score only as new positions become available. The held
            -- set is fixed and no bound, entering or seated rider moves.
            local refresh=not p.seats
            for _,r in p.members do
                if r.fare and not r.scored then r.scored=true refresh=true end
            end
            if refresh then p.seats=seatsFor(j,p) end
        end
        local first=false
        if parked then
            for i,index in p.seats do
                local r=p.members[i]
                if (not r or r.seat==nil) and not Group.available(j.cab,index,nil) then return "blocked" end
                if not r or not r.fare or r.seat~=nil then continue end
                local pos=U.position(r.fare)
                local gap=pos and U.distance(pos,at)
                if not gap or gap>40 then readiness(j,r,i,"distance",gap) continue end
                if not stopWalk(r) then readiness(j,r,i,"scenario",gap) continue end
                readiness(j,r,i,"boarding",gap)
                if not p.started then
                    first=true
                    p.started,p.last,p.routeOrigin=U.clock,U.clock,at
                    U.log(string.format("group #%d boarding starts, seats %s",j.ticket.id,table.concat(p.seats,",")))
                end
                r.progressive=true
                assign(r,index)
                if r.seat~=index then return "blocked" end
            end
        end
        p.spawned=0
        for i,r in p.members do
            if not r.fare then continue end
            p.spawned+=1
            if not parked and r.seat==nil then
                readiness(j,r,i,if not inCab then "driver outside" elseif not near then "outside pickup" else "moving")
            end
            if parked and r.confirmed==nil then
                r.boardWait=if r.boardWait then r.boardWait+delta else 0
                if r.boardWait>=C.recover and not Group.confirmed(j.cab,r.fare) then
                    U.log(string.format("group #%d rider %d boarding timeout %.2fs",j.ticket.id,i,r.boardWait))
                    return "blocked"
                end
            end
        end
        if first or not p.started then
            progress(j,p)
            return if first then "start" else nil
        end
    elseif not p.started then
        j.tracker=if not p.fare then "Waiting for the second rider"
            elseif j.walking and p.walking then "Both riders approaching"
            elseif j.walking or p.walking then "One rider approaching" else "Both riders waiting"
        if third then
            local last=p.members[#p.members]
            j.tracker=if third.fare then "3 riders waiting" else "Waiting for rider 3"
            if large then
                local ready=#p.members-(if last.fare then 0 else 1)
                j.tracker=string.format("%d / %d riders waiting",ready,j.info.pax)
            end
            if not last.fare then
                -- Only the original-point fallback needs the lead to move.
                -- Finish a waiting scenario on approach without starting a
                -- walk into traffic. Keep boarding closed until acquisition ends.
                if last.awaitingLead and not last.aim and Spawn.canStartLead(last) then
                    if parked then
                        meet(j,at,speed,true)
                    elseif inCab and not last.exitRequested and not j.walking and not j.meetGoal
                        and U.distance(at,j.pickup)<=C.approach then
                        last.exitRequested=true
                        Fare.unwait(j.fare)
                    end
                end
                return nil
            end
        end
        -- Lead-first boarding closes the companion list. For three riders,
        -- walk clear instead, keeping the original bounded placement search.
        if j.info and (j.info.pax or 0)>=3 and not p.fare and not p.failed then
            if parked and Spawn.canStartLead(p) then meet(j,at,speed,true) end
            if parked and p.waited>0 then j.tracker=waiting(p) end
            return nil
        end
        if not p.fare and not p.failed and not Spawn.canStartLead(p) then
            if parked and p.waited>0 then j.tracker=waiting(p) end
            return nil
        end
        if p.failed then j.tracker="One rider, original fare kept" end
        if not parked then
            return nil
        end
        local a=U.position(j.fare)
        local gap=a and U.distance(a,at)
        if not gap or gap>40 then
            return nil
        end
        local pending=if stopWalk(j) then nil else 1
        for i=2,#p.members do
            local r=p.members[i]
            if r.fare and not stopWalk(r) and not pending then pending=i end
        end
        if pending then
            return nil
        end
        local seats=seatsFor(j,p)
        if not seats[1] or (fullParty and (#p.members~=j.info.pax or #seats<j.info.pax)) then return "blocked" end
        if third and not seats[3] then
            Party.release(third.fare,j.cab)
            third.fare=nil
            table.remove(p.members)
            third=nil
            p.issue="Third seat unavailable"
        end
        p.routeOrigin=at
        p.started=U.clock
        p.last=U.clock
        U.log(string.format("group #%d boarding starts, seats %s",j.ticket.id,table.concat(seats,",")))
        assign(j,seats[1])
        if p.fare and seats[2] then
            assign(p,seats[2])
            if third then
                for i=3,#p.members do assign(p.members[i],seats[i]) end
                p.pending=#p.members
            end
        elseif not p.fare and not p.failed then
            if seats[2] then
                p.lateSeat=seats[2]
                U.log(string.format("group #%d lead boarding first, rider 2 seat %d held",j.ticket.id,p.lateSeat))
            else
                Spawn.noSeat(j,p)
            end
        end
        j.tracker=if j.path or p.path then "Riders approaching" elseif p.seat then nil else "Second rider delayed"
        if third then j.tracker=#p.members.." riders boarding"
        elseif p.failed then j.tracker="One rider boarding"
        elseif not p.fare then j.tracker=waiting(p) end
        return "start"
    end
    local lost,count=false,0
    for i,r in p.members do
        local seat,reason=Group.confirmed(j.cab,r.fare)
        if fullParty and seat~=nil and seat~=r.seat then return "lost" end
        if j.info.taxiSource=="Street" then
            if seat==nil and (r.confirmed~=nil or r.gapAt) then
                if not streetGap(r,i,reason,parked,at) then return "lost" end
            elseif seat~=nil and r.gapAt then
                U.log(string.format("group #%d rider %d seat %d verified again after %.1fs",j.ticket.id,i,seat,U.clock-r.gapAt))
                r.gapAt,r.outsideAt=nil,nil
            end
        elseif r.confirmed~=nil and seat==nil then lost=true end
        r.current=seat
    end
    for i,r in p.members do
        if r.current~=nil then
            for k=1,i-1 do
                if p.members[k].current==r.current then return "lost" end
            end
            keep(r.fare)
            count+=1
            if not r.confirmed then
                U.log(string.format("group #%d rider %d seated %.1fs",j.ticket.id,i,U.clock-p.started))
            end
        end
    end
    for _,r in p.members do
        if r.entryTrace then sampleEntry(r,r.current~=nil) end
    end
    if count>0 then j.boarded=true end
    if lost then
        p.missing=p.missing or U.clock
        if U.clock-p.missing>2 then return "lost" end
        return nil
    end
    p.missing=nil
    for _,r in p.members do r.confirmed=r.current end
    local a,b=j.confirmed,p.confirmed
    p.a,p.b=a,b
    -- Parking gates walking and entry commands only. Once the entire
    -- manifest is seated, continue through the shared ride checks.
    if p.holds and inCab and count==j.info.pax then
        local ok,driver=U.call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",j.cab,-1)
        if not ok or not driver or driver~=H.player_ped() or H.current_vehicle(driver)~=j.cab then return "lost" end
        for i,r in p.members do
            if r.confirmed~=p.seats[i] or not Cleanup.matches(r.fare,j.cab,j.ticket) then return "lost" end
        end
    end
    if (p.holds and inCab and count==j.info.pax)
        or (not p.holds and (count==#p.members or (a and p.failed))) then
        if p.placementV2 then
            U.log(string.format("group #%d timing preboard=%.2fs overlap=%.2fs boarding=%.2fs pickup=%.2fs",
                j.ticket.id,math.max(0,p.started-p.allReady),math.max(0,p.allReady-p.started),U.clock-p.started,U.clock-(j.record.arrivedAt or p.allReady)))
        end
        return "ready"
    end
    local delta=math.min(U.clock-p.last,0.5)
    -- The missing-rider clock and the real boarding window do not overlap.
    if not p.holds and parked and (p.fare or p.failed) then p.elapsed=(p.elapsed or 0)+delta end
    p.last=U.clock
    local elapsed=p.elapsed or 0
    if parked and elapsed<C.recover then
        -- Rebuild stale walking goals after a short roll, preserving both
        -- reservations. Never interrupt a live entry animation or seated rider.
        if p.routeOrigin and U.distance(p.routeOrigin,at)>1.5 then
            p.routeOrigin=at
            local function redirect(r,confirmed)
                if confirmed or (not r.path and not r.delayed) or not r.fare or not r.seat or Board.on_seat(r.fare,j.cab) then return end
                Walk.forget(r.fare)
                r.path=nil
                assign(r,r.seat)
            end
            for _,r in p.members do redirect(r,r.confirmed) end
        end
        if not a then approach(j,delta) end
        if not b and p.fare then
            if p.lateSeat then lateBoard(j,p,a) else approach(p,delta) end
        end
        local delayed=j.delayed or p.delayed
        for i=3,#p.members do
            local r=p.members[i]
            if not r.confirmed then approach(r,delta) end
            delayed=delayed or r.delayed
        end
        if delayed and not p.notified then
            p.notified=true
            Journal.jobNotice(j.record,"Boarding delayed","Stay stopped")
        end
    end
    if p.holds then progress(j,p) return nil end
    local function label(r,seated)
        return if seated then "Seated" elseif r.delayed or not r.seat then "Delayed" elseif r.path then "Approaching" else "Boarding"
    end
    local first,second=label(j,a),label(p,b)
    j.tracker=if first=="Boarding" and second=="Boarding" then nil elseif first==second then "Both riders "..string.lower(first)
        elseif a or b then "One seated, one "..string.lower(if a then second else first)
        else "One "..string.lower(first)..", one "..string.lower(second)
    if third then
        p.pending=#p.members-count
        local state="Boarding"
        for _,r in p.members do if r.delayed then state="Delayed" break end end
        j.tracker=string.format("%d of %d seated / %s",count,#p.members,state)
    elseif p.failed then j.tracker="One rider "..string.lower(first)
    elseif not p.fare then j.tracker=waiting(p) end
    if parked and count>0 and elapsed>=NO_ROUTE_WAIT and elapsed<C.recover then
        -- Keep the full window if any rider is progressing, entering, still
        -- awaiting acquisition, or delayed for any reason other than no route.
        for _,r in p.members do
            if r.confirmed==nil and not r.routeBlocked then return nil end
        end
        for _,r in p.members do
            if r.confirmed==nil and (Board.on_seat(r.fare,j.cab) or not Group.available(j.cab,r.seat,nil)) then
                r.routeBlocked=nil
                return nil
            end
        end
        U.log(string.format("group #%d boarding recovery / repeated no route, %.1fs stopped, %d seated",
            j.ticket.id,elapsed,count))
        return if fullParty then "blocked" else "ready"
    end
    if parked and elapsed>=C.recover then
        U.log(string.format("group #%d boarding timeout / %.1fs stopped, %d seated",j.ticket.id,elapsed,count))
        if count>0 and not fullParty then return "ready" end
        return "blocked"
    end
    return nil
end
return Party
