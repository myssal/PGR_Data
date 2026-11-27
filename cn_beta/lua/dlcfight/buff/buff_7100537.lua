-- 主词缀7100537保持为常驻监听类增益；只认指挥官自施加7000045，立即读取当前锁定目标。
-- 当前目标须为存活敌方普通小怪且没有高亮红、蓝、黄球；精英、首领不施加眩晕。
-- 可调眩晕时间由7100539的增益表控制，单位为秒；既有3秒保持，不在脚本中改时长。
-- 7100539的同号添加增益效果须按三级配置，按当前主增益的合法整数等级1、2、3原样传级。
-- 各级效果直接使用用户最新表格；持续时间仍是表内统一3秒，本文件不修改表或自行放大数值。
-- 球槽为空时按该槽不存在继续检查；诊断间隔单位为秒，只影响日志频率。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100537 : XBuffBase
local XBuffScript7100537 = XDlcScriptManager.RegBuffScript(7100537, "XBuffScript7100537", Base)

-- 指挥官给自己添加强力跳跃标记时，使当前锁定的非色球状态普通小怪眩晕。
local COMMANDER_NPC_ID = 7000
local STRONG_JUMP_BUFF_ID = 7000045
local STUN_BUFF_MAGIC_ID = 7100539
local BALL_SLOT_MAX_COUNT = 6
local BALL_STATE_HIGHLIGHT = 3
local DIAGNOSTIC_INTERVAL_SECONDS = 1

function XBuffScript7100537:LogDiagnostic(reason, targetUUID, level, detail)
    if not XLog or not XLog.Debug then
        return
    end
    local now = self._proxy:GetFightTime()
    self._diagnosticTimes = self._diagnosticTimes or {}
    local last = self._diagnosticTimes[reason]
    if last ~= nil and now >= last and now - last < DIAGNOSTIC_INTERVAL_SECONDS then
        return
    end
    self._diagnosticTimes[reason] = now
    XLog.Debug(string.format("[指挥官词缀7100537] %s；角色=%s；目标=%s；触发增益=%s；眩晕效果=%s；等级=%s；详情=%s",
        reason, tostring(self._uuid), tostring(targetUUID), tostring(STRONG_JUMP_BUFF_ID),
        tostring(STUN_BUFF_MAGIC_ID), tostring(level), tostring(detail)))
end

function XBuffScript7100537:GetValidBuffLevel(targetUUID)
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end
    self:LogDiagnostic("等级非法，取消眩晕", targetUUID, level)
    return nil
end

function XBuffScript7100537:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:LogDiagnostic(isGainControl and "接管初始化，等待新加强力跳跃标记" or "增益初始化，等待强力跳跃标记")
end

function XBuffScript7100537:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 红、蓝、黄球的高亮表示对应流程正在进行；未点亮、待激活和灰置不算色球状态。
function XBuffScript7100537:IsTargetInColorBallState(targetUUID)
    for index = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(index, targetUUID)
        end)
        -- 球槽接口内部缓存未初始化时会抛空引用；按未检测到色球状态继续本次踩踏。
        if not ok then
            self:LogDiagnostic("球槽读取异常，按未检测到色球继续", targetUUID, nil, context)
            return false
        end
        if context == nil then
            self:LogDiagnostic("球槽不存在，继续检查后续槽位", targetUUID, nil, index)
        end
        -- 返回值使用引擎共享缓冲表，必须在下一次查询前读完，不能缓存整张表。
        if context ~= nil and context.State == BALL_STATE_HIGHLIGHT
            and (context.Color == 1 or context.Color == 2 or context.Color == 3) then
            return true
        end
    end
    return false
end

---@param casterNpcUUID number 新增标记的施加者实体编号
---@param npcUUID number 新增标记的接收者实体编号
---@param buffId number 新增标记的配置编号
---@param buffUUId number 新增标记的运行时编号
function XBuffScript7100537:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    -- 只认持有者给自己新加7000045；其他角色、其他效果和眩晕自身的添加事件不触发。
    if buffId ~= STRONG_JUMP_BUFF_ID then
        return
    end
    if npcUUID ~= self._uuid or casterNpcUUID ~= self._uuid then
        self:LogDiagnostic("标记不是持有者自施加，取消眩晕", npcUUID, nil,
            "施加者=" .. tostring(casterNpcUUID))
        return
    end
    self:LogDiagnostic("获得自施加强力跳跃标记，检查当前目标", nil, nil,
        "标记运行编号=" .. tostring(buffUUId))

    -- 锁定管理器读取本端当前操控角色的目标，后台或其他玩家不能借用本端锁定。
    if self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
        self:LogDiagnostic("持有者不是本端操控角色，取消眩晕")
        return
    end
    local ownerTemplate = self._proxy:GetNpcTemplate(self._uuid)
    if ownerTemplate == nil
        or (ownerTemplate.BaseNpcId ~= COMMANDER_NPC_ID and ownerTemplate.Id ~= COMMANDER_NPC_ID) then
        self:LogDiagnostic("持有者模板不是指挥官，取消眩晕")
        return
    end

    -- 第一个返回值是锁定点编号，第二个才是被锁定目标所属的实体编号。
    local _, targetUUID = self._proxy:GetLockTarget()
    if targetUUID == nil or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckNpc(targetUUID) then
        self:LogDiagnostic("当前锁定目标无效，取消眩晕", targetUUID)
        return
    end

    local targetTemplate = self._proxy:GetNpcTemplate(targetUUID)
    -- 单位表Kind为3才是普通小怪；4为精英、5为首领，均不施加眩晕。
    if targetTemplate == nil or targetTemplate.Kind ~= ENpcKind.NormalMonster then
        self:LogDiagnostic("目标不是普通小怪，取消眩晕", targetUUID, nil,
            targetTemplate and targetTemplate.Kind)
        return
    end
    if self._proxy:IsNpcDead(targetUUID)
        or self._proxy:GetNpcCamp(targetUUID) == self._proxy:GetNpcCamp(self._uuid) then
        self:LogDiagnostic("目标死亡或属于同阵营，取消眩晕", targetUUID)
        return
    end
    if self:IsTargetInColorBallState(targetUUID) then
        self:LogDiagnostic("目标处于高亮色球状态，取消眩晕", targetUUID)
        return
    end

    local level = self:GetValidBuffLevel(targetUUID)
    if level == nil then
        return
    end

    -- 7100539必须配成有持续时间的Buff；同号添加Buff效果负责施加，眩晕时长由表控制。
    -- 以本次添加事件为准，不额外检查伤害、动作或距离，也不延迟重新索敌。
    self._proxy:ApplyMagic(self._uuid, targetUUID, STUN_BUFF_MAGIC_ID, level)
    self:LogDiagnostic("条件满足，已请求按等级施加眩晕", targetUUID, level,
        "标记运行编号=" .. tostring(buffUUId))
end

function XBuffScript7100537:Terminate()
    self:LogDiagnostic("增益结束，注销强力跳跃标记监听")
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    Base.Terminate(self)
end

return XBuffScript7100537
