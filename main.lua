--[[
  夜航 · 钻探合集  v2.1
  一条链接启动：飞行 / 吸废料 / 一键开箱 / 挂机杀怪 / 挂机刷核心 / 通用脚本
  用法：把一个 raw 直链丢进注入器执行即可
]]

local RAW_BASE = "https://raw.githubusercontent.com/JI287/dsh-drill/main/"

local SELF_URL = RAW_BASE .. "main.lua"

-- 模块地址表（换成别的托管时只改这里）
local JSD = "https://cdn.jsdelivr.net/gh/JI287/dsh-drill@main/modules/"

local MODULE_URLS = {
	["kill.lua"] = { RAW_BASE .. "modules/kill.lua", JSD .. "kill.lua" },
	["auto.lua"] = { RAW_BASE .. "modules/auto.lua", JSD .. "auto.lua" },
	["general.lua"] = { RAW_BASE .. "modules/general.lua", JSD .. "general.lua" },
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LP = Players.LocalPlayer

-- ===== 状态 =====
local state = {
	fly = false,
	speed = 55,
	scrap = false,
	rangeIdx = 1,
	opening = false,
	walk = false,
	jump = false,
	loaded = {},
	scrapCount = 0,
	recent = {},
	scanInfo = "",
	looseMode = false,
	samples = {},
	moduleLog = {},
	movedCount = 0,
	pickedCount = 0,
}

-- 吸废料范围档位：全图优先，往下收
local RANGES = { 1e9, 20000, 5000, 1000, 500, 200, 100 }
local RANGE_LABEL = { "全图", "2万", "5000", "1000", "500", "200", "100" }

-- ===== 颜色 =====
local C = {
	bg = Color3.fromRGB(18, 20, 26),
	bar = Color3.fromRGB(28, 32, 42),
	line = Color3.fromRGB(60, 80, 96),
	txt = Color3.fromRGB(232, 240, 245),
	sub = Color3.fromRGB(150, 165, 178),
	acc = Color3.fromRGB(64, 224, 200),
	off = Color3.fromRGB(46, 50, 60),
	on = Color3.fromRGB(38, 110, 96),
	danger = Color3.fromRGB(150, 55, 62),
}

-- ===== 容器 =====
local function getContainer()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		return hui
	end
	local ok2, cg = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok2 and cg then
		return cg
	end
	return LP:WaitForChild("PlayerGui")
end

local holder = getContainer()
local old = holder:FindFirstChild("NightDrillPanel")
if old then
	old:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "NightDrillPanel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 9999
gui.Parent = holder

-- ===== 组件工具 =====
local function logToClip(text)
	table.insert(state.moduleLog, string.format("%.0fs %s", os.clock() % 10000, text))
	while #state.moduleLog > 20 do
		table.remove(state.moduleLog, 1)
	end
	pcall(function()
		setclipboard(text)
	end)
end

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = o
	return c
end

local function stroke(o, color, w)
	local s = Instance.new("UIStroke")
	s.Color = color or C.line
	s.Thickness = w or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = o
	return s
end

local function label(parent, text, size, pos, color, font, align)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextSize = size or 13
	t.Font = font or Enum.Font.GothamMedium
	t.TextColor3 = color or C.txt
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Size = UDim2.new(0, 100, 0, 20)
	if pos then
		t.Position = pos
	end
	t.Parent = parent
	return t
end

-- ===== 主面板 =====
local panel = Instance.new("Frame")
panel.Name = "main"
panel.Size = UDim2.new(0, 340, 0, 500)
panel.Position = UDim2.new(0, 14, 0, 90)
panel.BackgroundColor3 = C.bg
panel.BackgroundTransparency = 0.04
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = gui
corner(panel, 12)
stroke(panel, C.line, 1)

local top = Instance.new("Frame")
top.Name = "top"
top.Size = UDim2.new(1, -12, 0, 30)
top.Position = UDim2.new(0, 6, 0, 6)
top.BackgroundColor3 = C.bar
top.BorderSizePixel = 0
top.Parent = panel
corner(top, 8)

local title = label(top, "夜航 · 钻探 v2.1", 13, UDim2.new(0, 10, 0, 0), C.txt, Enum.Font.GothamBold)
title.Size = UDim2.new(1, -90, 1, 0)

local function topBtn(text, x, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 26, 0, 20)
	b.Position = UDim2.new(1, x, 0, 5)
	b.BackgroundColor3 = color or C.off
	b.Text = text
	b.TextSize = 14
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = C.txt
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	b.Parent = top
	corner(b, 6)
	return b
end

local foldBtn = topBtn("－", -58)
local closeBtn = topBtn("×", -29, C.danger)

-- 滚动内容区
local scroll = Instance.new("ScrollingFrame")
scroll.Name = "body"
scroll.Size = UDim2.new(1, -12, 1, -48)
scroll.Position = UDim2.new(0, 6, 0, 42)
scroll.BackgroundTransparency = 1
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 2
scroll.ScrollBarImageColor3 = C.line
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = panel

local bodyList = Instance.new("Frame")
bodyList.Size = UDim2.new(1, -4, 0, 0)
bodyList.AutomaticSize = Enum.AutomaticSize.Y
bodyList.BackgroundTransparency = 1
bodyList.Parent = scroll

local order = 0
local function nextOrder()
	order = order + 1
	return order
end

local function section(text)
	local l = label(bodyList, text, 11, nil, C.acc, Enum.Font.GothamBold)
	l.Size = UDim2.new(1, 0, 0, 22)
	l.Text = "  " .. text
	order = order + 1
	l.LayoutOrder = order
	return l
end

local lay = Instance.new("UIListLayout")
lay.Padding = UDim.new(0, 4)
lay.SortOrder = Enum.SortOrder.LayoutOrder
lay.Parent = bodyList

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 2)
pad.PaddingLeft = UDim.new(0, 2)
pad.PaddingRight = UDim.new(0, 2)
pad.Parent = bodyList

