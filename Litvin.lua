repeat task.wait() until game:IsLoaded()

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Lighting=game:GetService("Lighting")
local MarketplaceService=game:GetService("MarketplaceService")
local HttpService=game:GetService("HttpService")
local UserInputService=game:GetService("UserInputService")
local TweenService=game:GetService("TweenService")
local TeleportService=game:GetService("TeleportService")
local Stats=game:GetService("Stats")
local CoreGui=game:GetService("CoreGui")

repeat task.wait() until Players.LocalPlayer
local LocalPlayer=Players.LocalPlayer

pcall(function() RunService:UnbindFromRenderStep("Litvin_AspectRatio") end)

local function getUiRoot()
	if type(gethui)=="function" then
		local ok,res=pcall(gethui)
		if ok and typeof(res)=="Instance" then return res end
	end
	local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local okCore=pcall(function() local _=CoreGui.Name end)
	if okCore then return CoreGui end
	return pg or CoreGui
end

local guiParent=getUiRoot()

local function randGuid()
	local ok,id=pcall(function() return HttpService:GenerateGUID(false) end)
	return ok and id or tostring(math.random(100000,999999))
end

local function unwrapOption(v)
	if type(v)=="table" then
		return v[1]
	end
	return v
end

local Fn={}
local Gui={}
local Cache={
	Connections={},
	Threads={},
	XrayBaseParts={},
	HiddenBuffEffects={},
	MutedBuffSounds={},
	SoundVolConns={},
	OrigSelfPartProps=setmetatable({},{__mode="k"}),
	OrigSpecialMeshProps=setmetatable({},{__mode="k"}),
	OrigDecalTrans=setmetatable({},{__mode="k"}),
	OrigClothingTemplates=setmetatable({},{__mode="k"}),
	EspBoxPool={},
	HiddenRivalsCrosshairs=setmetatable({},{__mode="k"}),
	PlayerLines={},
	LocalToolConns={},
	ViewmodelConns={},
	DisabledPostEffects={},
	MemoryConfigs={}
}

function Fn.safeHttpGet(url,timeoutSec)
	local limit=timeoutSec or 3.5
	local done,result=false,nil

	task.spawn(function()
		local ok,res=pcall(function() return game:HttpGet(url) end)
		if ok and type(res)=="string" and #res>50 then
			result=res
			done=true
			return
		end
		local req=(type(request)=="function" and request) or (type(http_request)=="function" and http_request) or (syn and syn.request)
		if req then
			local ok2,r=pcall(req,{Url=url,Method="GET"})
			if ok2 and type(r)=="table" and type(r.Body)=="string" and #r.Body>50 then
				result=r.Body
			end
		end
		done=true
	end)

	local startT=os.clock()
	while not done and (os.clock()-startT)<limit do
		task.wait(0.05)
	end
	return result
end

for _,old in ipairs(guiParent:GetChildren()) do
	if old:IsA("ScreenGui") and (old:GetAttribute("LitvinStudioUI")==true or old.Name:lower():find("windui")) then
		pcall(function() old:Destroy() end)
	end
end

local WindUI=nil
for _,u in ipairs({
	"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
	"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
	"https://cdn.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua"
}) do
	local body=Fn.safeHttpGet(u,3.5)
	if body and #body>5000 and not body:find("404: Not Found") then
		local fn=loadstring(body)
		if fn then
			local okRun,lib=pcall(fn)
			if okRun and type(lib)=="table" then
				WindUI=lib
				break
			end
		end
	end
end
if not WindUI then return end

local DEFAULT_WHITE=Color3.fromRGB(255,255,255)
local InitialClockTime=Lighting.ClockTime
local DEFAULT_BTN_COORDS={0.5,95,0.5,-115}

local State={
	SilentAim=false,ShowCircle=false,CircleRadius=100,CircleColor=DEFAULT_WHITE,
	EspBox=false,EspBoxColor=DEFAULT_WHITE,ShowNicknameEsp=true,ShowHpEsp=true,ShowDistanceEsp=true,TextEspColor=DEFAULT_WHITE,
	SelfChams=false,SelfChamsStyle="Neon",SelfChamsColor=DEFAULT_WHITE,
	XrayBases=false,NoBuffEffects=false,NoBuffSounds=false,
	LandingCircle=false,LandingCircleColor=DEFAULT_WHITE,
	Lines=false,LinesColor=DEFAULT_WHITE,LinesDistance=100,
	TimeOfDay=math.clamp(math.floor(InitialClockTime+0.5),0,24),
	FpsBoost=false,PingOpt=false,UnlockFps=false,NoFreeze=false,
	AspectRatio=false,AspectRatioValue=0.75,
	CustomCrosshair=false,SpinCustomCrosshair=false,CustomChColor=DEFAULT_WHITE,CustomChSize=13,CustomChSpeed=8,CustomChThick=3,
	PinOpenBtn=false,
	OpenBtnPos={DEFAULT_BTN_COORDS[1],DEFAULT_BTN_COORDS[2],DEFAULT_BTN_COORDS[3],DEFAULT_BTN_COORDS[4]},
	ThemeColor=DEFAULT_WHITE,Language="English"
}

local UI={}
local Runtime={
	Unloaded=false,isLoadingConfig=false,timeChangedByUser=false,
	ScriptStartTick=tick(),isApplyingTheme=false,
	PlaceNameText=game.Name,PlaceOnlineText="...",
	currentFps=60,frameCounter=0,lastFpsClock=tick(),
	SelfChamsHighlight=nil,
	XrayHookInstalled=false,XrayScanToken=0,
	aimbotThread=nil,
	FpsDescConn=nil,PingLoopThread=nil,
	ConfigFolder="Litvin_Configs",SelectedConfigName="default",InputConfigName="default"
}

local function trackConn(c) if c then table.insert(Cache.Connections,c) end return c end
local function trackThread(fn) local t=task.spawn(fn) table.insert(Cache.Threads,t) return t end

local Languages={
	["English"]={
		Main="Main",Combat="Combat",Visuals="Visuals",Misc="Misc",Settings="Settings",
		PlayerInfo="Player Info",PlaceInfo="Place Info",FpsPingInfo="Fps & Ping Info",ScriptInfo="Script Info",
		Nick="Nickname",Age="Account Age",Days="days",Injector="Executor",
		PlaceName="Place",PlaceOnline="Place Online",ServerOnline="Server Online",
		FpsLabel="FPS",PingLabel="Ping",Ms="ms",
		Release="Release: December 1",Stealer="No Stealer",Status="Status: SAB Safe",
		SilentAim="Aimbot",ShowCircle="Aimbot Circle",CircleRadius="Aimbot Circle Radius",CircleColor="Aimbot Circle Color",
		EspBox="Esp",EspBoxColor="Esp Color",ShowNicknameEsp="Show Nickname Esp",ShowHpEsp="Show Hp Esp",ShowDistanceEsp="Show Distance Esp",TextEspColor="Text Esp Color",
		SelfChams="Self Chams",SelfChamsStyle="Self Chams Style",SelfChColor="Self Chams Color",
		XrayBases="X-ray Bases",NoBuffEffects="No Buff Effects",NoBuffSounds="No Buff Sounds",
		LandingCircle="Landing Circle",LandingCircleColor="Landing Circle Color",
		Lines="Lines",LinesColor="Lines Color",LinesDistance="Lines Distance",
		TimeOfDay="Time of Day",FpsBoost="Fps Boost",PingOpt="Ping Optimization",
		UnlockFps="Unlock Fps",NoFreeze="No Freeze",
		AspectRatio="Aspect Ratio",AspectRatioValue="Aspect Ratio Value",
		CustomCrosshair="Custom Crosshair",SpinCustomCrosshair="Spin Custom Crosshair",CustomChColor="Custom Crosshair Color",CustomChSize="Custom Crosshair Size",CustomChSpeed="Custom Crosshair Speed",CustomChThick="Custom Crosshair Thickness",
		PinOpenBtn="Pin Open Menu Button",Leave="Leave",Rejoin="Rejoin",Respawn="Respawn",
		LangTitle="Language",ConfigName="Config Name",
		SelectConfig="Select Config",SaveCfg="Save Config",LoadCfg="Load Config",
		DeleteCfg="Delete Config",ThemeColor="Theme Color",Unload="Unload Script"
	},
	["Русский"]={
		Main="Main",Combat="Combat",Visuals="Visuals",Misc="Misc",Settings="Settings",
		PlayerInfo="Player Info",PlaceInfo="Place Info",FpsPingInfo="Fps & Ping Info",ScriptInfo="Script Info",
		Nick="Ник",Age="Возраст аккаунта",Days="дн.",Injector="Инжектор",
		PlaceName="Плейс",PlaceOnline="Онлайн плейса",ServerOnline="Онлайн сервера",
		FpsLabel="FPS",PingLabel="Пинг",Ms="мс",
		Release="Релиз: 1 декабря",Stealer="Нет стиллера",Status="Статус: SAB Safe",
		SilentAim="Aimbot",ShowCircle="Aimbot Circle",CircleRadius="Aimbot Circle Radius",CircleColor="Aimbot Circle Color",
		EspBox="Esp",EspBoxColor="Esp Color",ShowNicknameEsp="Show Nickname Esp",ShowHpEsp="Show Hp Esp",ShowDistanceEsp="Show Distance Esp",TextEspColor="Text Esp Color",
		SelfChams="Self Chams",SelfChamsStyle="Self Chams Style",SelfChColor="Self Chams Color",
		XrayBases="X-ray Bases",NoBuffEffects="No Buff Effects",NoBuffSounds="No Buff Sounds",
		LandingCircle="Landing Circle",LandingCircleColor="Landing Circle Color",
		Lines="Lines",LinesColor="Lines Color",LinesDistance="Дистанция линий",
		TimeOfDay="Время суток",FpsBoost="Fps Boost",PingOpt="Ping Optimization",
		UnlockFps="Unlock Fps",NoFreeze="No Freeze",
		AspectRatio="Aspect Ratio",AspectRatioValue="Значение Aspect Ratio",
		CustomCrosshair="Custom Crosshair",SpinCustomCrosshair="Spin Custom Crosshair",CustomChColor="Цвет кастомного прицела",CustomChSize="Размер кастомного прицела",CustomChSpeed="Скорость вращения прицела",CustomChThick="Жирность кастомного прицела",
		PinOpenBtn="Pin Open Menu Button",Leave="Leave",Rejoin="Rejoin",Respawn="Respawn",
		LangTitle="Язык / Language",ConfigName="Название конфига",
		SelectConfig="Выбор конфига",SaveCfg="Сохранить конфиг",LoadCfg="Загрузить конфиг",
		DeleteCfg="Удалить конфиг",ThemeColor="Theme Color",Unload="Unload Script"
	},
	["العربية"]={
		Main="Main",Combat="Combat",Visuals="Visuals",Misc="Misc",Settings="Settings",
		PlayerInfo="Player Info",PlaceInfo="Place Info",FpsPingInfo="Fps & Ping Info",ScriptInfo="Script Info",
		Nick="الاسم",Age="عمر الحساب",Days="يوم",Injector="الحاقن",
		PlaceName="الماب",PlaceOnline="المتصلون بالماب",ServerOnline="متصلو السيرفر",
		FpsLabel="FPS",PingLabel="البنق",Ms="ms",
		Release="الإصدار: 1 ديسمبر",Stealer="بدون ستيلر",Status="الحالة: SAB Safe",
		SilentAim="Aimbot",ShowCircle="Aimbot Circle",CircleRadius="Aimbot Circle Radius",CircleColor="Aimbot Circle Color",
		EspBox="Esp",EspBoxColor="Esp Color",ShowNicknameEsp="Show Nickname Esp",ShowHpEsp="Show Hp Esp",ShowDistanceEsp="Show Distance Esp",TextEspColor="Text Esp Color",
		SelfChams="Self Chams",SelfChamsStyle="Self Chams Style",SelfChColor="Self Chams Color",
		XrayBases="X-ray Bases",NoBuffEffects="No Buff Effects",NoBuffSounds="No Buff Sounds",
		LandingCircle="Landing Circle",LandingCircleColor="Landing Circle Color",
		Lines="Lines",LinesColor="Lines Color",LinesDistance="مسافة الخطوط",
		TimeOfDay="وقت اليوم",FpsBoost="Fps Boost",PingOpt="Ping Optimization",
		UnlockFps="Unlock Fps",NoFreeze="No Freeze",
		AspectRatio="Aspect Ratio",AspectRatioValue="Aspect Ratio Value",
		CustomCrosshair="Custom Crosshair",SpinCustomCrosshair="Spin Custom Crosshair",CustomChColor="لون المؤشر المخصص",CustomChSize="حجم المؤشر المخصص",CustomChSpeed="سرعة دوران المؤشر",CustomChThick="سمك المؤشر المخصص",
		PinOpenBtn="Pin Open Menu Button",Leave="Leave",Rejoin="Rejoin",Respawn="Respawn",
		LangTitle="اللغة / Language",ConfigName="اسم الكونفق",
		SelectConfig="اختر الكونفق",SaveCfg="حفظ الكونفق",LoadCfg="تحميل الكونفق",
		DeleteCfg="حذف الكونفق",ThemeColor="Theme Color",Unload="Unload Script"
	},
	["中文"]={
		Main="Main",Combat="Combat",Visuals="Visuals",Misc="Misc",Settings="Settings",
		PlayerInfo="Player Info",PlaceInfo="Place Info",FpsPingInfo="Fps & Ping Info",ScriptInfo="Script Info",
		Nick="昵称",Age="账号天数",Days="天",Injector="注入器",
		PlaceName="游戏名称",PlaceOnline="游戏在线",ServerOnline="服务器在线",
		FpsLabel="FPS",PingLabel="延迟",Ms="ms",
		Release="发布日期: 12月1日",Stealer="无盗号木马",Status="状态: SAB Safe",
		SilentAim="Aimbot",ShowCircle="Aimbot Circle",CircleRadius="Aimbot Circle Radius",CircleColor="Aimbot Circle Color",
		EspBox="Esp",EspBoxColor="Esp Color",ShowNicknameEsp="Show Nickname Esp",ShowHpEsp="Show Hp Esp",ShowDistanceEsp="Show Distance Esp",TextEspColor="Text Esp Color",
		SelfChams="Self Chams",SelfChamsStyle="Self Chams Style",SelfChColor="Self Chams Color",
		XrayBases="X-ray Bases",NoBuffEffects="No Buff Effects",NoBuffSounds="No Buff Sounds",
		LandingCircle="Landing Circle",LandingCircleColor="Landing Circle Color",
		Lines="Lines",LinesColor="Lines Color",LinesDistance="射线显示距离",
		TimeOfDay="时间调节",FpsBoost="Fps Boost",PingOpt="Ping Optimization",
		UnlockFps="Unlock Fps",NoFreeze="No Freeze",
		AspectRatio="Aspect Ratio",AspectRatioValue="Aspect Ratio Value",
		CustomCrosshair="Custom Crosshair",SpinCustomCrosshair="Spin Custom Crosshair",CustomChColor="自定义准星颜色",CustomChSize="自定义准星大小",CustomChSpeed="自定义准星转速",CustomChThick="自定义准星粗细",
		PinOpenBtn="Pin Open Menu Button",Leave="Leave",Rejoin="Rejoin",Respawn="Respawn",
		LangTitle="语言 / Language",ConfigName="配置名称",
		SelectConfig="选择配置",SaveCfg="保存配置",LoadCfg="加载配置",
		DeleteCfg="删除配置",ThemeColor="Theme Color",Unload="Unload Script"
	},
	["한국어"]={
		Main="Main",Combat="Combat",Visuals="Visuals",Misc="Misc",Settings="Settings",
		PlayerInfo="Player Info",PlaceInfo="Place Info",FpsPingInfo="Fps & Ping Info",ScriptInfo="Script Info",
		Nick="닉네임",Age="계정 일수",Days="일",Injector="인젝터",
		PlaceName="플레이스",PlaceOnline="전체 동접",ServerOnline="서버 인원",
		FpsLabel="FPS",PingLabel="핑",Ms="ms",
		Release="출시: 12월 1일",Stealer="스틸러 없음",Status="상태: SAB Safe",
		SilentAim="Aimbot",ShowCircle="Aimbot Circle",CircleRadius="Aimbot Circle Radius",CircleColor="Aimbot Circle Color",
		EspBox="Esp",EspBoxColor="Esp Color",ShowNicknameEsp="Show Nickname Esp",ShowHpEsp="Show Hp Esp",ShowDistanceEsp="Show Distance Esp",TextEspColor="Text Esp Color",
		SelfChams="Self Chams",SelfChamsStyle="Self Chams Style",SelfChColor="Self Chams Color",
		XrayBases="X-ray Bases",NoBuffEffects="No Buff Effects",NoBuffSounds="No Buff Sounds",
		LandingCircle="Landing Circle",LandingCircleColor="Landing Circle Color",
		Lines="Lines",LinesColor="Lines Color",LinesDistance="라인 표시 거리",
		TimeOfDay="시간 조절",FpsBoost="Fps Boost",PingOpt="Ping Optimization",
		UnlockFps="Unlock Fps",NoFreeze="No Freeze",
		AspectRatio="Aspect Ratio",AspectRatioValue="Aspect Ratio Value",
		CustomCrosshair="Custom Crosshair",SpinCustomCrosshair="Spin Custom Crosshair",CustomChColor="커스텀 조준선 색상",CustomChSize="커스텀 조준선 크기",CustomChSpeed="커스텀 조준선 회전 속도",CustomChThick="커스텀 조준선 굵기",
		PinOpenBtn="Pin Open Menu Button",Leave="Leave",Rejoin="Rejoin",Respawn="Respawn",
		LangTitle="언어 / Language",ConfigName="컨피그 이름",
		SelectConfig="컨피그 선택",SaveCfg="컨피그 저장",LoadCfg="컨피그 불러오기",
		DeleteCfg="컨피그 삭제",ThemeColor="Theme Color",Unload="Unload Script"
	}
}

