-- 换弹加速词缀7100545：同时覆盖不开镜普通换弹和开镜精准换弹，不负责开镜动作本身。
-- 流程：自己获得7000024或7000025 -> 锁定本轮等级倍率 -> 加速角色时间 -> 原装填脚本补弹并移除状态 -> 撤销加速。
-- 不释放独立换弹技能，不改按键，不重播动画，不自行加子弹或扣库存，不改7000024/7000025的2.1/3.2秒阈值。
-- 原补弹脚本使用角色时间；角色时钟和动画一起提速，实际补弹也提前，不再额外缩短计时而产生双重加速。
-- 这仍是角色整体时间缩放，装填期间的移动、其它角色计时也会受影响，不是动画层专用加速。
-- 临时接法：直接调用角色的按Buff实例时间缩放接口，不通过表格加速Magic，因此下方倍率就是实际输入。
-- 每个词缀实例使用自己的运行时Buff编号，退出只移除自己的来源，不用强制设置全局速度为一来覆盖其它效果。
-- 引擎此通道的多个非零Buff来源取最后一个，零速来源保持最高优先；不宣称与其它Buff来源倍率连乘。
-- 该接口本地执行且不主动网络同步；本版本供本地引擎验收，联机镜像与控制权迁移仍需另外实机核验。
-- 等级在本轮开始时锁定，下轮使用新等级；词缀中途移除立即恢复，装填计时不重置。
-- 词缀中途挂载也能发现正在装填的状态，只加速剩余部分；完成、取消、死亡、失控均撤销本实例缩放。
-- 精准装填遮罩仍沿用角色原来的UI逻辑，本文件不修改0.5秒参数，不把计时提速当成UI已经同步。

-- 可调参数：一至三级的实际速度倍率；一点五表示速度提高百分之五十，不是时间减半。
local NORMAL_RELOAD_SPEED_BY_LEVEL = { 1.5, 2.5, 3.5 } -- 不开镜：三级可分别修改。
local AIM_RELOAD_SPEED_BY_LEVEL = { 1.5, 2.5, 3.5 } -- 开镜：三级可分别修改。
local SCRIPT_VERSION = "20261106-普通精准换弹角色时间加速"
local ENABLE_DEBUG_LOG = true
local FAILURE_RETRY_SECONDS = 1 -- 调用失败重试与同类拒绝日志的间隔，单位为战斗秒。
local RELOAD_MODES = {
    [7000024] = { name = "不开镜普通换弹", attribute = 50, speeds = NORMAL_RELOAD_SPEED_BY_LEVEL },
    [7000025] = { name = "开镜精准换弹", attribute = 51, speeds = AIM_RELOAD_SPEED_BY_LEVEL },
}

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100545 : XBuffBase
local XBuffScript7100545 = XDlcScriptManager.RegBuffScript(7100545, "XBuffScript7100545", Base)

function XBuffScript7100545:Ctor()
    self._hasControl, self._terminated = false, false
    self._run, self._scaleNpc = nil, nil
    self._cleanupPending = false
    self._serial, self._retryAt = 0, 0
    self._logTimes = {}
end

function XBuffScript7100545:Log(reason, run, limited)
    if not ENABLE_DEBUG_LOG then return end
    if limited then
        local now = self._proxy:GetFightTime()
        local last = self._logTimes[reason]
        if last and now >= last and now - last < FAILURE_RETRY_SECONDS then return end
        self._logTimes[reason] = now
    end
    run = run or self._run or {}
    XLog.Debug("[指挥官换弹加速7100545] " .. reason .. "，角色=" .. tostring(self._uuid)
        .. "，目标=" .. tostring(self._uuid)
        .. "，主Buff实例=" .. tostring(self._buffUUID) .. "，装填Buff=" .. tostring(run.mode)
        .. "，装填实例=" .. tostring(run.buffUUID) .. "，模式=" .. tostring(run.name)
        .. "，等级=" .. tostring(run.level) .. "，倍率=" .. tostring(run.scale)
        .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. tostring(run.actionId)
        .. "，动作代次=" .. tostring(run.actionCastId) .. "，装填轮次=" .. tostring(run.serial)
        .. "，修订=" .. SCRIPT_VERSION)
