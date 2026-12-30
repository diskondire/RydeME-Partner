--!nonstrict
-- A street reservation owns the lead until cancellation or transfer to dispatch.
local Passenger=require("rydeme/passengers/manager")
local Voice=require("rydeme/passengers/voice")
local H=require("vise_helpers")
local Context=require("rydeme/dispatch/context")
local U=require("rydeme/core/util")
local Line=require("rydeme/ui/line")
local Marks=require("rydeme/locations/marks")
local Demand=require("rydeme/dispatch/demand")
local M={}

-- Read the same zones as the map, independent of whether icons are visible.
-- Sample once per demand update, even if a location filter disables map caching.
local function hailInterval(sh,at,residential)
    local sample=Demand.current()
    if sh.hailSample~=sample then
        sh.hailZones=Demand.mapZones(sample)
        sh.hailSample=sample
    end
    local high=false
    for _,zone in sh.hailZones do
        local dx,dy=at.x-zone.x,at.y-zone.y
        if dx*dx+dy*dy<=zone.radius*zone.radius then
            if zone.level=="Very high" then return math.random(10,20) end
            if zone.level=="High" then high=true end
        end
    end
    if high then return math.random(20,35) end
    return if residential then math.random(45,90) else math.random(30,45)
end
local stands={5585,5609,5617,6185,2809,10177,10881,10889,10897,9473,6529,7129,8929,-3}
function M.standPoints()
    local points={}
    local Text=require("rydeme/ui/text")
    for index,slot in stands do
        local d,_,fallback=Context.taxiStand(slot)
        if not d then continue end
        local name=if d.label and d.label~=0 then Text.words_of(d.label) else nil
        if type(name)~="string" or name=="" or #name>46 or name:find("[~%c]") then
            name=fallback or (if index<=3 then "Airport "..tostring(index) else "Hotel "..tostring(index-3))
        end
        table.insert(points,{slot=slot,x=d.x,y=d.y,z=d.z,zone="Taxi",colour=0xFFCC23,
            label=name})
    end
    return points
end
local function nearest(at)
    local slot,best=nil,35
    for _,id in stands do
        local row=Context.taxiStand(id)
        if row and math.abs(row.z-at.z)<2 then
            local d=math.sqrt((row.x-at.x)^2+(row.y-at.y)^2)
            if d<best then slot,best=id,d end
        end
    end
    return slot,best
end

local function atHub(at)
    local site=if Context.nearestTaxiHub then Context.nearestTaxiHub(at) else Context.taxiHub
    return math.abs(at.z-site.z)<2 and U.distance(at,site)<35
end

local function velocity(cab)
    local ok,v=U.call("ENTITY::GET_ENTITY_SPEED","h->f32",cab)
    return if ok and type(v)=="number" and v>=0 then v else math.huge
end

function M.valid(cab,point)
    local at=U.position(cab)
    return at and point and math.abs(at.z-point.z)<2 and U.distance(at,point)<=12 and velocity(cab)<0.65
end

-- The game owns speech gestures. Never override arm transforms on a live rider.
local horn=vise.joaat("INPUT_VEH_HORN")
local function acknowledge(r)
    if r.answered then return end
    local phone=vise.gameui and vise.gameui.phone
    if phone and phone.is_open and phone.is_open() then
        r.hornArmed=false
        return
    end
    local ok,down=U.call("PAD::IS_CONTROL_PRESSED","i32,u32->b",0,horn)
    if not ok or type(down)~="boolean" then
        r.hornArmed=false
    elseif not down then
        r.hornArmed=true
    elseif r.hornArmed then
        r.answered=true
        r.deadline+=5
        Line.leg("Rider waiting / 5 extra seconds to pull over")
    end
end

function M.clear(sh)
    if sh and (sh.curb or sh.standMark) then
        if sh.curb and sh.curb.lead then Passenger.streetCancel(sh.curb.lead) end
        sh.standMark=nil
        sh.curb=nil
        Marks.second(nil)
        Line.off("leg")
    end
end

