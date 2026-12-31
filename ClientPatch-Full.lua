--!nocheck
-- ClientPatch Full v4 - Steal a Brainrot / Real Executor (PC)
-- Capas: hook de Kick + identidad 2 + barrido CoreGui + artefactos + remotes del AC
--        + desactivar sin destruir + patrones + queue_on_teleport + auto-rejoin
-- INSTALAR EN autoexec. Inyectar en la pantalla de carga.
-- Teclas: RightShift parche | Ctrl camuflaje | Alt auto-rejoin

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local VERBOSE = false
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- =========================================================
-- 1) Cachear toda la API ANTES de ocultarla
-- =========================================================
local API_GLOBAL = {
	"getgenv", "identifyexecutor", "getexecutorname", "gethui", "getrawmetatable",
	"hookfunction", "hookmetamethod", "getnamecallmethod", "checkcaller", "newcclosure",
	"setreadonly", "isreadonly", "clonefunction", "islclosure", "iscclosure",
	"getrenv", "getsenv", "getreg", "getgc", "getinstances", "getnilinstances",
	"getscripts", "getloadedmodules", "getrunningscripts", "getcallingscript",
	"getconnections", "getcustomasset", "firetouchinterest", "fireclickdetector",
	"fireproximityprompt", "queue_on_teleport", "setclipboard", "writefile", "readfile",
	"isfile", "makefolder", "listfiles", "protectgui", "syn_protect_gui", "setfpscap",
	"getthreadidentity", "setthreadidentity", "request", "http_request", "syn",
	"secure_call", "is_synapse_function", "is_protosmashed_function", "is_sirhurt_closure",
	"getscriptclosure", "decompile", "compareinstances", "getproperty", "setproperty",
	"cloneref", "getcallbackvalue", "KRNL_LOADED", "SYN_INJECTED", "__DEV__",
	"Real", "realexecutor", "__REAL",
}
local API_DEBUG = { "getinfo", "getupvalue", "setupvalue", "getupvalues",
	"getconstants", "getregistry", "getprotos", "getstack" }

local function leer(t, k)
	local ok, v = pcall(function() return t[k] end)
	return ok and v or nil
end

local tablas = {}
pcall(function() table.insert(tablas, _G) end)
pcall(function() local e = getfenv(0); if type(e) == "table" then table.insert(tablas, e) end end)
pcall(function() local e = getfenv(1); if type(e) == "table" then table.insert(tablas, e) end end)
pcall(function() if type(shared) == "table" then table.insert(tablas, shared) end end)

local cache, cacheDebug = {}, {}
local okG, g = pcall(function() return leer(_G, "getgenv") end)
local genv = (_G and _G.__clientPatchData and _G) or ((okG and type(g) == "function" and select(2, pcall(g))) or _G)

if _G.__clientPatchData then
	pcall(function() _G.__clientPatchData.restaurar() end)
	pcall(function() if _G.__clientPatch then _G.__clientPatch:Destroy() end end)
	_G.__clientPatch, _G.__clientPatchData = nil, nil
end

for _, t in ipairs(tablas) do
	for _, n in ipairs(API_GLOBAL) do
		local v = leer(t, n)
		if v ~= nil and cache[n] == nil then cache[n] = v end
	end
	local d = leer(t, "debug")
	if type(d) == "table" then
		for _, n in ipairs(API_DEBUG) do
			local v = leer(d, n)
			if v ~= nil and cacheDebug[n] == nil then cacheDebug[n] = v end
		end
	end
end

local function identidad(n)
	if type(cache.setthreadidentity) == "function" then pcall(cache.setthreadidentity, n) end
end

local function comoEjecutor(fn, ...)
	if type(cache.setthreadidentity) == "function" then pcall(cache.setthreadidentity, 8) end
	local ok, a, b = pcall(fn, ...)
	identidad(2)
	if ok then return a, b end
end

local function ref(x)
	if type(cache.cloneref) == "function" then
		local ok, c = pcall(cache.cloneref, x)
		if ok and typeof(c) == "Instance" then return c end
	end
	return x
end