local function L(key)
	local pack=Languages[State.Language] or Languages["English"]
	return pack[key] or Languages["English"][key] or key
end

function Fn.isDefaultWhite(col) return col.R>0.94 and col.G>0.94 and col.B>0.94 end
function Fn.colorsEqual(a,b) return a and b and math.abs(a.R-b.R)<0.01 and math.abs(a.G-b.G)<0.01 and math.abs(a.B-b.B)<0.01 end

local function hideFloatingPillAndDarken()
	pcall(function()
		for _,gui in ipairs(guiParent:GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Name:lower():find("windui") then
				for _,obj in ipairs(gui:GetDescendants()) do
					if (obj:IsA("Frame") or obj:IsA("CanvasGroup")) and obj.BackgroundTransparency<0.95 then
						if obj.AbsoluteSize.X>=300 and obj.AbsoluteSize.Y>=240 then
							obj.BackgroundColor3=Color3.fromRGB(8,9,12)
							obj.BackgroundTransparency=0.22
						end
					elseif obj:IsA("TextButton") or obj:IsA("ImageButton") then
						if obj.Parent==gui and obj.AbsoluteSize.Y<=56 then
							obj.Visible=false
						end
					end
				end
			end
		end
	end)
end

function Fn.applyWindTheme(accentCol)
	if Runtime.isApplyingTheme or typeof(accentCol)~="Color3" then return end
	Runtime.isApplyingTheme=true
	State.ThemeColor=accentCol
	local outlineCol=Fn.isDefaultWhite(accentCol) and Color3.fromRGB(42,44,52) or accentCol
	pcall(function()
		WindUI:AddTheme({
			Name="BlackGlass",
			Accent=accentCol,
			Dialog=Color3.fromRGB(10,11,14),
			Outline=outlineCol,
			Text=Color3.fromRGB(245,245,248),
			Placeholder=Color3.fromRGB(140,142,152),
			Background=Color3.fromRGB(8,9,12),
			Button=Color3.fromRGB(22,24,30),
			Icon=accentCol
		})
		WindUI:SetTheme("BlackGlass")
	end)
	hideFloatingPillAndDarken()
	Runtime.isApplyingTheme=false
end

Fn.applyWindTheme(State.ThemeColor)

local Window=WindUI:CreateWindow({
	Title="Litvin",
	SubTitle="Steal A Brainrot",
	Author="Steal A Brainrot",
	Icon="zap",
	Folder="Litvin",
	Size=UDim2.fromOffset(600,420),
	Transparent=true,
	Theme="BlackGlass",
	SideBarWidth=165,
	HideSearchBar=true,
	ScrollBarEnabled=true
})

pcall(function()
	Window:EditOpenButton({
		Title="",
		Enabled=false,
		OnlyMobile=false
	})
end)

trackThread(function()
	for _=1,12 do
		hideFloatingPillAndDarken()
		task.wait(0.15)
	end
end)

-- Стеклянная кнопка с молнией
local LucideAssets={
	zap="rbxassetid://10723407389"
}

local ToggleScreenGui=Instance.new("ScreenGui")
ToggleScreenGui.Name=randGuid()
ToggleScreenGui.IgnoreGuiInset=true
ToggleScreenGui.ResetOnSpawn=false
ToggleScreenGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
ToggleScreenGui.DisplayOrder=2147483647
ToggleScreenGui:SetAttribute("LitvinStudioUI",true)
ToggleScreenGui.Parent=guiParent

local function tween(obj,t,props,style,dir)
	local tw=TweenService:Create(obj,TweenInfo.new(t,style or Enum.EasingStyle.Quart,dir or Enum.EasingDirection.Out),props)
	tw:Play()
	return tw
end

local function buildZapBolt(parent,sizePx,col)
	local wrap=Instance.new("Frame")
	wrap.BackgroundTransparency=1
	wrap.AnchorPoint=Vector2.new(0.5,0.5)
	wrap.Position=UDim2.fromScale(0.5,0.5)
	wrap.Size=UDim2.fromOffset(sizePx,sizePx)
	wrap.ZIndex=parent.ZIndex+2
	wrap.Parent=parent

	local img=Instance.new("ImageLabel")
	img.BackgroundTransparency=1
	img.Size=UDim2.fromScale(1,1)
	img.Image=LucideAssets.zap
	img.ImageColor3=col or Color3.new(1,1,1)
	img.ScaleType=Enum.ScaleType.Fit
	img.ZIndex=wrap.ZIndex+1
	img.Parent=wrap

	local fallback=Instance.new("Frame")
	fallback.BackgroundTransparency=1
	fallback.Size=UDim2.fromScale(1,1)
	fallback.Visible=false
	fallback.ZIndex=wrap.ZIndex
	fallback.Parent=wrap

	local s=sizePx/24
	local b1=Instance.new("Frame",fallback)
	b1.BackgroundColor3=col or Color3.new(1,1,1)
	b1.BorderSizePixel=0
	b1.AnchorPoint=Vector2.new(0.5,0.5)
	b1.Position=UDim2.fromOffset(10.5*s,8*s)
	b1.Size=UDim2.fromOffset(3.1*s,11*s)
	b1.Rotation=28
	Instance.new("UICorner",b1).CornerRadius=UDim.new(0,1)

	local b2=Instance.new("Frame",fallback)
	b2.BackgroundColor3=col or Color3.new(1,1,1)
	b2.BorderSizePixel=0
	b2.AnchorPoint=Vector2.new(0.5,0.5)
	b2.Position=UDim2.fromOffset(12*s,12*s)
	b2.Size=UDim2.fromOffset(11*s,2.7*s)
	b2.Rotation=-8
	Instance.new("UICorner",b2).CornerRadius=UDim.new(0,1)

	local b3=Instance.new("Frame",fallback)
	b3.BackgroundColor3=col or Color3.new(1,1,1)
	b3.BorderSizePixel=0
	b3.AnchorPoint=Vector2.new(0.5,0.5)
	b3.Position=UDim2.fromOffset(13.5*s,16*s)
	b3.Size=UDim2.fromOffset(3.1*s,11*s)
	b3.Rotation=28
	Instance.new("UICorner",b3).CornerRadius=UDim.new(0,1)

	task.delay(1.2,function()
		if img and img.Parent and not img.IsLoaded then
			img.Visible=false
			fallback.Visible=true
		end
	end)

	return wrap
end

local ToggleBtn=Instance.new("TextButton")
ToggleBtn.Name="LitvinOpenCircle"
ToggleBtn.AnchorPoint=Vector2.new(0.5,0.5)
ToggleBtn.Position=UDim2.new(State.OpenBtnPos[1],State.OpenBtnPos[2],State.OpenBtnPos[3],State.OpenBtnPos[4])
ToggleBtn.Size=UDim2.fromOffset(46,46)
ToggleBtn.BackgroundColor3=Color3.fromRGB(8,9,12)
ToggleBtn.BackgroundTransparency=0.22
ToggleBtn.BorderSizePixel=0
ToggleBtn.Text=""
ToggleBtn.AutoButtonColor=false
ToggleBtn.ZIndex=100
ToggleBtn.Parent=ToggleScreenGui

local ToggleCorner=Instance.new("UICorner",ToggleBtn)
ToggleCorner.CornerRadius=UDim.new(1,0)

local ToggleScale=Instance.new("UIScale",ToggleBtn)
ToggleScale.Scale=1

local ToggleOuterStroke=Instance.new("UIStroke",ToggleBtn)
ToggleOuterStroke.Color=Color3.fromRGB(255,255,255)
ToggleOuterStroke.Transparency=0.78
ToggleOuterStroke.Thickness=1.2

local GlassOverlay=Instance.new("Frame")
GlassOverlay.Size=UDim2.fromScale(1,1)
GlassOverlay.BackgroundColor3=Color3.fromRGB(255,255,255)
GlassOverlay.BackgroundTransparency=0.92
GlassOverlay.BorderSizePixel=0
GlassOverlay.ZIndex=101
GlassOverlay.Parent=ToggleBtn
Instance.new("UICorner",GlassOverlay).CornerRadius=UDim.new(1,0)

local GlassGrad=Instance.new("UIGradient",GlassOverlay)
GlassGrad.Rotation=90
GlassGrad.Transparency=NumberSequence.new({
	NumberSequenceKeypoint.new(0,0.45),
	NumberSequenceKeypoint.new(0.5,0.92),
	NumberSequenceKeypoint.new(1,0.75)
})

local InnerRing=Instance.new("Frame")
InnerRing.AnchorPoint=Vector2.new(0.5,0.5)
InnerRing.Position=UDim2.fromScale(0.5,0.5)
InnerRing.Size=UDim2.new(1,-4,1,-4)
InnerRing.BackgroundTransparency=1
InnerRing.ZIndex=102
InnerRing.Parent=ToggleBtn
Instance.new("UICorner",InnerRing).CornerRadius=UDim.new(1,0)
local InnerStroke=Instance.new("UIStroke",InnerRing)
InnerStroke.Color=Color3.fromRGB(255,255,255)
InnerStroke.Transparency=0.9
InnerStroke.Thickness=1

buildZapBolt(ToggleBtn,21,Color3.fromRGB(255,255,255))

function Fn.syncOpenBtnPosToState()
	if ToggleBtn and ToggleBtn.Parent then
		local p=ToggleBtn.Position
		State.OpenBtnPos={p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset}
	end
end

function Fn.applyOpenBtnPosFromState()
	if ToggleBtn and ToggleBtn.Parent and type(State.OpenBtnPos)=="table" and #State.OpenBtnPos>=4 then
		local xs=tonumber(State.OpenBtnPos[1]) or DEFAULT_BTN_COORDS[1]
		local xo=tonumber(State.OpenBtnPos[2]) or DEFAULT_BTN_COORDS[2]
		local ys=tonumber(State.OpenBtnPos[3]) or DEFAULT_BTN_COORDS[3]
		local yo=tonumber(State.OpenBtnPos[4]) or DEFAULT_BTN_COORDS[4]
		ToggleBtn.Position=UDim2.new(xs,xo,ys,yo)
	end
end

ToggleBtn.MouseEnter:Connect(function()
	tween(ToggleScale,0.18,{Scale=1.07})
	tween(ToggleBtn,0.18,{BackgroundTransparency=0.12})
	tween(ToggleOuterStroke,0.18,{Transparency=0.52})
end)

ToggleBtn.MouseLeave:Connect(function()
	tween(ToggleScale,0.18,{Scale=1})
	tween(ToggleBtn,0.18,{BackgroundTransparency=0.22})
	tween(ToggleOuterStroke,0.18,{Transparency=0.78})
end)

local menuOpen=true
local function toggleWindMenu()
	if Runtime.Unloaded then return end
	menuOpen=not menuOpen
	if type(Window.Toggle)=="function" then
		pcall(function() Window:Toggle() end)
	elseif menuOpen and type(Window.Open)=="function" then
		pcall(function() Window:Open() end)
	elseif not menuOpen and type(Window.Close)=="function" then
		pcall(function() Window:Close() end)
	end
	if menuOpen then
		task.defer(hideFloatingPillAndDarken)
	end
end

local dragging=false
local moved=false
local dragStart,startPos

ToggleBtn.InputBegan:Connect(function(inp)
	if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then
		dragging=true
		moved=false
		dragStart=inp.Position
		startPos=ToggleBtn.Position
		tween(ToggleScale,0.12,{Scale=0.92})
	end
end)

UserInputService.InputChanged:Connect(function(inp)
	if dragging and not State.PinOpenBtn and (inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch) then
		local delta=inp.Position-dragStart
		if delta.Magnitude>5 then
			moved=true
		end
		ToggleBtn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
		Fn.syncOpenBtnPosToState()
	end
end)

UserInputService.InputEnded:Connect(function(inp)
	if dragging and (inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch) then
		dragging=false
		tween(ToggleScale,0.12,{Scale=1})
		Fn.syncOpenBtnPosToState()
		if not moved or State.PinOpenBtn then
			toggleWindMenu()
		end
	end
end)

local ExecutorName="Unknown"
pcall(function()
	if type(identifyexecutor)=="function" then ExecutorName=tostring(identifyexecutor())
	elseif type(getexecutorname)=="function" then ExecutorName=tostring(getexecutorname()) end
end)

trackThread(function()
	task.wait(0.3)
	pcall(function()
		local info=MarketplaceService:GetProductInfo(game.PlaceId)
		if type(info)=="table" and info.Name then Runtime.PlaceNameText=tostring(info.Name) end
	end)
	local body=Fn.safeHttpGet("https://games.roblox.com/v1/games?universeIds="..tostring(game.GameId),2.5)
	if body then
		local okJ,dec=pcall(function() return HttpService:JSONDecode(body) end)
		if okJ and type(dec)=="table" and type(dec.data)=="table" and dec.data[1] and dec.data[1].playing then
			Runtime.PlaceOnlineText=tostring(dec.data[1].playing)
			return
		end
	end
	Runtime.PlaceOnlineText=tostring(#Players:GetPlayers())
end)

UI.TabMain=Window:Tab({Title=L("Main"),Icon="house"})
UI.TabCombat=Window:Tab({Title=L("Combat"),Icon="crosshair"})
UI.TabVisuals=Window:Tab({Title=L("Visuals"),Icon="eye"})
UI.TabMisc=Window:Tab({Title=L("Misc"),Icon="wrench"})
UI.TabSettings=Window:Tab({Title=L("Settings"),Icon="settings"})

UI.PlayerInfoPara=UI.TabMain:Paragraph({Title=L("PlayerInfo"),Desc=""})
UI.PlaceInfoPara=UI.TabMain:Paragraph({Title=L("PlaceInfo"),Desc=""})
UI.FpsPingPara=UI.TabMain:Paragraph({Title=L("FpsPingInfo"),Desc=""})
UI.ScriptInfoPara=UI.TabMain:Paragraph({Title=L("ScriptInfo"),Desc=""})

function Fn.getPingMs()
	local ok,val=pcall(function() return math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue()+0.5) end)
	if ok and type(val)=="number" and val>0 then return val end
	local ok2,val2=pcall(function() return math.floor(LocalPlayer:GetNetworkPing()*1000+0.5) end)
	if ok2 and type(val2)=="number" and val2>=0 then return val2 end
	return 0
end

function Fn.updateMainParagraphs()
	local srvOnline=tostring(#Players:GetPlayers()).." / "..tostring(Players.MaxPlayers)
	local pingVal=Fn.getPingMs()
	pcall(function()
		UI.PlayerInfoPara:SetTitle(L("PlayerInfo"))
		UI.PlayerInfoPara:SetDesc(L("Nick")..": "..LocalPlayer.Name.."\n"..L("Age")..": "..tostring(LocalPlayer.AccountAge).." "..L("Days").."\n"..L("Injector")..": "..ExecutorName)
		UI.PlaceInfoPara:SetTitle(L("PlaceInfo"))
		UI.PlaceInfoPara:SetDesc(L("PlaceName")..": "..Runtime.PlaceNameText.."\n"..L("PlaceOnline")..": "..Runtime.PlaceOnlineText.."\n"..L("ServerOnline")..": "..srvOnline)
		UI.FpsPingPara:SetTitle(L("FpsPingInfo"))
		UI.FpsPingPara:SetDesc(L("FpsLabel")..": "..tostring(Runtime.currentFps).."\n"..L("PingLabel")..": "..tostring(pingVal).." "..L("Ms"))
		UI.ScriptInfoPara:SetTitle(L("ScriptInfo"))
		UI.ScriptInfoPara:SetDesc(L("Release").."\n"..L("Stealer").."\n"..L("Status"))
	end)
end

Fn.updateMainParagraphs()
trackThread(function()
	while not Runtime.Unloaded do Fn.updateMainParagraphs() task.wait(0.6) end
end)

-- Real Health Reader
function Fn.getRealPlayerHealth(plr,char,hum)
	local maxHp=(hum and hum.MaxHealth>0) and hum.MaxHealth or 100
	local hp=hum and hum.Health or nil

	if char then
		for _,attr in ipairs({"Health","HP","CurrentHealth","CurrentHP"}) do
			local v=char:GetAttribute(attr)
			if type(v)=="number" then hp=v break end
		end
		local mAttr=char:GetAttribute("MaxHealth") or char:GetAttribute("MaxHP")
		if type(mAttr)=="number" and mAttr>0 then maxHp=mAttr end
	end

	if plr then
		for _,attr in ipairs({"Health","HP","CurrentHealth","CurrentHP"}) do
			local v=plr:GetAttribute(attr)
			if type(v)=="number" then hp=v break end
		end
		local mAttr=plr:GetAttribute("MaxHealth") or plr:GetAttribute("MaxHP")
		if type(mAttr)=="number" and mAttr>0 then maxHp=mAttr end

		for _,container in ipairs({char,plr,plr:FindFirstChild("Status"),plr:FindFirstChild("Data")}) do
			if container then
				for _,vn in ipairs({"Health","HP","CurrentHealth","CurrentHP"}) do
					local o=container:FindFirstChild(vn)
					if o and (o:IsA("NumberValue") or o:IsA("IntValue")) then
						hp=o.Value
						break
					end
				end
				for _,mvn in ipairs({"MaxHealth","MaxHP"}) do
					local mo=container:FindFirstChild(mvn)
					if mo and (mo:IsA("NumberValue") or mo:IsA("IntValue")) and mo.Value>0 then
						maxHp=mo.Value
						break
					end
				end
			end
		end
	end

	if hp==nil then hp=100 end
	if maxHp<=0 then maxHp=100 end
	return hp,maxHp
end

-- =========================================================================
-- COMBAT: AIMBOT + AIMBOT CIRCLE + AIMBOT CIRCLE RADIUS
-- =========================================================================
if guiParent:FindFirstChild("Litvin_AimbotCircleGui") then guiParent.Litvin_AimbotCircleGui:Destroy() end
Gui.CircleGui=Instance.new("ScreenGui")
Gui.CircleGui.Name="Litvin_AimbotCircleGui"
Gui.CircleGui.IgnoreGuiInset=true
Gui.CircleGui.ResetOnSpawn=false
Gui.CircleGui.DisplayOrder=999999
Gui.CircleGui.Enabled=false
Gui.CircleGui.Parent=guiParent

Gui.OuterCircle=Instance.new("Frame")
Gui.OuterCircle.AnchorPoint=Vector2.new(0.5,0.5)
Gui.OuterCircle.Position=UDim2.fromScale(0.5,0.5)
Gui.OuterCircle.Size=UDim2.fromOffset(State.CircleRadius*2,State.CircleRadius*2)
Gui.OuterCircle.BackgroundColor3=State.CircleColor
Gui.OuterCircle.BackgroundTransparency=0.88
Gui.OuterCircle.BorderSizePixel=0
Gui.OuterCircle.Parent=Gui.CircleGui
Instance.new("UICorner",Gui.OuterCircle).CornerRadius=UDim.new(1,0)

Gui.OuterStroke=Instance.new("UIStroke",Gui.OuterCircle)
Gui.OuterStroke.Color=State.CircleColor
Gui.OuterStroke.Thickness=1.7
Gui.OuterStroke.Transparency=0.15

function Fn.updateCircleVisual()
	local r=State.CircleRadius
	Gui.OuterCircle.Size=UDim2.fromOffset(r*2,r*2)
	Gui.OuterCircle.BackgroundColor3=State.CircleColor
	Gui.OuterStroke.Color=State.CircleColor
end
Fn.updateCircleVisual()

local AimWallRP=RaycastParams.new()
AimWallRP.FilterType=Enum.RaycastFilterType.Exclude
AimWallRP.IgnoreWater=true

function Fn.isAimTargetVisible(origin,targetPart,localChar,targetChar,cam)
	local filter={}
	if localChar then table.insert(filter,localChar) end
	if cam then table.insert(filter,cam) end
	for _,ignName in ipairs({"Ray_Ignore","RayIgnore","Ignore","Debris","Bullets","Effects"}) do
		local f=workspace:FindFirstChild(ignName)
		if f then table.insert(filter,f) end
	end
	AimWallRP.FilterDescendantsInstances=filter
	local curOrigin=origin
	for _=1,4 do
		local dir=targetPart.Position-curOrigin
		if dir.Magnitude<0.05 then return true end
		local res=workspace:Raycast(curOrigin,dir,AimWallRP)
		if not res then return true end
		local hit=res.Instance
		if not hit then return true end
		if targetChar and hit:IsDescendantOf(targetChar) then return true end
		if (hit.Transparency>=0.9 and not hit.CanCollide) or hit.Name=="Clip" or hit.Name=="Glass" then
			table.insert(filter,hit)
			AimWallRP.FilterDescendantsInstances=filter
			curOrigin=res.Position+(dir.Unit*0.05)
		else
			return false
		end
	end
	return false
end

function Fn.getClosestAimTarget()
	local cam=workspace.CurrentCamera
	local myChar=LocalPlayer.Character
	if not cam then return nil end
	local camOrigin=cam.CFrame.Position
	local vpCenter=Vector2.new(cam.ViewportSize.X*0.5,cam.ViewportSize.Y*0.5)
	local bestPos=nil
	local bestDist=State.CircleRadius

	for _,plr in ipairs(Players:GetPlayers()) do
		if plr~=LocalPlayer then
			local ch=plr.Character
			if not ch then continue end
			local hum=ch:FindFirstChildOfClass("Humanoid")
			local rawHp=Fn.getRealPlayerHealth(plr,ch,hum)
			if not hum or rawHp<=0 then continue end
			local targetPart=ch:FindFirstChild("Head") or ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso") or ch:FindFirstChild("HumanoidRootPart")
			if not targetPart then continue end

			local sp,onScreen=cam:WorldToViewportPoint(targetPart.Position)
			if onScreen and sp.Z>0.1 then
				local screenDist=(Vector2.new(sp.X,sp.Y)-vpCenter).Magnitude
				if screenDist<=bestDist then
					if Fn.isAimTargetVisible(camOrigin,targetPart,myChar,ch,cam) then
						bestDist=screenDist
						bestPos=targetPart.Position
					end
				end
			end
		end
	end

	return bestPos
end

function Fn.aimbotLoop()
	while State.SilentAim and not Runtime.Unloaded do
		local cam=workspace.CurrentCamera
		local targetPos=Fn.getClosestAimTarget()
		if targetPos and cam then
			cam.CFrame=CFrame.new(cam.CFrame.Position,targetPos)
		end
		task.wait(0.005)
	end
end

function Fn.toggleAimbot(v)
	State.SilentAim=v
	if Runtime.aimbotThread then pcall(task.cancel,Runtime.aimbotThread) Runtime.aimbotThread=nil end
	if v then
		Runtime.aimbotThread=trackThread(Fn.aimbotLoop)
	end
end

UI.ToggleSilentAim=UI.TabCombat:Toggle({Title=L("SilentAim"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.toggleAimbot(v)
end})
UI.ToggleShowCircle=UI.TabCombat:Toggle({Title=L("ShowCircle"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.ShowCircle=v
	Gui.CircleGui.Enabled=v
end})
UI.SliderCircleSize=UI.TabCombat:Slider({Title=L("CircleRadius"),Step=1,Value={Min=20,Max=400,Default=100},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.CircleRadius=math.clamp(tonumber(v) or 100,20,400)
	Fn.updateCircleVisual()
end})
UI.PickerCircleColor=UI.TabCombat:Colorpicker({Title=L("CircleColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.CircleColor=c
	Fn.updateCircleVisual()
end})

-- =========================================================================
-- X-RAY BASES (Semi-transparent base walls/glass/roofs with BAC Anti-Ban & Clean Restore)
-- =========================================================================
local BaseContainerNames={
	plots=true,bases=true,tycoons=true,playerbases=true,playerplots=true
}
local BaseMarkerChildNames={
	plotsign=true,deliveryhitbox=true,animalpodiums=true,purchases=true,
	cashpad=true,baseskin=true,laser=true,lasers=true,brainrots=true,stealhitbox=true
}
local MapExcludeNames={
	map=true,world=true,terrain=true,conveyor=true,carpet=true,road=true,
	bridge=true,shop=true,lobby=true,spawn=true,baseplate=true,environment=true
}

function Fn.installXrayBypassHook()
	if Runtime.XrayHookInstalled then return end
	if type(hookmetamethod)~="function" then return end
	Runtime.XrayHookInstalled=true
	pcall(function()
		local oldIndex
		oldIndex=hookmetamethod(game,"__index",function(self,key)
			if State.XrayBases and not Runtime.Unloaded and key=="LocalTransparencyModifier" then
				local isInternal=(type(checkcaller)=="function" and checkcaller())
				if not isInternal and typeof(self)=="Instance" then
					local saved=Cache.XrayBaseParts[self]
					if saved~=nil then
						return saved.OrigMod
					end
				end
			end
			return oldIndex(self,key)
		end)
	end)
end

local function togglePartModSignals(part,enable)
	if type(getconnections)~="function" then return end
	pcall(function()
		for _,conn in ipairs(getconnections(part:GetPropertyChangedSignal("LocalTransparencyModifier"))) do
			if enable then
				if conn.Enable then conn:Enable() end
			else
				if conn.Disable then conn:Disable() end
			end
		end
	end)
end

local function isConfirmedBaseModel(model)
	if not model or not model:IsA("Model") then return false end
	if Players:GetPlayerFromCharacter(model) or model:FindFirstChildOfClass("Humanoid") then
		return false
	end
	local nl=model.Name:lower()
	if MapExcludeNames[nl] then return false end

	if model.Parent and BaseContainerNames[model.Parent.Name:lower()] then
		return true
	end
	if nl:match("^plot%d*$") or nl:match("^base%d*$") or nl:find("'s base",1,true) or nl:find("'s plot",1,true) then
		return true
	end
	if model:GetAttribute("Owner")~=nil or model:GetAttribute("OwnerId")~=nil or model:GetAttribute("PlotId")~=nil then
		return true
	end
	for _,child in ipairs(model:GetChildren()) do
		local cn=child.Name:lower()
		if BaseMarkerChildNames[cn] or cn=="owner" then
			return true
		end
	end
	return false
end

function Fn.isBaseStructurePart(obj)
	if not obj or not obj.Parent or not obj:IsA("BasePart") or obj:IsA("Terrain") then return false end
	if workspace.CurrentCamera and obj:IsDescendantOf(workspace.CurrentCamera) then return false end

	local objLow=obj.Name:lower()
	if objLow:find("baseplate") or objLow:find("ground") or objLow:find("sidewalk") or objLow:find("carpet") or objLow:find("conveyor") then
		return false
	end

	local insideBase=false
	local cur=obj.Parent
	while cur and cur~=workspace and cur~=game do
		if cur:IsA("Tool") then return false end
		if cur:IsA("Model") and (Players:GetPlayerFromCharacter(cur) or cur:FindFirstChildOfClass("Humanoid")) then
			return false
		end
		local cl=cur.Name:lower()
		if MapExcludeNames[cl] and not insideBase then
			return false
		end
		if BaseContainerNames[cl] or isConfirmedBaseModel(cur) then
			insideBase=true
			break
		end
		cur=cur.Parent
	end

	if not insideBase then
		return false
	end

	-- Keep base floor slabs opaque so player sees where they walk
	if obj.Size.X>55 and obj.Size.Z>55 and obj.Size.Y<3 then
		return false
	end

	return true
end

function Fn.processXrayBasePart(obj)
	if not State.XrayBases or Runtime.Unloaded then return end
	if not Fn.isBaseStructurePart(obj) then return end
	if Cache.XrayBaseParts[obj]==nil then
		Cache.XrayBaseParts[obj]={OrigMod=obj.LocalTransparencyModifier}
	end
	togglePartModSignals(obj,false)
	pcall(function()
		obj.LocalTransparencyModifier=0.68
	end)
end

function Fn.restoreAllXrayBaseParts()
	for pt,saved in pairs(Cache.XrayBaseParts) do
		if pt and pt.Parent and pt:IsA("BasePart") then
			pcall(function()
				pt.LocalTransparencyModifier=(type(saved)=="table" and saved.OrigMod) or 0
			end)
			togglePartModSignals(pt,true)
		end
	end
	table.clear(Cache.XrayBaseParts)

	pcall(function()
		for _,name in ipairs({"Plots","Bases","Tycoons","PlayerBases","PlayerPlots"}) do
			local folder=workspace:FindFirstChild(name)
			if folder then
				for _,d in ipairs(folder:GetDescendants()) do
					if d:IsA("BasePart") and math.abs(d.LocalTransparencyModifier-0.68)<0.02 then
						d.LocalTransparencyModifier=0
						togglePartModSignals(d,true)
					end
				end
			end
		end
	end)
end

function Fn.applyXrayBases(enabled)
	Runtime.XrayScanToken=Runtime.XrayScanToken+1
	local myToken=Runtime.XrayScanToken
	State.XrayBases=enabled

	if enabled then
		Fn.installXrayBypassHook()
		task.spawn(function()
			pcall(function()
				local desc=workspace:GetDescendants()
				for i=1,#desc do
					if myToken~=Runtime.XrayScanToken or not State.XrayBases or Runtime.Unloaded then break end
					Fn.processXrayBasePart(desc[i])
					if i%350==0 then task.wait() end
				end
			end)
		end)
	else
		Fn.restoreAllXrayBaseParts()
	end
end

-- =========================================================================
-- NO BUFF EFFECTS (Particle/Light/Screen VFX only — zero BasePart edits)
-- =========================================================================
local BuffVfxKeywords={
	"fire","flame","burn","lava","magma","cat","nyan","croc","crocodile","bombardiro",
	"flash","spark","lightning","thunder","bolt","aura","buff","trait","mutation",
	"vfx","glow","glitch","taco","rainbow","bloodrot","galaxy","starfall","meteor",
	"disco","bubble","explosion","shockwave","flare","ray","sunburst","shine","effect"
}

local function matchesBuffVfxName(nameStr)
	if type(nameStr)~="string" or nameStr=="" then return false end
	local nl=nameStr:lower()
	for _,kw in ipairs(BuffVfxKeywords) do
		if nl:find(kw,1,true) then
			return true
		end
	end
	return false
end

function Fn.isBuffEffectObject(obj)
	if not obj or not obj.Parent then return false end
	if obj.Name=="Litvin_ShitaroRing" or obj.Name=="Litvin_GhostChamsHL" then
		return false
	end
	if obj:IsDescendantOf(guiParent) then return false end

	local myChar=LocalPlayer.Character
	if myChar and obj:IsDescendantOf(myChar) then
		return false
	end

	if obj:IsA("ParticleEmitter") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") or obj:IsA("Trail") or obj:IsA("Beam") then
		return true
	end

	if obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
		return true
	end

	if obj:IsA("Explosion") then
		return true
	end

	if obj:IsA("ColorCorrectionEffect") or obj:IsA("BloomEffect") or obj:IsA("SunRaysEffect") then
		if obj:IsDescendantOf(Lighting) or (workspace.CurrentCamera and obj:IsDescendantOf(workspace.CurrentCamera)) then
			return true
		end
	end

	if obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
		local cur=obj
		while cur and cur~=workspace and cur~=game do
			if matchesBuffVfxName(cur.Name) then
				return true
			end
			cur=cur.Parent
		end
	end

	return false
end

function Fn.processBuffEffectObject(obj)
	if not State.NoBuffEffects or Runtime.Unloaded or not obj or not obj.Parent then return end
	if not Fn.isBuffEffectObject(obj) then return end

	if obj:IsA("Explosion") then
		pcall(function() obj.Visible=false end)
		return
	end

	pcall(function()
		if obj.Enabled~=nil then
			if Cache.HiddenBuffEffects[obj]==nil then
				Cache.HiddenBuffEffects[obj]=obj.Enabled
			end
			obj.Enabled=false
			if obj:IsA("ParticleEmitter") or obj:IsA("Trail") then
				obj:Clear()
			end
		end
	end)
end

function Fn.applyNoBuffEffects(enabled)
	State.NoBuffEffects=enabled
	task.spawn(function()
		pcall(function()
			if enabled then
				for _,root in ipairs({workspace,Lighting}) do
					local desc=root:GetDescendants()
					for i=1,#desc do
						if not State.NoBuffEffects or Runtime.Unloaded then break end
						Fn.processBuffEffectObject(desc[i])
						if i%350==0 then task.wait() end
					end
				end
			else
				for obj,origEn in pairs(Cache.HiddenBuffEffects) do
					if obj and obj.Parent then
						pcall(function() obj.Enabled=origEn end)
					end
				end
				table.clear(Cache.HiddenBuffEffects)
			end
		end)
	end)
end

-- =========================================================================
-- NO BUFF SOUNDS (убирает звуки огня, крокодилов, котов, вспышек и др.)
-- =========================================================================
local DefaultMovementSoundNames={
	Running=true,Jumping=true,Landing=true,Died=true,
	FreeFalling=true,Swimming=true,Climbing=true,GettingUp=true
}

local BuffSoundKeywords={
	"fire","flame","burn","lava","magma","cat","nyan","meow","purr",
	"croc","crocodile","bombardiro","roar","growl","hiss","bite",
	"flash","bang","spark","lightning","thunder","zap","boom","explosion",
	"aura","buff","trait","mutation","effect","sfx","loop","ambient",
	"rain","meteor","glitch","taco","disco","event","brainrot","shine"
}

function Fn.isBuffSoundObject(snd)
	if not snd or not snd.Parent or not snd:IsA("Sound") then return false end
	if snd:IsDescendantOf(guiParent) then return false end

	local ch=LocalPlayer.Character
	if ch and snd:IsDescendantOf(ch) and DefaultMovementSoundNames[snd.Name] then
		return false
	end

	if snd:IsDescendantOf(workspace) then
		return true
	end

	local cur=snd
	while cur and cur~=game do
		local nl=cur.Name:lower()
		for _,kw in ipairs(BuffSoundKeywords) do
			if nl:find(kw,1,true) then
				return true
			end
		end
		cur=cur.Parent
	end

	return false
end

function Fn.processBuffSoundObject(snd)
	if not State.NoBuffSounds or Runtime.Unloaded or not snd or not snd.Parent then return end
	if not Fn.isBuffSoundObject(snd) then return end

	if Cache.MutedBuffSounds[snd]==nil then
		Cache.MutedBuffSounds[snd]=snd.Volume
	end
	pcall(function()
		snd.Volume=0
	end)
	if not Cache.SoundVolConns[snd] then
		Cache.SoundVolConns[snd]=snd:GetPropertyChangedSignal("Volume"):Connect(function()
			if State.NoBuffSounds and not Runtime.Unloaded and snd.Volume>0 then
				if Cache.MutedBuffSounds[snd]==nil then
					Cache.MutedBuffSounds[snd]=snd.Volume
				end
				snd.Volume=0
			end
		end)
	end
end

function Fn.applyNoBuffSounds(enabled)
	State.NoBuffSounds=enabled
	task.spawn(function()
		pcall(function()
			if enabled then
				for _,root in ipairs({workspace,Players}) do
					local desc=root:GetDescendants()
					for i=1,#desc do
						if not State.NoBuffSounds or Runtime.Unloaded then break end
						if desc[i]:IsA("Sound") then
							Fn.processBuffSoundObject(desc[i])
						end
						if i%350==0 then task.wait() end
					end
				end
			else
				for snd,cn in pairs(Cache.SoundVolConns) do
					pcall(function() cn:Disconnect() end)
					Cache.SoundVolConns[snd]=nil
				end
				for snd,origVol in pairs(Cache.MutedBuffSounds) do
					if snd and snd.Parent and snd:IsA("Sound") then
						pcall(function() snd.Volume=origVol end)
					end
				end
				table.clear(Cache.MutedBuffSounds)
			end
		end)
	end)
end

trackConn(workspace.DescendantAdded:Connect(function(d)
	if Runtime.Unloaded then return end
	if State.XrayBases and d:IsA("BasePart") then
		Fn.processXrayBasePart(d)
	end
	if State.NoBuffEffects then
		Fn.processBuffEffectObject(d)
	end
	if State.NoBuffSounds and d:IsA("Sound") then
		Fn.processBuffSoundObject(d)
	end
end))

trackConn(Lighting.DescendantAdded:Connect(function(d)
	if not Runtime.Unloaded and State.NoBuffEffects then
		Fn.processBuffEffectObject(d)
	end
end))

-- =========================================================================
-- UNLOCK FPS (Misc)
-- =========================================================================
function Fn.applyUnlockFps(enabled)
	State.UnlockFps=enabled
	local targetCap=enabled and 999 or 60
	pcall(function()
		if type(setfpscap)=="function" then
			setfpscap(targetCap)
		elseif type(set_fps_cap)=="function" then
			set_fps_cap(targetCap)
		end
	end)
end

-- Aspect Ratio
function Fn.applyAspectRatio(enabled)
	State.AspectRatio=enabled
	pcall(function() RunService:UnbindFromRenderStep("Litvin_AspectRatio") end)
	if enabled then
		RunService:BindToRenderStep("Litvin_AspectRatio",Enum.RenderPriority.Camera.Value+5,function()
			if Runtime.Unloaded or not State.AspectRatio then return end
			local cam=workspace.CurrentCamera
			if cam then
				local sy=math.clamp(tonumber(State.AspectRatioValue) or 0.75,0.45,1.0)
				cam.CFrame=cam.CFrame*CFrame.new(0,0,0,1,0,0,0,sy,0,0,0,1)
			end
		end)
	end
end

-- Safe No Freeze
function Fn.applyNoFreeze(char)
	if not State.NoFreeze or Runtime.Unloaded then return end
	local ch=char or LocalPlayer.Character
	if not ch then return end
	local hum=ch:FindFirstChildOfClass("Humanoid")

	pcall(function()
		if hum and hum.Health>0 then
			hum.AutoRotate=true
			if hum.PlatformStand then
				hum.PlatformStand=false
			end
		end
		for _,obj in ipairs({ch,LocalPlayer,LocalPlayer:FindFirstChild("Status"),LocalPlayer:FindFirstChild("Data")}) do
			if obj then
				for _,attr in ipairs({"Frozen","Freeze","IsFrozen","FreezeTime"}) do
					if obj:GetAttribute(attr)==true then obj:SetAttribute(attr,false)
					elseif type(obj:GetAttribute(attr))=="number" and obj:GetAttribute(attr)>0 then obj:SetAttribute(attr,0) end
				end
				if obj:GetAttribute("CanMove")==false then obj:SetAttribute("CanMove",true) end
				for _,vn in ipairs({"Frozen","Freeze","IsFrozen","FreezeTime"}) do
					local v=obj:FindFirstChild(vn)
					if v then
						if v:IsA("BoolValue") and v.Value then v.Value=false
						elseif (v:IsA("NumberValue") or v:IsA("IntValue")) and v.Value>0 then v.Value=0 end
					end
				end
				local cm=obj:FindFirstChild("CanMove")
				if cm and cm:IsA("BoolValue") and not cm.Value then cm.Value=true end
			end
		end
	end)
end

-- Landing Circle
local LandingRP=RaycastParams.new()
LandingRP.FilterType=Enum.RaycastFilterType.Exclude
LandingRP.IgnoreWater=true

function Fn.spawnLandingCircle(footPos)
	if not State.LandingCircle or Runtime.Unloaded then return end
	local ch=LocalPlayer.Character
	local filter={}
	if ch then table.insert(filter,ch) end
	if workspace.CurrentCamera then table.insert(filter,workspace.CurrentCamera) end
	LandingRP.FilterDescendantsInstances=filter

	local res=workspace:Raycast(footPos+Vector3.new(0,2.0,0),Vector3.new(0,-9,0),LandingRP)
	local groundPos=res and (res.Position+Vector3.new(0,0.06,0)) or (footPos-Vector3.new(0,2.9,0))

	local holder=Instance.new("Folder")
	holder.Name="Litvin_ShitaroRing"
	holder.Parent=workspace.CurrentCamera or workspace

	local segments={}
	local segCount=40
	local col=State.LandingCircleColor
	for i=1,segCount do
		local seg=Instance.new("Part")
		seg.Anchored=true
		seg.CanCollide=false
		seg.CanQuery=false
		seg.CanTouch=false
		seg.CastShadow=false
		seg.Material=Enum.Material.Neon
		seg.Color=col
		seg.Transparency=0
		seg.Size=Vector3.new(0.14,0.06,0.14)
		seg.Parent=holder
		segments[i]=seg
	end

	task.spawn(function()
		local startT=tick()
		local duration=0.78
		local rStart,rEnd=0.45,4.5
		while not Runtime.Unloaded and holder and holder.Parent do
			local alpha=math.clamp((tick()-startT)/duration,0,1)
			local ease=1-((1-alpha)*(1-alpha))
			local radius=rStart+(rEnd-rStart)*ease
			local segLen=(2*math.pi*radius/segCount)*1.16
			local trans=math.clamp(alpha^1.55,0,1)

			for i=1,segCount do
				local ang=(i/segCount)*(math.pi*2)
				local p=groundPos+Vector3.new(math.cos(ang)*radius,0,math.sin(ang)*radius)
				local seg=segments[i]
				seg.Size=Vector3.new(segLen,0.065,0.15)
				seg.CFrame=CFrame.new(p)*CFrame.Angles(0,-ang+(math.pi*0.5),0)
				seg.Transparency=trans
			end

			if alpha>=1 then break end
			RunService.RenderStepped:Wait()
		end
		if holder and holder.Parent then pcall(holder.Destroy,holder) end
	end)
end

-- =========================================================================
-- SAFE FULL-BODY SELF CHAMS (never removes instances from Character)
-- =========================================================================
local SelfChamsStyles={
	Neon=true,ForceField=true,Glass=true,Ghost=true
}

function Fn.destroySelfChamsHighlight()
	if Runtime.SelfChamsHighlight then
		pcall(function() Runtime.SelfChamsHighlight:Destroy() end)
		Runtime.SelfChamsHighlight=nil
	end
end

function Fn.clearSelfChams()
	Fn.destroySelfChamsHighlight()

	for item,origTpl in pairs(Cache.OrigClothingTemplates) do
		pcall(function()
			if item and item.Parent then
				if item:IsA("Shirt") then
					item.ShirtTemplate=origTpl
				elseif item:IsA("Pants") then
					item.PantsTemplate=origTpl
				elseif item:IsA("ShirtGraphic") then
					item.Graphic=origTpl
				end
			end
		end)
	end
	table.clear(Cache.OrigClothingTemplates)

	for dec,origT in pairs(Cache.OrigDecalTrans) do
		pcall(function()
			if dec and dec.Parent then
				dec.Transparency=origT
			end
		end)
	end
	table.clear(Cache.OrigDecalTrans)

	for sm,saved in pairs(Cache.OrigSpecialMeshProps) do
		pcall(function()
			if sm and sm.Parent then
				sm.TextureId=saved.TextureId
				sm.VertexColor=saved.VertexColor
			end
		end)
	end
	table.clear(Cache.OrigSpecialMeshProps)

	for part,props in pairs(Cache.OrigSelfPartProps) do
		if part and part.Parent and part:IsA("BasePart") then
			pcall(function()
				part.Material=props.Material
				part.Color=props.Color
				part.Transparency=props.Transparency
				part.Reflectance=props.Reflectance
			end)
			if props.TextureID~=nil and part:IsA("MeshPart") then
				pcall(function() part.TextureID=props.TextureID end)
			end
			if props.MaterialVariant~=nil then
				pcall(function() part.MaterialVariant=props.MaterialVariant end)
			end
			if props.UsePartColor~=nil and part:IsA("UnionOperation") then
				pcall(function() part.UsePartColor=props.UsePartColor end)
			end
		end
	end
	table.clear(Cache.OrigSelfPartProps)
end

function Fn.applySelfChamsToRoot(root,style,col)
	if not root then return end
	local targetMat=Enum.Material.Neon
	if style=="ForceField" then
		targetMat=Enum.Material.ForceField
	elseif style=="Glass" then
		targetMat=Enum.Material.Glass
	elseif style=="Ghost" then
		targetMat=Enum.Material.SmoothPlastic
	end

	for _,d in ipairs(root:GetDescendants()) do
		if d:IsA("Shirt") then
			if Cache.OrigClothingTemplates[d]==nil then Cache.OrigClothingTemplates[d]=d.ShirtTemplate end
			if d.ShirtTemplate~="" then pcall(function() d.ShirtTemplate="" end) end
		elseif d:IsA("Pants") then
			if Cache.OrigClothingTemplates[d]==nil then Cache.OrigClothingTemplates[d]=d.PantsTemplate end
			if d.PantsTemplate~="" then pcall(function() d.PantsTemplate="" end) end
		elseif d:IsA("ShirtGraphic") then
			if Cache.OrigClothingTemplates[d]==nil then Cache.OrigClothingTemplates[d]=d.Graphic end
			if d.Graphic~="" then pcall(function() d.Graphic="" end) end
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if Cache.OrigDecalTrans[d]==nil then
				Cache.OrigDecalTrans[d]=d.Transparency
			end
			pcall(function() d.Transparency=1 end)
		elseif d:IsA("SpecialMesh") then
			if Cache.OrigSpecialMeshProps[d]==nil then
				Cache.OrigSpecialMeshProps[d]={
					TextureId=d.TextureId,
					VertexColor=d.VertexColor
				}
			end
			pcall(function()
				if d.TextureId~="" then d.TextureId="" end
				d.VertexColor=Vector3.new(col.R,col.G,col.B)
			end)
		elseif d:IsA("BasePart") and d.Name~="HumanoidRootPart" then
			if Cache.OrigSelfPartProps[d]==nil then
				local mv,upc,tex=nil,nil,nil
				pcall(function() mv=d.MaterialVariant end)
				if d:IsA("UnionOperation") then
					pcall(function() upc=d.UsePartColor end)
				end
				if d:IsA("MeshPart") then
					pcall(function() tex=d.TextureID end)
				end
				Cache.OrigSelfPartProps[d]={
					Material=d.Material,
					Color=d.Color,
					Transparency=d.Transparency,
					Reflectance=d.Reflectance,
					MaterialVariant=mv,
					UsePartColor=upc,
					TextureID=tex
				}
			end
			local origT=Cache.OrigSelfPartProps[d].Transparency
			if origT<0.85 then
				pcall(function()
					if d:IsA("UnionOperation") then
						d.UsePartColor=true
					end
					if d:IsA("MeshPart") and d.TextureID~="" then
						d.TextureID=""
					end
					if d.MaterialVariant~="" then
						d.MaterialVariant=""
					end
					d.Material=targetMat
					d.Color=col
					if style=="Neon" then
						d.Reflectance=0
						d.Transparency=math.max(origT,0)
					elseif style=="ForceField" then
						d.Reflectance=0
						d.Transparency=math.max(origT,0)
					elseif style=="Glass" then
						d.Reflectance=0.45
						d.Transparency=math.max(origT,0.36)
					elseif style=="Ghost" then
						d.Reflectance=0.1
						d.Transparency=math.max(origT,0.62)
					end
				end)
			end
		end
	end
end

function Fn.updateSelfChams()
	if not State.SelfChams or Runtime.Unloaded then
		Fn.clearSelfChams()
		return
	end
	local style=SelfChamsStyles[State.SelfChamsStyle] and State.SelfChamsStyle or "Neon"
	local col=State.SelfChamsColor

	local ch=LocalPlayer.Character
	if ch then
		Fn.applySelfChamsToRoot(ch,style,col)
		if style=="Ghost" then
			if not Runtime.SelfChamsHighlight or not Runtime.SelfChamsHighlight.Parent or Runtime.SelfChamsHighlight.Adornee~=ch then
				Fn.destroySelfChamsHighlight()
				local hl=Instance.new("Highlight")
				hl.Name="Litvin_GhostChamsHL"
				hl.Adornee=ch
				hl.DepthMode=Enum.HighlightDepthMode.Occluded
				hl.Parent=guiParent
				Runtime.SelfChamsHighlight=hl
			end
			Runtime.SelfChamsHighlight.FillColor=col
			Runtime.SelfChamsHighlight.FillTransparency=0.72
			Runtime.SelfChamsHighlight.OutlineColor=col
			Runtime.SelfChamsHighlight.OutlineTransparency=0.22
		else
			Fn.destroySelfChamsHighlight()
		end
	else
		Fn.destroySelfChamsHighlight()
	end

	local cam=workspace.CurrentCamera
	if cam then
		for _,child in ipairs(cam:GetChildren()) do
			if child:IsA("Model") or child:IsA("Folder") then
				Fn.applySelfChamsToRoot(child,style,col)
			end
		end
	end
end

-- =========================================================================
-- BOX ESP SYSTEM
-- =========================================================================
if guiParent:FindFirstChild("Litvin_EspBoxGui") then guiParent.Litvin_EspBoxGui:Destroy() end
Gui.EspBoxGui=Instance.new("ScreenGui")
Gui.EspBoxGui.Name="Litvin_EspBoxGui"
Gui.EspBoxGui.IgnoreGuiInset=true
Gui.EspBoxGui.ResetOnSpawn=false
Gui.EspBoxGui.DisplayOrder=999996
Gui.EspBoxGui.Enabled=false
Gui.EspBoxGui.Parent=guiParent

function Fn.removeEspBoxForPlayer(plr)
	local item=Cache.EspBoxPool[plr]
	if item then
		pcall(function() if item.Root then item.Root:Destroy() end end)
		Cache.EspBoxPool[plr]=nil
	end
end

function Fn.ensureEspBoxForPlayer(plr)
	local item=Cache.EspBoxPool[plr]
	if item and item.Root and item.Root.Parent then return item end

	local root=Instance.new("Frame")
	root.Name="LV_Esp_"..plr.Name
	root.BackgroundTransparency=1
	root.Size=UDim2.fromScale(1,1)
	root.Visible=false
	root.Parent=Gui.EspBoxGui

	local box=Instance.new("Frame")
	box.BackgroundColor3=State.EspBoxColor
	box.BackgroundTransparency=0.84
	box.BorderSizePixel=0
	box.Parent=root
	local boxStroke=Instance.new("UIStroke",box)
	boxStroke.Color=State.EspBoxColor
	boxStroke.Thickness=1.5
	boxStroke.Transparency=0.05

	local hpBg=Instance.new("Frame")
	hpBg.BackgroundColor3=Color3.fromRGB(14,14,17)
	hpBg.BackgroundTransparency=0.15
	hpBg.BorderSizePixel=0
	hpBg.Parent=root
	local hpStroke=Instance.new("UIStroke",hpBg)
	hpStroke.Color=Color3.new(0,0,0)
	hpStroke.Thickness=1

	local hpFill=Instance.new("Frame")
	hpFill.AnchorPoint=Vector2.new(0,1)
	hpFill.Position=UDim2.fromScale(0,1)
	hpFill.Size=UDim2.fromScale(1,1)
	hpFill.BackgroundColor3=Color3.fromRGB(55,235,95)
	hpFill.BorderSizePixel=0
	hpFill.Parent=hpBg

	local nameLbl=Instance.new("TextLabel")
	nameLbl.BackgroundTransparency=1
	nameLbl.AnchorPoint=Vector2.new(0.5,1)
	nameLbl.Size=UDim2.fromOffset(220,15)
	nameLbl.Font=Enum.Font.GothamBold
	nameLbl.Text=plr.Name
	nameLbl.TextColor3=State.TextEspColor
	nameLbl.TextStrokeColor3=Color3.new(0,0,0)
	nameLbl.TextStrokeTransparency=0.12
	nameLbl.TextSize=12
	nameLbl.Parent=root

	local infoLbl=Instance.new("TextLabel")
	infoLbl.BackgroundTransparency=1
	infoLbl.AnchorPoint=Vector2.new(0.5,0)
	infoLbl.Size=UDim2.fromOffset(250,14)
	infoLbl.Font=Enum.Font.GothamMedium
	infoLbl.Text="100 HP | 0m"
	infoLbl.TextColor3=State.TextEspColor
	infoLbl.TextStrokeColor3=Color3.new(0,0,0)
	infoLbl.TextStrokeTransparency=0.12
	infoLbl.TextSize=11
	infoLbl.Parent=root

	item={Root=root,Box=box,BoxStroke=boxStroke,HpBg=hpBg,HpFill=hpFill,NameLbl=nameLbl,InfoLbl=infoLbl}
	Cache.EspBoxPool[plr]=item
	return item
end

function Fn.updateEspBoxes()
	if not State.EspBox or Runtime.Unloaded then
		Gui.EspBoxGui.Enabled=false
		for _,item in pairs(Cache.EspBoxPool) do
			if item.Root then item.Root.Visible=false end
		end
		return
	end
	Gui.EspBoxGui.Enabled=true
	local cam=workspace.CurrentCamera
	if not cam then return end
	local myCh=LocalPlayer.Character
	local myRoot=myCh and (myCh:FindFirstChild("HumanoidRootPart") or myCh:FindFirstChild("Head"))
	local refPos=myRoot and myRoot.Position or cam.CFrame.Position

	for _,plr in ipairs(Players:GetPlayers()) do
		if plr~=LocalPlayer then
			local ch=plr.Character
			local hrp=ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch:FindFirstChild("UpperTorso"))
			local head=ch and ch:FindFirstChild("Head")
			local hum=ch and ch:FindFirstChildOfClass("Humanoid")
			local rawHp,maxHp=Fn.getRealPlayerHealth(plr,ch,hum)
			local item=Cache.EspBoxPool[plr]

			if not ch or not hrp or not hum or rawHp<=0 then
				if item and item.Root then item.Root.Visible=false end
			else
				local topWorld=head and (head.Position+Vector3.new(0,0.75,0)) or (hrp.Position+Vector3.new(0,2.65,0))
				local botWorld=hrp.Position-Vector3.new(0,3.05,0)
				local topPos,onTop=cam:WorldToViewportPoint(topWorld)
				local botPos,onBot=cam:WorldToViewportPoint(botWorld)

				if (onTop or onBot) and topPos.Z>0.1 and botPos.Z>0.1 then
					item=Fn.ensureEspBoxForPlayer(plr)
					local boxH=math.max(14,math.abs(botPos.Y-topPos.Y))
					local boxW=math.max(9,boxH*0.56)
					local centerX=(topPos.X+botPos.X)*0.5
					local boxX=centerX-(boxW*0.5)
					local boxY=math.min(topPos.Y,botPos.Y)

					item.Box.Visible=true
					item.Box.Position=UDim2.fromOffset(boxX,boxY)
					item.Box.Size=UDim2.fromOffset(boxW,boxH)
					item.Box.BackgroundColor3=State.EspBoxColor
					item.BoxStroke.Color=State.EspBoxColor

					local hp=math.max(0,math.floor(rawHp+0.5))
					local hpPct=math.clamp(rawHp/math.max(1,maxHp),0,1)
					if State.ShowHpEsp then
						item.HpBg.Visible=true
						item.HpBg.Position=UDim2.fromOffset(boxX-6,boxY)
						item.HpBg.Size=UDim2.fromOffset(3,boxH)
						item.HpFill.Size=UDim2.fromScale(1,hpPct)
						item.HpFill.BackgroundColor3=Color3.fromHSV(hpPct*0.33,0.88,0.95)
					else
						item.HpBg.Visible=false
					end

					if State.ShowNicknameEsp then
						item.NameLbl.Visible=true
						item.NameLbl.Position=UDim2.fromOffset(centerX,boxY-3)
						item.NameLbl.Text=plr.Name
						item.NameLbl.TextColor3=State.TextEspColor
					else
						item.NameLbl.Visible=false
					end

					local infoParts={}
					if State.ShowHpEsp then
						table.insert(infoParts,string.format("%d HP",hp))
					end
					if State.ShowDistanceEsp then
						local dist=math.floor((hrp.Position-refPos).Magnitude+0.5)
						table.insert(infoParts,string.format("%dm",dist))
					end

					if #infoParts>0 then
						item.InfoLbl.Position=UDim2.fromOffset(centerX,boxY+boxH+3)
						item.InfoLbl.Text=table.concat(infoParts," | ")
						item.InfoLbl.TextColor3=State.TextEspColor
						item.InfoLbl.Visible=true
					else
						item.InfoLbl.Visible=false
					end

					item.Root.Visible=true
				else
					if item and item.Root then item.Root.Visible=false end
				end
			end
		end
	end
end

-- Custom Crosshair
if guiParent:FindFirstChild("Litvin_CustomCrosshairGui") then guiParent.Litvin_CustomCrosshairGui:Destroy() end
Gui.CustomCrosshairGui=Instance.new("ScreenGui")
Gui.CustomCrosshairGui.Name="Litvin_CustomCrosshairGui"
Gui.CustomCrosshairGui.IgnoreGuiInset=true
Gui.CustomCrosshairGui.ResetOnSpawn=false
Gui.CustomCrosshairGui.DisplayOrder=999999
Gui.CustomCrosshairGui.Enabled=false
Gui.CustomCrosshairGui.Parent=guiParent

Gui.CustomChHolder=Instance.new("Frame")
Gui.CustomChHolder.AnchorPoint=Vector2.new(0.5,0.5)
Gui.CustomChHolder.Position=UDim2.fromScale(0.5,0.5)
Gui.CustomChHolder.Size=UDim2.fromOffset(44,44)
Gui.CustomChHolder.BackgroundTransparency=1
Gui.CustomChHolder.Parent=Gui.CustomCrosshairGui

Gui.CustomChLines={}
function Fn.makeCustomChLine(anchor,pos)
	local line=Instance.new("Frame")
	line.AnchorPoint=anchor
	line.Position=pos
	line.BackgroundColor3=State.CustomChColor
	line.BorderSizePixel=0
	line.Parent=Gui.CustomChHolder
	Instance.new("UICorner",line).CornerRadius=UDim.new(1,0)
	local st=Instance.new("UIStroke",line)
	st.Color=Color3.fromRGB(12,12,14)
	st.Thickness=1.1
	table.insert(Gui.CustomChLines,line)
	return line
end

Gui.CLineTop=Fn.makeCustomChLine(Vector2.new(0.5,1),UDim2.new(0.5,0,0.5,-5))
Gui.CLineBottom=Fn.makeCustomChLine(Vector2.new(0.5,0),UDim2.new(0.5,0,0.5,5))
Gui.CLineLeft=Fn.makeCustomChLine(Vector2.new(1,0.5),UDim2.new(0.5,-5,0.5,0))
Gui.CLineRight=Fn.makeCustomChLine(Vector2.new(0,0.5),UDim2.new(0.5,5,0.5,0))

function Fn.updateCustomCrosshairStyle()
	local th=State.CustomChThick
	local len=State.CustomChSize
	local gap=math.max(3,math.floor(len*0.38))
	local holderSize=(len+gap)*2+10
	Gui.CustomChHolder.Size=UDim2.fromOffset(holderSize,holderSize)
	Gui.CLineTop.Position=UDim2.new(0.5,0,0.5,-gap)
	Gui.CLineBottom.Position=UDim2.new(0.5,0,0.5,gap)
	Gui.CLineLeft.Position=UDim2.new(0.5,-gap,0.5,0)
	Gui.CLineRight.Position=UDim2.new(0.5,gap,0.5,0)
	Gui.CLineTop.Size=UDim2.fromOffset(th,len)
	Gui.CLineBottom.Size=UDim2.fromOffset(th,len)
	Gui.CLineLeft.Size=UDim2.fromOffset(len,th)
	Gui.CLineRight.Size=UDim2.fromOffset(len,th)
	for _,line in ipairs(Gui.CustomChLines) do line.BackgroundColor3=State.CustomChColor end
end
Fn.updateCustomCrosshairStyle()

function Fn.isRivalsCrosshairGui(obj)
	if not obj:IsA("GuiObject") then return false end
	if obj:IsDescendantOf(guiParent) then return false end
	local cur=obj
	while cur and cur~=game do
		local n=cur.Name:lower()
		if n:find("crosshair") or n:find("reticle") or n:find("hitmarker") then
			return true
		end
		cur=cur.Parent
	end
	return false
end

function Fn.setRivalsCrosshairHidden(hide)
	pcall(function()
		local pg=LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then return end
		if hide then
			for _,d in ipairs(pg:GetDescendants()) do
				if d:IsA("GuiObject") and Fn.isRivalsCrosshairGui(d) then
					if Cache.HiddenRivalsCrosshairs[d]==nil then
						Cache.HiddenRivalsCrosshairs[d]=d.Visible
					end
					d.Visible=false
				end
			end
		else
			for obj,wasVis in pairs(Cache.HiddenRivalsCrosshairs) do
				if obj and obj.Parent then
					obj.Visible=wasVis
				end
			end
			table.clear(Cache.HiddenRivalsCrosshairs)
		end
	end)
end

function Fn.applyCustomCrosshair(enabled)
	State.CustomCrosshair=enabled
	Gui.CustomCrosshairGui.Enabled=enabled
	Fn.setRivalsCrosshairHidden(enabled)
	if not enabled then
		Gui.CustomChHolder.Rotation=0
	end
end

-- Lines
if guiParent:FindFirstChild("Litvin_LinesGui") then guiParent.Litvin_LinesGui:Destroy() end
Gui.LinesGui=Instance.new("ScreenGui")
Gui.LinesGui.Name="Litvin_LinesGui"
Gui.LinesGui.IgnoreGuiInset=true
Gui.LinesGui.ResetOnSpawn=false
Gui.LinesGui.DisplayOrder=999997
Gui.LinesGui.Enabled=false
Gui.LinesGui.Parent=guiParent

function Fn.removeLineForPlayer(plr)
	local fr=Cache.PlayerLines[plr]
	if fr then
		pcall(function() fr:Destroy() end)
		Cache.PlayerLines[plr]=nil
	end
end

function Fn.ensureLineForPlayer(plr)
	local fr=Cache.PlayerLines[plr]
	if fr and fr.Parent then return fr end
	fr=Instance.new("Frame")
	fr.Name="LV_Line_"..plr.Name
	fr.AnchorPoint=Vector2.new(0.5,0.5)
	fr.BorderSizePixel=0
	fr.BackgroundColor3=State.LinesColor
	fr.BackgroundTransparency=0.15
	fr.Visible=false
	fr.Parent=Gui.LinesGui
	Cache.PlayerLines[plr]=fr
	return fr
end

function Fn.updatePlayerLines()
	if not State.Lines or Runtime.Unloaded then
		Gui.LinesGui.Enabled=false
		for plr,_ in pairs(Cache.PlayerLines) do Fn.removeLineForPlayer(plr) end
		return
	end
	Gui.LinesGui.Enabled=true
	local cam=workspace.CurrentCamera
	if not cam then return end
	local vp=cam.ViewportSize
	if vp.X<=0 or vp.Y<=0 then return end
	local origin=Vector2.new(vp.X*0.5,vp.Y)

	local myCh=LocalPlayer.Character
	local myRoot=myCh and (myCh:FindFirstChild("HumanoidRootPart") or myCh:FindFirstChild("Head"))
	local refPos=myRoot and myRoot.Position or cam.CFrame.Position
	local maxDist=State.LinesDistance

	for _,plr in ipairs(Players:GetPlayers()) do
		if plr~=LocalPlayer then
			local ch=plr.Character
			local hrp=ch and (ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso") or ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Head"))
			local hum=ch and ch:FindFirstChildOfClass("Humanoid")
			local rawHp=Fn.getRealPlayerHealth(plr,ch,hum)
			local dist=hrp and (hrp.Position-refPos).Magnitude or math.huge
			if not ch or not hrp or rawHp<=0 or dist>maxDist then
				Fn.removeLineForPlayer(plr)
			else
				local sp=cam:WorldToViewportPoint(hrp.Position)
				local target2D
				if sp.Z>0 then
					target2D=Vector2.new(sp.X,sp.Y)
				else
					local invX=vp.X-sp.X
					local invY=vp.Y-sp.Y
					local dir=Vector2.new(invX,invY)-origin
					if dir.Magnitude<0.01 then dir=Vector2.new(0,-1) end
					target2D=origin+dir.Unit*math.max(vp.X,vp.Y)
				end
				local fr=Fn.ensureLineForPlayer(plr)
				local diff=target2D-origin
				local len=diff.Magnitude
				local mid=(origin+target2D)*0.5
				fr.Position=UDim2.fromOffset(mid.X,mid.Y)
				fr.Size=UDim2.fromOffset(len,1.8)
				fr.Rotation=math.deg(math.atan2(diff.Y,diff.X))
				fr.BackgroundColor3=State.LinesColor
				fr.Visible=(len>1)
			end
		end
	end
end

function Fn.bindLocalToolAttack(char)
	for _,cn in ipairs(Cache.LocalToolConns) do pcall(function() cn:Disconnect() end) end
	table.clear(Cache.LocalToolConns)
	if not char then return end
	table.insert(Cache.LocalToolConns,char.DescendantAdded:Connect(function()
		if State.SelfChams then task.defer(Fn.updateSelfChams) end
	end))
	if State.NoFreeze then task.defer(Fn.applyNoFreeze,char) end
	if State.SelfChams then task.defer(Fn.updateSelfChams) end
end
if LocalPlayer.Character then Fn.bindLocalToolAttack(LocalPlayer.Character) end
trackConn(LocalPlayer.CharacterAdded:Connect(Fn.bindLocalToolAttack))

function Fn.bindViewmodelShoot(cam)
	for _,cn in ipairs(Cache.ViewmodelConns) do pcall(function() cn:Disconnect() end) end
	table.clear(Cache.ViewmodelConns)
	if not cam then return end
	local function hookModel(m)
		if not m or not (m:IsA("Model") or m:IsA("Folder")) then return end
		if State.SelfChams then task.defer(Fn.updateSelfChams) end
		table.insert(Cache.ViewmodelConns,m.DescendantAdded:Connect(function()
			if not Runtime.Unloaded and State.SelfChams then task.defer(Fn.updateSelfChams) end
		end))
	end
	for _,c in ipairs(cam:GetChildren()) do hookModel(c) end
	table.insert(Cache.ViewmodelConns,cam.ChildAdded:Connect(hookModel))
end
if workspace.CurrentCamera then Fn.bindViewmodelShoot(workspace.CurrentCamera) end
trackConn(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if workspace.CurrentCamera then Fn.bindViewmodelShoot(workspace.CurrentCamera) end
end))

task.spawn(function()
	local pg=LocalPlayer:WaitForChild("PlayerGui",10)
	if pg and not Runtime.Unloaded then
		trackConn(pg.DescendantAdded:Connect(function(d)
			if Runtime.Unloaded then return end
			if State.CustomCrosshair and d:IsA("GuiObject") and Fn.isRivalsCrosshairGui(d) then
				if Cache.HiddenRivalsCrosshairs[d]==nil then Cache.HiddenRivalsCrosshairs[d]=d.Visible end
				d.Visible=false
			end
		end))
	end
end)

-- Optimization & Visual Controls
local OrigLighting={
	GlobalShadows=Lighting.GlobalShadows,
	FogEnd=Lighting.FogEnd,
	EnvironmentDiffuseScale=Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale=Lighting.EnvironmentSpecularScale,
	Technology=Lighting.Technology
}

function Fn.optimizePart(obj)
	if obj:IsA("BasePart") then obj.CastShadow=false
	elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then obj.Enabled=false end
end

function Fn.applyFpsBoost(enabled)
	State.FpsBoost=enabled
	task.spawn(function()
		pcall(function()
			if enabled then
				OrigLighting.GlobalShadows,OrigLighting.FogEnd,OrigLighting.EnvironmentDiffuseScale,OrigLighting.EnvironmentSpecularScale,OrigLighting.Technology=Lighting.GlobalShadows,Lighting.FogEnd,Lighting.EnvironmentDiffuseScale,Lighting.EnvironmentSpecularScale,Lighting.Technology
				Lighting.GlobalShadows,Lighting.FogEnd,Lighting.EnvironmentDiffuseScale,Lighting.EnvironmentSpecularScale,Lighting.Technology=false,9e9,0,0,Enum.Technology.Compatibility
				for _,v in ipairs(Lighting:GetChildren()) do
					if v:IsA("PostEffect") and v.Enabled then Cache.DisabledPostEffects[v]=true v.Enabled=false end
				end
				local terrain=workspace:FindFirstChildOfClass("Terrain")
				if terrain then terrain.WaterWaveSize,terrain.WaterWaveSpeed,terrain.WaterReflectance,terrain.WaterTransparency=0,0,0,0 end
				if not Runtime.FpsDescConn then
					Runtime.FpsDescConn=trackConn(workspace.DescendantAdded:Connect(function(d) if State.FpsBoost then Fn.optimizePart(d) end end))
				end
				local desc=workspace:GetDescendants()
				for i=1,#desc do
					if not State.FpsBoost or Runtime.Unloaded then break end
					Fn.optimizePart(desc[i])
					if i%250==0 then task.wait() end
				end
			else
				Lighting.GlobalShadows,Lighting.FogEnd,Lighting.EnvironmentDiffuseScale,Lighting.EnvironmentSpecularScale,Lighting.Technology=OrigLighting.GlobalShadows,OrigLighting.FogEnd,OrigLighting.EnvironmentDiffuseScale,OrigLighting.EnvironmentSpecularScale,OrigLighting.Technology
				for v in pairs(Cache.DisabledPostEffects) do if v and v.Parent then v.Enabled=true end end
				table.clear(Cache.DisabledPostEffects)
			end
		end)
	end)
end

function Fn.applyPingOptimization(enabled)
	State.PingOpt=enabled
	if Runtime.PingLoopThread then pcall(task.cancel,Runtime.PingLoopThread) Runtime.PingLoopThread=nil end
	pcall(function() local s=settings() if s and s:FindFirstChild("Network") then s.Network.IncomingReplicationLag=0 end end)
	if enabled then
		Runtime.PingLoopThread=trackThread(function()
			while State.PingOpt and not Runtime.Unloaded do
				pcall(function()
					local s=settings()
					if s and s:FindFirstChild("Network") then s.Network.IncomingReplicationLag=0 end
				end)
				task.wait(1.5)
			end
		end)
	end
end

-- Visuals Tab
UI.ToggleEspBox=UI.TabVisuals:Toggle({Title=L("EspBox"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.EspBox=v
	Fn.updateEspBoxes()
end})
UI.PickerEspBoxColor=UI.TabVisuals:Colorpicker({Title=L("EspBoxColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.EspBoxColor=c
	Fn.updateEspBoxes()
end})
UI.ToggleShowNicknameEsp=UI.TabVisuals:Toggle({Title=L("ShowNicknameEsp"),Value=true,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.ShowNicknameEsp=v
	Fn.updateEspBoxes()
end})
UI.ToggleShowHpEsp=UI.TabVisuals:Toggle({Title=L("ShowHpEsp"),Value=true,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.ShowHpEsp=v
	Fn.updateEspBoxes()
end})
UI.ToggleShowDistanceEsp=UI.TabVisuals:Toggle({Title=L("ShowDistanceEsp"),Value=true,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.ShowDistanceEsp=v
	Fn.updateEspBoxes()
end})
UI.PickerTextEspColor=UI.TabVisuals:Colorpicker({Title=L("TextEspColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.TextEspColor=c
	Fn.updateEspBoxes()
end})
UI.ToggleSelfChams=UI.TabVisuals:Toggle({Title=L("SelfChams"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.SelfChams=v
	Fn.updateSelfChams()
end})
UI.DropSelfChamsStyle=UI.TabVisuals:Dropdown({Title=L("SelfChamsStyle"),Values={"Neon","ForceField","Glass","Ghost"},Value="Neon",Callback=function(v)
	if Runtime.isLoadingConfig then return end
	local val=unwrapOption(v)
	if val and SelfChamsStyles[val] then
		State.SelfChamsStyle=val
		Fn.updateSelfChams()
	end
end})
UI.PickerSelfChamsColor=UI.TabVisuals:Colorpicker({Title=L("SelfChamsColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.SelfChamsColor=c
	Fn.updateSelfChams()
end})
UI.ToggleXrayBases=UI.TabVisuals:Toggle({Title=L("XrayBases"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyXrayBases(v)
end})
UI.ToggleNoBuffEffects=UI.TabVisuals:Toggle({Title=L("NoBuffEffects"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyNoBuffEffects(v)
end})
UI.ToggleNoBuffSounds=UI.TabVisuals:Toggle({Title=L("NoBuffSounds"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyNoBuffSounds(v)
end})
UI.ToggleLandingCircle=UI.TabVisuals:Toggle({Title=L("LandingCircle"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.LandingCircle=v
end})
UI.PickerLandingCircleColor=UI.TabVisuals:Colorpicker({Title=L("LandingCircleColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.LandingCircleColor=c
end})
UI.ToggleLines=UI.TabVisuals:Toggle({Title=L("Lines"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.Lines=v
	Fn.updatePlayerLines()
end})
UI.PickerLinesColor=UI.TabVisuals:Colorpicker({Title=L("LinesColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.LinesColor=c
	Fn.updatePlayerLines()
end})
UI.SliderLinesDistance=UI.TabVisuals:Slider({Title=L("LinesDistance"),Step=1,Value={Min=50,Max=200,Default=100},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.LinesDistance=math.clamp(math.floor((tonumber(v) or 100)+0.5),50,200)
	Fn.updatePlayerLines()
end})
UI.SliderTimeOfDay=UI.TabVisuals:Slider({Title=L("TimeOfDay"),Step=1,Value={Min=0,Max=24,Default=State.TimeOfDay},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	local val=math.clamp(math.floor((tonumber(v) or 14)+0.5),0,24)
	State.TimeOfDay=val
	Runtime.timeChangedByUser=true
	Lighting.ClockTime=val
end})
UI.ToggleFpsBoost=UI.TabVisuals:Toggle({Title=L("FpsBoost"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyFpsBoost(v)
end})
UI.TogglePingOpt=UI.TabVisuals:Toggle({Title=L("PingOpt"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyPingOptimization(v)
end})

-- Misc Tab
UI.ToggleUnlockFps=UI.TabMisc:Toggle({Title=L("UnlockFps"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyUnlockFps(v)
end})
UI.ToggleNoFreeze=UI.TabMisc:Toggle({Title=L("NoFreeze"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.NoFreeze=v
	if v then Fn.applyNoFreeze() end
end})
UI.ToggleAspectRatio=UI.TabMisc:Toggle({Title=L("AspectRatio"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyAspectRatio(v)
end})
UI.SliderAspectRatioValue=UI.TabMisc:Slider({Title=L("AspectRatioValue"),Step=0.05,Value={Min=0.5,Max=1.0,Default=0.75},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.AspectRatioValue=math.clamp(tonumber(v) or 0.75,0.5,1.0)
end})
UI.ToggleCustomCrosshair=UI.TabMisc:Toggle({Title=L("CustomCrosshair"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	Fn.applyCustomCrosshair(v)
end})
UI.ToggleSpinCustomCh=UI.TabMisc:Toggle({Title=L("SpinCustomCrosshair"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.SpinCustomCrosshair=v
	if not v then Gui.CustomChHolder.Rotation=0 end
end})
UI.PickerCustomChColor=UI.TabMisc:Colorpicker({Title=L("CustomChColor"),Default=DEFAULT_WHITE,Callback=function(c)
	if Runtime.isLoadingConfig then return end
	State.CustomChColor=c
	Fn.updateCustomCrosshairStyle()
end})
UI.SliderCustomChSize=UI.TabMisc:Slider({Title=L("CustomChSize"),Step=1,Value={Min=4,Max=40,Default=13},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.CustomChSize=math.clamp(tonumber(v) or 13,4,40)
	Fn.updateCustomCrosshairStyle()
end})
UI.SliderCustomChSpeed=UI.TabMisc:Slider({Title=L("CustomChSpeed"),Step=1,Value={Min=0,Max=30,Default=8},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.CustomChSpeed=math.clamp(tonumber(v) or 8,0,30)
end})
UI.SliderCustomChThick=UI.TabMisc:Slider({Title=L("CustomChThick"),Step=1,Value={Min=1,Max=10,Default=3},Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.CustomChThick=math.clamp(tonumber(v) or 3,1,10)
	Fn.updateCustomCrosshairStyle()
end})

-- Configs & Settings
function Fn.ensureConfigFolder()
	pcall(function()
		if type(isfolder)=="function" and type(makefolder)=="function" and not isfolder(Runtime.ConfigFolder) then
			makefolder(Runtime.ConfigFolder)
		end
	end)
end

function Fn.serializeColor(c) return {math.floor(c.R*255+0.5),math.floor(c.G*255+0.5),math.floor(c.B*255+0.5)} end
function Fn.deserializeColor(t,fb)
	if type(t)=="table" and #t>=3 then
		local r=tonumber(t[1]) or 255
		local g=tonumber(t[2]) or 255
		local b=tonumber(t[3]) or 255
		if r<=1 and g<=1 and b<=1 and (r>0 or g>0 or b>0) then
			return Color3.new(math.clamp(r,0,1),math.clamp(g,0,1),math.clamp(b,0,1))
		end
		return Color3.fromRGB(math.clamp(math.floor(r+0.5),0,255),math.clamp(math.floor(g+0.5),0,255),math.clamp(math.floor(b+0.5),0,255))
	end
	return fb
end

function Fn.getSavedConfigList()
	local names,seen={},{}
	pcall(function()
		if type(listfiles)=="function" and type(isfolder)=="function" and isfolder(Runtime.ConfigFolder) then
			local files=listfiles(Runtime.ConfigFolder)
			if type(files)=="table" then
				for _,f in ipairs(files) do
					local b=tostring(f):match("([^/\\]+)%.json$")
					if b and not seen[b] then seen[b]=true table.insert(names,b) end
				end
			end
		end
	end)
	for k in pairs(Cache.MemoryConfigs) do if not seen[k] then seen[k]=true table.insert(names,k) end end
	if #names==0 then table.insert(names,"default") end
	return names
end

function Fn.setUiElementValue(elem,val)
	if not elem then return end
	pcall(function()
		if typeof(val)=="Color3" then
			if type(elem.SetColor)=="function" then
				elem:SetColor(val)
			elseif type(elem.SetValue)=="function" then
				elem:SetValue(val)
			elseif type(elem.Set)=="function" then
				elem:Set(val)
			elseif type(elem.Update)=="function" then
				elem:Update(val)
			end
		else
			if type(elem.Set)=="function" then
				elem:Set(val)
			elseif type(elem.SetValue)=="function" then
				elem:SetValue(val)
			elseif type(elem.Select)=="function" then
				elem:Select(val)
			elseif type(elem.Update)=="function" then
				elem:Update(val)
			end
		end
	end)
end

function Fn.refreshConfigDropdown()
	if UI.DropConfigs and type(UI.DropConfigs.Refresh)=="function" then
		local prevLoading=Runtime.isLoadingConfig
		Runtime.isLoadingConfig=true
		pcall(function()
			local list=Fn.getSavedConfigList()
			UI.DropConfigs:Refresh(list)
			local found=false
			for _,n in ipairs(list) do if n==Runtime.SelectedConfigName then found=true break end end
			if not found and list[1] then Runtime.SelectedConfigName=list[1] end
		end)
		Runtime.isLoadingConfig=prevLoading
	end
end

function Fn.saveConfigByName(name)
	if not name or name=="" then name="default" end
	Fn.syncOpenBtnPosToState()
	local payload={}
	for k,v in pairs(State) do
		if typeof(v)=="Color3" then
			payload[k]=Fn.serializeColor(v)
		elseif type(v)=="table" then
			local copy={}
			for i,item in ipairs(v) do copy[i]=item end
			payload[k]=copy
		else
			payload[k]=v
		end
	end
	local okEnc,encoded=pcall(function() return HttpService:JSONEncode(payload) end)
	if not okEnc then return end
	Cache.MemoryConfigs[name]=encoded
	Runtime.SelectedConfigName=name
	task.spawn(function()
		Fn.ensureConfigFolder()
		pcall(function()
			if type(writefile)=="function" then writefile(Runtime.ConfigFolder.."/"..name..".json",encoded) end
		end)
		Fn.refreshConfigDropdown()
	end)
end

function Fn.applyLanguageToUi()
	Fn.updateMainParagraphs()
	pcall(function() UI.TabMain:SetTitle(L("Main")) end)
	pcall(function() UI.TabCombat:SetTitle(L("Combat")) end)
	pcall(function() UI.TabVisuals:SetTitle(L("Visuals")) end)
	pcall(function() UI.TabMisc:SetTitle(L("Misc")) end)
	pcall(function() UI.TabSettings:SetTitle(L("Settings")) end)
	pcall(function() UI.ToggleSilentAim:SetTitle(L("SilentAim")) end)
	pcall(function() UI.ToggleShowCircle:SetTitle(L("ShowCircle")) end)
	pcall(function() UI.SliderCircleSize:SetTitle(L("CircleRadius")) end)
	pcall(function() UI.PickerCircleColor:SetTitle(L("CircleColor")) end)
	pcall(function() UI.ToggleEspBox:SetTitle(L("EspBox")) end)
	pcall(function() UI.PickerEspBoxColor:SetTitle(L("EspBoxColor")) end)
	pcall(function() UI.ToggleShowNicknameEsp:SetTitle(L("ShowNicknameEsp")) end)
	pcall(function() UI.ToggleShowHpEsp:SetTitle(L("ShowHpEsp")) end)
	pcall(function() UI.ToggleShowDistanceEsp:SetTitle(L("ShowDistanceEsp")) end)
	pcall(function() UI.PickerTextEspColor:SetTitle(L("TextEspColor")) end)
	pcall(function() UI.ToggleSelfChams:SetTitle(L("SelfChams")) end)
	pcall(function() UI.DropSelfChamsStyle:SetTitle(L("SelfChamsStyle")) end)
	pcall(function() UI.PickerSelfChamsColor:SetTitle(L("SelfChamsColor")) end)
	pcall(function() UI.ToggleXrayBases:SetTitle(L("XrayBases")) end)
	pcall(function() UI.ToggleNoBuffEffects:SetTitle(L("NoBuffEffects")) end)
	pcall(function() UI.ToggleNoBuffSounds:SetTitle(L("NoBuffSounds")) end)
	pcall(function() UI.ToggleLandingCircle:SetTitle(L("LandingCircle")) end)
	pcall(function() UI.PickerLandingCircleColor:SetTitle(L("LandingCircleColor")) end)
	pcall(function() UI.ToggleLines:SetTitle(L("Lines")) end)
	pcall(function() UI.PickerLinesColor:SetTitle(L("LinesColor")) end)
	pcall(function() UI.SliderLinesDistance:SetTitle(L("LinesDistance")) end)
	pcall(function() UI.SliderTimeOfDay:SetTitle(L("TimeOfDay")) end)
	pcall(function() UI.ToggleFpsBoost:SetTitle(L("FpsBoost")) end)
	pcall(function() UI.TogglePingOpt:SetTitle(L("PingOpt")) end)
	pcall(function() UI.ToggleUnlockFps:SetTitle(L("UnlockFps")) end)
	pcall(function() UI.ToggleNoFreeze:SetTitle(L("NoFreeze")) end)
	pcall(function() UI.ToggleAspectRatio:SetTitle(L("AspectRatio")) end)
	pcall(function() UI.SliderAspectRatioValue:SetTitle(L("AspectRatioValue")) end)
	pcall(function() UI.ToggleCustomCrosshair:SetTitle(L("CustomCrosshair")) end)
	pcall(function() UI.ToggleSpinCustomCh:SetTitle(L("SpinCustomCrosshair")) end)
	pcall(function() UI.PickerCustomChColor:SetTitle(L("CustomChColor")) end)
	pcall(function() UI.SliderCustomChSize:SetTitle(L("CustomChSize")) end)
	pcall(function() UI.SliderCustomChSpeed:SetTitle(L("CustomChSpeed")) end)
	pcall(function() UI.SliderCustomChThick:SetTitle(L("CustomChThick")) end)
	pcall(function() UI.DropLanguage:SetTitle(L("LangTitle")) end)
	pcall(function() UI.PickerThemeColor:SetTitle(L("ThemeColor")) end)
	pcall(function() UI.TogglePinOpenBtn:SetTitle(L("PinOpenBtn")) end)
	pcall(function() UI.BtnLeave:SetTitle(L("Leave")) end)
	pcall(function() UI.BtnRejoin:SetTitle(L("Rejoin")) end)
	pcall(function() UI.BtnRespawn:SetTitle(L("Respawn")) end)
	pcall(function() UI.InputCfg:SetTitle(L("ConfigName")) end)
	pcall(function() UI.DropConfigs:SetTitle(L("SelectConfig")) end)
	pcall(function() UI.BtnSaveCfg:SetTitle(L("SaveCfg")) end)
	pcall(function() UI.BtnLoadCfg:SetTitle(L("LoadCfg")) end)
	pcall(function() UI.BtnDeleteCfg:SetTitle(L("DeleteCfg")) end)
	pcall(function() UI.BtnUnload:SetTitle(L("Unload")) end)
end

function Fn.loadConfigByName(name)
	if Runtime.isLoadingConfig or Runtime.Unloaded then return end
	name=(name and name~="") and name or Runtime.SelectedConfigName
	if not name or name=="" then return end
	Runtime.SelectedConfigName=name
	Runtime.isLoadingConfig=true
	task.spawn(function()
		if (tick()-Runtime.ScriptStartTick)<0.2 then
			task.wait(0.2)
		end
		local okAll,errAll=pcall(function()
			local raw=Cache.MemoryConfigs[name]
			if not raw then
				pcall(function()
					if type(readfile)=="function" and type(isfile)=="function" then
						local p=Runtime.ConfigFolder.."/"..name..".json"
						if isfile(p) then raw=readfile(p) end
					end
				end)
			end
			if type(raw)~="string" or raw=="" then return end
			local ok,data=pcall(function() return HttpService:JSONDecode(raw) end)
			if not ok or type(data)~="table" then return end

			local circCol=Fn.deserializeColor(data.CircleColor,DEFAULT_WHITE)
			local espCol=Fn.deserializeColor(data.EspBoxColor,DEFAULT_WHITE)
			local txtEspCol=Fn.deserializeColor(data.TextEspColor,DEFAULT_WHITE)
			local scCol=Fn.deserializeColor(data.SelfChamsColor,DEFAULT_WHITE)
			local lcCol=Fn.deserializeColor(data.LandingCircleColor,DEFAULT_WHITE)
			local lnCol=Fn.deserializeColor(data.LinesColor,DEFAULT_WHITE)
			local custChCol=Fn.deserializeColor(data.CustomChColor,DEFAULT_WHITE)
			local thmCol=Fn.deserializeColor(data.ThemeColor,DEFAULT_WHITE)

			State.ShowCircle=(data.ShowCircle==true)
			Gui.CircleGui.Enabled=State.ShowCircle
			State.CircleRadius=math.clamp(tonumber(data.CircleRadius) or 100,20,400)
			State.CircleColor=circCol
			Fn.updateCircleVisual()
			local newSA=(data.SilentAim==true)
			if State.SilentAim~=newSA then Fn.toggleAimbot(newSA) end

			State.EspBoxColor=espCol
			State.TextEspColor=txtEspCol
			State.ShowNicknameEsp=(data.ShowNicknameEsp==nil) and true or (data.ShowNicknameEsp==true)
			State.ShowHpEsp=(data.ShowHpEsp==nil) and true or (data.ShowHpEsp==true)
			State.ShowDistanceEsp=(data.ShowDistanceEsp==nil) and true or (data.ShowDistanceEsp==true)
			State.EspBox=(data.EspBox==true)
			Fn.updateEspBoxes()

			State.SelfChamsColor=scCol
			State.SelfChamsStyle=SelfChamsStyles[data.SelfChamsStyle] and data.SelfChamsStyle or "Neon"
			State.SelfChams=(data.SelfChams==true)
			Fn.updateSelfChams()

			Fn.applyXrayBases(data.XrayBases==true)
			Fn.applyNoBuffEffects(data.NoBuffEffects==true)
			Fn.applyNoBuffSounds(data.NoBuffSounds==true)

			State.LandingCircleColor=lcCol
			State.LandingCircle=(data.LandingCircle==true)

			State.LinesColor=lnCol
			State.LinesDistance=math.clamp(math.floor((tonumber(data.LinesDistance) or 100)+0.5),50,200)
			State.Lines=(data.Lines==true)
			Fn.updatePlayerLines()

			if data.TimeOfDay~=nil then
				State.TimeOfDay=math.clamp(math.floor((tonumber(data.TimeOfDay) or State.TimeOfDay)+0.5),0,24)
				Runtime.timeChangedByUser=true
				Lighting.ClockTime=State.TimeOfDay
			end

			Fn.applyUnlockFps(data.UnlockFps==true)
			State.NoFreeze=(data.NoFreeze==true)
			if State.NoFreeze then Fn.applyNoFreeze() end
			State.AspectRatioValue=math.clamp(tonumber(data.AspectRatioValue) or 0.75,0.5,1.0)
			Fn.applyAspectRatio(data.AspectRatio==true)

			State.CustomChColor=custChCol
			State.CustomChSize=math.clamp(tonumber(data.CustomChSize) or 13,4,40)
			State.CustomChSpeed=math.clamp(tonumber(data.CustomChSpeed) or 8,0,30)
			State.CustomChThick=math.clamp(tonumber(data.CustomChThick) or 3,1,10)
			State.SpinCustomCrosshair=(data.SpinCustomCrosshair==true)
			Fn.updateCustomCrosshairStyle()
			Fn.applyCustomCrosshair(data.CustomCrosshair==true)

			State.PinOpenBtn=(data.PinOpenBtn==true)
			if type(data.OpenBtnPos)=="table" and #data.OpenBtnPos>=4 then
				State.OpenBtnPos={
					tonumber(data.OpenBtnPos[1]) or DEFAULT_BTN_COORDS[1],
					tonumber(data.OpenBtnPos[2]) or DEFAULT_BTN_COORDS[2],
					tonumber(data.OpenBtnPos[3]) or DEFAULT_BTN_COORDS[3],
					tonumber(data.OpenBtnPos[4]) or DEFAULT_BTN_COORDS[4]
				}
				Fn.applyOpenBtnPosFromState()
			end

			local newFB=(data.FpsBoost==true)
			if State.FpsBoost~=newFB then Fn.applyFpsBoost(newFB) end
			local newPO=(data.PingOpt==true)
			if State.PingOpt~=newPO then Fn.applyPingOptimization(newPO) end

			if type(data.Language)=="string" and Languages[data.Language] then
				State.Language=data.Language
				Fn.applyLanguageToUi()
			end

			Fn.setUiElementValue(UI.ToggleSilentAim,State.SilentAim)
			Fn.setUiElementValue(UI.ToggleShowCircle,State.ShowCircle)
			Fn.setUiElementValue(UI.SliderCircleSize,State.CircleRadius)
			Fn.setUiElementValue(UI.PickerCircleColor,State.CircleColor)
			task.wait()

			Fn.setUiElementValue(UI.ToggleEspBox,State.EspBox)
			Fn.setUiElementValue(UI.PickerEspBoxColor,State.EspBoxColor)
			Fn.setUiElementValue(UI.ToggleShowNicknameEsp,State.ShowNicknameEsp)
			Fn.setUiElementValue(UI.ToggleShowHpEsp,State.ShowHpEsp)
			Fn.setUiElementValue(UI.ToggleShowDistanceEsp,State.ShowDistanceEsp)
			Fn.setUiElementValue(UI.PickerTextEspColor,State.TextEspColor)
			Fn.setUiElementValue(UI.ToggleSelfChams,State.SelfChams)
			Fn.setUiElementValue(UI.DropSelfChamsStyle,State.SelfChamsStyle)
			Fn.setUiElementValue(UI.PickerSelfChamsColor,State.SelfChColor)
			Fn.setUiElementValue(UI.ToggleXrayBases,State.XrayBases)
			Fn.setUiElementValue(UI.ToggleNoBuffEffects,State.NoBuffEffects)
			Fn.setUiElementValue(UI.ToggleNoBuffSounds,State.NoBuffSounds)
			Fn.setUiElementValue(UI.ToggleLandingCircle,State.LandingCircle)
			Fn.setUiElementValue(UI.PickerLandingCircleColor,State.LandingCircleColor)
			Fn.setUiElementValue(UI.ToggleLines,State.Lines)
			Fn.setUiElementValue(UI.PickerLinesColor,State.LinesColor)
			Fn.setUiElementValue(UI.SliderLinesDistance,State.LinesDistance)
			Fn.setUiElementValue(UI.SliderTimeOfDay,State.TimeOfDay)
			Fn.setUiElementValue(UI.ToggleFpsBoost,State.FpsBoost)
			Fn.setUiElementValue(UI.TogglePingOpt,State.PingOpt)
			task.wait()

			Fn.setUiElementValue(UI.ToggleUnlockFps,State.UnlockFps)
			Fn.setUiElementValue(UI.ToggleNoFreeze,State.NoFreeze)
			Fn.setUiElementValue(UI.ToggleAspectRatio,State.AspectRatio)
			Fn.setUiElementValue(UI.SliderAspectRatioValue,State.AspectRatioValue)
			Fn.setUiElementValue(UI.ToggleCustomCrosshair,State.CustomCrosshair)
			Fn.setUiElementValue(UI.ToggleSpinCustomCh,State.SpinCustomCrosshair)
			Fn.setUiElementValue(UI.PickerCustomChColor,State.CustomChColor)
			Fn.setUiElementValue(UI.SliderCustomChSize,State.CustomChSize)
			Fn.setUiElementValue(UI.SliderCustomChSpeed,State.CustomChSpeed)
			Fn.setUiElementValue(UI.SliderCustomChThick,State.CustomChThick)
			Fn.setUiElementValue(UI.TogglePinOpenBtn,State.PinOpenBtn)
			Fn.setUiElementValue(UI.DropLanguage,State.Language)
			task.wait()

			if not Fn.colorsEqual(State.ThemeColor,thmCol) then
				Fn.applyWindTheme(thmCol)
			end
			Fn.setUiElementValue(UI.PickerThemeColor,thmCol)
		end)
		Runtime.isLoadingConfig=false
		if not okAll and errAll then
			warn("[Litvin] Config load error:",errAll)
		end
	end)
end

function Fn.deleteConfigByName(name)
	if not name or name=="" then return end
	Cache.MemoryConfigs[name]=nil
	pcall(function()
		if type(delfile)=="function" and type(isfile)=="function" then
			local p=Runtime.ConfigFolder.."/"..name..".json"
			if isfile(p) then delfile(p) end
		end
	end)
	Fn.refreshConfigDropdown()
end

UI.DropLanguage=UI.TabSettings:Dropdown({Title=L("LangTitle"),Values={"English","Русский","العربية","中文","한국어"},Value="English",Callback=function(v)
	if Runtime.isLoadingConfig then return end
	local val=unwrapOption(v)
	if val and Languages[val] then
		State.Language=val
		Fn.applyLanguageToUi()
	end
end})
UI.PickerThemeColor=UI.TabSettings:Colorpicker({Title=L("ThemeColor"),Default=DEFAULT_WHITE,Callback=function(c) if not Runtime.isLoadingConfig then Fn.applyWindTheme(c) end end})
UI.TogglePinOpenBtn=UI.TabSettings:Toggle({Title=L("PinOpenBtn"),Value=false,Callback=function(v)
	if Runtime.isLoadingConfig then return end
	State.PinOpenBtn=v
end})
UI.BtnLeave=UI.TabSettings:Button({Title=L("Leave"),Callback=function()
	local ok=pcall(function()
		game:Shutdown()
	end)
	if not ok then
		pcall(function() LocalPlayer:Kick("Left game") end)
	end
end})
UI.BtnRejoin=UI.TabSettings:Button({Title=L("Rejoin"),Callback=function()
	task.spawn(function()
		if #Players:GetPlayers()<=1 then
			pcall(function() LocalPlayer:Kick("\nRejoining...") end)
			task.wait(0.25)
			pcall(function() TeleportService:Teleport(game.PlaceId,LocalPlayer) end)
		else
			local ok=pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId,game.JobId,LocalPlayer)
			end)
			if not ok then
				pcall(function() TeleportService:Teleport(game.PlaceId,LocalPlayer) end)
			end
		end
	end)
end})
UI.BtnRespawn=UI.TabSettings:Button({Title=L("Respawn"),Callback=function()
	pcall(function()
		local ch=LocalPlayer.Character
		local hum=ch and ch:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health=0
			hum:ChangeState(Enum.HumanoidStateType.Dead)
		end
	end)
end})
UI.InputCfg=UI.TabSettings:Input({Title=L("ConfigName"),Placeholder="default",Callback=function(txt) if txt and txt~="" then Runtime.InputConfigName=txt end end})
UI.DropConfigs=UI.TabSettings:Dropdown({Title=L("SelectConfig"),Values=Fn.getSavedConfigList(),Value=Fn.getSavedConfigList()[1] or "default",Callback=function(v)
	local val=unwrapOption(v)
	if val then Runtime.SelectedConfigName=val end
end})
UI.BtnSaveCfg=UI.TabSettings:Button({Title=L("SaveCfg"),Callback=function() Fn.saveConfigByName(Runtime.InputConfigName) end})
UI.BtnLoadCfg=UI.TabSettings:Button({Title=L("LoadCfg"),Callback=function() Fn.loadConfigByName(Runtime.SelectedConfigName) end})
UI.BtnDeleteCfg=UI.TabSettings:Button({Title=L("DeleteCfg"),Callback=function() Fn.deleteConfigByName(Runtime.SelectedConfigName) end})

function Fn.unloadScript()
	if Runtime.Unloaded then return end
	Runtime.Unloaded=true
	Runtime.XrayScanToken=Runtime.XrayScanToken+1
	State.SilentAim,State.ShowCircle,State.EspBox,State.SelfChams,State.XrayBases,State.NoBuffEffects,State.NoBuffSounds,State.LandingCircle,State.Lines,State.UnlockFps,State.NoFreeze,State.AspectRatio,State.CustomCrosshair,State.SpinCustomCrosshair=false,false,false,false,false,false,false,false,false,false,false,false,false,false
	if Runtime.aimbotThread then pcall(task.cancel,Runtime.aimbotThread) Runtime.aimbotThread=nil end
	for _,c in ipairs(Cache.Connections) do pcall(function() c:Disconnect() end) end
	table.clear(Cache.Connections)
	for _,cn in ipairs(Cache.LocalToolConns) do pcall(function() cn:Disconnect() end) end
	table.clear(Cache.LocalToolConns)
	for _,cn in ipairs(Cache.ViewmodelConns) do pcall(function() cn:Disconnect() end) end
	table.clear(Cache.ViewmodelConns)
	for _,t in ipairs(Cache.Threads) do pcall(task.cancel,t) end
	table.clear(Cache.Threads)
	for _,plr in ipairs(Players:GetPlayers()) do
		Fn.removeEspBoxForPlayer(plr)
		Fn.removeLineForPlayer(plr)
	end
	Fn.clearSelfChams()
	Fn.restoreAllXrayBaseParts()
	Fn.applyNoBuffEffects(false)
	Fn.applyNoBuffSounds(false)
	Fn.applyUnlockFps(false)
	Fn.applyAspectRatio(false)
	pcall(function()
		local hum=LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.AutoRotate=true
		end
	end)
	if State.FpsBoost then Fn.applyFpsBoost(false) end
	if State.PingOpt then Fn.applyPingOptimization(false) end
	Fn.setRivalsCrosshairHidden(false)
	if Runtime.timeChangedByUser then pcall(function() Lighting.ClockTime=InitialClockTime end) end
	for _,g in ipairs({Gui.CircleGui,Gui.EspBoxGui,Gui.LinesGui,Gui.CustomCrosshairGui,ToggleScreenGui}) do
		pcall(function() if g and g.Parent then g:Destroy() end end)
	end
	pcall(function() Window:Destroy() end)
end

UI.BtnUnload=UI.TabSettings:Button({Title=L("Unload"),Callback=Fn.unloadScript})

trackConn(Players.PlayerRemoving:Connect(function(plr)
	Fn.removeEspBoxForPlayer(plr)
	Fn.removeLineForPlayer(plr)
end))

local RenderState={customChAngle=0,lastSpecScanClock=0,wasAirborne=false}
trackConn(RunService.RenderStepped:Connect(function(rawDt)
	if Runtime.Unloaded then return end
	local dt=math.min(rawDt,0.05)

	Runtime.frameCounter=Runtime.frameCounter+1
	local now=tick()
	if (now-Runtime.lastFpsClock)>=0.5 then
		Runtime.currentFps=math.floor(Runtime.frameCounter/(now-Runtime.lastFpsClock)+0.5)
		Runtime.frameCounter=0
		Runtime.lastFpsClock=now
	end

	if State.CustomCrosshair then
		if State.SpinCustomCrosshair and State.CustomChSpeed>0 then
			RenderState.customChAngle=(RenderState.customChAngle+(dt*State.CustomChSpeed*45))%360
			Gui.CustomChHolder.Rotation=RenderState.customChAngle
		else
			RenderState.customChAngle=0
			Gui.CustomChHolder.Rotation=0
		end
	else
		RenderState.customChAngle=0
		Gui.CustomChHolder.Rotation=0
	end

	Fn.updateEspBoxes()
	Fn.updatePlayerLines()

	if (now-RenderState.lastSpecScanClock)>=0.25 then
		RenderState.lastSpecScanClock=now
		if State.SelfChams then Fn.updateSelfChams() end
	end
end))

trackConn(RunService.Heartbeat:Connect(function()
	if Runtime.Unloaded then return end

	if Runtime.timeChangedByUser and Lighting.ClockTime~=State.TimeOfDay then
		Lighting.ClockTime=State.TimeOfDay
	end

	local ch=LocalPlayer.Character
	if not ch then RenderState.wasAirborne=false return end
	local hrp=ch:FindFirstChild("HumanoidRootPart")
	local hum=ch:FindFirstChildOfClass("Humanoid")

	if State.NoFreeze then
		Fn.applyNoFreeze(ch)
	end

	if hum and hrp and hum.Health>0 then
		local inAir=(hum.FloorMaterial==Enum.Material.Air)
		if inAir then
			RenderState.wasAirborne=true
		elseif RenderState.wasAirborne then
			RenderState.wasAirborne=false
			if State.LandingCircle then
				Fn.spawnLandingCircle(hrp.Position)
			end
		end
	else
		RenderState.wasAirborne=false
	end
end))
