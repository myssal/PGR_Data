--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031155 : XBuffBase
---@field _pendingApply boolean 是否等待首次更新添加联动Buff
local BuffScript = XDlcScriptManager.RegBuffScript(8031155, "XBuffScript8031155", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local HIDE_WEAPON_BUFF_ID = 8031156
local HIDE_STONE_BUFF_ID = 8031157
local HIDE_BLADE_BUFF_ID = 8031158

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 初始化阶段不能执行添加Buff的Magic；控制权交接不重复添加。
    self._pendingApply = not isGainControl
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---首次有效更新时，在同一帧给持有者添加三个联动Buff。
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._pendingApply then
        return
    end
    self._pendingApply = false

    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_WEAPON_BUFF_ID)
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_STONE_BUFF_ID)
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_BLADE_BUFF_ID)
end

---本Buff移除时，同时清除持有者身上的三个联动Buff。
---@return nil
function BuffScript:Terminate()
    Base.Terminate(self)
    self._pendingApply = false

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end
    proxy:RemoveBuff(npcUUID, HIDE_WEAPON_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_STONE_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_BLADE_BUFF_ID)
end

return BuffScript
