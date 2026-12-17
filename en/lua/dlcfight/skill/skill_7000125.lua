--v15
-- 20261202_追加精准枪处决纯表现：同轮B/C/D→7000136（Attack119，0.43到2.63秒）→固定7000126（Attack97）；不新增伤害、处决或子弹。
-- 20261202_原地枪一闪：二枪存活目标改为正式NPC动作目标，供LookAt帧事件持续瞄准；身份失效仍按原记录点起手，不改开火或97接续。
-- B/C/D共用脚本7000125，技能编号取self.SkillId，起手动作取Template.ActionList1的首项。
-- 首枪开火0.2秒后只接收普攻和蓝球，保留本次Skill批次并立即打断首枪接续；处决不预约接枪。
-- 超时由Buff以0批次通过原有三参输出轨创建二枪批次，与手动键走同一接续路径。
-- 首枪成立后只由按键或超时决定接续；第二枪主体结束就由Buff调用本Skill承接97，命中与伤害独立。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local SkillBase = require("Skill/Common/XSkillBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkillGunFlash2 : XSkillBase
---@field GunFlashStage number 枪一闪阶段
---@field GunFlashAction number 本阶段正式动作编号
---@field GunFlashBuff number 主词缀编号
---@field GunFlashNpc number 指挥官单位编号
---@field _gunFlashBuff XBuffScript7100523|boolean 当前枪一闪Buff实例，false表示失效
---@field _gunFlashCastId number 当前预约或正式Skill执行批次
---@field _gunFlashInputKey number 预约输入键，0仅用于超时提交
---@field _hasGunFlashStartRequest boolean 本批次已进入起手，防止同步回调重复提交
---@field _gunFlashTargetId number Buff冻结的目标NpcUUID
---@field _operationAttack StatusSyncFight.ENpcOperationKey 运行时普攻键枚举
---@field _operationBall2 StatusSyncFight.ENpcOperationKey 运行时蓝球键枚举
---@field GunFlashRecoilAction number 最终后摇动作编号
---@field _operationNone StatusSyncFight.ENpcOperationKey 自动输出的空输入枚举
---@field _automaticCastId number 同步自动提交预期批次，0表示未提交
---@field _hasGunFlashRecoil boolean 当前批次是否已提交最终后摇
---@field _lastAcceptedGunFlashCastId number 最近一次真实动作起手成功的Skill批次
---@field GunFlashExecutionAction number ActionList1第二项，须为纯表现动作7000136
---@field _hasGunFlashExecutionRequest boolean 本轮已提交中间演出，防止同步回调重入
---@field _hasGunFlashExecutionStarted boolean 本轮演出已核实真实起手
---@field _gunFlashExecutionActionCastId number 本轮演出的正式Action批次
local SkillScript = XDlcScriptManager.RegSkillScript(7000125, "XSkillGunFlash2", SkillBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs 枪一闪Skill自身代理
function SkillScript:Ctor(proxy)
    self._proxy = proxy
    self.GunFlashStage = 2
    self.GunFlashAction = 0
    self.GunFlashBuff = 7100523
    self.GunFlashNpc = 7000
    self._gunFlashBuff = false
    self._gunFlashCastId = 0
    self._gunFlashInputKey = 0
    self._hasGunFlashStartRequest = false
    self._gunFlashTargetId = 0
    self._operationAttack = CS.StatusSyncFight.ENpcOperationKey.Attack
    self._operationBall2 = CS.StatusSyncFight.ENpcOperationKey.Ball2
    self.GunFlashRecoilAction = 7000126
    self.GunFlashExecutionAction = 0
    self._hasGunFlashExecutionRequest = false
    self._hasGunFlashExecutionStarted = false
    self._gunFlashExecutionActionCastId = 0
    self._operationNone = CS.StatusSyncFight.ENpcOperationKey.None
    self._automaticCastId = 0
    self._hasGunFlashRecoil = false
    self._lastAcceptedGunFlashCastId = 0
end

---@param isGainControl boolean 是否重新获得控制权
function SkillScript:ScriptInit(isGainControl)
    SkillBase.ScriptInit(self, isGainControl)
    local skillId = self.SkillId
    if skillId ~= 7000125 and skillId ~= 7000127 and skillId ~= 7000128 then
        self.GunFlashAction = 0
        XLog.Error("[枪一闪]二枪脚本挂载了非B/C/D技能", self._uuid, skillId, self.GunFlashBuff)
        return
    end
    self.GunFlashAction = self.Template.ActionList1[1] or 0
    self.GunFlashExecutionAction = self.Template.ActionList1[2] or 0
    -- 只接受本次三动作配置；旧配置未导出时跳过新增演出，不能把97误当作中间动作。
    if self.GunFlashExecutionAction ~= 7000136 or self.Template.ActionList1[3] ~= self.GunFlashRecoilAction then
        self.GunFlashExecutionAction = 0
        XLog.Error("[枪一闪]二枪三动作配置未就绪，跳过新增演出并保留原97，角色", self._uuid,
            "技能", skillId, "中间动作", self.Template.ActionList1[2], "末项", self.Template.ActionList1[3], "Buff", self.GunFlashBuff)
    elseif IsDebug then
        XLog.Debug("[枪一闪]二枪三动作配置已加载，角色", self._uuid, "技能", skillId,
            "二枪", self.GunFlashAction, "纯表现", self.GunFlashExecutionAction, "后摇", self.GunFlashRecoilAction, "Buff", self.GunFlashBuff)
    end
    if self.GunFlashAction <= 0 then
        XLog.Error("[枪一闪]二枪缺少ActionList1首项", self._uuid, skillId, self.GunFlashBuff)
    end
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
---@return boolean 是否可预约或通过自动输出轨正式起手
function SkillScript:IsReady()
    if self.GunFlashAction <= 0 then
        return false
    end
    local buff = self:GetGunFlashBuff()
    if not buff or not buff:IsGunFlashSecondSelected(self.SkillId) then
        return false
    end
    -- Buff可用引擎预检登记实际选中实例，即使此时已超过手动预约窗口。
    buff:BindGunFlashSkill(self.GunFlashStage, self)
    if self._gunFlashCastId > 0 or not self:CanRunPlayerInput() then
        return false
    end
    if self._automaticCastId > 0 then
        return buff:CanStartGunFlashSecond(self.SkillId) and self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId)
    end
    -- 蓝球和普攻只决定接枪时机，不额外检查敌人、破韧或命中。
    return self.InputActive and buff:CanCastGunFlash(self.GunFlashStage, 15)
        and self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId)
