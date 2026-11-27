local Base = require("Common/XFightBase")

---@class XChar9907 : FightBase
local XChar9907 = XDlcScriptManager.RegCharScript(9907, "XChar9907", Base)
local DEATH_MAGIC_DELAY = 1.9
local DEATH_MAGIC_ID = 9901369

---@param proxy XDlcCSharpFuncs
function XChar9907:Ctor(proxy)
    Base.Ctor(self, proxy)
    self._deathMagicTimer = nil
end

function XChar9907:Init()
    Base.Init(self)
end

function XChar9907:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    -- 与 9901～9906 一致，启用韧性系统。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
end

---@param dt number
function XChar9907:Update(dt)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    if self._deathMagicTimer ~= nil then
        self._deathMagicTimer = self._deathMagicTimer + dt
        if self._deathMagicTimer >= DEATH_MAGIC_DELAY then
            self._deathMagicTimer = nil
            self._proxy:ApplyMagic(self._uuid, self._uuid, DEATH_MAGIC_ID, 1)
        end
    end

    self._proxy:NpcStopMove(self._uuid)
end

function XChar9907:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if npcUUID == self._uuid then
        self._deathMagicTimer = 0
    end
end

---@param eventType number
---@param eventArgs userdata
function XChar9907:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar9907:Terminate()
    Base.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end

return XChar9907
