--v3
-- @resource-collect magic 7100892 1
-- @resource-collect magic 7100893 1
-- @resource-collect reviewed e15ac2a2e6a08f40a254e77bdea21d991a71b78c0bfe9cffbdee1e2b2b61cbea
-- 7.0指挥官正式buff：枪装备固定一级入口7100811/7100812/7100813/7100814共用本脚本，7100815由攻破脚本处理。
-- 增伤与装填分别选最高有效入口；同一入口Limit=1、IsDifferentCaster=0、IsDifferentPart=0，胜出入口唯一实例执行。
-- 初始化只登记状态；新增辅助Buff、降档和接管修复均在后续Update执行，不在ScriptInit或Buff增删回调内同步添加。
-- 伤害走正式上下文接口；旧7100560在场时，仅在其原白名单上补足到新旧最高倍率，不重复乘完整增伤。
-- 前置数值要求：旧7100560即将由主代理把伤害与削韧（弱点伤害）同时改为25/50/80；_legacyDamageBonuses按此目标同步，本文件不修改旧脚本。
-- 实际枪伤害：7100129～7100137、7100139～7100144、蓝打断反馈7100146/7100147、枪一闪直击7100581和爆点7100593。
-- 7100138/7100148是格反、7100145是红打断，排除；精准射击的部位伤害由Char_7000.OnMissileHitPart正式触发。
-- 装填仅监听7000024/7000025；不改2.1/3.2秒角色时间阈值、不补弹、不操作角色对象、不调整按键或UI。
-- 辅助7100892/7100893必须由主代理全局查重并新增：永久、固定一级、Limit=1、Kind分别等于自身Id、无脚本。
-- 辅助Buff的MagicFunc=ChangeNpcMotionScale；参数1=1.2/1.8，参数2=0秒淡入，参数3=0秒淡出，参数4=0立即移除。
-- 辅助Buff激活Magic建议710089200/710089300；同号入口Magic7100892/7100893为AddBuff，参数1分别为对应辅助BuffId。
-- 参数5～12留空，TriggerMagic=0、TriggerInterval=0、TriggerOnAdd=0，DyingRemove=1，不配置Cover/Mutex互删装备入口。
-- 正式动作缩放按NpcMotionTimeScale共用通道覆盖，并非按Buff实例隔离；辅助ID与该通道须在本装填窗口专用。
-- 旧545、520、563～568在场时保留旧流程并暂停本套新增缩放；这是冲突避让，不是新旧装填倍率严格取最大。
-- 默认15个新装备的实机验收不授予旧7100545、7100520、7100563～7100568，且须确认这些旧资格/辅助不在场；不删除旧资格、标记或修改旧逻辑。
-- 旧566～568若在新增缩放生效后同步抢占共用通道，正式proxy无法判断通道所有者；部署须排除该竞态，不能据本草稿宣称兼容验收通过。