local function ocultar()
	for _, t in ipairs(tablas) do
		for _, n in ipairs(API_GLOBAL) do pcall(function() t[n] = nil end) end
	end
	local d = leer(_G, "debug")
	if type(d) == "table" then
		for _, n in ipairs(API_DEBUG) do pcall(function() d[n] = nil end) end
	end
end

local function restaurar()
	for _, t in ipairs(tablas) do
		for n, v in pairs(cache) do pcall(function() t[n] = v end) end
	end
	local d = leer(_G, "debug")
	if type(d) == "table" then
		for n, v in pairs(cacheDebug) do pcall(function() d[n] = v end) end
	end
end

-- =========================================================
-- 2) Estado y contadores
-- =========================================================
local parcheOn, camuflajeOn, autoRejoin = false, false, true
local neutralizados = 0
local conexiones = {}
local reconectando = false
local refsOriginales = {}

local registrar
do
	local contadorLabel
	registrar = function(t)
		neutralizados += 1
		if contadorLabel then contadorLabel.Text = "Neutralizados: " .. neutralizados end
		if VERBOSE then print(t) end
	end
	_G.__cpSetLabel = function(l) contadorLabel = l end
end

-- =========================================================
-- 3) Reinyeccion automatica
-- =========================================================
local RUTAS = {
	"ClientPatch-Full.lua",
	"autoexec/ClientPatch-Full.lua",
	"AutoExec/ClientPatch-Full.lua",
	"ClientPatch-AntiKick.lua",
	"autoexec/ClientPatch-AntiKick.lua",
}

local function reencolar()
	if type(cache.queue_on_teleport) ~= "function" then return end
	if type(cache.readfile) ~= "function" then return end
	for _, r in ipairs(RUTAS) do
		local ok, src = pcall(cache.readfile, r)
		if ok and type(src) == "string" and #src > 300 then
			pcall(cache.queue_on_teleport, "loadstring(" .. string.format("%q", src) .. ")()")
			return
		end
	end
end
comoEjecutor(reencolar)

-- =========================================================
-- 4) Auto-rejoin al mismo servidor
-- =========================================================
local function reincorporar()
	if not autoRejoin or reconectando then return end
	reconectando = true
	task.spawn(function()
		for i = 1, 8 do
			task.wait(i == 1 and 0.35 or 0.9)
			local ok = pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
			end)
			if ok then return end
		end
		task.wait(1.5)
		pcall(function() TeleportService:Teleport(game.PlaceId, player) end)
	end)
end

-- =========================================================
-- 5) Hook de Kick: tragarse la expulsion
-- =========================================================
local hookPuesto = false

local function ponerHook()
	if hookPuesto then return end
	if type(cache.hookmetamethod) ~= "function" or type(cache.getrawmetatable) ~= "function" then return end
	if type(cache.getnamecallmethod) ~= "function" then return end

	local okMt, mt = pcall(cache.getrawmetatable, game)
	if not okMt or type(mt) ~= "table" then return end
	local original = mt.__namecall
	if type(original) ~= "function" then return end

	local cuerpo = function(self, ...)
		local okM, metodo = pcall(cache.getnamecallmethod)
		if okM and metodo == "Kick" then
			task.spawn(reincorporar)
			return nil
		end
		return original(self, ...)
	end

	local fn = cuerpo
	if type(cache.newcclosure) == "function" then
		local okN, envuelto = pcall(cache.newcclosure, cuerpo)
		if okN and type(envuelto) == "function" then fn = envuelto end
	end

	hookPuesto = pcall(cache.hookmetamethod, game, "__namecall", fn)
end

local function quitarHook()
	if not hookPuesto then return end
	if type(cache.hookmetamethod) ~= "function" or type(cache.getrawmetatable) ~= "function" then return end
	local okMt, mt = pcall(cache.getrawmetatable, game)
	if not okMt or type(mt) ~= "table" then return end
	local original = mt.__namecall
	if type(original) ~= "function" then return end
	pcall(cache.hookmetamethod, game, "__namecall", original)
	hookPuesto = false
end

-- =========================================================
-- 6) Interfaz (antes de bajar la identidad)
-- =========================================================
local coreGui = nil
local okCG, cg = pcall(function() return game:GetService("CoreGui") end)
if okCG then coreGui = cg end

local contenedor = playerGui
if type(cache.gethui) == "function" then
	local okH, h = pcall(cache.gethui)
	if okH and typeof(h) == "Instance" then contenedor = h end
