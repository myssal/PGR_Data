-- 装填加速词缀：本脚本只把主Buff的等级转换成三个互斥的等级标记，不直接修改动作或速率。
-- 整体流程：读取7100520等级 -> 清除其它等级标记 -> 添加当前等级标记 -> 动作帧事件检查标记。
-- 帧事件使用“添加技能Buff”，对7100566分别传等级1、2、3；加速倍率由效果表配置。
-- 主Buff必须限制为同一角色只保留一个实例；三个标记不得用于其它词缀。
-- 等级改变时同步标记；标记被外部清除时补回；零级或非法等级不提供任何标记。
-- 失去控制权时不清除同步状态；重新接管时按当前等级修复；本端结束时清除全部等级标记。
-- 当前角色Reload只切换7000011的动画，AimReload只切换7000040的动画；不会执行7000031帧事件。
-- 必须另行接通实际装填动作，不能将本脚本的标记日志当作装填加速已经实机生效。

-- 可调整参数：一级、二级、三级的标记Buff配置Id。对应标记的Kind须分别包含自身配置Id。
local LEVEL_MARKER_BUFF_IDS = { 7100563, 7100564, 7100565 }
local ENABLE_DEBUG_LOG = true
local MARKER_RETRY_SECONDS = 5 -- 缺少标记配置或添加失败时的重试间隔，单位为战斗秒。

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100520 : XBuffBase
local XBuffScript7100520 = XDlcScriptManager.RegBuffScript(7100520, "XBuffScript7100520", Base)

function XBuffScript7100520:Ctor()
    self._hasControl = false
    self._terminated = false
    self._syncing = false
    self._retryRemaining = 0
end

function XBuffScript7100520:LogState(state, message)
    if self._lastLogState == state then return end
    self._lastLogState = state
    if ENABLE_DEBUG_LOG then
        XLog.Debug("[指挥官装填等级520] 角色=" .. tostring(self._uuid)
            .. "，主Buff=7100520，实例=" .. tostring(self._buffUUID) .. "，" .. message)
    end
end

function XBuffScript7100520:ClearMarkersExcept(keepId)
    for _, markerId in ipairs(LEVEL_MARKER_BUFF_IDS) do
        if markerId ~= keepId and self._proxy:CheckBuffByKind(self._uuid, markerId) then
            self._proxy:RemoveBuff(self._uuid, markerId)
            if ENABLE_DEBUG_LOG then
                XLog.Debug("[指挥官装填等级520] 角色=" .. tostring(self._uuid)
                    .. "，主Buff=7100520，移除等级标记=" .. markerId)
            end
        end
    end
end

function XBuffScript7100520:SyncLevelMarker(reason)
    if self._terminated or not self._hasControl or self._syncing then return end
    self._syncing = true
    local level = self._proxy:GetBuffLevel()
    local valid = type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0
    local markerId = valid and LEVEL_MARKER_BUFF_IDS[level] or nil
    if self._desiredMarkerId ~= markerId then
        self._desiredMarkerId = markerId
        self._retryRemaining = 0
    end

    -- 先清旧标记，避免同一帧的三个条件同时成立，叠加多个加速来源。
    self:ClearMarkersExcept(markerId)
    if self._terminated or not self._hasControl then
        self._syncing = false
        return
    end
    if not valid then
        self:LogState("等级无效:" .. tostring(level), "不提供装填加速资格，等级=" .. tostring(level)
            .. "，原因=只接受整数1至3，已清理等级标记")
        self._syncing = false
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, markerId) and self._retryRemaining <= 0 then
        -- AddBuff添加的是配置Id，固定一级；主Buff等级用三个不同标记表达，不读标记等级。
        self._retryRemaining = MARKER_RETRY_SECONDS
        self._proxy:AddBuff(self._uuid, markerId)
        if self._terminated or not self._hasControl then
            self._syncing = false
            return
        end
    end
    if self._proxy:CheckBuffByKind(self._uuid, markerId) then
        self._retryRemaining = 0
        self:LogState("标记生效:" .. markerId, "等级标记已生效，等级=" .. level
            .. "，标记Buff=" .. markerId .. "，原因=" .. reason
            .. "；由装填帧事件添加对应等级加速Buff")
    else
        self:LogState("标记缺失:" .. markerId, "等级标记尚未添加成功，等级=" .. level
            .. "，标记Buff=" .. markerId .. "，请核对效果表及Buff导出；每"
            .. MARKER_RETRY_SECONDS .. "秒重试，不把请求当作成功")
    end
    self._syncing = false
end

function XBuffScript7100520:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._terminated then return end
    self._hasControl = true
    self._retryRemaining = 0
    self._lastLogState = nil
    self:SyncLevelMarker(isGainControl and "重新接管控制" or "主Buff初始化")
end

function XBuffScript7100520:Update(dt)
    Base.Update(self, dt)
    if self._terminated or not self._hasControl then return end
    self._retryRemaining = math.max(0, self._retryRemaining - dt)
    self:SyncLevelMarker("等级变化或标记状态核对")
end

function XBuffScript7100520:CancelControl()
    if not self._hasControl then return end
    self._hasControl = false
    self:LogState("失去控制", "失去控制，不撤销其它端正在使用的同步等级标记")
    Base.CancelControl(self)
end

function XBuffScript7100520:Terminate()
    if self._terminated then return end
    self._terminated = true
    if self._hasControl then
        self:ClearMarkersExcept(nil)
        self:LogState("主Buff结束", "主Buff结束，已清理三个等级标记；不接管或强制中断当前动作")
    else
        self:LogState("无控制结束", "脚本结束时无控制权，不修改其它端的同步等级标记")
    end
    self._hasControl = false
    Base.Terminate(self)
end

return XBuffScript7100520