-- 移除清理：Terminate先封闭迟到回调，再撤本套无效装填辅助7100892/893并清空动作、重试缓存；814移除后813可接回20%，全部移除恢复普通装填。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100811 : XBuffBase
---@field _enableDebug boolean 中文调试日志开关
---@field _floor function 伤害整数倍率取整函数
---@field _damageEntryIds table<number> 从高到低的增伤入口数组
---@field _damageBonuses table<number> 与入口对应的百分数数组
---@field _reloadEntryIds table<number> 从高到低的装填入口数组
---@field _reloadAuxIds table<number> 与装填入口对应的辅助Buff数组
---@field _reloadScales table<number> 与装填入口对应的实际速度倍率数组
---@field _legacyDamageBonuses table<number> 与旧560计划数值同步的三级百分数数组，伤害和削韧必须同时改为25/50/80
---@field _legacyReloadIds table<number> 旧装填路径资格与辅助Buff数组
---@field _damageMagicIds table<number, boolean> 枪伤害Magic资格字典
---@field _legacyDamageMagicIds table<number, boolean> 旧560实际覆盖的伤害Magic字典
---@field _hasControl boolean 是否完成本端主控初始化
---@field _isTerminated boolean 是否已经结束
---@field _isDying boolean 是否已收到宿主濒死通知
---@field _isDirty boolean 是否需要在安全更新时机重算
---@field _checkInterval number 漏到事件补偿间隔，单位秒
---@field _checkRemaining number 下次补偿检查前剩余秒数
---@field _retryInterval number 配置缺失或请求失败后的重试间隔，单位秒
---@field _retryRemaining number 下次添加请求前剩余秒数
---@field _lastReloadAuxError number 已记录缺失一级辅助Buff的配置Id，零表示未记录
---@field _appliedAuxId number 本实例负责的辅助Buff配置Id，零表示无
---@field _removingAuxId number 正在等待实际退出的辅助Buff配置Id
---@field _reloadMode number 真实装填Buff配置Id，零表示无
---@field _blockedReloadMode number 被当前动作中断的装填窗口，等待新装填通知解除
---@field _reloadSkillId number 本轮观察到的技能Id
---@field _reloadActionId number 本轮观察到的动作Id
---@field _reloadActionCastId number 本轮观察到的动作施放批次
---@field _reloadBulletsBefore number 本轮观察开始弹数
---@field _reloadAttribId number 本轮弹数属性Id
---@field _lastDamageEntryId number 上次日志的增伤胜出入口
---@field _lastLegacyDamageLevel number 上次日志的旧560等级
---@field _lastLegacyReloadId number 上次日志的旧装填冲突编号
---@field _pendingReason string 资格或窗口变化原因
local XBuffScript7100811 = XDlcScriptManager.RegBuffScript(7100811, "XBuffScript7100811", BuffBase)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100811:Ctor()
    -- 官方指南不允许文件级非模块变量，参数、普通数组和缓存均归本Buff实例所有。
    self._enableDebug = XMain.IsDebug
    self._floor = math.floor
    self._damageEntryIds = { 7100813, 7100812, 7100811 }
    self._damageBonuses = { 80, 50, 25 }
    self._reloadEntryIds = { 7100814, 7100813 }
    self._reloadAuxIds = { 7100893, 7100892 }
    self._reloadScales = { 1.8, 1.2 }
    -- 与旧7100560计划改值一致；旧脚本伤害和削韧两数组均须同步25/50/80，未同步前不能验收新旧伤害max。
    self._legacyDamageBonuses = { 25, 50, 80 }
    -- 仅用于旧装填冲突避让；默认新装备验收不授予这些旧Buff，不以此数组声称严格旧共存max。
    self._legacyReloadIds = { 7100545, 7100520, 7100563, 7100564, 7100565, 7100566, 7100567, 7100568 }
    self._damageMagicIds = {
        [7100129] = true, -- 移动射击。
        [7100130] = true, -- 默认精准子弹普通部位。
        [7100131] = true, -- 默认精准子弹弱点部位。
        [7100132] = true, -- Ω强化子弹普通部位。
        [7100133] = true, -- Ω强化子弹弱点部位。
        [7100134] = true, -- 信标强化子弹普通部位。
        [7100135] = true, -- 信标强化子弹弱点部位。
        [7100136] = true, -- 精准射击处决。
        [7100137] = true, -- 原蓝球一闪射击处决定义。
        [7100139] = true, -- Ω强化冲击子弹普通部位。
        [7100140] = true, -- Ω强化冲击子弹弱点部位。
        [7100141] = true, -- Ω强化冲击爆炸。
        [7100142] = true, -- 信标强化冲击子弹普通部位。
        [7100143] = true, -- 信标强化冲击子弹弱点部位。
        [7100144] = true, -- 信标强化冲击爆炸。
      --  [7100146] = true, -- 蓝球打断蓝色闪避的原生伤害反馈。
     --   [7100147] = true, -- 强化蓝球打断蓝色闪避的原生伤害反馈。
        [7100581] = true, -- 枪一闪快速射击直击伤害。
        [7100593] = true, -- 枪一闪爆点伤害。
    }
    self._legacyDamageMagicIds = {
        [7100129] = true,
        [7100130] = true,
        [7100131] = true,
        [7100132] = true,
        [7100133] = true,
        [7100134] = true,
        [7100135] = true,
        [7100136] = true,
        [7100137] = true,
        [7100581] = true, -- 旧7100560补伤害时避免与枪装备增伤重复叠乘。
        [7100593] = true, -- 旧7100560补伤害时避免与枪装备增伤重复叠乘。
    }
    self._hasControl = false
    self._isTerminated = false
    self._isDying = false
    self._isDirty = true
    self._checkInterval = 0.25
    self._checkRemaining = 0
    self._retryInterval = 1
    self._retryRemaining = 0
    self._lastReloadAuxError = 0
    self._appliedAuxId = 0
    self._removingAuxId = 0
    self._reloadMode = 0
    self._blockedReloadMode = 0
    self._reloadSkillId = 0
    self._reloadActionId = 0
    self._reloadActionCastId = 0
    self._reloadBulletsBefore = 0
    self._reloadAttribId = 0
    self._lastDamageEntryId = 0
    self._lastLegacyDamageLevel = 0
    self._lastLegacyReloadId = 0
    self._pendingReason = "初始化后等待安全更新"
    -- 镜像端可能仅自动注册伤害事件而不执行_BaseInit；确保继承的Terminate始终能清理自己的Lua事件容器。
    self._luaEventDict = {}
