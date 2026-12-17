--v10
-- 20261204_加速枪一闪流程：本轮正式输入、目标和模板复验后，动作提交前由523随机安全换位2米。
-- 枪一闪1：本文件只处理正式输入、动作起手与本Skill输出轨的配对清理。
-- 只接受普攻键1、蓝球键15；处决200及旧105不进入523，第二枪可以在这两个键间换键接续。
-- 普攻与蓝球共用目标规则，预检和Begin须使用一致规则。
-- 本Skill仅负责正式输入和动作；开火前控制、定向表现弹及到点伤害由Buff523处理。
-- 首枪开火0.2秒后Buff523开放蓝球和普攻打断接续；本Skill输出占用释放后，首枪Action仍可继续播放。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local SkillBase = require("Skill/Common/XSkillBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkillGunFlash1 : XSkillBase
---@field GunFlashStage number 枪一闪阶段
---@field GunFlashAction number 本阶段正式动作编号
---@field GunFlashBuff number 主词缀编号
---@field GunFlashNpc number 指挥官单位编号
---@field _gunFlashBuff XBuffScript7100523|boolean 当前枪一闪Buff实例，false表示失效
---@field _gunFlashCastId number 当前Skill执行批次，不是Action批次
---@field _gunFlashTargetId number Buff冻结的目标NpcUUID
---@field _operationAttack StatusSyncFight.ENpcOperationKey 运行时普攻键枚举
---@field _operationBall2 StatusSyncFight.ENpcOperationKey 运行时蓝球键枚举
local SkillScript = XDlcScriptManager.RegSkillScript(7000124, "XSkillGunFlash1", SkillBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs 枪一闪Skill自身代理
function SkillScript:Ctor(proxy)
    self._proxy = proxy
    self.GunFlashStage = 1
    self.GunFlashAction = 7000129
    self.GunFlashBuff = 7100523
    self.GunFlashNpc = 7000
    self._gunFlashBuff = false
    self._gunFlashCastId = 0
    self._gunFlashTargetId = 0
    self._operationAttack = CS.StatusSyncFight.ENpcOperationKey.Attack
    self._operationBall2 = CS.StatusSyncFight.ENpcOperationKey.Ball2
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function SkillScript:CancelControl()
    if self._gunFlashCastId > 0 then
        self:AbortGunFlashCast(self._gunFlashCastId)
    end
    SkillBase.CancelControl(self)
end

function SkillScript:Terminate()
    if self._gunFlashCastId > 0 then
        self:AbortGunFlashCast(self._gunFlashCastId)
    end
    SkillBase.Terminate(self)
end

--------------------------------------------------------------------ILuaFightSkillScript--------------------------------------------------------------------
---@return boolean 是否存在可用的枪一闪候选
function SkillScript:IsReady()
    local buff = self:GetGunFlashBuff()
    if not buff then
        return false
    end
    -- 先登记真实实例再检查输入；已有运行时IsReady(nil)即使返回false，也可供Buff完成首次自动绑定。
    buff:BindGunFlashSkill(self.GunFlashStage, self)
    if not self.InputActive or not self:CanRunPlayerInput() then
        return false
    end
    -- 运行时IsReady(info)只暂存来源组，不传本次键给Lua；不得读取上一轮CastOperationKey冒充本次输入。
    -- 普攻和蓝球共享索敌条件，Exec只按本次实际消费的这两个键复验。
    return buff:CanCastGunFlash(self.GunFlashStage, 15) and self:CheckGunFlashActionReady()
end

function SkillScript:Exec()
    local runtimeSkill = self:GetGunFlashRuntimeSkill()
    if not runtimeSkill then
        XLog.Error("[枪一闪]正式执行缺少已有Skill运行时", self._uuid, self.SkillId, self.GunFlashAction, self.GunFlashBuff)
        return
    end
    local castId = self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId)
    -- 7.0版本冲锋临时实现：仅读取已有运行时本次实际消费的键；正式代理开放请求快照后替换此处及Ctor枚举缓存。
    local operationKey = runtimeSkill.CastOperationKey
    local inputKey = -1
    if operationKey == self._operationAttack then
        inputKey = 1
    elseif operationKey == self._operationBall2 then
        inputKey = 15
    end
    local buff = self:GetGunFlashBuff()
    if buff then
        buff:BindGunFlashSkill(self.GunFlashStage, self)
    end
    if not buff or not self.InputActive or not self:CanRunPlayerInput() or inputKey < 0 then
        if IsDebug then
            XLog.Debug("[枪一闪]正式执行拒绝，词缀/输入/控制权无效", self._uuid, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:EndGunFlashOutput(castId)
        return
    end
    self._gunFlashBuff = buff
    self._gunFlashCastId = castId
    self._gunFlashTargetId = 0
    if not buff:CanCastGunFlash(self.GunFlashStage, inputKey) then
        if IsDebug then
            XLog.Debug("[枪一闪]实际输入键或本轮资格复验失败", self._uuid, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:AbortGunFlashCast(castId)
        return
    end
    local actionTemplate = self._proxy:GetSkillActionTemplate(self.GunFlashAction)
    if not actionTemplate then
        XLog.Error("[枪一闪]缺少正式动作配置", self._uuid, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
        self:AbortGunFlashCast(castId)
        return
    end
    -- Begin只预留本轮与冻结目标；524/591须留到正式动作起手后消费，避免动作条件因提前清资格而失败。
    local targetId = buff:BeginGunFlash(self.GunFlashStage, castId, inputKey)
    if not targetId or targetId <= 0 then
        if IsDebug then
            XLog.Debug("[枪一闪]预留起手失败或无合法目标", self._uuid, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:AbortGunFlashCast(castId)
        return
    end
    self._gunFlashTargetId = targetId
    if IsDebug then
        XLog.Debug("[枪一闪 v10]提交正式首枪动作", self._uuid, targetId, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
    end
    -- 始终使用本Skill自身代理；起止时间读取正式Action配置，不猜测动画裁剪参数。
    local started = self._proxy:CastActionToTargetEx(self._uuid, self.GunFlashAction, targetId, actionTemplate.StartTime, actionTemplate.EndTime)
    if not started then
        if IsDebug then
            XLog.Debug("[枪一闪]正式动作起手失败", self._uuid, targetId, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:AbortGunFlashCast(castId)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return XBuffScript7100523|boolean 正式角色登记的主词缀实例
function SkillScript:GetGunFlashBuff()
    if not self._proxy:CheckNpc(self._uuid) then
        return false
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.ScriptId == 0 then
        return false
    end
    -- 与刀一闪一致，按单位模板或基础模板兼容男女指挥官。
    if template.Id ~= self.GunFlashNpc and template.Id ~= 7101 and template.BaseNpcId ~= self.GunFlashNpc and template.BaseNpcId ~= 7101 then
        return false
    end
    local commander = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, template.ScriptId)
    if not commander or not commander.GetGunFlash523 then
        return false
    end
    return commander:GetGunFlash523() or false
end

---@return boolean 动作与输出轨正式条件是否允许
function SkillScript:CheckGunFlashActionReady()
    return self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId)
        and self._proxy:CheckCanCastSkill(self._uuid)
        and self._proxy:CheckNpcActionCondition(self._uuid, self.GunFlashAction)
        and self._proxy:CheckNpcCanAbortCurrentAction(self._uuid, self.GunFlashAction)
end

---@return StatusSyncFight.XSkill|false 已有Skill运行时对象
function SkillScript:GetGunFlashRuntimeSkill()
    -- 7.0版本冲锋临时实现：输入来源、输出收尾和自动承接暂读取引擎运行时实例。
    -- 7.0版本冲锋临时实现：代理缺少当前请求键与受控自动输出入口；只取已配置实例，不新建C#对象或Skill。
    -- 撤除：正式代理开放本次输入快照及指定Skill输出请求后，删除本函数与片段收尾临时访问。
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    if not npc or not npc.SkillComponentNew then
        return false
    end
    local found, runtimeSkill = npc.SkillComponentNew:TryGetSkill(self.SkillId)
    if not found then
        return false
    end
    return runtimeSkill
end

---@param castId number 要结束的Skill执行批次
function SkillScript:EndGunFlashOutput(castId)
    -- 7.0版本冲锋临时实现：无动作失败与Buff确认最终退出时，仅结束本技能本批次的已有输出片段。
    -- OnOwnerEnd不Abort动作、不改公共类；正式代理开放配对输出结束接口后替换整个函数。
    local runtimeSkill = self:GetGunFlashRuntimeSkill()
    if not runtimeSkill or self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) ~= castId then
        return
    end
    local fragments = runtimeSkill.OutputFragmentCollection
    local enumerator = fragments:GetEnumerator()
    while self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) == castId and enumerator:MoveNext() do
        enumerator.Current:OnOwnerEnd()
    end
    enumerator:Dispose()
end

---@param castId number Buff已确认退出的Skill执行批次
function SkillScript:ReleaseGunFlashCast(castId)
    if self._gunFlashCastId ~= castId then
        return
    end
    if IsDebug then
        XLog.Debug("[枪一闪]释放首枪末姿势后的输出占用", self._uuid, self._gunFlashTargetId, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
    end
    self:EndGunFlashOutput(castId)
    self._gunFlashCastId = 0
    self._gunFlashTargetId = 0
    self._gunFlashBuff = false
end

---@param castId number 失败或失去控制权的Skill执行批次
function SkillScript:AbortGunFlashCast(castId)
    if self._gunFlashCastId ~= castId then
        return
    end
    local buff = self._gunFlashBuff
    if IsDebug then
        XLog.Debug("[枪一闪]失败或中断通知Buff", self._uuid, self._gunFlashTargetId, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
    end
    self:ReleaseGunFlashCast(castId)
    if buff then
        buff:OnGunFlashSkillFinish(self.GunFlashStage, castId, true)
    end
end

return SkillScript