-- 开关行
local function switchRow(text, init, onChange)
	order = order + 1
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundColor3 = C.bar
	row.BackgroundTransparency = 0.35
	row.BorderSizePixel = 0
	row.LayoutOrder = order
	row.Parent = bodyList
	corner(row, 8)

	local t = label(row, text, 12, UDim2.new(0, 10, 0, 0), C.txt)
	t.Size = UDim2.new(1, -80, 1, 0)

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 54, 0, 20)
	btn.Position = UDim2.new(1, -62, 0, 5)
	btn.BackgroundColor3 = init and C.on or C.off
	btn.Text = init and "开启" or "关闭"
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = init and C.acc or C.sub
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = true
	btn.Parent = row
	corner(btn, 6)

	local enabled = init

	local function paint()
		btn.BackgroundColor3 = enabled and C.on or C.off
		btn.TextColor3 = enabled and C.acc or C.sub
		btn.Text = enabled and "开启" or "关闭"
	end

	btn.MouseButton1Click:Connect(function()
		enabled = not enabled
		paint()
		local ok, err = pcall(onChange, enabled)
		if not ok then
			warn("[夜航] " .. tostring(err))
		end
	end)

	return row, function(v)
		enabled = v
		paint()
	end
end

-- 步进行（标签 + 数值 + 两个按钮）
local function stepRow(text, valueText, onMinus, onPlus)
	order = order + 1
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundColor3 = C.bar
	row.BackgroundTransparency = 0.55
	row.BorderSizePixel = 0
	row.LayoutOrder = order
	row.Parent = bodyList
	corner(row, 8)

	local t = label(row, text, 11, UDim2.new(0, 10, 0, 0), C.sub)
	t.Size = UDim2.new(0, 70, 1, 0)

	local val = label(row, valueText, 12, UDim2.new(0, 78, 0, 0), C.acc, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
	val.Size = UDim2.new(1, -170, 1, 0)

	local function mini(txt, x, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, 38, 0, 20)
		b.Position = UDim2.new(1, x, 0, 4)
		b.BackgroundColor3 = C.off
		b.Text = txt
		b.TextSize = 13
		b.Font = Enum.Font.GothamBold
		b.TextColor3 = C.txt
		b.BorderSizePixel = 0
		b.Parent = row
		corner(b, 6)
		b.MouseButton1Click:Connect(function()
			pcall(cb)
		end)
		return b
	end

	mini("－", -88, onMinus)
	mini("＋", -44, onPlus)

	return function(v)
		val.Text = tostring(v)
	end
end

-- 动作行
local function actionRow(text, onPress)
	order = order + 1
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 30)
	b.BackgroundColor3 = C.off
	b.Text = text
	b.TextSize = 12
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = C.txt
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.LayoutOrder = order
	b.Parent = bodyList
	corner(b, 8)
	b.MouseButton1Click:Connect(function()
		logToClip("点击：" .. tostring(b.Text))
		task.spawn(function()
			local ok, err = pcall(onPress)
			if not ok then
				warn("[夜航] " .. tostring(err))
			end
		end)
	end)
	return b
end

-- ===== 飞行 =====
local fly = {
	bv = nil,
	bg = nil,
	conn = nil,
	humanoid = nil,
	char = nil,
	oldPlatform = nil,
	oldRotate = nil,
}

local function flySpeed()
	return math.floor(state.speed * 4)
end

local function stopFly()
	if fly.conn then
		pcall(function()
			fly.conn:Disconnect()
		end)
	end
	if fly.bv then
		pcall(function()
			fly.bv:Destroy()
		end)
	end
	if fly.bg then
		pcall(function()
			fly.bg:Destroy()
		end)
	end
	fly.bv, fly.bg, fly.conn = nil, nil, nil
	if fly.humanoid and fly.humanoid.Parent then
		pcall(function()
			fly.humanoid.PlatformStand = fly.oldPlatform == true
			fly.humanoid.AutoRotate = fly.oldRotate ~= false
		end)
	end
	fly.humanoid, fly.char = nil, nil
	state.fly = false
end