end

function XBuffScript7100545:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcDying)
end

function XBuffScript7100545:GetOwner()
    return self._proxy.Level:GetActor(self._uuid)
end

function XBuffScript7100545:CanRun()
    if self._terminated or not self._hasControl then return false end
    local npc = self:GetOwner()
    return npc ~= nil and npc.IsLocalControl and not self._proxy:IsNpcDead(self._uuid)
end

function XBuffScript7100545:HasReload(mode)
    return self._proxy:GetBuffStacks(self._uuid, mode) > 0
end

-- 事件漏到、先挂装填后挂词缀时也能发现真实状态；不是从动画名猜装填是否存在。
function XBuffScript7100545:FindReloadMode()
    if self._run and self:HasReload(self._run.mode) then return self._run.mode end
    if self:HasReload(7000025) then return 7000025 end
    if self:HasReload(7000024) then return 7000024 end
end

function XBuffScript7100545:RemoveOwnScale(reason)
    local npc = self._scaleNpc
    if not npc then return true end
    if self:GetOwner() ~= npc then
        self:Log("原角色实体已移除或更换，放弃旧实体引用；原因=" .. reason)
        self._scaleNpc = nil
        return true
    end
    -- 三参数重载最后一项为结束标记：按实例编号移除，并不是把Npc总速率设为一。
    local ok, errorMessage = pcall(function() npc:ChangeTimeScale(1, self._buffUUID, true) end)
    if not ok then
        self:Log("撤销本实例时间缩放失败；原因=" .. reason .. "；异常=" .. tostring(errorMessage), nil, true)
        return false
    end
    self._scaleNpc = nil
    self:Log("已撤销本实例时间缩放；原因=" .. reason)
    return true
end

function XBuffScript7100545:StopReload(reason)
    local run = self._run
    if run and not run.endLogged then
        run.endLogged = true
        local npc = self:GetOwner()
        if npc then
            local bullets = self._proxy:GetNpcAttribValue(self._uuid, RELOAD_MODES[run.mode].attribute)
            local elapsed = self._proxy:GetNpcTime(self._uuid) - run.npcStamp
            self:Log("装填状态结束；原因=" .. reason .. "；观察角色时间=" .. tostring(elapsed)
                .. "；观察战斗时间=" .. tostring(self._proxy:GetFightTime() - run.fightStamp)
                .. "；观察开始弹数=" .. tostring(run.bulletsBefore) .. "；当前弹数=" .. tostring(bullets), run)
        else
            self:Log("装填状态结束；原因=" .. reason .. "；角色实体不存在", run)
        end
    end
    if not self:RemoveOwnScale(reason) then self._cleanupPending = true; return false end
    self._cleanupPending = false
    self._run = nil
    self._retryAt = 0
    return true
end