end

local gui = Instance.new("ScreenGui")
gui.Name = "ClientPatch"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = contenedor
_G.__clientPatch = gui

if type(cache.protectgui) == "function" then
	pcall(cache.protectgui, gui)
elseif type(cache.syn_protect_gui) == "function" then
	pcall(cache.syn_protect_gui, gui)
end

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 228, 0, 214)
frame.Position = UDim2.new(0, 20, 0, 20)
frame.BackgroundColor3 = Color3.fromRGB(26, 26, 31)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui

local fc = Instance.new("UICorner")
fc.CornerRadius = UDim.new(0, 10)
fc.Parent = frame

local titulo = Instance.new("TextLabel")
titulo.Size = UDim2.new(1, -20, 0, 26)
titulo.Position = UDim2.new(0, 10, 0, 6)
titulo.BackgroundTransparency = 1
titulo.Text = "AntiKick Full"
titulo.TextColor3 = Color3.new(1, 1, 1)
titulo.Font = Enum.Font.GothamBold
titulo.TextSize = 15
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.Parent = frame

local contador = Instance.new("TextLabel")
contador.Size = UDim2.new(1, -20, 0, 18)
contador.Position = UDim2.new(0, 10, 0, 32)
contador.BackgroundTransparency = 1
contador.Text = "Neutralizados: 0"
contador.TextColor3 = Color3.fromRGB(170, 170, 180)
contador.Font = Enum.Font.Gotham
contador.TextSize = 12
contador.TextXAlignment = Enum.TextXAlignment.Left
contador.Parent = frame
_G.__cpSetLabel(contador)

local function crearBoton(texto, y, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -20, 0, 34)
	b.Position = UDim2.new(0, 10, 0, y)
	b.BackgroundColor3 = color
	b.Text = texto
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 12
	b.Parent = frame
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	return b
end

local boton = crearBoton("Parche: OFF", 56, Color3.fromRGB(190, 58, 58))
local botonCam = crearBoton("Camuflaje: OFF", 94, Color3.fromRGB(60, 60, 72))
local botonRejoin = crearBoton("Auto-rejoin: ON", 132, Color3.fromRGB(45, 45, 55))

local pie = Instance.new("TextLabel")
pie.Size = UDim2.new(1, -20, 0, 34)
pie.Position = UDim2.new(0, 10, 0, 172)
pie.BackgroundTransparency = 1
pie.Text = "RS parche | Ctrl camuflaje | Alt rejoin\nCamuflaje rompe getconnections"
pie.TextColor3 = Color3.fromRGB(115, 115, 125)
pie.Font = Enum.Font.Gotham
pie.TextSize = 10
pie.TextXAlignment = Enum.TextXAlignment.Left
pie.TextYAlignment = Enum.TextYAlignment.Top
pie.Parent = frame

local arrastrando, offset = false, Vector2.zero
frame.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		arrastrando = true
		offset = Vector2.new(i.Position.X, i.Position.Y) - Vector2.new(frame.AbsolutePosition.X, frame.AbsolutePosition.Y)
	end
end)
UserInputService.InputEnded:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		arrastrando = false
	end
end)
UserInputService.InputChanged:Connect(function(i)
	if arrastrando and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
		frame.Position = UDim2.fromOffset(i.Position.X - offset.X, i.Position.Y - offset.Y)
	end
end)

-- =========================================================
-- 7) Neutralizacion del anti-cheat
-- =========================================================
local DURAS = { "ram" }
local PATRONES = { "anti", "anticheat", "anti_cheat", "detect", "detector",
	"guard", "ac_", "kick", "patchguard", "verify" }

local duras, patrones = {}, {}
for _, n in ipairs(DURAS) do duras[string.lower(n)] = true end
for _, n in ipairs(PATRONES) do patrones[string.lower(n)] = true end

local vigilados = setmetatable({}, { __mode = "k" })

local function bajoHacker(o)
	local p, i = o.Parent, 0
	while p and i < 6 do
		if string.lower(p.Name) == "hacker" then return true end
		p, i = p.Parent, i + 1
	end
	return false
end