local function startFly()
	local char = LP.Character or LP.CharacterAdded:Wait()
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	stopFly()

	fly.char, fly.humanoid = char, hum
	fly.oldPlatform = hum.PlatformStand
	fly.oldRotate = hum.AutoRotate
	hum.PlatformStand = true
	hum.AutoRotate = false

	local bv = Instance.new("BodyVelocity")
	bv.Name = "NightDrill_BV"
	bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bv.P = 12000
	bv.Velocity = Vector3.zero
	bv.Parent = hrp

	local bg = Instance.new("BodyGyro")
	bg.Name = "NightDrill_BG"
	bg.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	bg.P = 12000
	bg.D = 500
	bg.CFrame = hrp.CFrame
	bg.Parent = hrp

	fly.bv, fly.bg = bv, bg
	state.fly = true

	fly.conn = RunService.RenderStepped:Connect(function()
		if not state.fly then
			return
		end
		if not (char.Parent and hum.Parent and hrp.Parent) or hum.Health <= 0 then
			stopFly()
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end

		local move = hum.MoveDirection
		local fx = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		local rx = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
		if fx.Magnitude < 0.001 then
			fx = Vector3.new(0, 0, -1)
		else
			fx = fx.Unit
		end
		if rx.Magnitude < 0.001 then
			rx = Vector3.new(1, 0, 0)
		else
			rx = rx.Unit
		end

		local ix = move:Dot(rx)
		local iz = move:Dot(fx)
		local dir = cam.CFrame.RightVector * ix + cam.CFrame.LookVector * iz
		local vel = Vector3.zero
		if dir.Magnitude > 0.001 then
			vel = dir.Unit * flySpeed()
		end

		if fly.bv and fly.bv.Parent then
			fly.bv.Velocity = vel
		end
		if fly.bg and fly.bg.Parent then
			fly.bg.CFrame = CFrame.new(hrp.Position, hrp.Position + cam.CFrame.LookVector)
		end
	end)
end

-- ===== 吸废料（对齐上游通用脚本：属性判定 + DragService + Pickup 远程）=====
local EQUIP_W = { "rifle", "pistol", "gun", "smg", "sniper", "revolver", "carbine", "shotgun",
	"sword", "pickaxe", "axe", "dagger", "spear", "hammer", "weapon", "armor", "armour",
	"helmet", "chestplate", "boot", "glove", "blade", "shield", "shovel", "staff", "wand",
	"cannon", "laser", "armor", "armour", "helmet", "chestplate", "leggings", "boots",
	"boot", "gauntlet", "cape", "cloak", "robe", "ring", "amulet", "bracelet", "trinket" }
local CONS_W = { "consumable", "potion", "medkit", "bandage", "food", "drink", "health",
	"apple", "banana", "bread", "meat", "steak", "juice", "syringe" }
local JUNK_CAT = { "junk", "trash", "scrap", "rubbish", "waste", "misc" }
local JUNK_NAME = { "shoe", "sneaker", "sandal", "slipper", "tire", "tyre", "wheel", "rim",
	"pipe", "tube", "jar", "wire", "statue", "bottle", "can", "cup", "plate", "bowl",
	"gear", "cog", "spring", "bolt", "nut", "screw", "duck", "vase", "teapot", "pot" }

-- 人物复活后留下的亡灵箱之类，不吸
local BLOCK_EXTRA = { "ghost", "soul", "spirit", "grave", "tomb", "coffin", "undead",
	"亡灵", "灵魂", "亡魂", "墓碑", "棺材" }

-- 这些明显不是废料（车、矿车之类的大件）
local NOT_SCRAP = { "minecart", "cart", "wagon", "trolley", "truck", "vehicle", "car",
	"boat", "train", "drill", "conveyor" }

local PK_PICK_RANGE = 2
local PK_RF = { pick = nil, lastTry = 0 }

local function drillSvc(name)
	local ok, s = pcall(function()
		return game:GetService(name)
	end)
	if ok then
		return s
	end
	return nil
end

local function rootPart()
	local ch = LP.Character
	return ch and ch:FindFirstChild("HumanoidRootPart") or nil
end

local function attrOf(o, k)
	local ok, v = pcall(function()
		return o:GetAttribute(k)
	end)
	if ok and v ~= nil then
		return tostring(v)
	end
	return nil
end

local function low(v)
	return string.lower(tostring(v or ""))
end

local function hasWord(str, list)
	for i = 1, #list do
		if string.find(str, list[i], 1, true) then
			return true
		end
	end
	return false
end

local function itemCategory(it)
	return low(attrOf(it, "DisplayCategory") or attrOf(it, "Category") or attrOf(it, "Class") or attrOf(it, "DisplaySlot"))
end

local function isCorpse(it)
	local cat = itemCategory(it)
	if string.find(cat, "corpse", 1, true) then
		return true
	end
	local nm = low(it.Name)
	return string.find(nm, "corpse", 1, true) ~= nil or attrOf(it, "Category") == "Corpse"
end

