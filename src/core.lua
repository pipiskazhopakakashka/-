--[[============================================================================
	AIMHUB v1.0.0
	Универсальный aim-assist GUI для Roblox:
	  • Aimbot: predict, sticky aim, smoothing, FOV, hitpart, team/visible check
	  • 20 easing-стилей (15 стандартных + 5 кастомных, включая "Shizo")
	  • Shizo: камера приятно дёргается влево-вправо по игроку и сходится
	    в точку (всё равно попадает)
	  • ESP: боксы, трейсеры, HP-бары, имена, дистанция, Highlight
	  • Иконки загружаются из встроенных PNG (SVG-исходники в assets/svg)

	Запуск (экзекутор):
	  loadstring(game:HttpGet("https://raw.githubusercontent.com/pipiskazhopakakashka/-/main/AimHub.lua"))()

	Скрипт предназначен для тренировки на ботах и приватных серверах.
==============================================================================]]

local VERSION = "1.0.0"
local running = true
local unload
local statusTarget, statusDist, watermarkFrame

-- =============================================================================
-- Services / environment
-- =============================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	LocalPlayer = Players.PlayerAdded:Wait()
end

local waitF = task and task.wait or wait
local function spawnF(fn)
	if task and task.spawn then
		return task.spawn(fn)
	end
	local co = coroutine.create(fn)
	coroutine.resume(co)
	return co
end

local function getCam()
	local c = workspace.CurrentCamera
	if not c then
		c = workspace:FindFirstChild("Camera")
	end
	return c
end

local ENV = getfenv()
local function envFn(name)
	return type(ENV[name]) == "function"
end

local canFile = envFn("writefile") and envFn("readfile") and envFn("isfile") and envFn("makefolder")
local canAsset = envFn("getcustomasset")
local canMouseMove = envFn("mousemoverel")
local DrawingLib = rawget(ENV, "Drawing")

local function clamp(x, a, b)
	return math.max(a, math.min(b, x))
end

-- =============================================================================
-- Config
-- =============================================================================
local ACCENTS = {
	{ Name = "Cyan",   Color = Color3.fromRGB(34, 211, 238) },
	{ Name = "Violet", Color = Color3.fromRGB(139, 92, 246) },
	{ Name = "Green",  Color = Color3.fromRGB(52, 211, 153) },
	{ Name = "Red",    Color = Color3.fromRGB(248, 113, 113) },
	{ Name = "Orange", Color = Color3.fromRGB(251, 146, 60) },
	{ Name = "Pink",   Color = Color3.fromRGB(244, 114, 182) },
}

local SWATCHES = {
	Color3.fromRGB(34, 211, 238),
	Color3.fromRGB(139, 92, 246),
	Color3.fromRGB(52, 211, 153),
	Color3.fromRGB(248, 113, 113),
	Color3.fromRGB(251, 146, 60),
	Color3.fromRGB(244, 114, 182),
	Color3.fromRGB(96, 165, 250),
	Color3.fromRGB(250, 204, 21),
}

local C = {
	bg      = Color3.fromRGB(10, 13, 22),
	panel   = Color3.fromRGB(15, 20, 32),
	panel2  = Color3.fromRGB(22, 29, 46),
	stroke  = Color3.fromRGB(45, 58, 84),
	text    = Color3.fromRGB(226, 232, 240),
	textDim = Color3.fromRGB(132, 147, 170),
	good    = Color3.fromRGB(52, 211, 153),
	bad     = Color3.fromRGB(239, 68, 68),
}

local CONFIG = {
	aim = {
		enabled = false,
		keybind = "MouseButton2",
		keyMode = "Hold",            -- Hold / Toggle
		mode = "Camera",             -- Camera / Mouse
		fov = 140,
		showFov = true,
		smoothness = 60,             -- 1..100 (выше = плавнее/медленнее)
		easing = "Cubic",
		easingDirection = "Out",
		prediction = 0.35,
		sticky = true,
		stickyMult = 1.8,
		hitpart = "Head",            -- Head / HumanoidRootPart / Torso / UpperTorso / Random
		maxDistance = 400,
		teamCheck = true,
		visibleCheck = true,
		shake = 0,
		shizoStrength = 60,
		shizoSpeed = 2,
		mouseSens = 0.6,
	},
	esp = {
		enabled = false,
		boxes = true,
		tracers = true,
		names = true,
		health = true,
		distance = true,
		teamCheck = true,
		dimBehindWalls = false,
		highlight = false,
		maxDistance = 400,
		colorEnemy = Color3.fromRGB(255, 70, 90),
		colorTeam = Color3.fromRGB(52, 211, 153),
		colorTracer = Color3.fromRGB(120, 220, 255),
	},
	gui = {
		scale = 1,
		opacity = 1,
		accent = "Cyan",
		watermark = true,
		bgPattern = true,
	},
}

local COLOR_PATHS = {
	"esp.colorEnemy",
	"esp.colorTeam",
	"esp.colorTracer",
}

local function g(path)
	local t = CONFIG
	for part in path:gmatch("[^.]+") do
		t = t[part]
	end
	return t
end