local function enZonaCritica(o)
	local p, i = o.Parent, 0
	while p and i < 8 do
		if p == ReplicatedFirst or p == player then return true end
		p, i = p.Parent, i + 1
	end
	return false
end

local function aplicar(o)
	pcall(function() o.Disabled = true end)
	pcall(function() o.Enabled = false end)
end

local function vigilar(o)
	if vigilados[o] then return end
	vigilados[o] = 0
	local ocupado = false
	aplicar(o)
	o.Changed:Connect(function(prop)
		if ocupado then return end
		if prop ~= "Disabled" and prop ~= "Enabled" then return end
		ocupado = true
		if (prop == "Disabled" and o.Disabled == false) or (prop == "Enabled" and o.Enabled == true) then
			vigilados[o] += 1
			aplicar(o)
			if vigilados[o] > 10 then pcall(function() o:Destroy() end) end
		end
		ocupado = false
	end)
end

local function revisar(o)
	if typeof(o) ~= "Instance" then return end
	local bajo = string.lower(o.Name)

	if bajo == "carpet" and (o:IsA("BasePart") or o:IsA("Model")) and bajoHacker(o) then
		pcall(function() o:Destroy() end)
		registrar("Carpet")
		return
	end

	if not (o:IsA("Script") or o:IsA("LocalScript") or o:IsA("ModuleScript")) then return end

	if duras[bajo] then
		vigilar(o)
		registrar(o.Name)
		return
	end

	if enZonaCritica(o) then
		for patron in pairs(patrones) do
			if string.find(bajo, patron, 1, true) then
				vigilar(o)
				registrar(o.Name)
				return
			end
		end
	end
end

local function barrer(raiz)
	pcall(function()
		for _, d in ipairs(raiz:GetDescendants()) do revisar(d) end
	end)
end

local raices = { ReplicatedFirst, ReplicatedStorage, player:FindFirstChild("PlayerScripts"), playerGui }

local function activarParche()
	table.insert(conexiones, ReplicatedFirst.DescendantAdded:Connect(revisar))
	table.insert(conexiones, ReplicatedStorage.DescendantAdded:Connect(revisar))
	if player:FindFirstChild("PlayerScripts") then
		table.insert(conexiones, player.PlayerScripts.DescendantAdded:Connect(revisar))
	end
	table.insert(conexiones, playerGui.DescendantAdded:Connect(revisar))
	table.insert(conexiones, game.DescendantAdded:Connect(revisar))

	for _, r in ipairs(raices) do if r then task.spawn(barrer, r) end end

	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 30 and parcheOn do
			for _, r in ipairs(raices) do if r then barrer(r) end end
			task.wait(0.4)
		end
	end)
end

local function desactivarParche()
	for _, c in ipairs(conexiones) do
		pcall(function() if c.Connected then c:Disconnect() end end)
	end
	table.clear(conexiones)
end

-- =========================================================
-- 8) Camuflaje: CoreGui, artefactos, remotes, identidad
-- =========================================================
local BLANCO = {
	RobloxGui = true, RobloxLoadingGui = true, Chat = true, BubbleChat = true,
	Topbar = true, TouchApp = true, PlayerList = true, StartupApp = true,
	ClientPatch = true, PurchasePrompt = true, ThemeProvider = true,
	TranslatorPrompt = true, AccessibilityMenu = true, Permissions = true,
	HeadsetApp = true, SocialTab = true, ToastApp = true, HomeButton = true,
	NotificationRoot = true, InGameMenu = true,
}

local NOMBRES_EXEC = {
	real = true, realexecutor = true, ["real executor"] = true, synapse = true,
	krnl = true, fluxus = true, xeno = true, solara = true, wave = true,
	delta = true, awp = true, electron = true, swift = true, hydrogen = true,
	codex = true, trigon = true, sirhurt = true, protosmasher = true,
	scriptware = true, fluxusss = true,
}

local function limpiarCoreGui()
	if not coreGui then return end
	local n = 0
	local ok = pcall(function()
		for _, h in ipairs(coreGui:GetChildren()) do
			if not BLANCO[h.Name] then
				if h:IsA("ScreenGui") or h:IsA("Folder") or h:IsA("BillboardGui") or h:IsA("TextButton") then
					pcall(function() h:Destroy() end)
					n += 1
				end
			end
		end
	end)
	if ok and n > 0 then registrar("CoreGui x" .. n) end
