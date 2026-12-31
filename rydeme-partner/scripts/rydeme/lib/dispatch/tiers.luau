--!strict
local Vans=require("rydeme/vans/control")
local Profiles=require("rydeme/career/profiles")
local Cabs = require("rydeme/vehicles/cabs")
local Config = require("rydeme/core/config")
local Catalogue = require("rydeme/vehicles/vehicle_db")
local DB = Catalogue.eligibility
local Text = require("rydeme/ui/text")
local U = require("rydeme/core/util")
local Condition = require("rydeme/driving/condition")
local Stats = require("rydeme/storage/stats")
local Pref = require("rydeme/storage/preferences")
local Career=require("rydeme/career/career")
local M = {}
type Flags = { [string]: boolean }
local keys={"pro_disabled","rdyeme_second_services"}
local slots: {Flags} = {{},{},{}}
local unreadable: {[number]:boolean}={}
for id,key in keys do
    local ok, saved = pcall(vise.storage.get,key)
    if not ok or (saved~=nil and type(saved)~="table") then
        unreadable[id]=true
    elseif type(saved)=="table" then
        for name,value in saved do
            if type(name)=="string" and type(value)=="boolean" then slots[id][name]=value end
        end
    end
end
Vans.bind(function(id:number) return slots[id].RydeVans==false end)

local function save(id:number, flags:Flags):boolean
    if id~=3 then
        if unreadable[id] then return false end
        local ok,done=pcall(vise.storage.set,keys[id],flags)
        if not ok or done~=true then return false end
    end
    slots[id]=flags
    return true
end
local resetReady:{[number]:boolean}={}
function M.prepareReset(id:number)
    if id~=1 and id~=2 then return nil,true end
    if unreadable[id] then return nil,true end
    local clean:Flags={}
    local token,restored=Pref.prepareResetRecord(keys[id],function(flags)
        -- Preserve unknown fields. Reset only the service choices we own.
        for _,service in Config.services do flags[service.name]=nil end
        flags.Comfort,flags.RydeVans,flags.RydeTaxi=nil,nil,nil
        for name,value in flags do
            if type(name)=="string" and type(value)=="boolean" then clean[name]=value end
        end
        return flags
    end)
    if not token then return nil,restored end
    function token.commit()
        slots[id]=clean
        resetReady[id]=true
    end
    return token,true
end
function M.switch(old:number,reset:boolean)
    if not reset then return true end
    if old==3 then return save(old,{}) end
    if not resetReady[old] then
        local token,restored=M.prepareReset(old)
        if not token then return false,restored end
        token.commit()
    end
    resetReady[old]=nil
    return true
end
local levels: { [string]: number } = { Economy = 1, Comfort = 2, Premium = 3, Executive = 4 }
-- Common road classes. A known passenger model may extend this list.
local road: { [number]: boolean } = {
    [0]=true, [1]=true, [2]=true, [3]=true, [4]=true, [5]=true, [6]=true,
    [7]=true, [9]=true, [12]=true, [17]=true, [29]=true,
}

local categories: {[number]:string} = {
    [0]="Compact car", [1]="Sedan", [2]="SUV", [3]="Coupe", [4]="Muscle car",
    [5]="Sports classic", [6]="Sports car", [7]="Supercar", [8]="Motorcycle",
    [9]="Off-road vehicle", [10]="Industrial vehicle", [11]="Utility vehicle",
    [12]="Van", [13]="Bicycle", [14]="Boat", [15]="Helicopter", [16]="Plane",
    [17]="Service vehicle", [18]="Emergency vehicle", [19]="Military vehicle",
    [20]="Commercial vehicle", [21]="Train", [29]="Pickup truck",
}
local cache: {[string]:string} = {}
local cached=0
-- The phone renders one to three byte UTF-8. Reject malformed or truncated labels.
local function readable(text:string):boolean
    local i=1
    while i<=#text do
        local b=string.byte(text,i)
        if b<0x80 then i+=1 continue end
        if b<0xC2 or b>0xEF then return false end
        local c=string.byte(text,i+1)
        if not c or c<0x80 or c>0xBF or (b==0xE0 and c<0xA0) or (b==0xED and c>=0xA0) then return false end
        if b>=0xE0 then
            local d=string.byte(text,i+2)
            if not d or d<0x80 or d>0xBF then return false end
            i+=1
        end
        i+=2
    end
    return true
end
local function nativeName(key:string):string?
    local ok,id=U.call("VEHICLE::GET_DISPLAY_NAME_FROM_VEHICLE_MODEL","u64->u32",key)
    if not ok or type(id)~="number" or id%1~=0 or id<=0 or id>=0xFFFFFFFF then return nil end
    local read,label=pcall(Text.words_of,id)
    if not read or type(label)~="string" or #label>96 or label:find("%c") or label:find("~")
        or label:find("ï¿½") or not readable(label) then return nil end
    local value=label:match("^%s*(.-)%s*$") or ""
    local upper=value:upper()
    if value=="" or upper=="NULL" or upper=="UNKNOWN" or upper=="NOT FOUND"
        or upper:find("^PROG_VEHICLES_") or upper:find("^0X%x+$") or upper:find("^CLASS %d+$")
        or tonumber(value) then return nil end
    return value
end

local function displayName(v:any,key:string):string
    if not v.model and not v.class then return if v.reason=="Vehicle data unavailable" then "Unknown vehicle" else "No vehicle" end
    if #key==18 and key:match("^0x%x+$") and key~="0x0000000000000000" and key~="0xFFFFFFFFFFFFFFFF" then -- vise-validate: ignore
        if not cache[key] then
            if cached>=512 then table.clear(cache) cached=0 end
            local record=DB[key]
            cache[key]=nativeName(key) or (record and record.name) or Catalogue.names[key] or ""
            cached+=1
        end
        if cache[key]~="" then return cache[key] end
    end
    return if v.bike then "Motorcycle" else categories[v.class] or "Unknown vehicle"
end

-- Shared catalogue policy only. Live geometry, condition, occupancy and
-- driver checks remain mandatory even for a listed model.
local function modelGate(name:string,record:any,bike:boolean,level:number):string?
    if (name=="Moto")~=bike then return if bike then "Car only" else "Bike only" end
    if bike or name=="Saver" or name=="Economy" then return nil end
    local xl=name=="Economy XL" or name=="Premium XL"
    if xl and not (record and record.xl==true) then return "Model not XL" end
    local need=if xl then (if name=="Economy XL" then 1 else 3) else levels[name] or 99
    return if level<need then "Requires a higher vehicle class" else nil
end

function M.guide()
    local groups:any={}
    for _,service in Config.services do table.insert(groups,{name=service.name,models={}}) end
    table.insert(groups,{name="RydeVans",models={}})
    local function add(key:string,name:string,record:any)
        local item:any={name=name,types={},capacity=Vans.size(key)}
        for _,g in groups do
            local allowed=if g.name=="RydeVans" then Vans.vehicle(key)~=nil
                else not modelGate(g.name,record,record.rank=="Moto",levels[record.rank] or 0)
            if allowed then
                table.insert(item.types,Config.rideName(g.name))
                table.insert(g.models,item)
            end
        end
    end
    for key,record in DB do
        if record.rank~="Blocked" then add(key,record.name,record) end
    end
    -- Explicit Shuttle verification, separate from display-only vehicle names.
    if not DB[Vans.model] then add(Vans.model,Catalogue.names[Vans.model],{rank="Economy"}) end
    for _,g in groups do table.sort(g.models,function(a,b) return a.name<b.name end) end
    return groups
end

-- World-local leases originate only from confirmed hub stock or a tracked spawn.
-- Never reconstruct a lease from the player's location, paint or model.
local RENTAL_MIN_HEALTH,REPAIR_FEE=85,250
local rental:any=nil
local Hub:any={period=1800,scanAt=0,index=1}
-- Remember the native readback, not the requested float coordinates.
-- Only a still-matching pin can be retired or replaced by Rentals.
local function matchingRoute():boolean
    local pin=Hub.route
    if not pin then return false end
    local ok,active=U.call("MAP::IS_WAYPOINT_ACTIVE","->b")
    if not ok or active~=true then Hub.route=nil return false end
    local read,x,y,z=U.call("MAP::_GET_WAYPOINT_COORDS","->v3")
    if not read or x~=pin.x or y~=pin.y or z~=pin.z then Hub.route=nil return false end
    return true
end
local function clearRoute(kind:string?)
    if not Hub.route or (kind and Hub.route.kind~=kind) then return end
    if matchingRoute() then
        U.call("MAP::SET_WAYPOINT_OFF","->")
        Hub.route=nil
    end
end
function M.coveredRate(price:number):number
    return price+math.floor(price*0.3+0.5)
end
local AUTO_FEE=math.floor(REPAIR_FEE*1.30+0.5)
local function rentalHealth(cab:string):number?
    local health,body,engine=Condition.inspect(cab)
    -- Require both readings for rental eligibility and repair verification.
    return if body and engine then health else nil
end
local function repairPrice(r:any,body:number?):number
    if r.invoice then return r.invoiceAmount or REPAIR_FEE end
    return if r.waiver and body and body>=50 then 0 else REPAIR_FEE
end
function M.clearRental()
    Hub={period=1800,scanAt=0,index=1}
    rental=nil
end
local function fitted(r:any):boolean
    if not U.exists(r.cab) then return false end
    local model=U.model_of(r.cab)
    return type(model)=="string" and (not r.rawModel or model==r.rawModel)
        and string.lower(model)==r.model and Cabs.taxiFit(r.cab,model)
end
-- A repair must be verified before settling. The shop supplies the payment adapter.
function M.repairDue(cab:string):number
    local r=rental
    if not r or r.cab~=cab or r.driver~=Profiles.id then return 0 end
    local body=rentalHealth(cab)
    -- Damage alone is not an invoice. A garage may have fixed it independently.
    if body then r.due=body<RENTAL_MIN_HEALTH or r.invoice==true end
    return if r.due then REPAIR_FEE else 0
end
function M.settleRepair(cab:string,pay:(number)->boolean):boolean
    local r=rental
    if not r or r.cab~=cab or r.driver~=Profiles.id or r.settling or not r.invoice or r.uncertain then return false end
    local body=rentalHealth(cab)
    if not body or body<RENTAL_MIN_HEALTH or not fitted(r) then return false end
    r.settling=true
    local ok,paid=pcall(pay,r.invoiceAmount or REPAIR_FEE)
    r.settling=false
    if not ok or paid~=true then return false end
    clearRoute("repair")
    r.due,r.invoice,r.bodyAt,r.invoiceAmount=false,nil,nil,nil
    return true
end
function M.returnRental(cab:string):boolean
    local r=rental
    if not r or not r.started or r.paying or r.cab~=cab or r.driver~=Profiles.id then return false end
    if r.settling or (r.bill or 0)>0 or M.repairDue(cab)>0 or not fitted(r) then return false end
    clearRoute()
    rental=nil
    return true
end
-- Block competing requests before scanning stock. The winning request may still
-- own a desk or preparation task when it reaches registration.
function M.canReserve():boolean
    return not rental and not Hub.refund and not Hub.paymentLocked and not Hub.app and not Hub.pendingLock and not Hub.task and not Hub.open and not Hub.menu