end

function SkillScript:Exec()
    local runtimeSkill = self:GetGunFlashRuntimeSkill()
    if not runtimeSkill then
        XLog.Error("[枪一闪]二枪执行缺少已有Skill运行时", self._uuid, self.SkillId, self.GunFlashAction, self.GunFlashBuff)
        return
    end
    local castId = self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId)
    if castId <= 0 or self._gunFlashCastId == castId then
        return
    end
    if self._gunFlashCastId > 0 then
        -- 正常输入已在IsReady拦截；若引擎仍递增了批次，旧预约不可继续使用。
        self:AbortGunFlashCast(self._gunFlashCastId)
        self:EndGunFlashOutput(castId)
        return
    end

    -- 7.0版本冲锋临时实现：从当前运行时读取引擎实际消费的键；代理开放输入快照后替换。
    local operationKey = runtimeSkill.CastOperationKey
    local isAutomatic = self._automaticCastId == castId and operationKey == self._operationNone
    local inputKey = -1
    if isAutomatic then
        inputKey = 0
    elseif self._automaticCastId == 0 and operationKey == self._operationAttack then
        inputKey = 1
    elseif self._automaticCastId == 0 and operationKey == self._operationBall2 then
        inputKey = 15
    end

    local buff = self:GetGunFlashBuff()
    if self.GunFlashAction <= 0 or not buff or not buff:IsGunFlashSecondSelected(self.SkillId) or not self:CanRunPlayerInput()
        or inputKey < 0 or not isAutomatic and not self.InputActive then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪入口拒绝，检查实际变体、输入或控制权", self._uuid, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:EndGunFlashOutput(castId)
        return
    end

    buff:BindGunFlashSkill(self.GunFlashStage, self)
    -- 先保存上下文，Buff解冻期间的任何同步回调都能按实际Skill批次校验。
    self._gunFlashBuff = buff
    self._gunFlashCastId = castId
    self._gunFlashInputKey = inputKey
    if isAutomatic then
        if not self:StartReservedGunFlashSecond(castId, inputKey) then
            self:AbortGunFlashCast(castId)
        end
        return
    end
    if not buff:RequestGunFlashSecond(self.SkillId, castId, inputKey) then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪手动预约被拒绝", self._uuid, self.SkillId, self.GunFlashAction, castId, inputKey, self.GunFlashBuff)
        end
        self:ReleaseGunFlashCast(castId)
    elseif self._gunFlashCastId == castId and IsDebug then
        XLog.Debug("[枪一闪]二枪同步起手成功，角色", self._uuid, "技能", self.SkillId, "动作", self.GunFlashAction,
            "技能批次", castId, "按键", inputKey, "Buff", self.GunFlashBuff)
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