end

---@param isGainControl boolean 是否重新取得控制权
function XBuffScript7100811:ScriptInit(isGainControl)
    if self._isTerminated then
        return
    end
    BuffBase.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._isDying = false
    self._isDirty = true
    self._checkRemaining = 0
    self._retryRemaining = 0
    -- 镜像实例没有此前的本地缓存；接管只读复核本入口对应的正式辅助，不等首次Update才建立清理凭据。
    if isGainControl then
        self._appliedAuxId = 0
        for index = 1, #self._reloadEntryIds do
            if self._reloadEntryIds[index] == self._buffId then
                local auxId = self._reloadAuxIds[index]
                local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
                if exists and level == 1 then
                    self._appliedAuxId = auxId
                end
                break
            end
        end
    end
    self._pendingReason = "装备资格初始化，等待安全更新"
    if isGainControl then
        self._pendingReason = "重新接管控制，等待安全更新复核已有辅助"
    end
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] " .. self._pendingReason .. "，角色=" .. tostring(self._uuid) .. "，目标=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID))
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
function XBuffScript7100811:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    if self._buffId == 7100813 or self._buffId == 7100814 then
        self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
        self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
        self._proxy:RegisterEvent(EWorldEvent.NpcDying)
        -- 当前动作退出事件只派发全局通道，回调按宿主归属过滤。
        self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    end
end

---@param eventArgs ChangeDamageBeforeCalcEventArgs 真实伤害前上下文，含正式BreakPermyriad字段
function XBuffScript7100811:ChangeDamageBeforeCalc(eventArgs)
    BuffBase.ChangeDamageBeforeCalc(self, eventArgs)
    -- 镜像端也要修改伤害，不能以_hasControl屏蔽；归属由正式基类懒取，胜出者按当前实际入口逐击选择。
    if self._isTerminated or self._uuid == 0 or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid or not self._damageMagicIds[eventArgs.Id] then
        return
    end
    local entryId, bonus = self:FindDamageWinner()
    if entryId ~= self._buffId or self._proxy:GetBuffLevel() ~= 1 then
        return
    end
    if eventArgs.ContextId == 0 or eventArgs.BreakPermyriad == nil then
        XLog.Error("[指挥官枪装备] 缺少正式伤害或弱点上下文字段，拒绝部分增伤，角色=" .. self._uuid .. "，目标=" .. eventArgs.Target .. "，Magic=" .. eventArgs.Id)
        return
    end
    local legacyLevel = 0
    local legacyBonus = 0
    if self._legacyDamageMagicIds[eventArgs.Id] then
        local hasLegacy, level = self._proxy:TryQueryBuffLevel(self._uuid, 7100560)
        if hasLegacy and level >= 1 and level <= 3 then
            legacyLevel = level
            legacyBonus = self._legacyDamageBonuses[level]
        end
    end
    local effectiveBonus = bonus
    if legacyBonus > effectiveBonus then
        effectiveBonus = legacyBonus
    end
    -- 旧560承担自己的已知倍率，本入口只补比例差；乘算顺序不同可能有整数舍入差异，不改变其它乘区。
    local ratio = (100 + effectiveBonus) / (100 + legacyBonus)
    if ratio > 1 then
        self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, self._floor(eventArgs.PhysicalPermyriad * ratio), self._floor(eventArgs.ElementPermyriad * ratio), eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
        self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, self._floor(eventArgs.BreakPermyriad * ratio))
    end
    if self._lastDamageEntryId ~= entryId or self._lastLegacyDamageLevel ~= legacyLevel then
        self._lastDamageEntryId = entryId
        self._lastLegacyDamageLevel = legacyLevel
        if self._enableDebug then
            XLog.Debug("[指挥官枪装备] 伤害胜出或旧资格变化，角色=" .. self._uuid .. "，目标=" .. eventArgs.Target .. "，Magic=" .. eventArgs.Id .. "，入口=" .. entryId .. "，实例=" .. self._buffUUID .. "，装备增伤百分比=" .. bonus .. "，旧560等级=" .. legacyLevel .. "，最终增伤百分比=" .. effectiveBonus)
        end
    end