function XBuffScript7100545:BeginReload(mode, buffUUID, reason)
    if not self:CanRun() or not RELOAD_MODES[mode] or not self:HasReload(mode) then return end
    if self._run and self._run.mode == mode then
        if not buffUUID or buffUUID == 0 or not self._run.buffUUID or self._run.buffUUID == buffUUID then
            if buffUUID and buffUUID ~= 0 then self._run.buffUUID = buffUUID end
            return
        end
    end
    local now = self._proxy:GetFightTime()
    if now < self._retryAt then return end
    if not self:StopReload("切换或开始新一轮装填") then
        self._retryAt = now + FAILURE_RETRY_SECONDS
        return
    end
    local level = self._proxy:GetBuffLevel()
    local config = RELOAD_MODES[mode]
    local valid = type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0
    local scale = valid and config.speeds[level] or nil
    local run = { mode = mode, name = config.name, level = level, scale = scale, buffUUID = buffUUID }
    if type(scale) ~= "number" or scale < 1 or scale >= math.huge or scale ~= scale then
        self._retryAt = now + FAILURE_RETRY_SECONDS
        self:Log("等级或倍率无效，不修改装填；等级只接受一至三，倍率须为大于等于一的有限数", run, true)
        return
    end
    if type(self._buffUUID) ~= "number" or self._buffUUID <= 0 or self._buffUUID % 1 ~= 0 then
        self._retryAt = now + FAILURE_RETRY_SECONDS
        self:Log("主Buff运行时实例编号无效，不添加时间缩放", run, true)
        return
    end
    local npc = self:GetOwner()
    local exists, skillId, _, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    run.skillId, run.actionId, run.actionCastId = exists and skillId or 0, actionId or 0, actionCastId or 0
    run.npcStamp = self._proxy:GetNpcTime(self._uuid)
    run.fightStamp = now
    run.bulletsBefore = self._proxy:GetNpcAttribValue(self._uuid, config.attribute)
    self._serial = self._serial + 1
    run.serial = self._serial
    self._run, self._scaleNpc = run, npc
    -- 临时直接调用C#公开接口，按主Buff实例添加本地角色时钟缩放；不包装或改写角色函数。
    local ok, errorMessage = pcall(function() npc:ChangeTimeScale(scale, self._buffUUID, false) end)
    if not ok then
        self:Log("添加本实例时间缩放失败；异常=" .. tostring(errorMessage), run, true)
        self:StopReload("添加缩放失败，撤销可能的部分执行")
        self._retryAt = now + FAILURE_RETRY_SECONDS
        return
    end
    self:Log("已请求装填加速；原因=" .. reason .. "；开始弹数=" .. tostring(run.bulletsBefore)
        .. "；原补弹脚本继续结算，不重复修改等待阈值", run)
end

function XBuffScript7100545:SyncReload(reason)
    if self._cleanupPending then
        if self._proxy:GetFightTime() < self._retryAt then return end
        if not self:StopReload("重试撤销本实例来源") then
            self._retryAt = self._proxy:GetFightTime() + FAILURE_RETRY_SECONDS
            return
        end
    end
    if not self:CanRun() then
        self:StopReload("宿主死亡、失去控制或实体失效")
        return
    end
    local mode = self:FindReloadMode()
    if self._run and (mode ~= self._run.mode or self:GetOwner() ~= self._scaleNpc) then
        if not self:StopReload("装填状态移除、模式改变或实体更换") then return end
    end
    if mode and not self._run then
        self:BeginReload(mode, nil, reason)
    elseif not mode and self._scaleNpc then
        self:RemoveOwnScale("没有有效装填状态，清理残留来源")
    end
end

function XBuffScript7100545:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._terminated then return end
    if not self:StopReload("脚本初始化或重新接管，清理本端旧来源") then return end
    self._hasControl = true
    self:Log(isGainControl and "重新接管，检查正在进行的两种装填" or "主Buff初始化，开始监听两种装填")
    self:SyncReload("初始化发现正在装填")
end

function XBuffScript7100545:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and RELOAD_MODES[buffId] then
        self:BeginReload(buffId, buffUUID, "获得真实装填Buff")
    end
end

function XBuffScript7100545:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or not self._run or self._run.mode ~= buffId then return end
    -- 同类型仍有新实例时，不因迟到的旧移除事件结束新的装填。
    if self:HasReload(buffId) then return end
    if self:StopReload("真实装填Buff移除；完成或取消以弹数与角色原流程核对") then
        self:SyncReload("装填移除后核对另一种装填状态")
    end
end

function XBuffScript7100545:OnNpcDyingEvent(npcId)
    if npcId == self._uuid then self:StopReload("角色死亡") end
end

function XBuffScript7100545:Update(dt)
    Base.Update(self, dt)
    if self._terminated or not self._hasControl then return end
    self:SyncReload("更新核对装填状态，补偿漏到事件")
end

function XBuffScript7100545:CancelControl()
    self._hasControl = false
    self:StopReload("失去控制，撤销本端缩放")
    Base.CancelControl(self)
end

function XBuffScript7100545:Terminate()
    if self._terminated then return end
    self._terminated, self._hasControl = true, false
    self:StopReload("主Buff结束")
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDying)
    self:Log("主Buff结束，已解除监听；未强制结束原装填")
    if self._luaEventDict then Base.Terminate(self) end
end

return XBuffScript7100545