---@param castId number 手动保留或自动输出产生的实际Skill批次
---@param inputKey number 预约时的实际按键，0仅用于超时提交
---@return boolean 本批次是否成功起手
function SkillScript:StartReservedGunFlashSecond(castId, inputKey)
    local buff = self._gunFlashBuff
    local skillId = self.SkillId
    local actionId = self.GunFlashAction
    if castId <= 0 or self._gunFlashCastId ~= castId or self._gunFlashInputKey ~= inputKey or not buff
        or self._proxy:GetNpcSkillCastId(self._uuid, skillId) ~= castId then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪接续拒绝，预约批次或键已失效", self._uuid, skillId, actionId, castId, inputKey, self.GunFlashBuff)
        end
        return false
    end
    if self._hasGunFlashStartRequest then
        return self._lastAcceptedGunFlashCastId == castId
    end
    if not self:CanRunPlayerInput() or self:GetGunFlashBuff() ~= buff or not buff:CanStartGunFlashSecond(skillId) then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪接续拒绝，末姿势资格或控制权无效", self._uuid, skillId, actionId, castId, inputKey, self.GunFlashBuff)
        end
        return false
    end
    local actionTemplate = self._proxy:GetSkillActionTemplate(actionId)
    if not actionTemplate then
        XLog.Error("[枪一闪]二枪缺少实际变体的动作配置", self._uuid, skillId, actionId, castId, self.GunFlashBuff)
        self:AbortGunFlashCast(castId)
        return false
    end

    self._hasGunFlashStartRequest = true
    local targetId = buff:BeginGunFlash(self.GunFlashStage, castId, inputKey)
    if self._gunFlashCastId ~= castId or self._gunFlashBuff ~= buff then
        return false
    end
    if not targetId or targetId <= 0 or self._proxy:GetNpcSkillCastId(self._uuid, skillId) ~= castId then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪正式起手失败，复验目标或当前批次无效", self._uuid, skillId, actionId, castId, inputKey, self.GunFlashBuff)
        end
        self:AbortGunFlashCast(castId)
        return false
    end
    self._gunFlashTargetId = targetId
    if IsDebug then
        XLog.Debug("[枪一闪]二枪提交实际动作", self._uuid, targetId, skillId, actionId, castId, inputKey, self.GunFlashBuff)
    end

    -- 手动已占轨，自动也已由引擎占轨；只用本Skill代理承接动作，继承原Skill与输入归属。
    -- 存活且身份未变的二枪目标交给正式动作，A100的LookAt帧事件可跟随本枪目标；不在转身中重新索敌。
    -- 起手前已失效或编号被复用时，沿原记录坐标完成动作，两枪与97的推进规则不变。
    local target = buff:GetGunFlashEnemy(targetId, false)
    local useNpcTarget = target and target == buff._targetActors[2] or false
    local started
    if useNpcTarget then
        started = self._proxy:CastActionToTargetEx(self._uuid, actionId, targetId, actionTemplate.StartTime, actionTemplate.EndTime)
    else
        local targetPosition = buff._shotTargetPositions[2]
        started = self._proxy:CastActionToPositionExOptimise(self._uuid, actionId,
            targetPosition.x, targetPosition.y, targetPosition.z, actionTemplate.StartTime, actionTemplate.EndTime)
    end
    local hasAction, actualSkillId, actualCastId, actualActionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not started or self._gunFlashCastId ~= castId or not hasAction or actualSkillId ~= skillId or actualCastId ~= castId or actualActionId ~= actionId then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪动作起手失败或已被同步中断", self._uuid, targetId, skillId, actionId, castId, inputKey, self.GunFlashBuff)
        end
        self:AbortGunFlashCast(castId)
        return false
    end
    self._lastAcceptedGunFlashCastId = castId
    if IsDebug then
        XLog.Debug("[枪一闪 v15]二枪实际动作已起手", self._uuid, targetId, skillId, actionId, castId, actionCastId, self.GunFlashBuff, "NPC目标跟随", useNpcTarget)
    end
    return true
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
    if not found or not runtimeSkill then
        return false
    end
    return runtimeSkill