local function s(path, v)
	local t = CONFIG
	local parts = {}
	for part in path:gmatch("[^.]+") do
		table.insert(parts, part)
	end
	for i = 1, #parts - 1 do
		t = t[parts[i]]
	end
	t[parts[#parts]] = v
end

local function accentColor()
	for _, a in ipairs(ACCENTS) do
		if a.Name == CONFIG.gui.accent then
			return a.Color
		end
	end
	return ACCENTS[1].Color
end

-- =============================================================================
-- Easing: 20 styles (15 standard + 5 custom, one of them "Shizo")
-- =============================================================================
local EASING = {}

local STANDARD = {
	Linear = function(t) return t end,
	Sine = function(t) return 1 - math.cos(t * math.pi / 2) end,
	Quadratic = function(t) return t * t end,
	Cubic = function(t) return t * t * t end,
	Quartic = function(t) return t * t * t * t end,
	Quintic = function(t) return t * t * t * t * t end,
	Exponential = function(t)
		if t <= 0 then return 0 end
		return 2 ^ (10 * (t - 1))
	end,
	Circular = function(t) return 1 - math.sqrt(math.max(0, 1 - t * t)) end,
	Smoothstep = function(t) return t * t * (3 - 2 * t) end,
	Pulse = function(t) return 0.5 - 0.5 * math.cos(t * math.pi * 2) end,
	Spring = function(t)
		if t >= 1 then return 1 end
		return 1 - math.exp(-6 * t) * math.cos(10 * t)
	end,
	Back = function(t)
		local c1 = 1.70158
		local c3 = c1 + 1
		return c3 * t * t * t - c1 * t * t
	end,
	Elastic = function(t)
		if t == 0 or t == 1 then return t end
		local c4 = (2 * math.pi) / 3
		return -(2 ^ (10 * t - 10)) * math.sin((t * 10 - 10.75) * c4)
	end,
	Bounce = function(t)
		local n1, d1 = 7.5625, 2.75
		if t < 1 / d1 then
			return n1 * t * t
		elseif t < 2 / d1 then
			t = t - 1.5 / d1
			return n1 * t * t + 0.75
		elseif t < 2.5 / d1 then
			t = t - 2.25 / d1
			return n1 * t * t + 0.9375
		else
			t = t - 2.625 / d1
			return n1 * t * t + 0.984375
		end
	end,
	Constant = function(t) return 1 end,
}

-- Кастомные стили (5 шт). "Shizo" — дёргает камеру влево-вправо по игроку.
local CUSTOM = {
	Shizo = function(t)
		-- гладкая сходимость; боковое дёрганье добавляется в аим-логике
		if t >= 1 then return 1 end
		return 1 - (1 - t) ^ 3
	end,
	Jitter = function(t)
		if t >= 1 then return 1 end
		local base = 1 - (1 - t) ^ 3
		return base + (math.random() * 2 - 1) * 0.09 * (1 - t)
	end,
	Wave = function(t)
		return t + math.sin(t * math.pi * 3) * 0.14 * (1 - t)
	end,
	Spiral = function(t)
		if t >= 1 then return 1 end
		return 1 - (1 - t) ^ 3
	end,
	Snap = function(t)
		if t >= 0.92 then return 1 end
		return (t / 0.92) ^ 0.35
	end,
}

EASING.order = {
	"Linear", "Sine", "Quadratic", "Cubic", "Quartic", "Quintic",
	"Exponential", "Circular", "Smoothstep", "Pulse", "Spring",
	"Back", "Elastic", "Bounce", "Constant",
	"Shizo", "Jitter", "Wave", "Spiral", "Snap",
}

local function easeOut(fn)
	return function(t)
		return 1 - fn(1 - t)
	end
end

local function easeInOut(fn)
	return function(t)
		if t < 0.5 then
			return fn(2 * t) / 2
		end
		return 1 - fn(2 - 2 * t) / 2
	end
end

local DIRS = {
	In = function(fn) return fn end,
	Out = easeOut,
	InOut = easeInOut,
}

function EASING.apply(name, dir, t)
	local fn = STANDARD[name] or CUSTOM[name] or STANDARD.Cubic
	local wrap = DIRS[dir] or DIRS.Out
	fn = wrap(fn)
	return clamp(fn(clamp(t, 0, 1)), 0, 1)
end

-- =============================================================================
-- Base64 decode + встроенные PNG (сгенерированы из assets/svg)
-- =============================================================================
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_LOOKUP = {}
for i = 1, #B64_CHARS do
	B64_LOOKUP[B64_CHARS:sub(i, i)] = i - 1
end

local function base64Decode(s)
	local out = {}
	local buf, n = 0, 0
	for i = 1, #s do
		local c = s:sub(i, i)
		local v = B64_LOOKUP[c]
		if v then
			buf = buf * 64 + v
			n = n + 6
			if n >= 8 then
				n = n - 8
				local byte = math.floor(buf / (2 ^ n)) % 256
				table.insert(out, string.char(byte))
				buf = buf % (2 ^ n)
			end
		end
	end
	return table.concat(out)
end

local IMAGE_URLS = {}
local function loadImages()
	if not IMAGES then return end
	if not canFile or not canAsset then return end
	pcall(function() makefolder("aimhub") end)
	pcall(function() makefolder("aimhub/img") end)
	for name, b64 in pairs(IMAGES) do
		local path = "aimhub/img/" .. name .. ".png"
		local ok, data = pcall(base64Decode, b64)
		if ok then
			pcall(function()
				writefile(path, data)
			end)
			local ok2, url = pcall(getcustomasset, path)
			if ok2 then
				IMAGE_URLS[name] = url
			end
		end
	end
end

local function imgUrl(name)
	return IMAGE_URLS[name]
end

-- =============================================================================
-- Config save / load / reset
-- =============================================================================
local CONFIG_PATH = "aimhub/config.json"

local function colorToTable(c)
	return { r = c.R, g = c.G, b = c.B }
end

local function toConfigTable()
	local t = HttpService:JSONDecode(HttpService:JSONEncode(CONFIG))
	for _, path in ipairs(COLOR_PATHS) do
		local parts = {}
		for part in path:gmatch("[^.]+") do table.insert(parts, part) end
		local c = CONFIG
		for i = 1, #parts - 1 do c = c[parts[i]] end
		local val = c[parts[#parts]]
		local ref = t
		for i = 1, #parts - 1 do ref = ref[parts[i]] end
		ref[parts[#parts]] = colorToTable(val)
	end
	return t
end

local function fixColors()
	for _, path in ipairs(COLOR_PATHS) do
		local v = g(path)
		if type(v) == "table" then
			local r = v.r or v[1] or 255
			local gg = v.g or v[2] or 255
			local b = v.b or v[3] or 255
			if r <= 1 and gg <= 1 and b <= 1 then
				r, gg, b = r * 255, gg * 255, b * 255
			end
			s(path, Color3.fromRGB(r, gg, b))
		end
	end
end

local function deepMerge(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" and type(dst[k]) == "table" then
			deepMerge(dst[k], v)
		else
			dst[k] = v
		end
	end
end

local function saveConfig()
	if not canFile then return false end
	local ok = pcall(function()
		local json = HttpService:JSONEncode(toConfigTable())
		writefile(CONFIG_PATH, json)
	end)
	return ok
end

local function loadConfig()
	if not canFile then return false end
	if not isfile(CONFIG_PATH) then return false end
	local ok, json = pcall(readfile, CONFIG_PATH)
	if not ok then return false end
	local ok2, data = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok2 or type(data) ~= "table" then return false end
	pcall(function()
		deepMerge(CONFIG, data)
		fixColors()
	end)
	return true
end

local function resetConfig()
	CONFIG.aim.enabled = false
	CONFIG.aim.keybind = "MouseButton2"
	CONFIG.aim.keyMode = "Hold"
	CONFIG.aim.mode = "Camera"
	CONFIG.aim.fov = 140
	CONFIG.aim.showFov = true
	CONFIG.aim.smoothness = 60
	CONFIG.aim.easing = "Cubic"
	CONFIG.aim.easingDirection = "Out"
	CONFIG.aim.prediction = 0.35
	CONFIG.aim.sticky = true
	CONFIG.aim.stickyMult = 1.8
	CONFIG.aim.hitpart = "Head"
	CONFIG.aim.maxDistance = 400
	CONFIG.aim.teamCheck = true
	CONFIG.aim.visibleCheck = true
	CONFIG.aim.shake = 0
	CONFIG.aim.shizoStrength = 60
	CONFIG.aim.shizoSpeed = 2
	CONFIG.aim.mouseSens = 0.6
	CONFIG.esp.enabled = false
	CONFIG.esp.boxes = true
	CONFIG.esp.tracers = true
	CONFIG.esp.names = true
	CONFIG.esp.health = true
	CONFIG.esp.distance = true
	CONFIG.esp.teamCheck = true
	CONFIG.esp.dimBehindWalls = false
	CONFIG.esp.highlight = false
	CONFIG.esp.maxDistance = 400
	CONFIG.esp.colorEnemy = Color3.fromRGB(255, 70, 90)
	CONFIG.esp.colorTeam = Color3.fromRGB(52, 211, 153)
	CONFIG.esp.colorTracer = Color3.fromRGB(120, 220, 255)
	CONFIG.gui.scale = 1
	CONFIG.gui.opacity = 1
	CONFIG.gui.accent = "Cyan"
	CONFIG.gui.watermark = true
	CONFIG.gui.bgPattern = true
end

-- =============================================================================
-- Character helpers
-- =============================================================================
local function getCharacter(p)
	return p.Character
end

local function getHumanoid(char)
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getRoot(char)
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
		or char:FindFirstChild("LowerTorso")
end

local function getHead(char)
	if not char then return nil end
	return char:FindFirstChild("Head") or getRoot(char)
end

local function isAlive(p)
	local char = getCharacter(p)
	if not char or not char.Parent then return false end
	local hum = getHumanoid(char)
	local root = getRoot(char)
	if not hum or not root then return false end
	local h = hum.Health
	return h > 0.01 and h <= hum.MaxHealth
end

local function isEnemyOf(p, checkTeams)
	if p == LocalPlayer then return false end
	if not checkTeams then return true end
	local myT = LocalPlayer.Team
	local t = p.Team
	if myT and t then
		return myT ~= t
	end
	return true
end

-- =============================================================================
-- Aim engine
-- =============================================================================
local aimState = {
	target = nil,
	t = 0,
	start = Vector3.new(),
	point = Vector3.new(),
	dist = 0,
	active = false,
	toggled = false,
	origCamType = nil,
}

local shizoTime = 0

local HITPARTS = { "Head", "HumanoidRootPart", "Torso", "UpperTorso", "Random" }

local function pickHitpart(char, mode)
	if not char then return nil end
	if mode == "Random" then
		local list = {}
		local names = { "Head", "HumanoidRootPart", "Torso", "UpperTorso" }
		for _, n in ipairs(names) do
			local part = char:FindFirstChild(n)
			if part then table.insert(list, part) end
		end
		if #list == 0 then return getRoot(char) end
		return list[math.random(1, #list)]
	end
	local part = char:FindFirstChild(mode)
	if not part then
		part = getHead(char)
	end
	if not part then
		part = getRoot(char)
	end
	return part
end

local function inputMatches(input, key)
	if not key or key == "" then return false end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		return input.KeyCode ~= Enum.KeyCode.Unknown and input.KeyCode.Name == key
	end
	return input.UserInputType.Name == key
end

local function isKeyDown(key)
	if not key or key == "" then return false end
	if key:sub(1, 12) == "MouseButton" then
		local t = Enum.UserInputType[key]
		if t then
			return UIS:IsMouseButtonPressed(t)
		end
		return false
	end
	local kc = Enum.KeyCode[key]
	if not kc then return false end
	return UIS:IsKeyDown(kc)
end

local function fmtKey(key)
	local map = {
		MouseButton1 = "LMB",
		MouseButton2 = "RMB",
		MouseButton3 = "MMB",
		MouseButton4 = "MB4",
		MouseButton5 = "MB5",
	}
	return map[key] or key or "?"
end

local function predictPoint(hitpart, point)
	local pred = CONFIG.aim.prediction
	if pred <= 0 then return point end
	local vel = hitpart.Velocity or Vector3.new()
	local cam = getCam()
	local dist = cam and (point - cam.CFrame.Position).Magnitude or 100
	local lead = pred * (0.02 + dist / 400)
	return point + vel * lead
end

local function isVisible(part, point)
	if not CONFIG.aim.visibleCheck then return true end
	local cam = getCam()
	if not cam then return true end
	local origin = cam.CFrame.Position
	local dir = point - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = {}
	local myChar = getCharacter(LocalPlayer)
	if myChar then table.insert(filter, myChar) end
	if part then table.insert(filter, part) end
	params.FilterDescendantsInstances = filter
	local result = workspace:Raycast(origin, dir, params)
	if result then
		local hit = result.Instance
		if hit and part then
			local char = part.Parent
			if char and hit:IsDescendantOf(char) then
				return true
			end
		end
		return false
	end
	return true
end

local function currentAimPoint(cam, dist)
	if CONFIG.aim.mode == "Mouse" then
		local mp = UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mp.X, mp.Y)
		return ray.Origin + ray.Direction * dist
	end
	return cam.CFrame.Position + cam.CFrame.LookVector * dist
end

local function takeCamera()
	local cam = getCam()
	if not cam then return end
	if cam.CameraType ~= Enum.CameraType.Script then
		aimState.origCamType = cam.CameraType
		cam.CameraType = Enum.CameraType.Script
	end
end

local function restoreCamera()
	local cam = getCam()
	if cam and aimState.origCamType then
		cam.CameraType = aimState.origCamType
	end
	aimState.origCamType = nil
end

local function aimSpeed(smoothness)
	return 0.8 + (101 - smoothness) * 0.09
end

local function selectTarget(cam, fov)
	local cfg = CONFIG.aim
	local center = cam.ViewportSize / 2
	local stickyFov = fov * (cfg.sticky and cfg.stickyMult or 1)

	-- sticky: держим текущую цель, пока она валидна и в пределах sticky-FOV
	if cfg.sticky and aimState.target and isAlive(aimState.target) and not isEnemyOf(aimState.target, cfg.teamCheck) then
		local char = getCharacter(aimState.target)
		local hitpart = pickHitpart(char, cfg.hitpart)
		if hitpart then
			local point = predictPoint(hitpart, hitpart.Position)
			local sp, onScr = cam:WorldToScreenPoint(point)
			local d = onScr and (Vector2.new(sp.X, sp.Y) - center).Magnitude or 1e9
			local dist = (cam.CFrame.Position - point).Magnitude
			if d <= stickyFov and dist <= cfg.maxDistance and isVisible(hitpart, point) then
				return aimState.target, hitpart, point
			end
		end
		aimState.target = nil
	end

	local best, bestScore = nil, 1e9
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isAlive(p) and not isEnemyOf(p, cfg.teamCheck) then
			local char = getCharacter(p)
			local hitpart = pickHitpart(char, cfg.hitpart)
			if hitpart then
				local point = predictPoint(hitpart, hitpart.Position)
				local dist = (cam.CFrame.Position - point).Magnitude
				if dist <= cfg.maxDistance then
					local sp, onScr = cam:WorldToScreenPoint(point)
					if onScr then
						local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
						if d <= fov and isVisible(hitpart, point) then
							local score = d + dist * 0.02
							if score < bestScore then
								bestScore = score
								best = p
							end
						end
					end
				end
			end
		end
	end

	if best then
		local char = getCharacter(best)
		local hitpart = pickHitpart(char, cfg.hitpart)
		if hitpart then
			return best, hitpart, predictPoint(hitpart, hitpart.Position)
		end
	end
	return nil, nil, nil
end

local function updateAim(dt)
	if not running then return end
	local cfg = CONFIG.aim
	local cam = getCam()
	if not cam then
		aimState.active = false
		return
	end

	if UIS:GetFocusedTextBox() then
		aimState.active = false
		return
	end

	local keyState
	if cfg.keyMode == "Toggle" then
		keyState = aimState.toggled
	else
		keyState = isKeyDown(cfg.keybind)
	end

	local active = cfg.enabled and keyState
	aimState.active = active

	if not active then
		if aimState.origCamType then
			restoreCamera()
		end
		aimState.t = math.max(0, aimState.t - dt * 4)
		aimState.target = nil
		return
	end

	local target, hitpart, point = selectTarget(cam, cfg.fov)
	if not target or not hitpart then
		aimState.t = math.max(0, aimState.t - dt * 4)
		aimState.target = nil
		return
	end

	-- новая цель — начинаем сглаживание заново
	if aimState.target ~= target then
		aimState.target = target
		aimState.t = 0
		local dist = (cam.CFrame.Position - point).Magnitude
		aimState.start = currentAimPoint(cam, dist)
	end

	aimState.t = math.min(1, aimState.t + dt * aimSpeed(cfg.smoothness))
	local t = aimState.t
	local frac = EASING.apply(cfg.easing, cfg.easingDirection, t)

	local base = aimState.start:Lerp(point, frac)

	-- кастомные offset-стили (Shizo и др.): дёргаем камеру вокруг цели,
	-- амплитуда убывает к t=1, поэтому в конце всё равно попадаем
	local off = Vector3.new()
	local distTo = (cam.CFrame.Position - point).Magnitude
	local amp = (cfg.shizoStrength / 100) * distTo * 0.35
	local style = cfg.easing

	if style == "Shizo" then
		local right = cam.CFrame.RightVector
		-- непрерывное покачивание влево-вправо: во время сведения — сильное,
		-- после захвата (t=1) остаётся небольшое дрожание вокруг цели,
		-- чтобы камера "плясала", но выстрелы всё равно попадали
		shizoTime = shizoTime + dt
		local phase = shizoTime * math.pi * 2 * cfg.shizoSpeed
		local hold = math.min(1, (1 - t) + 0.12)
		local osc = math.sin(phase) * hold
		off = right * (osc * amp)
	elseif style == "Spiral" then
		local right = cam.CFrame.RightVector
		local up = cam.CFrame.UpVector
		local ang = t * math.pi * 2 * 2
		local r = (1 - t) * amp * 0.8
		off = right * math.cos(ang) * r + up * math.sin(ang) * r
	elseif style == "Wave" then
		local right = cam.CFrame.RightVector
		off = right * (math.sin(t * math.pi * 3) * (1 - t) * amp * 0.6)
	elseif style == "Jitter" then
		off = Vector3.new(
			math.random() * 2 - 1,
			math.random() * 2 - 1,
			math.random() * 2 - 1
		) * ((1 - t) * amp * 0.25)
	end

	if cfg.shake > 0 then
		local sc = cfg.shake / 100 * 0.35
		off = off + Vector3.new(
			(math.random() * 2 - 1) * sc,
			(math.random() * 2 - 1) * sc,
			0
		)
	end

	local aimPoint = base + off
	aimState.point = aimPoint
	aimState.dist = (cam.CFrame.Position - aimPoint).Magnitude

	if cfg.mode == "Camera" then
		takeCamera()
		local camPos = cam.CFrame.Position
		if (aimPoint - camPos).Magnitude > 0.05 then
			local newCF = CFrame.lookAt(camPos, aimPoint)
			cam.CFrame = cam.CFrame:Lerp(newCF, clamp(dt * 25, 0, 1))
		end
	else
		if not canMouseMove then
			-- нет mousemoverel — фолбэк на камеру
			takeCamera()
			local camPos = cam.CFrame.Position
			if (aimPoint - camPos).Magnitude > 0.05 then
				cam.CFrame = CFrame.lookAt(camPos, aimPoint)
			end
		else
			local sp, onScr = cam:WorldToScreenPoint(aimPoint)
			if onScr then
				local center = cam.ViewportSize / 2
				local delta = Vector2.new(sp.X - center.X, sp.Y - center.Y)
				mousemoverel(delta.X * cfg.mouseSens, delta.Y * cfg.mouseSens)
			end
		end
	end
end

-- =============================================================================
-- ESP engine
-- =============================================================================
local drawings = {}
local espCache = {}
local visCache = {}
local highlights = {}

local function hideEspObj(o)
	if not o then return end
	o.box.Visible = false
	o.hb.Visible = false
	o.hbBg.Visible = false
	o.name.Visible = false
	o.dist.Visible = false
	o.tracer.Visible = false
end

local function ensureEspObjs(p)
	local key = p.UserId
	local o = espCache[key]
	if not o then
		o = {}
		o.box = DrawingLib.new("Square")
		o.hb = DrawingLib.new("Square")
		o.hbBg = DrawingLib.new("Square")
		o.name = DrawingLib.new("Text")
		o.dist = DrawingLib.new("Text")
		o.tracer = DrawingLib.new("Line")
		o.name.Font = DrawingLib.Fonts.UI
		o.dist.Font = DrawingLib.Fonts.UI
		o.name.Size = 14
		o.dist.Size = 12
		o.name.Outline = true
		o.dist.Outline = true
		o.name.OutlineColor = Color3.fromRGB(10, 13, 22)
		o.dist.OutlineColor = Color3.fromRGB(10, 13, 22)
		o.name.Center = true
		o.dist.Center = true
		o.hbBg.Filled = true
		o.hb.Filled = true
		for _, d in ipairs({ o.box, o.hb, o.hbBg, o.name, o.dist, o.tracer }) do
			table.insert(drawings, d)
		end
		espCache[key] = o
	end
	return o
end

local function checkVisCached(p, point)
	local key = p.UserId
	local c = visCache[key]
	local now = os.clock()
	if c and now - c.time < 0.12 then
		return c.ok
	end
	local cam = getCam()
	local origin = cam and cam.CFrame.Position or Vector3.new()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter = {}
	local mc = getCharacter(LocalPlayer)
	local pc = getCharacter(p)
	if mc then table.insert(filter, mc) end
	if pc then table.insert(filter, pc) end
	params.FilterDescendantsInstances = filter
	local res = workspace:Raycast(origin, point - origin, params)
	local ok = res == nil
	visCache[key] = { time = now, ok = ok }
	return ok
end

local function updateHighlights(cfg)
	local want = cfg.enabled and cfg.highlight
	if not want then
		for _, h in pairs(highlights) do
			pcall(function() h:Destroy() end)
		end
		highlights = {}
		return
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isAlive(p) and not isEnemyOf(p, cfg.teamCheck) then
			local char = getCharacter(p)
			local root = getRoot(char)
			if root then
				local h = highlights[p.UserId]
				if h and not h.Parent then
					h = nil
				end
				if not h then
					h = Instance.new("Highlight")
					h.FillTransparency = 0.5
					h.OutlineTransparency = 0
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = char
					highlights[p.UserId] = h
				end
				h.FillColor = isEnemyOf(p, cfg.teamCheck) and cfg.colorEnemy or cfg.colorTeam
				h.OutlineColor = Color3.fromRGB(255, 255, 255)
			end
		end
	end
end

local function updateESP()
	if not running then return end
	local cfg = CONFIG.esp
	local cam = getCam()
	local hasDrawing = DrawingLib ~= nil

	-- прячем объекты игроков, которые умерли/вышли
	for key, o in pairs(espCache) do
		local p = Players:GetPlayerByUserId(key)
		if not p or not isAlive(p) then
			hideEspObj(o)
			visCache[key] = nil
		end
	end

	if cfg.enabled and hasDrawing and cam then
		local vp = cam.ViewportSize
		local bottomCenter = Vector2.new(vp.X / 2, vp.Y)
		local camPos = cam.CFrame.Position

		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and isAlive(p) and not isEnemyOf(p, cfg.teamCheck) then
				local char = getCharacter(p)
				local root = getRoot(char)
				local head = getHead(char)
				local hum = getHumanoid(char)
				if root and head and hum then
					local rootPos = root.Position
					local dist = (rootPos - camPos).Magnitude
					local o = ensureEspObjs(p)
					if dist > cfg.maxDistance then
						hideEspObj(o)
					else
						local headVp, headOn = cam:WorldToViewportPoint(head.Position)
						local rootVp, rootOn = cam:WorldToViewportPoint(rootPos)
						if not headOn and not rootOn then
							hideEspObj(o)
						else
							local hp = clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
							local hh = math.abs(headVp.Y - rootVp.Y)
							local bw = math.max(hh * 0.55, 22)
							local tl = Vector2.new(headVp.X - bw / 2, math.min(headVp.Y, rootVp.Y))
							local vis = true
							if cfg.dimBehindWalls then
								vis = checkVisCached(p, rootPos)
							end
							local alpha = vis and 1 or 0.4
							local col = isEnemyOf(p, cfg.teamCheck) and cfg.colorEnemy or cfg.colorTeam

							o.box.Visible = cfg.boxes
							o.box.Color = col
							o.box.Transparency = 1 - alpha
							o.box.Thickness = 1.5
							o.box.Position = tl
							o.box.Size = Vector2.new(bw, hh)

							local hw = math.max(3, bw * 0.08)
							o.hbBg.Visible = cfg.health
							o.hbBg.Position = Vector2.new(tl.X - hw - 3, tl.Y)
							o.hbBg.Size = Vector2.new(hw, hh)
							o.hbBg.Color = Color3.fromRGB(8, 10, 18)
							o.hbBg.Transparency = 0.3

							o.hb.Visible = cfg.health
							o.hb.Position = Vector2.new(tl.X - hw - 3, tl.Y + hh * (1 - hp))
							o.hb.Size = Vector2.new(hw, hh * hp)
							o.hb.Color = Color3.fromHSV(hp * 0.34, 1, 1)
							o.hb.Transparency = 1 - alpha

							o.name.Visible = cfg.names
							o.name.Text = p.Name
							o.name.Color = col
							o.name.Transparency = 1 - alpha
							o.name.Position = Vector2.new(headVp.X, tl.Y - 20)

							o.dist.Visible = cfg.distance
							o.dist.Text = tostring(math.floor(dist)) .. "m"
							o.dist.Color = Color3.fromRGB(180, 195, 220)
							o.dist.Transparency = 1 - alpha
							o.dist.Position = Vector2.new(rootVp.X, rootVp.Y + 6)

							o.tracer.Visible = cfg.tracers
							o.tracer.From = bottomCenter
							o.tracer.To = Vector2.new(rootVp.X, rootVp.Y)
							o.tracer.Color = cfg.colorTracer
							o.tracer.Transparency = 1 - alpha * 0.7
							o.tracer.Thickness = 1.2
						end
					end
				end
			end
		end
	end

	updateHighlights(cfg)
end

-- =============================================================================
-- Notify
-- =============================================================================
local notifyLabel = nil

local function notify(msg)
	if not notifyLabel then return end
	notifyLabel.Text = msg
	notifyLabel.Visible = true
	notifyLabel.TextTransparency = 0
	spawnF(function()
		waitF(2.2)
		if notifyLabel then
			TweenService:Create(notifyLabel, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			waitF(0.45)
			notifyLabel.Visible = false
		end
	end)
end

-- =============================================================================
-- Overlay (FOV circle, lock ring, curve preview)
-- =============================================================================
local fovCircle, lockRing, lockLine
local curveLines = {}
local previewFrame = nil
local fpsLabel = nil
local watermarkFps = nil

local function ensureOverlay()
	if not DrawingLib then return end
	if not fovCircle then
		fovCircle = DrawingLib.new("Circle")
		fovCircle.Filled = true
		fovCircle.Transparency = 0.88
		fovCircle.Thickness = 1.5
		fovCircle.NumSides = 72
		table.insert(drawings, fovCircle)
	end
	if not lockRing then
		lockRing = DrawingLib.new("Circle")
		lockRing.Filled = false
		lockRing.Thickness = 2
		lockRing.NumSides = 48
		lockRing.Color = Color3.fromRGB(167, 139, 250)
		table.insert(drawings, lockRing)
	end
	if not lockLine then
		lockLine = DrawingLib.new("Line")
		lockLine.Thickness = 1
		lockLine.Transparency = 0.55
		lockLine.Color = Color3.fromRGB(167, 139, 250)
		table.insert(drawings, lockLine)
	end
	if #curveLines == 0 then
		for i = 1, 49 do
			local l = DrawingLib.new("Line")
			l.Thickness = 2
			l.Visible = false
			table.insert(curveLines, l)
			table.insert(drawings, l)
		end
	end
end

local curveTimer = 0
local fpsAcc = 0
local fpsSm = 60

local function drawCurvePreview()
	if not previewFrame or not previewFrame.Visible then
		for _, l in ipairs(curveLines) do
			l.Visible = false
		end
		return
	end
	local pos = previewFrame.AbsolutePosition
	local size = previewFrame.AbsoluteSize
	local N = #curveLines
	local pts = {}
	for i = 1, N do
		local t = (i - 1) / (N - 1)
		local y = EASING.apply(CONFIG.aim.easing, CONFIG.aim.easingDirection, t)
		pts[i] = Vector2.new(
			pos.X + 10 + t * (size.X - 20),
			pos.Y + size.Y - 10 - y * (size.Y - 20)
		)
	end
	local acc = accentColor()
	for i = 1, N - 1 do
		local l = curveLines[i]
		l.Visible = true
		l.From = pts[i]
		l.To = pts[i + 1]
		l.Color = acc
		l.Transparency = 0
	end
end

local function updateOverlay(dt)
	if not running then return end
	local cam = getCam()
	if not cam then return end
	if DrawingLib and fovCircle then
		local vp = cam.ViewportSize
		local center = Vector2.new(vp.X / 2, vp.Y / 2)
		fovCircle.Visible = CONFIG.aim.showFov
		fovCircle.Position = center
		fovCircle.Radius = CONFIG.aim.fov
		fovCircle.Color = accentColor()

		local locked = aimState.active and aimState.target ~= nil
		lockRing.Visible = locked
		lockLine.Visible = locked
		if locked and aimState.point then
			local sp, on = cam:WorldToScreenPoint(aimState.point)
			if on then
				local p = Vector2.new(sp.X, sp.Y)
				lockRing.Position = p
				lockRing.Radius = 24
				lockLine.To = p
			end
		end
		lockLine.From = center

		curveTimer = curveTimer + dt
		if curveTimer >= 0.05 then
			curveTimer = 0
			drawCurvePreview()
		end
	end
	fpsAcc = fpsAcc + 1
	if fpsAcc >= 8 then
		fpsAcc = 0
		local fps = tostring(math.floor(fpsSm))
		if fpsLabel then fpsLabel.Text = "FPS " .. fps end
		if watermarkFps then watermarkFps.Text = fps end
	end
end

-- =============================================================================
-- GUI
-- =============================================================================
local gui = nil
local mainFrame = nil
local restoreButton = nil
local buildGui, rebuildGui

local ui = {
	conns = {},
	accentHooks = {},
	accentTexts = {},
	opacityHooks = {},
}

local function on(evt, fn)
	local c = evt:Connect(fn)
	table.insert(ui.conns, c)
	return c
end

local function applyOpacity()
	local op = CONFIG.gui.opacity
	for _, hook in ipairs(ui.opacityHooks) do
		pcall(hook, op)
	end
end

local function applyAccent()
	local acc = accentColor()
	for _, hook in ipairs(ui.accentHooks) do
		pcall(hook, acc)
	end
	for _, lbl in ipairs(ui.accentTexts) do
		lbl.TextColor3 = acc
	end
end

local function makeCorner(f, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = f
	return c
end

local function row(parent)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -24, 0, 34)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function labelIn(parent, text, width)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(0, width or 148, 0, 34)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = Enum.Font.Gotham
	l.TextSize = 13
	l.TextColor3 = C.text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

local function addHeader(parent, text)
	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, -24, 0, 26)
	h.BackgroundTransparency = 1
	h.BorderSizePixel = 0
	h.Font = Enum.Font.GothamBold
	h.TextSize = 13
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Text = text
	h.Parent = parent
	table.insert(ui.accentTexts, h)
	return h
end

local function addNote(parent, text)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -24, 0, 58)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = Enum.Font.Gotham
	l.TextSize = 11
	l.TextColor3 = C.textDim
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end

-- Toggle
local function addToggle(parent, label, path, onChange)
	local r = row(parent)
	labelIn(r, label)
	local btn = Instance.new("Frame")
	btn.Size = UDim2.fromOffset(44, 22)
	btn.Position = UDim2.new(1, -56, 0.5, -11)
	btn.Parent = r
	makeCorner(btn, 11)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = UDim2.new(0, 11, 0.5, 0)
	knob.BackgroundColor3 = Color3.fromRGB(226, 232, 240)
	knob.Parent = btn
	makeCorner(knob, 9)

	local function refresh()
		local v = g(path)
		local acc = accentColor()
		btn.BackgroundColor3 = v and acc or C.panel2
		btn.BorderSizePixel = 1
		btn.BorderColor3 = v and acc or C.stroke
		if v then
			knob.AnchorPoint = Vector2.new(1, 0.5)
			knob.Position = UDim2.new(1, -11, 0.5, 0)
		else
			knob.AnchorPoint = Vector2.new(0, 0.5)
			knob.Position = UDim2.new(0, 11, 0.5, 0)
		end
	end

	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			s(path, not g(path))
			refresh()
			if onChange then pcall(onChange) end
		end
	end)
	table.insert(ui.accentHooks, function() refresh() end)
	refresh()
end

-- Slider
local function addSlider(parent, label, path, min, max, decimals, onChange, fmt)
	local r = row(parent)
	labelIn(r, label)
	local valLabel = Instance.new("TextLabel")
	valLabel.Size = UDim2.new(0, 46, 0, 34)
	valLabel.Position = UDim2.new(1, -52, 0, 0)
	valLabel.BackgroundTransparency = 1
	valLabel.BorderSizePixel = 0
	valLabel.Font = Enum.Font.Code
	valLabel.TextSize = 12
	valLabel.TextColor3 = C.textDim
	valLabel.TextXAlignment = Enum.TextXAlignment.Right
	valLabel.Parent = r

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -210, 0, 6)
	bar.Position = UDim2.new(0, 148, 0.5, -3)
	bar.BackgroundColor3 = C.panel2
	bar.BorderSizePixel = 0
	bar.Parent = r
	makeCorner(bar, 3)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	makeCorner(fill, 3)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(14, 14)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(240, 245, 255)
	knob.BorderSizePixel = 0
	knob.ZIndex = 3
	knob.Parent = bar
	makeCorner(knob, 7)

	local dragging = false
	local function setVal(v, silent)
		v = clamp(v, min, max)
		local m = 10 ^ (decimals or 0)
		v = math.floor(v * m + 0.5) / m
		s(path, v)
		local frac = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(frac, 1)
		knob.Position = UDim2.fromScale(frac, 0.5)
		if fmt then
			valLabel.Text = fmt(v)
		else
			valLabel.Text = tostring(v)
		end
		if not silent and onChange then
			pcall(onChange)
		end
	end

	local function fromPos(pos)
		local rel = pos - bar.AbsolutePosition
		local frac = clamp(rel.X / math.max(1, bar.AbsoluteSize.X), 0, 1)
		setVal(min + (max - min) * frac)
	end

	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			fromPos(input.Position)
		end
	end)
	bar.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			if onChange then pcall(onChange) end
		end
	end)
	on(UIS.InputChanged, function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			fromPos(input.Position)
		end
	end)
	on(UIS.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
			if onChange then pcall(onChange) end
		end
	end)

	table.insert(ui.accentHooks, function(acc)
		fill.BackgroundColor3 = acc
	end)
	setVal(g(path), true)
	return { set = setVal }
end

-- Dropdown
local activeDropdown = nil

local function closeDropdown()
	if activeDropdown then
		pcall(function() activeDropdown.modal:Destroy() end)
		pcall(function() activeDropdown.list:Destroy() end)
		activeDropdown = nil
	end
end

local function addDropdown(parent, label, path, items, onChange, fmt)
	local r = row(parent)
	labelIn(r, label)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -162, 0, 26)
	btn.Position = UDim2.new(0, 148, 0.5, -13)
	btn.BackgroundColor3 = C.panel2
	btn.BorderSizePixel = 1
	btn.BorderColor3 = C.stroke
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 13
	btn.TextColor3 = C.text
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.AutoButtonColor = false
	btn.Parent = r
	makeCorner(btn, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = btn

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.fromOffset(18, 26)
	arrow.Position = UDim2.new(1, -20, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.BorderSizePixel = 0
	arrow.Font = Enum.Font.Gotham
	arrow.TextSize = 13
	arrow.TextColor3 = C.textDim
	arrow.Text = "▾"
	arrow.Parent = btn

	local function refresh()
		local v = g(path)
		if fmt then
			btn.Text = fmt(v)
		else
			btn.Text = tostring(v)
		end
	end

	btn.MouseButton1Click:Connect(function()
		closeDropdown()
		local modal = Instance.new("TextButton")
		modal.BackgroundTransparency = 1
		modal.BorderSizePixel = 0
		modal.Text = ""
		modal.Size = UDim2.fromScale(1, 1)
		modal.ZIndex = 50
		modal.Parent = gui

		local list = Instance.new("Frame")
		list.BackgroundColor3 = C.panel
		list.BorderSizePixel = 1
		list.BorderColor3 = C.stroke
		list.ZIndex = 51
		list.Parent = gui
		makeCorner(list, 8)

		local abs = btn.AbsolutePosition
		local absSize = btn.AbsoluteSize
		local w = math.max(absSize.X, 180)
		local itemH = 26
		local maxItems = 8
		local h = math.min(#items * itemH, maxItems * itemH) + 8
		local x = clamp(abs.X, 4, math.max(4, gui.AbsoluteSize.X - w - 4))
		local y = math.min(abs.Y + absSize.Y + 4, math.max(4, gui.AbsoluteSize.Y - h - 4))
		list.Position = UDim2.fromOffset(x, y)
		list.Size = UDim2.fromOffset(w, h)

		for i, item in ipairs(items) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -8, 0, itemH - 2)
			b.Position = UDim2.new(0, 4, 0, 4 + (i - 1) * itemH)
			b.BackgroundColor3 = C.panel2
			b.BackgroundTransparency = 0.25
			b.BorderSizePixel = 0
			b.Font = Enum.Font.Gotham
			b.TextSize = 13
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.AutoButtonColor = false
			b.Parent = list
			makeCorner(b, 6)
			local sel = tostring(g(path)) == tostring(item)
			b.TextColor3 = sel and accentColor() or C.text
			b.Text = (sel and "✓ " or "") .. tostring(item)
			b.MouseButton1Click:Connect(function()
				s(path, item)
				refresh()
				closeDropdown()
				if onChange then pcall(onChange) end
			end)
		end

		modal.MouseButton1Click:Connect(closeDropdown)
		activeDropdown = { modal = modal, list = list }
	end)

	table.insert(ui.accentHooks, function() refresh() end)
	refresh()
end

-- Keybind
local waitingKeybind = false

local function addKeybind(parent, label, path, onChange)
	local r = row(parent)
	labelIn(r, label)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -162, 0, 26)
	btn.Position = UDim2.new(0, 148, 0.5, -13)
	btn.BackgroundColor3 = C.panel2
	btn.BorderSizePixel = 1
	btn.BorderColor3 = C.stroke
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 13
	btn.TextColor3 = C.text
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.AutoButtonColor = false
	btn.Parent = r
	makeCorner(btn, 8)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = btn

	local function refresh()
		btn.Text = fmtKey(g(path))
	end

	btn.MouseButton1Click:Connect(function()
		closeDropdown()
		if waitingKeybind then return end
		waitingKeybind = true
		btn.Text = "... нажми клавишу ..."
		btn.TextColor3 = accentColor()
	end)

	on(UIS.InputBegan, function(input)
		if not waitingKeybind then return end
		if UIS:GetFocusedTextBox() then return end
		local key = nil
		if input.UserInputType == Enum.UserInputType.Keyboard then
			if input.KeyCode ~= Enum.KeyCode.Unknown then
				key = input.KeyCode.Name
			end
		else
			local n = input.UserInputType.Name
			if n == "MouseButton1" or n == "MouseButton2" or n == "MouseButton3"
				or n == "MouseButton4" or n == "MouseButton5" then
				key = n
			end
		end
		if key then
			waitingKeybind = false
			s(path, key)
			btn.TextColor3 = C.text
			refresh()
			if onChange then pcall(onChange) end
			notify("Клавиша: " .. fmtKey(key))
		end
	end)

	table.insert(ui.accentHooks, function() refresh() end)
	refresh()
end

-- Swatches (цвет)
local function addSwatches(parent, label, path, colors, onChange)
	local r = row(parent)
	labelIn(r, label)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, -162, 0, 34)
	holder.Position = UDim2.new(0, 148, 0, 0)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Parent = r
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	local buttons = {}
	for i, col in ipairs(colors) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(22, 22)
		b.BackgroundColor3 = col
		b.BorderSizePixel = 1
		b.BorderColor3 = C.stroke
		b.AutoButtonColor = false
		b.Text = ""
		b.LayoutOrder = i
		b.Parent = holder
		makeCorner(b, 6)
		b.MouseButton1Click:Connect(function()
			s(path, col)
			refresh()
			if onChange then pcall(onChange) end
		end)
		table.insert(buttons, b)
	end

	local function refresh()
		local cur = g(path)
		for i, col in ipairs(colors) do
			buttons[i].BorderColor3 = (col == cur) and Color3.fromRGB(255, 255, 255) or C.stroke
			buttons[i].BorderSizePixel = (col == cur) and 2 or 1
		end
	end
	table.insert(ui.accentHooks, function() refresh() end)
	refresh()
end

-- Accent swatches (по имени пресета)
local function addAccentSwatches(parent, label)
	local r = row(parent)
	labelIn(r, label)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, -162, 0, 34)
	holder.Position = UDim2.new(0, 148, 0, 0)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Parent = r
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder

	local buttons = {}
	for i, a in ipairs(ACCENTS) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(22, 22)
		b.BackgroundColor3 = a.Color
		b.BorderSizePixel = 1
		b.BorderColor3 = C.stroke
		b.AutoButtonColor = false
		b.Text = ""
		b.LayoutOrder = i
		b.Parent = holder
		makeCorner(b, 6)
		b.MouseButton1Click:Connect(function()
			CONFIG.gui.accent = a.Name
			refresh()
			applyAccent()
		end)
		table.insert(buttons, b)
	end

	local function refresh()
		local cur = CONFIG.gui.accent
		for i, a in ipairs(ACCENTS) do
			buttons[i].BorderColor3 = (a.Name == cur) and Color3.fromRGB(255, 255, 255) or C.stroke
			buttons[i].BorderSizePixel = (a.Name == cur) and 2 or 1
		end
	end
	table.insert(ui.accentHooks, function() refresh() end)
	refresh()
end

-- Button
local function addButton(parent, text, onClick, danger)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -24, 0, 30)
	b.BackgroundColor3 = danger and C.bad or C.panel2
	b.BorderSizePixel = 1
	b.BorderColor3 = danger and C.bad or C.stroke
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.AutoButtonColor = false
	b.Parent = parent
	makeCorner(b, 8)
	b.MouseButton1Click:Connect(onClick)
	if not danger then
		table.insert(ui.accentHooks, function(acc)
			b.BorderColor3 = acc
		end)
	end
	return b
