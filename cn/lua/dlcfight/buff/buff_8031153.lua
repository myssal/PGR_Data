--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031153 : XBuffBase
---@field _pendingApply boolean 是否等待首次更新执行Buff切换
local BuffScript = XDlcScriptManager.RegBuffScript(8031153, "XBuffScript8031153", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local HIDE_LANTERN_BUFF_ID = 8031150
local HIDE_RIBBON_BUFF_ID = 8031151
local HIDE_ALPHA_BUFF_ID = 8031152
local HIDE_Gem_BUFF_ID = 8031154
local WEAPON_EFFECT_BUFF_ID = 8031084

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 初始化阶段不能执行添加Buff的Magic；控制权交接不重复触发。
    self._pendingApply = not isGainControl
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---首次更新时添加三个隐藏Buff，再移除武器常驻特效Buff。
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
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_LANTERN_BUFF_ID)
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_RIBBON_BUFF_ID)
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_ALPHA_BUFF_ID)
    proxy:ApplyMagic(npcUUID, npcUUID, HIDE_Gem_BUFF_ID)
    proxy:RemoveBuff(npcUUID, WEAPON_EFFECT_BUFF_ID)
end

---Buff结束时移除三个隐藏Buff，再恢复武器常驻特效Buff。
---@return nil
function BuffScript:Terminate()
    Base.Terminate(self)
    self._pendingApply = false

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end
    proxy:RemoveBuff(npcUUID, HIDE_LANTERN_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_RIBBON_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_ALPHA_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_Gem_BUFF_ID)
    -- 死亡清理时不重新挂上武器特效。
    if not proxy:IsNpcDead(npcUUID) then
        proxy:ApplyMagic(npcUUID, npcUUID, WEAPON_EFFECT_BUFF_ID)
    end
end

return BuffScript