end

---@param castId number 要结束的Skill执行批次
function SkillScript:EndGunFlashOutput(castId)
    -- 7.0版本冲锋临时实现：仅结束本技能本批次的输出片段，轨道仍由引擎管理。
    -- OnOwnerEnd只设置片段状态；正式代理开放配对输出结束接口后替换。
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

---@param castId number Buff要释放的手动预约或正式Skill批次
function SkillScript:ReleaseGunFlashCast(castId)
    if castId <= 0 or self._gunFlashCastId ~= castId then
        return
    end
    if IsDebug then
        XLog.Debug("[枪一闪]释放二枪预约或动作上下文", self._uuid, self._gunFlashTargetId, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
    end
    self:EndGunFlashOutput(castId)
    self._gunFlashCastId = 0
    self._gunFlashInputKey = 0
    self._hasGunFlashStartRequest = false
    self._gunFlashTargetId = 0
    self._gunFlashBuff = false
    self._hasGunFlashRecoil = false
    self._hasGunFlashExecutionRequest = false
    self._hasGunFlashExecutionStarted = false
    self._gunFlashExecutionActionCastId = 0
end

---@param castId number 失败或失去控制权的Skill执行批次
function SkillScript:AbortGunFlashCast(castId)
    if castId <= 0 or self._gunFlashCastId ~= castId then
        return
    end
    local buff = self._gunFlashBuff
    local skillId = self.SkillId
    if IsDebug then
        XLog.Debug("[枪一闪]失败或中断通知Buff", self._uuid, self._gunFlashTargetId, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
    end
    self:ReleaseGunFlashCast(castId)
    if buff then
        buff:OnGunFlashSkillFinish(self.GunFlashStage, castId, true, skillId)
    end
end

---@param castId number 第二枪正式Skill批次
---@return boolean 是否核实本轮7000136真实起手
---@return number 纯表现动作批次，未起手为0
function SkillScript:ConfirmGunFlashExecutionPresentation(castId)
    if castId <= 0 or self._gunFlashCastId ~= castId or not self._hasGunFlashExecutionRequest
        or not self._gunFlashBuff or self:GetGunFlashBuff() ~= self._gunFlashBuff then
        return false, 0
    end
    local hasAction, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not hasAction or skillId ~= self.SkillId or skillCastId ~= castId
        or actionId ~= self.GunFlashExecutionAction or actionCastId <= 0 then
        return false, 0
    end
    if self._hasGunFlashExecutionStarted then
        return actionCastId == self._gunFlashExecutionActionCastId, self._gunFlashExecutionActionCastId
    end
    self._hasGunFlashExecutionStarted = true
    self._gunFlashExecutionActionCastId = actionCastId
    if IsDebug then
        XLog.Debug("[枪一闪]精准枪处决纯表现真实起手，角色", self._uuid, "目标", self._gunFlashTargetId,
            "技能", self.SkillId, "技能批次", castId, "动作", actionId, "动作批次", actionCastId, "Buff", self.GunFlashBuff)
    end
    return true, actionCastId
end

---@param castId number 第二枪正式Skill批次
---@param targetId number 本轮第二枪目标UUID，不能重选目标
---@return boolean 中间纯表现是否真实起手；失败由Buff继续原97
function SkillScript:CastGunFlashExecutionPresentation(castId, targetId)
    local buff = self._gunFlashBuff
    if castId <= 0 or self._gunFlashCastId ~= castId or not buff or self:GetGunFlashBuff() ~= buff
        or buff._state ~= 7 or targetId ~= buff._targetIds[2] or self.GunFlashExecutionAction ~= 7000136
        or self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) ~= castId then
        return false
    end
    if self._hasGunFlashExecutionRequest then
        return self._hasGunFlashExecutionStarted
    end
    local target = buff:GetGunFlashEnemy(targetId, false)
    local hasAction, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not target or target ~= buff._targetActors[2] or not hasAction or skillId ~= self.SkillId
        or skillCastId ~= castId or actionId ~= self.GunFlashAction or actionCastId ~= buff._actionCastIds[2] then
        if IsDebug then
            XLog.Debug("[枪一闪]跳过精准枪处决纯表现，目标或二枪批次已失效，角色", self._uuid,
                "目标", targetId, "技能", self.SkillId, "技能批次", castId, "动作", self.GunFlashExecutionAction, "Buff", self.GunFlashBuff)
        end
        return false
    end
    local actionTemplate = self._proxy:GetSkillActionTemplate(self.GunFlashExecutionAction)
    if not actionTemplate then
        XLog.Error("[枪一闪]缺少精准枪处决纯表现动作配置，角色", self._uuid, "目标", targetId,
            "技能", self.SkillId, "技能批次", castId, "动作", self.GunFlashExecutionAction, "Buff", self.GunFlashBuff)
        return false
    end
    -- 先登记提交，再走本Skill正式代理；起手/结束可能在调用返回前同步回到Buff。
    self._hasGunFlashExecutionRequest = true
    if IsDebug then
        XLog.Debug("[枪一闪]提交精准枪处决纯表现，角色", self._uuid, "目标", targetId, "技能", self.SkillId,
            "技能批次", castId, "动作", self.GunFlashExecutionAction, "起点", actionTemplate.StartTime,
            "终点", actionTemplate.EndTime, "Buff", self.GunFlashBuff)
    end
    local called, started = pcall(function()
        return self._proxy:CastActionToTargetEx(self._uuid, self.GunFlashExecutionAction, targetId,
            actionTemplate.StartTime, actionTemplate.EndTime)
    end)
    -- 只认正式生命周期，不把返回true当作起手证据；已同步推进到97时不能回滚阶段。
    if self._gunFlashCastId ~= castId or self._gunFlashBuff ~= buff then
        return false
    end
    if self._hasGunFlashExecutionStarted then
        return true
    end
    local confirmed = self:ConfirmGunFlashExecutionPresentation(castId)
    if confirmed then
        return true
    end
    self._hasGunFlashExecutionRequest = false
    if not called then
        XLog.Error("[枪一闪]精准枪处决纯表现代理异常，继续原97，角色", self._uuid, "目标", targetId,
            "技能", self.SkillId, "技能批次", castId, "动作", self.GunFlashExecutionAction, "异常", started, "Buff", self.GunFlashBuff)
    elseif IsDebug then
        XLog.Debug("[枪一闪]精准枪处决纯表现未真实起手，继续原97，角色", self._uuid, "目标", targetId,
            "技能", self.SkillId, "技能批次", castId, "动作", self.GunFlashExecutionAction, "代理返回", started, "Buff", self.GunFlashBuff)
    end
    return false
end

---@param castId number 第二枪Skill执行批次，不是ActionCastId
---@param targetX number 二枪目标世界坐标X
---@param targetY number 二枪目标世界坐标Y
---@param targetZ number 二枪目标世界坐标Z
---@return boolean 本批次最终后摇是否已成功提交
function SkillScript:CastGunFlashRecoil(castId, targetX, targetY, targetZ)
    if self._gunFlashCastId ~= castId or not self._gunFlashBuff or self:GetGunFlashBuff() ~= self._gunFlashBuff then
        return false
    end
    if self._hasGunFlashRecoil then
        return true
    end
    local buff = self._gunFlashBuff
    local hasAction, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    local isOwnedAction = hasAction and skillId == self.SkillId and skillCastId == castId
        and (actionId == self.GunFlashAction and actionCastId == buff._actionCastIds[2]
            or self._hasGunFlashExecutionStarted and actionId == self.GunFlashExecutionAction
            and actionCastId == self._gunFlashExecutionActionCastId)
    -- 演出已退出且当前无动作时，仍可在同轮批次内承接97；不抢其他技能/更新批次的动作。
    local isExitedPresentation = not hasAction and self._hasGunFlashExecutionStarted
        and buff._executionPresentationEnded and self:CanRunPlayerInput() and buff:IsGunFlashEnabled()
    if self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId) ~= castId
        or not (isOwnedAction or isExitedPresentation) then
        if IsDebug then
            XLog.Debug("[枪一闪]第二枪到达结算后动作归属已失效", self._uuid, self.SkillId, self.GunFlashAction, castId, self.GunFlashBuff)
        end
        return false
    end
    local actionTemplate = self._proxy:GetSkillActionTemplate(self.GunFlashRecoilAction)
    if not actionTemplate then
        XLog.Error("[枪一闪]缺少最终后摇配置", self._uuid, self.SkillId, self.GunFlashRecoilAction, castId, self.GunFlashBuff)
        self:AbortGunFlashCast(castId)
        return false
    end
    -- Buff在纯表现结束（或演出被跳过）时承接固定97，不等命中或伤害确认；二段仍等97爆炸帧。
    -- 在本变体动作退出回调前标记推进；Buff先进入最终后摇阶段，旧动作的退出不能结束本轮。
    self._hasGunFlashRecoil = true
    if IsDebug then
        XLog.Debug("[枪一闪] 最终后摇朝向二枪目标，角色", self._uuid, "技能", self.SkillId,
            "动作", self.GunFlashRecoilAction, "技能批次", castId, "目标", self._gunFlashTargetId, "坐标", targetX, targetY, targetZ)
    end
    -- 97配置为施放时看向目标。把目标坐标交给动作起手，按该朝向播放后坐力动画位移。
    local started = self._proxy:CastActionToPositionExOptimise(self._uuid, self.GunFlashRecoilAction,
        targetX, targetY, targetZ, actionTemplate.StartTime, actionTemplate.EndTime)
    if not started then
        if self._gunFlashCastId == castId then
            self._hasGunFlashRecoil = false
        end
        if IsDebug then
            XLog.Debug("[枪一闪]最终后摇正式承接失败", self._uuid, self.SkillId, self.GunFlashRecoilAction, castId, self.GunFlashBuff)
            -- 仅失败时查询正式代理的门槛，区分配置加载、动作条件、打断优先级及禁止施法；不绕过门槛强制施放。
            local hasSecondPriority, secondInterrupt, secondAntiInterrupt = self._proxy:TryGetActionPriority(self._uuid, self.GunFlashAction)
            local hasRecoilPriority, recoilInterrupt, recoilAntiInterrupt = self._proxy:TryGetActionPriority(self._uuid, self.GunFlashRecoilAction)
            local canCast = self._proxy:CheckCanCastSkill(self._uuid)
            local conditionPassed = self._proxy:CheckNpcActionCondition(self._uuid, self.GunFlashRecoilAction)
            local canAbort = self._proxy:CheckNpcCanAbortCurrentAction(self._uuid, self.GunFlashRecoilAction)
            XLog.Debug("[枪一闪]后摇失败门槛，角色", self._uuid, "目标", self._gunFlashTargetId, "技能", self.SkillId, "批次", castId, "动作条件", conditionPassed, "可施法", canCast, "可打断", canAbort)
            XLog.Debug("[枪一闪]后摇运行优先级，角色", self._uuid, "第二枪", self.GunFlashAction, hasSecondPriority, secondInterrupt, secondAntiInterrupt, "后摇", self.GunFlashRecoilAction, hasRecoilPriority, recoilInterrupt, recoilAntiInterrupt)
        end
        self:AbortGunFlashCast(castId)
    end
    return started