end

---@param casterNpcUUID number 施加者UUID
---@param npcUUID number 受Buff者UUID
---@param buffId number Buff配置Id
---@param buffKinds table Buff类型集合
---@param buffUUID number Buff运行实例UUID
function XBuffScript7100811:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if self._isTerminated then
        return
    end
    BuffBase.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or not self:IsReloadRelatedBuff(buffId) then
        return
    end
    self._isDirty = true
    self._retryRemaining = 0
    self._pendingReason = "装备或装填资格获得，安全更新重算"
    if buffId == 7000024 or buffId == 7000025 then
        self._blockedReloadMode = 0
    end
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] 获得相关Buff，角色=" .. npcUUID .. "，目标=" .. npcUUID .. "，施加者=" .. casterNpcUUID .. "，Buff=" .. buffId .. "，实例=" .. buffUUID .. "，入口=" .. self._buffId .. "，不在同步回调内添加辅助")
    end
end

---@param casterNpcUUID number 施加者UUID
---@param npcUUID number 受Buff者UUID
---@param buffId number Buff配置Id
---@param buffKinds table Buff类型集合
---@param buffUUID number Buff运行实例UUID
function XBuffScript7100811:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if self._isTerminated then
        return
    end
    BuffBase.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid or not self:IsReloadRelatedBuff(buffId) then
        return
    end
    -- 移除通知先于Kind索引清理；只标记，不同步从旧索引推断剩余最高档或补挂Buff。
    self._isDirty = true
    self._retryRemaining = 0
    self._pendingReason = "装备或装填Buff移除，安全更新复核实际剩余资格"
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] 移除相关Buff通知，角色=" .. npcUUID .. "，目标=" .. npcUUID .. "，Buff=" .. buffId .. "，实例=" .. buffUUID .. "，入口=" .. self._buffId)
    end
end

---@param skillActionId number 退出的动作Id，基类事件参数不是技能Id
---@param launcherId number 动作执行者UUID
---@param targetId number 动作目标UUID
---@param targetSceneObjId number 场景物件目标UUID
---@param isAbort boolean 动作是否中断
function XBuffScript7100811:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._isTerminated then
        return
    end
    BuffBase.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or self._reloadMode == 0 or skillActionId ~= self._reloadActionId then
        return
    end
    self._isDirty = true
    self._pendingReason = "相关动作退出，复核真实装填窗口"
    if isAbort then
        self._blockedReloadMode = self._reloadMode
        self._pendingReason = "本轮装填动作中断，停止新增缩放直到新装填通知"
    end
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] " .. self._pendingReason .. "，角色=" .. launcherId .. "，目标=" .. targetId .. "，技能=" .. self._reloadSkillId .. "，动作=" .. skillActionId .. "，动作批次=" .. self._reloadActionCastId .. "，装填Buff=" .. self._reloadMode .. "，入口=" .. self._buffId)
    end
end

---@param npcId number 濒死角色UUID
function XBuffScript7100811:OnNpcDyingEvent(npcId)
    if self._isTerminated then
        return
    end
    BuffBase.OnNpcDyingEvent(self, npcId)
    if npcId ~= self._uuid then
        return
    end
    self._isDying = true
    self._isDirty = true
    self._pendingReason = "宿主濒死，退出装填加速"
    if self._hasControl then
        self:RemoveOwnReloadScale(self._pendingReason)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
