-- Danzler Market v11.15 / mutation count range, multi-fruit selection, mutation combination modes, Giant range, fruit selection, smart resale, translucent interface, configurable AFK, training helper, free multiplier guard and live statistics.
local env=type(getgenv)=="function" and getgenv() or _G
if type(env.DanzlerMarketStop)=="function" then pcall(env.DanzlerMarketStop) end
local player=game.Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local old=pg:FindFirstChild("DanzlerMarket")
if old then old:Destroy() end
local market=game:GetService("ReplicatedStorage").EggGame.Remotes.Market
local hs=game:GetService("HttpService")
local path="DanzlerMarketV3.json"
local data=type(env.DanzlerMarketData)=="table" and env.DanzlerMarketData or {}
if type(readfile)=="function" then
    local ok,d=pcall(function() return hs:JSONDecode(readfile(path)) end)
    if ok and type(d)=="table" then data=d end
end
local history=type(data.history)=="table" and data.history or {}
local saved=type(data.settings)=="table" and data.settings or {}
local resaleRecords=type(data.resaleRecords)=="table" and data.resaleRecords or {}
local resaleEnabled=saved.resaleEnabled=="1"
local afkEnabled=saved.afkEnabled=="1"
local afkMinutes=tonumber(saved.afkMinutes) or 8
if afkMinutes~=afkMinutes or afkMinutes<1 or afkMinutes>10 or afkMinutes%1~=0 then afkMinutes=8 end
local farmEnabled=false
local statsRefreshRequested=false
local sessionStats={started=nil,petBuys=0,eggBuys=0,fruitBuys=0,spent=0,listed=0,marketCount=nil,marketAt=nil,listMs=0,buyMs=0,bonusClicks=0,chops=0,jumps=0}
local oldResaleEnabled=saved.oldResaleEnabled=="1"
local protectEnabled=saved.protectEnabled~="0"
local boxes,links={},{}
local alive,running,busy=true,false,false
local mode="idle"
local runGeneration=0
local activeSaleWorkers=0
local function on(signal,fn)
    local c=signal:Connect(fn);links[#links+1]=c;return c
end
local function new(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props) do o[k]=v end
    o.Parent=parent;return o
end
local uiTheme={
    espEnabled=false,
    smartEnabled=saved.smartEnabled~="0",smartDemand={},smartEvaluated=0,smartSkipped=0,smartForecast=0,
    base=Color3.fromRGB(13,23,28),surface=Color3.fromRGB(20,33,39),
    card=Color3.fromRGB(30,46,53),field=Color3.fromRGB(15,28,33),
    line=Color3.fromRGB(61,96,103),text=Color3.fromRGB(231,244,245),
    muted=Color3.fromRGB(157,185,190),accent=Color3.fromRGB(35,133,137),
    accentSoft=Color3.fromRGB(39,91,96),green=Color3.fromRGB(34,142,115),
    red=Color3.fromRGB(206,74,99)
}
local function glass(o,alpha,stroke)
    -- Tinted glass on containers; opaque text fields and catalog controls.
    o.BackgroundTransparency=o:IsA("Frame") and math.min(0.26,(alpha or 0.06)*2) or 0
    if stroke then new("UIStroke",o,{Color=uiTheme.line,Transparency=0.22,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}) end
end
local guiParent=pg
if type(gethui)=="function" then
    local ok,h=pcall(gethui)
    if ok and typeof(h)=="Instance" then guiParent=h end
end
local okGUI,gui=pcall(function()
    return new("ScreenGui",guiParent,{Name="DanzlerMarket",ResetOnSpawn=false,DisplayOrder=990})
end)
if not okGUI then gui=new("ScreenGui",pg,{Name="DanzlerMarket",ResetOnSpawn=false,DisplayOrder=990}) end
local panel=new("Frame",gui,{Size=UDim2.fromOffset(500,672),Position=UDim2.new(0.5,-250,0.5,-336),BackgroundColor3=uiTheme.base,BorderSizePixel=0})
new("UICorner",panel,{CornerRadius=UDim.new(0,16)})
glass(panel,0.06,true)
uiTheme.panelScale=new("UIScale",panel,{Scale=1})
uiTheme.pageViewport=new("ScrollingFrame",panel,{Position=UDim2.fromOffset(10,112),Size=UDim2.fromOffset(480,350),CanvasSize=UDim2.fromOffset(0,350),ScrollBarThickness=0,ScrollingEnabled=false,BackgroundTransparency=1,BorderSizePixel=0,ClipsDescendants=true})
local header=new("Frame",panel,{Position=UDim2.fromOffset(8,8),Size=UDim2.fromOffset(484,61),BackgroundColor3=uiTheme.surface,BorderSizePixel=0})
new("UICorner",header,{CornerRadius=UDim.new(0,12)});glass(header,0.10,true)
local function label(s,x,y,w,h)
    return new("TextLabel",panel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1,Text=s,TextColor3=uiTheme.text,TextSize=14,Font=Enum.Font.Gotham,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left})
end
local function box(key,d,x,y,w)
    local b=new("TextBox",panel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,26),Text=type(saved[key])=="string" and saved[key] or d,ClearTextOnFocus=false,BackgroundColor3=uiTheme.field,TextColor3=Color3.new(1,1,1),Font=Enum.Font.Gotham,TextSize=14,BorderSizePixel=0})
    new("UICorner",b,{CornerRadius=UDim.new(0,7)});glass(b,0.06,true)
    boxes[key]=b;return b
end
local title=label("Danzler Market  /  11.15",20,12,265,28)
title.Font=Enum.Font.GothamBold
title.TextSize=17
title.Active=true
local indicator=label("",285,12,155,28)
indicator.Font=Enum.Font.GothamBold;indicator.TextSize=12
indicator.TextXAlignment=Enum.TextXAlignment.Right
local balanceText=label("",18,42,132,23)
local profitText=label("Заработок: 0 P",151,42,183,23)
profitText.Font=Enum.Font.GothamBold
profitText.TextSize=13
local sessionStartBalance=nil
balanceText.TextColor3=Color3.fromRGB(112,235,198)
local function bodyPage()
    local p=new("Frame",uiTheme.pageViewport,{Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(480,350),BackgroundColor3=uiTheme.surface,BorderSizePixel=0,Visible=false})
    new("UICorner",p,{CornerRadius=UDim.new(0,12)});glass(p,0.10,true);return p
end
local petPage,settingsPage,resalePage=bodyPage(),bodyPage(),bodyPage()
petPage.Visible=true
local currentPage="Pet"
local function pageLabel(parent,s,x,y,w,h)
    local l=label(s,x,y,w,h);l.Parent=parent;return l
end
local function pageBox(parent,key,d,x,y,w)
    local b=box(key,d,x,y,w);b.Parent=parent;return b
end
local section=pageLabel(petPage,"Максимальная цена P  •  0 = выключено",12,5,456,22)
section.TextColor3=Color3.fromRGB(167,180,210);section.Font=Enum.Font.GothamBold
local tiers={"Common","Uncommon","Rare","Epic","Legendary","Mythic","Secret","Supreme","Celestial","Cosmic"}
local names={"Обычный","Необычный","Редкий","Эпический","Легендарный","Мифический","Секрет","Высший","Небесный","Космический"}
local short={"Обыч","Необыч","Редк","Эпик","Легенд","Миф","Секрет","Высш","Небесн","Космос"}
local rarityColors={{199,210,223},{120,219,151},{102,173,253},{177,137,255},{250,198,89},{248,120,109},{244,130,222},{163,246,126},{164,164,255},{101,220,244}}
local shortName={}
for i,t in ipairs(tiers) do
    local x=10+((i-1)%2)*233
    local y=31+math.floor((i-1)/2)*42
    local tile=new("Frame",petPage,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(227,37),BackgroundColor3=uiTheme.card,BorderSizePixel=0})
    new("UICorner",tile,{CornerRadius=UDim.new(0,8)});glass(tile,0.10,true)
    local rgb=rarityColors[i]
    local strip=new("Frame",tile,{Position=UDim2.fromOffset(4,6),Size=UDim2.fromOffset(4,25),BackgroundColor3=Color3.fromRGB(rgb[1],rgb[2],rgb[3]),BorderSizePixel=0})
    new("UICorner",strip,{CornerRadius=UDim.new(1,0)})
    local l=pageLabel(tile,names[i],14,5,123,27)
    l.TextColor3=Color3.fromRGB(rgb[1],rgb[2],rgb[3]);l.Font=Enum.Font.GothamBold
    pageBox(tile,t,t=="Secret" and "23" or "0",141,5,80)
    shortName[t]=short[i]
end
local function field(parent,key,s,d,x,y)
    pageLabel(parent,s,x,y,128,26);pageBox(parent,key,d,x+128,y,100)
end
field(petPage,"giant","Giant минимум %","0",12,246)
pageLabel(petPage,"Любые имена и мутации",253,246,214,26)
local settingsTitle=pageLabel(settingsPage,"Общие настройки покупки",12,9,456,28)
settingsTitle.Font=Enum.Font.GothamBold;settingsTitle.TextSize=17
field(settingsPage,"reserve","Резерв P","5",12,49)
field(settingsPage,"budget","Бюджет (0 = все)","0",246,49)
field(settingsPage,"limit","Лимит (0 = все)","0",12,91)
field(settingsPage,"pages","Страниц (0 = все)","0",246,91)
field(settingsPage,"delay","Пауза запросов","0.8",12,133)
field(settingsPage,"batch","Покупок за ответ","0",246,133)
field(settingsPage,"goalP","Цель баланса P","15000",12,211)
pageLabel(settingsPage,"0 = без цели",246,211,222,26).TextSize=12
field(settingsPage,"afkMinutes","AFK, минут 1–10",tostring(afkMinutes),12,244)
boxes.afkMinutes.Text=tostring(afkMinutes)

local farmStatus=pageLabel(settingsPage,"Автофарм выключен",12,315,456,29)
farmStatus.TextSize=12;farmStatus.TextColor3=Color3.fromRGB(145,198,222)
if saved.marketV7~="1" then boxes.pages.Text="0";boxes.batch.Text="0" end
if saved.fastV91~="1" then boxes.pages.Text="2";boxes.delay.Text="0.8" end
-- Upgrade the old one-shot default to continuous trading.
if saved.continuousV101~="1" and resaleEnabled and boxes.budget.Text=="23" then boxes.budget.Text="0" end
local resaleTitle=pageLabel(resalePage,"Автопродажа",12,5,456,29)
resaleTitle.Font=Enum.Font.GothamBold;resaleTitle.TextSize=17
field(resalePage,"resaleCheapMax","Покупка до P","15",12,76)
field(resalePage,"resaleCheapPrice","Продажа за P","25",246,76)
field(resalePage,"resaleCosmicPrice","Cosmic за P","280",12,115)
field(resalePage,"resaleWait","Перевыставл. сек","60",246,115)
field(resalePage,"resaleStock","Старых макс.","30",12,154)
field(resalePage,"resaleSlots","Мест (до 10)","10",246,154)
pageLabel(resalePage,"Не продавать при доходе от",12,229,212,26)
pageBox(resalePage,"protectAmount","1",226,229,83)
field(resalePage,"smartMargin","Мин. прибыль P","5",246,260)
uiTheme.smartInfo=pageLabel(resalePage,"Умная цена: ориентир по похожим лотам.",12,287,456,18)
uiTheme.smartInfo.TextSize=11;uiTheme.smartInfo.TextColor3=uiTheme.muted
local resaleStatus=pageLabel(resalePage,"Очередь: 0",12,307,456,37)
resaleStatus.TextColor3=Color3.fromRGB(112,235,198)
local units={"K","M","B","T","Qa","Qi","Sx","Sp","Oc","No","Dc","Ud","Dd","Td"}
local unitValues={}
for i,u in ipairs(units) do unitValues[u]=10^(3*i) end
local unitChoice=unitValues[saved.incomeUnit] and saved.incomeUnit or "T"
local protectUnit=unitValues[saved.protectUnit] and saved.protectUnit or "Sx"
local oldAmount=tonumber((tostring(saved.incomeAmount or "0"):gsub(",","."))) or 0
local incomeEnabled=saved.incomeEnabled=="1" or (saved.incomeEnabled==nil and oldAmount>0)
local incomePriority=saved.incomePriority=="1"
local function incomeButton(parent,s,x,y,w,h,z)
    local b=new("TextButton",parent,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),Text=s,BackgroundColor3=uiTheme.card,TextColor3=Color3.new(1,1,1),TextSize=14,Font=Enum.Font.GothamBold,BorderSizePixel=0,ZIndex=z or 2})
    new("UICorner",b,{CornerRadius=UDim.new(0,8)});glass(b,0.07,true)
    return b
end
uiTheme.switchParts={}
function uiTheme.setSwitch(b,enabled)
    local parts=uiTheme.switchParts[b]
    if not parts then
        local z=b.ZIndex or 2
        local track=new("Frame",b,{Position=UDim2.new(1,-39,0.5,-8),Size=UDim2.fromOffset(30,16),BackgroundColor3=uiTheme.field,BorderSizePixel=0,Active=false,ZIndex=z+1})
        new("UICorner",track,{CornerRadius=UDim.new(1,0)})
        local knob=new("Frame",track,{Position=UDim2.fromOffset(2,2),Size=UDim2.fromOffset(12,12),BackgroundColor3=uiTheme.muted,BorderSizePixel=0,Active=false,ZIndex=z+2})
        new("UICorner",knob,{CornerRadius=UDim.new(1,0)})
        new("UIPadding",b,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,43)})
        b.TextXAlignment=Enum.TextXAlignment.Left;b.TextSize=12
        parts={track=track,knob=knob};uiTheme.switchParts[b]=parts
    end
    b.BackgroundColor3=uiTheme.card
    parts.track.BackgroundColor3=enabled and uiTheme.green or uiTheme.field
    parts.knob.BackgroundColor3=enabled and uiTheme.text or uiTheme.muted
    parts.knob.Position=UDim2.fromOffset(enabled and 16 or 2,2)
end
uiTheme.menuCollapsed=false
uiTheme.collapseButton=incomeButton(panel,"−",446,10,34,28,5)
uiTheme.collapseButton.BackgroundColor3=uiTheme.field;uiTheme.collapseButton.TextSize=20
uiTheme.openButton=incomeButton(gui,"DM",8,0,48,34,45)
uiTheme.openButton.Position=UDim2.new(0,8,0.5,-17);uiTheme.openButton.Visible=false
uiTheme.openButton.BackgroundColor3=uiTheme.accent
function uiTheme.setMenuCollapsed(value)
    uiTheme.menuCollapsed=value;panel.Visible=not value;uiTheme.openButton.Visible=value
end
on(uiTheme.collapseButton.Activated,function() uiTheme.setMenuCollapsed(true) end)
on(uiTheme.openButton.Activated,function() uiTheme.setMenuCollapsed(false) end)
local afkButton=incomeButton(panel,"AFK",340,42,79,23)
uiTheme.afkTimer=label("ВЫКЛ",421,42,59,23)
uiTheme.afkTimer.Font=Enum.Font.GothamBold;uiTheme.afkTimer.TextSize=12
uiTheme.afkTimer.TextXAlignment=Enum.TextXAlignment.Right
local fastPreset=incomeButton(settingsPage,"Быстрый режим: 2 страницы / 0.8 с",12,177,456,32)
local farmToggle=incomeButton(settingsPage,"Автофарм: ВЫКЛ",12,281,456,29)
uiTheme.espToggle=incomeButton(settingsPage,"ESP игроков: ВЫКЛ",246,244,222,26)
local incomeToggle=incomeButton(petPage,"",12,280,228,30)
local incomeSummary=pageLabel(petPage,"",12,319,290,26)
local incomeSettings=incomeButton(petPage,"Настроить доход",300,319,168,26)
local incomeOverlay=new("Frame",panel,{Size=UDim2.new(1,0,1,0),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=0.3,BorderSizePixel=0,ZIndex=20,Active=true,Visible=false})
local incomePopup=new("Frame",incomeOverlay,{Position=UDim2.new(0.5,-236,0.5,-155),Size=UDim2.fromOffset(472,310),BackgroundColor3=uiTheme.surface,BorderSizePixel=0,ZIndex=21,Active=true})
new("UICorner",incomePopup,{CornerRadius=UDim.new(0,14)})
local function popupLabel(s,x,y,w,h)
    local l=label(s,x,y,w,h);l.Parent=incomePopup;l.ZIndex=22;return l
end
local incomeTitle=popupLabel("Фильтр по доходу питомца",16,12,440,28)
incomeTitle.Font=Enum.Font.GothamBold;incomeTitle.TextSize=18
popupLabel("Минимальный доход за секунду",16,52,290,25)
local amountBox=box("incomeAmount", "1", 16,82,440)
amountBox.Parent=incomePopup;amountBox.ZIndex=22
if oldAmount<=0 and saved.incomeEnabled==nil then amountBox.Text="1" end
popupLabel("Выбери единицу:",16,114,440,23)
local unitButtons={}
for i,u in ipairs(units) do
    local x=16+((i-1)%7)*63
    local y=142+math.floor((i-1)/7)*36
    unitButtons[u]=incomeButton(incomePopup,u,x,y,56,30,22)
end
local priorityToggle=incomeButton(incomePopup,"",16,218,440,26,22)
local incomeError=popupLabel("",16,248,440,22)
incomeError.TextColor3=Color3.fromRGB(255,170,110)
local incomeApply=incomeButton(incomePopup,"Применить",16,274,215,28,22)
local incomeOff=incomeButton(incomePopup,"Выключить фильтр",239,274,217,28,22)
local function renderIncomeUI()
    incomeToggle.Text="Фильтр по доходу"
    incomeToggle.BackgroundColor3=incomeEnabled and uiTheme.green or uiTheme.card
    incomeSummary.Text=incomeEnabled and ("Доход от "..amountBox.Text.." "..unitChoice.."/s") or "Доход: любой"
    incomeSummary.TextColor3=incomeEnabled and Color3.fromRGB(112,235,198) or Color3.fromRGB(145,171,195)
    incomeSettings.Visible=incomeEnabled
    priorityToggle.Text="Сначала высокий доход"
    uiTheme.setSwitch(incomeToggle,incomeEnabled);uiTheme.setSwitch(priorityToggle,incomePriority)
    for u,b in pairs(unitButtons) do
        b.BackgroundColor3=u==unitChoice and uiTheme.green or uiTheme.card
    end
end
renderIncomeUI()
local petTab=incomeButton(panel,"Покупка",12,76,92,31)
local settingsTab=incomeButton(panel,"Общие",396,76,92,31)
local resaleTab=incomeButton(panel,"Продажа",300,76,92,31)
local resaleToggle=incomeButton(resalePage,"",12,38,224,28)
local oldResaleToggle=incomeButton(resalePage,"",246,38,222,28)
local protectToggle=incomeButton(resalePage,"",12,194,456,28)
local protectUnitButton=incomeButton(resalePage,protectUnit.."/с · сменить",320,229,148,26)
uiTheme.smartToggle=incomeButton(resalePage,"Умная цена",12,260,224,26)
-- Catalog cards: complete category keys supplied by the player.
local extraKinds={"Egg","Fruit"}
local extraNames={
 Egg={"Seaside","Petal","Vineyard","Thornwood","Sakura","LostIdol","Ember","Canyon","Coral","Orchard","Harvest","Crystal","Lagoon","Glacier","Spirit","Thunder","Dragonfire","Sanctum","Cloudspire","Imperial","Starfall","Steam","Neon","Cyber","Mecha","Orbit","Nova","Quantum","BlackHole"},
 Fruit={"Apple","Pear","Banana","Strawberry","Grapes","Blackberry","Watermelon","Pineapple","Mango","Pepper","Durian","Dragonfruit","Golden Apple","Golden Pepper","Coral Kiwi","Spirit Plum","Storm Cherry","Crystal Pomegranate","Iron Pinecone","Brass Acorn","Neon Avocado","Plasma Lemon","Star Coconut","Zero-G Melon","Starfruit","Ember Fig","Frost Peach","Quantum Berry","Gravity Papaya"}
}
local fruitGlyph={Apple="🍎",Pear="🍐",Banana="🍌",Strawberry="🍓",Grapes="🍇",Blackberry="🫐",Watermelon="🍉",Pineapple="🍍",Mango="🥭",Pepper="🌶",Durian="🌰",Dragonfruit="🍈",["Golden Apple"]="🍏",["Golden Pepper"]="🌶",["Coral Kiwi"]="🥝",["Spirit Plum"]="🍑",["Storm Cherry"]="🍒",["Crystal Pomegranate"]="♦",["Iron Pinecone"]="◆",["Brass Acorn"]="🌰",["Neon Avocado"]="🥑",["Plasma Lemon"]="🍋",["Star Coconut"]="🥥",["Zero-G Melon"]="🍈",Starfruit="⭐",["Ember Fig"]="🔥",["Frost Peach"]="🍑",["Quantum Berry"]="🫐",["Gravity Papaya"]="🥭"}
local extraTitles={Egg="Яйца",Fruit="Фрукты"}
local extraEnabled={Egg=saved.EggEnabled=="1",Fruit=saved.FruitEnabled=="1"}
local selected={Egg={},Fruit={}}
local cards={Egg={},Fruit={}}
local catalogIcons=type(data.catalogIcons)=="table" and data.catalogIcons or {}
-- User-provided native image identifiers for all egg categories.
local eggImages={
    ["Orchard"]="rbxassetid://86982768231179",
    ["Seaside"]="rbxassetid://94440618688239",
    ["Petal"]="rbxassetid://115566934150622",
    ["Vineyard"]="rbxassetid://100495588933610",
    ["Thornwood"]="rbxassetid://117640088404057",
    ["Sakura"]="rbxassetid://84883456744501",
    ["LostIdol"]="rbxassetid://110297796940892",
    ["Canyon"]="rbxassetid://93718510824498",
    ["Lagoon"]="rbxassetid://129206243100577",
    ["Harvest"]="rbxassetid://105887877791667",
    ["Dragonfire"]="rbxassetid://106976326692191",
    ["Sanctum"]="rbxassetid://119874839820287",
    ["Cloudspire"]="rbxassetid://71300621997929",
    ["Starfall"]="rbxassetid://131416283380559",
    ["Imperial"]="rbxassetid://73423797966943",
    ["Crystal"]="rbxassetid://99591288641528",
    ["Spirit"]="rbxassetid://108644713768551",
    ["Thunder"]="rbxassetid://118884015462759",
    ["Coral"]="rbxassetid://78959141086745",
    ["Ember"]="rbxassetid://123280780704621",
    ["Glacier"]="rbxassetid://131728321874060",
    ["Nova"]="rbxassetid://89439239231024",
    ["Steam"]="rbxassetid://124869888847782",
    ["Neon"]="rbxassetid://80855416316581",
    ["Mecha"]="rbxassetid://95366217255239",
    ["Cyber"]="rbxassetid://89424378395527",
    ["Orbit"]="rbxassetid://140442605447671",
    ["Quantum"]="rbxassetid://93669926491139",
    ["BlackHole"]="rbxassetid://72094838830582",
}
for n,img in pairs(eggImages) do
    catalogIcons["Egg:"..n]={image=img,offset={0,0},size={0,0}}
end
local extraOverlay=bodyPage();extraOverlay.Visible=false
local extraPopup=new("Frame",extraOverlay,{Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(480,350),BackgroundColor3=uiTheme.surface,BorderSizePixel=0,ZIndex=2,Active=true})
new("UICorner",extraPopup,{CornerRadius=UDim.new(0,16)})
new("UIStroke",extraPopup,{Color=uiTheme.line,Thickness=1})
local extras,extraButtons,extraToggles,bulkButtons={}, {}, {}, {}
local function extraLabel(parent,s,x,y,w,h,z)
    local l=label(s,x,y,w,h);l.Parent=parent;l.ZIndex=z or 23;return l
end
local function extraBox(parent,key,d,x,y,w,z)
    local b=box(key,d,x,y,w);b.Parent=parent;b.ZIndex=z or 23;return b