-- Return true while reserving dispatch, and the pinned origin once stopped.
function M.tick(sh,dt)
    if dt<=0 then return sh.curb~=nil end
    local now=U.clock
    if not sh.curb and now<(sh.scanAt or 0) then return false end
    local at=U.position(sh.cab)
    if not at then M.clear(sh) return false end
    local speed=velocity(sh.cab)
    if not sh.curb then
        sh.scanAt=now+0.75
        -- Give a stopped stand driver a scan on the first eligible tick.
        -- Otherwise the App search can claim that tick after every expiry.
        if now<(sh.offer_at or 0) then sh.scanAt=math.min(sh.scanAt,sh.offer_at) end
        local slot,d=nearest(at)
        local point,source
        -- One bounded first look per dispatch cycle. Do not reset on every scan.
        local cruising=not slot and speed>=2 and speed<=80/3.6 and not atHub(at) and not Context.highway(at)
        if cruising and (sh.hailAt or 0)<=now+5 then
            sh.cruiseUntil=sh.cruiseUntil or now+3
        else
            sh.cruiseUntil=nil
        end
        if slot and now<(sh.offer_at or 0) then return false end
        if slot and d<=12 and speed<0.65 then
            point=Context.curb(at,nil,slot)
            source="Stand"
        elseif slot then
            if sh.standMark and M.mapped and M.mapped(slot) then
                Marks.second(nil)
                sh.standMark=nil
            end
            if now>=(sh.standHint or 0) then
                Line.leg("Taxi stand nearby / Park at the marked curb")
                local row=Context.taxiStand(slot)
                if not M.mapped or not M.mapped(slot) then
                    Marks.second({x=row.x,y=row.y,z=row.z},Marks.NAME_PICKUP)
                    sh.standMark=true
                end
                sh.standHint=now+20
            end
        elseif sh.standMark then
            Marks.second(nil)
            sh.standMark=nil
        elseif cruising and now>=(sh.hailAt or 0) then
            local ok,x,y=U.call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",sh.cab)
            if ok and type(x)=="number" and type(y)=="number" then
                local braking=speed*1.5+speed^2/6+7
                point=Context.curb(at,{x=x,y=y,braking=braking})
                if point and (U.distance(at,point)<braking or nearest(point) or atHub(point) or atHub(point.wait) or Context.highway(point)) then point=nil end
                source="Street"
            end
        end
        if not point then return false end
        local lead
        if source=="Street" then
            lead=Passenger.streetStart(sh.cab,point)
            if not lead then return false end
        end
        sh.curb={origin=point,source=source,lead=lead,deadline=now+(if lead then 6 else 18),held=0}
        sh.standMark=nil
    end
    local r=sh.curb
    local dist=U.distance(at,r.origin)
    if now>=r.deadline or math.abs(at.z-r.origin.z)>=2 or dist>150
        or (r.source=="Stand" and dist>12) or (r.best and dist>r.best+12) then
        M.clear(sh)
        sh.scanAt=now+6
        return false
    end
    r.best=math.min(dist,r.best or dist)
    if not r.shown then
        if r.lead then
            local state,ped=Passenger.streetTick(r.lead,at)
            if state=="busy" then return true end
            if state~="ready" or not ped then M.clear(sh) return false end
            -- An empty sidewalk costs just one scan. Only a visible
            -- rider consumes the zone's cooldown.
            sh.hailAt=now+hailInterval(sh,at,r.origin.residential or r.origin.home)
            sh.cruiseUntil=nil
            r.ped=ped
            r.deadline=now+18
            -- Keep the reserved rider looking at the approaching driver while
            -- the fare is discussed. Boarding or dismissal replaces this task.
            U.call("TASK::TASK_TURN_PED_TO_FACE_ENTITY","h,h,i32,f32,f32,f32->",ped,sh.cab,60000,-1.0,-1.0,-1.0)
            U.call("PED::SET_PED_CAN_PLAY_GESTURE_ANIMS","h,b,i32->",ped,true,2)
            Voice.say(ped,Voice.FARE_HAILS,0,H.player_ped(),true)
        end
        r.shown=now
        if r.source=="Stand" and M.mapped and M.mapped(r.origin.slot) then
            Marks.second(nil)
        else
            Marks.second(r.origin,Marks.NAME_PICKUP)
        end
        Line.leg(if r.source=="Stand" then "Taxi stand / Waiting for a fare" else "Someone's waving you down! Pull over or honk for more time.")
    elseif r.lead and not Passenger.streetValid(r.lead) then
        M.clear(sh)
        return false
    end
    if r.ped and not r.approaching then
        acknowledge(r)
    end
    r.held=if dist<=12 and speed<0.65 then r.held+math.min(dt,0.25) else 0
    if r.held<(if r.source=="Stand" then 4 else 0.8) then return true end
    if r.lead then
        if not r.approaching then
            r.approaching=true
            r.deadline=now+9
        end
        if not Passenger.streetWindow(r.lead,at) then return true end
    end
    local lead=r.lead
    r.lead=nil
    M.clear(sh)
    sh.scanAt=now+(if lead then 1 else 12)
    return true,r.origin,r.source,lead
end

return M