function XBuffScript7100811:Update(dt)
    BuffBase.Update(self, dt)
    if self._isTerminated or not self._hasControl or self._buffId ~= 7100813 and self._buffId ~= 7100814 then
        return
    end
    self._checkRemaining = self._checkRemaining - dt
    self._retryRemaining = self._retryRemaining - dt
    if self._isDirty or self._checkRemaining <= 0 then
        self._isDirty = false
        self._checkRemaining = self._checkInterval
        self:SyncReloadScale()
    end
end

function XBuffScript7100811:CancelControl()
    -- 辅助Buff属于正式同步状态，失控只丢弃本地缓存；新主控从实际辅助记录重建，旧端不发迟到移除请求。
    self._hasControl = false
    self._appliedAuxId = 0
    self._removingAuxId = 0
    self._isDirty = true
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] 失去控制，保留正式同步辅助供新主控复核，角色=" .. tostring(self._uuid) .. "，目标=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，装填Buff=" .. self._reloadMode)
    end
    BuffBase.CancelControl(self)
end

function XBuffScript7100811:Terminate()
    if self._isTerminated then
        return
    end
    self._isTerminated = true
    self._isDirty = false
    self._checkRemaining = 0
    self._retryRemaining = 0
    if self._hasControl then
        if (self._buffId == 7100813 or self._buffId == 7100814) and self._proxy:CheckActorExist(self._uuid) then
            -- 结束回调中的自身入口索引可能尚未清理，必须排除自身；清理以实际专用辅助记录为准，不依赖本地缓存。
            for index = 1, #self._reloadEntryIds do
                local entryId = self._reloadEntryIds[index]
                local shouldRemove = entryId == self._buffId
                if not shouldRemove then
                    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, entryId)
                    shouldRemove = not exists or level ~= 1
                end
                if shouldRemove then
                    local auxId = self._reloadAuxIds[index]
                    local exists = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
                    if exists then
                        self._appliedAuxId = auxId
                        self:RemoveOwnReloadScale("入口结束，按实际本套辅助记录撤销；保留仍有效的另一档来源")
                    end
                end
            end
        end
        self._appliedAuxId = 0
    end
    self._hasControl = false
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] 入口结束，清除装填窗口和待重试；角色=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，技能=" .. self._reloadSkillId .. "，动作=" .. self._reloadActionId .. "；剩余低档后续安全更新接管")
    end
    self._appliedAuxId = 0
    self._removingAuxId = 0
    self._reloadMode = 0
    self._blockedReloadMode = 0
    self._reloadSkillId = 0
    self._reloadActionId = 0
    self._reloadActionCastId = 0
    self._reloadBulletsBefore = 0
    self._reloadAttribId = 0
    local npcUUID = self._proxy:GetSelfBuffNpcUUID()
    if npcUUID ~= 0 then
        self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, npcUUID)
    end
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDying)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return number 胜出增伤入口Id，无资格返回零
---@return number 装备增伤百分数
function XBuffScript7100811:FindDamageWinner()
    for index = 1, #self._damageEntryIds do
        local entryId = self._damageEntryIds[index]
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, entryId)
        if exists and level == 1 then
            return entryId, self._damageBonuses[index]
        end
    end
    return 0, 0
end

---@return number 胜出装填入口Id，无资格返回零
---@return number 辅助BuffId
---@return number 实际装填速度倍率
function XBuffScript7100811:FindReloadWinner()
    for index = 1, #self._reloadEntryIds do
        local entryId = self._reloadEntryIds[index]
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, entryId)
        if exists and level == 1 then
            return entryId, self._reloadAuxIds[index], self._reloadScales[index]
        end
    end
    return 0, 0, 1
end

---@param buffId number Buff配置Id
---@return boolean 是否影响本次装填资格或辅助状态
function XBuffScript7100811:IsReloadRelatedBuff(buffId)
    if buffId == 7000024 or buffId == 7000025 or buffId == 7100813 or buffId == 7100814 or buffId == 7100892 or buffId == 7100893 then
        return true
    end
    for index = 1, #self._legacyReloadIds do
        if self._legacyReloadIds[index] == buffId then
            return true
        end
    end
    return false
end

