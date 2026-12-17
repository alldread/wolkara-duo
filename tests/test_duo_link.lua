-- Synthetic fixture for the PaladinDuo controller link. No game, files or account data.
unpack = unpack or table.unpack
local frames, now, spoken = {}, 100, {}
local hidden = {}
function GetTime() return now end
function UnitClass() return "Paladin", "PALADIN" end
function InCombatLockdown() return false end
function SetOverrideBinding() end
SetOverrideBindingSpell = SetOverrideBinding
function GetBindingKey() return nil end
function GetActionBarPage() return 1 end
local cooldowns = {}
function GetActionInfo(slot) if slot == 6 then return "spell", 853 end if slot == 1 then return "item", 6948 end end
function GetActionCooldown(slot) local c = cooldowns[slot] or {0, 0} return c[1], c[2], 1 end
function GetSpellBaseCooldown(id) return id == 853 and 60000 or 0, 1500 end
function UnitAttackSpeed() return 2.9 end
function issecretvalue(v) return hidden[v] == true end
C_Timer = { After = function(_, fn) fn() end }
C_VoiceChat = {
    GetTtsVoices = function() return {{voiceID = 3}} end,
    SpeakText = function(voice, text, rate, volume, overlap)
        assert(voice == 3 and volume <= 1 and overlap == true)
        table.insert(spoken, text)
    end,
}
local view = {}
function view:SetScript(name, fn) self[name] = fn end
function view:CreateTexture() return setmetatable({}, {__index = view}) end
function view:CreateFontString() return setmetatable({}, {__index = view}) end
for _, k in ipairs({"RegisterEvent", "UnregisterEvent", "SetSize", "SetPoint", "EnableMouse", "SetAllPoints",
        "SetColorTexture", "SetWidth", "SetAlpha", "SetTexCoord", "SetTexture", "SetText", "Show", "Hide"}) do
    view[k] = function() end
end
function CreateFrame() local f = setmetatable({}, {__index = view}) table.insert(frames, f) return f end
dofile("support/Duo/PaladinDuo/PaladinDuo.lua")
local panel, link = frames[1], frames[4]
local function last(kind)
    for i = #spoken, 1, -1 do if spoken[i]:find("^wkduo1|"..kind) then return spoken[i] end end
end

panel:OnEvent("PLAYER_LOGIN")
link:OnEvent("PLAYER_ENTERING_WORLD")
local slots = table.concat(spoken, "\n")
assert(slots:find("Q:s853:60000", 1, true), "Q reports its spell and base cooldown")
assert(slots:find("1:i6948:0", 1, true), "1 reports its item")
assert(slots:find("SHIFT-1:", 1, true), "Shift keys from this addon are mapped")
assert(last("mode") == "wkduo1|mode|exact")

cooldowns[6] = {now - 2, 60}
spoken = {}
link:OnEvent("SPELL_UPDATE_COOLDOWN")
assert(last("cd") == "wkduo1|cd|Q:58.00:60.00", last("cd"))
spoken = {}
link:OnEvent("SPELL_UPDATE_COOLDOWN")
assert(not last("cd"), "unchanged cooldowns are not sent again")
cooldowns[6] = {0, 0}
link:OnEvent("SPELL_UPDATE_COOLDOWN")
assert(last("cd") == "wkduo1|cd|Q:0.00:0.00", "a finished cooldown clears")

-- The game hides cooldown numbers: time them from the confirmed cast.
cooldowns[6] = {now, 60}
hidden[60] = true
spoken = {}
link:OnEvent("SPELL_UPDATE_COOLDOWN")
assert(last("mode") == "wkduo1|mode|cast")
link:OnEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 853)
assert(last("cd") == "wkduo1|cd|Q:60.00:60.00" and last("gcd") == "wkduo1|gcd|1.50")
hidden[853] = true
link:OnEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 853)
assert(last("mode") == "wkduo1|mode|tap", "a hidden spell falls back to timing from the press")

link:OnEvent("PLAYER_ENTER_COMBAT")
assert(last("swing") == "wkduo1|swing|on|2.90|0")
now = now + 2.8
link:OnEvent("UNIT_COMBAT", "target", "WOUND", "", 120, 1)
assert(last("swing") == "wkduo1|swing|hit|2.90", "a hit on time resets the rhythm")
spoken = {}
now = now + 1.2
link:OnEvent("UNIT_COMBAT", "target", "WOUND", "", 120, 1)
assert(not last("swing"), "someone else's hit mid swing is ignored")
link:OnEvent("PLAYER_LEAVE_COMBAT")
assert(last("swing") == "wkduo1|swing|off")
print("DUO_LINK_PASS: slots, icons, exact cooldowns, hidden cooldowns, cast timing, tap fallback, swing rhythm")
