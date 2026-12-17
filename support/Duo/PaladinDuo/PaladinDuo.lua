-- No saved variables or SaveBindings. Disabling this addon restores normal bindings.
local panel = CreateFrame("Frame")
local overrides = {}
local function bind(key, command)
    SetOverrideBinding(panel, false, key, command)
    overrides[key] = command
end
panel:RegisterEvent("PLAYER_LOGIN")
panel:RegisterEvent("PLAYER_REGEN_ENABLED")
local function configure()
    if InCombatLockdown() then return end
    local _, class = UnitClass("player")
    if class ~= "PALADIN" then return end
    for i = 1, 5 do
        bind(tostring(i), "ACTIONBUTTON"..i)
        bind("SHIFT-"..i, "MULTIACTIONBAR1BUTTON"..i)
    end
    for i, key in ipairs({"Q", "E", "R", "F"}) do
        bind(key, "ACTIONBUTTON"..(5+i))
    end
    SetOverrideBinding(panel, false, "BUTTON5", "INTERACTTARGET")
    -- Keep the player's mouse wheel bindings (including autorun) intact.
    SetOverrideBinding(panel, true, "F10", "CAMERAZOOMIN")
    SetOverrideBinding(panel, true, "F11", "CAMERAZOOMOUT")
    for i, profession in ipairs({"Cooking", "Smelting", "First Aid", "Fishing"}) do
        SetOverrideBindingSpell(panel, false, "F"..(5+i), profession)
    end
    panel:UnregisterEvent("PLAYER_REGEN_ENABLED")
end
panel:SetScript("OnEvent", configure)

-- Keep the Duo's own catch history in the game UI. Never send loot or chat
-- to the desktop. Only count personal loot near a fishing channel.
local fishing = CreateFrame("Frame", nil, UIParent)
fishing:SetSize(490, 88)
fishing:SetPoint("CENTER", UIParent, "CENTER", 0, 66)
fishing:EnableMouse(false)
local background = fishing:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0.02, 0.07, 0.11, 0.92)
local rim = fishing:CreateTexture(nil, "BORDER")
rim:SetPoint("LEFT", 10, 0)
rim:SetSize(66, 66)
rim:SetColorTexture(0.95, 0.76, 0.40, 1)
local art = fishing:CreateTexture(nil, "ARTWORK")
art:SetSize(62, 62)
art:SetPoint("CENTER", rim, "CENTER")
art:SetTexCoord(.06, .94, .06, .94)
local title = fishing:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 36, -14)
local history = fishing:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
history:SetPoint("TOP", title, "BOTTOM", 0, -6)
history:SetWidth(388)
fishing:Hide()

