--v3
-- @resource-collect reviewed 2332e2ff38599eb8978bfe1cad0c296762a406a24ee53dde7bda11974961d435
-- 指挥官刀装备入口共用脚本：7100801/802/803/804均配置BuffScriptId=7100801，入口等级固定为1。
-- 普攻、红球、普攻额外回红能分别比较在场入口的实际数值；仅对应胜出入口实例执行。
-- 刀1/2/3的伤害与削韧分别提升25%/50%/80%；刀3/4额外回红能1/4点。刀5的攻破属性由其他脚本负责。
-- 增伤沿用502/512的伤害前上下文乘算；回能沿用500的自身真实命中、当前动作匹配和整次动作去重。
-- 所有回能入口同步消费本次已命中的窗口，避免刀4移除后刀3对同一次动作再次发奖；下一次动作重新开放。
-- 初始化、接管时不补领已经开始的动作，等待下一次动作开始通知；资格变化不重置已消费窗口。
-- 旧502/512与新装备的伤害、削韧分别按(100+同类最大值)/(100+旧值)补差，不修改旧Buff逻辑。
-- 已核对C#：XEventChannel按注册顺序调用handler；每个代理临调用ToLuaTable，读取同一DamageMagicContext的最新倍率。
-- 参数不是整次分发冻结的快照；旧先或新先均可在乘区上折算最大值，逐handler向下取整仍可能产生末位差异。
-- 本轮旧502/512三档伤害与削韧统一25/50/80，四组旧数组同步该正式目标；部署时必须与旧数值文件一起核对。
-- 旧512未覆盖7100112，该Magic不扣除旧增伤。旧500按本次共同动作窗口发奖，新回能只补max(装备量,旧量)-旧量。
-- 回能补差要求主代理把Magic7100501三级固定值导出为1/4/4，属性49、当前能量万分比0；新脚本不施加501。
-- 回能补差以旧500在动作派发前已存在、双方共同观察本次动作且结算时资格稳定为前提；动作外中途新挂不扣其未发放量。
-- 正式proxy不能查询旧500已发奖标记；同一次动作或伤害派发链内同步增删、改级或重置旧500，严格最大值需正式发奖通知支持。
-- 无新增通知的安全配置：在动作窗口外调整旧500；本轮装备验收仍仅授予新15入口，不自动加旧500/502/512。
-- 参数、普通数组、白名单和日志开关均放Ctor；只有既有基类模块与注册类位于文件作用域。
-- 配表：四入口Duration/MaxDuration=-1、Limit=1、IsDifferentCaster/IsDifferentPart=false，禁止覆盖整组低档入口。
-- 四入口只挂本脚本；不配置持续数值Magic、TriggerMagic或TriggerInterval，不补挂旧500/502/512数值Buff。
-- 回能使用正式ChangeAttribValue(uuid,49,增量,0)，与7000035同单位；1点就是原始增量1，不使用UT属性48的10000换算。
-- 当前方案无新增回能Magic、特效或资源依赖；同号AddBuff入口Magic的定义与导出由主代理负责。

