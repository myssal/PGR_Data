--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8038011 : XBuffBase
---@field _targetUUID number|false 本次移动的8038运行时UUID，false表示无需恢复
---@field _originalX number 触发时的世界坐标X
---@field _originalY number 触发时的世界坐标Y
---@field _originalZ number 触发时的世界坐标Z
---@field _elapsedTime number 移动后累计的Buff逻辑时间
---@field _pendingExtend boolean 是否等待首次更新延长Buff持续时间
local BuffScript = XDlcScriptManager.RegBuffScript(8038011, "XBuffScript8038011", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TARGET_NPC_ID = 8038
local POSITION_OFFSET_X = -20
local RESTORE_DELAY = 1.5
local BUFF_TIME_VALUE_TYPE = 0
local BUFF_TIME_VALUE_REF = 0

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._targetUUID = false
    self._originalX = 0
    self._originalY = 0
    self._originalZ = 0
    self._elapsedTime = 0
    self._pendingExtend = false
end

---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 只在Buff首次添加时移动，控制权交接不再次偏移。
    if isGainControl then
        return
    end

    local targetUUID = self:FindTargetNpc()
    if targetUUID == 0 then
        XLog.Error("Buff_8038011：当前关卡没有可移动的单位8038。")
        return
    end

    local proxy = self._proxy
    local positionX, positionY, positionZ = proxy:GetNpcPositionOptimise(targetUUID)
    self._targetUUID = targetUUID
    self._originalX = positionX
    self._originalY = positionY
    self._originalZ = positionZ
    self._elapsedTime = 0
    self._pendingExtend = true
    -- 使用世界坐标偏移，不改变高度、Z轴、朝向或当前动作状态。
    proxy:SetNpcPositionOptimise(targetUUID, positionX + POSITION_OFFSET_X, positionY, positionZ, false)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧Buff逻辑时间
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._targetUUID or dt <= 0 then
        return
    end

    if self._pendingExtend then
        self._pendingExtend = false
        -- 当前Buff只有1秒；首次更新时已完成Buff注册，额外保留一个恢复窗口。
        self._proxy:ChangeBuffTimeByTemplateIdOptimise(self._buffId, RESTORE_DELAY, BUFF_TIME_VALUE_TYPE, BUFF_TIME_VALUE_REF)
    end

    local elapsedTime = self._elapsedTime + dt
    self._elapsedTime = elapsedTime
    if elapsedTime >= RESTORE_DELAY then
        self:RestorePosition()
    end
end

---交出控制权前恢复，避免新控制端缺少原坐标而留下永久偏移。
---@return nil
function BuffScript:CancelControl()
    BuffBase.CancelControl(self)
    self:RestorePosition()
end

---Buff提前移除时也恢复；已完成恢复或目标已销毁时不重复移动。
---@return nil
function BuffScript:Terminate()
    BuffBase.Terminate(self)
    self:RestorePosition()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---持有者为8038时直接使用持有者，否则选择当前关卡中的首个8038。
---@return number targetUUID 未找到时返回0
function BuffScript:FindTargetNpc()
    local proxy = self._proxy
    local ownerUUID = self._uuid
    if proxy:CheckNpc(ownerUUID) then
        local ownerTemplate = proxy:GetNpcTemplate(ownerUUID)
        if ownerTemplate and ownerTemplate.Id == TARGET_NPC_ID then
            return ownerUUID
        end
    end

    -- GetNpcList生成一次关卡快照，仅在触发时读取，不保存或每帧重新获取。
    local npcList = proxy:GetNpcList()
    for index = 1, #npcList do
        local npcUUID = npcList[index]
        if proxy:CheckNpc(npcUUID) then
            local npcTemplate = proxy:GetNpcTemplate(npcUUID)
            if npcTemplate and npcTemplate.Id == TARGET_NPC_ID then
                return npcUUID
            end
        end
    end
    return 0
end

---@return nil
function BuffScript:RestorePosition()
    local targetUUID = self._targetUUID
    self._targetUUID = false
    self._pendingExtend = false
    if not targetUUID then
        return
    end

    local proxy = self._proxy
    if proxy:CheckNpc(targetUUID) then
        proxy:SetNpcPositionOptimise(targetUUID, self._originalX, self._originalY, self._originalZ, false)
    end
end

return BuffScript