local watcher = CreateFrame("Frame")
local counts, order, total = {}, {}, 0
local untilLoot, hideAt = 0, 0
watcher:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
watcher:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
watcher:RegisterEvent("CHAT_MSG_LOOT")
watcher:SetScript("OnEvent", function(_, event, unit)
    local now = GetTime()
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if unit ~= "player" then return end
        untilLoot = UnitChannelInfo(unit) == "Fishing" and now + 35 or 0
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if unit == "player" then untilLoot = math.min(untilLoot, now + 4) end
    elseif now < untilLoot and type(unit) == "string" and unit:find("^You receive loot:") then
        local item = unit:match("|h%[(.-)%]|h")
        if not item then return end
        local itemID = tonumber(unit:match("item:(%d+)"))
        local icon
        if itemID then
            if C_Item and C_Item.GetItemIconByID then
                icon = C_Item.GetItemIconByID(itemID)
            elseif GetItemIcon then
                icon = GetItemIcon(itemID)
            end
        end
        art:SetTexture(icon or 136245)
        local quantity = tonumber(unit:match("|r[xX](%d+)")) or 1
        total = total + quantity
        counts[item] = (counts[item] or 0) + quantity
        for i, name in ipairs(order) do
            if name == item then table.remove(order, i) break end
        end
        table.insert(order, 1, item)
        local recent = {}
        for i = 1, math.min(3, #order) do
            local name = order[i]
            recent[i] = name.." ×"..counts[name]
        end
        title:SetText(item.."   ·   ×"..counts[item])
        table.insert(recent, 1, total.." on Duo")
        history:SetText(table.concat(recent, "   ·   "))
        hideAt = now + 8
        fishing:Show()
    end
end)
fishing:SetScript("OnUpdate", function(self)
    local left = hideAt - GetTime()
    if left <= 0 then self:Hide() return end
    self:SetAlpha(math.min(1, left * 2, (8 - left) * 6))
end)

-- Controller link. The thumb controller is an iPhone view outside the game, so
-- the addon hands it what the action bars already show: each key's cooldown,
-- what each key casts (for its icon) and the auto attack rhythm. Messages go
-- through the game's own text to speech call; Wolkara catches anything that
-- starts with the link prefix before it is spoken. Display only: nothing here
-- presses keys or acts for the player.
local PREFIX = "wkduo1|"
local secret = issecretvalue or function() return false end
local function anySecret(...)
    for i = 1, select("#", ...) do
        if secret((select(i, ...))) then return true end
    end
    return false
end
local voice
local sent = 0
local function send(kind, fields)
    if not (C_VoiceChat and C_VoiceChat.SpeakText) then return end
    if voice == nil then
        local voices = C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices()
        voice = voices and voices[1] and voices[1].voiceID or 0
    end
    -- Short messages: split long field lists so no single one is large.
    local chunk = {}
    local function flush()
        local text = PREFIX..kind..(#chunk > 0 and "|"..table.concat(chunk, "|") or "")
        if pcall(C_VoiceChat.SpeakText, voice, text, 10, 1, true) then sent = sent + 1 end
        chunk = {}
    end
    for _, field in ipairs(fields or {}) do
        table.insert(chunk, field)
        if #chunk >= 8 then flush() end
    end
    if #chunk > 0 or not fields or #fields == 0 then flush() end
end

-- Which action slot each key fires.
local bars = {
    {"ACTIONBUTTON", "ActionButton", nil},
    {"MULTIACTIONBAR1BUTTON", "MultiBarBottomLeftButton", 60},
    {"MULTIACTIONBAR2BUTTON", "MultiBarBottomRightButton", 48},
    {"MULTIACTIONBAR3BUTTON", "MultiBarRightButton", 24},
    {"MULTIACTIONBAR4BUTTON", "MultiBarLeftButton", 36},
}
local keySlot = {}
local function slotFor(bar, i)
    local button = _G[bar[2]..i]
    local slot = button and (button.action or (button.GetAttribute and button:GetAttribute("action")))
    if type(slot) == "number" and slot > 0 then return slot end
    if bar[3] then return bar[3] + i end
    local page = GetActionBarPage and GetActionBarPage() or 1
    return (page - 1) * 12 + i
end
local function mapKeys()
    keySlot = {}
    for _, bar in ipairs(bars) do
        for i = 1, 12 do
            local command = bar[1]..i
            for _, key in ipairs({GetBindingKey(command)}) do
                if type(key) == "string" then keySlot[key] = slotFor(bar, i) end
            end
            -- This addon's own session bindings win, as they do in game.
            for key, bound in pairs(overrides) do
                if bound == command then keySlot[key] = slotFor(bar, i) end
            end
        end
    end
end

local mode
local function setMode(next)
    if mode == next then return end
    mode = next
    send("mode", {next})
end

local keySpell, lastEnd = {}, {}
local function reportSlots()
    mapKeys()
    local fields = {}
    keySpell = {}
    for key, slot in pairs(keySlot) do
        local ok, kind, id = pcall(GetActionInfo, slot)
        local action, base = "", 0
        if ok and not anySecret(kind, id) then
            if kind == "macro" and GetMacroSpell then
                local spell = GetMacroSpell(id)
                if spell and not secret(spell) then kind, id = "spell", spell end
            end
            if kind == "spell" and id then
                action = "s"..id
                keySpell[key] = id
                local okBase, ms = pcall(GetSpellBaseCooldown, id)
                if okBase and ms and not secret(ms) then base = ms end
            elseif kind == "item" and id then
                action = "i"..id
            end
        end
        table.insert(fields, key..":"..action..":"..base)
    end
    table.sort(fields)
    send("slot", fields)
end

local function reportCooldowns()
    local now = GetTime()
    local fields, hidden = {}, false
    for key, slot in pairs(keySlot) do
        local ok, start, duration = pcall(GetActionCooldown, slot)
        if not ok or anySecret(start, duration) then
            hidden = true
        else
            local finish = (start and duration and duration > 0 and start > 0) and (start + duration) or 0
            if math.abs(finish - (lastEnd[key] or 0)) > 0.05 then
                lastEnd[key] = finish
                local left = finish > 0 and math.max(0, finish - now) or 0
                table.insert(fields, string.format("%s:%.2f:%.2f", key, left, left > 0 and duration or 0))
            end
        end
    end
    if hidden then
        -- The game is keeping cooldown numbers from addons right now.
        setMode("cast")
    else
        setMode("exact")
        if #fields > 0 then table.sort(fields) send("cd", fields) end
    end
end

local pending = false
local function soon(fn)
    if pending then return end
    pending = true
    local run = function() pending = false fn() end
    if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

-- Auto attack rhythm.
local speed, swingStart, swinging = 0, 0, false
local function readSpeed()
    local ok, main = pcall(UnitAttackSpeed, "player")
    if ok and main and not secret(main) and main > 0 then speed = main end
    return speed
end

local link = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS",
        "ACTIONBAR_PAGE_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN",
        "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT",
        "UNIT_ATTACK_SPEED", "UNIT_COMBAT"}) do
    pcall(link.RegisterEvent, link, event)