-- 20261130_空中普攻补齐：落地Magic7100123纳入普攻；旧500/502同步补齐该Magic，保持增伤和回能补差一致。
-- 移除清理：Terminate幂等关闭本实例增伤及回能窗口，迟到动作/伤害不再生效；其余入口继续按最大值结算，已结算伤害和红能不追扣。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100801 : XBuffBase
---@field _isTerminated boolean 是否已经结束，拦截迟到回调和重复清理
---@field _isDebug boolean 中文调试日志开关，构造时读取XMain.IsDebug
---@field _floor fun(value:number):number 当前倍率向下取整函数，构造时缓存
---@field _percentDivisor number 百分数分母，100表示百分制
---@field _entryLevel number 装备入口的固定Buff等级，装备档位由入口ID区分
---@field _damageEntryIds table<integer> 从低档到高档排列的增伤入口ID数组
---@field _normalDamageBonusPercents table<number> 与增伤入口逐项对应的普攻伤害及削韧提升百分数
---@field _redDamageBonusPercents table<number> 与增伤入口逐项对应的红球伤害及削韧提升百分数
---@field _energyEntryIds table<integer> 从低档到高档排列的普攻额外回能入口ID数组
---@field _extraRedEnergyValues table<integer> 与回能入口逐项对应的属性49原始增量
---@field _redEnergyAttribId integer 红球能量属性编号，与原生7000035一致
---@field _normalAttackDamageMagics table<integer,boolean> 以伤害Magic ID为键的普攻白名单
---@field _redOrbDamageMagics table<integer,boolean> 以伤害Magic ID为键的红球白名单
---@field _legacyNormalBuffId integer 旧普攻增伤Buff配置ID
---@field _legacyRedBuffId integer 旧红球增伤Buff配置ID
---@field _legacyNormalDamageBonuses table<number> 必须与旧502当前各等级伤害百分数同步的普通数组
---@field _legacyNormalBreakBonuses table<number> 必须与旧502当前各等级削韧百分数同步的普通数组
---@field _legacyRedDamageBonuses table<number> 必须与旧512当前各等级伤害百分数同步的普通数组
---@field _legacyRedBreakBonuses table<number> 必须与旧512当前各等级削韧百分数同步的普通数组
---@field _legacyRedOrbDamageMagics table<integer,boolean> 旧512实际覆盖的伤害Magic白名单，不含7100112
---@field _legacyEnergyBuffId integer 旧普攻额外回红能Buff配置ID
---@field _legacyEnergyMagicId integer 旧回能Magic编号，仅用于中文日志定位，不由新脚本施加
---@field _legacyExtraRedEnergyValues table<integer> 与本轮501正式三级固定增量1/4/4同步的普通数组
---@field _hasLegacyEnergyActionWindow boolean 是否观察到旧500在本次动作开始时存在，且此后没有重建或移除
---@field _currentActionId integer 当前观察到的动作ID，0表示窗口关闭
---@field _rewardedForCurrentAction boolean 当前动作是否已经消费第一次普攻命中机会，含非胜出入口
---@field _hasLoggedWrongAction boolean 当前动作的迟到或错属命中是否已经记录
---@field _hasPendingEligibility boolean 等待初始化结束或Buff移除索引清理后复核资格
---@field _lastNormalWinnerId integer 上次记录的普攻增伤胜出入口ID
---@field _lastRedWinnerId integer 上次记录的红球增伤胜出入口ID
---@field _lastEnergyWinnerId integer 上次记录的回能胜出入口ID
---@field _lastNormalSettledBonus number 上次记录的实际普攻增伤百分数，-1表示尚未记录
---@field _lastRedSettledBonus number 上次记录的实际红球增伤百分数，-1表示尚未记录
---@field _lastNormalSettledBreakBonus number 上次记录的普攻削韧同类最大百分数，-1表示尚未记录
---@field _lastRedSettledBreakBonus number 上次记录的红球削韧同类最大百分数，-1表示尚未记录
---@field _lastNormalLegacyLevel integer 上次记录的旧502有效等级，-1表示尚未记录
---@field _lastRedLegacyLevel integer 上次记录的旧512有效等级，-1表示尚未记录
---@field _luaEventDict table<integer,boolean> 继承基类的Lua事件登记字典，预建供未Init的镜像实例安全结束
local XBuffScript7100801 = XDlcScriptManager.RegBuffScript(7100801, "XBuffScript7100801", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
--- 创建本实例参数与普通容器；不读取场景、不施加效果、不注册额外模块。
---@param proxy XDlcCSharpFuncs 当前Buff的正式战斗代理
function XBuffScript7100801:Ctor(proxy)
    self._proxy = proxy
    self._isTerminated = false
    self._isDebug = XMain.IsDebug
    self._floor = math.floor
    self._percentDivisor = 100
    self._entryLevel = 1
    self._damageEntryIds = { 7100801, 7100802, 7100803 }
    self._normalDamageBonusPercents = { 25, 50, 80 }
    self._redDamageBonusPercents = { 25, 50, 80 }
    self._energyEntryIds = { 7100803, 7100804 }
    self._extraRedEnergyValues = { 1, 4 }
    self._redEnergyAttribId = 49
    self._legacyNormalBuffId = 7100502
    self._legacyRedBuffId = 7100512
    -- 本轮已明确旧502/512伤害与削韧统一25/50/80；主代理必须同步旧数值文件，补差分母以该正式版本为前提。
    self._legacyNormalDamageBonuses = { 25, 50, 80 }
    self._legacyNormalBreakBonuses = { 25, 50, 80 }
    self._legacyRedDamageBonuses = { 25, 50, 80 }
    self._legacyRedBreakBonuses = { 25, 50, 80 }
    self._legacyEnergyBuffId = 7100500
    self._legacyEnergyMagicId = 7100501
    self._legacyExtraRedEnergyValues = { 1, 4, 4 }
    self._hasLegacyEnergyActionWindow = false
    -- 既有XFightBase.Terminate会遍历此字典；镜像Buff可能跳过Init，Ctor先提供合法空容器，后续生命周期仍交给基类。
    self._luaEventDict = {}

    -- 与当前MagicA100和子弹7000.json交叉核对；7100106有DamageV3定义，当前子弹未找到调用，保留502/500白名单语义。
    self._normalAttackDamageMagics = {
        [7100101] = true, -- 普攻1；子弹700000101、闪避追击子弹700010201。
        [7100102] = true, -- 普攻2多段；子弹700000201/202/203。
        [7100103] = true, -- 普攻2末段；子弹700000204。
        [7100104] = true, -- 普攻3多段；子弹700000301/302/303。
        [7100105] = true, -- 普攻4；子弹700000401/402。
        [7100106] = true, -- 既有另一条普攻4伤害定义；只有实际伤害事件发生才处理。
        [7100121] = true, -- 长闪突刺；动作7000077、子弹700007703。
        [7100122] = true, -- 闪避成功反击；动作7000118、子弹700011801。
        [7100123] = true, -- 空中普攻落地；动作7000114、子弹700009401，增伤及额外回能沿用地面规则。
    }
    self._redOrbDamageMagics = {
        [7100107] = true, -- 红球1；动作7000005、子弹700000501/502。
        [7100108] = true, -- 红球2；动作7000006、子弹700000601/602/603/604。
        [7100109] = true, -- 红球3；动作7000008、子弹700000801/802。
        [7100110] = true, -- 既有弱化红球伤害定义；当前子弹未找到调用，保留512语义。
        [7100112] = true, -- 空中红球落地；动作7000110、子弹700011001，补齐当前正式调用。
        [7100116] = true, -- 保留512的红球1处决伤害定义；当前子弹未找到调用。
        [7100117] = true, -- 保留512的红球2处决伤害定义；当前子弹未找到调用。
        [7100118] = true, -- 保留512的红球3处决伤害定义；当前子弹未找到调用。
    }
    -- 单独保存旧512的实际覆盖范围；不能把新加入的空中红球误当作旧Buff已经乘算过。
    self._legacyRedOrbDamageMagics = {
        [7100107] = true,
        [7100108] = true,
        [7100109] = true,
        [7100110] = true,
        [7100116] = true,
        [7100117] = true,
        [7100118] = true,
    }
    -- 7100111为压制斩，7100113为词缀一闪，7100114/115为其他处决；沿用512范围，不并入红球增伤。
    self._currentActionId = 0
    self._rewardedForCurrentAction = false
    self._hasLoggedWrongAction = false
    self._hasPendingEligibility = false
    self._lastNormalWinnerId = 0
    self._lastRedWinnerId = 0
    self._lastEnergyWinnerId = 0
    self._lastNormalSettledBonus = -1
    self._lastRedSettledBonus = -1
    self._lastNormalSettledBreakBonus = -1
    self._lastRedSettledBreakBonus = -1
    self._lastNormalLegacyLevel = -1
    self._lastRedLegacyLevel = -1
end

--- 保留基类初始化；不在同步初始化链添加任何Buff或回能。
---@param isGainControl boolean 是否为重新取得控制权
function XBuffScript7100801:ScriptInit(isGainControl)
    if self._isTerminated then
        return
    end
    Base.ScriptInit(self, isGainControl)
    self._currentActionId = 0
    self._rewardedForCurrentAction = false
    self._hasLoggedWrongAction = false
    self._hasPendingEligibility = true
    self._hasLegacyEnergyActionWindow = false
    self._lastNormalSettledBonus = -1
    self._lastRedSettledBonus = -1
    self._lastNormalSettledBreakBonus = -1
    self._lastRedSettledBreakBonus = -1
    self._lastNormalLegacyLevel = -1
    self._lastRedLegacyLevel = -1
    if self._isDebug then
        XLog.Debug("[指挥官刀装备] 20261130_空中普攻补齐；入口初始化，等待下一次动作；角色=" .. tostring(self._uuid) .. "；入口Buff=" .. tostring(self._buffId) .. "；重新接管=" .. tostring(isGainControl))
    end
end

--- 继承基类注册扩展点；伤害前仅监听宿主通道，其余事件按500的全局事件语义检查归属。
function XBuffScript7100801:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
--- 每次重新进入动作均新建逻辑窗口，不按相同动作ID跨次锁死；中断通知不开放回能。
---@param skillActionId number 开始的动作ID，事件字段为SkillActionId，并非整套技能ID
---@param launcherId number 动作释放者NPC UUID
---@param targetId number 动作目标NPC UUID
---@param targetSceneObjId number 动作目标场景物件ID
---@param isAbort boolean 动作是否带中断标记
function XBuffScript7100801:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._isTerminated then
        return
    end
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    self._currentActionId = skillActionId
    if isAbort then
        self._currentActionId = 0
    end
    self._rewardedForCurrentAction = false
    self._hasLoggedWrongAction = false
    self._hasLegacyEnergyActionWindow = false
    -- 旧500在本次事件派发前已经存在时，双方通过同一NpcCastActionAfter建立窗口，不依赖旧、新handler先后。
    -- 派发中的新增监听不会进入已复制的handler列表；因此不能把同一回调链中新挂的旧500宣称为稳定共同窗口。
    if not isAbort and (self._buffId == self._energyEntryIds[1] or self._buffId == self._energyEntryIds[2]) then
        self._hasLegacyEnergyActionWindow = self._proxy:TryQueryBuffLevel(self._uuid, self._legacyEnergyBuffId)
    end
    if self._isDebug and (self._buffId == self._energyEntryIds[1] or self._buffId == self._energyEntryIds[2]) then
        XLog.Debug("[指挥官刀装备] 动作通知，建立普攻回能窗口；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. skillActionId .. "；入口Buff=" .. self._buffId .. "；中断导致窗口关闭=" .. tostring(isAbort))
    end
end

--- 动作结束或中断时关闭窗口；迟到命中不能认领本次回能。
---@param skillActionId number 退出的动作ID
---@param launcherId number 动作释放者NPC UUID
---@param targetId number 动作目标NPC UUID
---@param targetSceneObjId number 动作目标场景物件ID
---@param isAbort boolean 是否为动作中断
function XBuffScript7100801:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if self._isTerminated then
        return
    end
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= self._currentActionId then
        return
    end
    if self._isDebug and (self._buffId == self._energyEntryIds[1] or self._buffId == self._energyEntryIds[2]) then
        XLog.Debug("[指挥官刀装备] 动作退出，关闭普攻回能窗口；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. skillActionId .. "；入口Buff=" .. self._buffId .. "；已消费命中=" .. tostring(self._rewardedForCurrentAction) .. "；中断=" .. tostring(isAbort))
    end
    self._currentActionId = 0
    self._hasLegacyEnergyActionWindow = false
end

--- 沿用500的自身真实伤害事件；不要求伤害大于0，不改变原有零伤害命中的发奖语义。
---@param launcherId number 伤害发起者NPC UUID
---@param targetId number 伤害目标NPC UUID
---@param magicId number 实际造成伤害的Magic ID
---@param kind number 伤害种类
---@param physicalDamage number 已结算的物理伤害
---@param elementDamage number 已结算的元素伤害
---@param elementType number 元素类型
---@param realDamage number 已结算的真实伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 伤害归属动作ID
---@param magicTags table Magic标签，原样交给基类
---@param customValue number 自定义值，原样交给基类
---@param partId number 命中部位ID
function XBuffScript7100801:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if self._isTerminated then
        return
    end
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if launcherId ~= self._uuid or targetId == self._uuid or not self._normalAttackDamageMagics[magicId] then
        return
    end
    if self._buffId ~= self._energyEntryIds[1] and self._buffId ~= self._energyEntryIds[2] then
        return
    end
    if self._currentActionId == 0 or skillActionId ~= self._currentActionId then
        if self._isDebug and not self._hasLoggedWrongAction then
            self._hasLoggedWrongAction = true
            XLog.Debug("[指挥官刀装备] 释放失败：普攻命中不属于已观察到的当前动作，取消额外回能；角色=" .. self._uuid .. "；目标=" .. targetId .. "；伤害Magic=" .. magicId .. "；事件动作=" .. skillActionId .. "；窗口动作=" .. self._currentActionId .. "；入口Buff=" .. self._buffId)
        end
        return
    end
    if self._rewardedForCurrentAction then
        return
    end

    -- 所有回能入口先消费，再判断谁发奖；先标记可阻止正式属性接口的同步嵌套回调重复执行。
    self._rewardedForCurrentAction = true
    local winnerId, extraEnergy = self:QueryEnergyWinner()
    if winnerId ~= self._buffId then
        return
    end
    local legacyEnergy, legacyLevel = self:QueryLegacyExtraRedEnergy()
    local effectiveEnergy = extraEnergy
    if legacyEnergy > effectiveEnergy then
        effectiveEnergy = legacyEnergy
    end
    local supplementEnergy = effectiveEnergy - legacyEnergy
    -- 旧500的白名单与当前动作匹配语义均与本入口一致，双方只认第一次普攻命中；只补非负差额，避免扣减其他回能。
    -- 稳定共同窗口内：旧一级回1、刀4补3，合计4；旧二/三级回4时不再追加。满能量按正式属性接口自然封顶。
    if supplementEnergy > 0 then
        self._proxy:ChangeAttribValue(self._uuid, self._redEnergyAttribId, supplementEnergy, 0)
    end
    if self._isTerminated then
        return
    end
    if self._isDebug then
        XLog.Debug("[指挥官刀装备] 普攻第一次命中，消费本次资格并请求回能补差；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. skillActionId .. "；伤害Magic=" .. magicId .. "；胜出入口Buff=" .. winnerId
            .. "；旧Buff=" .. self._legacyEnergyBuffId .. "；旧Magic=" .. self._legacyEnergyMagicId .. "；旧有效等级=" .. legacyLevel .. "；预期旧回能=" .. legacyEnergy .. "；装备回能=" .. extraEnergy
            .. "；同类回能最大值=" .. effectiveEnergy .. "；属性=" .. self._redEnergyAttribId .. "；本实例补差=" .. supplementEnergy)
    end
end

--- 获得本系列入口只标记待复核，不在AddBuff同步链施加效果。
---@param casterNpcUUID number Buff施加者NPC UUID
---@param npcUUID number Buff宿主NPC UUID
---@param buffId number Buff配置ID
---@param buffKinds table Buff种类列表
---@param buffUUId number Buff运行时UUID
function XBuffScript7100801:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._isTerminated then
        return
    end
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == self._legacyEnergyBuffId then
        -- 旧500的ScriptInit关闭动作窗口；新增实例没收到已经发生的动作开始，本动作不得把它当成会发奖的旧实例。
        self._hasLegacyEnergyActionWindow = false
        if self._isDebug and (self._buffId == self._energyEntryIds[1] or self._buffId == self._energyEntryIds[2]) then
            XLog.Debug("[指挥官刀装备] 获得旧回能Buff，等待下一次共同动作窗口；角色=" .. self._uuid .. "；动作=" .. self._currentActionId .. "；旧Buff=" .. buffId .. "；旧实例=" .. buffUUId .. "；本入口=" .. self._buffId)
        end
    end
    if npcUUID == self._uuid and buffId >= 7100801 and buffId <= 7100804 then
        self._hasPendingEligibility = true
    end
end

--- 移除回调只记录变化；等后续Update复核，避免使用尚未清理的ID索引。
---@param casterNpcUUID number Buff施加者NPC UUID
---@param npcUUID number Buff宿主NPC UUID
---@param buffId number Buff配置ID
---@param buffKinds table Buff种类列表
---@param buffUUId number Buff运行时UUID
function XBuffScript7100801:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._isTerminated then
        return
    end
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == self._legacyEnergyBuffId then
        self._hasLegacyEnergyActionWindow = false
        if self._isDebug and (self._buffId == self._energyEntryIds[1] or self._buffId == self._energyEntryIds[2]) then
            XLog.Debug("[指挥官刀装备] 移除旧回能Buff，关闭旧补差窗口；角色=" .. self._uuid .. "；动作=" .. self._currentActionId .. "；旧Buff=" .. buffId .. "；旧实例=" .. buffUUId .. "；本入口=" .. self._buffId .. "；已消费命中=" .. tostring(self._rewardedForCurrentAction))
        end
    end
    if npcUUID == self._uuid and buffId >= 7100801 and buffId <= 7100804 then
        self._hasPendingEligibility = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
--- 仅在资格变化后复核一次并记录，不逐帧查Buff或施加任何数值。
---@param dt number 本次更新间隔，单位秒
function XBuffScript7100801:Update(dt)
    if self._isTerminated then
        return
    end
    Base.Update(self, dt)
    if not self._hasPendingEligibility then
        return
    end
    self._hasPendingEligibility = false
    local normalWinnerId, normalBonus = self:QueryDamageWinner(false)
    local redWinnerId, redBonus = self:QueryDamageWinner(true)
    local energyWinnerId, extraEnergy = self:QueryEnergyWinner()
    if self._isDebug and (normalWinnerId ~= self._lastNormalWinnerId or redWinnerId ~= self._lastRedWinnerId or energyWinnerId ~= self._lastEnergyWinnerId) then
        XLog.Debug("[指挥官刀装备] 入口获得或移除后复核最高资格；角色=" .. self._uuid .. "；本实例入口Buff=" .. self._buffId .. "；普攻胜出=" .. normalWinnerId .. "；普攻增伤及削韧百分数=" .. normalBonus
            .. "；红球胜出=" .. redWinnerId .. "；红球增伤及削韧百分数=" .. redBonus .. "；回能胜出=" .. energyWinnerId .. "；额外回红能=" .. extraEnergy)
    end
    self._lastNormalWinnerId = normalWinnerId
    self._lastRedWinnerId = redWinnerId
    self._lastEnergyWinnerId = energyWinnerId
end

--- 控制权退出关闭动作窗口；代理在回调后统一清理世界事件，不重复接管其他实例的监听。
function XBuffScript7100801:CancelControl()
    Base.CancelControl(self)
    self._currentActionId = 0
    self._rewardedForCurrentAction = false
    self._hasPendingEligibility = false
    self._hasLegacyEnergyActionWindow = false
    if self._isDebug then
        XLog.Debug("[指挥官刀装备] 失去控制权，关闭动作回能窗口；角色=" .. tostring(self._uuid) .. "；入口Buff=" .. tostring(self._buffId))
    end
end

--- 结束只关闭自己的窗口与监听，不回滚已经结算的伤害或回能，不移除其他入口。
function XBuffScript7100801:Terminate()
    if self._isTerminated then
        return
    end
    self._isTerminated = true
    self._currentActionId = 0
    self._rewardedForCurrentAction = false
    self._hasLoggedWrongAction = false
    self._hasPendingEligibility = false
    self._hasLegacyEnergyActionWindow = false
    self._lastNormalWinnerId = 0
    self._lastRedWinnerId = 0
    self._lastEnergyWinnerId = 0
    -- 镜像实例可能从未Init，按代理取宿主，避免注销时传入空UUID；该查询不改变应用状态。
    local npcUUID = self._proxy:GetSelfBuffNpcUUID()
    if npcUUID ~= 0 then
        self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, npcUUID)
    end
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRemoveBuff)
    Base.Terminate(self)
    if self._isDebug then
        XLog.Debug("[指挥官刀装备] 入口结束，清理本实例动作窗口及监听；角色=" .. npcUUID .. "；入口Buff=" .. self._proxy:GetSelfBuffId())
    end
end

--------------------------------------------------------------------属性和伤害计算公式--------------------------------------------------------------------
--- 每个实际伤害上下文分别增伤；不按动作去重，确保多段、多敌人伤害逐击增强。
---@param eventArgs ChangeDamageBeforeCalcEventArgs 当前正式伤害前上下文，由C#提供ContextId与BreakPermyriad
function XBuffScript7100801:ChangeDamageBeforeCalc(eventArgs)
    if self._isTerminated then
        return
    end
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    if not eventArgs or eventArgs.Launcher ~= self._uuid or eventArgs.Target == self._uuid then
        return
    end
    local isRedOrbDamage = self._redOrbDamageMagics[eventArgs.Id] == true
    if not isRedOrbDamage and not self._normalAttackDamageMagics[eventArgs.Id] then
        return
    end
    if eventArgs.ContextId == nil or eventArgs.ContextId == 0 or eventArgs.BreakPermyriad == nil then
        return
    end
    -- 普攻与红球分别按各自参数查最高存在入口；刀4不参与增伤比较，不盖掉刀3的80%。
    local winnerId, bonusPercent = self:QueryDamageWinner(isRedOrbDamage)
    if winnerId ~= self._buffId then
        return
    end
    local legacyDamageBonus, legacyBreakBonus, legacyLevel = self:QueryLegacyDamageBonuses(isRedOrbDamage, eventArgs.Id)
    local effectiveDamageBonus = bonusPercent
    local effectiveBreakBonus = bonusPercent
    if legacyDamageBonus > effectiveDamageBonus then
        effectiveDamageBonus = legacyDamageBonus
    end
    if legacyBreakBonus > effectiveBreakBonus then
        effectiveBreakBonus = legacyBreakBonus
    end
    -- 每个handler生成参数时读取实时上下文；旧先执行则补差，新先执行则先乘补差再由旧脚本乘回旧倍率。
    -- 伤害与削韧分别计算分母，本轮旧三级统一25/50/80；旧Buff缺席或不覆盖本Magic时分母为100。
    local damageRatio = (self._percentDivisor + effectiveDamageBonus) / (self._percentDivisor + legacyDamageBonus)
    local breakRatio = (self._percentDivisor + effectiveBreakBonus) / (self._percentDivisor + legacyBreakBonus)
    if damageRatio > 1 then
        local physicalPermyriad = self._floor(eventArgs.PhysicalPermyriad * (self._percentDivisor + effectiveDamageBonus) / (self._percentDivisor + legacyDamageBonus))
        local elementPermyriad = self._floor(eventArgs.ElementPermyriad * (self._percentDivisor + effectiveDamageBonus) / (self._percentDivisor + legacyDamageBonus))
        self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, physicalPermyriad, elementPermyriad, eventArgs.HackDamage, eventArgs.HackPermyriad, eventArgs.IsCrit)
    end
    if breakRatio > 1 then
        local breakPermyriad = self._floor(eventArgs.BreakPermyriad * (self._percentDivisor + effectiveBreakBonus) / (self._percentDivisor + legacyBreakBonus))
        self._proxy:SetBeforeDamageMagicContextBreak(eventArgs.ContextId, breakPermyriad)
    end
    -- 分母为100时保持原新入口计算顺序；旧同类胜出时ratio=1不改上下文，避免额外取整。
    -- 首次有效值或旧资格变化才输出；同档多段命中不刷屏，业务结算不受日志开关影响。
    local lastSettledBonus = self._lastNormalSettledBonus
    local lastSettledBreakBonus = self._lastNormalSettledBreakBonus
    local lastLegacyLevel = self._lastNormalLegacyLevel
    if isRedOrbDamage then
        lastSettledBonus = self._lastRedSettledBonus
        lastSettledBreakBonus = self._lastRedSettledBreakBonus
        lastLegacyLevel = self._lastRedLegacyLevel
        self._lastRedSettledBonus = effectiveDamageBonus
        self._lastRedSettledBreakBonus = effectiveBreakBonus
        self._lastRedLegacyLevel = legacyLevel
    else
        self._lastNormalSettledBonus = effectiveDamageBonus
        self._lastNormalSettledBreakBonus = effectiveBreakBonus
        self._lastNormalLegacyLevel = legacyLevel
    end
    if self._isDebug and (lastSettledBonus ~= effectiveDamageBonus or lastSettledBreakBonus ~= effectiveBreakBonus or lastLegacyLevel ~= legacyLevel) then
        XLog.Debug("[指挥官刀装备] 伤害前同类倍率补差；角色=" .. self._uuid .. "；目标=" .. eventArgs.Target .. "；动作=" .. eventArgs.SkillActionId .. "；伤害Magic=" .. eventArgs.Id .. "；装备胜出入口Buff=" .. winnerId .. "；红球=" .. tostring(isRedOrbDamage)
            .. "；装备百分数=" .. bonusPercent .. "；旧等级=" .. legacyLevel .. "；旧伤害百分数=" .. legacyDamageBonus .. "；旧削韧百分数=" .. legacyBreakBonus
            .. "；同类伤害最大百分数=" .. effectiveDamageBonus .. "；同类削韧最大百分数=" .. effectiveBreakBonus .. "；伤害补差倍率=" .. damageRatio .. "；削韧补差倍率=" .. breakRatio)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
