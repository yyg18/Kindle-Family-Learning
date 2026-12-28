-- Weather by Open-Meteo (https://open-meteo.com/), CC BY 4.0.
-- Noncommercial, fixed Xiamen coordinates. No key, GPS or learning data sent.
local W={}
local URL="https://api.open-meteo.com/v1/forecast?latitude=24.48&longitude=118.08&current=temperature_2m,weather_code&timezone=Asia%2FShanghai"
local function description(c)
    if c==0 then return "晴" elseif c<=3 then return "多云" elseif c<=48 then return "雾" elseif c<=57 then return "毛毛雨" elseif c<=67 then return "雨" elseif c<=77 then return "雪" elseif c<=82 then return "阵雨" elseif c<=86 then return "阵雪" else return "雷雨" end
end
function W.valid(v)
    return type(v)=="table" and type(v.temp)=="number" and v.temp>=-60 and v.temp<=65 and type(v.code)=="number" and v.code>=0 and v.code<=99 and type(v.at)=="number"
end
function W.due(v,now) return not W.valid(v) or now-v.at>=3600 or now<v.at end
function W.label(v,now)
    if not W.valid(v) then return "厦门天气 · 待联网更新" end
    local date=os.date("!%m-%d %H:%M",v.at+28800)
    return string.format("厦门 · %s  %.0f°C  %s%s",description(v.code),v.temp,date,W.due(v,now) and "（缓存）" or "")
end
function W.parse(raw,now)
    local ok,v=pcall(function() return require("rapidjson").decode(raw) end)
    if not ok or type(v)~="table" or type(v.current)~="table" then return nil end
    local data={temp=v.current.temperature_2m,code=v.current.weather_code,at=now}
    if W.valid(data) then return data end
end
function W.fetch(callback)
    local UIManager=require("ui/uimanager")
    local util=require("ffi/util")
    local pid,fd=util.runInSubProcess(function(_,write_fd)
        local ok,raw=pcall(function()
            local https=require("ssl.https");local out={};local n=0
            https.TIMEOUT=5
            local result,code=https.request{url=URL,verify="peer",cafile="/mnt/us/koreader/data/ca-bundle.crt",
                headers={["Accept-Encoding"]="identity"},sink=function(chunk)
                    if chunk then n=n+#chunk;if n>4096 then return nil,"oversize" end;out[#out+1]=chunk end
                    return 1
                end}
            if result and tonumber(code)==200 then return table.concat(out) end
        end)
        util.writeToFD(write_fd,ok and raw or "",true)
    end,true)
    if not pid then callback(nil);return end
    local ticks=0;local killed=false;local function poll()
        ticks=ticks+1
        if util.isSubProcessDone(pid) then
            local raw=util.readAllFromFD(fd)
            callback(not killed and W.parse(raw or "",os.time()) or nil)
        else
            if ticks>=48 and not killed then killed=true;util.terminateSubProcess(pid) end
            UIManager:scheduleIn(0.25,poll)
        end
    end
    UIManager:scheduleIn(0.25,poll)
end
return W
