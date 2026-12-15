--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031155 : XBuffBase
---@field _pendingApply boolean 是否等待补齐联动Buff
---@field _waitingAddEvent boolean 是否仍监听自身添加完成事件
---@field _applyFailureReported boolean 是否已记录本次初始化的联动添加失败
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
    -- 初始化仅登记待补齐状态和事件；接管控制权时也重新检查，不能在此执行添加Buff的Magic。
    self._pendingApply = true
    self._waitingAddEvent = true
    self._applyFailureReported = false
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---自身添加完成后立即补齐，忽略其他Buff和其他运行时实例的事件。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function BuffScript:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if not self._pendingApply or npcUUID ~= self._uuid or buffId ~= self._buffId or buffUUId ~= self._buffUUID then
        return
    end
    self:ApplyLinkedBuffs()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---补齐出生、控制权接管或首次添加失败时漏加的联动Buff；成功后不再重复添加。
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._pendingApply or dt <= 0 then
        return
    end
    self:ApplyLinkedBuffs()
end

---@return nil
function BuffScript:CancelControl()
    self._pendingApply = false
    self._waitingAddEvent = false
    Base.CancelControl(self)
end

---本Buff移除时，先停止补齐，再同时清除持有者身上的三个联动Buff。
---@return nil
function BuffScript:Terminate()
    self._pendingApply = false
    self._waitingAddEvent = false
    Base.Terminate(self)

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end
    proxy:RemoveBuff(npcUUID, HIDE_WEAPON_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_STONE_BUFF_ID)
    proxy:RemoveBuff(npcUUID, HIDE_BLADE_BUFF_ID)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---只添加缺失的联动Buff，确认三个都存在后才结束补齐。
---@return nil
function BuffScript:ApplyLinkedBuffs()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end

    -- 添加子Buff前解除监听，避免同步添加事件重入；后续漏加由Update补齐。
    if self._waitingAddEvent then
        self._waitingAddEvent = false
        proxy:UnregisterEventByTarget(EWorldEvent.NpcAddBuff, npcUUID)
    end
    if not proxy:CheckBuffByKind(npcUUID, HIDE_WEAPON_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIDE_WEAPON_BUFF_ID, 1, 0, 1)
    end
    if not proxy:CheckBuffByKind(npcUUID, HIDE_STONE_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIDE_STONE_BUFF_ID, 1, 0, 1)
    end
    if not proxy:CheckBuffByKind(npcUUID, HIDE_BLADE_BUFF_ID) then
        proxy:ApplyMagic(npcUUID, npcUUID, HIDE_BLADE_BUFF_ID, 1, 0, 1)
    end

    local hasWeaponBuff = proxy:CheckBuffByKind(npcUUID, HIDE_WEAPON_BUFF_ID)
    local hasStoneBuff = proxy:CheckBuffByKind(npcUUID, HIDE_STONE_BUFF_ID)
    local hasBladeBuff = proxy:CheckBuffByKind(npcUUID, HIDE_BLADE_BUFF_ID)
    self._pendingApply = not (hasWeaponBuff and hasStoneBuff and hasBladeBuff)
    if self._pendingApply and not self._applyFailureReported then
        self._applyFailureReported = true
        XLog.Error("[Buff8031155] 联动Buff未全部添加，后续更新继续补齐。NpcUUID:", npcUUID, "BuffUUID:", self._buffUUID, "8031156:", hasWeaponBuff, "8031157:", hasStoneBuff, "8031158:", hasBladeBuff)
    end
end

return BuffScript
