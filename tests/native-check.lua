print("NATIVE_VERSION=V0.6")
local root=arg[1] or '.'
package.path=root..'/?.lua;'..package.path
for _,f in ipairs({'_meta.lua','family_core.lua','family_words.lua','family_encourage.lua','family_weather.lua','main.lua'}) do assert(loadfile(root..'/'..f));print('SYNTAX_OK '..f) end
local C=require('family_core');local W=require('family_words');local P=require('family_encourage')
assert(#W==84 and #P==60)
local counts={};local ids={};for _,w in ipairs(W) do assert(not ids[w.id] and #w.word>0 and #w.meaning>0 and #w.example>0 and #w.example_zh>0);ids[w.id]=true;local k=w.grade..':'..w.term;counts[k]=(counts[k] or 0)+1 end
for k,n in pairs({['3:1']=12,['3:2']=12,['4:1']=12,['4:2']=12,['5:1']=12,['5:2']=12,['6:1']=12}) do assert(counts[k]==n);print('DATA_OK '..k..' '..n) end
assert(not counts['6:2'])
local epoch=1767225600;local day=C.day(epoch);local s=C.init({});local pool=C.pool(W,s);assert(#pool==12)
local d=C.ensureDay(s,day);assert(#d.tasks==3);assert(C.task(s,day,1,day));assert(d.tasks[1].done);assert(not C.task(s,day,1,C.future(1,epoch)));assert(d.tasks[1].done);assert(C.task(s,day,1,day) and not d.tasks[1].done);assert(not C.task(s,day,1,C.future(1,epoch)) and not d.tasks[1].done)
assert(C.addTask(s,day,'运动',day));assert(not C.addTask(s,day,'运动',day));assert(not C.addTask(s,day,'过去任务',C.future(1,epoch)));assert(#d.tasks==4);assert(not C.task(s,day,5,day));assert(C.task(s,day,4,day) and d.tasks[4].done);assert(C.task(s,day,4,day) and not d.tasks[4].done);print('TASK_TOGGLE_AND_HISTORY_PASS')
local w=C.pick(s,pool,day,false);C.rate(s,w,day,true,epoch);assert(C.count(d.seen)==1 and s.progress[tostring(w.id)].due==C.future(1,epoch));assert(C.pick(s,pool,day,false).id~=w.id)
for i=2,10 do local p=C.pick(s,pool,day,false);assert(p);C.rate(s,p,day,false,epoch) end
assert(C.pick(s,pool,day,false)==nil and C.pick(s,pool,day,true))
local m=C.start(s,pool,day,false);assert(m and #m.items==5);local w1;for _,v in ipairs(pool) do if v.id==m.items[1] then w1=v end end
assert(C.answer(s,m,w1,day,1,true,epoch));assert(not C.answer(s,m,w1,day,1,true,epoch));assert(d.quiz_count==1 and d.flowers==1 and C.count(d.seen)==10);assert(C.start(s,pool,day,false)==m)
for j=2,5 do local wj;for _,v in ipairs(pool) do if v.id==m.items[j] then wj=v end end;assert(C.answer(s,m,wj,day,j,false,epoch)) end
assert(m.finished and m.score==1 and d.quiz_count==5 and d.correct==1);assert(C.start(s,pool,day,false)==nil);assert(C.start(s,pool,day,true))
local tomorrow=C.future(1,epoch);assert(C.ensureDay(s,tomorrow).quiz_count==0 and #s.days[tomorrow].tasks==3)
s.grade=6;s.term=2;assert(#C.pool(W,s)==0);assert(C.normalize('  Hello  World ')=='hello world');print('NATIVE_CORE_PASS')
local Weather=require("family_weather")
assert(Weather.due(nil,epoch) and Weather.label(nil,epoch):find("待联网"))
local cached={temp=20,code=2,at=epoch}
assert(Weather.valid(cached) and not Weather.due(cached,epoch+3599) and Weather.due(cached,epoch+3600))
assert(Weather.label(cached,epoch+3600):find("缓存"))
assert(not Weather.valid({temp=999,code=0,at=epoch}))
local sample=Weather.parse('{"current":{"temperature_2m":20,"weather_code":2}}',epoch)
-- rapidjson is available in KOReader; standalone syntax test may not load common modules.
if pcall(require,"rapidjson") then assert(sample and sample.temp==20) end
print("WEATHER_CACHE_PASS")
-- Exercise real dashboard callbacks without touching the family's saved data or e-ink.
local class={extend=function(_,def) return def end}
for _,name in ipairs({'ui/widget/container/widgetcontainer','ui/widget/container/inputcontainer'}) do package.loaded[name]=class end
for _,name in ipairs({'ui/widget/container/centercontainer','ui/widget/container/framecontainer','ui/widget/verticalgroup','ui/widget/verticalspan','ui/widget/textboxwidget','ui/widget/buttontable','ui/font','ui/geometry','luasettings','datastorage'}) do package.loaded[name]={} end
package.loaded['device']={screen={}};package.loaded['ffi/blitbuffer']={COLOR_LIGHT_GRAY=1}
package.loaded['ui/uimanager']={scheduleIn=function() end,show=function() end,close=function(_,dialog) if dialog.onCloseWidget then dialog:onCloseWidget() end end}
local dialog
package.loaded['ui/widget/inputdialog']={new=function(_,d) dialog=d;d.getInputText=function() return '运动' end;d.onShowKeyboard=function() end;return d end}
local Family=require('main')
local oldTime=os.time;os.time=function() return epoch end -- Jan 1, 2026 (Thu, Beijing)
local f=setmetatable({state=C.init({}),save=function() end,refreshWeather=function() end,
  learningPage=function(self,_,texts,rows) self.panel=texts[#texts].task_panel;self.navrows=rows;local p={};self.page=p;return p end,
  show=function(self,title,texts,rows) self.lastTitle=title;self.lastTexts=texts;self.lastRows=rows end}, {__index=Family})
local today=C.day();local past=C.future(-1);local historic=C.ensureDay(f.state,past);historic.tasks[1].done=true
f:home();assert(f.panel[1][2].text=='＋' and f.panel[2][2].align=='left')
assert(f.navrows[1][1].text=='星期一' and f.navrows[1][4].is_today and f.navrows[1][4].background and not f.navrows[1][5].enabled)
f.panel[2][1].callback();assert(f.state.days[today].tasks[1].done and f.panel[1][1].text:find('1/3'))
f.panel[2][2].callback();assert(not f.state.days[today].tasks[1].done and f.panel[1][1].text:find('0/3'))
f.panel[1][2].callback();assert(f.task_dialog==dialog);dialog.buttons[1][2].callback();assert(#f.state.days[today].tasks==4 and f.home_task_page==2 and f.panel[2][2].text=='运动')
f.navrows[1][3].callback();assert(f.lastTitle==past..' 任务' and not f.lastRows[1][1].enabled and historic.tasks[1].done)
f.lastRows[1][1].callback();assert(historic.tasks[1].done and #historic.tasks==3)
for _,row in ipairs(f.lastRows) do for _,b in ipairs(row) do assert(not b.text:find('新增任务')) end end
f:home();local stale=f.panel[2][1].callback;os.time=function() return epoch+86400 end;stale();assert(not f.state.days[today].tasks[1].done)
os.time=oldTime;print('DASHBOARD_TASK_CALLBACKS_PASS')

-- Exercise the exact bundled KOReader filesystem dependency and actual installed shelf.
-- Do not mock this check: it catches missing/wrong module names and directory layouts.
if arg[2]=="--device" then
local nativeLfs=require("libs/libkoreader-lfs")
assert(type(nativeLfs.dir)=="function" and type(nativeLfs.attributes)=="function")
local actualShelf=setmetatable({state=C.init({})},{__index=Family})
local total=0
for category,count in ipairs({1,1,1}) do
    local found=actualShelf:listBooks(category)
    assert(#found>=count, "Unexpected real book count in category "..category..": "..#found)
    for _,book in ipairs(found) do assert(nativeLfs.attributes(book.path,"mode")=="file") end
    total=total+#found
    print("REAL_BOOK_CATEGORY_OK "..category.." "..#found)
end
assert(total>=3)
local realPath=actualShelf:listBooks(1)[1].path
local realOpened
package.loaded["apps/reader/readerui"]={showReader=function(_,path) realOpened=path end}
actualShelf.save=function() end
actualShelf.closePage=function() end
actualShelf:openBook(realPath,1,1)
assert(realOpened==realPath)
print("REAL_BOOKSHELF_FILESYSTEM_PASS")
else
    print("REAL_BOOKSHELF_FILESYSTEM_NOT_RUN (use --device on Kindle)")
end
-- Test real shelf/reader callbacks with controlled device-file and lifecycle mocks.
local files={"3年级起_格林童话（中文精选4篇全文（非全集））.txt","4年级起_测试四.txt","3年级起_测试三.txt","5年级起_测试五.txt","6年级起_测试六.txt","3年级起_测试甲.txt","来源及版本说明.txt"}
local existing={}
local bookRoot="/mnt/us/FamilyLearningBooks"
for _,name in ipairs(files) do existing[bookRoot.."/中文正文/"..name]="file" end
local lfs={dir=function(path)
    local i=0;return function() i=i+1;if path==bookRoot.."/中文正文" then return files[i] end end
end,attributes=function(path,mode) return existing[path] end}
package.loaded["libs/libkoreader-lfs"]=lfs
local openedPath;package.loaded["apps/reader/readerui"]={showReader=function(_,path) openedPath=path end}
local shelf=setmetatable({state=C.init({}),save=function() end,closePage=function() end,
    learningPage=function(self,title,texts,rows) self.title=title;self.texts=texts;self.rows=rows end,
    home=function(self) self.atHome=true end},{__index=Family})
shelf:books();assert(shelf.title=="读书 · 书架" and shelf.texts[1].text:find("6 本") and #shelf.rows==7)
assert(shelf.rows[2][1].text:find("非全集") or shelf.rows[3][1].text:find("非全集") or shelf.rows[4][1].text:find("非全集"))
shelf.rows[2][1].callback();assert(openedPath and existing[openedPath]=="file")
shelf.rows[6][2].callback();assert(shelf.texts[1].text:find("2/2"))
shelf.rows[#shelf.rows][1].callback();assert(shelf.atHome)
shelf:books(2);assert(shelf.texts[2].text=="暂时没有可读的书本" and not shelf.rows[2][2].enabled)
shelf:openBook("/mnt/us/other.txt",1,1);assert(shelf.title=="读书 · 书架")
local closed=false;local shown=false;local newHome=false;local readerMenuClosed=false
local reader={document={file=bookRoot.."/中文正文/"..files[1]},menu={menu_container={},onTapCloseMenu=function() readerMenuClosed=true end},
    onClose=function(self) closed=true;self.document=nil end,showFileManager=function(_,path) assert(closed and path==bookRoot.."/中文正文/"..files[1]);shown=true end}
package.loaded["apps/filemanager/filemanager"]={instance={familylearning={home=function() assert(shown);newHome=true end}}}
shelf.ui=reader
local entries={filemanager={icon="appbar.filebrowser"}};shelf:addToMainMenu(entries)
assert(entries.familylearning.text=="返回学习首页" and entries.filemanager.icon=="home")
entries.filemanager.callback();assert(closed and shown and newHome and readerMenuClosed)
local ordinary={ui={document={file="/mnt/us/documents/other.txt"}},home=function() end}
setmetatable(ordinary,{__index=Family});local unchanged={filemanager={icon="appbar.filebrowser",callback=function() end}}
local oldCallback=unchanged.filemanager.callback;ordinary:addToMainMenu(unchanged)
assert(unchanged.filemanager.icon=="appbar.filebrowser" and unchanged.filemanager.callback==oldCallback and unchanged.familylearning.text=="家庭学习")
print("BOOKSHELF_RETURN_HOME_PASS")
