-- Synthetic addon event fixture. No game, files, account data or input.
local frames,keys,now = {},{},100
function GetTime() return now end
function UnitChannelInfo() return "Fishing" end
function UnitClass() return "Paladin","PALADIN" end
function InCombatLockdown() return false end
function SetOverrideBinding(_,_,key,name) keys[key]=name end
SetOverrideBindingSpell=SetOverrideBinding
C_Item={ GetItemIconByID=function(id) return id+100 end }
local view = {}
function view:SetScript(name,fn) self[name]=fn end
function view:CreateTexture(_,layer)
    self[layer]=setmetatable({},{__index=view})
    return self[layer]
end
function view:CreateFontString(_,_,kind)
    self[kind]=setmetatable({},{__index=view})
    return self[kind]
end
function view:SetTexture(t) self.icon=t end
function view:SetText(t) self.text=t end
function view:Show() self.shown=true end
function view:Hide() self.shown=false end
for _,k in ipairs({"RegisterEvent","UnregisterEvent","SetSize","SetPoint","EnableMouse","SetAllPoints","SetColorTexture","SetWidth","SetAlpha","SetTexCoord"}) do view[k]=function() end end
function CreateFrame()
    local f=setmetatable({},{__index=view})
    table.insert(frames,f)
    return f
end
dofile("support/Duo/PaladinDuo/PaladinDuo.lua")
local panel,card,watch=unpack(frames)
panel:OnEvent("PLAYER_LOGIN")
assert(keys.F9=="Fishing" and keys.BUTTON5=="INTERACTTARGET")
assert(keys.F10=="CAMERAZOOMIN" and keys.F11=="CAMERAZOOMOUT")
local loot="You receive loot: |cffffffff|Hitem:1234|h[Raw Fish]|h|rx2."
watch:OnEvent("CHAT_MSG_LOOT",loot)
assert(not card.shown)
watch:OnEvent("UNIT_SPELLCAST_CHANNEL_START","player")
watch:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP","player")
watch:OnEvent("CHAT_MSG_LOOT",loot)
assert(card.shown and card.ARTWORK.icon==1334 and card.GameFontHighlight.text:find("2 on Duo"))
now=now+9
card:OnUpdate()
watch:OnEvent("CHAT_MSG_LOOT",loot)
assert(not card.shown)
print("DUO_LUA_PASS: bindings, channel, personal loot, icon, quantity and timeout")
