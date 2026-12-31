-- Simulate a present save API returning no generation from startup.
require("rydeme/core/config").groups.enabled=false
open() selectRow() close()
local function waitCard()
    for i=1,900 do
        frame()
        local c=Offer.peek()
        if c and c.up and c.shortcuts then frame() return c end
    end
    error("no displayed offer "..table.concat(logs,"\n"))
end
local function reply(action,source,inject)
    local c=waitCard()
    table.clear(logs)
    if inject then inject() end
    if source=="phone" then Offer.respond(c,action)
    else buttons[if action=="accept" then 1 else 2]=true end
    frame()
    table.clear(buttons)
    return table.concat(logs,"\n")
end
local function withdrawn(action,source,reason,inject)
    local trace=reply(action,source,inject)
    local diagnostic="offer validation failed action="..action.." streak=0 reason="..reason
    check(trace:find(diagnostic,1,true),diagnostic.." missing in "..trace)
    check(not trace:find("private",1,true),"save payload/error redacted")
    print(trace:match("offer validation failed[^\n]+"))
    check(trace:find("booking withdraw",1,true) and trace:find("source="..source,1,true),"withdraw via "..source)
    check(trace:find("stale offer skipped",1,true),"stale message")
    local q=require("rydeme/notifications/journal").queue
    check(q[#q].title=="Booking unavailable","unavailable notification")
    check(not Ride.on_ride() and not Offer.pending() and Stats.now.declined==0,"no ride or decline penalty")
end
local missing="save_generation_invalid type=nil expected=nil cached=nil"
withdrawn("decline","HUD",missing)
withdrawn("accept","phone",missing)
local saveRead=vise.gameui.save_get
vise.gameui.save_get=nil
check(Stats.current(nil),"absent API with no cached generation behaves differently")
vise.gameui.save_get=saveRead
withdrawn("accept","HUD","save_generation_invalid type=boolean",function() gen=false end)
gen=nil
withdrawn("decline","phone","cached_generation_changed expected=nil cached=1",function() gen=1 end)
check(Stats.current(1),"stable numeric generation")
status="not_read"
check(Stats.current(1),"read status alone does not invalidate generation")
status=nil

-- Inject a fault after polling, during the reply, without changing the world.
local function duringReply(read)
    local original=Stats.generationFailure
    Stats.generationFailure=function(expected)
        Stats.generationFailure=original
        local calls=0
        vise.gameui.save_get=function(...)
            calls+=1
            return read(...)
        end
        local reason=original(expected)
        vise.gameui.save_get=saveRead
        check(calls==1,"one save read, no diagnostic retry")
        return reason
    end
end
withdrawn("accept","HUD","save_read_error",function()
    duringReply(function() error("private error") end)
end)
withdrawn("decline","phone","save_generation_changed live=2 expected=1 cached=1",function()
    duringReply(function() return 2,"private save" end)
end)
withdrawn("accept","phone","vehicle_model_changed",function()
    duringReply(function(...) model=high return saveRead(...) end)
end)
model=low
withdrawn("accept","HUD","driver_check detail=not at the wheel",function()
    duringReply(function(...) passengerSeat=true return saveRead(...) end)
end)
passengerSeat=false
local profiles=require("rydeme/career/profiles")
withdrawn("decline","HUD","profile_changed",function() profiles.epoch+=1 end)
-- A plain decline at streak zero skips the final physical inspection.
local decline=reply("decline","HUD",function()
    duringReply(function(...) model=high return saveRead(...) end)
end)
model=low
check(decline:find("booking decline after",1,true) and Stats.now.declined==1,"healthy decline")
local accept=reply("accept","phone")
check(accept:find("booking accept after",1,true) and Ride.on_ride(),"healthy acceptance")
check(not (decline..accept):find("validation failed",1,true),"quiet on success")
print("Issue 10 offline checks",checks)
unload()