--- 按实际增伤百分数选择有效一级入口；同值时数组内靠前入口唯一胜出，不依赖事件注册先后。
---@param isRedOrbDamage boolean true比较红球，false比较普攻；两类独立数组可分别调控
---@return integer winnerId 胜出入口配置ID，0表示无有效入口
---@return number bonusPercent 伤害及削韧统一提升百分数，0表示无增量
function XBuffScript7100801:QueryDamageWinner(isRedOrbDamage)
    local bonusPercents = self._normalDamageBonusPercents
    if isRedOrbDamage then
        bonusPercents = self._redDamageBonusPercents
    end
    local winnerId = 0
    local bonusPercent = 0
    for i = 1, #self._damageEntryIds do
        local entryId = self._damageEntryIds[i]
        local hasEntry, entryLevel = self._proxy:TryQueryBuffLevel(self._uuid, entryId)
        if hasEntry and entryLevel == self._entryLevel and bonusPercents[i] > bonusPercent then
            winnerId = entryId
            bonusPercent = bonusPercents[i]
        end
    end
    return winnerId, bonusPercent
end

--- 查询本Magic实际适用的旧增伤；保持旧脚本合法等级1～3规则，不require旧脚本、不读取角色对象。
---@param isRedOrbDamage boolean true查询旧512，false查询旧502
---@param magicId integer 当前伤害Magic ID，用于拒绝扣除旧512未覆盖的增伤
---@return number damageBonus 旧Buff的伤害提升百分数，无有效旧Buff时为0
---@return number breakBonus 旧Buff的削韧提升百分数，无有效旧Buff时为0
---@return integer legacyLevel 有效旧Buff等级，无有效旧Buff时为0
function XBuffScript7100801:QueryLegacyDamageBonuses(isRedOrbDamage, magicId)
    local legacyBuffId = self._legacyNormalBuffId
    local damageBonuses = self._legacyNormalDamageBonuses
    local breakBonuses = self._legacyNormalBreakBonuses
    if isRedOrbDamage then
        if not self._legacyRedOrbDamageMagics[magicId] then
            return 0, 0, 0
        end
        legacyBuffId = self._legacyRedBuffId
        damageBonuses = self._legacyRedDamageBonuses
        breakBonuses = self._legacyRedBreakBonuses
    end
    local hasLegacy, legacyLevel = self._proxy:TryQueryBuffLevel(self._uuid, legacyBuffId)
    if not hasLegacy or legacyLevel < 1 or legacyLevel > #damageBonuses then
        return 0, 0, 0
    end
    return damageBonuses[legacyLevel], breakBonuses[legacyLevel], legacyLevel