local function isShopItem(it)
	local tag = false
	pcall(function()
		tag = game:GetService("CollectionService"):HasTag(it, "ShopItem")
	end)
	if tag then
		return true
	end
	local cat = itemCategory(it)
	if string.find(cat, "shop", 1, true) or string.find(cat, "purchase", 1, true)
		or string.find(cat, "forsale", 1, true) then
		return true
	end
	local nm = low(it.Name)
	if string.find(nm, "shopitem", 1, true) then
		return true
	end
	local p = it
	local guard = 0
	while p and p ~= workspace and guard < 12 do
		local an = low(p.Name)
		if string.find(an, "shop", 1, true) or string.find(an, "store", 1, true)
			or string.find(an, "display", 1, true) or string.find(an, "freesale", 1, true) then
			return true
		end
		p = p.Parent
		guard = guard + 1
	end
	for _, k in ipairs({ "Price", "Cost", "ShopPrice" }) do
		local ok, v = pcall(function()
			return it:GetAttribute(k)
		end)
		if ok and type(v) == "number" and v > 0 then
			return true
		end
	end
	return false
end

local function isFuel(it)
	local f = it:GetAttribute("Fuel")
	if type(f) == "number" and f > 0 then
		return true
	end
	return it.Name == "GasCan"
end

-- 规矩很简单：地上的都要（废料 + 装备都行），只排除商店货、尸体、大件、车类
local function itemSize(it)
	local ok, sz = pcall(function()
		return it:GetExtentsSize()
	end)
	if ok and sz then
		return math.max(sz.X, sz.Y, sz.Z)
	end
	local part = it
	if not it:IsA("BasePart") then
		part = it:FindFirstChildWhichIsA("BasePart", true)
	end
	if part then
		local ok2, v = pcall(function()
			local q = part.Size
			return math.max(q.X, q.Y, q.Z)
		end)
		if ok2 then
			return v
		end
	end
	return 0
end

local vehicleCache = { at = 0, boxes = {} }

local function vehicleBoxes()
	local now = tick()
	if now - vehicleCache.at < 1.5 then
		return vehicleCache.boxes
	end
	vehicleCache.at = now
	local boxes = {}
	pcall(function()
		for _, d in ipairs(workspace:GetDescendants()) do
			if (d:IsA("Model") or d:IsA("BasePart")) and hasWord(low(d.Name), NOT_SCRAP) then
				local ok, pos, sz = pcall(function()
					if d:IsA("Model") then
						return d:GetPivot().Position, d:GetExtentsSize()
					end
					return d.Position, d.Size
				end)
				if ok and pos and sz then
					table.insert(boxes, { c = pos, s = sz })
				end
			end
		end
	end)
	vehicleCache.boxes = boxes
	return boxes
end

local function insideVehicle(pos)
	for _, b in ipairs(vehicleBoxes()) do
		local d = pos - b.c
		if math.abs(d.X) <= b.s.X / 2 + 2 and math.abs(d.Y) <= b.s.Y / 2 + 2 and math.abs(d.Z) <= b.s.Z / 2 + 2 then
			return true
		end
	end
	return false
end

local function anyAncestorHas(it, words)
	local p = it
	local guard = 0
	while p and p ~= workspace and guard < 15 do
		if hasWord(low(p.Name), words) then
			return true
		end
		p = p.Parent
		guard = guard + 1
	end
	return false
end

local itemCF

local function classifyItem(it)
	if it == nil then
		return nil
	end
	if isCorpse(it) then
		return nil
	end
	if isShopItem(it) then
		return nil
	end
	local nm = low(it.Name)
	if hasWord(nm, NOT_SCRAP) or hasWord(nm, BLOCK_EXTRA) then
		return nil
	end
	-- 矿车/车里装着的东西、亡灵箱等，整个祖先链都跳过
	if anyAncestorHas(it, NOT_SCRAP) or anyAncestorHas(it, BLOCK_EXTRA) then
		return nil
	end
	local size = itemSize(it)
	if size and size > 12 then
		return nil
	end
	local cf = itemCF(it)
	if cf and insideVehicle(cf.Position) then
		return nil
	end
	return "junk"
end

itemCF = function(it)
	local cf = nil
	pcall(function()
		if it:IsA("Model") then
			cf = it:GetPivot()
		elseif it:IsA("BasePart") then
			cf = it.CFrame
		else
			local bp = it:FindFirstChildWhichIsA("BasePart", true)
			cf = bp and bp.CFrame or nil
		end
	end)
	return cf
end

local function setItemCF(it, cf)
	pcall(function()
		if it:IsA("Model") then
			it:PivotTo(cf)
		elseif it:IsA("BasePart") then
			it.CFrame = cf
		else
			local bp = it:FindFirstChildWhichIsA("BasePart", true)
			if bp then
				bp.CFrame = cf
			end
		end
	end)
end

local function ownedByOther(it)
	local part = it
	if not it:IsA("BasePart") then
		part = it:FindFirstChildWhichIsA("BasePart", true)
	end
	if part == nil then
		return false
	end
	local owner = nil
	pcall(function()
		owner = part:GetNetworkOwner()
	end)
	return owner ~= nil and owner:IsA("Player") and owner ~= LP
end