end

-- Session lease. Only hub reservations can start a clock.
local Fleet={
    {name="Sojourn",rate=50,model="0xAFB9906D03F76A66"},
    {name="Granger",rate=65,model="0x1226EFAFEE3CCE80"},
    {name="Vivanite",rate=60,model="0xBCAF15C845737BDD"},
    {name="Allander",rate=55,model="0xF6A2671DB763F034"},
    -- Factory-fitted yard stock only. Applying a taxi preset to a civilian Stanier hides the body.
    {name="Stanier G2",rate=40,model="0xBF0A70C52349C98F"},
}
function M.registerHubRental(task:any):boolean
    -- Only lease cleanup may release an existing cab, never another checkout.
    if rental or Hub.refund or Hub.paymentLocked or not task or not task.done or task.status~="ready" or type(task.entity)~="string" then return false end
    local v=Cabs.inspect(task.entity)
    if v.reason or not v.taxiFit then return false end
    local body=rentalHealth(task.entity)
    if not body or body<RENTAL_MIN_HEALTH then return false end
    local rate=nil
    for _,row in Fleet do
        if string.lower(row.model)==string.lower(v.model) then rate=row.rate break end
    end
    if not rate then return false end
    rental={rate=if task.waiver then M.coveredRate(rate) else rate,waiver=task.waiver==true,cab=task.entity,model=string.lower(v.model),driver=Profiles.id,due=false,settling=false,started=true,bill=0,seconds=0,generation=Stats.generation()}
    return true
end
function M.rentalGate(cab:string,model:string,body:number?):string?
    local r=rental
    if not r or r.cab~=cab or r.model~=string.lower(model) then return nil end
    if r.driver~=Profiles.id then return "Taxi rented by another driver" end
    if (r.bill or 0)>0 then return "You owe $"..r.bill.." for your rental." end
    if not body then return "Rental health unavailable" end
    if body<RENTAL_MIN_HEALTH then
        r.due=true
        return "Taxi health "..math.floor(body).."%: 85% required. Visit a garage."
    end
    r.due=r.invoice==true
    if r.due then return "Pay the $"..(r.invoiceAmount or REPAIR_FEE).." repair fee at a garage." end
    return nil
end

function M.rentalRefusal():string?
    local r=rental
    if not r or r.driver~=Profiles.id then return nil end
    if r.verifying then return "Confirming repair." end
    if not r.started then return "Collect your reserved taxi first." end
    if not U.exists(r.cab) then return "Rental vehicle unavailable." end
    local body=rentalHealth(r.cab)
    return M.rentalGate(r.cab,r.model,body)
end

local function receipt(title:string,amount:number,detail:string)
    local text=if Profiles.dev() then "Simulation. No money deducted." else "$"..amount.." deducted. "..detail
    require("rydeme/notifications/journal").message(title,text)
end

local function usable(cab:string,model:string,checkout:boolean?):(boolean,string?)
    if not U.exists(cab) or U.model_of(cab)~=model or U.speed(cab)>0.25 then return false,"moving or gone" end
    local ok,mission=U.call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",cab)
    if not ok or mission~=false then return false,"mission vehicle" end
    local drive,valid=U.call("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b->b",cab,false)
    if not drive or not valid then return false,"not driveable" end
    local free,empty=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",cab,-1)
    local counted,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",cab,false,true)
    if not free or not empty or not counted or n~=0 then return false,"occupied" end
    -- Checkout calls Cabs.inspect synchronously before unlocking or payment.
    if not checkout and not Cabs.taxiFit(cab,model) then
        local _,kit=U.call("VISE::_GET_VEHICLE_MOD_KIT_HASH","h->u32",cab)
        return false,"unverified kit "..tostring(kit)
    end
    local body=rentalHealth(cab)
    return body~=nil and body>=RENTAL_MIN_HEALTH,"body "..tostring(body)
end