end

local function renombrarArtefactos()
	local n = 0
	local function intentar(raiz)
		if not raiz then return end
		pcall(function()
			for _, h in ipairs(raiz:GetChildren()) do
				local bajo = string.lower(h.Name)
				if NOMBRES_EXEC[bajo] and (h:IsA("Folder") or h:IsA("ScreenGui")) then
					refsOriginales[h] = h.Name
					pcall(function() h.Name = "UIUtil" .. n end)
					n += 1
				end
			end
		end)
	end
	intentar(coreGui)
	intentar(workspace)
	intentar(game)
	if n > 0 then registrar("artefactos x" .. n) end
end

local function restaurarArtefactos()
	for obj, nombre in pairs(refsOriginales) do
		pcall(function() if obj.Parent then obj.Name = nombre end end)
	end
	table.clear(refsOriginales)
end

local function silenciarRemotes()
	if type(cache.getconnections) ~= "function" then return end
	local n = 0
	comoEjecutor(function()
		pcall(function()
			for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
				if d:IsA("RemoteEvent") or d:IsA("UnreliableRemoteEvent") then
					local bajo = string.lower(d.Name)
					local coincide = false
					for patron in pairs(patrones) do
						if string.find(bajo, patron, 1, true) then coincide = true break end
					end
					if coincide then
						local ok, lista = pcall(cache.getconnections, d.OnClientEvent)
						if ok and type(lista) == "table" then
							for _, c in ipairs(lista) do
								pcall(function() c:Disable() end)
								n += 1
							end
						end
					end
				end
			end
		end)
	end)
	if n > 0 then registrar("remotes x" .. n) end
end

local function activarCamuflaje()
	limpiarCoreGui()
	renombrarArtefactos()
	silenciarRemotes()
	identidad(2)
end

local function desactivarCamuflaje()
	identidad(8)
	restaurarArtefactos()
end

-- =========================================================
-- 9) Alternadores
-- =========================================================
local function alternarParche()
	parcheOn = not parcheOn
	if parcheOn then
		boton.Text = "Parche: ON"
		boton.BackgroundColor3 = Color3.fromRGB(42, 165, 85)
		activarParche()
	else
		boton.Text = "Parche: OFF"
		boton.BackgroundColor3 = Color3.fromRGB(190, 58, 58)
		desactivarParche()
	end
end

local function alternarCamuflaje()
	camuflajeOn = not camuflajeOn
	if camuflajeOn then
		botonCam.Text = "Camuflaje: ON"
		botonCam.BackgroundColor3 = Color3.fromRGB(40, 130, 175)
		activarCamuflaje()
	else
		botonCam.Text = "Camuflaje: OFF"
		botonCam.BackgroundColor3 = Color3.fromRGB(60, 60, 72)
		desactivarCamuflaje()
	end
end

local function alternarRejoin()
	autoRejoin = not autoRejoin
	botonRejoin.Text = "Auto-rejoin: " .. (autoRejoin and "ON" or "OFF")
	botonRejoin.BackgroundColor3 = autoRejoin and Color3.fromRGB(45, 45, 55) or Color3.fromRGB(72, 45, 45)
end

boton.MouseButton1Click:Connect(alternarParche)
botonCam.MouseButton1Click:Connect(alternarCamuflaje)
botonRejoin.MouseButton1Click:Connect(alternarRejoin)

UserInputService.InputBegan:Connect(function(i, proc)
	if proc then return end
	if i.KeyCode == Enum.KeyCode.RightShift then alternarParche() end
	if i.KeyCode == Enum.KeyCode.LeftControl then alternarCamuflaje() end
	if i.KeyCode == Enum.KeyCode.LeftAlt then alternarRejoin() end
end)

Players.PlayerRemoving:Connect(function(p)
	if p == player then reincorporar() end
end)
player.AncestryChanged:Connect(function(_, padre)
	if not padre then reincorporar() end
end)

-- =========================================================
-- 10) Arranque
-- =========================================================
ponerHook()
ocultar()
alternarParche()
alternarCamuflaje()

_G.__clientPatchData = { api = cache, restaurar = restaurar }
