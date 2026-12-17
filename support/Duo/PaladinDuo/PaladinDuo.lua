-- No saved variables or SaveBindings. Disabling this addon restores normal bindings.
local panel = CreateFrame("Frame")
panel:RegisterEvent("PLAYER_LOGIN")
panel:RegisterEvent("PLAYER_REGEN_ENABLED")
local function configure()
    if InCombatLockdown() then return end
    local _, class = UnitClass("player")
    if class ~= "PALADIN" then return end
    for i = 1, 5 do
        SetOverrideBinding(panel, false, tostring(i), "ACTIONBUTTON"..i)
        SetOverrideBinding(panel, false, "SHIFT-"..i, "MULTIACTIONBAR1BUTTON"..i)
    end
    for i, key in ipairs({"Q", "E", "R", "F"}) do
        SetOverrideBinding(panel, false, key, "ACTIONBUTTON"..(5+i))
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
