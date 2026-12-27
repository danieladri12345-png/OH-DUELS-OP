-- Al enviar | Interruptor local de salida automática. Empieza en ON.
-- Reacciona a los botones de envío reconocibles en PlayerGui, incluso ocultos
-- si emiten el evento, y al cambio de estado de envío en la lista de jugadores.
-- No observa llamadas directas al servidor. Un intento no acredita un robo.
-- No garantiza que la solicitud se cancele. No ejecuta ni descarga otro código.

local Players = game:GetService("Players")
local player = Players.LocalPlayer
if not player then return end
local root = player:WaitForChild("PlayerGui")
local id = "AlertaTradeLocal_V3"
local old = root:FindFirstChild(id)
if old and old:IsA("ScreenGui") and old:GetAttribute("AlertaTradeLocal") then
    old:Destroy()
end

local enabled, exiting, stopped = true, false, false
local ui = Instance.new("ScreenGui")
ui.Name = id
ui:SetAttribute("AlertaTradeLocal", true)
ui:SetAttribute("Modo", "IntentoDeEnvio")
ui.ResetOnSpawn = false
ui.DisplayOrder = 1500
ui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function round(obj, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = obj
end

local button = Instance.new("TextButton")
button.Name = "Interruptor"
button.AnchorPoint = Vector2.new(1, 0)
button.Position = UDim2.new(1, -12, 0, 10)
button.Size = UDim2.fromOffset(166, 46)
button.BackgroundColor3 = Color3.fromRGB(17, 24, 37)
button.Text = ""
button.AutoButtonColor = false
button.BorderSizePixel = 0
button.Parent = ui
round(button, 15)

local line = Instance.new("UIStroke")
line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
line.Thickness = 1.25
line.Parent = button

local function label(name, x, width, size)
    local tag = Instance.new("TextLabel")
    tag.Name = name
    tag.Position = UDim2.fromOffset(x, 0)
    tag.Size = UDim2.new(0, width, 1, 0)
    tag.BackgroundTransparency = 1
    tag.Font = Enum.Font.GothamBold
    tag.TextSize = size
    tag.TextColor3 = Color3.fromRGB(246, 249, 255)
    tag.Active = false
    tag.Parent = button
    return tag
end

local title = label("Titulo", 7, 82, 15)
title.Text = "Al enviar"
local state = label("Estado", 89, 29, 11)
local track = Instance.new("Frame")
track.Position = UDim2.fromOffset(121, 13)
track.Size = UDim2.fromOffset(35, 20)
track.BorderSizePixel = 0
track.Parent = button
round(track, 10)

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(14, 14)
knob.BorderSizePixel = 0
knob.Parent = track
round(knob, 7)

local function paint()
    local tint = enabled and Color3.fromRGB(90, 237, 183) or Color3.fromRGB(174, 184, 203)
    line.Color = tint
    state.TextColor3 = tint
    state.Text = enabled and "ON" or "OFF"
    track.BackgroundColor3 = enabled and tint or Color3.fromRGB(62, 73, 92)
    knob.BackgroundColor3 = enabled and button.BackgroundColor3 or tint
    knob.Position = UDim2.fromOffset(enabled and 18 or 3, 3)
end
paint()
ui.Parent = root

local function disconnect(list)
    for _, c in ipairs(list) do c:Disconnect() end
end

local watched, monitors = {}, {}
local function forget(obj)
    local list = watched[obj]
    if list then
        watched[obj] = nil
        disconnect(list)
    end
end
local function pause()
    disconnect(monitors)
    monitors = {}
    for obj in pairs(watched) do forget(obj) end
end
local function active()
    return enabled and not stopped and not exiting and ui.Parent == root
end
local function leave()
    if not active() then return end
    exiting = true
    player:Kick("Te están robando")
end

local function key(s)
    if type(s) ~= "string" or #s > 200 then return "" end
    return (s:lower():gsub("<[^>]+>", ""):gsub("ó","o"):gsub("Ó","o"):gsub("[^a-z0-9]", ""))
end

local explicit = {
    sendtrade = true, sendtraderequest = true, sendtradeinvite = true,
    sendtradeinvitation = true, requesttrade = true, enviartrade = true,
    enviarintercambio = true, enviarsolicituddeintercambio = true,
    enviarsolicituddetrade = true, invitaraintercambiar = true,
}
local inList = {
    send = true, sendbutton = true, buttonsend = true, enviar = true,
    invite = true, invitar = true, sendrequest = true, enviarsolicitud = true,
    trade = true, intercambiar = true,
}
local sent = {
    sent = true, invited = true, requestsent = true, invitesent = true,
    tradesent = true, traderequestsent = true, tradeinvitesent = true,
    enviado = true, enviada = true, solicitudenviada = true,
    invitacionenviada = true, tradeenviado = true,
    solicituddeintercambioenviada = true, solicituddetradeenviada = true,
    cancelrequest = true, cancelarsolicitud = true,
}
local otherAction = {
    accept=true, aceptar=true, decline=true, rechazar=true, reject=true,
    cancel=true, cancelar=true, ready=true, listo=true, confirm=true,
    confirmar=true, offer=true, oferta=true, search=true, buscar=true,
}

-- La acción no depende del destinatario. Al clasificar los contenedores
-- se omite el nombre de la fila, que puede coincidir con una palabra del menú.
local rows = {list = true, players = true, playerlist = true, jugadores = true}
local function context(obj)
    local list, trades, players = false, false, false
    local ancestor = obj.Parent
    while ancestor and ancestor ~= root do
        if ancestor == ui then return false, false end
        local inRow = ancestor.Parent and rows[key(ancestor.Parent.Name)]
        local name = inRow and "" or key(ancestor.Name)
        if name:find("chat", 1, true) or name:find("duel", 1, true)
            or name:find("history", 1, true) or name:find("historial", 1, true)
            or name:find("incoming", 1, true) or name:find("received", 1, true)
            or name:find("notification", 1, true) or name:find("inbox", 1, true)
            or name:find("settings", 1, true) then return false, false end
        if name == "tradeplayerlist" or name == "tradeplayerslist" then list = true end
        if name:find("trade", 1, true) or name:find("trading", 1, true)
            or name:find("intercambio", 1, true) then trades = true end
        if name == "players" or name == "playerlist" or name == "jugadores" then
            players = true
        end
        ancestor = ancestor.Parent
    end
    if ancestor ~= root then return false, false end
    return true, list or (trades and players)
end

local function isButton(obj)
    return obj and (obj:IsA("TextButton") or obj:IsA("ImageButton"))
end

local function looksLikeSend(obj)
    local allowed, playerList = context(obj)
    if not allowed then return false end
    local name = key(obj.Name)
    local text = obj:IsA("TextButton") and key(obj.Text) or ""
    if otherAction[name] or otherAction[text] or sent[name] or sent[text] then return false end
    if explicit[name] or explicit[text] then return true end
    return playerList and (inList[name] or inList[text])
end

-- El estado inicial no cuenta como intento. Solo se observa un cambio en el
-- botón de envío de la lista. Un mensaje de chat no puede activar esta ruta.
local function observeState(obj, list)
    local function wasSent()
        local value = obj.Text
        return sent[key(value)] == true
    end
    local last = wasSent()
    table.insert(list, obj:GetPropertyChangedSignal("Text"):Connect(function()
        if not active() or watched[obj] ~= list then return end
        local current = wasSent()
        local changed = current and not last
        last = current
        if not changed then return end
        local b = obj
        while b and b ~= root and not isButton(b) do b = b.Parent end
        if not b or b == root then return end
        local allowed, playerList = context(b)
        local name = key(b.Name)
        if allowed and playerList and (inList[name] or explicit[name]) then leave() end
    end))
end

local function watch(obj)
    if not active() or watched[obj] or obj:IsDescendantOf(ui) then return end
    if not isButton(obj) and not obj:IsA("TextLabel") then return end
    local list = {}
    if isButton(obj) then
        local function attempted()
            if active() and watched[obj] == list and looksLikeSend(obj) then leave() end
        end
        table.insert(list, obj.Activated:Connect(attempted))
        table.insert(list, obj.MouseButton1Click:Connect(attempted))
    end
    if obj:IsA("TextButton") or obj:IsA("TextLabel") then
        local allowed, playerList = context(obj)
        if allowed and playerList then observeState(obj, list) end
    end
    if #list > 0 then watched[obj] = list end
end

local function start()
    monitors[1] = root.DescendantAdded:Connect(watch)
    monitors[2] = root.DescendantRemoving:Connect(forget)
    for _, obj in ipairs(root:GetDescendants()) do watch(obj) end
end

ui.Destroying:Connect(function()
    stopped = true
    pause()
end)
button.Activated:Connect(function()
    if stopped or exiting or ui.Parent ~= root then return end
    enabled = not enabled
    paint()
    if enabled then start() else pause() end
end)
start()
