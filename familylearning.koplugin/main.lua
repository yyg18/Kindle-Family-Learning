local Core = require("family_core")
local Words = require("family_words")
local Praise = require("family_encourage")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local FrameContainer = require("ui/widget/container/framecontainer")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local TextBoxWidget = require("ui/widget/textboxwidget")
local ButtonTable = require("ui/widget/buttontable")
local InputDialog = require("ui/widget/inputdialog")
local UIManager = require("ui/uimanager")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local BB = require("ffi/blitbuffer")
local LuaSettings = require("luasettings")
local DataStorage = require("datastorage")
local Screen = require("device").screen
local Weather = require("family_weather")
local BOOK_ROOT = "/mnt/us/FamilyLearningBooks"
local BOOK_CATEGORIES = {"中文正文", "英文原文", "阅读导读"}
local function isFamilyBook(path)
    return type(path)=="string" and path:sub(1,#BOOK_ROOT+1)==BOOK_ROOT.."/"
end
local ById = {}; for _,w in ipairs(Words) do ById[w.id]=w end
local Page = InputContainer:extend{covers_fullscreen=true, modal=true}
function Page:onCloseWidget() self:free() end
local Family = WidgetContainer:extend{name="familylearning",is_doc_only=false}
local function btn(text,fn,enabled) return {text=text,callback=fn or function() end,enabled=enabled~=false} end
local function item(t,size,bold) return {text=t,size=size,bold=bold} end
local function spacer(h) return VerticalSpan:new{width=h} end
-- Disable only our own button inversion flash; preserve all KOReader reader settings.
local function quietButtons(tableWidget)
    for _,row in ipairs(tableWidget.buttons_layout) do
        for _,button in ipairs(row) do
            function button:onTapSelectButton()
                if self.enabled and self.callback then self.callback() end
                return true
            end
        end
    end
    return tableWidget
end
function Family:init()
    self.ui.menu:registerToMainMenu(self)
    self.store=LuaSettings:open(DataStorage:getSettingsDir().."/familylearning-state.lua")
    self.state=Core.init(self.store:readSetting("state",{}))
    -- Only redirect the native reader's Home/back action for our own books.
    if self.ui.document and isFamilyBook(self.ui.document.file) then
        self.ui.onHome=function() return self:returnFromBook() end
    end
end
function Family:save() self.store:saveSetting("state",self.state):flush() end
function Family:addToMainMenu(menu_items)
    if self.ui.document and isFamilyBook(self.ui.document.file) then
        menu_items.familylearning={text="返回学习首页",sorting_hint="more_tools",callback=function() self:returnFromBook() end}
        -- Reuse the native top-menu file-browser button as a Home button ONLY for family books.
        if menu_items.filemanager then
            menu_items.filemanager.icon="home"
            menu_items.filemanager.callback=function() self:returnFromBook() end
        end
    else
        menu_items.familylearning={text="家庭学习",sorting_hint="more_tools",callback=function() self:home() end}
    end
end
function Family:closePage()
    if self.timer then UIManager:unschedule(self.timer); self.timer=nil end
    if self.page then local p=self.page; self.page=nil; UIManager:close(p,"ui",p.dimen) end
end
function Family:show(title, texts, rows, compact)
    self:closePage()
    local W,H=Screen:getWidth(),Screen:getHeight()
    local margin=math.floor(W*0.035); local width=W-2*margin
    local page=Page:new{dimen=Geom:new{w=W,h=H},align="center",vertical_align="center"}
    local group, height
    for attempt=1,5 do
        local scale=1-(attempt-1)*0.10
        local group0=VerticalGroup:new{align="center"}
        local function addText(t,size,bold)
            group0[#group0+1]=TextBoxWidget:new{text=t,width=width,face=Font:getFace("cfont",math.max(14,math.floor(size*scale))),bold=bold,alignment="center"}
            group0[#group0+1]=spacer(math.floor(H*0.010))
        end
        addText(title,28,true)
        for _,t in ipairs(texts or {}) do addText(t.text,t.size or 21,t.bold) end
        local rowHeight=math.floor(H*(compact and 0.036 or 0.063)*scale)
        local available=H-group0:getSize().h-2*margin
        -- Use fixed, native touch targets; reduce only when the measured layout needs it.
        if #rows>0 then
            rowHeight=math.min(rowHeight,math.floor(available/#rows)-Screen:scaleBySize(25))
            rowHeight=math.max(Screen:scaleBySize(23),rowHeight)
        end
        for _,row in ipairs(rows) do for _,b in ipairs(row) do
            b.height=rowHeight; b.font_size=math.max(14,math.floor((compact and 19 or 23)*scale)); b.font_bold=true
        end end
        group0[#group0+1]=quietButtons(ButtonTable:new{buttons=rows,width=width,show_parent=page})
        group0:resetLayout()
        height=group0:getSize().h; group=group0
        if height<=H-2*margin then break end
        if attempt<5 then group:free() end
    end
    page[1]=FrameContainer:new{background=BB.COLOR_WHITE,bordersize=0,padding=0,
        CenterContainer:new{dimen=Geom:new{w=W,h=H},ignore_if_over="height",group}}
    self.page=page
    UIManager:show(page,"ui",page.dimen)
end
-- Full-height learning layout: a separate title, stable content area and bottom controls.
-- Use the same verified KOReader widgets; no browser, scroll view or new dependencies.
function Family:learningPage(title,texts,rows,mode)
    self:closePage()
    local W,H=Screen:getWidth(),Screen:getHeight()
    local margin=math.floor(W*0.04); local width=W-2*margin
    local top=math.floor(H*0.035); local bottom=math.floor(H*0.035)
    local page=Page:new{dimen=Geom:new{w=W,h=H}}
    local group,total,answerWidget,buttonTable
    for attempt=1,7 do
        local scale=1-(attempt-1)*0.075
        local head=TextBoxWidget:new{text=title,width=width,face=Font:getFace("cfont",math.floor(24*scale)),bold=true,alignment="center"}
        local content=VerticalGroup:new{align="center"}
        for i,t in ipairs(texts) do
            local widget
            if t.task_panel then
                for _,row in ipairs(t.task_panel) do for _,b in ipairs(row) do
                    b.height=math.floor(H*0.027*scale)
                    b.font_size=math.max(14,math.floor((b.task_header and 22 or 21)*scale))
                    b.width=b.width_ratio and math.floor(width*b.width_ratio) or nil
                end end
                widget=quietButtons(ButtonTable:new{buttons=t.task_panel,width=width,show_parent=page})
            else
                widget=TextBoxWidget:new{text=t.text,width=width,face=Font:getFace("cfont",math.max(14,math.floor(t.size*scale))),bold=t.bold,alignment="center",
                    height=t.answer and math.floor(H*0.10) or nil, height_overflow_show_ellipsis=true}
                if t.answer then answerWidget=widget end
            end
            content[#content+1]=widget
            if i<#texts then content[#content+1]=spacer(math.floor(H*(mode=="home" and 0.009 or 0.018))) end
        end
        for ri,row in ipairs(rows) do for bi,b in ipairs(row) do
            local keyboard=mode=="keyboard" and ri<=4
            local action=mode=="keyboard" and ri==#rows
            local ratio=keyboard and 0.060 or (action and 0.095 or (mode=="home" and (b.small and 0.035 or (#row==7 and 0.045 or 0.065)) or (mode=="keyboard" and 0.056 or 0.083)))
            b.height=math.floor(H*ratio*scale)
            b.font_size=math.max(14,math.floor((b.small and 16 or (#row==7 and (b.weekday and 16 or 18) or (keyboard and 24 or 25)))*scale)); b.font_bold=not b.small and (not b.weekday or b.is_today)
            b.width=action and bi==2 and math.floor(width*0.64) or (b.small and #row==1 and math.floor(width*0.47) or nil)
        end end
        local buttons=quietButtons(ButtonTable:new{buttons=rows,width=width,show_parent=page})
        local headH=head:getSize().h;local contentH=content:getSize().h;local buttonsH=buttons:getSize().h
        local gap=math.floor(H*0.015)
        local bodyH=H-top-bottom-headH-buttonsH-2*gap
        if bodyH>=contentH or attempt==7 then
            group=VerticalGroup:new{align="center",spacer(top),head,spacer(gap),
                CenterContainer:new{dimen=Geom:new{w=width,h=math.max(bodyH,contentH)},ignore_if_over="height",content},
                spacer(gap),buttons,spacer(bottom)}
            total=group:getSize().h; buttonTable=buttons
            break
        end
        head:free(); content:free(); buttons:free()
    end
    page[1]=FrameContainer:new{background=BB.COLOR_WHITE,bordersize=0,padding=0,
        CenterContainer:new{dimen=Geom:new{w=W,h=H},ignore_if_over="height",group}}
    page.answer_widget=answerWidget; page.buttons=buttonTable
    self.page=page; UIManager:show(page,"ui",page.dimen)
    return page
end
function Family:nav()
    return {btn("首页",function() self:home() end),btn("背单词",function() self:study() end),btn("进度",function() self:calendar() end),btn("家长设置",function() self:settings() end)}
end
function Family:pool() return Core.pool(Words,self.state) end
function Family:gradeLabel() return ({[3]="三",[4]="四",[5]="五",[6]="六"})[self.state.grade].."年级"..(self.state.term==1 and "上册" or "下册") end
-- Today's checklist is interactive on the dashboard itself; no duplicate task entry.
function Family:home(taskPage)
    local now=os.time(); local day=Core.day(now); local d=Core.ensureDay(self.state,day); self:save()
    local done=0; for _,t in ipairs(d.tasks) do if t.done then done=done+1 end end
    local max=math.max(1,math.ceil(#d.tasks/3));taskPage=math.max(1,math.min(taskPage or 1,max))
    self.home_task_page=taskPage
    local header=btn("今日任务  "..done.."/"..#d.tasks,function() self:tasks(day,math.floor((taskPage-1)*3/4)+1) end)
    header.align="left";header.task_header=true;header.no_vertical_sep=true
    local plus=btn("＋",function() self:addTask(day,taskPage,true) end);plus.width_ratio=0.15;plus.task_header=true
    local taskRows={{header,plus}}
    for i=(taskPage-1)*3+1,math.min(taskPage*3,#d.tasks) do
        local idx=i;local t=d.tasks[idx]
        local function toggle()
            if Core.task(self.state,day,idx,Core.day()) then self:save() end
            self:home(taskPage)
        end
        -- Separate fixed-width checkbox and left-aligned label, both are touch targets.
        local check=btn(t.done and "✓" or "□",toggle);check.width_ratio=0.10;check.no_vertical_sep=true
        local label=btn(t.text,toggle);label.align="left";label.font_bold=false
        taskRows[#taskRows+1]={check,label}
    end
    if max>1 then
        local prev=btn("‹",function() self:home(taskPage-1) end,taskPage>1)
        local next=btn("›",function() self:home(taskPage+1) end,taskPage<max)
        taskRows[#taskRows+1]={prev,btn(taskPage.."/"..max,function() self:tasks(day,math.floor((taskPage-1)*3/4)+1) end),next}
    end
    local weekdays={"日","一","二","三","四","五","六"}
    local weekday=tonumber(os.date("!%w",now+28800))
    local dateLabel=string.format("%d年%d月%d日  星期%s",tonumber(day:sub(1,4)),tonumber(day:sub(6,7)),tonumber(day:sub(9,10)),weekdays[weekday+1])
    local week={}; local monday=(weekday+6)%7
    for i=0,6 do
        local stamp=Core.future(i-monday,now)
        local label="星期"..weekdays[(i+1)%7+1]
        local b=btn(label,function() if stamp==Core.day() then self:home(taskPage) else self:tasks(stamp,1) end end,stamp<=day)
        b.weekday=true;b.is_today=stamp==day
        if b.is_today then b.background=BB.COLOR_LIGHT_GRAY end
        week[#week+1]=b
    end
    local exit=btn("退出至原阅读器",function() self:closePage() end);exit.small=true
    local refresh=btn("更新天气",function() self:refreshWeather(true) end);refresh.small=true
    local page=self:learningPage("家庭学习 · "..self:gradeLabel(),{item(dateLabel,23,true),item(os.date("!%H:%M",now+28800),49,true),
        item(Weather.label(self.state.weather,now)..(self.weather_failed and " · 更新失败" or ""),19),item("单词 "..Core.count(d.seen).."/"..self.state.word_limit.."    闯关 "..d.quiz_count.."/"..self.state.quiz_limit.."    小花 "..d.flowers,22,true),
        {task_panel=taskRows}},
        {week,{btn("背单词",function() self:card(false) end),btn("闯关练习",function() self:quiz(false) end)},
         {btn("读书 · 书库",function() self:books() end),btn("学习进度",function() self:calendar() end)},
         {btn("错词复习",function() self:wrong() end),btn("家长设置",function() self:settings() end)},
         {refresh,exit}},"home")
    self.home_page=page
    self.timer=function()
        if self.page~=page then self.timer=nil;return end
        if self.task_dialog then UIManager:scheduleIn(60,self.timer);return end
        self.timer=nil;self:home(taskPage)
    end
    UIManager:scheduleIn(60-now%60,self.timer)
    self:refreshWeather(false)
end
function Family:refreshWeather(manual)
    if self.detached or self.weather_pending then return end
    local NetworkMgr=require("ui/network/manager")
    local now=os.time()
    if not manual and (now-(self.weather_attempt or 0)<900 or not Weather.due(self.state.weather,now)) then return end
    local function start()
        if self.detached or self.weather_pending then return end
        self.weather_attempt=os.time();self.weather_pending=true
        Weather.fetch(function(result)
            self.weather_pending=false
            if self.detached then return end
            self.weather_failed=not result
            if result then self.state.weather=result;self:save() end
            if self.page and self.page==self.home_page and not self.task_dialog then self:home(self.home_task_page) end
        end)
    end
    if NetworkMgr:isConnected() then start()
    elseif manual then NetworkMgr:runWhenConnected(start) end
end
-- The dashboard is the one learning hub; no redundant intermediate screen.
function Family:study() self:home() end
function Family:card(extra, selected, reveal)
    local day=Core.day(); local w=selected or Core.pick(self.state,self:pool(),day,extra)
    if not w then self:show("今日学习完成",{item("今天的学习进度很棒！",29,true),item("可以复习错词，或自由继续练习。",22)},{{btn("继续练习",function() self:card(true) end),btn("学习中心",function() self:study() end)},{btn("回首页",function() self:home() end)}});return end
    self:save()
    local texts={item(w.word,48,true)}
    if w.ipa and w.ipa~="" then texts[#texts+1]=item(w.ipa,24) end
    local rows
    if reveal then
        texts[#texts+1]=item(w.meaning,28,true); texts[#texts+1]=item(w.example,20); texts[#texts+1]=item(w.example_zh,20)
        local function rate(known)
            if Core.day()~=day then self:study();return end
            Core.rate(self.state,w,day,known); self:save(); self:card(extra)
        end
        rows={{btn("还没记住",function() rate(false) end),btn("记住了",function() rate(true) end)},{btn("返回学习",function() self:study() end)}}
    else rows={{btn("显示中文和例句",function() self:card(extra,w,true) end)},{btn("返回学习",function() self:study() end)}} end
    self:learningPage("背单词 · 今日 "..Core.count(Core.ensureDay(self.state,day).seen).."/"..self.state.word_limit,texts,rows,"card")
end
function Family:wrong()
    local wrong={};for _,w in ipairs(self:pool()) do local p=self.state.progress[tostring(w.id)]; if p and p.wrong>0 then wrong[#wrong+1]=w end end
    if #wrong==0 then self:show("错词复习",{item("暂时没有错词，继续加油！",28)},{{btn("返回学习",function() self:study() end)}});return end
    self.wrongIndex=(self.wrongIndex or 0)%#wrong+1
    self:card(true,wrong[self.wrongIndex],true)
end
function Family:quiz(extra)
    local day=Core.day(); local m=Core.start(self.state,self:pool(),day,extra)
    if not m then self:show("今日闯关完成",{item("已经完成今天的挑战！",28,true)},{{btn("额外练习",function() self:quiz(true) end),btn("返回学习",function() self:study() end)}});return end
    self:save();self:question(m,day,extra,"")
end
function Family:question(m,day,extra,typed)
    if Core.day()~=day then self:study();return end
    if m.finished then self:show("闯关完成",{item("★  "..m.score.."/"..#m.items,42,true),item("每一次努力，都值得庆祝！",27)},{{btn("继续学习",function() self:study() end),btn("回首页",function() self:home() end)}});return end
    local w=ById[m.items[m.step]]; if not w then self:study();return end
    local step=m.step; local spelling=step%2==0 and w.word:match("^[A-Za-z ]+$")~=nil
    local function answer(value)
        if Core.day()~=day then self:study();return end
        if not Core.answer(self.state,m,w,day,step,value) then return end
        self:save()
        local function nextQ() self:question(m,day,extra,"") end
        if value then
            local n=(Core.ensureDay(self.state,day).flowers-1)%#Praise+1
            self:show("答对啦！",{item("★",54,true),item(Praise[n],28,true),item("获得一朵小花",22)},{{btn("下一题",nextQ)}})
            self.timer=function() self.timer=nil;nextQ() end; UIManager:scheduleIn(1.5,self.timer)
        else
            self:show("再想一想",{item("这次没答对，也没有关系。",28),item("想不想知道正确答案？",26,true)},{{btn("想知道",function()
                self:show("正确答案",{item(w.word,35,true),item(w.meaning,29,true),item(w.example,20),item(w.example_zh,20)},{{btn("下一题",nextQ)}})
            end)},{btn("下一题",nextQ)}})
        end
    end
    local title="闯关 "..step.."/"..#m.items
    if spelling then
        local rows={};local letters="ABCDEFGHIJKLMNOPQRSTUVWXYZ";local current={};local page
        local function update(value)
            if self.page~=page or #value>50 then return end
            typed=value
            local widget=page.answer_widget
            widget:setText(typed=="" and "________" or typed)
            local submit=page.buttons:getButtonById("submit")
            submit:enableDisable(Core.normalize(typed)~="")
            UIManager:setDirty(page,"ui",widget.dimen)
            UIManager:setDirty(page,"ui",submit[1].dimen)
        end
        for i=1,#letters do local c=letters:sub(i,i):lower();current[#current+1]=btn(c,function() update(typed..c) end)
            if #current==7 or i==#letters then rows[#rows+1]=current;current={} end end
        rows[#rows+1]={btn("空格",function() update(typed.." ") end),btn("删除",function() update(typed:sub(1,-2)) end),btn("清除",function() update("") end)}
        local submit=btn("提交答案",function() if Core.normalize(typed)~="" then answer(Core.normalize(typed)==Core.normalize(w.word)) end end,Core.normalize(typed)~="");submit.id="submit"
        rows[#rows+1]={btn("暂停",function() self:study() end),submit}
        local field=item(typed=="" and "________" or typed,34,true);field.answer=true
        page=self:learningPage(title,{item("根据中文拼写英文",20),item(w.meaning,29,true),field},rows,"keyboard")
    else
        local options={w.meaning};local seen={[w.meaning]=true}
        for _,other in ipairs(self:pool()) do if not seen[other.meaning] then seen[other.meaning]=true;options[#options+1]=other.meaning end;if #options>=4 then break end end
        if #options<2 then self:show(title,{item(w.word,36,true),item(w.meaning,26)},{{btn("我已复习",function() self:study() end)}});return end
        local swap=(w.id+step)%#options+1;options[1],options[swap]=options[swap],options[1]
        local rows={};for _,o in ipairs(options) do local choice=o;rows[#rows+1]={btn(choice,function() answer(choice==w.meaning) end)} end
        rows[#rows+1]={btn("暂停",function() self:study() end)}
        self:learningPage(title,{item("请选择正确的中文意思",20),item(w.word,46,true)},rows,"choice")
    end
end
function Family:tasks(day,p)
    local today=Core.day();local d=day==today and Core.ensureDay(self.state,day) or self.state.days[day]; local tasks=d and d.tasks or {}; local rows={}
    local max=math.max(1,math.ceil(#tasks/4));p=math.max(1,math.min(p,max))
    for i=(p-1)*4+1,math.min(p*4,#tasks) do
        local idx=i;local t=tasks[i]
        local b=btn((t.done and "✓  " or "□  ")..t.text,function() if Core.task(self.state,day,idx,Core.day()) then self:save(); self:tasks(day,p) end end,day==today)
        b.align="left";rows[#rows+1]={b}
    end
    rows[#rows+1]={btn("上一页",function() self:tasks(day,p-1) end,p>1),btn("下一页",function() self:tasks(day,p+1) end,p<max)}
    if day==today then rows[#rows+1]={btn("＋ 新增任务",function() self:addTask(day,p) end)} end
    rows[#rows+1]={btn("返回日历",function() self:calendar() end),btn("回首页",function() self:home() end)}
    self:show(day.." 任务",{item(day==today and "今日任务 · 点击打卡" or "历史任务 · 只读",22),item(#tasks==0 and "这天没有任务记录" or p.."/"..max.." 页",19)},rows,true)
end
function Family:addTask(day,p,fromHome)
    if day~=Core.day() then self:home();return end
    local family=self;local dialog;dialog=InputDialog:new{title="新增今日任务",input="",buttons={{btn("取消",function()
        self.task_dialog=nil;UIManager:close(dialog)
        if fromHome then self:home(p) end
    end),btn("保存",function()
        local value=dialog:getInputText();self.task_dialog=nil;UIManager:close(dialog)
        local added=Core.addTask(self.state,day,value,Core.day())
        if added then self:save() end
        if fromHome then
            local target=added and math.ceil(#self.state.days[day].tasks/3) or p
            self:home(target)
        else self:tasks(day,p) end
    end)}}}
    if fromHome then
        self.task_dialog=dialog
        local original=dialog.onCloseWidget
        function dialog:onCloseWidget(...)
            if self==dialog then family.task_dialog=nil end
            if original then return original(self,...) end
        end
    end
    UIManager:show(dialog);dialog:onShowKeyboard()
end
function Family:calendar(y,mo)
    local today=Core.day();y=y or tonumber(today:sub(1,4));mo=mo or tonumber(today:sub(6,7))
    local function month(delta) local m=mo+delta;local yy=y;if m<1 then m=12;yy=yy-1 elseif m>12 then m=1;yy=yy+1 end;self:calendar(yy,m) end
    local rows={{btn("上月",function() month(-1) end),btn("下月",function() month(1) end)}}
    local epoch=os.time{year=y,month=mo,day=1,hour=12};local wd=tonumber(os.date("%w",epoch)); local n=tonumber(os.date("%d",os.time{year=y,month=mo+1,day=0,hour=12})); local row={}
    for i=1,wd do row[#row+1]=btn(" ",nil,false) end
    for day=1,n do local stamp=string.format("%04d-%02d-%02d",y,mo,day);local d=self.state.days[stamp];row[#row+1]=btn(tostring(day)..(d and "*" or ""),function() self:summary(stamp) end,stamp<=today);if #row==7 then rows[#rows+1]=row;row={} end end
    if #row>0 then while #row<7 do row[#row+1]=btn(" ",nil,false) end;rows[#rows+1]=row end
    rows[#rows+1]={btn("回首页",function() self:home() end),btn("今日",function() self:summary(today) end)}
    self:show(string.format("%d 年 %d 月",y,mo),{item("日    一    二    三    四    五    六",21),item("* 有学习或任务记录",17)},rows,true)
end
function Family:summary(day)
    local d=self.state.days[day];local texts
    if d then local done=0;for _,t in ipairs(d.tasks) do if t.done then done=done+1 end end
        texts={item("背词 "..Core.count(d.seen).."  ·  闯关 "..d.quiz_count,27,true),item("答对 "..d.correct.."  ·  小花 "..d.flowers,26),item("任务 "..done.."/"..#d.tasks,26)}
    else texts={item("这天没有学习记录",27)} end
    self:show(day.." 总结",texts,{{btn("查看当日任务",function() self:tasks(day,1) end)},{btn("返回日历",function() self:calendar() end),btn("首页",function() self:home() end)}})
end
function Family:settings()
    local s=self.state;self:show("家长设置",{item("当前："..self:gradeLabel(),26,true),item("每天背词 "..s.word_limit.." 个 · 闯关 "..s.quiz_limit.." 题",23)},
        {{btn("选择年级与学期",function() self:grades() end),btn("选择单元",function() self:units(1) end)},{btn("背词 -5",function() s.word_limit=math.max(5,s.word_limit-5);self:save();self:settings() end),btn("背词 +5",function() s.word_limit=math.min(50,s.word_limit+5);self:save();self:settings() end)},
         {btn("闯关 -1",function() s.quiz_limit=math.max(3,s.quiz_limit-1);self:save();self:settings() end),btn("闯关 +1",function() s.quiz_limit=math.min(20,s.quiz_limit+1);self:save();self:settings() end)},
         {btn("返回首页",function() self:home() end)}})
end
function Family:grades()
    local rows={};for g=3,6 do local row={};for t=1,2 do local grade,term=g,t;row[#row+1]=btn(tostring(g).."年级"..(t==1 and "上册" or (g==6 and "下册（待补）" or "下册")),function() self.state.grade=grade;self.state.term=term;self.state.unit="";self:save();self:settings() end,not(g==6 and t==2)) end;rows[#rows+1]=row end
    rows[#rows+1]={btn("返回设置",function() self:settings() end)}
    self:show("选择年级和学期",{item("只需在换学期时修改",22),item("六年级下册尚未取得同版本资料",18)},rows,true)
end
function Family:units(p)
    local seen={};local units={""};for _,w in ipairs(Words) do if w.grade==self.state.grade and w.term==self.state.term and not seen[w.unit] then units[#units+1]=w.unit;seen[w.unit]=true end end
    local rows={};local max=math.ceil(#units/5);for i=(p-1)*5+1,math.min(p*5,#units) do local unit=units[i];rows[#rows+1]={btn(unit=="" and "全册学习" or unit,function() self.state.unit=unit;self:save();self:study() end)} end
    rows[#rows+1]={btn("上一页",function() self:units(p-1) end,p>1),btn("下一页",function() self:units(p+1) end,p<max)}
    rows[#rows+1]={btn("返回学习",function() self:study() end)}
    self:show("选择学习单元",{item(p.."/"..max.." 页",20)},rows,true)
end
-- A real, paged shelf: scan only the three curated folders and show books directly,
-- not KOReader's filesystem root. Grade matches first, then other suitable books.
function Family:listBooks(category)
    local lfs=require("libs/libkoreader-lfs")
    local dir=BOOK_ROOT.."/"..BOOK_CATEGORIES[category]
    local books={}
    pcall(function()
        for name in lfs.dir(dir) do
            local g,title=name:match("^(%d)年级起_(.+)%.txt$")
            if g and title and lfs.attributes(dir.."/"..name,"mode")=="file" then
                title=title:gsub("_英文历史版$",""):gsub("_导读$","")
                books[#books+1]={path=dir.."/"..name,title=title,grade=tonumber(g)}
            end
        end
    end)
    local grade=self.state.grade
    local function rank(g) return g==grade and 0 or (g<grade and grade-g or 10+g-grade) end
    table.sort(books,function(a,b)
        local ra,rb=rank(a.grade),rank(b.grade)
        if ra~=rb then return ra<rb end
        return a.title<b.title
    end)
    return books
end
function Family:books(category,p)
    category=category or 1; if not BOOK_CATEGORIES[category] then category=1 end
    local books=self:listBooks(category)
    local max=math.max(1,math.ceil(#books/4));p=math.max(1,math.min(p or 1,max))
    local rows={};local filters={}
    for i,name in ipairs(BOOK_CATEGORIES) do
        local target=i
        filters[#filters+1]=btn(name,function() self:books(target,1) end,i~=category)
    end
    rows[#rows+1]=filters
    for i=(p-1)*4+1,math.min(p*4,#books) do
        local book=books[i]
        -- Keep truthful edition information in the title; do not label selections as full books.
        rows[#rows+1]={btn(book.title,function() self:openBook(book.path,category,p) end)}
    end
    rows[#rows+1]={btn("上一页",function() self:books(category,p-1) end,p>1),
        btn("下一页",function() self:books(category,p+1) end,p<max)}
    rows[#rows+1]={btn("返回首页",function() self:home() end)}
    self:learningPage("读书 · 书架",
        {item(BOOK_CATEGORIES[category].."  ·  "..#books.." 本  ·  "..p.."/"..max.." 页",25,true),
         item(#books==0 and "暂时没有可读的书本" or "点选书本开始阅读",21)},rows,"shelf")
end
function Family:openBook(path,category,p)
    if not isFamilyBook(path) or require("libs/libkoreader-lfs").attributes(path,"mode")~="file" then
        self:books(category,p)
        return
    end
    self:save()
    self.detached=true -- old asynchronous weather result must not overwrite the new instance
    self:closePage()
    -- The official entry point closes the file manager/reader and retains bookmarks.
    require("apps/reader/readerui"):showReader(path)
end
function Family:returnFromBook()
    local reader=self.ui
    if self.returning_home then return true end
    if not reader.document or not isFamilyBook(reader.document.file) then
        self:home();return true
    end
    self.returning_home=true
    local file=reader.document.file
    if reader.menu and reader.menu.menu_container then reader.menu:onTapCloseMenu() end
    self:closePage();self:save();self.detached=true
    -- Normal KOReader close saves reading progress; use the NEW file manager plugin,
    -- never a discarded reader instance or stale study state.
    reader:onClose()
    reader:showFileManager(file)
    local fm=require("apps/filemanager/filemanager").instance
    if fm and fm.familylearning then fm.familylearning:home() end
    return true
end
return Family