local function pickupRemote()
	if PK_RF.pick ~= nil and PK_RF.pick.Parent ~= nil then
		return PK_RF.pick
	end
	local now = tick()
	if now - PK_RF.lastTry < 2 then
		return nil
	end
	PK_RF.lastTry = now
	local svc = drillSvc("CarryInventoryService")
	if svc == nil then
		return nil
	end
	local rf = nil
	pcall(function()
		rf = svc:FindFirstChild("RF") or svc.RF
	end)
	if rf ~= nil then
		pcall(function()
			PK_RF.pick = rf:FindFirstChild("Pickup") or rf.Pickup
		end)
	end
	return PK_RF.pick
end

local function slotCF(i, root)
	local ang = (i or 1) * 2.399963
	local r = 1.4 + 0.5 * ((i or 1) % 3)
	local localCF = CFrame.new(math.cos(ang) * r, 1.2, math.sin(ang) * r)
	local world = (root.CFrame * localCF).Position
	return CFrame.new(world, Vector3.new(root.Position.X, world.Y, root.Position.Z))
end

local function itemFolder()
	local ok, f = pcall(function()
		return workspace:FindFirstChild("Items")
	end)
	return ok and f or nil
end

local function describeItem(it)
	local bits = { it.Name }
	local sz = itemSize(it)
	if sz then
		table.insert(bits, "z=" .. tostring(math.floor(sz)))
	end
	local rar = attrOf(it, "Rarity")
	local cat = attrOf(it, "Category") or attrOf(it, "DisplayCategory") or attrOf(it, "Class")
	if rar then
		table.insert(bits, "R=" .. rar)
	end
	if cat then
		table.insert(bits, "C=" .. cat)
	end
	if isShopItem(it) then
		table.insert(bits, "S")
	end
	return table.concat(bits, ":")
end

local function junkList()
	local out = {}
	local folder = itemFolder()
	local root = rootPart()
	if not folder or not root then
		return out
	end
	local lim = RANGES[state.rangeIdx] or 1e9
	local samples = {}
	for _, it in ipairs(folder:GetChildren()) do
		local kind = classifyItem(it)
		if #samples < 40 then
			table.insert(samples, describeItem(it) .. "→" .. tostring(kind))
		end
		if kind == "junk" then
			local cf = itemCF(it)
			if cf then
				local d = (cf.Position - root.Position).Magnitude
				if d <= lim then
					table.insert(out, { item = it, dist = d })
				end
			end
		end
	end
	state.samples = samples
	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

local function pullOne(item, slot)
	local root = rootPart()
	local from = itemCF(item)
	if root == nil or from == nil or item.Parent == nil then
		return false
	end
	local drag = drillSvc("DragService")
	if drag ~= nil then
		pcall(function()
			drag:Request(item)
		end)
		task.wait(0.12)
	end
	if item.Parent == nil then
		state.pickedCount = state.pickedCount + 1
		return true
	end
	local target = slotCF(slot, root)
	setItemCF(item, target)
	task.wait(0.10)
	-- 服务器偶尔把东西拉回去，再按一次
	local back = itemCF(item)
	if back ~= nil and (back.Position - target.Position).Magnitude > 3 then
		setItemCF(item, target)
		task.wait(0.05)
	end
	if drag ~= nil then
		pcall(function()
			drag:Cancel()
		end)
	end
	local pick = pickupRemote()
	if pick ~= nil then
		for _ = 1, 2 do
			pcall(function()
				pick:InvokeServer(item)
			end)
			task.wait(0.10)
			if item.Parent == nil then
				state.pickedCount = state.pickedCount + 1
				return true
			end
		end
	end
	local now = itemCF(item)
	if now ~= nil and (now.Position - root.Position).Magnitude < 15 then
		state.movedCount = state.movedCount + 1
		table.insert(state.recent, 1, item.Name)
		while #state.recent > 12 do
			table.remove(state.recent)
		end
		return true
	end
	return false
end