end

--- 查询本次共同动作窗口中旧500预期发放的量；中途新挂、移除或非法等级均不扣除旧量。
---@return integer legacyEnergy 与501表内属性49同单位的固定回能量，无有效共同窗口时为0
---@return integer legacyLevel 旧500有效等级，无有效共同窗口时为0
function XBuffScript7100801:QueryLegacyExtraRedEnergy()
    if not self._hasLegacyEnergyActionWindow then
        return 0, 0
    end
    local hasLegacy, legacyLevel = self._proxy:TryQueryBuffLevel(self._uuid, self._legacyEnergyBuffId)
    if not hasLegacy or legacyLevel < 1 or legacyLevel > #self._legacyExtraRedEnergyValues then
        return 0, 0
    end
    return self._legacyExtraRedEnergyValues[legacyLevel], legacyLevel
end

--- 只比较刀3/刀4回能实际增量；移除高档后在下一次安全事件自然读到低档，不缓存最高档资格。
---@return integer winnerId 胜出回能入口配置ID，0表示无有效入口
---@return integer extraEnergy 属性49原始增量，0表示无额外回能
function XBuffScript7100801:QueryEnergyWinner()
    local winnerId = 0
    local extraEnergy = 0
    for i = 1, #self._energyEntryIds do
        local entryId = self._energyEntryIds[i]
        local hasEntry, entryLevel = self._proxy:TryQueryBuffLevel(self._uuid, entryId)
        if hasEntry and entryLevel == self._entryLevel and self._extraRedEnergyValues[i] > extraEnergy then
            winnerId = entryId
            extraEnergy = self._extraRedEnergyValues[i]
        end
    end
    return winnerId, extraEnergy
end

return XBuffScript7100801