end
link:SetScript("OnEvent", function(_, event, unit, a, b, c, d)
    if event == "PLAYER_ENTERING_WORLD" or event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_BINDINGS"
            or event == "ACTIONBAR_PAGE_CHANGED" then
        lastEnd = {}
        reportSlots()
        soon(reportCooldowns)
    elseif event == "ACTIONBAR_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" then
        soon(reportCooldowns)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" or mode == "exact" then return end
        local spellID = b
        if anySecret(spellID) then setMode("tap") return end
        local okBase, ms, gcd = pcall(GetSpellBaseCooldown, spellID)
        if not okBase or anySecret(ms, gcd) then setMode("tap") return end
        local fields = {}
        for key, id in pairs(keySpell) do
            if id == spellID and ms and ms > 1600 then
                table.insert(fields, string.format("%s:%.2f:%.2f", key, ms / 1000, ms / 1000))
            end
        end
        if gcd and gcd > 0 then send("gcd", {string.format("%.2f", gcd / 1000)}) end
        if #fields > 0 then send("cd", fields) end
    elseif event == "PLAYER_ENTER_COMBAT" then
        swinging, swingStart = true, GetTime()
        send("swing", {"on", string.format("%.2f", readSpeed()), "0"})
    elseif event == "PLAYER_LEAVE_COMBAT" then
        swinging = false
        send("swing", {"off"})
    elseif event == "UNIT_ATTACK_SPEED" then
        if unit == "player" and swinging then send("swing", {"speed", string.format("%.2f", readSpeed())}) end
    elseif event == "UNIT_COMBAT" then
        -- A physical hit, dodge, parry or miss on the target right when the
        -- swing was due is taken as the swing landing, and resets the rhythm.
        if not swinging or unit ~= "target" or speed <= 0 then return end
        if anySecret(a, d) or d ~= 1 or a == "HEAL" then return end
        local now = GetTime()
        local into = (now - swingStart) % speed
        if into < 0.35 or speed - into < 0.35 then
            swingStart = now
            send("swing", {"hit", string.format("%.2f", speed)})
        end
    end
end)

SLASH_PALADINDUO1 = "/duo"
SlashCmdList = SlashCmdList or {}
SlashCmdList.PALADINDUO = function()
    local count = 0
    for _ in pairs(keySlot) do count = count + 1 end
    print(string.format("Paladin Duo link: %s, %d keys on bars, %d messages sent, swing %.2fs.",
        mode or "starting", count, sent, speed))
end