local function stock(site:any,skip:string?)
    if site.spawnOnly then
        Hub.queue,Hub.reason,Hub.alternates={},{},{}
        return {}
    end
    local peds=require("rydeme/passengers/peds")
    local scan=peds.scan(site.x,site.y,site.z,56,2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM")
    Hub.queue=if scan.err then {} else scan.handles
    Hub.reason={}
    Hub.alternates={}
    local seen={}
    for _,c in Hub.queue do seen[c]=true end
    -- Check both outer rows separately when the native item set was capped.
    if scan.err or (scan.size or 0)>=64 or #Hub.queue==0 or not Hub.app or Hub.app.retryRows then
        for _,offset in {-26,26} do
            local row=peds.scan(site.x+offset,site.y-9,site.z,35,2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM")
            if not row.err then
                for _,c in row.handles do
                    if not seen[c] then seen[c]=true table.insert(Hub.queue,c) end
                end
            end
        end
    end
    Hub.skip=skip
    return {}
end

-- Check one candidate per frame. Never issue from the cached inspection alone.
local function stockStep(site:any)
    local list,skip=Hub.stock,Hub.skip
    local cab=table.remove(Hub.queue)
    if cab then
        local m=U.model_of(cab)
        for i,row in Fleet do
            if m~=row.model then continue end
            if cab==skip then Hub.reason[i]="last driven vehicle" continue end
            if Hub.returns and Hub.returns[cab] then Hub.reason[i]="return in progress" continue end
            local pos=U.position(cab)
            if not pos or math.abs(pos.z-site.z)>2 then Hub.reason[i]="outside yard level" continue end
            local d=U.distance(pos,site)
            if d<=56 and (not Hub.app or Hub.app.index==i) then
                local allowed,reason=usable(cab,row.model)
                if allowed then
                    local item={cab=cab,distance=d,at=pos}
                    if not list[i] or d<list[i].distance then
                        Hub.alternates[i]=list[i]
                        list[i]=item
                    elseif not Hub.alternates[i] or d<Hub.alternates[i].distance then Hub.alternates[i]=item end
                else Hub.reason[i]=reason end
            end
        end
    end
end

local function bay(site:any)
    local Peds=require("rydeme/passengers/peds")
    local context=require("rydeme/dispatch/context")
    local spot=if site==context.rentalOffice then context.officeBay elseif site.spawnOnly then context.gellhornBay else nil
    for _,i in (if spot then {0} else {0,1,-1,2,-2}) do
        local x,y,z=-1919.844+7*i,-611.196+1.14*i,2.09
        -- The surveyed pedestrian origin is about a metre above the pavement.
        if spot then x,y,z=spot.x,spot.y,spot.z-1 end
        local cars=Peds.scan(x,y,z,5,2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM")
        local people=Peds.scan(x,y,z,5,1)
        if cars.count~=0 or people.count~=0 or cars.err or people.err then continue end
        local g,normal=buffer.create(8),buffer.create(24)
        local ok,hit=U.call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","v3,buf,buf->b",x,y,z+2,g,normal)
        if ok and hit and math.abs(buffer.readf32(g,0)-z)<0.35 and buffer.readf32(normal,8)>0.93 then
            return x,y,buffer.readf32(g,0)+0.18,if spot then spot.heading else 1.732097
        end
    end
end

local function message(s:string)
    require("rydeme/ui/line").note(s)
end
local function closeHub()
    Hub.token,Hub.pick=nil,nil
    if Hub.prompt then Hub.prompt:remove() Hub.prompt=nil end
    if Hub.menu then require("game_ui").close_menu() Hub.menu=nil end
    Hub.open,Hub.confirm,Hub.stock,Hub.action=false,nil,nil,nil
    Hub.queue,Hub.skip=nil,nil
end
local function unmark()
    if Hub.mark then require("rydeme/locations/marks").second(nil) Hub.mark=nil end
end
local function handback(cab:string)
    if U.exists(cab) then
        U.call("ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED","buf->",U.handle_buffer(cab))
    end
end
local function restoreKeys(r:any)
    if not r or r.previousLock==nil or not U.exists(r.cab) or U.model_of(r.cab)~=r.rawModel then return end
    local ok,empty=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",r.cab,-1)
    local read,count=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",r.cab,false,true)
    if not ok or not empty or not read or count~=0 then return false end
    if not fitted(r) then return end
    local valid,status=U.call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",r.cab)
    if valid and status==1 and r.previousLock~=1 then
        U.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",r.cab,r.previousLock)
    end
    if r.personalLock and U.exists(r.ped) then
        U.call("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h,b->",r.cab,r.ped,true)
    end
    -- No hotwire getter on this build. Re-arm only a previously locked yard cab.
    if r.ignition and not r.spawned and r.previousLock>1 then
        U.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",r.cab,true)
    end
    r.previousLock=nil
    return true
end

local function giveKeys(r:any,maintenance:boolean?,inspected:boolean?):boolean
    local c=r.cab
    local ped=require("vise_helpers").player_ped()
    if not ped or U.model_of(c)~=r.rawModel then return false end
    local ok,lock=U.call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",c)
    local read,personal=U.call("VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h->b",c,ped)
    if not ok or type(lock)~="number" or not read or type(personal)~="boolean" then return false end
    if maintenance and lock==1 and not personal and r.ignition and r.ped==ped then return true end
    if not inspected and not Cabs.taxiFit(c,r.rawModel) then return false end
    if r.previousLock==nil then r.previousLock,r.personalLock,r.ped=lock,personal,ped end
    if lock~=1 then U.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",c,1) end
    if personal then U.call("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h,b->",c,ped,false) end
    local verified,after=U.call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",c)
    local checked,blocked=U.call("VEHICLE::_GET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h->b",c,ped)
    if not (verified and after==1 and checked and blocked==false) then return false end
    -- The door latch and the ignition minigame are separate on parked taxis.
    local allowed=U.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",c,false)
    if allowed then r.ignition=true end
    return allowed
end
-- SET_ENTITY_AS_MISSION_ENTITY returns void. Successful invocation alone
-- cannot establish that a rental or its attendant belongs to us.
local function missionOwned(entity:string):boolean
    local ok,owned=U.call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",entity)
    return ok and owned==true
end
local function claimReturnEntity(entity:string):boolean
    local ok,result=U.call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",entity,true,false)
    return ok and result~=false and missionOwned(entity)
end
local COLLECTION_FEE=100
local paymentLocked="Payment not confirmed. Check your balance."
-- An unchanged balance permits an explicit retry. An unreadable or
-- unexpected balance must never cause a second debit or refund.
local function authorized(r:any,delta:number):boolean
    return (r==rental or (r==Hub.refund and delta==r.prepaid)) and r.driver==Profiles.id
        and not r.uncertain and (not r.revision or r.revision==Profiles.revision(r.driver))
end
local function transfer(r:any,delta:number):boolean
    if r.paying or not authorized(r,delta) then return false end
    if Profiles.dev() then return true end
    -- Lock before even the first read. Native callbacks must not re-enter
    -- the same checkout, refund or bill with the old balance.
    r.paying=true
    local bank=0x545AA73A
    if not Stats.current(r.generation) or not authorized(r,delta) then r.paying=false return false end
    local ok,before=U.call("VISE::_ADD_CASH","u32,i64->i64",bank,0)
    if not ok or type(before)~="number" or not (before>=0 and before<=999999999)
        or before+delta<0 or before+delta>999999999 or not Stats.current(r.generation)
        or not authorized(r,delta) then r.paying=false return false end
    U.call("VISE::_ADD_CASH","u32,i64->i64",bank,delta)
    if not Stats.current(r.generation) or not authorized(r,delta) then
        r.uncertain,r.paying=true,false
        return false
    end
    local read,after=U.call("VISE::_ADD_CASH","u32,i64->i64",bank,0)
    r.paying=false
    if read and after==before+delta then return true end
    if not read or after~=before then r.uncertain=true end
    return false
end
local function debit(r:any,amount:number):boolean
    if amount~=r.rate and amount~=REPAIR_FEE and amount~=AUTO_FEE and amount~=COLLECTION_FEE then return false end
    if not transfer(r,-amount) then return false end
    if not Profiles.dev() then
        U.log(string.format("Rental debit verified / %s / %s / $%d",r.name or r.model,if amount==AUTO_FEE then "auto repair" elseif amount==REPAIR_FEE then "repair" elseif amount==COLLECTION_FEE then "collection" else "rent",amount))
    end
    return true
end

local function register(cab:string,row:any,spawned:boolean,waiver:boolean?):(boolean,string?)
    if U.model_of(cab)~=row.model then return false end
    if not M.registerHubRental({entity=cab,status="ready",done=true,waiver=waiver}) then return false end
    local r:any=rental
    r.name,r.spawned,r.rawModel=row.name,spawned,row.model
    -- registerHubRental just validated the kit on this handle and model.
    if r.model~=string.lower(row.model) or not giveKeys(r,false,true) then
        restoreKeys(r)
        rental=nil
        return false
    end
    -- A remote request is free. Only a verified, unlocked vehicle can
    -- become a paid reservation. Never try an alternate after a bank call.
    r.started=false
    r.revision=Profiles.revision(r.driver)
    if not debit(r,r.rate) then
        if restoreKeys(r)==false then Hub.pendingLock=r end
        rental=nil
        if r.uncertain then
            Hub.paymentLocked=true
            U.log("Rental checkout / debit unconfirmed, further reservations blocked")
            return false,paymentLocked
        end
        return false,"Rental payment failed. Check your balance."
    end
    r.prepaid,r.rentPaid=r.rate,r.rate
    if Hub.pendingLock and Hub.pendingLock.cab==cab then Hub.pendingLock=nil end
    -- Only a verified, non-mission yard vehicle may be claimed at checkout.
    if not spawned then
        local read,mission=U.call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",cab)
        if read and mission==false then
            r.claimed=claimReturnEntity(cab)
        end
    end
    clearRoute("hub")
    r.epoch=Profiles.epoch
    r.untilAt=U.clock+120
    Hub.mark=true
    require("rydeme/locations/marks").second(U.position(cab),require("rydeme/locations/marks").NAME_CAB)
    U.log("Rental issued / "..row.name.." / "..row.model)
    receipt("RydeTaxi rental",r.rate,"First 30 minutes paid. Refund before pickup.")
    message("Get in the marked "..row.name.." within two minutes.")
    closeHub()
    return true
end

-- A prepared cab occupies the only bay at a satellite office. Keep its
-- original handle until we can verify disposal, never search by location.
local function retirePrepared(cab:string)
    Hub.returns=Hub.returns or {}
    Hub.returns[cab]={cab=cab,model=Fleet[1].model,spawned=true,cancelled=true,
        deadline=U.clock,stopAt=U.clock+5}
end

local function pollSpawn(dt:number,allowed:boolean)
    local t=Hub.task
    if not t then return false end
    if not allowed or Hub.epoch~=Profiles.epoch then Hub.abandon=true end
    if not t.done then t:poll(dt) end
    if not t.done then return true end
    local c=t.entity
    if c and U.exists(c) and U.model_of(c)==Fleet[1].model then
        if not Hub.abandon and Hub.spawnModel==Fleet[1].model and not Hub.fitAt then
            -- VISE factory preset by hash. Only the newly tracked entity is modified.
            local ok=U.call("0x6641A3E95C5A9BCF","h,u32->",c,0x1E3584FF)
            if ok then Hub.fitAt=U.clock+1 return true end
        elseif not Hub.abandon and U.clock<Hub.fitAt then return true
        elseif not Hub.abandon and Hub.spawnModel==Fleet[1].model then
            local ok,drive=U.call("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b->b",c,false)
            if ok and drive then
                local issued,why=register(c,Fleet[1],true,Hub.spawnCover)
                if issued then Hub.task=nil return true end
                if why then
                    retirePrepared(c)
                    Hub.task=nil
                    message(why)
                    return true
                end
            end
        end
        retirePrepared(c)
    end
    Hub.task=nil
    message("Reservation cancelled. You were not charged.")
    return true
end

local function releaseLease(r:any)
    clearRoute()
    if restoreKeys(r)==false then Hub.pendingLock=r end
    unmark()
    if r.spawned and not r.started and not r.entered and r.rawModel==Fleet[1].model then
        retirePrepared(r.cab)
    elseif (r.spawned or r.claimed) and U.model_of(r.cab)==r.rawModel then
        handback(r.cab)
    end
    rental=nil
    closeHub()
end

-- The credit belongs to the original profile and save, independently of
-- whether the taxi still exists. Release the vehicle even on a failed credit.
local function refund(r:any,reason:string):string
    if not r or r.started or r.driver~=Profiles.id or r.prepaid~=r.rate or r.paying
        or (r~=rental and r~=Hub.refund) then return "Reservation no longer available" end
    if r.uncertain then return paymentLocked end
    local amount=r.prepaid
    if r==rental then
        r.paying=true
        Hub.refund=r
        releaseLease(r)
        r.paying=false
    end
    if not transfer(r,amount) then
        if r.uncertain then
            Hub.paymentLocked=true
            U.log("Rental refund unconfirmed / do not retry")
            return paymentLocked
        end
        U.log("Rental refund pending / original driver and save required")
        return "Refund pending. Retry in Rentals."
    end
    r.prepaid,Hub.refund=nil,nil
    local result=if Profiles.dev() then "Simulated refund." else "$"..amount.." refunded."
    U.log("Rental reservation / "..reason.." "..result)
    require("rydeme/notifications/journal").message("RydeTaxi refund",reason.." "..result)
    return reason.." "..result
end

local function unavailable(r:any)
    if r.started then
        releaseLease(r)
        message("Rental ended. Your taxi is no longer available.")
    else
        message(refund(r,"Taxi unavailable."))
    end
end

-- Local UAT only. A test changes this lease's next bill, never the debit path.
function M.billingTest(mode:number):string
    local r=rental
    if not r or not r.started or r.driver~=Profiles.id or r.verifying or r.exiting or r.bill>0 or r.uncertain or r.paying then
        return "Billing test unavailable"
    end
    if mode==1 then
        r.testSeconds=nil
        return "Standard timer restored"
    elseif mode==2 then
        r.testSeconds=60
        return "Next bill in 60 seconds at the wheel"
    elseif mode==3 then
        r.testSeconds=nil
        r.seconds,r.bill=0,r.rate
        return M.autoPay()
    end
    return "Choose a billing test"
end

function M.rentalTime(dt:number,driving:boolean):boolean
    local r:any=rental
    if not r or not r.started or r.driver~=Profiles.id or r.bill>0 or not driving or dt<=0 or dt>=1.5 then return false end
    r.seconds+=dt
    if r.testSeconds then
        r.testSeconds-=dt
        if r.testSeconds>0 and r.seconds<Hub.period then return false end
        r.testSeconds=nil
        r.seconds=0
    else
        if r.seconds<Hub.period then return false end
        r.seconds-=Hub.period
    end
    r.bill=r.rate
    M.autoPay()
    return true
end

function M.payRental():boolean
    local r:any=rental
    if not r or r.paying or r.driver~=Profiles.id or r.bill~=r.rate or not fitted(r) or not debit(r,r.rate) then return false end
    r.bill=0
    r.rentPaid=(r.rentPaid or 0)+r.rate
    receipt("RydeTaxi rental",r.rate,"Next charge in 30 minutes at the wheel.")
    return true
end
function M.autoPay():string
    local paid=M.payRental()
    local text=if paid then (if Profiles.dev() then "Rental payment simulated." else "$"..rental.rate.." rental fee paid automatically.")
        elseif rental and rental.uncertain then "Check your balance. Payment status unknown."
        else "Rental payment failed. Stop to retry."
    if not paid then message(text) end
    return text
end
-- The return bay doubles as the VCIA workshop. Other service points are
-- the same garages shown by the existing service finder.
local function repairPoint(r:any,at:any)
    local _,bay=require("rydeme/dispatch/context").nearestTaxiHub(at)
    if not at then return bay end
    if not r.garageAt or U.clock>=r.garageAt or U.distance(at,r.garageFrom)>20 then
        local found=require("rydeme/economy/services").nearest(at).Repair
        r.garage,r.garageFrom,r.garageAt=if found then found.point else nil,at,U.clock+1
    end
    if r.garage and U.distance(at,r.garage)<U.distance(at,bay) then return r.garage end
    return bay
end
local function atWorkshop(r:any):boolean
    local pos=U.position(r.cab)
    if not pos then return false end
    local p=repairPoint(r,pos)
    return math.abs(pos.z-p.z)<=2 and (pos.x-p.x)^2+(pos.y-p.y)^2<=8^2 and U.speed(r.cab)<0.5
end
local function finishRepair(r:any)
    local v=r.verifying
    local charged=false
    if v then
        local now=rentalHealth(r.cab)
        if not now or now<RENTAL_MIN_HEALTH then
            if U.clock<v.untilAt then return end
            r.verifying=nil
            if v.automatic then r.autoRepair=false end
            message("Repair not confirmed. No rental fee taken.")
            return
        end
        r.verifying=nil
        if v.before then
            local read,after=U.call("VISE::_ADD_CASH","u32,i64->i64",0x545AA73A,0)
            if not read or after~=v.before then
                if v.price>0 and read and after==v.before-v.price then
                    charged=true
                    U.log("Rental repair already deducted by workshop / $"..v.price)
                else
                    r.uncertain=true
                    message("Check your balance. Repair payment unclear.") return
                end
            end
        end
        r.invoice,r.invoiceAmount=true,v.price
    end
    local price=r.invoiceAmount or REPAIR_FEE
    if M.settleRepair(r.cab,function(n) return n==0 or charged or debit(r,n) end) then
        r.repairPaid=(r.repairPaid or 0)+price
        receipt("RydeTaxi repair",price,if price==0 then "Covered by your collision waiver." else "Your taxi is ready for work.")
    else message("Check your balance before retrying payment.") end
end
function M.toggleAutoRepair():string
    local r=rental
    if not r or not r.started or r.driver~=Profiles.id or r.exiting or r.verifying or r.uncertain or r.paying or r.bill>0 then
        return "Auto Repair unavailable."
    end
    r.autoRepair=not r.autoRepair
    r.parkedSince=nil
    return if r.autoRepair then "On for this rental. Park offline to repair." else "Auto Repair off."
end

local function repairTaxi(r:any,automatic:boolean?)
    if r.verifying or r.repairing or r.settling or r.paying or r.uncertain or (not automatic and not atWorkshop(r)) or M.repairDue(r.cab)==0 then return end
    local body=rentalHealth(r.cab)
    if not body then message("Cannot check taxi damage.") return end
    local price=repairPrice(r,body)
    if automatic and price>0 then price=AUTO_FEE end
    if not automatic and price~=r.quote then message("Repair quote changed.") return end
    if not fitted(r) then message("Unable to verify rental.") return end
    local bank=0x545AA73A
    local before=nil
    if not Profiles.dev() then
        local ok,n=U.call("VISE::_ADD_CASH","u32,i64->i64",bank,0)
        if not ok or type(n)~="number" or n<price or not Stats.current(r.generation) then
            message("Check your balance before repairing.") return
        end
        before=n
    end
    if body<RENTAL_MIN_HEALTH then
        r.repairing=true
        local ok,fixed=pcall(require("vise_helpers").repair_vehicle,r.cab)
        r.repairing=false
        if not ok or not fixed then message("Repair failed. Check your taxi.") return end
        -- VISE applies body health on the following physics frame.
        r.verifying={untilAt=U.clock+2,price=price,before=before,automatic=automatic}
    end
    finishRepair(r)
end
local function click(action:string,site:any,r:any,held:string?)
    local H=require("vise_helpers")
    if action=="Reserve" then
        if Hub.paymentLocked or Hub.refund then closeHub() message(if Hub.paymentLocked then paymentLocked else "Refund pending. Retry in Rentals.") return end
        if rental or Hub.task or not Fleet[Hub.index] then return end
        local item=Hub.stock[Hub.index]
        if item then
            for _,choice in {item,Hub.alternates[Hub.index]} do
                local pos=U.position(choice.cab)
                if choice.cab~=held and pos and U.distance(pos,site)<=56 and usable(choice.cab,Fleet[Hub.index].model,true) then
                    local issued,why=register(choice.cab,Fleet[Hub.index],false,Hub.cover)
                    if issued then return end
                    if why then closeHub() message(why) return end
                end
            end
        elseif Hub.index==1 then
            local x,y,z,heading=bay(site)
            if x then
                Hub.spawnCover=Hub.cover
                Hub.spawnModel=Fleet[Hub.index].model
                Hub.task=H.spawn_vehicle_tracked(Fleet[1].model,x,y,z,heading,8)
                Hub.fitAt,Hub.epoch,Hub.abandon=nil,Profiles.epoch,false
                if Hub.task then closeHub() message("Preparing Sojourn") return end
            elseif site.spawnOnly then
                closeHub()
                message("Pickup bay unavailable. Wait for it to clear and retry. No charge.")
                return
            end
        end
        closeHub()
        local reason=if item then "vehicle check or unlock failed" else Hub.reason[Hub.index] or "no matching parked taxi"
        U.log("Rental unavailable / "..Fleet[Hub.index].name.." / "..reason)
        message(Fleet[Hub.index].name.." is unavailable. You were not charged.")
        return
    end
    if r~=rental or not r then return end
    if action=="Pay bill" then
        if not M.payRental() then message(if r.uncertain then "Check your balance before paying again." else "Payment failed. Check your balance.") end
    elseif action=="Repair" then
        repairTaxi(r)
    elseif action=="Return" then
        if not r.started then
            message(M.cancelReservation())
        elseif not fitted(r) then message("Unable to verify rental.")
        elseif not r.settling and r.bill==0 and M.repairDue(r.cab)==0 and U.speed(r.cab)<0.5 then
            local ped=H.player_ped()
            local ok,driver=U.call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",r.cab,-1)
            if ok and ped and driver==ped and U.call("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",ped,r.cab,0,0,0,0,0) then
                r.exiting=U.clock+10
                message("Everyone must exit before the taxi can be returned.")
            else message("Unable to exit. Try returning the taxi again.") end
        else message("Stop the taxi before returning it") end
    end
    closeHub()
end
local function showMenu(rows:any,highlight:number)
    local ui=require("game_ui")
    if ui.is_menu_open() then closeHub() return end
    local token={}
    Hub.token=token
    local opened,why=ui.menu(rows,{highlight=highlight,on_select=function(i:number)
        if Hub.token==token then Hub.menu=false Hub.pick=i end
    end,on_cancel=function()
        if Hub.token==token then Hub.menu=false closeHub() end
    end})
    if not opened then
        U.log("Taxi desk list unavailable / "..tostring(why))
        closeHub()
        Hub.retry=U.clock+2
        return
    end
    Hub.menu=true
end
local function desk(action:string,site:any,r:any)
    local ui=require("game_ui")
    if not Hub.open then
        if Hub.prompt or U.clock<(Hub.retry or 0) or ui.is_menu_open() then return end
        local text=if not r then "Rent a taxi" elseif action=="Pay bill" then "Retry rental payment  $"..r.bill
            elseif action=="Repair" then "Repair taxi  $"..r.quote elseif r.started then "Return taxi" else "Cancel reservation"
        local token={}
        Hub.token=token
        local prompt,why=ui.group({heading="RydeTaxi",options={{text=text,on_select=function()
            if Hub.token==token then Hub.prompt=nil Hub.open=true end
        end}}})
        if prompt then Hub.prompt=prompt else
            Hub.retry=U.clock+2
            U.log("Taxi desk prompt unavailable / "..tostring(why))
        end
        return
    end
    if Hub.menu then return end
    if not r and not Hub.stock then Hub.stock=stock(site,Hub.lastCab) end
    if not r and #Hub.queue>0 then stockStep(site) return end
    local pick=Hub.pick
    Hub.pick=nil
    if pick then
        if Hub.confirm then
            if not r and (pick==1 or pick==2) then
                Hub.cover=pick==2
                click(action,site,r,Hub.lastCab)
            elseif r and pick==1 then click(action,site,r,Hub.lastCab) else closeHub() end
            return
        end
        if not r and pick==#Fleet+1 then
            Hub.stock=nil
            return
        end
        if r or pick<1 or pick>#Fleet or (pick~=1 and not Hub.stock[pick]) then closeHub() return end
        Hub.cover=false
        Hub.index=pick
        U.log("Desk rental selected / "..Fleet[pick].name.." / "..Fleet[pick].model)
        Hub.confirm=true
    end
    if not r and not Hub.confirm then
        local rows={}
        for i,row in Fleet do
            local item=Hub.stock[i]
            local details=if item then "  "..math.ceil(item.distance).." m" elseif i==1 then "  Prepare" else "  Unavailable"
            table.insert(rows,{text=row.name.."  $"..row.rate..details,enabled=item~=nil or i==1})
        end
        table.insert(rows,{text="Refresh yard availability",enabled=true})
        showMenu(rows,1)
        return
    end
    Hub.confirm=true
    local text=if not r then "Rent "..Fleet[Hub.index].name elseif action=="Pay bill" then "Pay bill  $"..r.bill
        elseif action=="Repair" then "Repair  $"..r.quote elseif r.started then "Return "..r.name else "Cancel reservation"
    local rows:any={text,"Back"}
    if not r then
        local price=Fleet[Hub.index].rate
        rows[1]="Pay $"..price.." now  /  "..Fleet[Hub.index].name
        rows[2]="Pay $"..M.coveredRate(price).." now  /  With waiver"
        rows[3]="Back"
        message("First 30 min prepaid. Cancel before pickup for refund. Waiver covers 50-84% health.")
    end
    if Profiles.dev() then message("Test mode. No money will be deducted.") end
    showMenu(rows,1)
end

-- The game owns projection and timing. Never write the player's waypoint.
local function returnObjective(bay:any?)
    Hub.lit=nil
    if not bay then
        if Hub.objective then
            local b=buffer.create(4)
            buffer.writei32(b,0,Hub.objective)
            U.call("MAP::REMOVE_BLIP","buf->",b)
            Hub.objective=nil
        end
        return
    end
    if not Hub.objective and U.clock>=(Hub.pinRetry or 0) then
        Hub.pinRetry=U.clock+2
        local ok,id=U.call("MAP::BLIP_ADD_FOR_COORDS","u32,v3->i32",0x1857A152,bay.x,bay.y,bay.z-0.91)
        if ok and type(id)=="number" and id~=0 then
            Hub.objective=id
            U.call("MAP::_BLIP_SET_TEXT_BY_HASH","i32,u32->",id,0x013C62B2)
        end
    end
    Hub.lit=bay
end

local attendant="0x6C7F0ABD02029174" -- Maria 02, a_f_x_aa_genpoprural_casual_xxl_low_00  vise-validate: model-hash
local function collectionSpot(pos:any)
    local peds=require("rydeme/passengers/peds")
    for _,dir in {{1,0},{-1,0},{0,1},{0,-1}} do
        local out=buffer.create(16)
        local ok,found=U.call("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",
            pos.x+dir[1]*14,pos.y+dir[2]*14,pos.z,true,out,13)
        if not ok or not found then continue end
        local x,y,z=buffer.readf32(out,0),buffer.readf32(out,4),buffer.readf32(out,8)
        local dist=(x-pos.x)^2+(y-pos.y)^2
        if not (dist>=8^2 and dist<=24^2 and math.abs(z-pos.z)<2.5) then continue end
        local read,road=U.call("PATH::IS_POINT_ON_ROAD","v3->b",x,y,z)
        if not read or road~=false then continue end
        local people,cars=peds.scan(x,y,z,2,1),peds.scan(x,y,z,3,2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM")
        if people.count==0 and cars.count==0 and not people.err and not cars.err then
            return {x=x,y=y,z=z+1,heading=math.atan2(x-pos.x,pos.y-y)}
        end
    end
end

local function collect(r:any)
    local H=require("vise_helpers")
    local a:any={cab=r.cab,model=r.rawModel,claimed=r.claimed,spawned=r.spawned,deadline=U.clock+30,wait=U.clock+4}
    Hub.returns=Hub.returns or {}
    Hub.returns[r.cab]=a
    r.spawned,r.claimed=false,false
    local context=require("rydeme/dispatch/context")
    local pos=U.position(r.cab)
    local office=context.nearestTaxiHub(pos)
    local spot=if office==context.rentalOffice then context.officeWorker elseif office.spawnOnly then context.gellhornWorker else {x=-1892.336,y=-589.555,z=3.151,heading=3.427}
    if r.remote then
        -- The last driven vehicle can reappear with a new handle when
        -- removed beside the player. Use the existing staffed handoff
        -- within walking distance. Never target a replacement by position.
        if not pos or math.abs(pos.z-spot.z)>2.5 or U.distance(pos,spot)>30 then
            spot=pos and collectionSpot(pos)
            if not spot then
                a.remote=true
                U.log("Taxi return / no safe collection pavement")
                return
            end
            a.distant=true
            U.log("Taxi return / distant collection attendant")
        else
            U.log("Taxi return / collection near attendant")
        end
        a.collectionPoint=pos
    end
    if a.distant or office==context.rentalOffice then
        -- The attendant crosses roughly 32 metres to reach the office bay.
        a.enterSeconds=40
        a.deadline+=20
    end
    a.workerSpot=spot
    if H.create_ped_tracked and H.create_result and H.create_release then
        local ok,id=pcall(H.create_ped_tracked,attendant,spot.x,spot.y,spot.z-1,spot.heading)
        if ok and type(id)=="number" and id>0 then a.id=id end
    end
    U.log("Taxi return / "..(if a.id then "attendant requested" else "looking for donor"))
end

local function nonPlayer(ped:string):boolean
    local player=require("vise_helpers").player_ped()
    local ok,isPlayer=U.call("PED::IS_PED_A_PLAYER","h->b",ped)
    return player~=nil and ped~=player and ok and isPlayer==false
end
local function releaseWorker(a:any)
    if a.ped and not a.donor and a.worker==attendant and U.exists(a.ped)
        and U.model_of(a.ped)==attendant and nonPlayer(a.ped) then
        U.call("ENTITY::SET_PED_AS_NO_LONGER_NEEDED","buf->",U.handle_buffer(a.ped))
    end
    a.ped=nil
end

local emptySeat=string.rep("\0",16)
local function consistentSeat(cab:string,index:number,expected:string):boolean
    local read,who=U.call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",cab,index)
    local checked,free=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",cab,index)
    return read and checked and who==expected and free==(expected==emptySeat)
end

-- Destructive cleanup needs positive, consistent evidence. A missing handle
-- is not the native empty handle. Re-read after any ownership changes.
local function returnClear(a:any,player:string,expected:string,kitVerified:boolean?):boolean
    local c=a.cab
    local H=require("vise_helpers")
    if not U.exists(c) or U.model_of(c)~=a.model or (not kitVerified and not Cabs.taxiFit(c,a.model))
        or H.player_ped()~=player or H.current_vehicle(player)==c or player==expected then return false end
    local counted,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",c,false,true)
    local capacity=Cabs.seats(c)
    if not counted or n~=0 or not capacity or capacity<1 or capacity%1~=0 then return false end
    for seat=0,capacity-1 do
        if not consistentSeat(c,seat,emptySeat) then return false end
    end
    -- Some layouts put their passenger seats beyond the ordinary range.
    for _,seat in Cabs.indices(c) do
        if seat>=capacity and not consistentSeat(c,seat,emptySeat) then return false end
    end
    return consistentSeat(c,-1,expected)
end

local function failedReturnClaim(a:any):boolean
    -- Never let stale checkout provenance authorize a later mission entity.
    a.claimed,a.spawned=false,false
    a.claimFailures=(a.claimFailures or 0)+1
    a.next=U.clock+1
    return false
end

local function stepReturn(a:any,stop:boolean):boolean
    local H=require("vise_helpers")
    local c=a.cab
    if a.cancelled and ((rental and rental.cab==c) or (Hub.task and Hub.task.entity==c)) then return true end
    local valid=U.exists(c) and U.model_of(c)==a.model
    if a.id then
        local ok,state,ped=pcall(H.create_result,a.id)
        if not stop and valid and (not ok or state==1) and U.clock<a.wait then return false end
        if ok and state==2 and type(ped)=="string" and #ped==16 and ped~=H.player_ped() then
            a.ped=ped
            a.worker=attendant
        end
        U.log("Taxi return / spawn result "..tostring(state))
        pcall(H.create_release,a.id)
        a.id=nil
    end
    if a.cancelled then
        -- No acquiring or reclaiming a vehicle on cancellation. Once this
        -- exact spawn loses ownership, leave it alone, even if the kit matches.
        if not valid or not missionOwned(c) then
            if a.deletes and not valid then U.log("Rental bay / prepared taxi removed") end
            return true
        end
        if stop or U.clock>=a.stopAt or (a.deletes or 0)>=3 then
            U.log("Rental bay / releasing unconfirmed prepared taxi")
            handback(c)
            return true
        end
        local player=H.player_ped()
        local speed=U.speed(c)
        if not player or player==emptySeat or type(speed)~="number" or not (speed>=0 and speed<0.25)
            or not returnClear(a,player,emptySeat) or not missionOwned(c) then return false end
        a.deletes=(a.deletes or 0)+1
        a.next=U.clock+1
        U.call("ENTITY::DELETE_ENTITY","buf->",U.handle_buffer(c))
        return false
    end
    if not stop and not valid and not a.deletes and U.clock<a.deadline+3 then return false end
    if stop or not valid then
        if a.deletes and not valid then U.log("Taxi return / removal verified") end
        releaseWorker(a)
        if valid and (a.spawned or a.claimed) then handback(c) end
        return true
    end
    local ok,driver=U.call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",c,-1)
    local read,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",c,false,true)
    local checked,free=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",c,-1)
    local player=H.player_ped()
    if not ok or not read or not checked or n~=0 or not player or player==emptySeat or H.current_vehicle(player)==c or driver==player then
        if U.clock>=a.deadline and not a.waitLogged then
            a.waitLogged=true
            U.log("Taxi return / waiting for safe occupancy check "..tostring(n))
        end
        return false
    end
    if a.ped and (not U.exists(a.ped) or U.model_of(a.ped)~=a.worker or a.ped==H.player_ped()) then
        a.ped,a.enter=nil,nil
    end
    -- Deleting the last driven taxi can cause a new vehicle to appear at
    -- pickup. Release a verified departing crew to ambient traffic instead.
    if a.collectionPoint and a.left and not a.stopping and not a.donor and a.worker==attendant
        and a.workerClaimed and (a.claimed or a.spawned) and free==false and driver==a.ped and driver then
        local there=U.position(c)
        -- Traffic can hold the driver near pickup past the boarding deadline.
        -- Keep the driving task intact instead of ordering an exit in the road.
        local timedOut=a.distant and U.clock>=a.deadline
        if there and (U.distance(there,a.collectionPoint)>40 or timedOut) and nonPlayer(driver)
            and missionOwned(driver) and missionOwned(c) and returnClear(a,player,driver) then
            U.call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",driver,false)
            releaseWorker(a)
            handback(c)
            U.log(if timedOut then "Taxi return / delayed collection released to traffic" else "Taxi return / departing collection released to traffic")
            return true
        end
    end
    if a.distant and a.left and a.ped and driver==a.ped then return false end
    if U.clock>=a.deadline and (a.remote or a.distant) and free==true and driver==emptySeat then
        -- Never force-delete a last driven remote taxi. Leave an uncollected
        -- empty vehicle to normal streaming if the attendant could not board.
        if not returnClear(a,player,emptySeat) then return false end
        releaseWorker(a)
        if (a.spawned or a.claimed) and missionOwned(c) then handback(c) end
        U.log("Taxi return / empty collection released to world")
        return true
    end
    if U.clock>=a.deadline then
        if free~=true or driver~=emptySeat then
            if free==false and a.ped and driver==a.ped and U.clock>=(a.leaveAt or 0) then
                if not nonPlayer(driver) or (not a.donor and (not a.workerClaimed or not missionOwned(driver))) then return false end
                -- Wander may ignore the exit request. Only retire our own
                -- spawned worker at distance. Check the empty cab next tick.
                if a.stopping and not a.donor and a.worker==attendant and a.left
                    and (a.claimed or a.spawned) and U.clock>=a.deadline+3 then
                    local here,there=U.position(player),U.position(c)
                    if here and there and U.distance(here,there)>65 and missionOwned(c)
                        and U.model_of(driver)==attendant and returnClear(a,player,driver) then
                        U.call("ENTITY::DELETE_ENTITY","buf->",U.handle_buffer(driver))
                        a.leaveAt=U.clock+3
                        U.log("Taxi return / retiring distant attendant")
                        return false
                    end
                end
                if not a.stopping then
                    a.stopping=true
                    U.call("PED::SET_PED_KEEP_TASK","h,b->",driver,false)
                    U.call("TASK::CLEAR_PED_TASKS","h,b->",driver,false)
                end
                U.call("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",driver,c,0,0,0,0,0)
                a.leaveAt=U.clock+3
                U.log("Taxi return / waiting for attendant exit")
            end
            return false
        end
        if not returnClear(a,player,emptySeat) then return false end
        if (a.claimFailures or 0)>=4 then
            -- A final clean occupancy check lets us release only the attendant.
            releaseWorker(a)
            U.log("Taxi return / ownership unconfirmed, leaving vehicle untouched")
            return true
        end
        local queried,mission=U.call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",c)
        if not queried or type(mission)~="boolean" then return failedReturnClaim(a) end
        if mission and not a.spawned and not a.claimed then
            U.log("Taxi return / protected mission vehicle, skipping removal")
            releaseWorker(a)
            return true
        end
        if (a.deletes or 0)>=4 then
            U.log("Taxi return / removal failed after four attempts")
            if a.claimed or a.spawned then handback(c) end
            return true
        end
        if not mission then
            a.next=U.clock+1
            a.claimed=claimReturnEntity(c)
            if not a.claimed then return failedReturnClaim(a) end
            if not returnClear(a,player,emptySeat) then return false end
        end
        releaseWorker(a)
        if not missionOwned(c) then return failedReturnClaim(a) end
        -- The kit was read in this same step, including after any claim.
        -- Still verify the handle, model, player and every seat after worker release.
        if not returnClear(a,player,emptySeat,true) then return false end
        a.claimFailures=0
        a.deletes=(a.deletes or 0)+1
        a.next=U.clock+1
        U.call("ENTITY::DELETE_ENTITY","buf->",U.handle_buffer(c))
        U.log("Taxi return / removal attempt "..a.deletes)
        return false
    end
    if a.remote or (a.distant and not a.ped) then return false end
    if a.ped and not a.donor and free and not a.left and a.enter and U.clock>=a.enter+(a.enterSeconds or 20)+2 then
        releaseWorker(a)
        a.enter=nil
        U.log("Taxi return / boarding stalled, trying donor")
    end
    if not a.distant and not a.ped and free and not a.left and U.clock>=(a.retry or 0) then
        a.retry=U.clock+2
        local Peds=require("rydeme/passengers/peds")
        local spot=a.workerSpot
        local p=Peds.passer_by(spot.x,spot.y,spot.z-1,35,false)
        if p and p~=H.player_ped() and Peds.ordinary(p,false) then
            a.ped,a.worker,a.donor=p,U.model_of(p),true
            U.log("Taxi return / nearby donor selected")
        end
    end
    local p=a.ped
    if p and not a.greeted and not a.left and driver~=p then
        local pos,here=U.position(p),U.position(player)
        if pos and here and math.abs(pos.z-here.z)<2 and U.distance(pos,here)<=6 then
            a.greeted=true
            local Voice=require("rydeme/passengers/voice")
            Voice.say(p,Voice.FARE_GREET,0,player,true)
        end
    end
    if p and driver==p and not a.left then
        U.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",c,2)
        U.call("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",c,true,true,false)
        U.call("TASK::TASK_VEHICLE_DRIVE_WANDER","h,h,f32,i32,b->",p,c,9.0,786603,false)
        U.call("PED::SET_PED_KEEP_TASK","h,b->",p,true)
        a.left=true
        U.log("Taxi return / attendant driving")
    elseif p and free and not a.enter and not a.left then
        if not a.donor then
            a.workerClaimed=claimReturnEntity(p)
            U.call("ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY","h,b->b",p,false)
            U.call("ENTITY::RESET_ENTITY_ALPHA","h->",p)
            U.call("ENTITY::SET_ENTITY_VISIBLE","h,b->",p,true)
            U.call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",p,true)
        end
        U.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",c,1)
        U.call("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h,b->",c,player,true)
        U.call("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h,b->",c,p,false)
        U.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",c,false)
        U.call("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",p,c,(a.enterSeconds or 20)*1000,-1,1.5,0)
        a.enter=U.clock
        U.log("Taxi return / boarding requested")
    end
    return false
end
local function collectTick(stop:boolean)
    if not Hub.returns then return end
    for c,a in Hub.returns do
        if stop or U.clock>=(a.next or 0) then
            a.next=U.clock+0.25
            if stepReturn(a,stop) then Hub.returns[c]=nil end
        end
    end
end

function M.hubUnload()
    clearRoute()
    if rental and not rental.started and not rental.entered and not rental.paying then
        M.cancelReservation()
    end
    returnObjective(nil)
    collectTick(true)
    closeHub()
    restoreKeys(rental)
    if rental and rental.claimed and U.model_of(rental.cab)==rental.rawModel then handback(rental.cab) end
    restoreKeys(Hub.pendingLock)
end

function M.requestRental(index:number,model:string,waiver:boolean?):string
    if Hub.paymentLocked then return paymentLocked end
    if not M.canReserve() then return "Rental already in progress" end
    if not Fleet[index] or Fleet[index].model~=model then return "Select the vehicle again" end
    closeHub()
    Hub.app={index=index,waiver=waiver==true,model=model,epoch=Profiles.epoch,driver=Profiles.id}
    U.log("Rental requested / "..Fleet[index].name.." / "..model)
    return "Go to the taxi yard. No counter visit needed."
end

function M.cancelRequest()
    if Hub.app then Hub.app=nil clearRoute("hub") closeHub() end
end

function M.cancelReservation():string
    if Hub.refund then return refund(Hub.refund,"Reservation cancelled.") end
    local r=rental
    if not r or r.driver~=Profiles.id or r.started or r.entered or r.paying then return "Reservation no longer available" end
    local H=require("vise_helpers")
    local ped=H.player_ped()
    if not ped or H.current_vehicle(ped)==r.cab then return "Already inside the taxi" end
    return refund(r,"Reservation cancelled.")
end

local function insideBay(pos:any):(boolean,any)
    local _,bay=require("rydeme/dispatch/context").nearestTaxiHub(pos)
    return pos~=nil and math.abs(pos.z-bay.z)<=1.6 and (pos.x-bay.x)^2+(pos.y-bay.y)^2<=8^2,bay
end

-- Confirm against this lease only. The game tick checks shift, seat and
-- mission state again before asking the driver to leave.
function M.requestCollection(confirm:boolean):string
    local r=rental
    if not r or not r.started or r.driver~=Profiles.id or r.exiting or r.collectRequested
        or r.uncertain or r.paying or r.settling or r.bill>0 then return "Collection unavailable" end
    local pos=U.position(r.cab)
    if not pos or not r.atWheel or U.speed(r.cab)>=0.5 then
        r.confirmUntil=nil
        return "Park your rental and stay in the driver's seat."
    end
    if insideBay(pos) then r.confirmUntil=nil return "Use the free return prompt in this bay." end
    if not fitted(r) then r.confirmUntil=nil return "Unable to verify rental." end
    local body=rentalHealth(r.cab)
    if not body or body<RENTAL_MIN_HEALTH or r.invoice then return "Repair your taxi first." end
    if not confirm or U.clock>=(r.confirmUntil or 0) then
        r.confirmUntil=U.clock+8
        return "Return here for $"..COLLECTION_FEE.."? Free at any hub."
    end
    r.collectRequested=U.clock+3
    r.confirmUntil=nil
    return "Close your phone for collection."
end

local function beginCollection(r:any,ped:string,offline:boolean,busy:boolean,driving:boolean)
    local untilAt=r.collectRequested
    r.collectRequested=nil
    local pos=U.position(r.cab)
    local body=rentalHealth(r.cab)
    local ok,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",r.cab,false,true)
    if not driving or not offline or busy or not ok or n~=0 or not pos or insideBay(pos)
        or U.clock>=untilAt or U.speed(r.cab)>=0.5 or not body or body<RENTAL_MIN_HEALTH
        or r.invoice or r.bill>0 or r.uncertain or r.paying or r.settling or not fitted(r) then
        message("Collection cancelled. Park offline with no passengers.") return
    end
    -- Traffic can arrive while the player confirms. Check immediately before
    -- leaving the driver's seat, including stopped vehicles in a queue.
    local nearby=require("rydeme/passengers/peds").scan(pos.x,pos.y,pos.z,6,2,"MISC::_GET_VEHICLE_FROM_INDEXED_ITEM")
    if nearby.err or nearby.count~=#nearby.handles or (nearby.size and nearby.size~=#nearby.handles) then
        message("Unable to check traffic. Park safely and try again.") return
    end
    for _,vehicle in nearby.handles do
        if vehicle~=r.cab then
            local checked,empty=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",vehicle,-1)
            if not checked or empty~=true then
                message("Traffic too close. Park away from traffic and try again.") return
            end
        end
    end
    if not Profiles.dev() then
        local read,balance=U.call("VISE::_ADD_CASH","u32,i64->i64",0x545AA73A,0)
        if not read or type(balance)~="number" or balance<COLLECTION_FEE or not Stats.current(r.generation) then
            message("Check your balance before collection.") return
        end
    end
    if U.call("TASK::TASK_LEAVE_VEHICLE","h,h,i32,u64,u64,u64,i32->",ped,r.cab,0,0,0,0,0) then
        r.remote,r.exiting=true,U.clock+10
        closeHub()
    else message("Unable to exit. No collection fee charged.") end
end

local function finishReturn(r:any,ped:string,cab:string?)
    if U.clock>=r.exiting then
        r.exiting,r.remote=nil,nil
        message("Park the taxi and try again.")
        return
    end
    if cab==r.cab or U.model_of(r.cab)~=r.rawModel then return end
    local ok,free=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",r.cab,-1)
    local read,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",r.cab,false,true)
    if not ok or not free or not read or n~=0 or U.speed(r.cab)>0.5 then return end
    local pos=U.position(r.cab)
    local body=rentalHealth(r.cab)
    if not pos or not body or r.bill>0 or r.settling or M.repairDue(r.cab)>0 or (not r.remote and not insideBay(pos)) or not fitted(r) then
        r.exiting,r.remote=nil,nil
        message("Return cancelled. Check the taxi and your bill.") return
    end
    if insideBay(pos) then r.remote=nil end
    U.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",r.cab,2)
    local verified,status=U.call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",r.cab)
    if not verified or status~=2 then return end
    local fee=if r.remote then COLLECTION_FEE else 0
    if fee>0 and not debit(r,fee) then
        r.exiting,r.remote=nil,nil
        giveKeys(r)
        message("Collection failed. Check your balance. Rental still active.")
        return
    end
    U.call("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED","h,h,b->",r.cab,ped,true)
    U.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",r.cab,true)
    r.previousLock=nil
    collect(r)
    releaseLease(r)
    receipt(if fee>0 then "RydeTaxi collection" else "RydeTaxi return",fee,"Rental $"..(r.rentPaid or 0)..". Repairs $"..(r.repairPaid or 0)..".")
    message("Your taxi has been returned.")
end

local function hubTick(dt:number,offline:boolean,busy:boolean)
    if Hub.route and U.clock>=(Hub.routeCheck or 0) then
        Hub.routeCheck=U.clock+1
        matchingRoute()
    end
    if Hub.returns and dt>0 then collectTick(false) end
    if Hub.objective and (not rental or not rental.atWheel or rental.exiting or busy or rental.driver~=Profiles.id) then returnObjective(nil) end
    if Hub.pendingLock and U.clock>=(Hub.restoreAt or 0) then
        Hub.restoreAt=U.clock+1
        if restoreKeys(Hub.pendingLock)~=false then Hub.pendingLock=nil end
    end
    if dt<=0 or Hub.pendingLock then return end
    local H=require("vise_helpers")
    local context=require("rydeme/dispatch/context")
    if not context.taxiHub then return end
    local r:any=rental
    if not r and (Hub.refund or Hub.paymentLocked) then return end
    if not r and not Hub.app and not Hub.open and not Hub.prompt and not Hub.task and (not offline or U.clock<Hub.scanAt) then return end
    Hub.scanAt=U.clock+0.3
    local ped=H.player_ped()
    local at=if ped then U.position(ped) else nil
    if not at then closeHub() return end
    local site,returnBay=context.nearestTaxiHub(at)
    if Hub.app and Hub.app.index~=1 then site=context.taxiHub end
    local near=math.abs(site.z-at.z)<1.5 and U.distance(at,site)<=1.8
    local cab=H.current_vehicle(ped)
    if cab then Hub.lastCab=cab end
    local lot=if site.spawnOnly then site else context.taxiLot or site
    local inYard=math.abs(lot.z-at.z)<3 and U.distance(at,lot)<=64
    local req=Hub.app
    if req then
        if r or req.driver~=Profiles.id or req.epoch~=Profiles.epoch or not offline or busy
            or Fleet[req.index].model~=req.model then
            M.cancelRequest()
            message("Booking cancelled. Stay offline until pickup.")
            return
        end
        if not inYard or cab then
            if Hub.stock then closeHub() end
            return
        end
        if req.waitForClose then
            local phone=vise.gameui and vise.gameui.phone
            if phone and phone.is_open and phone.is_open() then return end
            req.waitForClose=false
            req.nextScan=U.clock+0.5
            req.retryUntil=U.clock+10
        end
        if req.nextScan and U.clock<req.nextScan then return end
        if not Hub.stock then Hub.stock=stock(lot,Hub.lastCab) end
        if #Hub.queue>0 then stockStep(lot) return end
        if not Hub.stock[req.index] then
            -- Parked taxis can stream in after the phone closes.
            -- Re-check the same yard as the counter without bypassing mission protection.
            local reason=Hub.reason[req.index]
            if req.index~=1 then
                local phone=vise.gameui and vise.gameui.phone
                if not req.retryUntil and phone and phone.is_open and phone.is_open() then
                    req.waitForClose,req.retryRows=true,true
                    Hub.stock=nil
                    message("Close your phone to check the yard for "..Fleet[req.index].name..".")
                    return
                end
                if not req.retryRows then
                    U.log("Rental yard retry / "..Fleet[req.index].name.." / "..(reason or "not streamed"))
                end
                req.retryUntil=req.retryUntil or U.clock+10
                req.retryRows=true
            end
            if not req.nextScan or (req.retryUntil and U.clock<req.retryUntil) then
                req.nextScan=U.clock+1.5
                Hub.stock=nil
                return
            end
        end
        Hub.cover=req.waiver
        Hub.index=req.index
        Hub.app=nil
        click("Reserve",lot,nil,Hub.lastCab)
        return
    end
    if pollSpawn(dt,offline and not busy and inYard and not cab) then return end
    local driving=false
    if r then
        if not r.name then closeHub() return end
        if r.driver~=Profiles.id then
            r.atWheel=false
            unmark() closeHub()
            return
        end
        if not U.exists(r.cab) then unavailable(r) return end
        if r.verifying then
            if U.model_of(r.cab)==r.rawModel then finishRepair(r) end
            closeHub()
            return
        end
        if r.exiting then
            if r.remote and (not offline or busy) then r.remote,r.exiting=nil,nil return end
            finishReturn(r,ped,cab) return
        end
        if U.clock>=(r.verifyAt or 0) then
            r.verifyAt=U.clock+1
            local current=U.model_of(r.cab)
            local ok,dead=U.call("ENTITY::IS_ENTITY_DEAD","h->b",r.cab)
            if (current and current~=r.rawModel) or (ok and dead==true) then
                r.previousLock=nil
                U.log("Rental ended / destroyed or replaced taxi")
                unavailable(r)
                return
            end
            -- Keep cheap identity/liveness checks running. The kit native can
            -- cost 30+ ms, so verify at handoffs and actions.
            if not current then
                r.verifyAt=0
                closeHub() return
            end
        end
        if cab==r.cab then
            r.entered=true
            local ok,driver=U.call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",cab,-1)
            driving=ok and driver==ped
        end
        if driving and r.started and not busy and U.distance(at,returnBay)<=65 then returnObjective(returnBay) else returnObjective(nil) end
        if driving and not r.atWheel then
            if U.clock<(r.retryFitAt or 0) then return end
            if not fitted(r) then
                r.retryFitAt=U.clock+1
                closeHub()
                return
            end
            r.retryFitAt=nil
            -- Reapply at the handoff, including after the driver leaves and returns.
            U.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",r.cab,false)
            local read,running=U.call("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","h->b",r.cab)
            if read and running==false then
                U.call("VEHICLE::SET_VEHICLE_ENGINE_ON","h,b,b,b->",r.cab,true,true,false)
            end
            r.checkStart=U.clock+1
        elseif driving and r.checkStart and U.clock>=r.checkStart then
            r.checkStart=nil
            local ok,running=U.call("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING","h->b",r.cab)
            U.log("Rental ignition / "..r.name.." / running="..tostring(ok and running))
        end
        if driving and not r.atWheel then clearRoute("cab") end
        r.atWheel=driving
        -- Entering a free bay also invalidates a quote with the phone closed.
        if r.confirmUntil then
            local pos=U.position(r.cab)
            if not driving or U.clock>=r.confirmUntil or not pos or insideBay(pos) then r.confirmUntil=nil end
        end
        if not driving and U.clock>=(r.keysAt or 0) then
            r.keysAt=U.clock+1
            local ok,empty=U.call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",r.cab,-1)
            if ok and empty and not giveKeys(r,true) and not r.started then
                message(refund(r,"Unable to unlock taxi.")) return
            end
        end
        if not r.started then
            if driving then
                unmark()
                closeHub()
                r.started,r.prepaid=true,nil
                message("Next $"..r.rate.." payment in 30 minutes at the wheel.")
            elseif U.clock>=r.untilAt or not offline then
                message(refund(r,"Reservation expired."))
                return
            end
        else
            M.rentalTime(dt,driving)
            if r.collectRequested then beginCollection(r,ped,offline,busy,driving) return end
            if r.autoRepair and offline and driving and not busy and not r.invoice and r.bill==0
                and not r.uncertain and U.speed(r.cab)<0.1 then
                r.parkedSince=r.parkedSince or U.clock
            else r.parkedSince=nil end
        end
        if not driving and not (near and not r.started and not r.entered) then closeHub() return end
        near=math.abs(site.z-at.z)<2.8 and U.distance(at,site)<=64
    elseif not near or cab or not offline then closeHub() return end
    if r and r.started and r.bill==0 and not offline then
        if Hub.open or Hub.prompt then closeHub() end
        return
    end
    if busy or U.speed(ped)>0.5 or (vise.gameui and vise.gameui.phone and vise.gameui.phone.is_open and vise.gameui.phone.is_open()) then
        closeHub() return
    end
    -- Keep driving time frame-accurate. Poll idle desk actions at 5 Hz.
    if r and r.started and not Hub.open and not Hub.prompt then
        if U.clock<(r.deskAt or 0) then return end
        r.deskAt=U.clock+0.2
    end
    local repair=r and r.started and r.bill==0 and offline and M.repairDue(r.cab)>0
    if repair then
        if r.parkedSince and U.clock-r.parkedSince>=2 and not r.invoice then
            local ok,n=U.call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h,b,b->i32",r.cab,false,true)
            if ok and n==0 then
                closeHub()
                r.parkedSince=nil
                repairTaxi(r,true)
                -- Do not loop failed repairs or payments. Invoices retain their original price.
                if not r.verifying and (r.invoice or r.due) then r.autoRepair=false end
                return
            end
        end
        if not atWorkshop(r) or r.uncertain then closeHub() return end
        local body=rentalHealth(r.cab)
        local quote=repairPrice(r,body)
        if r.quote~=quote then closeHub() r.quote=quote end
    elseif r and r.bill==0 and not (near and offline) then closeHub() return end
    if r and r.started and r.bill==0 and not repair then
        local pos=U.position(r.cab)
        if not insideBay(pos) or U.speed(r.cab)>=0.5 then
            closeHub()
            return
        end
        if not Hub.prompt and not Hub.open and U.clock>=(Hub.returnHint or 0) then
            Hub.returnHint=U.clock+10
            message("Select Return taxi to get out and hand back the keys.")
        end
    end
    local action=if not r then "Reserve" elseif r.bill>0 then "Pay bill" elseif repair then "Repair" else "Return"
    if Hub.action~=action then closeHub() Hub.action=action end
    desk(action,lot,r)
end

-- Expose display data only. Vehicle handles and payment authority stay with the lease.
function M.hubTick(dt:number,offline:boolean,busy:boolean)
    -- Batch stable driving checks, retaining elapsed billing time and per-frame lighting.
    local r=rental
    local stable=r and r.atWheel and r.started and not r.exiting and not Hub.open and not Hub.prompt and not busy
    if Hub.lit and stable then
        U.call("GRAPHICS::DRAW_LIGHT_WITH_RANGE","v3,i32,i32,i32,f32,f32->",Hub.lit.x,Hub.lit.y,Hub.lit.z-0.51,255,190,20,2.0,5.0)
    end
    if stable and dt>0 and dt<0.1 and U.clock<(r.pollAt or 0) then
        r.elapsed=(r.elapsed or 0)+dt
        return
    end
    if r then
        dt+=r.elapsed or 0
        r.elapsed=0
        r.pollAt=U.clock+0.08
    end
    local start=vise.time.clock()
    hubTick(dt,offline,busy)
    local ms=(vise.time.clock()-start)*1000
    if ms>=5 and U.clock>=(Hub.nextPerf or 0) then
        Hub.nextPerf=U.clock+2
        U.log(string.format("Rental tick %.1f ms, lease=%s, stock=%s",ms,tostring(rental~=nil),tostring(Hub.stock~=nil)))
    end
end

function M.rentalSummary():any
    local r=rental
    local context=require("rydeme/dispatch/context")
    local ped=require("vise_helpers").player_ped()
    local office=context.nearestTaxiHub(if ped then U.position(ped) else nil)
    if Hub.app and Hub.app.index~=1 then office=context.taxiHub end
    local spec:any={fleet=Fleet,service="RydeTaxi",location=office.label,destination=office,
        rate=if r then r.rate elseif Hub.app then Fleet[Hub.app.index].rate else Fleet[1].rate,minutes=Hub.period/60,minimum=RENTAL_MIN_HEALTH,repair=REPAIR_FEE}
    if Hub.refund then
        local due=Hub.refund
        if due.driver~=Profiles.id then spec.otherDriver=true return spec end
        spec.refundPending,spec.uncertain,spec.canCancel=due.prepaid,due.uncertain,not due.uncertain
        spec.vehicle,spec.rate,spec.remaining,spec.bill=due.name,due.rate,0,0
        return spec
    end
    if Hub.paymentLocked then spec.uncertain=true end
    if Hub.app or Hub.task then
        spec.waiver=if Hub.app then Hub.app.waiver else Hub.spawnCover
        if spec.waiver then spec.rate=M.coveredRate(spec.rate) end
        spec.location=if office.spawnOnly then office.label else "VCIA taxi yard"
        spec.pending=if Hub.app then Fleet[Hub.app.index].name else Fleet[1].name
        spec.preparing=Hub.task~=nil
        spec.waitForClose=Hub.app and Hub.app.waitForClose
        spec.destination=if office.spawnOnly then office else context.taxiLot or spec.destination
    end
    if r and r.driver~=Profiles.id then spec.otherDriver=true end
    if not r or not r.name or r.driver~=Profiles.id then return spec end
    if not r.started then
        spec.destination=U.position(r.cab) or spec.destination
        spec.location="marked taxi"
    end
    spec.waiver=r.waiver
    spec.vehicle=r.name
    spec.reserved=not r.started
    spec.canCancel=not r.started and not r.entered
    spec.canTest=r.started and not r.verifying and not r.exiting and r.bill==0 and not r.uncertain
    spec.autoRepair=r.autoRepair==true
    spec.autoFee=AUTO_FEE
    spec.fast=r.testSeconds~=nil
    spec.remaining=math.max(0,math.ceil(if r.started then math.min(r.testSeconds or Hub.period,Hub.period-r.seconds) else r.untilAt-U.clock))
    spec.bill=r.bill
    spec.uncertain=r.uncertain
    if U.clock>=(r.bodyAt or 0) then
        r.bodyAt=U.clock+1
        local body=rentalHealth(r.cab)
        r.lastBody=body
    end
    spec.body=r.lastBody
    spec.repair=repairPrice(r,spec.body)
    if r.autoRepair and not r.invoice and spec.repair>0 then spec.repair=AUTO_FEE end
    spec.due=r.invoice or (spec.body and spec.body<spec.minimum) or (not spec.body and r.due)
    if r.started and not r.atWheel then
        spec.destination=U.position(r.cab) or spec.destination
        spec.location="rented taxi"
        spec.locate=true
    elseif r.started and spec.due then
        local hub,bay=context.nearestTaxiHub(U.position(r.cab))
        spec.destination=bay
        spec.location=hub.label
    elseif r.started then
        local pos=U.position(r.cab)
        local free,target=insideBay(pos)
        if spec.canTest and pos then
            spec.inReturnBay=free
            if not free then spec.collectionFee=COLLECTION_FEE end
        end
        spec.destination=target
        spec.location="return bay"
    end
    if not spec.collectionFee then r.confirmUntil=nil end
    spec.confirmCollection=U.clock<(r.confirmUntil or 0)
    return spec
end

function M.routeRental(index:number):string
    local q=M.rentalSummary()
    local p,location=q.destination,q.location
    -- Only VCIA stocks the other four models. The nearest satellite
    -- office can prepare a Sojourn, but cannot fulfill those requests.
    if not q.vehicle and not q.pending and Fleet[index] and index~=1 then
        local context=require("rydeme/dispatch/context")
        p,location=context.taxiLot or context.taxiHub,"VCIA taxi yard"
    end
    if not p then return "Hub unavailable" end
    clearRoute()
    local ok,active=U.call("MAP::IS_WAYPOINT_ACTIVE","->b")
    if not ok or active~=false then return if active then "Clear your current waypoint first" else "Map unavailable" end
    local set,result=U.call("HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",p.x,p.y,p.z,0)
    local read,x,y,z=U.call("MAP::_GET_WAYPOINT_COORDS","->v3")
    if not set or result==false or not read or type(x)~="number" or type(y)~="number" or type(z)~="number"
        or math.abs(x-p.x)>0.05 or math.abs(y-p.y)>0.05 or math.abs(z-p.z)>0.05 then
        return "Check the hub pin on your map"
    end
    local kind=if q.reserved or q.locate then "cab" elseif q.due then "repair" elseif q.vehicle then "return" else "hub"
    Hub.route={x=x,y=y,z=z,kind=kind}
    return "Route set to "..location
end

function M.classify(v: any): any
    local disabled=slots[Profiles.id]
    local key = "0x" .. string.upper(string.gsub(tostring(v.model), "^0[xX]", ""))
    local record = DB[key]
    local rank = if record then record.rank elseif v.bike then "Moto" else "Economy"
    local level = levels[rank] or 0
    local reason = v.reason or Condition.restrict(v.condition,if v.bike then "Moto" else "Economy")
    if not reason then
        if v.class == 13 or rank == "Blocked" or (not record and not v.bike and not road[v.class]) then
            reason = "Unsupported vehicle"
        elseif v.bike ~= (rank == "Moto") or (not v.bike and level == 0) then
            reason = "Model type mismatch"
        elseif not v.bike and v.doors < 2 then reason = "No passenger door"
        elseif v.free < 1 then reason = "No accessible free seat" end
    end
    local result: any = { name = displayName(v,key),
        model = v.model, usable = v.usable, rank = "Unavailable", reason = reason, rows = {}, enabled = {} }
    for i, item in Config.services do
        local name = item.name
        local why = reason
        if not why then
            -- XL is the approved larger SUV/MPV class, not a larger passenger load.
            -- All non-base car tiers retain three usable passenger positions.
            if not v.bike and name~="Moto" and name~="Economy" and name~="Saver" then
                if v.doors<=4 then why="Rear passenger doors required"
                elseif v.usable < 3 then why="Needs 3 passenger seats" end
            end
            why=why or modelGate(name,record,v.bike,level)
        end
        why = why or Condition.restrict(v.condition,name) or Pref.lock(name,Stats.now)
        if not why and (not (item.rate > 0) or item.rate > 100) then why = "Invalid rate" end
        -- Economy already admits every Comfort model. Keep one draw and one
        -- preference, enabled if either of the two R3 choices was enabled.
        local off = disabled[name] and (name~="Economy" or disabled.Comfort)
        local row = { name = name, rate = item.rate, why = why, on = not why and not off }
        result.rows[i] = row
        if not why then result.rank = name end
        if row.on then table.insert(result.enabled, row) end
    end
    if Profiles.dev() or key~=Vans.model then
        local why=if Profiles.dev() then "Use RydeVans only in Developer" else "Drive a Vapid Shuttle"
        table.insert(result.rows,{name="RydeVans",rate=1,on=false,why=why})
    else
        local selected=Vans.commercial(key)
        local gate=reason or Pref.lock("Economy",Stats.now)
        if not Pref.values.group then gate=gate or "Enable Group in Booking preferences" end
        if not selected and not v.shuttleReady then gate=gate or "Five accessible free seats required" end
        if selected then
            -- Dedicated Shuttle dispatch. Do not change any saved standard choices.
            for _,row in result.rows do
                row.on=false
                row.why=row.why or "Turn off RydeVans for standard rides"
            end
            result.enabled={}
            if v.van~=Vans.vehicle(key) or v.free<5 or v.usable<5 then
                gate=gate or "Five accessible free seats required"
            end
            result.reason,result.rank=gate,"RydeVans"
        end
        local row={name="RydeVans",rate=1,on=selected,why=gate}
        table.insert(result.rows,row)
        if selected and not gate then table.insert(result.enabled,row) end
        if selected then return result end
    end
    -- Dedicated dispatch is an explicit profile preference on a fitted taxi.
    -- Do not rewrite any ordinary service flags when entering or leaving it.
    if v.taxiFit==true then
        local selected=disabled.RydeTaxi==false or v.hubRental==true
        local gate=reason or v.rentalGate or Pref.lock("Economy",Stats.now)
        if selected then
            for _,row in result.rows do
                row.on=false
                row.why=row.why or "Turn off RydeTaxi for standard rides"
            end
            result.enabled={}
            result.reason,result.rank,result.taxi=gate,"RydeTaxi",true
        end
        local row={name="RydeTaxi",rate=1,on=selected,why=gate}
        table.insert(result.rows,row)
        if selected then
            if not gate then table.insert(result.enabled,row) end
            return result
        end
    end
    if #result.enabled == 0 and not reason then
        result.reason = if result.rank=="Saver" then "Enable RydeLite in Ride Types" else "Check Ride Types"
    end
    return result
end

-- Keep initial seat geometry while a rider occupies a seat.
local snapshot: any = nil
local function band(percent: number): string
    snapshot.condition = percent
    local profile = M.classify(snapshot)
    if profile.rank == "Unavailable" then return "Repair required" end
    return "Up to " .. Config.rideName(profile.rank)
end

function M.monitor(cab: string?)
    if not cab then
        snapshot=nil
        Condition.watch(nil,band)
        return
    end
    if not snapshot or snapshot.cab~=cab then
        snapshot=Cabs.inspect(cab,true)
        snapshot.cab=cab
    end
    Condition.watch(cab,band)
end

-- Avoid writing the identical unavailable vehicle every dispatch tick.
local lastVehicle,lastLogged="",-60
function M.check(cab: string, quiet: boolean?, passive:boolean?): any
    local v: any = Cabs.inspect(cab,passive)
    local condition,body,engine=Condition.inspect(cab)
    v.condition=condition
    v.hubRental=rental~=nil and rental.cab==cab and rental.name~=nil
    if v.hubRental and (not v.taxiFit or v.model~=rental.rawModel) then
        v.reason=v.reason or "Unable to verify rental."
    end
    if v.taxiFit then v.rentalGate=M.rentalGate(cab,v.model,if body and engine then condition else nil) end
    local profile = M.classify(v)
    profile.rentalGate=v.rentalGate
    if Vans.enabled() then
        local reason=v.reason or Condition.restrict(v.condition,"Economy")
        local spec=Vans.vehicle(v.model)
        if not spec then reason="Drive a Vapid Shuttle"
        elseif v.van~=spec or v.free<#spec.ids then reason="Five accessible free seats required" end
        -- Keep the simulated quote at the standard base rate. No player service is added.
        local row={name="RydeVans",rate=1,why=reason,on=not reason}
        profile.reason,profile.rank,profile.taxi=reason,"RydeVans",nil
        profile.rows,profile.enabled={row},if reason then {} else {row}
    end
    if quiet then return profile end
    local detail=string.format("vehicle %s %s class=%s doors=%s usable=%s free=%s tier=%s enabled=%d %s",
        tostring(v.model), profile.name, tostring(v.class), tostring(v.doors), tostring(v.usable),
        tostring(v.free), profile.rank, #profile.enabled, profile.reason or "")
    if detail~=lastVehicle or U.clock<lastLogged or U.clock-lastLogged>=60 then
        U.log(detail)
        lastVehicle,lastLogged=detail,U.clock
    end
    return profile
end

function M.toggle(row: any):boolean
    if row == nil or (row.why and not ((row.name=="RydeVans" or row.name=="RydeTaxi") and row.on)) then return false end
    local flags=table.clone(slots[Profiles.id])
    flags[row.name]=row.on
    if row.name=="Economy" then flags.Comfort=row.on end
    return save(Profiles.id,flags)
end

local weights: {[string]:number} = {Moto=100,Saver=30,Economy=35,["Economy XL"]=15,
    Premium=12,["Premium XL"]=5,Executive=3}
local function weighted(enabled:any):any
    local total=0
    for _,v in enabled do total+=weights[v.name] or 1 end
    local roll=math.random()*total
    for _,v in enabled do
        roll-=weights[v.name] or 1
        if roll<0 then return v end
    end
    return enabled[#enabled]
end

function M.premiumOnly(profile:any):boolean
    for _,v in profile.enabled do
        if v.name~="Premium" and v.name~="Premium XL" and v.name~="Executive" then return false end
    end
    return #profile.enabled>0
end

function M.choose(profile: any): any
    if #profile.enabled == 0 then return nil end
    if Vans.active(profile.model) then
        local row=profile.enabled[1]
        if row.name~="RydeVans" then return nil end
        return table.freeze({name=row.name,rate=row.rate,model=profile.model})
    end
    local forced=Profiles.value(4)
    if forced and forced~="Any" then
        for _,v in profile.enabled do
            if v.name==forced then return table.freeze({name=v.name,rate=v.rate,model=profile.model}) end
        end
        U.log("Test service unavailable")
        return nil
    end
    local enabled=profile.enabled
    local kind=Profiles.booking()
    if kind=="Group" or kind=="Shared" then
        local options={}
        for _,v in enabled do
            local w=Config.groups.weights[v.name]
            if w and w[if kind=="Group" then 2 else 3]>0 then table.insert(options,v) end
        end
        if #options==0 then return nil end
        enabled=options
    end
    local row = weighted(enabled)
    -- One extra draw from enabled services only. Never change a quoted fare.
    if #enabled>1 and Career.platinum(Stats.now) then
        local alternate=weighted(enabled)
        if alternate.rate>row.rate then row=alternate end
    end
    return table.freeze({ name = row.name, rate = row.rate, model = profile.model })
end

function M.quoteFailure(cab: string, quote: any, current: any?, displayed:boolean?): string?
    local profile = current or M.check(cab,true)
    if not quote then return "quote_missing" end
    if profile.model ~= quote.model then
        return if profile.model == nil then "vehicle_data_unavailable" else "vehicle_model_changed"
    end
    if quote.name=="RydeVans" and not Vans.active(profile.model) then return "vans_inactive" end
    if quote.name=="RydeTaxi" and not profile.taxi then return "taxi_inactive" end
    -- Displayed offers retain their service through preference changes.
    local rows=if displayed then profile.rows else profile.enabled
    local reason="service_missing"
    for _, row in rows do
        if row.name == quote.name then
            if not row.why and row.rate == quote.rate then return nil end
            reason=if row.why then "service_restricted detail="..tostring(row.why) else "rate_changed"
        end
    end
    return reason
end

function M.valid(cab: string, quote: any, current: any?, displayed:boolean?): boolean
    return M.quoteFailure(cab,quote,current,displayed) == nil
end
return M