end

-- =============================================================================
-- Build GUI
-- =============================================================================
local pages = {}
local pageButtons = {}

local function switchPage(name)
	for k, page in pairs(pages) do
		page.Visible = (k == name)
	end
	for k, b in pairs(pageButtons) do
		b.ind.Visible = (k == name)
		b.lbl.TextColor3 = (k == name) and accentColor() or C.textDim
	end
end

buildGui = function()
	-- отключаем старые глобальные коннекты и закрываем дропдаун
	for _, c in ipairs(ui.conns) do
		pcall(function() c:Disconnect() end)
	end
	ui.conns = {}
	closeDropdown()

	if mainFrame then mainFrame:Destroy() end
	if restoreButton then restoreButton:Destroy() end
	if watermarkFrame then watermarkFrame:Destroy() end
	if notifyLabel then notifyLabel:Destroy() end

	ui.accentHooks = {}
	ui.accentTexts = {}
	ui.opacityHooks = {}
	pages = {}
	pageButtons = {}
	previewFrame = nil
	fpsLabel = nil
	watermarkFps = nil
	notifyLabel = nil
	statusTarget = nil
	statusDist = nil

	local function panel(f)
		f.BackgroundColor3 = C.panel
		f.BorderSizePixel = 0
		table.insert(ui.opacityHooks, function(op)
			f.BackgroundTransparency = 1 - op
		end)
		return f
	end

	-- ================= MAIN FRAME =================
	mainFrame = Instance.new("Frame")
	mainFrame.Size = UDim2.fromOffset(430, 545)
	mainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	mainFrame.Position = UDim2.fromScale(0.5, 0.5)
	mainFrame.BackgroundColor3 = C.panel
	mainFrame.BorderSizePixel = 1
	mainFrame.BorderColor3 = C.stroke
	mainFrame.Parent = gui
	makeCorner(mainFrame, 10)
	table.insert(ui.opacityHooks, function(op)
		mainFrame.BackgroundTransparency = 1 - op
	end)

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = CONFIG.gui.scale
	uiScale.Parent = mainFrame

	-- фон-паттерн
	local bgImg = Instance.new("ImageLabel")
	bgImg.Size = UDim2.fromScale(1, 1)
	bgImg.BackgroundTransparency = 1
	bgImg.BorderSizePixel = 0
	bgImg.ZIndex = 0
	bgImg.Image = imgUrl("bg-pattern") or ""
	bgImg.ScaleType = Enum.ScaleType.Tile
	bgImg.TileSize = UDim2.fromOffset(128, 128)
	bgImg.ImageTransparency = 0.8
	bgImg.Visible = CONFIG.gui.bgPattern
	bgImg.Parent = mainFrame

	-- ================= TITLE BAR =================
	local titleBar = Instance.new("Frame")
	titleBar.Size = UDim2.new(1, 0, 0, 42)
	titleBar.BackgroundTransparency = 1
	titleBar.BorderSizePixel = 0
	titleBar.Parent = mainFrame

	local logoImg = Instance.new("ImageLabel")
	logoImg.Size = UDim2.fromOffset(26, 26)
	logoImg.Position = UDim2.new(0, 12, 0.5, -13)
	logoImg.BackgroundTransparency = 1
	logoImg.BorderSizePixel = 0
	logoImg.Image = imgUrl("logo") or ""
	logoImg.Parent = titleBar

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0, 120, 0, 42)
	titleLbl.Position = UDim2.new(0, 46, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.BorderSizePixel = 0
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 17
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Text = "AIMHUB"
	titleLbl.Parent = titleBar
	table.insert(ui.accentTexts, titleLbl)

	local verLbl = Instance.new("TextLabel")
	verLbl.Size = UDim2.new(0, 60, 0, 42)
	verLbl.Position = UDim2.new(0, 128, 0, 0)
	verLbl.BackgroundTransparency = 1
	verLbl.BorderSizePixel = 0
	verLbl.Font = Enum.Font.Gotham
	verLbl.TextSize = 11
	verLbl.TextColor3 = C.textDim
	verLbl.TextXAlignment = Enum.TextXAlignment.Left
	verLbl.TextYAlignment = Enum.TextYAlignment.Center
	verLbl.Text = "v" .. VERSION
	verLbl.Parent = titleBar

	-- minimize / close
	local function makeIconBtn(x, icon, onClick)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(28, 28)
		b.Position = UDim2.new(1, -(36 + x * 34), 0.5, -14)
		b.BackgroundColor3 = C.panel2
		b.BorderSizePixel = 0
		b.Text = ""
		b.AutoButtonColor = false
		b.Parent = titleBar
		makeCorner(b, 8)
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(14, 14)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.Image = imgUrl(icon) or ""
		img.Parent = b
		b.MouseButton1Click:Connect(onClick)
		return b
	end

	makeIconBtn(1, "icon-minimize", function()
		mainFrame.Visible = false
		if restoreButton then restoreButton.Visible = true end
	end)
	makeIconBtn(0, "icon-close", function()
		unload()
	end)

	-- drag
	local drag = nil
	titleBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = {
				offset = input.Position - Vector2.new(mainFrame.AbsolutePosition.X, mainFrame.AbsolutePosition.Y),
			}
		end
	end)
	titleBar.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = nil
		end
	end)
	on(UIS.InputChanged, function(input)
		if drag and input.UserInputType == Enum.UserInputType.MouseMovement then
			local vp = UIS:GetScreenResolution()
			local x = clamp(input.Position.X - drag.offset.X, -mainFrame.AbsoluteSize.X + 80, vp.X - 60)
			local y = clamp(input.Position.Y - drag.offset.Y, 0, vp.Y - 40)
			mainFrame.Position = UDim2.fromOffset(x, y)
		end
	end)
	on(UIS.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = nil
		end
	end)

	-- ================= TAB BAR =================
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -24, 0, 40)
	tabBar.Position = UDim2.new(0, 12, 0, 44)
	tabBar.BackgroundColor3 = C.panel2
	tabBar.BorderSizePixel = 0
	tabBar.Parent = mainFrame
	makeCorner(tabBar, 8)
	panel(tabBar)

	local TAB_ICONS = {
		Aim = "icon-aim",
		Easing = "icon-easing",
		ESP = "icon-esp",
		Visuals = "icon-visuals",
	}
	local tabNames = { "Aim", "Easing", "ESP", "Visuals" }
	for i, name in ipairs(tabNames) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0.25, 0, 1, 0)
		b.Position = UDim2.new(0.25 * (i - 1), 0, 0, 0)
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		b.Text = ""
		b.AutoButtonColor = false
		b.Parent = tabBar

		local icon = Instance.new("ImageLabel")
		icon.Size = UDim2.fromOffset(18, 18)
		icon.Position = UDim2.new(0, 8, 0.5, -9)
		icon.BackgroundTransparency = 1
		icon.BorderSizePixel = 0
		icon.Image = imgUrl(TAB_ICONS[name]) or ""
		icon.Parent = b

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -30, 1, 0)
		lbl.Position = UDim2.new(0, 30, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 12
		lbl.TextColor3 = C.textDim
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Text = name:upper()
		lbl.Parent = b

		local ind = Instance.new("Frame")
		ind.Size = UDim2.new(0.8, 0, 0, 2)
		ind.Position = UDim2.new(0.1, 0, 1, -2)
		ind.BackgroundColor3 = accentColor()
		ind.BorderSizePixel = 0
		ind.Visible = false
		ind.Parent = b
		makeCorner(ind, 1)

		b.MouseButton1Click:Connect(function()
			switchPage(name)
		end)
		pageButtons[name] = { ind = ind, lbl = lbl }
		table.insert(ui.accentHooks, function(acc)
			ind.BackgroundColor3 = acc
		end)
	end

	-- ================= PAGES =================
	local pageContainer = Instance.new("Frame")
	pageContainer.Size = UDim2.new(1, 0, 1, -128)
	pageContainer.Position = UDim2.new(0, 0, 0, 86)
	pageContainer.BackgroundTransparency = 1
	pageContainer.BorderSizePixel = 0
	pageContainer.Parent = mainFrame

	local function newPage()
		local sf = Instance.new("ScrollingFrame")
		sf.Size = UDim2.fromScale(1, 1)
		sf.BackgroundTransparency = 1
		sf.BorderSizePixel = 0
		sf.ScrollBarThickness = 4
		sf.ScrollBarImageColor3 = C.stroke
		sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
		sf.CanvasSize = UDim2.fromOffset(0, 400)
		sf.Visible = false
		sf.Parent = pageContainer
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 16)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = sf
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 4)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = sf
		return sf
	end

	-- ============ AIM PAGE ============
	local aimPage = newPage()
	pages.Aim = aimPage
	addHeader(aimPage, "AIMBOT")
	addToggle(aimPage, "Enabled", "aim.enabled")
	addKeybind(aimPage, "Keybind", "aim.keybind")
	addDropdown(aimPage, "Key Mode", "aim.keyMode", { "Hold", "Toggle" })
	addDropdown(aimPage, "Aim Mode", "aim.mode", { "Camera", "Mouse" })
	addSlider(aimPage, "FOV Radius", "aim.fov", 10, 500, 0)
	addToggle(aimPage, "Show FOV Circle", "aim.showFov")
	addSlider(aimPage, "Smoothness", "aim.smoothness", 1, 100, 0)
	addSlider(aimPage, "Prediction", "aim.prediction", 0, 1, 2)
	addToggle(aimPage, "Sticky Aim", "aim.sticky")
	addSlider(aimPage, "Sticky FOV x", "aim.stickyMult", 1, 3, 2)
	addDropdown(aimPage, "Hitpart", "aim.hitpart", HITPARTS)
	addSlider(aimPage, "Max Distance", "aim.maxDistance", 20, 1000, 0, nil, function(v) return tostring(math.floor(v)) .. "m" end)
	addToggle(aimPage, "Team Check", "aim.teamCheck")
	addToggle(aimPage, "Visible Check", "aim.visibleCheck")
	addSlider(aimPage, "Extra Shake", "aim.shake", 0, 100, 0)
	addSlider(aimPage, "Mouse Sens", "aim.mouseSens", 0.05, 1, 2)
	addNote(aimPage, "Camera mode наводит камеру напрямую, Mouse mode двигает мышь (mousemoverel) — для шутеров от первого лица.")

	-- ============ EASING PAGE ============
	local easingPage = newPage()
	pages.Easing = easingPage
	addHeader(easingPage, "EASING — 20 стилей")
	addDropdown(easingPage, "Style", "aim.easing", EASING.order)
	addDropdown(easingPage, "Direction", "aim.easingDirection", { "In", "Out", "InOut" })
	addSlider(easingPage, "Shizo Strength", "aim.shizoStrength", 5, 100, 0)
	addSlider(easingPage, "Shizo Speed", "aim.shizoSpeed", 1, 5, 1)
	addNote(easingPage, "Shizo / Wave / Spiral / Jitter — кастомные стили: камера дёргается вокруг цели (влево-вправо) и сходится точно в точку, так что выстрелы всё равно попадают.")
	local prevFrame = Instance.new("Frame")
	prevFrame.Size = UDim2.new(1, -24, 0, 130)
	prevFrame.BackgroundColor3 = C.panel2
	prevFrame.BorderSizePixel = 1
	prevFrame.BorderColor3 = C.stroke
	prevFrame.Parent = easingPage
	makeCorner(prevFrame, 8)
	previewFrame = prevFrame
	local prevTitle = Instance.new("TextLabel")
	prevTitle.Size = UDim2.new(1, -12, 0, 20)
	prevTitle.Position = UDim2.new(0, 6, 0, 4)
	prevTitle.BackgroundTransparency = 1
	prevTitle.BorderSizePixel = 0
	prevTitle.Font = Enum.Font.Gotham
	prevTitle.TextSize = 11
	prevTitle.TextColor3 = C.textDim
	prevTitle.Text = "Превью кривой (время → прогресс)"
	prevTitle.Parent = prevFrame

	-- ============ ESP PAGE ============
	local espPage = newPage()
	pages.ESP = espPage
	addHeader(espPage, "ESP")
	addToggle(espPage, "Enabled", "esp.enabled")
	addToggle(espPage, "Boxes", "esp.boxes")
	addToggle(espPage, "Tracers", "esp.tracers")
	addToggle(espPage, "Names", "esp.names")
	addToggle(espPage, "Health Bar", "esp.health")
	addToggle(espPage, "Distance", "esp.distance")
	addToggle(espPage, "Dim Behind Walls", "esp.dimBehindWalls")
	addToggle(espPage, "Highlight (glow)", "esp.highlight")
	addToggle(espPage, "Team Check", "esp.teamCheck")
	addSlider(espPage, "Max Distance", "esp.maxDistance", 20, 1000, 0, nil, function(v) return tostring(math.floor(v)) .. "m" end)
	addSwatches(espPage, "Enemy Color", "esp.colorEnemy", SWATCHES)
	addSwatches(espPage, "Team Color", "esp.colorTeam", SWATCHES)
	addSwatches(espPage, "Tracer Color", "esp.colorTracer", SWATCHES)
	addNote(espPage, "Рисование идёт через Drawing (есть в большинстве экзекуторов). Highlight — обычный Roblox-инстанс, работает везде.")

	-- ============ VISUALS PAGE ============
	local visPage = newPage()
	pages.Visuals = visPage
	addHeader(visPage, "GUI")
	addAccentSwatches(visPage, "Accent")
	addSlider(visPage, "GUI Scale", "gui.scale", 0.7, 1.3, 2, function()
		uiScale.Scale = CONFIG.gui.scale
	end)
	addSlider(visPage, "Opacity", "gui.opacity", 0.55, 1, 2, function()
		applyOpacity()
	end)
	addToggle(visPage, "Watermark", "gui.watermark", function()
		if watermarkFrame then
			watermarkFrame.Visible = CONFIG.gui.watermark
		end
	end)
	addToggle(visPage, "BG Pattern", "gui.bgPattern", function()
		bgImg.Visible = CONFIG.gui.bgPattern
	end)
	addHeader(visPage, "CONFIG")
	addButton(visPage, "Save Config", function()
		if saveConfig() then
			notify("Конфиг сохранён")
		else
			notify("Нет writefile — сохранить нельзя")
		end
	end)
	addButton(visPage, "Load Config", function()
		if loadConfig() then
			rebuildGui()
			notify("Конфиг загружен")
		else
			notify("Конфиг не найден")
		end
	end)
	addButton(visPage, "Reset Config", function()
		resetConfig()
		rebuildGui()
		notify("Настройки сброшены")
	end)
	addHeader(visPage, "DANGER ZONE")
	addButton(visPage, "Unload Script", function()
		unload()
	end, true)

	-- ================= STATUS BAR =================
	local statusBar = Instance.new("Frame")
	statusBar.Size = UDim2.new(1, -24, 0, 30)
	statusBar.Position = UDim2.new(0, 12, 1, -38)
	statusBar.BackgroundColor3 = C.panel2
	statusBar.BorderSizePixel = 0
	statusBar.Parent = mainFrame
	makeCorner(statusBar, 8)
	panel(statusBar)

	local function statusLabel(x, w, align)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(0, w, 0, 30)
		l.Position = UDim2.new(0, x, 0, 0)
		l.BackgroundTransparency = 1
		l.BorderSizePixel = 0
		l.Font = Enum.Font.Code
		l.TextSize = 11
		l.TextColor3 = C.textDim
		l.TextXAlignment = align
		l.Text = ""
		l.Parent = statusBar
		return l
	end
	statusTarget = statusLabel(10, 200, Enum.TextXAlignment.Left)
	statusDist = statusLabel(200, 100, Enum.TextXAlignment.Left)
	fpsLabel = statusLabel(10, 60, Enum.TextXAlignment.Right)
	fpsLabel.Position = UDim2.new(1, -70, 0, 0)

	-- ================= NOTIFY =================
	notifyLabel = Instance.new("TextLabel")
	notifyLabel.Size = UDim2.new(1, -60, 0, 24)
	notifyLabel.Position = UDim2.new(0, 30, 0, 8)
	notifyLabel.BackgroundColor3 = C.panel2
	notifyLabel.BackgroundTransparency = 0.15
	notifyLabel.BorderSizePixel = 1
	notifyLabel.BorderColor3 = C.stroke
	notifyLabel.Font = Enum.Font.Gotham
	notifyLabel.TextSize = 12
	notifyLabel.TextColor3 = C.text
	notifyLabel.Visible = false
	notifyLabel.ZIndex = 60
	notifyLabel.Parent = gui
	makeCorner(notifyLabel, 8)
	table.insert(ui.opacityHooks, function(op)
		notifyLabel.BackgroundTransparency = 1 - op * 0.85
	end)

	-- ================= WATERMARK =================
	watermarkFrame = Instance.new("Frame")
	watermarkFrame.Size = UDim2.fromOffset(190, 30)
	watermarkFrame.Position = UDim2.new(0, 12, 0, 12)
	watermarkFrame.BackgroundColor3 = C.panel
	watermarkFrame.BackgroundTransparency = 0.2
	watermarkFrame.BorderSizePixel = 1
	watermarkFrame.BorderColor3 = C.stroke
	watermarkFrame.Visible = CONFIG.gui.watermark
	watermarkFrame.Parent = gui
	makeCorner(watermarkFrame, 8)
	local wmIcon = Instance.new("ImageLabel")
	wmIcon.Size = UDim2.fromOffset(16, 16)
	wmIcon.Position = UDim2.new(0, 7, 0.5, -8)
	wmIcon.BackgroundTransparency = 1
	wmIcon.BorderSizePixel = 0
	wmIcon.Image = imgUrl("logo") or ""
	wmIcon.Parent = watermarkFrame
	local wmText = Instance.new("TextLabel")
	wmText.Size = UDim2.new(1, -90, 1, 0)
	wmText.Position = UDim2.new(0, 28, 0, 0)
	wmText.BackgroundTransparency = 1
	wmText.BorderSizePixel = 0
	wmText.Font = Enum.Font.GothamBold
	wmText.TextSize = 12
	wmText.TextXAlignment = Enum.TextXAlignment.Left
	wmText.Text = "AIMHUB"
	wmText.Parent = watermarkFrame
	table.insert(ui.accentTexts, wmText)
	watermarkFps = Instance.new("TextLabel")
	watermarkFps.Size = UDim2.new(0, 54, 1, 0)
	watermarkFps.Position = UDim2.new(1, -60, 0, 0)
	watermarkFps.BackgroundTransparency = 1
	watermarkFps.BorderSizePixel = 0
	watermarkFps.Font = Enum.Font.Code
	watermarkFps.TextSize = 11
	watermarkFps.TextColor3 = C.textDim
	watermarkFps.TextXAlignment = Enum.TextXAlignment.Right
	watermarkFps.Text = ""
	watermarkFps.Parent = watermarkFrame

	-- ================= RESTORE BUTTON =================
	restoreButton = Instance.new("TextButton")
	restoreButton.Size = UDim2.fromOffset(34, 34)
	restoreButton.Position = UDim2.new(1, -46, 0, 12)
	restoreButton.BackgroundColor3 = C.panel
	restoreButton.BackgroundTransparency = 0.2
	restoreButton.BorderSizePixel = 1
	restoreButton.BorderColor3 = C.stroke
	restoreButton.Text = ""
	restoreButton.AutoButtonColor = false
	restoreButton.Visible = false
	restoreButton.Parent = gui
	makeCorner(restoreButton, 9)
	local ri = Instance.new("ImageLabel")
	ri.Size = UDim2.fromOffset(18, 18)
	ri.Position = UDim2.fromScale(0.5, 0.5)
	ri.AnchorPoint = Vector2.new(0.5, 0.5)
	ri.BackgroundTransparency = 1
	ri.BorderSizePixel = 0
	ri.Image = imgUrl("logo") or ""
	ri.Parent = restoreButton
	restoreButton.MouseButton1Click:Connect(function()
		restoreButton.Visible = false
		mainFrame.Visible = true
	end)

	-- toggle-mode хендлер клавиши (Hold обрабатывается в updateAim)
	on(UIS.InputBegan, function(input)
		if waitingKeybind then return end
		if CONFIG.aim.keyMode == "Toggle" and inputMatches(input, CONFIG.aim.keybind) then
			aimState.toggled = not aimState.toggled
		end
	end)

	switchPage("Aim")
	applyAccent()
	applyOpacity()
