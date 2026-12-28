local Core = {}
function Core.day(epoch) return os.date("!%Y-%m-%d", (epoch or os.time()) + 28800) end
function Core.future(days, epoch) return Core.day((epoch or os.time()) + 86400*days) end
function Core.init(s)
    s.grade=s.grade or 3; s.term=s.term or 1; s.unit=s.unit or ""
    s.word_limit=s.word_limit or 10; s.quiz_limit=s.quiz_limit or 5
    s.progress=s.progress or {}; s.days=s.days or {}; s.missions=s.missions or {}
    s.fixed=s.fixed or {"背单词", "阅读15分钟", "整理书包"}
    return s
end
function Core.pool(words, s)
    local out={}
    for _,w in ipairs(words) do
        if w.grade==s.grade and w.term==s.term and (s.unit=="" or s.unit==w.unit) then out[#out+1]=w end
    end
    return out
end
function Core.ensureDay(s, day)
    if not s.days[day] then
        local tasks={}; for _,t in ipairs(s.fixed) do tasks[#tasks+1]={text=t,done=false} end
        s.days[day]={seen={},quiz_count=0,correct=0,tasks=tasks,flowers=0}
    end
    return s.days[day]
end
function Core.count(t) local n=0; for _ in pairs(t or {}) do n=n+1 end; return n end
function Core.pick(s, pool, day, extra)
    local d=Core.ensureDay(s,day); if not extra and Core.count(d.seen)>=s.word_limit then return nil end
    local best, new
    for _,w in ipairs(pool) do
        local k=tostring(w.id); local p=s.progress[k]
        if not d.seen[k] then
            if p and p.due<=day then if not best or p.due<s.progress[tostring(best.id)].due then best=w end
            elseif not p and not new then new=w end
        end
    end
    if best or new then return best or new end
    if extra and #pool>0 then s.extra_cursor=(s.extra_cursor or 0)%#pool+1; return pool[s.extra_cursor] end
    return nil
end
function Core.rate(s,w,day,known,epoch,quiz)
    local d=Core.ensureDay(s,day); local k=tostring(w.id)
    local p=s.progress[k] or {seen=0,streak=0,wrong=0,due=day}
    p.seen=p.seen+1
    if known then p.streak=p.streak+1; p.due=Core.future(math.min(30,2^(p.streak-1)),epoch)
    else p.streak=0; p.wrong=p.wrong+1; p.due=day end
    s.progress[k]=p; if not quiz then d.seen[k]=true end
end
function Core.task(s,day,index,today)
    if day~=today then return false end
    local t=Core.ensureDay(s,day).tasks[index]; if not t then return false end
    t.done=not t.done; return true
end
function Core.addTask(s,day,text,today)
    if day~=today or type(text)~="string" or not text:match("%S") or #text>120 then return false end
    local d=Core.ensureDay(s,day); if #d.tasks>=30 then return false end
    for _,t in ipairs(d.tasks) do if t.text==text then return false end end
    d.tasks[#d.tasks+1]={text=text,done=false}; return true
end
function Core.start(s,pool,day,extra)
    local d=Core.ensureDay(s,day)
    local key=day..":"..s.grade..":"..s.term..":"..s.unit
    local m=s.missions[key]; if m and not m.finished then return m,key end
    if not extra and d.quiz_count>=s.quiz_limit then return nil,key end
    local sorted={}; for _,w in ipairs(pool) do sorted[#sorted+1]=w end
    table.sort(sorted,function(a,b)
        local function rank(w) local p=s.progress[tostring(w.id)]; return (p and p.wrong>0 and p.due<=day and 0) or (d.seen[tostring(w.id)] and 1) or 2 end
        local ra,rb=rank(a),rank(b); return ra==rb and a.id<b.id or ra<rb
    end)
    local n=math.min(#sorted, extra and s.quiz_limit or (s.quiz_limit-d.quiz_count))
    if n<=0 then return nil,key end
    local items={}; for i=1,n do items[i]=sorted[i].id end
    m={items=items,step=1,score=0,answers={},finished=false}; s.missions[key]=m; return m,key
end
function Core.answer(s,m,w,day,step,correct,epoch)
    if m.finished or m.step~=step or m.items[step]~=w.id or m.answers[step]~=nil then return false end
    local d=Core.ensureDay(s,day); m.answers[step]=correct and 1 or 0
    d.quiz_count=d.quiz_count+1
    if correct then m.score=m.score+1; d.correct=d.correct+1; d.flowers=d.flowers+1 end
    Core.rate(s,w,day,correct,epoch,true)
    m.step=m.step+1; if m.step>#m.items then m.finished=true end
    return true
end
function Core.normalize(a) return (a or ""):lower():gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ") end
return Core