end
local extraTitle=extraLabel(extraPopup,"",16,12,448,30);extraTitle.Visible=false
extraTitle.Font=Enum.Font.GothamBold;extraTitle.TextSize=19
local colors={{116,100,212},{50,153,152},{207,105,141},{219,153,82},{75,126,212},{126,166,85}}
for i,kind in ipairs(extraKinds) do
    local k=kind
    extraButtons[k]=incomeButton(panel,"",108+(i-1)*96,76,92,31)
    local page=new("Frame",extraPopup,{Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(480,350),BackgroundTransparency=1,ZIndex=22,Visible=false})
    extras[k]=page
    extraToggles[k]=incomeButton(page,"",12,7,220,29,23)
    extraBox(page,k.."BulkPrice","0",239,7,100)
    bulkButtons[k]=incomeButton(page,"Все до P",345,7,123,29,23)
    extraLabel(page,"Выбери карточки · любые мутации",12,40,310,22)
    local scroll=new("ScrollingFrame",page,{Position=UDim2.fromOffset(12,67),Size=UDim2.fromOffset(456,223),CanvasSize=UDim2.fromOffset(0,math.ceil(#extraNames[k]/3)*120),ScrollBarThickness=5,BackgroundTransparency=1,BorderSizePixel=0,ZIndex=23,ClipsDescendants=true})
    for j,n in ipairs(extraNames[k]) do
        local key=k..":"..n
        local c=colors[(j-1)%#colors+1]
        local card=new("Frame",scroll,{Position=UDim2.fromOffset(((j-1)%3)*150,math.floor((j-1)/3)*120),Size=UDim2.fromOffset(143,113),BackgroundColor3=uiTheme.card,BorderSizePixel=0,ZIndex=24})
        new("UICorner",card,{CornerRadius=UDim.new(0,10)})
        local stroke=new("UIStroke",card,{Color=uiTheme.line,Thickness=1})
        local toggle=incomeButton(card,"",5,5,133,76,25)
        toggle.BackgroundColor3=uiTheme.field
        local glyph=extraLabel(toggle,k=="Egg" and "" or (fruitGlyph[n] or "◆"),5,3,123,36,26)
        local eggShape
        if k=="Egg" then
            eggShape=new("Frame",toggle,{Position=UDim2.fromOffset(51,2),Size=UDim2.fromOffset(31,38),BackgroundColor3=Color3.fromRGB(148,132,192),BorderSizePixel=0,ZIndex=26})
            new("UICorner",eggShape,{CornerRadius=UDim.new(1,0)})
            new("UIStroke",eggShape,{Color=Color3.fromRGB(c[1],c[2],c[3]),Thickness=2})
            local band=new("Frame",eggShape,{Position=UDim2.fromOffset(4,15),Size=UDim2.fromOffset(23,10),BackgroundColor3=Color3.fromRGB(c[1],c[2],c[3]),BorderSizePixel=0,ZIndex=27})
            new("UICorner",band,{CornerRadius=UDim.new(1,0)})
        end
        glyph.TextSize=27;glyph.TextXAlignment=Enum.TextXAlignment.Center
        local picture=new("ImageLabel",toggle,{Position=UDim2.fromOffset(46,0),Size=UDim2.fromOffset(42,42),Image="",BackgroundColor3=uiTheme.field,BackgroundTransparency=1,Visible=false,ScaleType=Enum.ScaleType.Fit,ZIndex=27})
        local nm=extraLabel(toggle,n,4,41,125,32,26)
        nm.TextSize=12;nm.TextXAlignment=Enum.TextXAlignment.Center;nm.Font=Enum.Font.GothamBold
        local tick=extraLabel(toggle,"",110,2,20,20,28);tick.TextSize=16;tick.Font=Enum.Font.GothamBold
        local price=extraBox(card,key,"0",7,85,101,25)
        extraLabel(card,"P",113,85,25,26,25)
        selected[k][n]=saved[key..":selected"]=="1" or (saved[key..":selected"]==nil and (tonumber(price.Text) or 0)>0)
        cards[k][n]={toggle=toggle,price=price,stroke=stroke,tick=tick,picture=picture,glyph=glyph,eggShape=eggShape}
    end
    extraLabel(page,"Другая категория (EN)",12,292,448,22)
    extraBox(page,k.."Custom","",12,316,335)
    extraBox(page,k.."CustomPrice","0",354,316,110)
end
local extraApply=incomeButton(extraPopup,"Готово",244,605,220,34,23);extraApply.Visible=false
local iconRefresh=incomeButton(extraPopup,"Иконки",350,40,118,22,25)
local currentExtra
local function updateIconVisibility(c)
    local loaded=c.picture.IsLoaded==true and c.picture.Image~=""
    c.picture.Visible=c.picture.Image~=""
    c.glyph.Visible=not loaded
    if c.eggShape then c.eggShape.Visible=not loaded end
end
local function showCard(k,n)
    local c=cards[k][n]
    if not c then return end
    local enabled=selected[k][n]
    c.tick.Text=enabled and "✓" or "○"
    c.stroke.Color=enabled and Color3.fromRGB(113,239,165) or uiTheme.line
    c.stroke.Thickness=enabled and 2 or 1
    c.toggle.BackgroundColor3=enabled and Color3.fromRGB(34,47,52) or uiTheme.field
    local icon=catalogIcons[k..":"..n]
    if type(icon)=="table" and type(icon.image)=="string" and icon.image~="" then
        c.picture.Image=icon.image
        if type(Vector2)=="table" and type(icon.offset)=="table" and type(icon.size)=="table" then
            c.picture.ImageRectOffset=Vector2.new(icon.offset[1] or 0,icon.offset[2] or 0)
            c.picture.ImageRectSize=Vector2.new(icon.size[1] or 0,icon.size[2] or 0)
        end
        updateIconVisibility(c)
    end
end
local function renderExtra()
    for _,k in ipairs(extraKinds) do
        local enabled=extraEnabled[k]
        local count=0
        for _,n in ipairs(extraNames[k]) do
            if selected[k][n] then count=count+1 end
            showCard(k,n)
        end
        extraButtons[k].Text=extraTitles[k].." "..(enabled and tostring(count) or "—")
        extraButtons[k].BackgroundColor3=currentPage==k and uiTheme.accentSoft or uiTheme.card
        extraToggles[k].Text="Автоскупка: "..extraTitles[k]:lower()
        uiTheme.setSwitch(extraToggles[k],enabled)
        extras[k].Visible=currentExtra==k
    end
    if currentExtra then extraTitle.Text=extraTitles[currentExtra].."  /  "..#extraNames[currentExtra].." видов" end
    petTab.BackgroundColor3=currentPage=="Pet" and uiTheme.accentSoft or uiTheme.card
    settingsTab.BackgroundColor3=currentPage=="Settings" and uiTheme.accentSoft or uiTheme.card
    petPage.Visible=currentPage=="Pet";settingsPage.Visible=currentPage=="Settings"
    resalePage.Visible=currentPage=="Resale"
    resaleTab.BackgroundColor3=currentPage=="Resale" and uiTheme.accentSoft or uiTheme.card
    resaleToggle.Text=resaleEnabled and "Автопродажа: ВКЛ" or "Автопродажа: ВЫКЛ"
    oldResaleToggle.Text=oldResaleEnabled and "Старые: ВКЛ" or "Старые: ВЫКЛ"
    protectToggle.Text=protectEnabled and "Защита ценных питомцев: ВКЛ" or "Защита ценных питомцев: ВЫКЛ"
    protectToggle.BackgroundColor3=protectEnabled and uiTheme.green or uiTheme.card
    protectUnitButton.Text=protectUnit.."/с · сменить"
    oldResaleToggle.BackgroundColor3=oldResaleEnabled and Color3.fromRGB(190,112,55) or uiTheme.card
    uiTheme.setSwitch(resaleToggle,resaleEnabled);uiTheme.setSwitch(oldResaleToggle,oldResaleEnabled);uiTheme.setSwitch(protectToggle,protectEnabled)
    uiTheme.setSwitch(uiTheme.smartToggle,uiTheme.smartEnabled)
    extraOverlay.Visible=currentPage=="Egg" or currentPage=="Fruit"
    if uiTheme.findPage then
        uiTheme.findPage.Visible=currentPage=="Find"
        uiTheme.findTab.BackgroundColor3=currentPage=="Find" and uiTheme.accentSoft or uiTheme.card
    end
end
-- Reuse icons already present in the local game's UI. No asset download.
local function captureIcons()
    local m=pg:FindFirstChild("MarketMenu")
    local w=m and m:FindFirstChild("Window")
    local b=w and w:FindFirstChild("BuyPage")
    local root=b and b:FindFirstChild("Tiers")
    if not root then return 0 end
    local count=0
    for _,obj in ipairs(root:GetChildren()) do
        local k=cards.Egg[obj.Name] and "Egg" or cards.Fruit[obj.Name] and "Fruit"
        if k then
            local candidates={obj}
            for _,d in ipairs(obj:GetDescendants()) do candidates[#candidates+1]=d end
            local best,bestScore
            for _,d in ipairs(candidates) do
                if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image~="" then
                    local score=0
                    local name=d.Name:lower()
                    if name=="picture" then score=score+300000 elseif name:find("icon",1,true) or name:find("tile",1,true) then score=score+100000 end
                    if name:find("background",1,true) or name=="bg" or name:find("shine",1,true) then score=score-1000000 end
                    local sz=d.AbsoluteSize
                    if sz then score=score+math.min(sz.X*sz.Y,50000) end
                    if not bestScore or score>bestScore then best,bestScore=d,score end
                end
            end
            if best and bestScore>=0 and (k~="Egg" or best.Name=="Picture") then
                local o,z=best.ImageRectOffset,best.ImageRectSize
                catalogIcons[k..":"..obj.Name]={image=best.Image,offset={o.X,o.Y},size={z.X,z.Y}}
                count=count+1
                showCard(k,obj.Name)
            end
        end
    end
    return count
end
renderExtra()
local function btn(s,x,w,y)
    local b=new("TextButton",panel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,32),Text=s,BackgroundColor3=uiTheme.card,TextColor3=Color3.new(1,1,1),TextSize=14,Font=Enum.Font.GothamBold,BorderSizePixel=0})
    new("UICorner",b,{CornerRadius=UDim.new(0,8)});glass(b,0.06,true)
    return b
end
local check=btn("Проверить",14,146,476)
local start=btn("Запустить",168,146,476)
local statsButton=btn("Статистика",322,164,476)
statsButton.BackgroundColor3=uiTheme.accentSoft
local statsOverlay=new("Frame",gui,{Position=UDim2.new(1,-375,0,115),Size=UDim2.fromOffset(355,395),BackgroundColor3=uiTheme.base,BackgroundTransparency=0.06,BorderSizePixel=0,Active=true,Visible=false,ZIndex=40})
new("UICorner",statsOverlay,{CornerRadius=UDim.new(0,14)});glass(statsOverlay,0.06,true)
local statsWindow=statsOverlay
local function statsLabel(t,x,y,w,h)
    local l=pageLabel(statsWindow,t,x,y,w,h);l.ZIndex=42;return l
end
local statsTitle=statsLabel("Статистика",14,8,190,30)
statsTitle.Font=Enum.Font.GothamBold;statsTitle.TextSize=17;statsTitle.Active=true
statsTitle.Size=UDim2.new(1,-100,0,30)
local statsClose=incomeButton(statsWindow,"×",0,8,34,30,44)
statsClose.Position=UDim2.new(1,-45,0,8)
local statsScroll=new("ScrollingFrame",statsWindow,{Position=UDim2.fromOffset(12,47),Size=UDim2.new(1,-24,1,-94),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=42})
local statsBody=new("TextLabel",statsScroll,{Position=UDim2.fromOffset(2,0),Size=UDim2.new(1,-9,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text="",TextColor3=Color3.fromRGB(221,234,248),TextSize=14,Font=Enum.Font.Gotham,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,ZIndex=43})
local copy=incomeButton(statsWindow,"Журнал",10,0,105,28,44)
copy.Position=UDim2.new(0,10,1,-36)
local statsCopy=incomeButton(statsWindow,"Отчёт",122,0,105,28,44)
statsCopy.Position=UDim2.new(0,122,1,-36)
local statsResize=incomeButton(statsWindow,"◢",0,0,24,24,45)
statsResize.Position=UDim2.new(1,-27,1,-27);statsResize.Active=true

local activity={}
uiTheme.activityFrames={}
for i,name in ipairs({"Поиск","Покупка","Продажа"}) do
    local x=14+(i-1)*158
    local frame=new("Frame",panel,{Position=UDim2.fromOffset(x,514),Size=UDim2.fromOffset(152,26),BackgroundColor3=uiTheme.card,BorderSizePixel=0})
    new("UICorner",frame,{CornerRadius=UDim.new(0,8)});glass(frame,0.12,true)
    local l=pageLabel(frame,name..": выкл",8,1,136,24);l.TextSize=12
    activity[i]=l;uiTheme.activityFrames[i]=frame
end
local function activityText(i,s,active)
    if not alive then return end
    local l=activity[i];local value=({"Поиск","Покупка","Продажа"})[i]..": "..s
    if l.Text==value then return end
    l.Text=value
    l.TextColor3=active and Color3.fromRGB(117,222,175) or Color3.fromRGB(157,171,190)
end
local status=label("Готово",14,541,472,24)
status.TextColor3=Color3.fromRGB(111,217,222)
status.TextSize=12
local coverage=label("Категории: —",14,566,472,38)
coverage.TextSize=12
coverage.TextColor3=Color3.fromRGB(145,171,195)
local journal=label("",14,608,472,42)
journal.TextYAlignment=Enum.TextYAlignment.Top
journal.TextSize=12
local storageLabel=label("",14,649,472,18)
storageLabel.TextSize=11
storageLabel.TextColor3=Color3.fromRGB(145,171,195)
do
    local lastW,lastH=-1,-1
    local function layout()
        local cam=workspace.CurrentCamera
        if not cam then return end
        local v=cam.ViewportSize
        if v.X==lastW and v.Y==lastH then return end
        lastW,lastH=v.X,v.Y
        local top,bottom=game:GetService("GuiService"):GetGuiInset()
        local width=math.max(240,v.X-(top and top.X or 0)-(bottom and bottom.X or 0)-16)
        local height=math.max(220,v.Y-(top and top.Y or 0)-(bottom and bottom.Y or 0)-16)
        local scale=math.min(1,width/500,math.max(.45,height/410))
        uiTheme.panelScale.Scale=scale
        local h=math.min(672,math.floor(height/scale))
        local compact=h<650
        local content=compact and math.clamp(h-222,100,350) or 350
        panel.Size=UDim2.fromOffset(500,h)
        panel.Position=UDim2.fromOffset(math.max(0,(width+16-500*scale)/2),math.max(0,(height+16-h*scale)/2))
        uiTheme.pageViewport.Size=UDim2.fromOffset(480,content)
        uiTheme.pageViewport.ScrollingEnabled=content<350
        uiTheme.pageViewport.ScrollBarThickness=content<350 and 5 or 0
        local y=112+content+10
        check.Position=UDim2.fromOffset(14,y);start.Position=UDim2.fromOffset(168,y);statsButton.Position=UDim2.fromOffset(322,y)
        for i,f in ipairs(uiTheme.activityFrames) do f.Position=UDim2.fromOffset(14+(i-1)*158,y+38) end
        status.Position=UDim2.fromOffset(14,y+65)
        coverage.Position=UDim2.fromOffset(14,y+90);coverage.Visible=not compact
        journal.Position=UDim2.fromOffset(14,y+130);journal.Visible=not compact
        storageLabel.Position=UDim2.fromOffset(14,h-20);storageLabel.Visible=not compact
        if width<500 or height<450 then
            statsOverlay.Size=UDim2.fromOffset(math.min(355,width),math.min(395,height))
            statsOverlay.Position=UDim2.fromOffset(math.max(4,width-math.min(355,width)+4),8)
        end
    end
    pcall(layout)
    task.spawn(function()
        while alive do task.wait(1);if alive then pcall(layout) end end
    end)
end
local function balance()
    local x=player:GetAttribute("TimePoints")
    if type(x)=="number" and x==x and x>=0 and x<math.huge then return math.floor(x) end
end
local function refreshBalance()
    if not alive then return end
    local b=balance()
    balanceText.Text="Баланс P: "..tostring(b or "—")
    local delta=b and sessionStartBalance and b-sessionStartBalance or 0
    profitText.Text="Заработок: "..(delta>0 and "+" or "")..tostring(delta).." P"
    profitText.TextColor3=delta<0 and Color3.fromRGB(255,132,150) or delta>0 and Color3.fromRGB(113,245,190) or Color3.fromRGB(203,223,246)
end
function uiTheme.goalText(b,delta,elapsed)
    local goal=tonumber(boxes.goalP.Text) or 0
    if goal~=goal or goal>=math.huge or goal<=0 then goal=0 end
    local rate=elapsed>=60 and math.floor(delta*3600/elapsed) or nil
    local text="Темп баланса: "..(rate and tostring(rate).." P/ч" or "замер от 1 мин")
    if b and goal>0 then
        text=text.."\nЦель: "..b.." / "..math.floor(goal).." P ("..math.min(100,math.floor(b/goal*100)).."%)"
        if b>=goal then text=text.." · достигнута" elseif rate and rate>0 then text=text.." · ~"..math.ceil((goal-b)*60/rate).." мин" end
    end
    return text
end
local function statsText()
    local b=balance()
    local delta=b and sessionStartBalance and b-sessionStartBalance or 0
    local q,protected,manual=0,0,0
    for _,r in ipairs(resaleRecords) do
        if r.state=="queued" or r.state=="returning" then q=q+1
        elseif r.state=="protected" then protected=protected+1
        elseif r.state=="manual" then manual=manual+1 end
    end
    local elapsed=sessionStats.started and math.max(0,math.floor(os.clock()-sessionStats.started)) or 0
    return table.concat({
        "Заработок: "..(delta>0 and "+" or "")..delta.." P",
        "Баланс: "..tostring(b or "—").." P",
        uiTheme.goalText(b,delta,elapsed),
        "Умная цена: "..uiTheme.smartEvaluated.." оценок · "..uiTheme.smartSkipped.." пропусков",
        "Плановая маржа покупок: +"..uiTheme.smartForecast.." P (не получено)",
        "Куплено питомцев: "..sessionStats.petBuys,
        "Яиц: "..sessionStats.eggBuys.."   Фруктов: "..sessionStats.fruitBuys,
        "Потрачено: "..sessionStats.spent.." P",
        "На рынке: "..(sessionStats.marketCount and tostring(sessionStats.marketCount).." / 10 (снимок)" or "— (нет ответа рынка)"),
        "Выставлено за сеанс: "..sessionStats.listed,
        "Очередь: "..q.."   Защищено: "..protected,
        "Требуют проверки: "..manual,
        "Время: "..string.format("%02d:%02d:%02d",math.floor(elapsed/3600),math.floor(elapsed/60)%60,elapsed%60),
        "Поиск: "..math.floor(sessionStats.listMs).." мс   Покупка: "..math.floor(sessionStats.buyMs).." мс",
         "Тренировка: "..sessionStats.chops.." с   Бонусов (наж.): "..sessionStats.bonusClicks,
        "Прыжки AFK: "..sessionStats.jumps,
        "Заработок — изменение баланса с запуска."
    },"\n")
end
local function refreshStats()
    if alive and statsOverlay.Visible then statsBody.Text=statsText().."\n\nПоследние операции\n"..(journal.Text~="" and journal.Text or "—") end
end
on(statsButton.Activated,function() statsOverlay.Visible=true;statsRefreshRequested=true;refreshStats() end)
on(statsClose.Activated,function() statsOverlay.Visible=false end)
on(statsCopy.Activated,function()
    if type(setclipboard)=="function" then pcall(setclipboard,statsText()) end
end)
on(player:GetAttributeChangedSignal("TimePoints"),function() refreshBalance();refreshStats() end)
refreshBalance()
task.spawn(function()
    while alive do
        task.wait(1)
        if alive then refreshBalance();refreshStats() end
    end
end)
local function render()
    local l={}
    for i=math.max(1,#history-4),#history do
        if type(history[i])=="string" then l[#l+1]=history[i] end
    end
    journal.Text=#l>0 and table.concat(l,"\n") or "История пока пуста"
end
local function save()
    local s={}
    for k,b in pairs(boxes) do s[k]=b.Text end
    s.incomeUnit=unitChoice
    s.marketV7="1"
    s.fastV91="1"
    s.resaleEnabled=resaleEnabled and "1" or "0"
    s.smartEnabled=uiTheme.smartEnabled and "1" or "0"
    s.afkEnabled=afkEnabled and "1" or "0"
    s.oldResaleEnabled=oldResaleEnabled and "1" or "0"
    s.protectEnabled=protectEnabled and "1" or "0"
    s.protectUnit=protectUnit
    s.continuousV101="1"
    for _,k in ipairs(extraKinds) do s[k.."Enabled"]=extraEnabled[k] and "1" or "0" end
    s.incomeEnabled=incomeEnabled and "1" or "0"
    s.incomePriority=incomePriority and "1" or "0"
    for _,k in ipairs(extraKinds) do for _,n in ipairs(extraNames[k]) do
        s[k..":"..n..":selected"]=selected[k][n] and "1" or "0"
    end end
    local d={settings=s,history=history,catalogIcons=catalogIcons,resaleRecords=resaleRecords};env.DanzlerMarketData=d
    local ok=false
    if type(writefile)=="function" then
        local success,result=pcall(function() return writefile(path,hs:JSONEncode(d)) end)
        ok=success and result~=false
    end
    if alive then storageLabel.Text=ok and "Настройки сохранены" or "Настройки только в текущем сеансе" end
end
for _,b in pairs(boxes) do on(b.FocusLost,save) end
local function incomeEditable()
    if running or busy then
        status.Text="Сначала останови поиск, чтобы изменить фильтр."
        return false
    end
    return true
end
on(fastPreset.Activated,function()
    if not incomeEditable() then return end
    boxes.pages.Text="2";boxes.delay.Text="0.8";save()
    status.Text="Быстрый режим включён"
end)
for _,kind in ipairs(extraKinds) do
    local k=kind
    on(extraButtons[k].Activated,function()
        currentExtra=k;currentPage=k;pcall(captureIcons);renderExtra()
    end)
    on(extraToggles[k].Activated,function()
        if not incomeEditable() then return end
        extraEnabled[k]=not extraEnabled[k];renderExtra();save()
    end)
end
on(resaleTab.Activated,function() currentPage="Resale";currentExtra=nil;renderExtra() end)
on(resaleToggle.Activated,function()
    if not incomeEditable() then return end
    resaleEnabled=not resaleEnabled;renderExtra();save()
end)
on(uiTheme.smartToggle.Activated,function()
    if not incomeEditable() then return end
    uiTheme.smartEnabled=not uiTheme.smartEnabled;renderExtra();save()
end)
on(oldResaleToggle.Activated,function()
    if not incomeEditable() then return end
    oldResaleEnabled=not oldResaleEnabled;renderExtra();save()
    status.Text=oldResaleEnabled and "Старые: выбранные редкости; цена покупки неизвестна. Locked защищены." or "Старый инвентарь не продаётся"
end)
on(protectToggle.Activated,function()
    if not incomeEditable() then return end
    protectEnabled=not protectEnabled;renderExtra();save()
    status.Text=protectEnabled and "Защита включена — ценные и неизвестные не продаются." or "Защита отключена."
end)
on(protectUnitButton.Activated,function()
    if not incomeEditable() then return end
    local idx=1
    for i,u in ipairs(units) do if u==protectUnit then idx=i;break end end
    protectUnit=units[idx%#units+1];renderExtra();save()
end)
on(petTab.Activated,function() currentPage="Pet";currentExtra=nil;renderExtra() end)
on(settingsTab.Activated,function() currentPage="Settings";currentExtra=nil;renderExtra() end)
for _,kind in ipairs(extraKinds) do
    local k=kind
    on(bulkButtons[k].Activated,function()
        if not incomeEditable() then return end
        local p=tonumber(boxes[k.."BulkPrice"].Text)
        if not p or p<=0 or p>=math.huge or p%1~=0 then status.Text="Укажи положительную максимальную цену P";return end
        for _,n in ipairs(extraNames[k]) do
            boxes[k..":"..n].Text=tostring(p);selected[k][n]=true
        end
        extraEnabled[k]=true;renderExtra();save()
    end)
end
for _,kind in ipairs(extraKinds) do
    local k=kind
    for _,name in ipairs(extraNames[k]) do
        local n=name
        local c=cards[k][n]
        if c.picture.GetPropertyChangedSignal then
            on(c.picture:GetPropertyChangedSignal("IsLoaded"),function() updateIconVisibility(c) end)
        end
        on(c.toggle.Activated,function()
            if not incomeEditable() then return end
            selected[k][n]=not selected[k][n]
            if selected[k][n] then extraEnabled[k]=true end
            renderExtra();save()
        end)
        on(c.price.FocusLost,function()
            if (tonumber(c.price.Text) or 0)>0 then selected[k][n]=true;extraEnabled[k]=true end
            renderExtra();save()
        end)
    end
end
on(iconRefresh.Activated,function()
    local ok,n=pcall(captureIcons)
    iconRefresh.Text=ok and ("Найдено: "..n) or "Иконки недоступны"
    save()
end)
-- Capture icons as the player visits different pages of the normal market.
if pg.DescendantAdded then
    local iconPending=false
    on(pg.DescendantAdded,function(obj)
        if iconPending or not alive then return end
        if obj.Name~="Tiers" and not (obj.Parent and obj.Parent.Name=="Tiers") then return end
        iconPending=true
        task.spawn(function()
            task.wait(0.2);iconPending=false
            if alive then pcall(captureIcons);save() end
        end)
    end)
end
on(extraApply.Activated,function()
    currentPage="Pet";currentExtra=nil;renderExtra();save()
end)
local function openIncome()
    incomeError.Text=""
    incomeOverlay.Visible=true
    renderIncomeUI()
end
on(incomeToggle.Activated,function()
    if not incomeEditable() then return end
    incomeEnabled=not incomeEnabled
    if incomeEnabled then openIncome() else incomeOverlay.Visible=false end
    renderIncomeUI();save()
end)
on(incomeSettings.Activated,function()
    if incomeEditable() and incomeEnabled then openIncome() end
end)
on(amountBox.FocusLost,function() renderIncomeUI() end)
for u,b in pairs(unitButtons) do
    local chosen=u
    on(b.Activated,function()
        unitChoice=chosen;renderIncomeUI();save()
    end)
end
on(priorityToggle.Activated,function()
    incomePriority=not incomePriority;renderIncomeUI();save()
end)
on(incomeApply.Activated,function()
    local amount=tonumber((amountBox.Text:gsub(",",".")))
    if not amount or amount~=amount or amount<=0 or amount*unitValues[unitChoice]>=math.huge then
        incomeError.Text="Введи положительное число, например 2.5"
        return
    end
    incomeEnabled=true;incomeOverlay.Visible=false;renderIncomeUI();save()
end)
on(incomeOff.Activated,function()
    incomeEnabled=false;incomeOverlay.Visible=false;renderIncomeUI();save()
end)
render();save()
local function say(s)
    print("[DM11.1]",s)
    if alive and gui.Parent then status.Text=s end
end
local savePending=false
local function record(s)
    history[#history+1]=os.date("%H:%M:%S").." "..s
    while #history>60 do table.remove(history,1) end
    render()
    if not savePending then
        savePending=true
        task.spawn(function()
            task.wait(0.75)
            savePending=false
            if alive then save() end
        end)
    end
end
local function updateState()
    if not alive or not gui.Parent then return end
    if not running then for i=1,3 do activityText(i,"выкл",false) end end
    local red=uiTheme.red
    local green=uiTheme.green
    local amber=Color3.fromRGB(236,178,66)
    local normal=uiTheme.card
    if running and mode=="buy" then
        indicator.Text="РАБОТАЕТ"
        indicator.TextColor3=green
        start.Text="Остановить"
        start.BackgroundColor3=red
        check.Text="Проверить"
        check.BackgroundColor3=normal
    elseif running and mode=="waiting" then
        indicator.Text="ОЖИДАЕТ P"
        indicator.TextColor3=amber
        start.Text="Остановить"
        start.BackgroundColor3=red
        check.Text="Проверить"
        check.BackgroundColor3=normal
    elseif running and mode=="preview" then
        indicator.Text="ПРОВЕРКА"
        indicator.TextColor3=amber
        start.Text="Остановить"
        start.BackgroundColor3=red
        check.Text="Остановить"
        check.BackgroundColor3=amber
    elseif busy or activeSaleWorkers>0 then
        indicator.Text="ОСТАНОВКА"
        indicator.TextColor3=amber
        start.Text="Подожди..."
        start.BackgroundColor3=normal
        check.Text="Подожди..."
        check.BackgroundColor3=normal
    else
        indicator.Text="ОСТАНОВЛЕН"
        indicator.TextColor3=red
        start.Text="Запустить"
        start.BackgroundColor3=uiTheme.accent
        check.Text="Проверить"
        check.BackgroundColor3=normal
    end
end
local function stop(s)
    running=false
    updateState()
    say(s)
    if alive then save() end
end
do
    local tags={}
    uiTheme.clearEsp=function()
        for p,tag in pairs(tags) do pcall(function() tag:Destroy() end);tags[p]=nil end
    end
    local function renderEsp()
        uiTheme.espToggle.Text=uiTheme.espEnabled and "ESP игроков: ВКЛ" or "ESP игроков: ВЫКЛ"
        uiTheme.setSwitch(uiTheme.espToggle,uiTheme.espEnabled)
    end
    renderEsp()
    on(uiTheme.espToggle.Activated,function()
        uiTheme.espEnabled=not uiTheme.espEnabled;renderEsp()
        if not uiTheme.espEnabled then uiTheme.clearEsp() end
    end)
    task.spawn(function()
        while alive do
            if uiTheme.espEnabled then
                pcall(function()
                    local char=player.Character
                    local me=char and char:FindFirstChild("HumanoidRootPart")
                    local seen={}
                    if me then
                        for _,p in ipairs(game.Players:GetPlayers()) do
                            local c=p.Character
                            local root=c and c:FindFirstChild("HumanoidRootPart")
                            if p~=player and root then
                                local distance=(me.Position-root.Position).Magnitude
                                if distance<=300 then
                                    seen[p]=true
                                    local tag=tags[p]
                                    if not tag then
                                        tag=new("BillboardGui",pg,{Name="DanzlerMarketESP",Adornee=root,AlwaysOnTop=true,MaxDistance=300,Size=UDim2.fromOffset(152,26),StudsOffsetWorldSpace=Vector3.new(0,3.3,0)})
                                        tags[p]=tag
                                        local l=new("TextLabel",tag,{Name="Text",Size=UDim2.new(1,0,1,0),BackgroundColor3=uiTheme.base,BackgroundTransparency=.15,TextColor3=uiTheme.text,TextSize=12,Font=Enum.Font.GothamBold,TextStrokeTransparency=.9,Text="",BorderSizePixel=0})
                                        new("UICorner",l,{CornerRadius=UDim.new(0,6)})
                                        new("UIStroke",l,{Color=uiTheme.accent,Thickness=1})
                                    end
                                    tag.Adornee=root
                                    local label=tag:FindFirstChild("Text")
                                    if label then label.Text=p.Name.."  ·  "..math.floor(distance).." st" end
                                end
                            end
                        end
                    end
                    for p,tag in pairs(tags) do if not seen[p] then tag:Destroy();tags[p]=nil end end
                end)
            end
            task.wait(.35)
        end
        uiTheme.clearEsp()
    end)
end
local function cleanup()
    if alive then save() end
    alive=false;running=false
    if uiTheme.clearEsp then uiTheme.clearEsp() end
    if uiTheme.treeFarmClose then uiTheme.treeFarmClose() end
    for _,c in ipairs(links) do pcall(function() c:Disconnect() end) end
    if gui.Parent then gui:Destroy() end
end
env.DanzlerMarketStop=cleanup
on(gui.Destroying,function()
    alive=false;running=false
    if uiTheme.clearEsp then uiTheme.clearEsp() end
    if uiTheme.treeFarmClose then uiTheme.treeFarmClose() end
    for _,c in ipairs(links) do pcall(function() c:Disconnect() end) end
end)
local inputService=game:GetService("UserInputService")
-- The independent statistics window remains visible when Right Shift hides the main panel.
do
    local action,origin,position,size,touch
    local function begin(kind,i)
        if i.UserInputType~=Enum.UserInputType.MouseButton1 and i.UserInputType~=Enum.UserInputType.Touch then return end
        action=kind;origin=i.Position;position=statsOverlay.AbsolutePosition;size=statsOverlay.AbsoluteSize;touch=i
    end
    on(statsTitle.InputBegan,function(i) begin("drag",i) end)
    on(statsResize.InputBegan,function(i) begin("resize",i) end)
    on(inputService.InputChanged,function(i)
        if not action or (i.UserInputType~=Enum.UserInputType.MouseMovement and i~=touch) then return end
        local d=i.Position-origin
        local cam=workspace.CurrentCamera
        local v=cam and cam.ViewportSize or Vector2.new(1920,1080)
        if action=="drag" then
            statsOverlay.Position=UDim2.fromOffset(math.clamp(position.X+d.X,0,math.max(0,v.X-80)),math.clamp(position.Y+d.Y,0,math.max(0,v.Y-65)))
        else
            statsOverlay.Size=UDim2.fromOffset(math.clamp(size.X+d.X,250,math.max(250,v.X-position.X)),math.clamp(size.Y+d.Y,175,math.max(175,v.Y-position.Y-36)))
        end
    end)
    on(inputService.InputEnded,function(i)
        if action and (i.UserInputType==Enum.UserInputType.MouseButton1 or i==touch) then action=nil;touch=nil end
    end)
end
local afkInterval=afkMinutes*60
local nextAfkAt=os.clock()+afkInterval
local function renderAfk()
    local left=math.max(0,math.ceil(nextAfkAt-os.clock()))
    afkButton.Text="AFK"
    uiTheme.setSwitch(afkButton,afkEnabled)
    uiTheme.afkTimer.Text=afkEnabled and string.format("%02d:%02d",math.floor(left/60),left%60) or "ВЫКЛ"
    uiTheme.afkTimer.TextColor3=afkEnabled and uiTheme.green or uiTheme.muted
end
renderAfk()
on(afkButton.Activated,function()
    afkEnabled=not afkEnabled;nextAfkAt=os.clock()+afkInterval;renderAfk();save()
    print("[AFK]",afkEnabled and ("ON — periodic jump every "..afkMinutes.." minutes") or "OFF")
end)
on(boxes.afkMinutes.FocusLost,function()
    local n=tonumber(boxes.afkMinutes.Text)
    if n and n==n and n%1==0 and n>=1 and n<=10 then
        afkMinutes=n;afkInterval=n*60;nextAfkAt=os.clock()+afkInterval
    end
    boxes.afkMinutes.Text=tostring(afkMinutes);renderAfk();save()
end)
-- Independent periodic timer; manual movement and synthetic clicks never reset it.
task.spawn(function()
    while alive do
        task.wait(1)
        if alive and afkEnabled then
            if os.clock()>=nextAfkAt then
                local ok,didJump=pcall(function()
                    local char=player.Character
                    local h=char and char:FindFirstChildOfClass("Humanoid")
                    if not h or h.Health<=0 then return false end
                    h.Jump=true
                    if not h.Sit and h.FloorMaterial~=Enum.Material.Air then
                        pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end)
                    end
                    return true
                end)
                if ok and didJump then
                    nextAfkAt=os.clock()+afkInterval
                    sessionStats.jumps=sessionStats.jumps+1
                    print("[AFK] Periodic jump requested")
                else
                    nextAfkAt=os.clock()+2
                    if not ok then print("[AFK] Movement unavailable:",didJump) end
                end
            end
            renderAfk()
        end
    end
end)
-- Resolve the current plot by TrainingSign.OwnerUserId; never store coordinates.
local farmInput, farmAttemptSpot, farmAttemptChar
local bonusSeen=setmetatable({},{__mode="k"})
local lastFarmLog=-100
local farmNextTravel=0
local farmAttemptAt=nil
local farmTravelState="idle"
local lastTrainingTick=0
local function farmControls()
    farmToggle.Text=farmEnabled and "Автофарм: ВКЛ" or "Автофарм: ВЫКЛ"
    uiTheme.setSwitch(farmToggle,farmEnabled)
end
local function ownTraining()
    local plots=workspace:FindFirstChild("Plots")
    if not plots then return nil,"Базы ещё загружаются" end
    local own
    for _,plot in ipairs(plots:GetChildren()) do
        local base=plot:FindFirstChild("Base")
        local training=base and base:FindFirstChild("Training")
        local sign=training and training:FindFirstChild("TrainingSign")
        if sign and tonumber(sign:GetAttribute("OwnerUserId"))==player.UserId then
            if own then return nil,"Найдено несколько своих баз" end
            own=training
        end
    end
    if not own then return nil,"Своя база пока не найдена" end
    local spot=own:FindFirstChild("TrainingSpot")
    if not spot or not (spot:IsA("BasePart") or spot:IsA("Model")) then return nil,"Точка тренировки не загружена" end
    return spot,nil,own:FindFirstChild("TrainingPad")
end
local function spotFrame(spot)
    return spot:IsA("BasePart") and spot.CFrame or spot:GetPivot()
end
local function trainingHere(spot)
    if not spot or player:GetAttribute("Training")~=true then return false end
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    return root~=nil and (root.Position-spotFrame(spot).Position).Magnitude<=12
end
farmControls()
on(farmToggle.Activated,function()
    if uiTheme.treeFarmActive then farmStatus.Text="Сначала останови рубку деревьев";return end
    farmEnabled=not farmEnabled;farmControls()
    farmAttemptAt=nil;farmAttemptSpot=nil;farmAttemptChar=nil;farmTravelState="idle";farmNextTravel=0
    if farmEnabled then
        local ok,v=pcall(function() return game:GetService("VirtualInputManager") end)
        farmInput=ok and v or nil
        if trainingHere(ownTraining()) then farmStatus.Text="Тренировка активна • своя база"
        else farmStatus.Text="Возврат к тренировочному дереву…" end
    else farmStatus.Text="Автофарм выключен" end
end)
local function shown(o)
    local n=o
    while n and n~=pg do
        if n:IsA("GuiObject") and not n.Visible then return false end
        if n:IsA("LayerCollector") and not n.Enabled then return false end
        n=n.Parent
    end
    return n==pg
end
local function freeMultiplier(button)
    if not button or not button:IsA("GuiButton") or not shown(button) or button.Interactable==false then return nil end
    local body=button:FindFirstChild("Body")
    local disc=body and body:FindFirstChild("Disc")
    local times=disc and disc:FindFirstChild("Times")
    if not times or not (times:IsA("TextLabel") or times:IsA("TextButton")) or not shown(times) then return nil end
    local text=times.Text
    if type(text)~="string" then return nil end
    local n=tonumber(text:gsub("×","x"):gsub(",","."):match("^%s*[xX]%s*(%d+%.?%d*)%s*$"))
    if not n or n<=1 or n>5 then return nil,"неразрешённый множитель" end
    -- Even a small multiplier can be paid. Reject price nodes and any nonempty price text.
    if body:FindFirstChild("Price") then return nil,"указана цена" end
    for _,d in ipairs(body:GetDescendants()) do
        if d~=times and shown(d) then
            local name=d.Name:lower()
            if name:find("robux",1,true) or name:find("price",1,true) or name:find("cost",1,true) or name:find("purchase",1,true) or name:find("product",1,true) then return nil end
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and type(d.Text)=="string" then
                local t=d.Text:lower()
                if t:find("robux",1,true) or t:find("робук",1,true) or t:find("Ⓡ",1,true) or t:find("r$",1,true) or t:match("%d") then return nil end
            end
        end
    end
    return text
end
local function coveredBy(o,x,y)
    if not o.Visible then return false end
    local p,s=o.AbsolutePosition,o.AbsoluteSize
    return p and s and x>=p.X and x<=p.X+s.X and y>=p.Y and y<=p.Y+s.Y
end
local function pressNative(button,verify,anchor)
    if not farmInput then return false,"автонажатие недоступно" end
    if not button or not shown(button) or button.Interactable==false then return false,"кнопка скрыта" end
    anchor=anchor or button
    local gs=game:GetService("GuiService")
    if gs.MenuIsOpen then return false,"закрой меню Roblox" end
    local consoleOk,consoleOpen=pcall(function() return game:GetService("StarterGui"):GetCore("DevConsoleVisible") end)
    if consoleOk and consoleOpen then return false,"закрой F9" end
    local inset=gs:GetGuiInset()
    local curtain=pg:FindFirstChild("CurtainFade")
    local fade=curtain and curtain:FindFirstChild("Frame")
    local function hitTarget(x,y)
        if coveredBy(panel,x,y) or coveredBy(statsOverlay,x,y) or coveredBy(uiTheme.openButton,x,y) then return false,"наше меню" end
        local top
        for _,hit in ipairs(pg:GetGuiObjectsAtPosition(x,y) or {}) do
            if not (hit==fade and hit:IsA("Frame") and hit.Active==false) then top=hit;break end
        end
        if not top then return false,"кнопка не найдена в точке" end
        if top~=button and not top:IsDescendantOf(button) then return false,"перекрыта: "..top.Name end
        return true
    end
    local points={{.5,.5},{.28,.5},{.72,.5},{.5,.28},{.5,.72},{.28,.28},{.72,.28},{.28,.72},{.72,.72}}
    local function findPoint()
        local pos,size=anchor.AbsolutePosition,anchor.AbsoluteSize
        if not pos or not size or size.X<2 or size.Y<2 then return nil,nil,"нет размера кнопки" end
        local why,coverPanel,coverStats,coverOpen
        for _,uv in ipairs(points) do
            local x,y=math.floor(pos.X+size.X*uv[1]),math.floor(pos.Y+size.Y*uv[2])
            coverPanel=coverPanel or coveredBy(panel,x,y)
            coverStats=coverStats or coveredBy(statsOverlay,x,y)
            coverOpen=coverOpen or coveredBy(uiTheme.openButton,x,y)
            local ok,reason=hitTarget(x,y)
            if ok then return x,y end
            why=reason
        end
        return nil,nil,why,coverPanel,coverStats,coverOpen
    end
    local hidden={}
    local listener,mouseListener
    local observed
    local function restore()
        for _,o in ipairs(hidden) do pcall(function() if o.Parent then
            if o==panel then o.Visible=not uiTheme.menuCollapsed elseif o==uiTheme.openButton then o.Visible=uiTheme.menuCollapsed else o.Visible=true end
        end end) end
        hidden={}
    end
    local sx,sy,down
    local ran,result,detail=pcall(function()
        local x,y,why,overPanel,overStats,overOpen=findPoint()
        if not x and (overPanel or overStats or overOpen) then
            -- Yield only our own overlapping windows for the duration of this click.
            if overPanel and panel.Visible then hidden[#hidden+1]=panel;panel.Visible=false end
            if overStats and statsOverlay.Visible then hidden[#hidden+1]=statsOverlay;statsOverlay.Visible=false end
            if overOpen and uiTheme.openButton.Visible then hidden[#hidden+1]=uiTheme.openButton;uiTheme.openButton.Visible=false end
            task.wait()
            x,y,why=findPoint()
        end
        if not x then return false,why end
        if not verify() or gs.MenuIsOpen or not hitTarget(x,y) then return false,"содержимое изменилось" end
        sx,sy=x+inset.X,y+inset.Y
        pcall(function() listener=button.Activated:Connect(function() observed="Activated" end) end)
        pcall(function() mouseListener=button.MouseButton1Click:Connect(function() observed=observed or "MouseButton1Click" end) end)
        down=true
        farmInput:SendMouseButtonEvent(sx,sy,0,true,game,0)
        task.wait(0.035)
        -- The popup can move during its entrance animation. Release over the
        -- same verified free button if its old position is no longer usable.
        if verify() and not hitTarget(x,y) then
            local nx,ny=findPoint()
            if nx then sx,sy=nx+inset.X,ny+inset.Y end
        end
        farmInput:SendMouseButtonEvent(sx,sy,0,false,game,0)
        down=false
        restore()
        task.wait(0.06)
        print("[FREE BONUS INPUT] GUI",x,y,"SCREEN",sx,sy,"event",observed or "none")
        return true,observed or "ввод отправлен; событие не получено"
    end)
    if down then pcall(function() farmInput:SendMouseButtonEvent(sx,sy,0,false,game,0) end) end
    restore()
    if listener then pcall(function() listener:Disconnect() end) end
    if mouseListener then pcall(function() mouseListener:Disconnect() end) end
    if not ran then return false,"виртуальный ввод: "..tostring(result) end
    return result,detail
end
local function pressBonusSignal(button,signalName,verify)
    if not verify() then return false,"бонус изменился" end
    local signal=button[signalName]
    if not signal then return false,"нет события "..signalName end
    local connections
    if type(getconnections)=="function" then
        local ok,c=pcall(getconnections,signal)
        if ok and type(c)=="table" then
            connections=c
            if #c==0 then return false,"нет обработчика "..signalName end
        end
    end
    if not verify() then return false,"бонус изменился" end
    if type(firesignal)=="function" then
        local ok,err
        if signalName=="Activated" then ok,err=pcall(firesignal,signal,nil,1)
        else ok,err=pcall(firesignal,signal) end
        if ok then return true,signalName end
        print("[FREE BONUS] signal failed",signalName,tostring(err))
    end
    -- Some clients expose a Fire method on a single GUI connection.
    if connections and #connections==1 then
        local c=connections[1]
        local ok,fire=pcall(function() return c.Fire end)
        if ok and type(fire)=="function" and verify() then
            local called
            if signalName=="Activated" then called=pcall(fire,c,nil,1)
            else called=pcall(fire,c) end
            if called then return true,signalName..".Fire" end
        end
    end
    return false,"событие недоступно: "..signalName
end
local function attemptBonus(b,mult,step)
    local function verify()
        return alive and farmEnabled and trainingHere(ownTraining()) and freeMultiplier(b)==mult
    end
    if not verify() then return false,"бонус изменился" end
    if step==7 then return pressBonusSignal(b,"MouseButton1Click",verify) end
    if step==8 then return pressBonusSignal(b,"Activated",verify) end
    local body=b:FindFirstChild("Body")
    local disc=body and body:FindFirstChild("Disc")
    local anchor=step%2==0 and disc or b
    local sz=anchor and anchor.AbsoluteSize
    if not sz or sz.X<2 or sz.Y<2 then anchor=anchor==b and disc or b end
    local ok,result,why=pcall(pressNative,b,verify,anchor)
    if not ok then return false,"виртуальный ввод недоступен" end
    return result,why or (result and "виртуальный клик" or "нажатие отклонено")
end
local function baseButton()
    local travel=pg:FindFirstChild("Travel")
    local buttons=travel and travel:FindFirstChild("Buttons")
    local base=buttons and buttons:FindFirstChild("Base")
    local b=base and base:FindFirstChild("Button")
    if b and b:IsA("GuiButton") then return b end
end
local function returnTree(now,spot,why,pad)
    local char=player.Character
    if farmAttemptSpot~=spot or farmAttemptChar~=char then
        farmTravelState="idle";farmAttemptAt=nil
    end
    if farmTravelState=="verify" then
        if now-farmAttemptAt<5 then return "Проверка телепорта к дереву…" end
        farmTravelState="rejected"
        print("[FARM] Training not confirmed after teleport")
    end
    if farmTravelState=="rejected" then return "Сервер не подтвердил телепорт • выкл/вкл для повтора" end
    if now<farmNextTravel then return why or "Ожидание возврата…" end
    if spot then
        local h=char and char:FindFirstChildOfClass("Humanoid")
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not h or h.Health<=0 or not root then return "Ожидание персонажа" end
        local target=spotFrame(spot)
        local log=spot.Parent and spot.Parent:FindFirstChild("TrainingLog")
        if log and (log:IsA("Model") or log:IsA("BasePart")) then
            local centre=spotFrame(log).Position
            local offset=Vector3.new(target.Position.X-centre.X,0,target.Position.Z-centre.Z)
            if offset.Magnitude<0.15 and pad and pad:IsA("BasePart") then
                offset=Vector3.new(pad.Position.X-centre.X,0,pad.Position.Z-centre.Z)
            end
            if offset.Magnitude<0.15 then
                local forward=target.LookVector
                offset=Vector3.new(-forward.X,0,-forward.Z)
            end
            if offset.Magnitude>=0.15 then
                local radius=tonumber(log:GetAttribute("LogRadius")) or 2.8
                local minimum=math.clamp(radius+2.5,4,8)
                local current=Vector3.new(target.Position.X-centre.X,0,target.Position.Z-centre.Z).Magnitude
                local extra=math.max(0,minimum-current)
                target=target+offset.Unit*extra
            end
        end
        -- Use the pad surface instead of spawning into the log.
        local clearance=math.max(2.5,h.HipHeight+root.Size.Y/2)+0.35
        local y=target.Position.Y
        if pad and pad:IsA("BasePart") and math.abs(pad.Position.Y-y)<=8 then
            y=math.max(y,pad.Position.Y+pad.Size.Y/2+clearance)
        else
            y=y+clearance
        end
        target=target+Vector3.new(0,y-target.Position.Y,0)
        -- Recheck ownership against the live hierarchy immediately before moving.
        if ownTraining()~=spot then return "База изменилась; повторный поиск" end
        farmAttemptAt=now;farmAttemptSpot=spot;farmAttemptChar=char;farmTravelState="verify"
        char:PivotTo(target*root.CFrame:ToObjectSpace(char:GetPivot()))
        print("[FARM] Teleport to own TrainingSpot:",spot:GetFullName())
        return "Телепорт к своему дереву…"
    end
    -- In a streamed world the plot may only appear after the normal Base travel.
    local b=baseButton()
    farmNextTravel=now+8
    if not b then return why or "Кнопка «База» не найдена" end
    local ok,blocked=pressNative(b,function() return baseButton()==b and not ownTraining() end)
    if ok then return "База • ожидаю загрузку дерева…" end
    return (why or "База")..": "..tostring(blocked)
end
task.spawn(function()
    while alive do
        if farmEnabled then
            local ok,err=pcall(function()
                local now=os.clock()
                local spot,why,pad=ownTraining()
                if not trainingHere(spot) then
                    if lastTrainingTick>0 and now-lastTrainingTick<1.2 then return end
                    farmStatus.Text=returnTree(now,spot,why,pad)
                    return
                end
                farmTravelState="idle";farmNextTravel=now+1.2
                if now-lastTrainingTick>=1 then
                    sessionStats.chops=sessionStats.chops+1;lastTrainingTick=now
                end
                local reason
                local pops=pg:FindFirstChild("TrainPops")
                local seen={}
                if pops then
                    for _,pop in ipairs(pops:GetChildren()) do
                        local b=pop.Name=="Pop" and pop:FindFirstChild("Button")
                        if b then
                            local mult,why=freeMultiplier(b)
                            if mult then
                                seen[b]=true
                                local r=bonusSeen[b]
                                if not r or r.mult~=mult then
                                    r={mult=mult,step=0,nextAt=0,counted=false};bonusSeen[b]=r
                                end
                                if r.step<8 and now>=r.nextAt then
                                    r.step=r.step+1
                                    local pressed,method=attemptBonus(b,mult,r.step)
                                    local confirmed=pressed and (method=="Activated" or method=="MouseButton1Click" or not shown(b))
                                    if not pressed and (method=="нет размера кнопки" or method=="закрой F9" or method=="закрой меню Roblox") then
                                        r.step=r.step-1;r.nextAt=os.clock()+0.2
                                    else
                                        r.nextAt=os.clock()+(confirmed and 0.7 or 0.18)
                                    end
                                    if confirmed and not r.counted then
                                        r.counted=true;sessionStats.bonusClicks=sessionStats.bonusClicks+1
                                    end
                                    print("[FREE BONUS]",mult,"attempt",r.step,tostring(method),"sent",pressed)
                                    reason=confirmed and ("нажат "..mult) or method
                                    if pressed then break end
                                elseif r.step>=8 and now>=r.nextAt then
                                    r.step=0;r.nextAt=now+0.6
                                    reason="бонус "..mult.." остался • повторяю"
                                end
                            elseif why then reason=reason or why end
                        end
                    end
                end
                for b,r in pairs(bonusSeen) do
                    if not seen[b] and freeMultiplier(b)~=r.mult then bonusSeen[b]=nil end
                end
                farmStatus.Text="Тренировка активна | "..(reason or ("Нажатий: "..sessionStats.bonusClicks))
            end)
            if not ok and os.clock()-lastFarmLog>5 then
                lastFarmLog=os.clock();farmStatus.Text="Автофарм: действие недоступно (F9)"
                print("[FARM]",tostring(err))
            end
        end
        task.wait(0.15)
    end
end)
on(inputService.InputBegan,function(i,p)
    if not p and i.KeyCode==Enum.KeyCode.RightShift then uiTheme.setMenuCollapsed(not uiTheme.menuCollapsed) end
end)
local dragStart, panelStart, dragType, touchInput
on(title.InputBegan,function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        dragStart=i.Position
        panelStart=panel.Position
        dragType=i.UserInputType
        touchInput=i
    end
end)
on(inputService.InputChanged,function(i)
    if not dragStart then return end
    if (dragType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)
        or (dragType==Enum.UserInputType.Touch and i==touchInput) then
        local d=i.Position-dragStart
        local cam=workspace.CurrentCamera
        local v=cam and cam.ViewportSize
        if v then
            local x=panelStart.X.Scale*v.X+panelStart.X.Offset+d.X
            local y=panelStart.Y.Scale*v.Y+panelStart.Y.Offset+d.Y
            panel.Position=UDim2.fromOffset(math.clamp(x,0,math.max(0,v.X-80)),math.clamp(y,0,math.max(0,v.Y-75)))
        else panel.Position=UDim2.new(panelStart.X.Scale,panelStart.X.Offset+d.X,panelStart.Y.Scale,panelStart.Y.Offset+d.Y) end
    end
end)
on(inputService.InputEnded,function(i)
    if dragStart and ((dragType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseButton1) or i==touchInput) then
        dragStart=nil;touchInput=nil
    end
end)
on(copy.Activated,function()
    if type(setclipboard)=="function" then
        local ok=pcall(setclipboard,table.concat(history,"\n"))
        say(ok and "Журнал скопирован" or "Не удалось скопировать")
    else say("Буфер обмена недоступен") end
end)
local function int(s)
    local n=tonumber(s)
    if n and n>=0 and n<math.huge and n%1==0 then return n end
end
-- Numerical market income data supplied by the user (current game tables).
local incomeBase={
    ["Chicken"]={"Common",10},
    ["Pigeon"]={"Common",11.5},
    ["Hamster"]={"Common",13.5},
    ["Bunny"]={"Common",16},
    ["Frog"]={"Common",19},
    ["Hedgehog"]={"Common",22.5},
    ["Goat"]={"Uncommon",250},
    ["Cow"]={"Uncommon",287.5},
    ["Cat"]={"Uncommon",337.5},
    ["Goldenretriver"]={"Uncommon",400},
    ["Pig"]={"Uncommon",475},
    ["Sheep"]={"Uncommon",562.5},
    ["Llama"]={"Rare",6000},
    ["Zebra"]={"Rare",6899.999999999999},
    ["Kangaroo"]={"Rare",8100.000000000001},
    ["Wolf"]={"Rare",9600},
    ["Capybara"]={"Rare",11400},
    ["Panda"]={"Rare",13500},
    ["Bear"]={"Epic",120000},
    ["Gorilla"]={"Epic",138000},
    ["Tiger"]={"Epic",162000},
    ["Lion"]={"Epic",192000},
    ["Crocodile"]={"Epic",228000},
    ["Rhino"]={"Epic",270000},
    ["Elephant"]={"Legendary",2500000},
    ["Mamoth"]={"Legendary",2875000},
    ["Spinosaurus"]={"Legendary",3375000},
    ["T-rex"]={"Legendary",4000000},
    ["Triceratops"]={"Legendary",4750000},
    ["Saber Tiger"]={"Legendary",5625000},
    ["Kitsune"]={"Mythic",60000000},
    ["Unicorn"]={"Mythic",69000000},
    ["Pegasus"]={"Mythic",81000000},
    ["Griffin"]={"Mythic",96000000},
    ["Sphinx"]={"Mythic",114000000},
    ["Yeti"]={"Mythic",135000000},
    ["Minotaur"]={"Secret",1500000000},
    ["Manticore"]={"Secret",1725000000},
    ["Cerberus"]={"Secret",2025000000},
    ["Hydra"]={"Secret",2400000000},
    ["Kraken"]={"Secret",2850000000},
    ["Basilisk"]={"Secret",3375000000},
    ["Thunderbird"]={"Supreme",40000000000},
    ["Simurgh"]={"Supreme",46000000000},
    ["Firephoenix"]={"Supreme",54000000000},
    ["Classicdragon"]={"Supreme",64000000000},
    ["Leviathan"]={"Supreme",76000000000},
    ["Fenrir"]={"Supreme",90000000000},
    ["Azure Dragon"]={"Celestial",1000000000000},
    ["White Tiger"]={"Celestial",1150000000000},
    ["Vermilion Bird"]={"Celestial",1350000000000},
    ["Black Tortoise"]={"Celestial",1600000000000},
    ["Qilin"]={"Celestial",1900000000000},
    ["Yellow Dragon"]={"Celestial",2250000000000},
    ["Void Megalodon"]={"Cosmic",25000000000000},
    ["Nebula Serpent"]={"Cosmic",28750000000000},
    ["Solar Scarab"]={"Cosmic",33750000000000},
    ["Eclipse Dragon"]={"Cosmic",40000000000000},
    ["Aurora Mantis"]={"Cosmic",47500000000000},
    ["Galaxy Colossus"]={"Cosmic",56250000000000},
    ["Clockwork Fox"]={"Legendary",6250000000000},
    ["Brass Owl"]={"Mythic",12500000000000},
    ["Copper Komodo"]={"Secret",25000000000000},
    ["Gearhorn Ram"]={"Supreme",50000000000000},
    ["Piston Moose"]={"Celestial",100000000000000},
    ["Brass Behemoth"]={"Cosmic",200000000000000},
    ["Neon Lynx"]={"Legendary",25000000000000},
    ["Cyber Raven"]={"Mythic",50000000000000},
    ["Chrome Cobra"]={"Secret",100000000000000},
    ["Holo Manta"]={"Supreme",200000000000000},
    ["Cyber Gargoyle"]={"Celestial",400000000000000},
    ["Glitch Wyrm"]={"Cosmic",800000000000000},
    ["Mecha Hound"]={"Legendary",100000000000000},
    ["Strike Wasp"]={"Mythic",200000000000000},
    ["Bulwark Pangolin"]={"Secret",400000000000000},
    ["Siege Stegosaur"]={"Supreme",800000000000000},
    ["Fortress Crab"]={"Celestial",1600000000000000},
    ["Omega Dragon"]={"Cosmic",3200000000000000},
    ["Overload Raiju"]={"Legendary",400000000000000},
    ["Codex Coatl"]={"Mythic",800000000000000},
    ["Firewall Komainu"]={"Secret",1600000000000000},
    ["Prototype Sleipnir"]={"Supreme",3200000000000000},
    ["Root Stag"]={"Celestial",6400000000000000},
    ["Mainframe Dragon"]={"Cosmic",1.28e+16},
    ["Ramjet Aries"]={"Legendary",1600000000000000},
    ["Apogee Griffin"]={"Mythic",3200000000000000},
    ["Scorpius Lancer"]={"Secret",6400000000000000},
    ["Ursa Dreadnought"]={"Supreme",1.28e+16},
    ["Atlas Behemoth"]={"Celestial",2.56e+16},
    ["Supernova Phoenix"]={"Cosmic",5.12e+16},
    ["Fractal Raptor"]={"Legendary",6400000000000000},
    ["Superposition Panther"]={"Mythic",1.28e+16},
    ["Tesseract Rhino"]={"Secret",2.56e+16},
    ["Singularity Silverback"]={"Supreme",5.12e+16},
    ["Wavefunction Kraken"]={"Celestial",1.024e+17},
    ["Singularity Hydra"]={"Cosmic",2.048e+17},
    ["Comet Jackal"]={"Legendary",2.56e+16},
    ["Moonbone Vulture"]={"Mythic",5.12e+16},
    ["Graviton Bull"]={"Secret",1.02e+17},
    ["Planetback Turtle"]={"Supreme",2.05e+17},
    ["Starlure Anglerfish"]={"Celestial",4.1e+17},
    ["Black Hole Cyclops"]={"Cosmic",8.19e+17},
    ["Snowy Owl"]={"Secret",1500000000},
    ["Blizzard Seal"]={"Celestial",1000000000000},
    ["Crystal Dragon"]={"Celestial",1000000000000},
    ["Santa's Warbear"]={"Cosmic",25000000000000},
    ["Aurora Whale"]={"Cosmic",2500000000000000},
    ["Soldier Tiger"]={"Cosmic",5e+17},
}
local mutationFactor={
    ["Normal"]=1,
    ["Sugarplum"]=1.1,
    ["Shiny"]=1.4,
    ["Wet"]=1.4,
    ["Bloom"]=1.6,
    ["Electric"]=1.8,
    ["Chocolate"]=1.9,
    ["Gold"]=2,
    ["Toxic"]=2.5,
    ["Gingerbread"]=7.5,
    ["Candy Cane"]=3,
    ["Diamond"]=4,
    ["Rainbow"]=6,
    ["Volcanic"]=10,
    ["Dark Matter"]=10,
    ["Frozen"]=12,
    ["Void"]=20,
    ["Astral"]=40,
    ["Nebula"]=45,
    ["Divine"]=50,
    ["Glitched"]=100,
    ["Jolly"]=75,
    ["Aurora"]=150,
}
local function offlineIncome(tier,mutation,giant,name)
    local b=incomeBase[name]
    if not b or b[1]~=tier then return nil end
    local multiplier=1
    local seen={}
    for part in tostring(mutation or "Normal"):gmatch("[^+]+") do
        part=part:gsub("^%s+",""):gsub("%s+$","")
        local f=mutationFactor[part]
        if not f then return nil end
        if not seen[part] then multiplier=multiplier*f;seen[part]=true end
    end
    local g=tonumber(giant) or 0
    if g~=g or g<0 or g>1000 or (g>0 and g<100) then return nil end
    local scale=g>0 and (2+8*(g-100)/900) or 1
    local value=b[2]*multiplier*scale
    if value~=value or value>=math.huge then return nil end
    return math.max(1,math.floor(value+0.5))
end
local function resolveIncome() return offlineIncome end
local function formatIncome(n)
    for i=#units,1,-1 do
        local u=units[i]
        if n>=unitValues[u] then return string.format("%.2f%s/s",n/unitValues[u],u) end
    end
    return string.format("%.0f/s",n)
end
local function petInventory()
    local result={}
    local bp=player:FindFirstChildOfClass("Backpack")
    local function read(container,equipped)
        if not container then return end
        for _,tool in ipairs(container:GetChildren()) do
            if tool:IsA("Tool") then
                local id=tool:GetAttribute("PetId")
                if type(id)=="string" and id~="" then
                    result[id]={id=id,tool=tool,equipped=equipped,locked=tool:GetAttribute("Locked")==true,
                        Name=tool:GetAttribute("PetSpecies"),Tier=tool:GetAttribute("PetTier"),
                        Mutation=tool:GetAttribute("PetMutation") or "Normal",Giant=tonumber(tool:GetAttribute("PetGiant")) or 0,Income=tool:GetAttribute("PetIncome")}
                end
            end
        end
    end
    read(bp,false);read(player.Character,true)
    return result
end
local function samePet(a,b)
    return type(a)=="table" and type(b)=="table" and a.Name==b.Name and a.Tier==b.Tier
        and (a.Mutation or "Normal")== (b.Mutation or "Normal") and (tonumber(a.Giant) or 0)==(tonumber(b.Giant) or 0)
end
-- Price estimates are based only on the returned market page and confirmed personal sales.
function uiTheme.petKey(e)
    return table.concat({tostring(e.Name),tostring(e.Tier),tostring(e.Mutation or "Normal"),tostring(tonumber(e.Giant) or 0)},"|")
end
function uiTheme.observeSales(mine)
    local counts={}
    for _,h in ipairs(type(mine.history)=="table" and mine.history or {}) do
        if type(h)=="table" and h.What=="Sold" and h.Kind=="Pet" and h.Currency=="Points" and type(h.Name)=="string" then
            local k=uiTheme.petKey(h)
            counts[k]=(counts[k] or 0)+1
        end
    end
    uiTheme.smartDemand=counts
end
function uiTheme.estimate(e,entries,ceiling,margin,demand)
    if not ceiling or ceiling-e.Price<margin then return nil,0,0 end
    local comps,seen={},{}
    for _,v in ipairs(entries) do
        if type(v)=="table" and type(v.Id)=="string" and v.Id~=e.Id and not seen[v.Id] and v.Mine==false and v.Currency=="Points" and samePet(e,v) and type(v.Price)=="number" and v.Price==v.Price and v.Price>0 and v.Price<math.huge then
            comps[#comps+1]=v.Price;seen[v.Id]=true
        end
    end
    table.sort(comps)
    local price=ceiling
    -- Two comparable listings required before lowering the configured asking price.
    if #comps>=2 then price=math.min(ceiling,math.floor(comps[1])-1) end
    if price-e.Price<margin then return nil,0,#comps end
    local n=math.min(5,demand[uiTheme.petKey(e)] or 0)
    local profit=price-e.Price
    local score=profit*(1+0.12*n)/(1+0.08*math.min(10,#comps))
    return price,score,#comps
end
local function protectionReason(item,threshold)
    if not threshold then return nil end
    local income=item and item.Income
    if type(income)~="number" or income~=income or income<=0 or income>=math.huge then
        return "доход неизвестен"
    end
    if income>=threshold then return "доход "..formatIncome(income) end
    return nil
end
local function stockCount()
    local n=0
    for _,r in ipairs(resaleRecords) do
        if (not r.old or oldResaleEnabled) and (r.state=="queued" or r.state=="listed" or r.state=="listing" or r.state=="returning") then n=n+1 end
    end
    return n
end
local function oldStockCount()
    local n=0
    for _,r in ipairs(resaleRecords) do
        if r.old and (r.state=="queued" or r.state=="listing" or r.state=="returning" or r.state=="listed") then n=n+1 end
    end
    return n
end
local function renderResale()
    local queued,listed,manual,protected=0,0,0,0
    for _,r in ipairs(resaleRecords) do
        if r.state=="queued" or r.state=="returning" then queued=queued+1
        elseif r.state=="listed" or r.state=="listing" then listed=listed+1
        elseif r.state=="manual" then manual=manual+1
        elseif r.state=="protected" then protected=protected+1 end
    end
    resaleStatus.Text="Очередь: "..queued.."  |  На рынке: "..listed.."\nЗащищено: "..protected.."  |  Проверить: "..manual
end
renderResale()
local function config()
    local c={active={},resale=resaleEnabled,oldResale=oldResaleEnabled,smart=resaleEnabled and uiTheme.smartEnabled}
    c.smartMargin=int(boxes.smartMargin.Text)
    if c.smart and (not c.smartMargin or c.smartMargin<1) then return nil end
    if c.resale and protectEnabled then
        local n=tonumber((boxes.protectAmount.Text:gsub(",",".")))
        if not n or n~=n or n<=0 or n*unitValues[protectUnit]>=math.huge then return nil end
        c.protectIncome=n*unitValues[protectUnit]
    end
    if c.resale then
        for _,k in ipairs({"resaleCheapMax","resaleCheapPrice","resaleCosmicPrice","resaleWait","resaleStock","resaleSlots"}) do
            c[k]=int(boxes[k].Text)
            if not c[k] or c[k]<1 then return nil end
        end
        if c.resaleWait<60 or c.resaleStock>100 or c.resaleSlots>10 or c.resaleCheapPrice<=c.resaleCheapMax then return nil end
    end
    for _,k in ipairs({"reserve","budget","limit","pages","giant","batch"}) do
        c[k]=int(boxes[k].Text)
        if not c[k] then return nil end
    end
    c.minIncome=0
    c.incomePriority=false
    if incomeEnabled then
        local amount=tonumber((boxes.incomeAmount.Text:gsub(",",".")))
        if not amount or amount~=amount or amount<=0 or amount>=math.huge then return nil end
        c.minIncome=amount*unitValues[unitChoice]
        if c.minIncome>=math.huge then return nil end
        c.incomePriority=incomePriority
    end
    c.delay=tonumber(boxes.delay.Text)
    if not c.delay or c.delay<0.8 or c.delay>60 or c.batch<0 or c.batch>10 or c.pages<0 or c.pages>100 then return nil end
    for i=#tiers,1,-1 do
        local t=tiers[i]
        local n=int(boxes[t].Text)
        if not n then return nil end
        if n>0 then c.active[#c.active+1]={tier=t,max=n,kind="Pet",key="Pet:"..t} end
    end
    for _,kind in ipairs(extraKinds) do
        if extraEnabled[kind] then
            local added={}
            local function add(t,n)
                if n==nil or n<0 then return false end
                if n>0 and t~="" then
                    if added[t] then return false end
                    added[t]=true
                    c.active[#c.active+1]={tier=t,max=n,kind=kind,key=kind..":"..t}
                end
                return true
            end
            for _,t in ipairs(extraNames[kind]) do
                if selected[kind][t] and not add(t,int(boxes[kind..":"..t].Text)) then return nil end
            end
            local t=boxes[kind.."Custom"].Text:match("^%s*(.-)%s*$")
            local p=int(boxes[kind.."CustomPrice"].Text)
            if not p or (p>0 and t=="") or not add(t,p) then return nil end
        end
    end
    if #c.active==0 and not c.resale then return nil end
    return c
end
local function run(c,preview)
    local myGeneration=runGeneration
    local function isActive() return alive and running and runGeneration==myGeneration end
    local calcIncome
    if c.minIncome>0 or c.incomePriority then
        calcIncome=resolveIncome()
        if not calcIncome then stop("Доход недоступен в Xeno. Фильтр не запущен.");return end
    end
    local spent,count,found=0,0,0
    local petCycles,lastAuditCycle=0,0
    local lastAuditAt=os.clock()
    local pendingCeiling,pendingObserved
    if not balance() then stop("Атрибут TimePoints недоступен");return end
    local nextList={}
    local requestToken,requestCount={},0
    local buyBackoff={Pet=0,Egg=0,Fruit=0,Sale=0}
    local kindUntil={Pet=0,Egg=0,Fruit=0,Sale=0}
    local kindWait={Pet=0,Egg=0,Fruit=0,Sale=0}
    local kindLast={Pet=-100,Egg=-100,Fruit=-100,Sale=-100}
    local buyBusy=false
    local txIssued,txServing,txWaiting=0,1,0
    local baseGap=math.max(0.8,c.delay)
    local gap=baseGap
    local nextGlobal=0
    local goodStreak=0
    local lastWaitKind,lastWaitTime=nil,-100
    local ticketIssued,ticketServing=0,1
    local stats={Pet={active=0,lists=0,matches=0,buys=0},Egg={active=0,lists=0,matches=0,buys=0},Fruit={active=0,lists=0,matches=0,buys=0}}
    local kinds=0
    for _,q in ipairs(c.active) do
        if stats[q.kind].active==0 then kinds=kinds+1 end
        stats[q.kind].active=stats[q.kind].active+1
    end
    -- Restore bounded parallel reads for pet-only runs; fall back on server throttling.
    local readCap=#c.active>0 and 3 or 1
    local previewRaw,previewMatched={},{}
    local rawCount,matchCount=0,0
    print("[CONFIG]","budget",c.budget,"reserve",c.reserve,"balance",balance(),"minimum income",c.minIncome,"parallel reads",readCap)
    print("[ACTIVE] Pet",stats.Pet.active,"Egg",stats.Egg.active,"Fruit",stats.Fruit.active,"Resale",c.resale,"stock",stockCount())
    say("Запуск: категорий "..#c.active.." | перепродажа "..(c.resale and "ВКЛ" or "ВЫКЛ").." | P "..balance())
    local bought,skipUntil,previewSeen={},{},{}
    local mail,done,marks,errors={},{},{},{}
    local refreshPage,processingFruit={},{}
    local seq=0
    local listMs,buyMs,laterN,goneN,unknownN=0,0,0,0,0
    local unknownSeen={}
    local listN,buyN=0,0
    local function available()
        local live=balance()
        if not live then return nil end
        -- Reconcile on a fresh replicated balance, including credits from sales.
        if pendingCeiling and (live<=pendingCeiling or live~=pendingObserved) then
            pendingCeiling=nil;pendingObserved=nil
        end
        return pendingCeiling and math.min(live,pendingCeiling) or live
    end
    local function remaining()
        if not preview and c.limit>0 and count>=c.limit then return 0 end
        local live=available()
        if not live then return 0 end
        local left=c.budget==0 and math.huge or c.budget-spent
        return math.max(0,math.min(left,live-c.reserve))
    end
    local function showCoverage()
        if not alive or not gui.Parent then return end
        local s={}
        for _,k in ipairs({"Pet","Egg","Fruit"}) do
            local v=stats[k]
            s[#s+1]=({Pet="Петы",Egg="Яйца",Fruit="Фрукты"})[k].." "..v.active.." вид. / "..v.buys.." куп."..(kindUntil[k]>os.clock() and " ⏸" or "")
        end
        coverage.Text=table.concat(s,"  •  ").."\nПотоки "..readCap.." | List "..math.floor(listMs).."мс | Buy "..math.floor(buyMs).."мс | Gone "..goneN..(c.resale and (" | "..math.min(3,petCycles-lastAuditCycle).."/3") or "")
    end
    local lastGateLog=-100
    local function waitGate()
        if os.clock()-lastGateLog>=5 then
            local why
            if player:GetAttribute("MarketPending")==true then why="MarketPending: сервер завершает операцию"
            elseif nextGlobal-os.clock()>2 then why="Пауза сервера: "..string.format("%.1f",nextGlobal-os.clock()).." сек"
            end
            if why then lastGateLog=os.clock();say(why);print("[BLOCKED]",why) end
        end
        task.wait(0.05)
    end
    local function ask(kind,...)
        local action=select(1,...)
        local tier=action=="list" and (select(2,...)..":"..select(4,...)) or nil
        if tier then
            while isActive() and math.max(nextList[tier] or 0,kindUntil[kind])>os.clock() do task.wait(0.05) end
            if not isActive() then return nil,"Stopped" end
            ticketIssued=ticketIssued+1
            local ticket=ticketIssued
            while isActive() and (ticket~=ticketServing or buyBusy or txWaiting>0 or requestCount>=readCap or player:GetAttribute("MarketPending")==true or os.clock()<nextGlobal) do waitGate() end
            if not isActive() then return nil,"Stopped" end
            ticketServing=ticketServing+1
            if os.clock()<kindUntil[kind] then return nil,"KindPause" end
        elseif not tier then
            if os.clock()<math.max(buyBackoff[kind],kindUntil[kind]) then return nil,"BuyCooldown" end
            txIssued=txIssued+1;txWaiting=txWaiting+1
            local tx=txIssued
            while isActive() and (tx~=txServing or buyBusy or requestCount>0 or player:GetAttribute("MarketPending")==true or os.clock()<nextGlobal) do waitGate() end
            txWaiting=txWaiting-1
            if not isActive() then return nil,"Stopped" end
            txServing=txServing+1
            if os.clock()<math.max(buyBackoff[kind],kindUntil[kind]) then return nil,"BuyCooldown" end
            buyBusy=true
        end
        if not isActive() then return nil,"Stopped" end
        if env.DanzlerMarketPending and env.DanzlerMarketPending~=requestToken then
            if not tier then buyBusy=false end
            return nil,"LocalBusy"
        end
        local before,rawBefore
        if action=="buy" then
            before=available();rawBefore=balance()
            if not before or (select(4,...) or math.huge)>remaining() then buyBusy=false;return nil,"BalanceChanged" end
        end
        if action=="sell" then
            local handle=select(2,...)
            local item=petInventory()[handle]
            if not item or item.locked or item.equipped or protectionReason(item,c.protectIncome) then
                buyBusy=false
                return nil,"Protected"
            end
        end
        requestCount=requestCount+1
        env.DanzlerMarketPending=requestToken
        local began=os.clock()
        nextGlobal=began+(tier and readCap>1 and math.max(0.3,baseGap/readCap) or gap)
        if tier then nextList[tier]=began+c.delay end
        local ok,r=pcall(function(...) return market:InvokeServer(...) end,...)
        requestCount=requestCount-1
        if requestCount==0 and env.DanzlerMarketPending==requestToken then env.DanzlerMarketPending=nil end
        local elapsed=(os.clock()-began)*1000
        if tier then listN=listN+1;listMs=listN==1 and elapsed or (listMs*0.8+elapsed*0.2)
        else buyBusy=false;buyN=buyN+1;buyMs=buyN==1 and elapsed or (buyMs*0.8+elapsed*0.2) end
        sessionStats.listMs=listMs;sessionStats.buyMs=buyMs
        if not ok or type(r)~="table" then return nil,tostring(r) end
        if r.code=="Later" or r.code=="Busy" then
            laterN=laterN+1;goodStreak=0
            if readCap>1 then readCap=1;print("[RATE] Server pause: switching to serial mode") end
            print("[WAIT]",action,tier or "purchase",r.code,"retryAfter",r.retryAfter or r.wait or "none")
            local hint=tonumber(r.retryAfter or r.wait)
            local pause=3
            if hint and hint==hint and hint>0 and hint<120 then pause=math.max(baseGap,hint) end
            -- Honor the server's requested pause globally, then defer the affected kind longer.
            nextGlobal=math.max(nextGlobal,os.clock()+pause)
            local repeated=os.clock()-kindLast[kind]<15
            kindWait[kind]=repeated and math.max(pause,math.min(60,kindWait[kind]*1.3)) or pause
            kindLast[kind]=os.clock()
            kindUntil[kind]=math.max(kindUntil[kind],os.clock()+kindWait[kind])
            if lastWaitKind and lastWaitKind~=kind and os.clock()-lastWaitTime<30 then
                gap=math.max(baseGap,math.min(12,gap*1.5))
            end
            lastWaitKind,lastWaitTime=kind,os.clock()
        elseif r.ok then
            kindWait[kind]=math.max(0,kindWait[kind]*0.9)
            goodStreak=goodStreak+1
            if goodStreak>=12 then
                gap=math.max(baseGap,gap*0.9)
                if readCap<3 and os.clock()-lastWaitTime>=20 and #c.active>0 then
                    readCap=readCap+1;print("[RATE] Recovery: parallel reads",readCap)
                end
                goodStreak=0
            end
        end
        if r.code=="Gone" then goneN=goneN+1 end
        return r,r.code,before,rawBefore
    end
    local function quotaReached()
        return (c.limit>0 and count>=c.limit) or (c.budget>0 and spent>=c.budget)
    end
    local function resalePrice(e,kind)
        if not c.resale or kind~="Pet" then return nil end
        local p=e.Tier=="Cosmic" and c.resaleCosmicPrice or (e.Price<=c.resaleCheapMax and c.resaleCheapPrice or nil)
        if p and p>e.Price then return p end
    end
    local nextResale=0
    local saleSlotsFull=false
    local trackingPurchase=false
    local preferredHandle
    
    local function auditDue()
        return petCycles-lastAuditCycle>=3 or os.clock()-lastAuditAt>=15
    end
    local pendingTracking={}
    local function pendingMatch(e)
        for _,item in ipairs(pendingTracking) do
            if samePet(item.entry,e) then return true end
        end
        return false
    end
    local function resolveTracked(item,nowBag)
        local e,beforeBag,price=item.entry,item.beforeBag,item.price
        local known={}
        for _,r in ipairs(resaleRecords) do known[r.handle]=true end
        local newId,newCount=nil,0
        for id,pet in pairs(nowBag) do
            if not beforeBag[id] and not known[id] and samePet(pet,e) and not pet.equipped and not pet.locked then newId=id;newCount=newCount+1 end
        end
        if newCount==1 then
            local pet=nowBag[newId]
            local why=protectionReason(pet,c.protectIncome)
            -- PetIncome may replicate later than the tool itself. Wait for it, without blocking buying.
            if why=="доход неизвестен" and os.clock()<item.deadline then return false end
            resaleRecords[#resaleRecords+1]={handle=newId,Name=e.Name,Tier=e.Tier,Mutation=e.Mutation or "Normal",Giant=tonumber(e.Giant) or 0,cost=e.Price,price=price,Income=type(pet.Income)=="number" and pet.Income==pet.Income and pet.Income>0 and pet.Income<math.huge and pet.Income or nil,state=why and "protected" or "queued",protection=why,queuedAt=os.time()}
            renderResale();save()
            if why then record("Защищён "..e.Name.." — "..why);print("[PROTECTED]",e.Name,why)
            else nextResale=0;preferredHandle=newId;print("[RESALE TRACKED]",e.Name,newId,price) end
            return true
        elseif newCount>1 or os.clock()>=item.deadline then
            record("Продажа: не удалось однозначно определить покупку "..e.Name)
            return true
        end
        return false
    end
    local function trackBought(e,beforeBag,price)
        if not beforeBag or not price then return end
        local item={entry=e,beforeBag=beforeBag,price=price,deadline=os.clock()+4}
        if not resolveTracked(item,petInventory()) then
            pendingTracking[#pendingTracking+1]=item
            print("[TRACK QUEUE]",e.Name,"waiting for inventory replication")
        end
    end
    if c.resale and not preview then
        task.spawn(function()
            while isActive() do
                if #pendingTracking>0 then
                    local bag=petInventory()
                    for i=#pendingTracking,1,-1 do
                        if resolveTracked(pendingTracking[i],bag) then table.remove(pendingTracking,i) end
                    end
                end
                task.wait(0.1)
            end
            if alive and runGeneration==myGeneration then
                for _,item in ipairs(pendingTracking) do record("Продажа: остановлена до получения "..item.entry.Name) end
            end
        end)
    end
    local function resaleService(preferred,audit,forced)
        if preview or not c.resale or not isActive() or (not preferred and not forced and os.clock()<nextResale) or os.clock()<kindUntil.Sale then return end
        nextResale=os.clock()+5
        if stockCount()==0 and not c.oldResale and not statsRefreshRequested then lastAuditCycle=petCycles;lastAuditAt=os.clock();return end
        local mine,code=ask("Sale","mine",true)
        if not mine or not mine.ok or type(mine.listings)~="table" then
            print("[RESALE] mine:",tostring(code))
            return
        end
        local now=type(mine.now)=="number" and mine.now or os.time()
        saleSlotsFull=#mine.listings>=math.min(10,c.resaleSlots)
        sessionStats.marketCount=#mine.listings;sessionStats.marketAt=os.clock();statsRefreshRequested=false;refreshStats()
        if c.smart then uiTheme.observeSales(mine) end
        local byId={}
        for _,l in ipairs(mine.listings) do if type(l.Id)=="string" then byId[l.Id]=l end end
        local bag=petInventory()
        local dirty=false
        if c.oldResale and not preferred and not trackingPurchase and #pendingTracking==0 and #mine.listings<math.min(10,c.resaleSlots) and oldStockCount()<c.resaleStock then
            local eligible={}
            for _,q in ipairs(c.active) do if q.kind=="Pet" then eligible[q.tier]=true end end
            local known={}
            for _,r in ipairs(resaleRecords) do known[r.handle]=true end
            -- Keep fresh purchases ahead of old inventory. Never list equipped or locked pets.
            local old
            for id,item in pairs(bag) do
                if eligible[item.Tier] and not known[id] and not item.equipped and not item.locked and item.Mutation~="Gingerbread" and type(item.Name)=="string" then
                    local why=protectionReason(item,c.protectIncome)
                    if why then
                        resaleRecords[#resaleRecords+1]={handle=id,Name=item.Name,Tier=item.Tier,Mutation=item.Mutation,Giant=item.Giant,old=true,state="protected",protection=why}
                        known[id]=true;dirty=true
                        record("Защищён старый "..item.Name.." — "..why)
                    elseif not old or id<old.id then old=item end
                end
            end
            if old then
                resaleRecords[#resaleRecords+1]={handle=old.id,Name=old.Name,Tier=old.Tier,Mutation=old.Mutation,Giant=old.Giant,old=true,price=old.Tier=="Cosmic" and c.resaleCosmicPrice or c.resaleCheapPrice,state="queued",queuedAt=os.time()}
                dirty=true;print("[RESALE OLD]",old.Name,old.id)
            end
        end
        for _,r in ipairs(resaleRecords) do
            if r.state=="listing" then
                local match,n=nil,0
                for _,l in ipairs(mine.listings) do
                    if type(l.Id)=="string" and type(r.previousIds)=="table" and not r.previousIds[l.Id] and l.Currency=="Points" and l.Price==r.price and l.Item and l.Item.Kind=="Pet" and samePet(l.Item,r) then match=l;n=n+1 end
                end
                if n==1 and not bag[r.handle] then r.listingId=match.Id;r.listedAt=r.sentAt or now;r.state="listed";r.previousIds=nil;dirty=true
                elseif n>1 or now-(r.sentAt or now)>30 then r.state="manual";dirty=true;record("Продажа: объявление не подтверждено "..r.Name) end
            elseif r.state=="listed" then
                local l=byId[r.listingId]
                if not l then
                    if bag[r.handle] and samePet(bag[r.handle],r) then r.state="queued";r.queuedAt=os.time();r.listingId=nil
                    else r.state="closed" end
                    dirty=true
                end
            elseif r.state=="returning" then
                if bag[r.handle] and samePet(bag[r.handle],r) then
                    r.state="queued";r.queuedAt=os.time();r.listingId=nil;dirty=true
                elseif now-(r.cancelAt or now)>30 then r.state="manual";dirty=true end
            end
        end
        -- Re-check persisted queues, including pets returned from Waiting.
        for _,r in ipairs(resaleRecords) do
            local item=r.state=="queued" and bag[r.handle]
            if item and samePet(item,r) then
                local why=protectionReason(item,c.protectIncome)
                if why then
                    r.state="protected";r.protection=why;dirty=true
                    record("Защищён "..r.Name.." — "..why)
                end
            end
        end
        if dirty then renderResale();save() end
        -- Do not create another ambiguous listing while an earlier one is unresolved.
        for _,r in ipairs(resaleRecords) do if r.state=="listing" then return end end
        -- Maintenance is deliberately separate from normal buy -> list transactions.
        -- Inspect all tracked listings; rotate at most one per pass to keep buying responsive.
        if audit then
        lastAuditCycle=petCycles-lastAuditCycle>=3 and lastAuditCycle+3 or petCycles;lastAuditAt=os.clock()
        print("[AUDIT]",petCycles,"purchases; listings",#mine.listings)
        local due
        for _,r in ipairs(resaleRecords) do
            local l=r.state=="listed" and byId[r.listingId]
            if l and (not r.old or c.oldResale) and l.Step=="Open" and l.Shown==false and (tonumber(l.Ahead) or 0)==0 and l.Currency=="Points" and l.Price==r.price and l.Item and l.Item.Kind=="Pet" and samePet(l.Item,r)
                and now-(r.listedAt or now)>=c.resaleWait then
                if not due or (r.listedAt or now)<(due.listedAt or now) then due=r end
            end
        end
        if due then
            local r=due
            r.state="returning";r.cancelAt=now;save()
            local response,reason=ask("Sale","cancel",r.listingId)
            if reason=="Sold" then
                r.state="closed"
            elseif reason=="Returned" then
                -- Only relist the exact returned ID; never substitute an identical pet.
                record("Waiting: снят "..r.Name.." — перевыставление")
                renderResale();save()
                local deadline=os.clock()+1.2
                repeat
                    local item=petInventory()[r.handle]
                    if item and samePet(item,r) and not item.locked and not item.equipped then
                        local why=protectionReason(item,c.protectIncome)
                        r.state=why and "protected" or "queued";r.protection=why;r.queuedAt=os.time();r.listingId=nil
                        if why then record("Защищён "..r.Name.." — "..why);renderResale();save();return end
                        save()
                        return resaleService(r.handle,false,true)
                    end
                    if os.clock()<deadline then task.wait(0.1) end
                until not isActive() or os.clock()>=deadline
                -- Replication can be delayed; the next ordinary sale pass reconciles it.
                nextResale=os.clock()+1
                return
            else
                r.state="listed"
                -- Keep the original listing age on retryable errors.
                if reason~="Later" and reason~="Busy" and reason~="BuyCooldown" and reason~="LocalBusy" and reason~="Stopped" then r.listedAt=now end
            end
            record("Продажа: "..r.Name.." снятие: "..tostring(reason))
            renderResale();save()
            return
        end
        end
        if saleSlotsFull then
            print("[RESALE] slots full",#mine.listings,"— purchases remain enabled")
            return
        end
        local candidate
        for _,r in ipairs(resaleRecords) do
            local item=r.state=="queued" and bag[r.handle]
            if item and not item.equipped and not item.locked and samePet(item,r) and not protectionReason(item,c.protectIncome) and r.Mutation~="Gingerbread" and type(r.price)=="number"
                and ((r.old and c.oldResale) or (not r.old and type(r.cost)=="number" and r.price>r.cost)) then
                if r.handle==preferred or not candidate or (candidate.handle~=preferred and ((candidate.old and not r.old) or ((candidate.old==true)==(r.old==true) and (r.queuedAt or 0)<(candidate.queuedAt or 0)))) then candidate=r end
            end
        end
        if not candidate then return end
        local r=candidate
        r.state="listing";r.sentAt=now;r.previousIds={}
        for id,_ in pairs(byId) do r.previousIds[id]=true end
        save()
        local response,reason=ask("Sale","sell",r.handle,"Pet","Points",r.price)
        if reason=="Listed" then
            record("Выставлено "..r.Name.." за "..r.price.." P");nextResale=os.clock()+baseGap
            saleSlotsFull=#mine.listings+1>=math.min(10,c.resaleSlots)
            sessionStats.listed=sessionStats.listed+1
            refreshStats()
            print("[CYCLE] Listed",r.Name,r.price,"P")
        elseif reason=="Protected" then
            r.state="protected";r.previousIds=nil;r.protection="повторная проверка перед продажей"
            record("Защищён "..r.Name.." — проверка перед продажей")
        elseif reason=="Later" or reason=="Busy" or reason=="BuyCooldown" or reason=="LocalBusy" or reason=="Stopped" then
            r.state="queued";r.previousIds=nil
        else
            r.state="manual";record("Продажа не подтверждена: "..r.Name.." "..tostring(reason))
        end
        renderResale();save()
    end
    local function worker(q,idx)
        local t=q.key
        local page,maxPages=1,1
        local retries=0
        while isActive() do
            while isActive() and (mail[t] or processingFruit[t] or (not preview and remaining()<1)) do task.wait(0.05) end
            if not isActive() then break end
            local refreshed=false
            if refreshPage[t] then page=refreshPage[t];refreshPage[t]=nil;refreshed=true end
            local r,code=ask(q.kind,"list",q.kind,"Points",q.tier,page)
            if not isActive() then break end
            if r and r.ok and type(r.entries)=="table" then
                errors[t]=nil
                stats[q.kind].lists=stats[q.kind].lists+1
                if stats[q.kind].lists==1 then print("[LIST]",q.kind,q.tier,"entries",#r.entries) end
                retries=0
                local totalPages=type(r.pages)=="number" and r.pages==r.pages and r.pages<math.huge and math.max(1,math.floor(r.pages)) or page
                maxPages=c.pages==0 and totalPages or math.min(c.pages,totalPages)
                seq=seq+1
                mail[t]={q=q,r=r,page=page,seq=seq,received=os.clock(),refreshed=refreshed}
                if preview and page>=maxPages then break end
                page=page%maxPages+1
            elseif code=="KindPause" then
                if refreshed then refreshPage[t]=page end
                task.wait(0.05)
            else
                if code=="Stopped" then break end
                if refreshed then refreshPage[t]=page end
                retries=retries+1
                errors[t]=(code=="Later" or code=="Busy") and "пауза" or tostring(code):sub(1,18)
                if code=="Later" or code=="Busy" then
                    nextList[t]=math.max(nextList[t] or 0,kindUntil[q.kind])
                else nextList[t]=math.max(nextList[t] or 0,os.clock()+2) end
                showCoverage()
                if preview and retries>=5 then break end
            end
        end
        done[t]=true
    end
    for i,q in ipairs(c.active) do
        local tier,idx=q,i
        task.spawn(function()
            local ok,err=pcall(worker,tier,idx)
            if not ok then
                errors[tier.key]=tostring(err):sub(1,18);done[tier.key]=true;showCoverage()
            end
        end)
    end
    local lastSearchLog=-100
    local function process(job)
        local q,r=job.q,job.r
        local t=q.key
        local rawMin,rawN
        rawN=0
        if preview then
            for _,e in ipairs(r.entries) do
                if type(e)=="table" and type(e.Id)=="string" and e.Mine==false and e.Currency=="Points" and e.Tier==q.tier and type(e.Price)=="number" and e.Price>0 and e.Price<math.huge then
                    rawN=rawN+1;rawMin=not rawMin and e.Price or math.min(rawMin,e.Price)
                    if not previewRaw[e.Id] then previewRaw[e.Id]=true;rawCount=rawCount+1 end
                end
            end
        end
        local pet=q.kind=="Pet"
        local useIncome=pet and calcIncome
        local matches,seen,incomes={},{},{}
        local planned,scores={},{}
        for _,e in ipairs(r.entries) do
            if type(e)=="table" and type(e.Id)=="string" and not bought[e.Id] and not seen[e.Id]
                and (not preview or not previewSeen[e.Id])
                and (not skipUntil[e.Id] or skipUntil[e.Id]<=os.clock())
                and e.Mine==false and e.Currency=="Points" and e.Tier==q.tier
                and type(e.Price)=="number" and int(e.Price) and e.Price>0 and e.Price<=q.max
                and (not(type(r.now)=="number" and type(e.EndsAt)=="number") or e.EndsAt>r.now+math.max(0,os.clock()-job.received))
                and (not pet or (tonumber(e.Giant) or 0)>=c.giant)
                and (preview or not pet or not c.resale or not pendingMatch(e)) then
                seen[e.Id]=true
                local value
                if useIncome then
                    local ok,n=pcall(calcIncome,e.Tier,e.Mutation,tonumber(e.Giant) or 0,e.Name)
                    if ok and type(n)=="number" and n==n and n>0 and n<math.huge then value=n
                    elseif not unknownSeen[e.Id] then
                        unknownSeen[e.Id]=true;unknownN=unknownN+1
                        print("[INCOME UNKNOWN]",e.Name,e.Tier,e.Mutation,e.Giant)
                    end
                end
                if not useIncome or (value and value>=c.minIncome) then
                    local eligible=true
                    if c.smart and pet then
                        local ceiling=resalePrice(e,q.kind)
                        local price,score,comparables=uiTheme.estimate(e,r.entries,ceiling,c.smartMargin,uiTheme.smartDemand)
                        uiTheme.smartEvaluated=uiTheme.smartEvaluated+1
                        if not price then
                            eligible=false;uiTheme.smartSkipped=uiTheme.smartSkipped+1
                        else
                            planned[e.Id]=price;scores[e.Id]=score
                        end
                    end
                    if eligible then incomes[e.Id]=value;matches[#matches+1]=e end
                end
            end
        end
        table.sort(matches,function(a,b)
            if pet and c.smart and scores[a.Id]~=scores[b.Id] then return (scores[a.Id] or 0)>(scores[b.Id] or 0) end
            if pet and c.incomePriority and incomes[a.Id]~=incomes[b.Id] then return (incomes[a.Id] or 0)>(incomes[b.Id] or 0) end
            if a.Price==b.Price then return (tonumber(a.EndsAt) or 0)>(tonumber(b.EndsAt) or 0) end
            return a.Price<b.Price
        end)
        if preview then
            local affordable=0
            for _,e in ipairs(matches) do
                if not previewMatched[e.Id] then previewMatched[e.Id]=true;matchCount=matchCount+1 end
                if e.Price<=remaining() then affordable=affordable+1 end
            end
            print("[SCAN]",q.kind,q.tier,"page",job.page,"raw",rawN,"min",rawMin or "-","max",q.max,"filtered",#matches,"affordable",affordable,"available",remaining())
        end
        marks[t]=#matches
        stats[q.kind].matches=stats[q.kind].matches+#matches
        showCoverage()
        if not preview and os.clock()-lastSearchLog>=8 then
            local usable=remaining()
            local cheapest
            for _,e in ipairs(matches) do cheapest=not cheapest and e.Price or math.min(cheapest,e.Price) end
            if cheapest and cheapest>usable then
                say("Не хватает P: доступно "..usable.." | лот от "..cheapest..(c.resale and " | продажа работает" or ""))
            elseif #matches==0 then
                say("Поиск: "..q.tier.." | подходящих пока нет | доступно "..usable.." P")
            end
            lastSearchLog=os.clock()
        end
        local successes,attempts,fruitGone=0,0,0
        job.successes=job.successes or 0;job.attempts=job.attempts or 0
        local rotate=false
        for _,e in ipairs(matches) do
            if not isActive() then return end
            if not preview and q.kind=="Fruit" and os.clock()-job.received>math.max(5,baseGap*4) then
                nextList[t]=math.max(nextList[t] or 0,os.clock()+baseGap)
                if not job.refreshed then refreshPage[t]=job.page end
                print("[STALE]",q.tier,job.page,"refresh",not job.refreshed);break
            end
            if not preview and attempts>=1 then rotate=true;break end
            if not preview and c.batch>0 and (job.successes>=c.batch or job.attempts>=c.batch*3) then break end
            if e.Price<=remaining() and (preview or not pet or not c.resale or not pendingMatch(e)) then
                found=found+1
                if preview then
                    previewSeen[e.Id]=true
                    print("[MATCH]",e.Name,e.Tier,e.Price,incomes[e.Id] and formatIncome(incomes[e.Id]) or "")
                else
                    if os.clock()<math.max(buyBackoff[q.kind],kindUntil[q.kind]) then rotate=true;break end
                    local plannedPrice=c.smart and pet and planned[e.Id] or resalePrice(e,q.kind)
                    -- The old-inventory import cap must never block new market purchases.
                    -- New purchases stay in the resale queue even when all listing slots are occupied.
                    trackingPurchase=plannedPrice~=nil
                    local beforeBag=plannedPrice and petInventory() or nil
                    attempts=attempts+1;job.attempts=job.attempts+1
                    activityText(2,"покупает",true)
                    local result,reason,before,rawBefore=ask(q.kind,"buy",e.Id,"Points",e.Price)
                    if isActive() then activityText(2,"готов",true) end
                    if not (result and reason=="Bought" and result.ok~=false and plannedPrice) then trackingPurchase=false end
                    if result and (reason=="Bought" or reason=="Inbox") and result.ok~=false then
                        bought[e.Id]=true
                        local live=balance()
                        if live and rawBefore and live~=rawBefore then pendingCeiling=nil;pendingObserved=nil
                        else pendingCeiling=math.max(0,before-e.Price);pendingObserved=live end
                        spent=spent+e.Price;count=count+1;successes=successes+1;job.successes=job.successes+1;stats[q.kind].buys=stats[q.kind].buys+1
                        sessionStats.spent=spent
                        if q.kind=="Pet" then sessionStats.petBuys=sessionStats.petBuys+1
                        elseif q.kind=="Egg" then sessionStats.eggBuys=sessionStats.eggBuys+1
                        else sessionStats.fruitBuys=sessionStats.fruitBuys+1 end
                        refreshStats()
                        refreshBalance()
                        if not alive then return end
                        if c.smart and pet and plannedPrice then
                            uiTheme.smartForecast=uiTheme.smartForecast+plannedPrice-e.Price
                            uiTheme.smartInfo.Text=e.Name..": "..e.Price.." → "..plannedPrice.." P (план +"..(plannedPrice-e.Price).." P)"
                            print("[SMART]",e.Name,"buy",e.Price,"target",plannedPrice,"projected",plannedPrice-e.Price)
                        end
                        record("Куплено "..e.Name.." ["..t.."] "..e.Price.." P"..(incomes[e.Id] and (" | "..formatIncome(incomes[e.Id])) or ""))
                        say("Куплено: "..count.." | Потрачено: "..spent.." P")
                        if pet and c.resale then
                            petCycles=petCycles+1
                            print("[CYCLE] Bought",petCycles,e.Name,e.Price)
                        end
                        if plannedPrice and reason=="Bought" and isActive() then
                            trackBought(e,beforeBag,plannedPrice)
                            trackingPurchase=false
                        elseif plannedPrice and reason=="Inbox" then
                            record("Питомец в Inbox: требуется получение перед продажей")
                        end
                        -- The sale worker observes the cycle count and services the queue independently.
                        if quotaReached() then if not c.resale then stop("Лимит: "..count.." покупок / "..spent.." P") end;return end
                    elseif reason=="Later" or reason=="Busy" or reason=="LocalBusy" then
                        buyBackoff[q.kind]=reason=="LocalBusy" and os.clock()+baseGap or kindUntil[q.kind]
                        if reason=="LocalBusy" then
                            say("Ожидаем предыдущий запрос")
                        else
                            say("Пауза "..q.kind..": "..reason.."; поиск продолжится")
                        end
                        rotate=true;break
                    elseif reason=="BuyCooldown" then rotate=true;break
                    elseif reason=="Gone" or reason=="PriceUp" or reason=="Refunded" then
                        skipUntil[e.Id]=os.clock()+(reason=="Gone" and (q.kind=="Fruit" and 120 or 60) or 5)
                        record(e.Name..": пропуск "..reason)
                        if q.kind=="Fruit" and (reason=="Gone" or reason=="PriceUp") then
                            fruitGone=fruitGone+1
                            job.fruitGone=(job.fruitGone or 0)+1
                            if job.fruitGone>=2 then
                                nextList[t]=math.max(nextList[t] or 0,os.clock()+baseGap)
                                if not job.refreshed then refreshPage[t]=job.page end
                                print("[STALE]",q.tier,"refresh page",job.page,"after",job.fruitGone,"misses",not job.refreshed)
                                break
                            end
                        end
                    elseif reason=="BalanceChanged" or reason=="NoPoints" then
                        skipUntil[e.Id]=os.clock()+5
                    elseif reason=="Stopped" then return
                    else
                        -- Unknown transaction outcome: never retry this listing automatically.
                        skipUntil[e.Id]=math.huge
                        record("Покупка не подтверждена: "..tostring(reason))
                        say("Неизвестный ответ; этот лот пропущен, поиск продолжается")
                    end
                end
            end
        end
        if rotate and isActive() then
            seq=seq+1;job.seq=seq;job.readyAt=math.max(os.clock(),nextGlobal,buyBackoff[q.kind],kindUntil[q.kind])
            if not mail[t] or mail[t].received<=job.received then mail[t]=job end
        end
        showCoverage()
    end
    -- Independent resale worker; transaction requests still share a fair FIFO gate.
    if c.resale and not preview then
        activeSaleWorkers=activeSaleWorkers+1
        task.spawn(function()
            local okLoop,errLoop=pcall(function()
            while isActive() do
                local audit=auditDue()
                local preferred,queued=nil,false
                for _,r in ipairs(resaleRecords) do
                    if r.state=="returning" or (r.state=="queued" and (not r.old or c.oldResale)) then
                        queued=true
                        if r.state=="queued" and not r.old and not preferred then preferred=r.handle end
                    end
                end
                local importOld=c.oldResale and not trackingPurchase and #pendingTracking==0 and oldStockCount()<c.resaleStock
                if os.clock()>=nextResale and os.clock()>=kindUntil.Sale and (statsRefreshRequested or audit or (not saleSlotsFull and (preferred or queued or importOld))) then
                    preferredHandle=nil
                    activityText(3,audit and "проверяет" or "выставляет",true)
                    -- Audit due after three buys cannot be starved by a continuous new-pet queue.
                    local target=preferred
                    if audit then target=nil end
                    local ok,err=pcall(resaleService,target,audit,preferred~=nil)
                    if not ok then
                        print("[RESALE ERROR]",err);nextResale=os.clock()+5
                        if isActive() then record("Продажа: "..tostring(err)) end
                    end
                    -- A new purchase may have arrived while the remote call was yielding.
                    if preferredHandle and isActive() then nextResale=0 end
                end
                if isActive() then activityText(3,saleSlotsFull and "мест нет" or queued and "очередь" or "готова",true) end
                task.wait(0.05)
            end
            end)
            activeSaleWorkers=math.max(0,activeSaleWorkers-1)
            if not okLoop then print("[RESALE WORKER ERROR]",errLoop) end
            if alive and not running then updateState() end
        end)
    end
    activityText(1,#c.active>0 and "работает" or "выкл",#c.active>0)
    activityText(2,preview and "выкл" or "готов",not preview)
    local lastPrune,lastBalanceLog=0,-100
    local function jobPriority(v)
        if preview then return 0 end
        if os.clock()-v.received>=math.max(4,gap*3) then return 2 end
        local usable=remaining()
        local best=0
        for _,e in ipairs(v.r.entries) do
            if type(e)=="table" and type(e.Id)=="string" and not bought[e.Id] and (not skipUntil[e.Id] or skipUntil[e.Id]<=os.clock()) and e.Mine==false and e.Currency=="Points" and e.Tier==v.q.tier
                and type(e.Price)=="number" and e.Price>0 and e.Price<=math.min(v.q.max,usable)
                and (v.q.kind~="Pet" or (tonumber(e.Giant) or 0)>=c.giant) then
                if c.smart and v.q.kind=="Pet" then
                    local _,score=uiTheme.estimate(e,v.r.entries,resalePrice(e,"Pet"),c.smartMargin,uiTheme.smartDemand)
                    if score>0 then best=math.max(best,1+0.8*score/(score+25)) end
                else return 1 end
            end
        end
        return best
    end
    while isActive() do
        if statsRefreshRequested and not c.resale and not preview then
            statsRefreshRequested=false
            local mine=ask("Sale","mine",true)
            if mine and mine.ok and type(mine.listings)=="table" then
                sessionStats.marketCount=#mine.listings;sessionStats.marketAt=os.clock();refreshStats()
            end
        end
        if quotaReached() and not c.resale then stop("Лимит: "..count.." покупок / "..spent.." P");return end
        if os.clock()-lastPrune>10 then
            lastPrune=os.clock()
            for id,t in pairs(skipUntil) do if t<=lastPrune then skipUntil[id]=nil end end
        end
        local job,allDone=nil,true
        local bestPriority=-1
        for _,q in ipairs(c.active) do
            local t=q.key
            if not done[t] then allDone=false end
            local v=mail[t]
            if v then
                allDone=false
                if math.max(v.readyAt or 0,kindUntil[q.kind])<=os.clock() then
                    local priority=jobPriority(v)
                    if not job or priority>bestPriority or (priority==bestPriority and ((preview or priority~=1) and v.seq<job.seq or not preview and priority==1 and v.received>job.received)) then
                        job=v;bestPriority=priority
                    end
                end
            end
        end
        if job then
            if not preview and job.q.kind=="Fruit" then processingFruit[job.q.key]=true end
            mail[job.q.key]=nil
            if not preview and mode~="buy" then mode="buy";updateState();activityText(1,"работает",true);activityText(2,"готов",true) end
            process(job)
            processingFruit[job.q.key]=nil
        elseif allDone and (preview or not c.resale) then
            if preview then
                print("[SUMMARY]","raw",rawCount,"filtered",matchCount,"affordable",found,"available",remaining())
                stop("Лотов: "..rawCount.." | подходит: "..matchCount.." | доступно: "..found)

            else stop("Все сканеры завершились; проверь журнал") end
            return
        elseif not preview and remaining()<1 then
            if mode~="waiting" or os.clock()-lastBalanceLog>=10 then
                mode="waiting";updateState();lastBalanceLog=os.clock()
                activityText(1,"пауза",false);activityText(2,"ждёт P",false)
                local msg=quotaReached() and "Лимит покупок; перепродажа продолжается (0 = без лимита)"
                    or "Пауза покупок: P "..tostring(balance()).." / резерв "..c.reserve..(c.resale and " | продажа работает" or "")
                say(msg);print("[BALANCE]",msg,"available",remaining(),"stock",stockCount())
            end
            task.wait(0.2)
        else
            if not preview and mode~="buy" then
                mode="buy";updateState();activityText(1,"работает",true);activityText(2,"готов",true);say("Баланс доступен: "..remaining().." P | поиск возобновлён")
            end
            task.wait(0.02)
        end
    end
end
local function launch(preview)
    if uiTheme.findBusy then say("Сначала останови поиск во вкладке Найти");return end
    if incomeOverlay.Visible then say("Сначала примени настройки");return end
    if busy or activeSaleWorkers>0 or env.DanzlerMarketPending then say("Предыдущий запрос ещё работает. Если не проходит — перезайди в игру.");return end
    local c=config()
    if not c then say("Проверь цены, порог защиты (>0), паузу 0.8–60 и число мест 1–10.");return end
    if not preview then
        sessionStartBalance=balance()
        uiTheme.smartEvaluated=0;uiTheme.smartSkipped=0;uiTheme.smartForecast=0;uiTheme.smartDemand={}
        sessionStats.started=os.clock();sessionStats.petBuys=0;sessionStats.eggBuys=0;sessionStats.fruitBuys=0;sessionStats.spent=0;sessionStats.listed=0
        sessionStats.marketCount=nil;sessionStats.marketAt=nil;sessionStats.listMs=0;sessionStats.buyMs=0
        statsRefreshRequested=statsOverlay.Visible
        refreshBalance();refreshStats()
    end
    save();runGeneration=runGeneration+1;busy=true;running=true;mode=preview and "preview" or "buy"
    updateState()
    task.spawn(function()
        local ok,err=pcall(run,c,preview)
        if not ok then stop("Ошибка: "..tostring(err)) end
        running=false;busy=false;mode="idle"
        updateState()
    end)
end
on(check.Activated,function()
    if running then stop("Остановлено") else launch(true) end
end)
on(start.Activated,function()
    if running then stop("Остановлено") else launch(false) end
end)
updateState()
say("Готово. Запусти поиск или нажми «Проверить».")

-- Manual finder: exact mutation names, any selected mutation is enough.
function uiTheme.mutationSet(value)
    local set={}
    if type(value)=="string" then
        for part in value:gmatch("[^+]+") do
            local name=part:match("^%s*(.-)%s*$"):lower()
            if name~="" and name~="normal" then set[name]=true end
        end
    elseif type(value)=="table" then
        for _,part in ipairs(value) do
            if type(part)=="string" then
                local name=part:match("^%s*(.-)%s*$"):lower()
                if name~="" and name~="normal" then set[name]=true end
            end
        end
    end
    return set
end
function uiTheme.mutationCount(set)
    local n=0
    for _ in pairs(set) do n=n+1 end
    return n
end
function uiTheme.matchesMutation(e,required,minGiant,maxGiant,matchMode,minMut,maxMut)
    local giant=tonumber(e.Giant) or 0
    if giant~=giant or giant<minGiant or (maxGiant>0 and giant>maxGiant) then return false end
    local set=uiTheme.mutationSet(e.Mutation)
    local number=uiTheme.mutationCount(set)
    minMut,maxMut=minMut or 0,maxMut or 0
    if number<minMut or (maxMut>0 and number>maxMut) then return false end
    if next(required)==nil then return true end
    local count,total=0,0
    for name in pairs(required) do
        total=total+1
        if set[name:lower()] then count=count+1 end
    end
    if matchMode=="All" then return count==total end
    if matchMode=="One" then return count==1 end
    return count>0
end
function uiTheme.mutationText(value)
    if type(value)=="string" then return value=="" and "Normal" or (value:gsub("%s*%+%s*"," + ")) end
    if type(value)=="table" then
        local names={}
        for _,name in ipairs(value) do if type(name)=="string" then names[#names+1]=name end end
        return #names>0 and table.concat(names," + ") or "Normal"
    end
    return "Не указаны"
end
-- Manual search is separate from automated trading, with explicit confirmation.
function uiTheme.setupFinder()
    local tabs={petTab,extraButtons.Egg,extraButtons.Fruit,resaleTab,settingsTab}
    for i,b in ipairs(tabs) do
        b.Position=UDim2.fromOffset(12+(i-1)*80,76)
        b.Size=UDim2.fromOffset(76,31);b.TextSize=12
    end
    uiTheme.findTab=incomeButton(panel,"Найти",412,76,76,31)
    uiTheme.findTab.TextSize=12
    local page=bodyPage()
    uiTheme.findPage=page
    local heading=pageLabel(page,"Поиск",12,5,88,26)
    local kind="Pet"
    local eggChoice=nil
    local fruitChoices,allFruits={},true
    local matchMode="One"
    local clearRows
    local modeButtons={}
    for i,opt in ipairs({{"Pet","Питомцы"},{"Fruit","Фрукты"},{"Egg","Яйца"}}) do
        local b=incomeButton(page,opt[2],103+(i-1)*81,6,76,28)
        b.TextSize=11;modeButtons[opt[1]]=b
        b.BackgroundColor3=opt[1]=="Pet" and uiTheme.accentSoft or uiTheme.card
    end
    heading.Font=Enum.Font.GothamBold;heading.TextSize=18
    local go=incomeButton(page,"Найти",350,6,118,28)
    go.BackgroundColor3=uiTheme.accent
    local amountTitle=pageLabel(page,"Доход от",12,36,242,18)
    local priceTitle=pageLabel(page,"Цена до P · 0 = любая",266,36,202,18)
    amountTitle.TextColor3=uiTheme.muted;priceTitle.TextColor3=uiTheme.muted
    local function field(text,x,w)
        local b=new("TextBox",page,{Position=UDim2.fromOffset(x,57),Size=UDim2.fromOffset(w,29),Text=text,ClearTextOnFocus=false,BackgroundColor3=uiTheme.field,TextColor3=uiTheme.text,TextSize=14,Font=Enum.Font.Gotham,BorderSizePixel=0})
        new("UICorner",b,{CornerRadius=UDim.new(0,7)});glass(b,0,true);return b
    end
    local amount=field("1",12,104)
    local unit="Sx"
    local unitButton=incomeButton(page,unit.." /с  ▾",122,57,132,29)
    local maxPrice=field("0",266,202)
    local fruitFilter=incomeButton(page,"Мутации: любые  ▾",12,57,242,29)
    fruitFilter.Visible=false;fruitFilter.TextSize=12
    local eggButton=incomeButton(page,"Яйцо: выбери  ▾",12,89,242,29)
    eggButton.Visible=false;eggButton.TextSize=13
    local eggMenu=new("ScrollingFrame",page,{Position=UDim2.fromOffset(10,121),Size=UDim2.fromOffset(460,218),CanvasSize=UDim2.fromOffset(0,math.ceil(#extraNames.Egg/3)*29+8),ScrollBarThickness=4,BackgroundColor3=uiTheme.field,BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
    new("UICorner",eggMenu,{CornerRadius=UDim.new(0,9)});glass(eggMenu,0,true)
    local eggCards={}
    for i,egg in ipairs(extraNames.Egg) do
        local nice=egg:gsub("(%l)(%u)","%1 %2")
        local b=incomeButton(eggMenu,nice,7+((i-1)%3)*149,5+math.floor((i-1)/3)*29,142,25,32)
        b.TextSize=12;eggCards[egg]=b
        on(b.Activated,function()
            if eggChoice~=egg and clearRows then clearRows() end
            eggChoice=egg;eggButton.Text="Яйцо: "..nice.."  ▾"
            for key,card in pairs(eggCards) do card.BackgroundColor3=key==eggChoice and uiTheme.accentSoft or uiTheme.card end
            eggMenu.Visible=false
        end)
    end
    local fruitButton=incomeButton(page,"Фрукты: все  ▾",12,89,242,29)
    fruitButton.Visible=false;fruitButton.TextSize=12
    local fruitMenu=new("Frame",page,{Position=UDim2.fromOffset(10,121),Size=UDim2.fromOffset(460,218),BackgroundColor3=uiTheme.field,BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
    new("UICorner",fruitMenu,{CornerRadius=UDim.new(0,9)});glass(fruitMenu,0,true)
    local fruitAll=incomeButton(fruitMenu,"Все фрукты",8,5,216,26,32)
    local fruitDone=incomeButton(fruitMenu,"Готово",232,5,220,26,32)
    fruitDone.BackgroundColor3=uiTheme.accent
    local fruitScroll=new("ScrollingFrame",fruitMenu,{Position=UDim2.fromOffset(4,36),Size=UDim2.fromOffset(452,178),CanvasSize=UDim2.fromOffset(0,math.ceil(#extraNames.Fruit/3)*29+8),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=4,ZIndex=31,ClipsDescendants=true})
    local fruitCards={}
    local function fruitCategories()
        local categories={}
        for _,name in ipairs(extraNames.Fruit) do
            if allFruits or fruitChoices[name] then categories[#categories+1]=name end
        end
        return categories
    end
    local function renderFruitChoices()
        local count,only=0,nil
        for name,b in pairs(fruitCards) do
            local enabled=not allFruits and fruitChoices[name]==true
            if enabled then count=count+1;only=name end
            b.Text=(enabled and "✓ " or "")..name
            b.BackgroundColor3=enabled and uiTheme.accentSoft or uiTheme.card
        end
        fruitAll.Text=allFruits and "✓ Все фрукты" or "Все фрукты"
        fruitAll.BackgroundColor3=allFruits and uiTheme.accentSoft or uiTheme.card
        fruitButton.Text=allFruits and "Фрукты: все  ▾" or count==1 and ("Фрукт: "..only.."  ▾") or ("Фрукты: "..count.." выбрано  ▾")
        fruitDone.Text=allFruits and "Готово: все" or ("Готово: "..count)
    end
    for i,key in ipairs(extraNames.Fruit) do
        local b=incomeButton(fruitScroll,key,4+((i-1)%3)*147,4+math.floor((i-1)/3)*29,140,25,32)
        b.TextSize=11;fruitCards[key]=b
        on(b.Activated,function()
            if uiTheme.findBusy then return end
            if allFruits then allFruits=false;fruitChoices={} end
            fruitChoices[key]=not fruitChoices[key] or nil
            if clearRows then clearRows() end
            renderFruitChoices()
        end)
    end
    on(fruitAll.Activated,function()
        if uiTheme.findBusy then return end
        allFruits=true;fruitChoices={}
        if clearRows then clearRows() end
        renderFruitChoices()
    end)
    on(fruitDone.Activated,function() fruitMenu.Visible=false end)
    renderFruitChoices()
    local groupButton=incomeButton(page,"Список: все  ▾",266,89,202,29)
    groupButton.Visible=false;groupButton.TextSize=12
    local groupMenu=new("ScrollingFrame",page,{Position=UDim2.fromOffset(266,121),Size=UDim2.fromOffset(202,218),CanvasSize=UDim2.fromOffset(0,0),ScrollBarThickness=4,BackgroundColor3=uiTheme.field,BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
    new("UICorner",groupMenu,{CornerRadius=UDim.new(0,9)});glass(groupMenu,0,true)
    local chosen={}
    local mutationNames={"Sugarplum","Shiny","Wet","Bloom","Electric","Chocolate","Gold","Toxic","Gingerbread","Candy Cane","Diamond","Rainbow","Volcanic","Dark Matter","Frozen","Void","Astral","Nebula","Divine","Jolly","Glitched","Aurora"}
    local filterPanel=new("Frame",page,{Position=UDim2.fromOffset(10,89),Size=UDim2.fromOffset(460,250),BackgroundColor3=uiTheme.surface,BorderSizePixel=0,Visible=false,Active=true,ZIndex=30})
    new("UICorner",filterPanel,{CornerRadius=UDim.new(0,9)});glass(filterPanel,0,true)
    local filterTitle=pageLabel(filterPanel,"Выбор мутаций",12,3,235,23)
    filterTitle.ZIndex=32;filterTitle.Font=Enum.Font.GothamBold;filterTitle.TextSize=14
    local resetFilter=incomeButton(filterPanel,"Сброс",256,3,90,23,32)
    local doneFilter=incomeButton(filterPanel,"Готово",353,3,98,23,32)
    doneFilter.BackgroundColor3=uiTheme.accent
    local filterButtons={}
    local matchButtons={}
    for i,opt in ipairs({{"One","По одной"},{"Any","Любая"},{"All","Все вместе"}}) do
        local key=opt[1]
        local b=incomeButton(filterPanel,opt[2],8+(i-1)*149,157,144,25,32)
        b.TextSize=12;matchButtons[key]=b
        b.BackgroundColor3=key==matchMode and uiTheme.accentSoft or uiTheme.card
        on(b.Activated,function()
            matchMode=key
            for mode,button in pairs(matchButtons) do button.BackgroundColor3=mode==key and uiTheme.accentSoft or uiTheme.card end
        end)
    end
    local function rangeInput(x,y)
        local b=new("TextBox",filterPanel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(78,24),Text="0",ClearTextOnFocus=false,BackgroundColor3=uiTheme.field,TextColor3=uiTheme.text,TextSize=13,Font=Enum.Font.Gotham,BorderSizePixel=0,ZIndex=32})
        new("UICorner",b,{CornerRadius=UDim.new(0,6)});glass(b,0,true);return b
    end
    local giantMin=rangeInput(112,185)
    local giantMax=rangeInput(227,185)
    local mutMin=rangeInput(112,215)
    local mutMax=rangeInput(227,215)
    local giantLabel=pageLabel(filterPanel,"Giant % от",12,185,95,24);giantLabel.ZIndex=32;giantLabel.TextSize=12
    local giantTo=pageLabel(filterPanel,"до",197,185,25,24);giantTo.ZIndex=32;giantTo.TextSize=12
    local giantHint=pageLabel(filterPanel,"0 = без лимита",313,185,139,24);giantHint.ZIndex=32;giantHint.TextSize=11;giantHint.TextColor3=uiTheme.muted
    local mutLabel=pageLabel(filterPanel,"Мутаций от",12,215,95,24);mutLabel.ZIndex=32;mutLabel.TextSize=12
    local mutTo=pageLabel(filterPanel,"до",197,215,25,24);mutTo.ZIndex=32;mutTo.TextSize=12
    local mutHint=pageLabel(filterPanel,"0 = без лимита",313,215,139,24);mutHint.ZIndex=32;mutHint.TextSize=11;mutHint.TextColor3=uiTheme.muted
    local function updateFilters()
        local count=0
        for name,b in pairs(filterButtons) do
            local enabled=chosen[name]==true
            b.Text=(enabled and "✓ " or "")..name
            b.BackgroundColor3=enabled and uiTheme.accentSoft or uiTheme.card
            if enabled then count=count+1 end
        end
        local lo,hi=tonumber(mutMin.Text) or 0,tonumber(mutMax.Text) or 0
        if lo>0 or hi>0 then
            fruitFilter.Text="Мутации: "..lo.."–"..(hi>0 and tostring(hi) or "∞")..(count>0 and (" · "..count.." выб.") or "").."  ▾"
        else
            fruitFilter.Text=count>0 and ("Мутации: "..count.." выбрано  ▾") or "Мутации: любые  ▾"
        end
    end
    for i,name in ipairs(mutationNames) do
        local b=incomeButton(filterPanel,name,8+((i-1)%4)*112,29+math.floor((i-1)/4)*21,106,19,32)
        b.TextSize=11;filterButtons[name]=b
        on(b.Activated,function() chosen[name]=not chosen[name] or nil;updateFilters() end)
    end
    on(fruitFilter.Activated,function() if not uiTheme.findBusy then eggMenu.Visible=false;fruitMenu.Visible=false;groupMenu.Visible=false;filterPanel.Visible=not filterPanel.Visible end end)
    on(eggButton.Activated,function() if not uiTheme.findBusy then filterPanel.Visible=false;fruitMenu.Visible=false;groupMenu.Visible=false;eggMenu.Visible=not eggMenu.Visible end end)
    on(fruitButton.Activated,function() if not uiTheme.findBusy then filterPanel.Visible=false;eggMenu.Visible=false;groupMenu.Visible=false;fruitMenu.Visible=not fruitMenu.Visible end end)
    on(resetFilter.Activated,function() chosen={};giantMin.Text="0";giantMax.Text="0";mutMin.Text="0";mutMax.Text="0";updateFilters() end)
    on(doneFilter.Activated,function() updateFilters();filterPanel.Visible=false end)
    local unitMenu=new("ScrollingFrame",page,{Position=UDim2.fromOffset(122,88),Size=UDim2.fromOffset(132,210),CanvasSize=UDim2.fromOffset(0,28*#units),ScrollBarThickness=4,BackgroundColor3=uiTheme.field,BorderSizePixel=0,Visible=false,ZIndex=30})
    new("UICorner",unitMenu,{CornerRadius=UDim.new(0,7)});glass(unitMenu,0,true)
    for i,u in ipairs(units) do
        local b=incomeButton(unitMenu,u.." /с",4,(i-1)*28+2,120,24,31)
        b.TextSize=12
        on(b.Activated,function() unit=u;unitButton.Text=u.." /с  ▾";unitMenu.Visible=false end)
    end
    on(unitButton.Activated,function() unitMenu.Visible=not unitMenu.Visible end)
    local info=pageLabel(page,"Выбери доход и нажми «Найти».",12,89,456,32)
    info.TextColor3=uiTheme.muted;info.TextSize=12
    local results=new("ScrollingFrame",page,{Position=UDim2.fromOffset(9,124),Size=UDim2.fromOffset(462,216),CanvasSize=UDim2.fromOffset(0,0),ScrollBarThickness=5,BackgroundColor3=uiTheme.field,BorderSizePixel=0,ClipsDescendants=true})
    new("UICorner",results,{CornerRadius=UDim.new(0,9)});glass(results,0,true)
    local empty=pageLabel(results,"Здесь появятся подходящие предложения",12,15,431,28)
    empty.TextColor3=uiTheme.muted;empty.TextSize=13
    local rows,seen={},{}
    local activeGroups,groupCards={},{}
    local groupChoice=nil
    local resultMatchMode=nil
    local scanning,cancelled=false,false
    local confirming=nil
    local function status(s) if alive then info.Text=s end end
    local function resetConfirm()
        if confirming then
            local old=confirming;confirming=nil
            if old.button.Parent and not old.done then old.button.Text="Купить";old.button.BackgroundColor3=uiTheme.green end
        end
    end
    local function locked()
        return running or busy or activeSaleWorkers>0 or uiTheme.findBusy or env.DanzlerMarketPending or player:GetAttribute("MarketPending")
    end
    local function request(...)
        local token={}
        env.DanzlerMarketPending=token
        local ok,r=pcall(function(...) return market:InvokeServer(...) end,...)
        if env.DanzlerMarketPending==token then env.DanzlerMarketPending=nil end
        if ok and type(r)=="table" then return r end
        return nil
    end
    clearRows=function()
        resetConfirm()
        for _,r in ipairs(rows) do r.row:Destroy() end
        rows={};seen={};results.CanvasSize=UDim2.fromOffset(0,0);results.CanvasPosition=Vector2.zero
        activeGroups={};groupChoice=nil;resultMatchMode=nil;groupButton.Text="Список: все  ▾";groupMenu.Visible=false
        for _,b in pairs(groupCards) do b.Visible=false end
        empty.Visible=true;empty.Text="Здесь появятся подходящие предложения"
    end
    local function orderRows()
        if kind~="Pet" then
            table.sort(rows,function(a,b)
                if a.price==b.price then return a.id<b.id end
                return a.price<b.price
            end)
        end
        local y,visible=5,0
        local counts={}
        for _,item in ipairs(rows) do
            for _,name in ipairs(activeGroups) do
                if item.mutations[name:lower()] then counts[name]=(counts[name] or 0)+1 end
            end
            local show=not groupChoice or item.mutations[groupChoice:lower()]==true
            item.row.Visible=show
            if show then
                item.row.Position=UDim2.fromOffset(5,y)
                y=y+item.height+5;visible=visible+1
            end
        end
        results.CanvasSize=UDim2.fromOffset(0,y+5)
        empty.Visible=visible==0
        if visible==0 then empty.Text=scanning and "Поиск предложений…" or "В этом списке ничего не найдено" end
        for _,b in pairs(groupCards) do b.Visible=false end
        for i,name in ipairs(activeGroups) do
            local b=groupCards[name]
            b.Visible=true;b.Position=UDim2.fromOffset(5,4+(i-1)*29)
            b.Text=name.." ("..(counts[name] or 0)..")"
            b.BackgroundColor3=groupChoice==name and uiTheme.accentSoft or uiTheme.card
        end
        groupMenu.CanvasSize=UDim2.fromOffset(0,#activeGroups*29+8)
        groupButton.Text=groupChoice and (groupChoice.." ("..(counts[groupChoice] or 0)..")  ▾") or resultMatchMode=="All" and ("Все вместе ("..#rows..")") or ("Все ("..#rows..")")
    end
    for _,name in ipairs(mutationNames) do
        local b=incomeButton(groupMenu,name,5,4,190,25,32)
        b.Visible=false;b.TextSize=12;groupCards[name]=b
        on(b.Activated,function()
            if uiTheme.findBusy and not scanning then return end
            resetConfirm();groupChoice=name;groupMenu.Visible=false;results.CanvasPosition=Vector2.zero
            orderRows()
        end)
    end
    on(groupButton.Activated,function()
        if #activeGroups==0 or (uiTheme.findBusy and not scanning) then return end
        eggMenu.Visible=false;fruitMenu.Visible=false;filterPanel.Visible=false
        groupMenu.Visible=not groupMenu.Visible
    end)
    local function selectMode(target)
        if kind==target then return end
        if scanning or locked() then status("Сначала останови поиск и автоторговлю.");return end
        kind=target
        for key,b in pairs(modeButtons) do b.BackgroundColor3=key==kind and uiTheme.accentSoft or uiTheme.card end
        amountTitle.Text=kind=="Pet" and "Доход от" or "Мутации и размер Giant"
        amount.Visible=kind=="Pet";unitButton.Visible=kind=="Pet";fruitFilter.Visible=kind~="Pet"
        eggButton.Visible=kind=="Egg";fruitButton.Visible=kind=="Fruit";groupButton.Visible=kind~="Pet"
        info.Position=UDim2.fromOffset(12,kind~="Pet" and 120 or 89)
        results.Position=UDim2.fromOffset(9,kind~="Pet" and 155 or 124)
        results.Size=UDim2.fromOffset(462,kind~="Pet" and 185 or 216)
        unitMenu.Visible=false;filterPanel.Visible=false;eggMenu.Visible=false;fruitMenu.Visible=false;groupMenu.Visible=false;clearRows()
        status(kind=="Egg" and "Выбери яйцо и мутации. Дешёвые сначала." or kind=="Fruit" and "Выбери мутации. Дешёвые сначала." or "Выбери доход и нажми «Найти».")
    end
    for key,b in pairs(modeButtons) do
        local target=key
        on(b.Activated,function() selectMode(target) end)
    end
    local function addRow(e,n,estimated)
        local resultKind=kind
        local isItem=kind~="Pet"
        local height=isItem and 104 or 67
        local y=#rows*(height+5)+5
        local row=new("Frame",results,{Position=UDim2.fromOffset(5,y),Size=UDim2.fromOffset(443,height),BackgroundColor3=uiTheme.card,BorderSizePixel=0})
        new("UICorner",row,{CornerRadius=UDim.new(0,8)});glass(row,0,true)
        local rarity=uiTheme.accent
        for i,t in ipairs(tiers) do if e.Tier==t then rarity=Color3.fromRGB(table.unpack(rarityColors[i]));break end end
        new("Frame",row,{Position=UDim2.fromOffset(0,7),Size=UDim2.fromOffset(3,height-14),BackgroundColor3=rarity,BorderSizePixel=0})
        local name=pageLabel(row,tostring(e.Name),10,3,290,22);name.Font=Enum.Font.GothamBold;name.TextSize=14
        local mutations=uiTheme.mutationText(e.Mutation)
        local giant=(tonumber(e.Giant) or 0)>0 and (" · Giant +"..e.Giant.."%") or ""
        local detail=pageLabel(row,(isItem and "" or tostring(e.Tier).." · ")..mutations..giant,10,24,294,isItem and 75 or 18)
        detail.TextColor3=uiTheme.muted;detail.TextSize=11;detail.TextWrapped=isItem
        detail.TextYAlignment=Enum.TextYAlignment.Top
        if not isItem then
            detail.TextTruncate=Enum.TextTruncate.AtEnd
            local income=pageLabel(row,(estimated and "≈ " or "")..formatIncome(n),10,43,284,20)
            income.TextColor3=Color3.fromRGB(103,232,184);income.Font=Enum.Font.GothamBold;income.TextSize=14
        end
        local price=pageLabel(row,tostring(e.Price).." P",312,5,120,21)
        price.TextXAlignment=Enum.TextXAlignment.Center;price.Font=Enum.Font.GothamBold
        local button=incomeButton(row,"Купить",312,29,121,30)
        button.BackgroundColor3=uiTheme.green
        local item={row=row,button=button,done=false,price=e.Price,id=e.Id,height=height,mutations=uiTheme.mutationSet(e.Mutation)}
        if isItem then
            local countLabel=pageLabel(row,"Мутаций: "..uiTheme.mutationCount(item.mutations),312,64,121,22)
            countLabel.TextSize=12;countLabel.TextColor3=uiTheme.muted;countLabel.TextXAlignment=Enum.TextXAlignment.Center
        end
        rows[#rows+1]=item
        empty.Visible=false
        button.Activated:Connect(function()
            if item.done or not alive then return end
            if locked() then status("Сначала останови поиск и автоторговлю.");return end
            if not balance() or balance()<e.Price then status("Недостаточно P для покупки.");return end
            if confirming~=item then
                resetConfirm();confirming=item;button.Text="Подтвердить";button.BackgroundColor3=uiTheme.accent
                status("Подтверди: "..e.Name.." за "..e.Price.." P.")
                task.delay(8,function() if alive and confirming==item then resetConfirm();status("Подтверждение истекло.") end end)
                return
            end
            resetConfirm()
            uiTheme.findBusy=true;button.Text="..."
            task.spawn(function()
                local r=request("buy",e.Id,"Points",e.Price)
                uiTheme.findBusy=false
                if not alive then return end
                local code=r and r.code or "Нет ответа"
                if r and r.ok~=false and (code=="Bought" or code=="Inbox") then
                    item.done=true;button.Text=code=="Inbox" and "В Inbox" or "Куплено";button.BackgroundColor3=uiTheme.field
                    if resultKind=="Fruit" then sessionStats.fruitBuys=sessionStats.fruitBuys+1
                    elseif resultKind=="Egg" then sessionStats.eggBuys=sessionStats.eggBuys+1
                    else sessionStats.petBuys=sessionStats.petBuys+1 end
                    sessionStats.spent=sessionStats.spent+e.Price
                    refreshStats();refreshBalance();status("Куплено: "..e.Name.." · "..e.Price.." P")
                    record("Ручная покупка: "..e.Name.." "..e.Price.." P")
                elseif code=="Gone" or code=="PriceUp" then
                    item.done=true;button.Text="Недоступно";button.BackgroundColor3=uiTheme.field;status("Лот изменился или уже куплен.")
                elseif not r then
                    item.done=true;button.Text="Проверь";button.BackgroundColor3=uiTheme.field;status("Нет ответа. Проверь инвентарь перед повтором.")
                else
                    button.Text="Купить";status("Покупка не прошла: "..tostring(code))
                end
            end)
        end)
    end
    on(go.Activated,function()
        if scanning then cancelled=true;go.Text="Стоп...";return end
        if locked() then status("Останови автоторговлю перед ручным поиском.");return end
        local a=0
        if kind=="Pet" then a=tonumber((amount.Text:gsub(",","."))) end
        local cap=tonumber((maxPrice.Text:gsub(",",".")))
        local minGiant,maxGiant,minMut,maxMut=0,0,0,0
        if kind~="Pet" then
            minGiant=tonumber((giantMin.Text:gsub(",",".")))
            maxGiant=tonumber((giantMax.Text:gsub(",",".")))
            minMut=tonumber(mutMin.Text)
            maxMut=tonumber(mutMax.Text)
            local function validCount(n) return n and n==n and n>=0 and n<math.huge and n==math.floor(n) end
            if not validCount(minMut) or not validCount(maxMut) or (maxMut>0 and maxMut<minMut) then
                status("Мутации: целые числа от 0, верхний предел 0 = без лимита.")
                filterPanel.Visible=true
                return
            end
        end
        if kind=="Egg" and not eggChoice then status("Сначала выбери конкретное яйцо.");eggMenu.Visible=true;return end
        if not a or a~=a or a<0 or a*unitValues[unit]>=math.huge or not cap or cap~=cap or cap<0 or cap>=math.huge or not minGiant or minGiant~=minGiant or minGiant<0 or minGiant>=math.huge or not maxGiant or maxGiant~=maxGiant or maxGiant<0 or maxGiant>=math.huge or (maxGiant>0 and maxGiant<minGiant) then status("Проверь доход, цену и диапазон Giant.");return end
        local minimum=a*unitValues[unit]
        local required={}
        for name,v in pairs(chosen) do if v then required[name]=true end end
        local scanKind=kind
        local categories=scanKind=="Egg" and {eggChoice} or scanKind=="Fruit" and fruitCategories() or tiers
        if #categories==0 then status("Выбери хотя бы один фрукт или все фрукты.");fruitMenu.Visible=true;return end
        local scanMode=matchMode
        unitMenu.Visible=false;filterPanel.Visible=false;eggMenu.Visible=false;fruitMenu.Visible=false;groupMenu.Visible=false;clearRows()
        if scanKind~="Pet" then
            resultMatchMode=scanMode
            if scanMode~="All" then
                for _,name in ipairs(mutationNames) do if required[name] then activeGroups[#activeGroups+1]=name end end
                groupChoice=activeGroups[1]
            end
        end
        empty.Text="Поиск предложений…"
        scanning=true;cancelled=false;uiTheme.findBusy=true;go.Text="Стоп"
        go.BackgroundColor3=uiTheme.red
        orderRows()
        task.spawn(function()
            local unknown,failed,checked=0,0,0
            local ok,err=pcall(function()
                for ti=#categories,1,-1 do
                    local tier=categories[ti]
                    local p,pages=1,1
                    while alive and not cancelled and p<=pages do
                        status(tier.." · категория "..(#categories-ti+1).."/"..#categories.." · стр. "..p.."/"..pages.." · найдено "..#rows)
                        local r
                        for attempt=1,3 do
                            if cancelled or not alive then break end
                            local waited=0
                            while player:GetAttribute("MarketPending") and alive and not cancelled and waited<15 do task.wait(0.5);waited=waited+0.5 end
                            if cancelled or not alive or player:GetAttribute("MarketPending") then break end
                            r=request("list",scanKind,"Points",tier,p)
                            if r and r.ok then break end
                            if r and (r.code=="Later" or r.code=="Busy") then
                                local pause=tonumber(r.retryAfter or r.wait) or 3
                                if pause~=pause or pause<0 then pause=3 end
                                status("Пауза сервера · найдено "..#rows)
                                for _=1,math.ceil(math.max(3,pause)*2) do if cancelled or not alive then break end;task.wait(0.5) end
                            else break end
                        end
                        if cancelled or not alive then break end
                        if not r or not r.ok or type(r.entries)~="table" then failed=failed+1;break end
                        local total=tonumber(r.pages)
                        if total and total==total and total<math.huge then pages=math.max(1,math.floor(total)) end
                        checked=checked+1
                        for _,e in ipairs(r.entries) do
                            if type(e)=="table" and type(e.Id)=="string" and not seen[e.Id] and e.Mine==false and e.Currency=="Points" and type(e.Price)=="number" and e.Price==e.Price and e.Price>0 and e.Price<math.huge then
                                seen[e.Id]=true
                                if cap==0 or e.Price<=cap then
                                    if scanKind~="Pet" then
                                        if (e.Tier==tier or (scanKind=="Fruit" and e.Name==tier)) and uiTheme.matchesMutation(e,required,minGiant,maxGiant,scanMode,minMut,maxMut) then addRow(e,0,false) end
                                    else
                                        local n=tonumber(e.Income);local estimated=false
                                        if not n or n~=n or n<=0 or n>=math.huge then n=offlineIncome(e.Tier,e.Mutation,e.Giant,e.Name);estimated=true end
                                        if not n then unknown=unknown+1 elseif n>=minimum then addRow(e,n,estimated) end
                                    end
                                end
                            end
                        end
                        orderRows()
                        p=p+1
                        task.wait(1.1)
                    end
                    if cancelled or not alive then break end
                end
            end)
            scanning=false;uiTheme.findBusy=false
            if not alive then return end
            go.Text="Найти";go.BackgroundColor3=uiTheme.accent
            orderRows()
            if #rows==0 then empty.Text="Подходящих предложений не найдено" end
            status((not ok and "Ошибка поиска" or cancelled and "Остановлено" or "Готово").." · найдено "..#rows.." · страниц "..checked..(unknown>0 and (" · без дохода "..unknown) or "")..(failed>0 and (" · пропуск "..failed) or ""))
            if not ok then warn("[FIND]",err) end
        end)
    end)
    on(uiTheme.findTab.Activated,function()
        currentPage="Find";currentExtra=nil;renderExtra()
    end)
    renderExtra()
end

uiTheme.setupFinder()

-- Final visual polish: keep catalog imagery and inputs opaque and readable.
function uiTheme.finishAppearance()
    panel.BackgroundTransparency=0.22
    header.BackgroundTransparency=0.26
    statsOverlay.BackgroundTransparency=0.20
    for _,p in ipairs({petPage,resalePage,settingsPage,uiTheme.findPage}) do
        p.BackgroundTransparency=0.32
    end
    for _,b in ipairs({petTab,extraButtons.Egg,extraButtons.Fruit,resaleTab,settingsTab,uiTheme.findTab}) do
        b.BackgroundTransparency=0.10;b.TextSize=13
    end
    title.TextSize=17;title.Text="Danzler Market 11.15"
    status.TextColor3=Color3.fromRGB(153,232,221)
    start.TextSize=14;check.TextSize=13;statsButton.TextSize=13
    profitText.TextSize=13
end
uiTheme.finishAppearance()

-- Tree farm window (user-provided module, separate scope).
function uiTheme.openTreeFarm()
    if uiTheme.treeFarmClose then uiTheme.treeFarmClose();return end
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local character = player.Character or player.CharacterAdded:Wait()
local rootPart = character:WaitForChild("HumanoidRootPart")

-- ================= НАСТРОЙКИ =================
-- Настройки постепенного ТП (медленный режим)
local STEP_SIZE = 1.6           -- длина одного шага в студах
local STEP_DELAY = 0.01         -- пауза между шагами в секундах

-- Настройки полета (Tween)
local TWEEN_SPEED = 10          -- скорость полета
local TREE_HEIGHT_OFFSET = 2
local HEIGHT_OFFSET = 5         -- запас по высоте, чтобы не проваливаться под пол

-- Настройки фарма
local CHECK_TREE_EXISTS = false -- false = рубит все точки подряд (без пропусков)
local TREE_CHECK_RADIUS = 10    -- радиус поиска ствола/кроны вокруг точки
local TREE_MIN_HEIGHT = 2       -- мин. высота над землёй
local CHOP_DURATION = 2         -- зоны 26–28
local ZONE_29_CHOP_DURATION = 33 -- запасной лимит без Health
local SMART_CHOP_LIMIT = 33      -- общий лимит на дерево
local NO_DAMAGE_LIMIT = 4        -- пропуск, если Health не уменьшается
local FRUIT_SEARCH_TIME = 3     -- ожидание появления плода
local FRUIT_SCAN_RADIUS = 50   -- поиск плодов вокруг точки
local EMPTY_RECHECK_TIME = 1.2 -- даем объектам прогрузиться
local WAIT_AFTER_COLLECT = 0.5  -- пауза после сбора фрукта
local CYCLE_DELAY = 2           -- пауза в безопасной зоне после сдачи фрукта
local RESPAWN_SETTLE = 0       -- после сброса таймера начинать сразу
local DELIVERY_CONFIRM_TIME = 4 -- ожидание подтверждения в инвентаре
local FALLBACK_WAIT = 180       -- сколько секунд ждать, если таймер не найден на экране

-- Координаты
local SAFE_ZONE = Vector3.new(77.822, 2.790, 19.811)

local ZONES = {
	["Зона 26"] = {
		Vector3.new(1547.295, 5.392, 25.930),
		Vector3.new(1523.686, 5.122, 31.034),
		Vector3.new(1530.512, 5.371, 2.417),
		Vector3.new(1520.401, 5.186, -26.142),
		Vector3.new(1546.675, 5.351, -33.565),
	},
	["Зона 27"] = {
		Vector3.new(1598.372, 4.527, 27.490),
		Vector3.new(1571.364, 5.006, 33.969),
		Vector3.new(1586.158, 5.190, 1.304),
		Vector3.new(1578.315, 2.790, -21.157),
		Vector3.new(1597.366, 3.689, -28.313),
	},
	["Зона 28"] = {
		Vector3.new(1654.004, 4.850, 33.748),
		Vector3.new(1634.013, 4.899, 25.542),
		Vector3.new(1644.735, 4.921, 5.866),
		Vector3.new(1633.462, 5.190, -27.981),
		Vector3.new(1656.112, 5.190, -28.921),
	},
	["Зона 29"] = {
		Vector3.new(1691.923, 4.968, 27.883),
		Vector3.new(1713.561, 5.190, 34.288),
		Vector3.new(1696.853, 5.168, 3.283),
		Vector3.new(1716.418, 5.190, -32.945),
		Vector3.new(1692.513, 3.327, -36.005),
	}
}

local ZONE_ORDER = {"Зона 26","Зона 27","Зона 28","Зона 29"}
local selectedZones = {}
for _, zone in ipairs(ZONE_ORDER) do selectedZones[zone] = true end
local farmRunning = false
local farmLoopActive = false
local deliveryCheckActive = false
local respawn = {generation=0,readyAt=0,last=nil,phase="idle"}
local moveMode = 1
local isMoving = false
local currentTween = nil
local function getTargetTrees()
	local list = {}
	for _, zone in ipairs(ZONE_ORDER) do
		if selectedZones[zone] then
			for _, pos in ipairs(ZONES[zone]) do list[#list+1] = pos end
		end
	end
	return list
end

if playerGui:FindFirstChild("TreeFarmGUI") then
	playerGui.TreeFarmGUI:Destroy()
end

-- ================= СОЗДАНИЕ GUI =================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TreeFarmGUI"
screenGui.DisplayOrder = 995
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 300, 0, 440)
mainFrame.Position = UDim2.new(0.05, 0, 0.12, 0)
mainFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
mainFrame.BorderSizePixel = 0
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 10)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(60, 60, 75)
mainStroke.Thickness = 1.5
mainStroke.Parent = mainFrame

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 32)
header.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
header.BorderSizePixel = 0
header.Parent = mainFrame

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 10)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Рубка деревьев"
title.TextColor3 = Color3.fromRGB(240, 240, 250)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 24, 0, 24)
closeBtn.Position = UDim2.new(1, -28, 0, 4)
closeBtn.BackgroundColor3 = Color3.fromRGB(190, 60, 60)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.Parent = header

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -20, 0, 25)
statusLabel.Position = UDim2.new(0, 10, 0, 38)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Статус: Остановлен"
statusLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 12
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = mainFrame

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(1, -20, 0, 36)
toggleBtn.Position = UDim2.new(0, 10, 0, 68)
toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 160, 85)
toggleBtn.Text = "ЗАПУСТИТЬ ФАРМ"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
toggleBtn.Parent = mainFrame

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 8)
toggleCorner.Parent = toggleBtn

local modeBtn = Instance.new("TextButton")
modeBtn.Size = UDim2.new(1, -20, 0, 32)
modeBtn.Position = UDim2.new(0, 10, 0, 152)
modeBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
modeBtn.Text = "Режим: Постепенный ТП"
modeBtn.TextColor3 = Color3.fromRGB(220, 220, 235)
modeBtn.Font = Enum.Font.GothamSemibold
modeBtn.TextSize = 13
modeBtn.Parent = mainFrame

local modeCorner = Instance.new("UICorner")
modeCorner.CornerRadius = UDim.new(0, 8)
modeCorner.Parent = modeBtn

local tpTitle = Instance.new("TextLabel")
tpTitle.Size = UDim2.new(1, -20, 0, 20)
tpTitle.Position = UDim2.new(0, 10, 0, 192)
tpTitle.BackgroundTransparency = 1
tpTitle.Text = "Быстрый телепорт:"
tpTitle.TextColor3 = Color3.fromRGB(160, 160, 185)
tpTitle.Font = Enum.Font.GothamBold
tpTitle.TextSize = 12
tpTitle.TextXAlignment = Enum.TextXAlignment.Left
tpTitle.Parent = mainFrame

local function createTpButton(text, pos, size, bgColor)
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bgColor
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 12
	btn.Parent = mainFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	return btn
end

local safeBtn = createTpButton("База (Safe)", UDim2.new(0, 10, 0, 218), UDim2.new(1, -20, 0, 32), Color3.fromRGB(45, 110, 155))
local z26Btn  = createTpButton("Зона 26",     UDim2.new(0, 10, 0, 258), UDim2.new(0.5, -14, 0, 34), Color3.fromRGB(65, 65, 85))
local z27Btn  = createTpButton("Зона 27",     UDim2.new(0.5, 4, 0, 258), UDim2.new(0.5, -14, 0, 34), Color3.fromRGB(65, 65, 85))
local z28Btn  = createTpButton("Зона 28",     UDim2.new(0, 10, 0, 300), UDim2.new(0.5, -14, 0, 34), Color3.fromRGB(65, 65, 85))
local z29Btn  = createTpButton("Зона 29",     UDim2.new(0.5, 4, 0, 300), UDim2.new(0.5, -14, 0, 34), Color3.fromRGB(65, 65, 85))

local zoneButtons = {}
local function renderZones()
	for zone, btn in pairs(zoneButtons) do
		btn.BackgroundColor3 = selectedZones[zone] and Color3.fromRGB(49,135,122) or Color3.fromRGB(55,52,71)
		btn.Text = (selectedZones[zone] and "✓ " or "") .. zone:sub(-2)
	end
end
for i, zone in ipairs(ZONE_ORDER) do
	local key = zone
	local btn = createTpButton(zone:sub(-2), UDim2.new((i-1)/4,10,0,112), UDim2.new(0.25,-14,0,32), Color3.fromRGB(49,135,122))
	zoneButtons[key] = btn
	btn.Activated:Connect(function()
		selectedZones[key] = not selectedZones[key]
		if #getTargetTrees() == 0 then selectedZones[key] = true end
		renderZones()
	end)
end
renderZones()

local saleEnabled = false
local saleArmedAt = nil
local saleChosen = {}
for _, name in ipairs(extraNames.Fruit) do saleChosen[name] = true end
local saleButton = createTpButton("Продажа 10 P: ВЫКЛ", UDim2.fromOffset(10,344), UDim2.new(1,-20,0,32), Color3.fromRGB(55,52,71))
local saleFilterButton = createTpButton("Продавать: все фрукты ▾", UDim2.fromOffset(10,381), UDim2.new(1,-20,0,25), Color3.fromRGB(55,70,90))
local saleStatus = Instance.new("TextLabel")
saleStatus.BackgroundTransparency = 1
saleStatus.Position = UDim2.fromOffset(10,409)
saleStatus.Size = UDim2.new(1,-20,0,23)
saleStatus.Text = "Продажа выключена"
saleStatus.TextColor3 = Color3.fromRGB(186,220,220)
saleStatus.TextSize = 11
saleStatus.TextXAlignment = Enum.TextXAlignment.Left
saleStatus.TextTruncate = Enum.TextTruncate.AtEnd
saleStatus.Parent = mainFrame

local filter = Instance.new("Frame")
filter.Size = UDim2.new(1,-12,0,316)
filter.Position = UDim2.fromOffset(6,112)
filter.BackgroundColor3 = Color3.fromRGB(30,39,49)
filter.ZIndex = 20
filter.Visible = false
filter.Parent = mainFrame
local filterScroll = Instance.new("ScrollingFrame")
filterScroll.Position = UDim2.fromOffset(5,38)
filterScroll.Size = UDim2.new(1,-10,1,-44)
filterScroll.CanvasSize = UDim2.fromOffset(0,math.ceil(#extraNames.Fruit/2)*29)
filterScroll.ScrollBarThickness = 4
filterScroll.BackgroundTransparency = 1
filterScroll.ZIndex = 21
filterScroll.Parent = filter
local function filterButton(parent,txt,x,y,w,h,z)
	local b = Instance.new("TextButton")
	b.Position = UDim2.fromOffset(x,y)
	b.Size = UDim2.fromOffset(w,h)
	b.BackgroundColor3 = Color3.fromRGB(54,64,78)
	b.TextColor3 = Color3.fromRGB(240,245,245)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 11
	b.Text = txt
	b.ZIndex = z
	b.Parent = parent
	return b
end
local all = filterButton(filter,"Все",5,5,88,27,22)
local none = filterButton(filter,"Ничего",98,5,88,27,22)
local done = filterButton(filter,"Готово",191,5,92,27,22)
local fruitButtons = {}
local function renderSaleFilter()
	local count = 0
	for name, btn in pairs(fruitButtons) do
		if saleChosen[name] then count = count + 1 end
		btn.Text = (saleChosen[name] and "✓ " or "") .. name
		btn.BackgroundColor3 = saleChosen[name] and Color3.fromRGB(49,113,103) or Color3.fromRGB(54,64,78)
	end
	saleFilterButton.Text = "Продавать: " .. (count == #extraNames.Fruit and "все фрукты" or tostring(count) .. " видов") .. " ▾"
end
for i, name in ipairs(extraNames.Fruit) do
	local key = name
	local b = filterButton(filterScroll,name,((i-1)%2)*139,math.floor((i-1)/2)*29,135,25,22)
	fruitButtons[key] = b
	b.Activated:Connect(function() saleChosen[key] = not saleChosen[key];renderSaleFilter() end)
end
all.Activated:Connect(function() for _, name in ipairs(extraNames.Fruit) do saleChosen[name] = true end;renderSaleFilter() end)
none.Activated:Connect(function() for _, name in ipairs(extraNames.Fruit) do saleChosen[name] = false end;renderSaleFilter() end)
done.Activated:Connect(function() filter.Visible = false end)
saleFilterButton.Activated:Connect(function() filter.Visible = not filter.Visible end)
renderSaleFilter()
saleButton.Activated:Connect(function()
	if saleEnabled then
		saleEnabled = false
		saleButton.Text = "Продажа 10 P: ВЫКЛ"
		saleButton.BackgroundColor3 = Color3.fromRGB(55,52,71)
		saleStatus.Text = "Продажа выключена"
	elseif saleArmedAt and os.clock()-saleArmedAt < 8 then
		saleEnabled = true
		saleArmedAt = nil
		saleButton.Text = "Продажа 10 P: ВКЛ"
		saleButton.BackgroundColor3 = Color3.fromRGB(49,135,122)
	else
		saleArmedAt = os.clock()
		saleStatus.Text = "Старые и новые, включая редкие: нажми еще раз"
	end
end)

-- ================= ПЕРЕТАСКИВАНИЕ ОКНА =================
local dragging, dragInput, dragStart, startPos

header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

header.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

local dragConnection = UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y
		)
	end
end)

-- ================= ЛОГИКА ПЕРЕДВИЖЕНИЯ И ФАРМА =================
local characterConnection = player.CharacterAdded:Connect(function(newChar)
	character = newChar
	rootPart = newChar:WaitForChild("HumanoidRootPart")
end)

local function cancelMovement()
	isMoving = false
	if currentTween then
		currentTween:Cancel()
		currentTween = nil
	end
end

local function moveTo(targetPos, heightOffset)
	if not rootPart or not rootPart.Parent then return end
	cancelMovement()

	local goalPos = targetPos + Vector3.new(0, heightOffset or HEIGHT_OFFSET, 0)
	local targetCFrame = CFrame.new(goalPos)
	isMoving = true

	local oldAnchored = rootPart.Anchored
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero

	if moveMode == 1 then
		while isMoving and rootPart and rootPart.Parent do
			local currentPos = rootPart.Position
			local diff = goalPos - currentPos
			local dist = diff.Magnitude

			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero

			if dist <= STEP_SIZE then
				rootPart.CFrame = targetCFrame
				break
			end

			local nextPos = currentPos + (diff.Unit * STEP_SIZE)
			if nextPos.Y < goalPos.Y then
				nextPos = Vector3.new(nextPos.X, goalPos.Y, nextPos.Z)
			end
			rootPart.CFrame = CFrame.new(nextPos)
			task.wait(STEP_DELAY)
		end

	elseif moveMode == 2 then
		rootPart.Anchored = true
		local distance = (rootPart.Position - goalPos).Magnitude
		local time = math.max(distance / TWEEN_SPEED, 0.1)
		currentTween = TweenService:Create(
			rootPart,
			TweenInfo.new(time, Enum.EasingStyle.Linear),
			{ CFrame = targetCFrame }
		)
		currentTween:Play()
		currentTween.Completed:Wait()
		currentTween = nil
		rootPart.Anchored = oldAnchored

	else
		rootPart.CFrame = targetCFrame
	end

	if rootPart and rootPart.Parent then
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.Anchored = oldAnchored
	end

	isMoving = false
end

local function isTreePresent(treePos)
	if not CHECK_TREE_EXISTS then return true end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }

	local boxCenter = treePos + Vector3.new(0, TREE_MIN_HEIGHT + 4, 0)
	local boxSize = Vector3.new(TREE_CHECK_RADIUS * 2, 10, TREE_CHECK_RADIUS * 2)
	local parts = workspace:GetPartBoundsInBox(CFrame.new(boxCenter), boxSize, overlapParams)

	for _, part in ipairs(parts) do
		if part.Transparency < 0.9 and not (part.Parent and part.Parent:FindFirstChildOfClass("Humanoid")) then
			return true
		end
	end

	return false
end

-- Читает таймер "Новые деревья в M:SS" с экрана (возвращает секунды или nil)
local function getTreeRespawnSeconds()
	for _, obj in ipairs(playerGui:GetDescendants()) do
		if obj:IsA("TextLabel") and obj.Visible and obj.Text ~= "" then
			local txt = obj.Text
			if string.find(txt, "Новые деревья") or string.find(txt, "New trees") then
				local mins, secs = string.match(txt, "(%d+):(%d+)")
				if mins and secs then
					return tonumber(mins) * 60 + tonumber(secs)
				end
			end
		end
	end
	return nil
end

-- Observe the visible countdown continuously during the farm run.
local function observeRespawn()
	local live = getTreeRespawnSeconds()
	if live == nil then return end
	if respawn.last ~= nil and live > respawn.last + 10 then
		respawn.generation = respawn.generation + 1
		respawn.readyAt = tick() + RESPAWN_SETTLE
		if respawn.phase == "approach" or respawn.phase == "pickupApproach" then
			cancelMovement()
		end
	end
	respawn.last = live
	if live<=7 and (respawn.phase=="approach" or respawn.phase=="pickupApproach") then cancelMovement() end
end
local function routeStale(generation)
	return respawn.generation~=generation or (respawn.last~=nil and respawn.last<=7)
end
local function waitAfterReset()
	while farmRunning and tick() < respawn.readyAt do
		statusLabel.Text = "Статус: Новые деревья · жду " .. math.ceil(respawn.readyAt - tick()) .. " сек"
		task.wait(0.2)
	end
	return farmRunning
end
local function goSafe()
	respawn.phase = "delivery"
	moveTo(SAFE_ZONE, 0)
	respawn.phase = "idle"
	if not farmRunning then return false end
	return rootPart and rootPart.Parent and (rootPart.Position-SAFE_ZONE).Magnitude <= 7
end
local function waitForTreesRespawn(routeGeneration)
	statusLabel.Text = "Статус: Возврат в безопасную зону"
	if not goSafe() then return false end
	while farmRunning and respawn.generation == routeGeneration do
		if respawn.last == nil then
			statusLabel.Text = "Статус: Таймер деревьев не найден"
		else
			statusLabel.Text = string.format("Статус: Жду обновление (%d:%02d)",math.floor(respawn.last/60),respawn.last%60)
		end
		task.wait(0.5)
	end
	return waitAfterReset()
end

-- Улучшенная экипировка топора (1-й слот)
local function equipAxeSlot1()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	local function isAxe(tool)
		if not tool then return false end
		local name = string.lower(tool.Name)
		return string.find(name, "axe") or string.find(name, "топор") or string.find(name, "pick") or string.find(name, "chop")
	end

	local currentTool = character:FindFirstChildOfClass("Tool")
	if isAxe(currentTool) then
		return currentTool
	end

	VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.One, false, game)
	task.wait(0.08)
	VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.One, false, game)
	task.wait(0.25)

	currentTool = character:FindFirstChildOfClass("Tool")
	if isAxe(currentTool) then
		return currentTool
	end

	local backpack = player:FindFirstChild("Backpack")
	if backpack and humanoid then
		local foundTool = nil
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and isAxe(item) then
				foundTool = item
				break
			end
		end
		if foundTool then
			humanoid:EquipTool(foundTool)
			task.wait(0.25)
			return foundTool
		end
	end

	return nil
end

local fruitNameSet = {}
for _, name in ipairs(extraNames.Fruit) do fruitNameSet[name:lower()] = true end
local function looksLikeFruit(prompt)
	local txt = (prompt.ObjectText .. " " .. prompt.ActionText):lower()
	if txt:find("fruit",1,true) or txt:find("фрукт",1,true) or txt:find("Фрукт",1,true) or txt:find("плод",1,true) or txt:find("Плод",1,true) then return true end
	for _,word in ipairs({"инжир","Инжир","персик","Персик","ягода","Ягода","папай","Папай"}) do
		if txt:find(word,1,true) then return true end
	end
	for name in pairs(fruitNameSet) do
		if txt:find(name,1,true) then return true end
	end
	local node = prompt.Parent
	for _=1,5 do
		if not node or node==workspace then break end
		for _,key in ipairs({"Fruit","FruitName","FruitType"}) do
			local fruit=node:GetAttribute(key)
			if type(fruit)=="string" and fruitNameSet[fruit:lower()] then return true end
		end
		if fruitNameSet[node.Name:lower()] or node.Name:lower()=="fruit" then return true end
		node=node.Parent
	end
	return false
end
local lastUnknownPromptLog = 0
local trackedPrompts
local function getNearestPrompt(radius, refresh)
	local nearest,nearestPos,unknown = nil,nil,nil
	local shortestDist = radius
	local candidates=trackedPrompts
	if not candidates or refresh then
		candidates={}
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("ProximityPrompt") then candidates[obj]=true end
		end
		if trackedPrompts then trackedPrompts=candidates end
	end
	for obj in pairs(candidates) do
		if obj.Enabled and obj.Parent then
			local parent = obj.Parent
			local pos
			if parent:IsA("BasePart") then pos = parent.Position
			elseif parent:IsA("Model") then pos = parent:GetPivot().Position
			elseif parent:IsA("Attachment") then pos = parent.WorldPosition end
			if pos and rootPart and rootPart.Parent then
				local dist = (pos-rootPart.Position).Magnitude
				if dist < shortestDist then
					if looksLikeFruit(obj) then
						shortestDist=dist;nearest=obj;nearestPos=pos
					elseif not unknown then unknown=obj end
				end
			end
		end
	end
	if not nearest and unknown and tick()-lastUnknownPromptLog>15 then
		lastUnknownPromptLog=tick()
		print("[TREE] Неизвестная кнопка:",unknown.ActionText,unknown.ObjectText,unknown.Parent and unknown.Parent.Name)
	end
	return nearest,nearestPos
end
local function securedSnapshot()
	local seen={}
	for _,container in ipairs({player:FindFirstChildOfClass("Backpack") or player,player.Character or player}) do
		for _,tool in ipairs(container:GetChildren()) do
			if tool:IsA("Tool") and tool:GetAttribute("Fruit") and tool:GetAttribute("Secured")==true then seen[tool]=true end
		end
	end
	return seen
end
local function hasNewSecured(before)
	for tool in pairs(securedSnapshot()) do
		if not before[tool] then return true end
	end
	return false
end

local function pressEOnPrompt(prompt)
	if not prompt or not prompt.Enabled then return false end
	local holdTime=math.max(prompt.HoldDuration or 0,0.1)+0.15
	VirtualInputManager:SendKeyEvent(true,Enum.KeyCode.E,false,game)
	task.wait(holdTime)
	VirtualInputManager:SendKeyEvent(false,Enum.KeyCode.E,false,game)
	return true
end

local function chopDurationFor(treePos)
	for _, position in ipairs(ZONES["Зона 29"]) do
		if position == treePos then return ZONE_29_CHOP_DURATION end
	end
	return CHOP_DURATION
end
-- The client exposes these attributes on the tree model (observed in the supplied log).
local function findObservedTree(treePos)
	local zoneNumber,zonePositions
	for key, positions in pairs(ZONES) do
		for _,pos in ipairs(positions) do
			if pos==treePos then zoneNumber=key:match("(%d+)$");zonePositions=positions;break end
		end
		if zoneNumber then break end
	end
	if not zoneNumber then return nil end
	local lobby=workspace:FindFirstChild("Lobby")
	local treeZones=lobby and lobby:FindFirstChild("TreeZones")
	local zone=treeZones and treeZones:FindFirstChild("Zone"..zoneNumber)
	local folder=zone and zone:FindFirstChild("Trees")
	local nearest,best=nil,28
	local function distance(p,q)
		return math.sqrt((p.X-q.X)^2+(p.Z-q.Z)^2)
	end
	local function consider(model)
		if not model:IsA("Model") and not model:IsA("BasePart") then return end
		local treeId=model:GetAttribute("TreeId")
		local health=model:GetAttribute("Health")
		local max=model:GetAttribute("MaxHealth")
		local state=model:GetAttribute("State")
		if not (type(health)=="number" and type(max)=="number") and not (treeId~=nil and state=="Standing") then return end
		if state~=nil and state~="Standing" then return end
		if type(health)=="number" and health<=0 then return end
		local hitbox=model:FindFirstChild("Hitbox",true)
		local p
		if hitbox and hitbox:IsA("BasePart") then p=hitbox.Position
		elseif model:IsA("BasePart") then p=model.Position
		else p=model:GetPivot().Position end
		local d=distance(p,treePos)
		if d>=best then return end
		-- A neighboring tree belongs to its own route point, not this one.
		for _,other in ipairs(zonePositions) do
			if other~=treePos and distance(p,other)+1<d then return end
		end
		nearest,best=model,d
	end
	local container=folder or zone
	if container then
		for _,obj in ipairs(container:GetDescendants()) do consider(obj) end
	end
	if not nearest then
		-- Local spatial query also works when the model path or grouping changes.
		local overlap=OverlapParams.new()
		overlap.FilterType=Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances={character}
		local seen={}
		for _,part in ipairs(workspace:GetPartBoundsInBox(CFrame.new(treePos),Vector3.new(56,60,56),overlap)) do
			local node=part
			while node and node~=workspace and not seen[node] do
				seen[node]=true
				local z=node:GetAttribute("Zone")
				if z==nil or tostring(z)==zoneNumber then consider(node) end
				node=node.Parent
			end
		end
	end
	return nearest,folder
end
local function readTreeProgress(model, initialId)
	if not model or not model.Parent then return "broken" end
	local id=model:GetAttribute("TreeId")
	if initialId~=nil and id~=nil and id~=initialId then return "broken" end
	local state=model:GetAttribute("State")
	local health=model:GetAttribute("Health")
	local max=model:GetAttribute("MaxHealth")
	if state~=nil and state~="Standing" then return "broken" end
	if type(health)=="number" and health==health and health<=0 then return "broken",100 end
	if type(health)=="number" and type(max)=="number" and health==health and max==max and health<math.huge and max>0 and max<math.huge then
		return "standing",math.max(0,math.min(100,(1-health/max)*100)),health
	end
	return "unknown"
end
-- Return a reason and the exact fruit prompt when one appears during chopping.
local function chopTree(treePos, routeGeneration, deadline)
	local model=findObservedTree(treePos)
	if not model then
		local retryUntil=math.min(deadline,tick()+EMPTY_RECHECK_TIME)
		while not model and tick()<retryUntil and farmRunning and not routeStale(routeGeneration) do
			local p,pos=getNearestPrompt(FRUIT_SCAN_RADIUS)
			if p then return "fruit",p,pos end
			task.wait(0.2)
			model=findObservedTree(treePos)
		end
		if not model then
			statusLabel.Text="Статус: Дерево не найдено · пропуск"
			print("[TREE] Tree not detected at",treePos)
			return "empty"
		end
	end
	local initialId=model:GetAttribute("TreeId")
	local tracked,_,lastHealth=readTreeProgress(model,initialId)
	if tracked=="broken" then return "empty" end
	local smart=tracked=="standing"
	local oldAnchored = rootPart.Anchored
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	rootPart.Anchored = true

	local tool = equipAxeSlot1()
	if not tool then
		rootPart.Anchored = oldAnchored
		statusLabel.Text = "Статус: Топор не найден"
		return "skip"
	end

	local lookTarget = Vector3.new(treePos.X, rootPart.Position.Y, treePos.Z)
	if (lookTarget - rootPart.Position).Magnitude > 0.1 then
		rootPart.CFrame = CFrame.lookAt(rootPart.Position, lookTarget)
	end

	local viewportSize = workspace.CurrentCamera.ViewportSize
	local centerX, centerY = viewportSize.X / 2, viewportSize.Y / 2
	local startTime = tick()
	local endTime = smart and deadline or math.min(deadline,startTime + chopDurationFor(treePos))
	local lastDamageAt=startTime
	local reason,foundPrompt,foundPos="timeout",nil,nil
	while tick() < endTime and farmRunning and not routeStale(routeGeneration) do
		foundPrompt,foundPos=getNearestPrompt(FRUIT_SCAN_RADIUS)
		if foundPrompt then
			reason="fruit"
			statusLabel.Text="Статус: Фрукт появился · прекращаю рубку"
			break
		end
		local state,progress,health=readTreeProgress(model,initialId)
		if state=="broken" then
			reason="broken"
			statusLabel.Text="Статус: Дерево срублено"
			break
		end
		if health then
			if not lastHealth or health<lastHealth then lastDamageAt=tick() end
			lastHealth=health
			if tick()-lastDamageAt>=NO_DAMAGE_LIMIT then
				reason="no_damage"
				statusLabel.Text="Статус: Нет урона 4 сек · пропуск"
				break
			end
		elseif lastHealth then
			lastHealth=nil
			lastDamageAt=tick()
		end
		if progress then
			statusLabel.Text=string.format("Статус: Срублено %.0f%%",progress)
		end

		tool:Activate()
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, true, game, 1)
		task.wait(0.05)
		VirtualInputManager:SendMouseButtonEvent(centerX, centerY, 0, false, game, 1)
		task.wait(0.15)
	end

	if rootPart and rootPart.Parent then
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.Anchored = oldAnchored
	end
	return reason,foundPrompt,foundPos
end

-- One pickup attempt per trip. A remote/input success is not a collected fruit.
local function collectFruit(routeGeneration, preferred, preferredPos, deadline)
	deadline=deadline or (tick()+FRUIT_SEARCH_TIME)
	while farmRunning and not routeStale(routeGeneration) and tick() < deadline do
		local prompt,pos
		if preferred then prompt,pos=preferred,preferredPos;preferred=nil
		else prompt,pos=getNearestPrompt(FRUIT_SCAN_RADIUS) end
		if prompt and pos then
			respawn.phase="pickupApproach"
			statusLabel.Text = "Статус: Иду к лежащему фрукту"
			moveTo(pos,TREE_HEIGHT_OFFSET)
			respawn.phase="idle"
			task.wait(0.2)
			if not farmRunning or routeStale(routeGeneration) then return false end
			if prompt.Parent and prompt.Enabled and rootPart and (rootPart.Position-pos).Magnitude<=prompt.MaxActivationDistance+1 then
				statusLabel.Text = "Статус: Забираю один фрукт"
				deliveryCheckActive=true
				local before=securedSnapshot()
				pressEOnPrompt(prompt)
				task.wait(WAIT_AFTER_COLLECT)
				-- Always return after the one attempt, even if acknowledgement is uncertain.
				return true,before
			end
		else
			task.wait(0.25)
		end
	end
	return false
end
local function startFarmLoop()
	if farmLoopActive then return end
	farmLoopActive = true
	respawn.generation=0;respawn.readyAt=0;respawn.last=nil;respawn.phase="idle"
	observeRespawn()
	task.spawn(function()
		while farmLoopActive and farmRunning do
			pcall(observeRespawn)
			task.wait(0.5)
		end
	end)
	task.spawn(function()
		local promptAdded,promptRemoving
		local ok,err=pcall(function()
			trackedPrompts={}
			promptAdded=workspace.DescendantAdded:Connect(function(obj)
				if trackedPrompts and obj:IsA("ProximityPrompt") then trackedPrompts[obj]=true end
			end)
			promptRemoving=workspace.DescendantRemoving:Connect(function(obj)
				if trackedPrompts then trackedPrompts[obj]=nil end
			end)
			for _,obj in ipairs(workspace:GetDescendants()) do
				if obj:IsA("ProximityPrompt") then trackedPrompts[obj]=true end
			end
			statusLabel.Text = "Статус: Сначала в безопасную зону"
			if not goSafe() then return end
			local repeatGeneration
			while farmRunning and waitAfterReset() do
				local retryRoute=false
				local trees=getTargetTrees()
				local routeGeneration=respawn.generation
				for i,treePos in ipairs(trees) do
					if not farmRunning or routeStale(routeGeneration) then break end
					respawn.phase="approach"
					statusLabel.Text="Статус: Иду к дереву "..i.."/"..#trees
					moveTo(treePos,TREE_HEIGHT_OFFSET)
					respawn.phase="idle"
					task.wait(0.3)
					if not farmRunning or routeStale(routeGeneration) then break end
					local deadline=tick()+SMART_CHOP_LIMIT
					local prompt,pos=getNearestPrompt(FRUIT_SCAN_RADIUS)
					local reason="fruit"
					if not prompt then
						statusLabel.Text="Статус: Ломаю дерево "..i.."/"..#trees
						reason,prompt,pos=chopTree(treePos,routeGeneration,deadline)
					end
					if not farmRunning or routeStale(routeGeneration) then break end
					-- A final check catches drops from other players or a last-moment hit.
					if not prompt then prompt,pos=getNearestPrompt(FRUIT_SCAN_RADIUS,true) end
					if not prompt and (reason=="empty" or reason=="no_damage" or reason=="skip") then
						if reason=="empty" then retryRoute=true end
						statusLabel.Text="Статус: Кнопка подбора не найдена · дальше"
						continue
					end
					if not prompt and tick()>=deadline then continue end
					statusLabel.Text="Статус: Ищу выпавший фрукт"
					local fruitDeadline=math.min(deadline,tick()+FRUIT_SEARCH_TIME)
					if prompt then fruitDeadline=math.max(fruitDeadline,tick()+0.3) end
					local attempted,before=collectFruit(routeGeneration,prompt,pos,fruitDeadline)
					if attempted and farmRunning then
						statusLabel.Text="Статус: Несу один фрукт в безопасность"
						if not goSafe() then deliveryCheckActive=false;return end
						local deadline=tick()+DELIVERY_CONFIRM_TIME
						local delivered=hasNewSecured(before)
						while farmRunning and not delivered and tick()<deadline do
							task.wait(0.25)
							delivered=hasNewSecured(before)
						end
						deliveryCheckActive=false
						statusLabel.Text=delivered and "Статус: Фрукт получен" or "Статус: Сбор не подтвержден"
						print("[TREE]",delivered and "Fruit secured" or "Fruit not confirmed")
						retryRoute=true
						task.wait(CYCLE_DELAY)
					end
				end
				if not farmRunning then break end
				if respawn.generation==routeGeneration then
					if retryRoute and repeatGeneration~=routeGeneration and not routeStale(routeGeneration) then
						repeatGeneration=routeGeneration
						statusLabel.Text="Статус: Повторная проверка деревьев и плодов"
						print("[TREE] Rechecking route before waiting")
						continue
					end
					if respawn.last and respawn.last<=7 then statusLabel.Text="Статус: До обновления мало времени — возвращаюсь" end
					if not waitForTreesRespawn(routeGeneration) then return end
				else
					statusLabel.Text="Статус: Деревья обновились — возвращаюсь"
					if not goSafe() then return end
					if not waitAfterReset() then return end
				end
			end
		end)
		if promptAdded then promptAdded:Disconnect() end
		if promptRemoving then promptRemoving:Disconnect() end
		trackedPrompts=nil
		deliveryCheckActive=false
		farmRunning=false
		uiTheme.treeFarmActive=false
		farmLoopActive=false
		respawn.phase="idle"
		if screenGui.Parent then
			toggleBtn.Text="ЗАПУСТИТЬ ФАРМ"
			toggleBtn.BackgroundColor3=Color3.fromRGB(50,160,85)
			statusLabel.Text=ok and "Статус: Остановлен" or "Статус: Ошибка · см. консоль"
		end
		if not ok then warn("[TREE]",err) end
	end)
end

-- ================= СОБЫТИЯ КНОПОК =================
toggleBtn.MouseButton1Click:Connect(function()
	if not farmRunning and farmLoopActive then return end
	if not farmRunning and farmEnabled then
		statusLabel.Text = "Выключи тренировочный автофарм DM"
		return
	end
	farmRunning = not farmRunning
	uiTheme.treeFarmActive = farmRunning

	if farmRunning then
		toggleBtn.Text = "ОСТАНОВИТЬ ФАРМ"
		toggleBtn.BackgroundColor3 = Color3.fromRGB(200, 65, 65)
		startFarmLoop()
	else
		cancelMovement()
		toggleBtn.Text = "ЗАПУСТИТЬ ФАРМ"
		toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 160, 85)
		statusLabel.Text = "Статус: Остановка..."
	end
end)

modeBtn.MouseButton1Click:Connect(function()
	moveMode = (moveMode % 3) + 1
	if moveMode == 1 then
		modeBtn.Text = "Режим: Постепенный ТП"
	elseif moveMode == 2 then
		modeBtn.Text = "Режим: Полет (Tween)"
	else
		modeBtn.Text = "Режим: Мгновенный ТП"
	end
end)

safeBtn.MouseButton1Click:Connect(function()
	statusLabel.Text = "Статус: ТП на базу"
	task.spawn(moveTo, SAFE_ZONE)
end)

z26Btn.MouseButton1Click:Connect(function()
	statusLabel.Text = "Статус: ТП в Зону 26"
	task.spawn(moveTo, ZONES["Зона 26"][1])
end)

z27Btn.MouseButton1Click:Connect(function()
	statusLabel.Text = "Статус: ТП в Зону 27"
	task.spawn(moveTo, ZONES["Зона 27"][1])
end)

z28Btn.MouseButton1Click:Connect(function()
	statusLabel.Text = "Статус: ТП в Зону 28"
	task.spawn(moveTo, ZONES["Зона 28"][1])
end)

z29Btn.MouseButton1Click:Connect(function()
	statusLabel.Text = "Статус: ТП в Зону 29"
	task.spawn(moveTo, ZONES["Зона 29"][1])
end)

local closed = false
local function closeTree()
	if closed then return end
	closed = true
	uiTheme.treeFarmActive = false
	farmRunning = false
	saleEnabled = false
	cancelMovement()
	dragConnection:Disconnect()
	characterConnection:Disconnect()
	if uiTheme.treeFarmClose == closeTree then uiTheme.treeFarmClose = nil end
	if screenGui.Parent then screenGui:Destroy() end
end
uiTheme.treeFarmClose = closeTree
screenGui.Destroying:Connect(closeTree)
closeBtn.Activated:Connect(closeTree)

-- Single sales worker; only secured, selected fruits from the backpack.
local tracked = {}
local pendingSale
local recent = setmetatable({}, {__mode = "k"})
local nextCancel = 0
local saleNextAt = 0
local function saleRequest(...)
	if closed or not alive or not saleEnabled or deliveryCheckActive or running or busy or activeSaleWorkers>0 or uiTheme.findBusy or env.DanzlerMarketPending or player:GetAttribute("MarketPending") then
		return nil, "LocalBusy"
	end
	local token = {}
	env.DanzlerMarketPending = token
	local ok, reply = pcall(function(...) return market:InvokeServer(...) end,...)
	if env.DanzlerMarketPending == token then env.DanzlerMarketPending = nil end
	if ok and type(reply) == "table" then
		if reply.code=="Later" or reply.code=="Busy" then
			local delay=tonumber(reply.retryAfter or reply.wait) or 5
			if delay~=delay or delay==math.huge then delay=5 end
			saleNextAt = os.clock()+math.max(5,delay)
		end
		return reply, reply.code
	end
	return nil, "Unconfirmed"
end
local function eligibleFruit(tool, bag)
	return tool.Parent == bag and tool:IsA("Tool") and saleChosen[tool:GetAttribute("Fruit")] == true
		and tool:GetAttribute("Secured") == true and tool:GetAttribute("Locked") ~= true
		and tool:GetAttribute("GiantEggId") == nil and tool:GetAttribute("Mutation") ~= "Gingerbread"
end
local function matches(l, item)
	return l.Item and l.Item.Kind == "Fruit" and l.Currency == "Points" and l.Price == 10
		and l.Item.Name == item.name and (l.Item.Mutation or "Normal") == item.mutation
		and (tonumber(l.Item.Giant) or 0) == item.giant
end
local function stopSale(reason)
	saleEnabled = false
	saleButton.Text = "Продажа 10 P: ВЫКЛ"
	saleButton.BackgroundColor3 = Color3.fromRGB(55,52,71)
	saleStatus.Text = reason
end
local function saleTick()
	if deliveryCheckActive then saleStatus.Text="Жду сдачу фрукта";return end
	if os.clock()<saleNextAt then saleStatus.Text="Продажа: пауза сервера";return end
	if running or busy or activeSaleWorkers>0 or uiTheme.findBusy or env.DanzlerMarketPending or player:GetAttribute("MarketPending") then
		saleStatus.Text = "Продажа: жду освобождения рынка"
		return
	end
	local bag = player:FindFirstChildOfClass("Backpack")
	if not bag then return end
	local mine, code = saleRequest("mine",true)
	if not mine or not mine.ok or type(mine.listings)~="table" then
		saleStatus.Text = "Рынок: " .. tostring(code)
		return
	end
	if mine.pending==true then saleStatus.Text="Рынок завершает операцию";return end
	local now = os.clock()
	local byId = {}
	for _, l in ipairs(mine.listings) do
		if type(l.Id)=="string" then byId[l.Id] = l end
	end
	if pendingSale then
		local id, count = nil, 0
		for k,l in pairs(byId) do
			if not pendingSale.previous[k] and matches(l,pendingSale) then id=k;count=count+1 end
		end
		if count == 1 then
			tracked[id] = {item=pendingSale,waitingSince=nil}
			pendingSale = nil
		elseif count>1 or now-pendingSale.at>25 then
			pendingSale = nil
			stopSale("Лот не удалось однозначно подтвердить")
			return
		else
			saleStatus.Text = "Жду подтверждение объявления"
			return
		end
	end
	for id,r in pairs(tracked) do
		local l = byId[id]
		if not l or not matches(l,r.item) then tracked[id]=nil
		elseif l.Step=="Open" and l.Shown==false and (tonumber(l.Ahead) or 0)==0 then
			r.waitingSince = r.waitingSince or now
		else r.waitingSince=nil end
	end
	local balance = player:GetAttribute("TimePoints")
	if type(balance)~="number" or balance<1 then saleStatus.Text="Недостаточно P на комиссию";return end
	if now>=nextCancel then
		for id,r in pairs(tracked) do
			if r.waitingSince and now-r.waitingSince>=60 and saleChosen[r.item.name] then
				local reply, why = saleRequest("cancel",id)
				nextCancel = now+60
				if why=="Returned" or why=="Sold" then tracked[id]=nil
				elseif why=="Unconfirmed" then stopSale("Снятие не подтверждено; проверь рынок") end
				saleStatus.Text = "Waiting: " .. tostring(why)
				return
			end
		end
	end
	if #mine.listings>=10 then saleStatus.Text="Слоты 10/10 · жду освобождения";return end
	local candidate
	for _,tool in ipairs(bag:GetChildren()) do
		if eligibleFruit(tool,bag) and (not recent[tool] or now-recent[tool]>=20) then
			candidate=tool;break
		end
	end
	if not candidate then saleStatus.Text="Жду выбранные фрукты";return end
	local item = {name=candidate:GetAttribute("Fruit"),mutation=candidate:GetAttribute("Mutation") or "Normal",giant=tonumber(candidate:GetAttribute("Giant")) or 0,at=now,previous={}}
	for id in pairs(byId) do item.previous[id]=true end
	if not eligibleFruit(candidate,bag) then return end
	recent[candidate]=now
	local reply,why=saleRequest("sell",candidate,"Fruit","Points",10)
	if why=="Listed" then
		pendingSale=item
		saleStatus.Text="Выставлено: " .. item.name .. " · 10 P"
	elseif why=="Unconfirmed" then
		stopSale("Ответ не подтвержден; проверь инвентарь")
	else
		saleStatus.Text="Продажа: " .. tostring(why)
	end
end
task.spawn(function()
	while not closed and alive do
		if saleEnabled then
			local ok,err=pcall(saleTick)
			if not ok then stopSale("Ошибка продажи: " .. tostring(err)) end
		end
		task.wait(saleEnabled and 4 or 0.5)
	end
end)

end

function uiTheme.setupTreeTab()
uiTheme.treeTab = incomeButton(panel,"Рубка",420,76,66,31)
for i,b in ipairs({petTab,extraButtons.Egg,extraButtons.Fruit,resaleTab,settingsTab,uiTheme.findTab,uiTheme.treeTab}) do
    b.Position=UDim2.fromOffset(10+(i-1)*69,76)
    b.Size=UDim2.fromOffset(66,31)
    b.TextSize=11
end
on(uiTheme.treeTab.Activated,uiTheme.openTreeFarm)
end
uiTheme.setupTreeTab()