local function pullPass()
	local root = rootPart()
	if root == nil then
		return 0
	end
	local list = junkList()
	local n = 0
	for i, rec in ipairs(list) do
		if n >= 8 then
			break
		end
		local cf = itemCF(rec.item)
		if cf ~= nil and rec.item.Parent ~= nil then
			local d = (cf.Position - root.Position).Magnitude
			if d > PK_PICK_RANGE then
				if pullOne(rec.item, i) then
					n = n + 1
				end
			end
		end
	end
	state.scanInfo = string.format("候选%d/本轮拖走%d", #list, n)
	return n
end

-- ===== 一键开箱 =====
local CHEST_NAMES = {
	Chest = true,
	chest = true,
	CommonChest = true,
	GoldChest = true,
	DiamondChest = true,
	VoidChest = true,
	TreasureChest = true,
	treasure_chest = true,
	LockedChest = true,
}

local function isChest(obj)
	if not (obj:IsA("Model") or obj:IsA("BasePart")) then
		return false
	end
	if CHEST_NAMES[obj.Name] then
		return true
	end
	local low = string.lower(obj.Name)
	if string.find(low, "chest", 1, true) then
		return true
	end
	return false
end

local function chestModel(obj)
	if obj:IsA("Model") then
		return obj
	end
	return obj:FindFirstAncestorOfClass("Model") or obj
end

local function chestPrompt(model)
	local fallback = nil
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			if d.Enabled then
				return d
			end
			fallback = fallback or d
		end
	end
	return fallback
end

local function hasLock(model)
	for _, d in ipairs(model:GetDescendants()) do
		local n = string.lower(d.Name)
		if string.find(n, "lock", 1, true) and (d:IsA("BillboardGui") or d:IsA("ImageLabel") or d:IsA("TextLabel")) then
			return true
		end
	end
	return false
end

local function firePrompt(prompt)
	local ok = pcall(function()
		fireproximityprompt(prompt)
	end)
	if ok then
		return true
	end
	ok = pcall(function()
		prompt:InputHoldBegin()
		task.wait(0.15)
		prompt:InputHoldEnd()
	end)
	return ok
end

local function listChests()
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local origin = hrp and hrp.Position or Vector3.zero
	local seen = {}
	local out = {}

	for _, obj in ipairs(workspace:GetDescendants()) do
		if isChest(obj) then
			local model = chestModel(obj)
			if model and not seen[model] and not hasLock(model) then
				local prompt = chestPrompt(model)
				if prompt and prompt.Enabled then
					seen[model] = true
					local pos
					local okPos = pcall(function()
						pos = obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
					end)
					if okPos and pos then
						table.insert(out, { model = model, prompt = prompt, pos = pos, dist = (pos - origin).Magnitude })
					end
				end
			end
		end
	end

	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

local openStatus
local openStop = false

-- ===== 顶层面板搭建 =====
section("飞行")

switchRow("飞行模式", false, function(on)
	if on then
		startFly()
	else
		stopFly()
	end
end)

local setSpeedText = stepRow("速度", tostring(state.speed), function()
	state.speed = math.max(1, state.speed - 5)
	setSpeedText(state.speed)
end, function()
	state.speed = math.min(400, state.speed + 5)
	setSpeedText(state.speed)
end)

section("吸废料")

switchRow("自动吸附", false, function(on)
	state.scrap = on
	logToClip("吸附开关 = " .. tostring(on))
	if not on then
		state.scanInfo = "已关闭"
	end
	if not on then
		state.scrapCount = 0
	end
end)

local setRangeText = stepRow("范围", RANGE_LABEL[state.rangeIdx], function()
	state.rangeIdx = state.rangeIdx - 1
	if state.rangeIdx < 1 then
		state.rangeIdx = #RANGES
	end
	setRangeText(RANGE_LABEL[state.rangeIdx])
end, function()
	state.rangeIdx = state.rangeIdx + 1
	if state.rangeIdx > #RANGES then
		state.rangeIdx = 1
	end
	setRangeText(RANGE_LABEL[state.rangeIdx])
end)

local scrapInfo = label(bodyList, "已吸附 0", 11, nil, C.sub)
scrapInfo.Size = UDim2.new(1, 0, 0, 16)
scrapInfo.Text = "  已吸附 0"
scrapInfo.LayoutOrder = nextOrder()

section("宝箱")

local openBtn = actionRow("一键开启周围箱子", function()
	if state.opening then
		openStop = true
		openBtn.Text = "正在停止…"
		return
	end
	state.opening = true
	openStop = false
	openBtn.Text = "停止开箱"

	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		state.opening = false
		openBtn.Text = "一键开启周围箱子"
		return
	end

	local origin = hrp.CFrame
	local chests = listChests()
	if #chests == 0 then
		openStatus.Text = "没找到可开的箱子"
		state.opening = false
		openBtn.Text = "一键开启周围箱子"
		return
	end

	local done, fail = 0, 0
	for i, item in ipairs(chests) do
		if openStop then
			break
		end
		openStatus.Text = string.format("开箱 %d/%d  成功%d", i, #chests, done)
		local holderPart = item.prompt.Parent
		local base
		if holderPart and holderPart:IsA("BasePart") then
			base = holderPart.Position
		else
			base = item.pos
		end
		pcall(function()
			hrp.CFrame = CFrame.new(base + Vector3.new(0, 3, 0))
		end)
		task.wait(0.04)
		if firePrompt(item.prompt) then
			done = done + 1
		else
			fail = fail + 1
		end
		task.wait(0.08)
	end

	pcall(function()
		hrp.CFrame = origin
		hrp.AssemblyLinearVelocity = Vector3.zero
	end)

	openStatus.Text = string.format("完成：成功 %d / 失败 %d", done, fail)
	state.opening = false
	openBtn.Text = "一键开启周围箱子"
end)

openStatus = label(bodyList, "待机", 13, nil, C.sub)
openStatus.Size = UDim2.new(1, 0, 0, 16)
openStatus.Text = "  待机"
openStatus.LayoutOrder = nextOrder()

section("挂机模块")

local function shortMsg(v)
	local t = tostring(v)
	if #t > 90 then
		t = string.sub(t, 1, 90) .. "…"
	end
	return t
end

local function guiSnapshot()
	local t = {}
	pcall(function()
		local cg = game:GetService("CoreGui")
		for _, g in ipairs(cg:GetChildren()) do
			if g:IsA("ScreenGui") then
				t[g.Name] = true
			end
		end
	end)
	pcall(function()
		local pg = LP:FindFirstChild("PlayerGui")
		if pg then
			for _, g in ipairs(pg:GetChildren()) do
				if g:IsA("ScreenGui") then
					t[g.Name] = true
				end
			end
		end
	end)
	return t
end

local function fetchUrl(url)
	local ok, res = pcall(function()
		return game:GetService("HttpService"):GetAsync(url)
	end)
	if ok and type(res) == "string" and #res > 200 then
		return res, "HttpService"
	end
	local ok2, res2 = pcall(function()
		return game:HttpGet(url)
	end)
	if ok2 and type(res2) == "string" then
		return res2, "HttpGet"
	end
	return nil, tostring(ok2 and res2 or res)
end

local function moduleRow(name, file, tag)
	local btn = actionRow(name, function()
		logToClip("[" .. name .. "] 进入回调")
		if state.loaded[tag] then
			btn.Text = name .. " · 已加载"
			return
		end
		btn.Text = "下载中…"
		logToClip("[" .. name .. "] 已点下，开始下载")
		openStatus.TextColor3 = C.sub
		openStatus.Text = "  正在下载 " .. file
		local urls = MODULE_URLS[file]
		if type(urls) == "string" then
			urls = { urls }
		end
		local src, why = nil, "无可用源"
		for i, url in ipairs(urls) do
			openStatus.Text = string.format("  下载 %s（第 %d 源）", file, i)
			local got, how = fetchUrl(url)
			if got and #got > 200 then
				src = got
				why = how
				break
			end
			why = tostring(how)
		end
		if not src then
			btn.Text = name .. " · 下载失败"
			openStatus.TextColor3 = C.danger
			openStatus.Text = "  下载失败：" .. why
			logToClip("[" .. name .. "] 下载失败: " .. why)
			return
		end
		openStatus.Text = string.format("  已下载 %d KB，编译中", math.floor(#src / 1024))
		logToClip("[" .. name .. "] 下载完成 " .. tostring(#src) .. " 字节（" .. tostring(why) .. "），编译中")
		local fn, cerr = loadstring(src)
		if not fn then
			btn.Text = name .. " · 编译失败"
			openStatus.TextColor3 = C.danger
			openStatus.Text = "  编译失败：" .. shortMsg(cerr)
			logToClip("[" .. name .. "] 编译失败: " .. tostring(cerr))
			return
		end
		local before = guiSnapshot()
		openStatus.Text = "  已编译，执行中…"
		logToClip("[" .. name .. "] 编译通过，开始执行")
		local okRun, rerr = pcall(fn)
		task.wait(1.2)
		local after = guiSnapshot()
		local added = {}
		for k in pairs(after) do
			if not before[k] then
				table.insert(added, k)
			end
		end
		local addText = #added > 0 and table.concat(added, ",") or "无新增界面"
		if okRun then
			state.loaded[tag] = true
			btn.Text = name .. " · 已加载"
			openStatus.TextColor3 = C.acc
			openStatus.Text = "  " .. name .. " 已执行｜界面：" .. shortMsg(addText)
			logToClip("[" .. name .. "] 执行完成，新增界面：" .. addText)
		else
			btn.Text = name .. " · 报错"
			openStatus.TextColor3 = C.danger
			openStatus.Text = "  运行报错：" .. shortMsg(rerr)
			logToClip("[" .. name .. "] 运行报错: " .. tostring(rerr))
		end
	end)
	return btn
end

moduleRow("挂机杀怪", "kill.lua", "kill")
moduleRow("挂机刷核心", "auto.lua", "auto")
moduleRow("通用脚本", "general.lua", "general")

section("辅助")

switchRow("移速 ×2", false, function(on)
	state.walk = on
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum.WalkSpeed = on and 32 or 16
		end)
	end
end)

switchRow("跳跃增强", false, function(on)
	state.jump = on
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum.JumpPower = on and 75 or 50
		end)
	end
end)

-- ===== 吸废料循环 =====
task.spawn(function()
	while gui.Parent do
		if state.scrap then
			local ok, n = pcall(pullPass)
			if not ok then
				state.scanInfo = "错误:" .. tostring(n)
				scrapInfo.Text = "  出错：" .. shortMsg(n)
			elseif n > 0 then
				state.scrapCount = state.scrapCount + n
				scrapInfo.Text = "  已吸附 " .. tostring(state.scrapCount)
			end
			task.wait(0.2)
		else
			task.wait(0.5)
		end
	end
end)

-- ===== 重生处理 =====
LP.CharacterAdded:Connect(function()
	if state.fly then
		stopFly()
	end
end)

-- ===== 拖动 =====
local dragging, dragStart, startPos = false, nil, nil

top.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = panel.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and dragStart then
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - dragStart
			panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end
end)

-- ===== 折叠 / 关闭 =====
local folded = false
foldBtn.MouseButton1Click:Connect(function()
	folded = not folded
	scroll.Visible = not folded
	if folded then
		panel.Size = UDim2.new(0, 340, 0, 42)
		foldBtn.Text = "＋"
	else
		panel.Size = UDim2.new(0, 340, 0, 500)
		foldBtn.Text = "－"
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	openStop = true
	if state.fly then
		stopFly()
	end
	gui:Destroy()
end)

gui.AncestryChanged:Connect(function(_, parent)
	if not parent then
		openStop = true
		if state.fly then
			stopFly()
		end
	end
end)

section("其他")

actionRow("环境诊断（模块没反应点这里）", function()
	local bits = {}
	local function add(k, v)
		table.insert(bits, k .. "=" .. tostring(v))
	end
	local okEx, ex = pcall(function()
		return identifyexecutor()
	end)
	add("执行器", okEx and ex or "未知")
	add("loadstring", type(loadstring) == "function" and "有" or "无")
	add("loadstring试跑", (function()
		local ok, v = pcall(function()
			local f = loadstring("return 1 + 1")
			return f and f()
		end)
		return ok and tostring(v) or ("失败 " .. shortMsg(v))
	end)())
	add("HttpGet", typeof and type(game.HttpGet) == "function" and "有" or "无")
	add("版本", "v3.0")
	add("最近吸附", #state.recent > 0 and table.concat(state.recent, ",") or "无")
	add("扫描", state.scanInfo ~= "" and state.scanInfo or "未扫")
	add("样本", #state.samples > 0 and table.concat(state.samples, ",") or "无")
	add("模块日志", #state.moduleLog > 0 and table.concat(state.moduleLog, " || ") or "无")
	add("拖到身上", tostring(state.movedCount))
	add("进背包", tostring(state.pickedCount))
	add("拾取服务", (function()
		local t = {}
		pcall(function()
			local cs = game:GetService("CarryInventoryService")
			table.insert(t, "CS")
			local rf = cs:FindFirstChild("RF") or cs.RF
			if rf then
				table.insert(t, "RF")
				if rf:FindFirstChild("Pickup") or rf.Pickup then
					table.insert(t, "Pickup")
				end
			end
		end)
		pcall(function()
			game:GetService("DragService")
			table.insert(t, "Drag")
		end)
		return #t > 0 and table.concat(t, "+") or "无"
	end)())
	add("车辆", (function()
		local t = {}
		pcall(function()
			for _, d in ipairs(workspace:GetDescendants()) do
				if #t >= 8 then
					break
				end
				if d:IsA("Model") and hasWord(low(d.Name), { "cart", "wagon", "trolley", "vehicle", "minecart", "车" }) then
					local ok, sz = pcall(function()
						return d:GetExtentsSize()
					end)
					table.insert(t, d.Name .. (ok and sz and ("(" .. math.floor(math.max(sz.X, sz.Y, sz.Z)) .. ")") or ""))
				end
			end
		end)
		return #t > 0 and table.concat(t, ",") or "无"
	end)())
	add("亡灵类", (function()
		local t = {}
		pcall(function()
			for _, d in ipairs(workspace:GetDescendants()) do
				if #t >= 8 then
					break
				end
				if d:IsA("Model") and hasWord(low(d.Name), BLOCK_EXTRA) then
					table.insert(t, d.Name)
				end
			end
		end)
		return #t > 0 and table.concat(t, ",") or "无"
	end)())
	add("PlaceId", game.PlaceId)
	add("gethui", (function()
		local ok, v = pcall(function()
			return gethui and gethui()
		end)
		return ok and (v and "有" or "空") or "无"
	end)())
	add("writefile", type(writefile) == "function" and "有" or "无")
	add("getgenv", type(getgenv) == "function" and "有" or "无")
	add("GUI", (function()
		local names = {}
		pcall(function()
			local cg = game:GetService("CoreGui")
			for _, g in ipairs(cg:GetChildren()) do
				if g:IsA("ScreenGui") then
					table.insert(names, "C:" .. g.Name)
				end
			end
		end)
		pcall(function()
			local pg = LP:FindFirstChild("PlayerGui")
			if pg then
				for _, g in ipairs(pg:GetChildren()) do
					if g:IsA("ScreenGui") then
						table.insert(names, "P:" .. g.Name)
					end
				end
			end
		end)
		return #names > 0 and table.concat(names, ",") or "无"
	end)())
	local urls = MODULE_URLS["kill.lua"]
	if type(urls) == "string" then
		urls = { urls }
	end
	for i, url in ipairs(urls) do
		local okSrc, src = pcall(function()
			return game:HttpGet(url)
		end)
		add("源" .. i, okSrc and ("OK " .. tostring(type(src) == "string" and #src or "?")) or ("失败 " .. shortMsg(src)))
	end
	local text = table.concat(bits, " | ")
	openStatus.Text = "  " .. shortMsg(text)
	pcall(function()
		setclipboard(text)
	end)
end)

actionRow("复制本脚本链接", function()
	pcall(function()
		setclipboard(SELF_URL)
	end)
end)

-- 启动提示
openStatus.Text = "  待机 · 吸料范围 " .. RANGE_LABEL[state.rangeIdx]