end

rebuildGui = buildGui

-- =============================================================================
-- Status loop
-- =============================================================================
local function statusLoop()
	while running do
		if statusTarget then
			local t = aimState.target
			statusTarget.Text = "TARGET: " .. (t and t.Name or "—")
		end
		if statusDist then
			statusDist.Text = "DIST: " .. tostring(math.floor(aimState.dist))
		end
		waitF(0.15)
	end
end

-- =============================================================================
-- Unload
-- =============================================================================
unload = function()
	if not running then return end
	running = false
	restoreCamera()
	for _, d in ipairs(drawings) do
		pcall(function() d:Remove() end)
	end
	drawings = {}
	for _, h in pairs(highlights) do
		pcall(function() h:Destroy() end)
	end
	highlights = {}
	for _, c in ipairs(ui.conns) do
		pcall(function() c:Disconnect() end)
	end
	ui.conns = {}
	waitingKeybind = false
	pcall(saveConfig)
	if gui then
		pcall(function() gui:Destroy() end)
	end
end

-- =============================================================================
-- Init
-- =============================================================================
local function init()
	loadConfig()

	local ok, sg = pcall(function()
		return Instance.new("ScreenGui")
	end)
	if not ok then return end
	sg.Name = "AimHub"
	sg.IgnoreGuiInset = true
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 999
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local ok2 = pcall(function()
		sg.Parent = game:GetService("CoreGui")
	end)
	if not ok2 then
		sg.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
	gui = sg

	loadImages()
	ensureOverlay()
	buildGui()

	spawnF(statusLoop)

	local renderConn = RunService.RenderStepped:Connect(function(dt)
		fpsSm = fpsSm * 0.9 + (1 / math.max(dt, 0.0001)) * 0.1
		updateAim(dt)
		updateESP()
		updateOverlay(dt)
	end)
	table.insert(ui.conns, renderConn)
end

spawnF(init)