---@param reason string 撤销原因
function XBuffScript7100811:RemoveOwnReloadScale(reason)
    local auxId = self._appliedAuxId
    if auxId == 0 then
        return
    end
    self._appliedAuxId = 0
    if self._proxy:CheckActorExist(self._uuid) then
        local exists = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
        if exists then
            self._removingAuxId = auxId
            self._proxy:RemoveBuff(self._uuid, auxId)
        end
    end
    if self._enableDebug then
        XLog.Debug("[指挥官枪装备] 撤销装填辅助，原因=" .. reason .. "，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，入口=" .. self._buffId .. "，辅助Buff=" .. auxId .. "，装填Buff=" .. self._reloadMode .. "，技能=" .. self._reloadSkillId .. "，动作=" .. self._reloadActionId)
    end
end

function XBuffScript7100811:SyncReloadScale()
    if self._isTerminated or not self._hasControl then
        return
    end
    if not self._proxy:CheckActorExist(self._uuid) then
        self._appliedAuxId = 0
        self._removingAuxId = 0
        return
    end
    local mode = 0
    local hasAim = self._proxy:TryQueryBuffLevel(self._uuid, 7000025)
    local hasNormal = self._proxy:TryQueryBuffLevel(self._uuid, 7000024)
    if not self._isDying and not self._proxy:IsNpcDead(self._uuid) then
        if hasAim then
            mode = 7000025
        elseif hasNormal then
            mode = 7000024
        end
    end
    if not hasAim and not hasNormal then
        self._blockedReloadMode = 0
    elseif mode == self._blockedReloadMode then
        mode = 0
    end
    if mode ~= self._reloadMode then
        if self._reloadMode ~= 0 then
            local bullets = self._proxy:GetNpcAttribValue(self._uuid, self._reloadAttribId)
            if self._enableDebug then
                XLog.Debug("[指挥官枪装备] 装填窗口结束或切换，原因=" .. self._pendingReason .. "，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，装填Buff=" .. self._reloadMode
                    .. "，技能=" .. self._reloadSkillId .. "，动作=" .. self._reloadActionId .. "，动作批次=" .. self._reloadActionCastId .. "，开始弹数=" .. self._reloadBulletsBefore .. "，当前弹数=" .. bullets)
            end
            self:RemoveOwnReloadScale("真实装填窗口退出或模式切换")
        end
        self._reloadMode = mode
        if mode ~= 0 then
            local hasAction, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
            self._reloadSkillId = skillId
            self._reloadActionId = actionId
            self._reloadActionCastId = actionCastId
            self._reloadAttribId = 50
            if mode == 7000025 then
                self._reloadAttribId = 51
            end
            self._reloadBulletsBefore = self._proxy:GetNpcAttribValue(self._uuid, self._reloadAttribId)
            if self._enableDebug then
                XLog.Debug("[指挥官枪装备] 装填窗口开始，仅加速剩余部分，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，装填Buff=" .. mode .. "，技能=" .. skillId .. "，动作=" .. actionId .. "，动作批次=" .. actionCastId .. "，观察到动作=" .. tostring(hasAction) .. "，技能批次=" .. skillCastId)
            end
        end
    end
    local entryId, auxId, scale = self:FindReloadWinner()
    -- 控制转移保留了同步Buff；首次安全更新先认领本档已有辅助，避免未记录_appliedAuxId就退出造成残留。
    if entryId == self._buffId and self._appliedAuxId == 0 then
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
        if exists and level == 1 then
            self._appliedAuxId = auxId
        end
    end
    -- 旧545对象缩放与旧标记分支共享动作通道：发现旧路径即暂停新缩放，不比较或接管旧倍率。
    local legacyId = 0
    if mode ~= 0 and entryId == self._buffId then
        for index = 1, #self._legacyReloadIds do
            local buffId = self._legacyReloadIds[index]
            local exists = self._proxy:TryQueryBuffLevel(self._uuid, buffId)
            if exists then
                legacyId = buffId
                break
            end
        end
    end
    if self._lastLegacyReloadId ~= legacyId then
        self._lastLegacyReloadId = legacyId
        if self._enableDebug then
            XLog.Debug("[指挥官枪装备] 旧装填路径资格变化，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，入口=" .. self._buffId .. "，旧Buff=" .. legacyId .. "，旧路径在场时暂停新增缩放")
        end
    end
    if mode == 0 or entryId ~= self._buffId or self._proxy:GetBuffLevel() ~= 1 or legacyId ~= 0 then
        self:RemoveOwnReloadScale("装填退出、胜出入口改变、非法等级或旧路径在场")
        if entryId == self._buffId then
            -- 接管发生在窗口退出或旧路径冲突期间时，清理此前同步来的另一档本套专用辅助。
            for index = 1, #self._reloadAuxIds do
                local otherId = self._reloadAuxIds[index]
                local exists = self._proxy:TryQueryBuffLevel(self._uuid, otherId)
                if exists then
                    self._proxy:RemoveBuff(self._uuid, otherId)
                    if self._enableDebug then
                        XLog.Debug("[指挥官枪装备] 窗口无效或旧路径在场，清理本套同步辅助，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，辅助Buff=" .. otherId .. "，入口=" .. entryId .. "，装填Buff=" .. mode)
                    end
                end
            end
        end
        return
    end
    if self._appliedAuxId ~= 0 and self._appliedAuxId ~= auxId then
        self:RemoveOwnReloadScale("本实例辅助档位改变")
        return
    end
    -- 撤旧和加新分开到不同安全更新；即使移除请求被延迟，也不会在Limit仍占用时强加或覆盖通道。
    if self._removingAuxId ~= 0 then
        local exists = self._proxy:TryQueryBuffLevel(self._uuid, self._removingAuxId)
        if exists then
            self._isDirty = true
            return
        end
        self._removingAuxId = 0
    end
    for index = 1, #self._reloadAuxIds do
        local otherId = self._reloadAuxIds[index]
        if otherId ~= auxId then
            local exists = self._proxy:TryQueryBuffLevel(self._uuid, otherId)
            if exists then
                -- 仅胜出实例清理本套专用的另一档辅助；不移除其它缩放Buff，也不清除任何装备入口。
                self._removingAuxId = otherId
                self._proxy:RemoveBuff(self._uuid, otherId)
                self._isDirty = true
                if self._enableDebug then
                    XLog.Debug("[指挥官枪装备] 装填途中升降档，先撤旧辅助，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，胜出入口=" .. entryId .. "，旧辅助=" .. otherId .. "，待加辅助=" .. auxId .. "，待用倍率=" .. scale)
                end
                return
            end
        end
    end
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
    if exists then
        if level == 1 then
            self._appliedAuxId = auxId
            self._lastReloadAuxError = 0
        else
            if self._retryRemaining <= 0 then
                self._retryRemaining = self._retryInterval
                XLog.Error("[指挥官枪装备] 专用装填辅助等级不是一级，拒绝重复施加，角色=" .. self._uuid .. "，辅助Buff=" .. auxId .. "，等级=" .. level)
            end
        end
        return
    end
    self._appliedAuxId = 0
    if self._retryRemaining > 0 then
        return
    end
    self._retryRemaining = self._retryInterval
    self._proxy:ApplyMagic(self._uuid, self._uuid, auxId, 1, 0, 1)
    if self._isTerminated or not self._hasControl then
        return
    end
    local applied, appliedLevel = self._proxy:TryQueryBuffLevel(self._uuid, auxId)
    if applied and appliedLevel == 1 then
        self._appliedAuxId = auxId
        self._lastReloadAuxError = 0
        if self._enableDebug then
            XLog.Debug("[指挥官枪装备] 正式装填辅助Buff已存在，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，胜出入口=" .. entryId .. "，胜出实例=" .. self._buffUUID
                .. "，辅助Buff=" .. auxId .. "，速度倍率=" .. scale .. "，装填Buff=" .. mode .. "，技能=" .. self._reloadSkillId .. "，动作=" .. self._reloadActionId)
        end
    else
        if self._lastReloadAuxError ~= auxId then
            self._lastReloadAuxError = auxId
            XLog.Error("[指挥官枪装备] 装填辅助请求后未发现一级Buff，请核对同号AddBuff入口与辅助激活Magic，角色=" .. self._uuid .. "，目标=" .. self._uuid .. "，辅助Buff=" .. auxId .. "；后续按间隔重试，不再重复报同一原因")
        end
    end
end

return XBuffScript7100811