end

---@return boolean 是否经正式输出轨成功启动第二枪
---@return number 实际第二枪Skill执行批次，未提交时为0
function SkillScript:TryCastGunFlashAutomatic()
    -- 7.0版本冲锋临时实现：公开代理尚未支持提交指定Skill，超时接枪保留既有预检和正式输出调用。
    local buff = self:GetGunFlashBuff()
    if self._automaticCastId > 0 or self._gunFlashCastId > 0 or not buff or not buff:CanStartGunFlashSecond(self.SkillId) then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪自动提交拒绝，末姿势资格无效或已有预约/正式批次", self._uuid, self.SkillId, self.GunFlashAction, self._gunFlashCastId, self.GunFlashBuff)
        end
        return false, 0
    end
    local runtimeSkill = self:GetGunFlashRuntimeSkill()
    if not runtimeSkill or not runtimeSkill.IsLocalControl then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪自动提交拒绝，实际Skill运行时缺失或不在本地控制", self._uuid, self.SkillId, self.GunFlashAction, self.GunFlashBuff)
        end
        return false, 0
    end

    local previousCastId = self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId)
    local expectedCastId = previousCastId + 1
    self._automaticCastId = expectedCastId
    if not runtimeSkill:IsReady(nil) or runtimeSkill.OutputFragmentCollection.Count == 0 then
        self._automaticCastId = 0
        if IsDebug then
            XLog.Debug("[枪一闪]二枪自动输出预检失败或无正式输出片段", self._uuid, self.SkillId, self.GunFlashAction, previousCastId, self.GunFlashBuff)
        end
        return false, 0
    end
    -- 7.0版本冲锋临时实现：三参进入AOutput.Exec，先配对输出片段与缓存，再由引擎调用Lua Exec。
    -- 只有Buff的超时请求使用空输入；正式指定Skill输出代理开放后替换。
    local submitted, message = pcall(function()
        runtimeSkill:Exec(nil, nil, nil)
    end)
    self._automaticCastId = 0

    local castId = self._proxy:GetNpcSkillCastId(self._uuid, self.SkillId)
    if not submitted then
        XLog.Error("[枪一闪]二枪自动输出入口异常", self._uuid, self.SkillId, self.GunFlashAction, castId, message, self.GunFlashBuff)
        if castId == expectedCastId and self._gunFlashCastId == castId then
            self:AbortGunFlashCast(castId)
        elseif castId == expectedCastId or castId == previousCastId then
            self:EndGunFlashOutput(castId)
        end
        return false, castId == expectedCastId and castId or 0
    end
    if castId == previousCastId then
        self:EndGunFlashOutput(castId)
        if IsDebug then
            XLog.Debug("[枪一闪]二枪自动输出未生成Skill批次，已结束本实例片段", self._uuid, self.SkillId, self.GunFlashAction, previousCastId, self.GunFlashBuff)
        end
        return false, 0
    end
    if castId ~= expectedCastId then
        if IsDebug then
            XLog.Debug("[枪一闪]二枪自动输出出现更新批次，结束旧请求", self._uuid, self.SkillId, self.GunFlashAction, expectedCastId, castId, self.GunFlashBuff)
        end
        return false, expectedCastId
    end
    local accepted = self._gunFlashCastId == castId and self._lastAcceptedGunFlashCastId == castId
    if IsDebug then
        XLog.Debug("[枪一闪]二枪正式自动输出结果", self._uuid, self._gunFlashTargetId, self.SkillId, self.GunFlashAction, castId, accepted, self.GunFlashBuff)
    end
    return accepted, castId
end

return SkillScript
