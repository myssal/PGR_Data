--v6
local Base = require("Common/XFightBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

---Haru20 纯怪物脚本基类。
---只组织生命周期、模块、事件、时间与仇恨/受击/伤害/闪避状态/普通破韧/OverDrive 基础系统，
---处决表现只提供声明与选择，不包含 AI 主动技能选择、主动技能释放、目标决策、状态树或联机同步逻辑。
---@class XHaru20MonsterBase : XFightBase
---@field moduleConfigs table<string, table> 模块配置。
---@field KnifeExecutionType table<string, integer> 统一的普通刀处决表现类型，只读使用。
---@field DefaultKnifeExecutionTypes integer[] 本怪物的默认处决表现名单；未覆盖时为普通刀。
---@field KnifeExecutionHeadPartId integer 空中处决头部部位；默认0使用原索敌点。
---@field KnifeExecutionHeadOffsetY number 空中处决头部上方偏移；默认1。
---@field _knifeExecutionCandidates integer[]|false 本怪物实例复用的候选缓冲；false表示尚未使用。
local XHaru20MonsterBase = XClass(Base, "XHaru20MonsterBase")

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
---子类只读取类型并声明自己的名单，不能修改基类的类型表或默认列表。
local KNIFE_EXECUTION_TYPE = {
    NORMAL_KNIFE = 7000111, -- 普通刀。
    QUICK_FLASH = 7000150, -- 快速一闪表现。
    AIR_PRESS = 7000151, -- 自动起跳并衔接空中压制表现。
}
---@type integer[]
local DEFAULT_KNIFE_EXECUTION_TYPES = { KNIFE_EXECUTION_TYPE.NORMAL_KNIFE }
XHaru20MonsterBase.KnifeExecutionType = KNIFE_EXECUTION_TYPE
XHaru20MonsterBase.DefaultKnifeExecutionTypes = DEFAULT_KNIFE_EXECUTION_TYPES
XHaru20MonsterBase.KnifeExecutionHeadPartId = 0
XHaru20MonsterBase.KnifeExecutionHeadOffsetY = 1
XHaru20MonsterBase._knifeExecutionCandidates = false

---模块的固定安装与更新顺序。
---ThreatModule 必须每帧最先维护玩家仇恨，其他模块按此稳定顺序更新。
local MODULE_ORDER = {
    "ThreatModule",
    "HitModule",
    "DamageModule",
    "MonsterDodgeStateModule",
    "MonsterBlockStateModule",
    "KeyframeEventModule",
    "CounterModule",
    "ExtremeDodgeModule",
    "NormalBreakModule",
    "OverDriveModule",
}

local MODULE_ORDER_INDEX = {}
for index, moduleName in ipairs(MODULE_ORDER) do
    MODULE_ORDER_INDEX[moduleName] = index
end

---Base 内部使用的事件名称，避免普通破韧和 OD Break 通过模糊的 Broken 入口混在一起。
local MODULE_EVENT = {
    NpcBeHitBegin = "NpcBeHitBegin",
    NpcDamage = "NpcDamage",
    NpcHurtProtector = "NpcHurtProtector",
    NpcAddBuff = "NpcAddBuff",
    NpcRemoveBuff = "NpcRemoveBuff",
    MissileHit = "MissileHit",
    NpcSkillActionKeyframeSendEvent = "NpcSkillActionKeyframeSendEvent",
    NpcBeforeTriggerCounter = "NpcBeforeTriggerCounter",
    NpcAfterTriggerCounter = "NpcAfterTriggerCounter",
    NpcCounterSuccess = "NpcCounterSuccess",
    NpcAfterSyncCounterSuccess = "NpcAfterSyncCounterSuccess",
    NpcCounterSuccessBroadcast = "NpcCounterSuccessBroadcast",
    ExtremeDodge = "ExtremeDodge",
    NormalBrokenBefore = "NormalBrokenBefore",
    NormalBrokenAfter = "NormalBrokenAfter",
    NormalBrokenRecoverBefore = "NormalBrokenRecoverBefore",
    NormalBrokenRecoverAfter = "NormalBrokenRecoverAfter",
    OverDriveFull = "OverDriveFull",
    EnterOverDrive = "EnterOverDrive",
    ODBreakBefore = "ODBreakBefore",
    ODBreakAfter = "ODBreakAfter",
    ODExitBreakBefore = "ODExitBreakBefore",
    ODExitBreakAfter = "ODExitBreakAfter",
}

---OD 独立状态。该状态不与普通破韧状态共用。
XHaru20MonsterBase.OverDriveState = {
    None = 0,
    OverDrive = 1,
    ODBreakStart = 2,
    ODBreakLoop = 3,
}

-- 普通破韧控制与状态效果 Magic，均由 Haru20 基类统一管理。
local NORMAL_BREAK_LOCK_MAGIC_ID = 1000469
local NORMAL_BREAK_UNLOCK_MAGIC_ID = 1000470
local NORMAL_BREAK_CLEAR_MAGIC_ID = 1000476
local NORMAL_BREAK_NOTIFY_MAGIC_ID = 1000521
local NORMAL_BREAK_STATE_MARK_MAGIC_ID = 1000523

-- 怪物专用闪避状态统一使用的 Buff Kind。
-- Base 只负责识别状态和转发事件，不负责添加、删除、计时或累计触发次数。
local MONSTER_DODGE_STATE_BUFF_KIND = 1000527
local MONSTER_DODGE_STATE_BUFF_KINDS = { MONSTER_DODGE_STATE_BUFF_KIND }

-- 怪物专用格挡状态统一使用的 Buff Kind。
-- 该状态与怪物专用闪避、玩家极限闪避完全独立，Base 同样只负责识别和转发事件。
local MONSTER_BLOCK_STATE_BUFF_KIND = 1000528
local MONSTER_BLOCK_STATE_BUFF_KINDS = { MONSTER_BLOCK_STATE_BUFF_KIND }

-- 现有 Haru2 Lua 约定：NpcDodge 的 Type 为 1 时表示完美/极限闪避成功。
local EXTREME_DODGE_TYPE = 1

-- 指挥官红球弹刀成功时，给弹刀角色回能，并由该角色对被弹刀的怪物造成伤害。
local COMMANDER_RED_PARRY_TAGS = { EGameplayTag.Missile_Parry_Counter_Light_CommanderRed }
local COMMANDER_RED_PARRY_ENERGY_GROUP_2_MAGIC_ID = 7000190
local COMMANDER_RED_PARRY_ENERGY_GROUP_1_MAGIC_ID = 7000191
local COMMANDER_RED_PARRY_DAMAGE_MAGIC_ID = 7100149

---通用弹刀上下文。引擎字段按只读使用，自定义信息放在 CustomData。
---Tag 已复制为普通 Lua 数组；不保存 C# 上下文或技能/动作快照。
---@class XHaru20ParryContext
---@field SourceType string "BuffHit" 或 "MissileCollision"
---@field TriggerNpcUUID number 被弹刀的怪物 UUID
---@field CounterNpcUUID number 完成弹刀的角色 UUID
---@field TriggerMissileUUID number 怪物判定子弹 UUID；BuffHit 为 0
---@field TriggerMissileTemplateId number 怪物判定子弹配置 ID；BuffHit 为 0
---@field CounterMissileUUID number 角色攻击子弹 UUID；碰撞 Before 暂为 0，成功时补齐
---@field CounterMissileTemplateId number 角色攻击子弹配置 ID；碰撞 Before 暂为 0，成功时补齐
---@field TriggerTags number[] BuffHit 为空表，不检查怪物 Tag
---@field CounterTags number[] 实际触发弹刀的角色子弹的完整 Tag，已复制为 Lua 数组；After 中可直接读取
---@field BuffKind number BuffHit 的窗口 Buff 类型；碰撞为 0，不代表 Buff 配置 ID
---@field ContextId number|nil 仅碰撞 Before 调用期间有效；用 OnBeforeParry 返回值否决
---@field EventName string|nil 确认成功后为 "parrysuccess"
---@field CustomData table 策划在 Before 中填写、Consume/After/角色成功接口中读取的数据

-- region 通用模块基础能力

---创建模块的公共运行字段。
---@param owner XHaru20MonsterBase
---@param name string
---@param config table
---@return table
local function CreateModule(owner, name, config)
    return {
        owner = owner,
        name = name,
        config = config or {},
        eventRegistrations = {},
        initialized = false,
        enabled = false,
    }
end

---复制数组，避免外部直接改写模块内部维护的数据。
---@param source table
---@return table
local function CopyArray(source)
    local result = {}
    for index, value in ipairs(source or {}) do
        result[index] = value
    end
    return result
end

---声明一个全局世界事件。
---模块只描述自己需要什么事件，不直接调用 Proxy 注册接口。
---@param eventType number
---@return table
local function GlobalEvent(eventType)
    return {
        EventType = eventType,
        TargetUUID = nil,
    }
end

---声明一个按目标 UUID 过滤的世界事件。
---Base 会在统一注册入口中自动调用 RegisterEventByTarget。
---@param eventType number
---@param targetUUID number
---@return table
local function TargetEvent(eventType, targetUUID)
    return {
        EventType = eventType,
        TargetUUID = targetUUID,
    }
end

---兼容旧的事件枚举写法，并将事件声明统一转换为描述结构。
---@param registration number|table
---@return number, number|nil
local function ResolveEventRegistration(registration)
    if type(registration) == "table" then
        return registration.EventType, registration.TargetUUID
    end

    return registration, nil
end

---生成事件注册的唯一键，供共享事件引用计数使用。
---@param eventType number
---@param targetUUID number|nil
---@return string
local function GetEventRegistrationKey(eventType, targetUUID)
    if targetUUID ~= nil then
        return tostring(eventType) .. "@" .. tostring(targetUUID)
    end

    return tostring(eventType) .. "@Global"
end

-- endregion

-- region ThreatModule

---创建仇恨模块。
---C# 仇恨组件负责真实仇恨值、排序、衰减，以及死亡、重启、销毁时的清理；
---Lua 模块只在每帧检查有效玩家，并将缺失玩家补入引擎仇恨列表。
local function CreateThreatModule(owner, config)
    local module = CreateModule(owner, "ThreatModule", config)
    module.playerThreatList = {}

    function module:Init()
        -- 仇恨组件由 C# 随战斗 NPC 自动创建，这里只初始化 Lua 查询镜像。
        self.playerThreatList = {}
        self.initialized = true
    end

    function module:RegisterEvents()
        -- C# 已负责死亡、重启和销毁清理，本模块不需要额外注册世界事件。
        return {}
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
        self.playerThreatList = {}
    end

    ---检查玩家是否仍是可加入仇恨列表的有效对象。
    function module:IsValidPlayer(playerUUID)
        if not playerUUID or playerUUID == 0 then
            return false
        end
        if not self.owner._proxy:CheckNpc(playerUUID) then
            return false
        end
        if not self.owner._proxy:IsPlayerNpc(playerUUID) then
            return false
        end
        if self.owner._proxy:IsNpcDead(playerUUID) then
            return false
        end
        return true
    end

    ---每帧维护玩家仇恨。
    ---只补充缺失玩家，不选择目标，也不驱动追逐、转向或技能。
    function module:Update(_)
        local currentList = {}
        local playerList = self.owner._proxy:GetPlayerNpcList()

        for _, playerUUID in pairs(playerList or {}) do
            if self:IsValidPlayer(playerUUID) then
                if not self.owner._proxy:CheckNpcInThreatList(self.owner._uuid, playerUUID) then
                    -- 直接使用 C# Proxy 增加最低仇恨，不依赖任何仇恨 Magic ID。
                    self.owner._proxy:AddThreat(self.owner._uuid, playerUUID, 0, 1)
                end

                if self.owner._proxy:CheckNpcInThreatList(self.owner._uuid, playerUUID) then
                    table.insert(currentList, playerUUID)
                end
            end
        end

        self.playerThreatList = currentList
    end

    function module:HandleEvent(_, ...)
        -- 仇恨模块第一版不消费 Lua 世界事件。
        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 仇恨模块第一版不消费自定义 Lua 事件。
    end

    ---返回当前有效玩家中确实存在于引擎仇恨列表的 UUID 镜像。
    function module:GetThreatList()
        return CopyArray(self.playerThreatList)
    end

    ---查询包含强制仇恨在内的最高仇恨对象。
    function module:GetMaxThreatNpc()
        return self.owner._proxy:GetMaxThreatNpc(self.owner._uuid)
    end

    ---将有效玩家设置为最高仇恨对象。
    function module:SetMaxThreatNpc(playerUUID)
        if not self:IsValidPlayer(playerUUID) then
            return false
        end

        if not self.owner._proxy:CheckNpcInThreatList(self.owner._uuid, playerUUID) then
            self.owner._proxy:AddThreat(self.owner._uuid, playerUUID, 0, 1)
        end
        self.owner._proxy:SetMaxThreatValueNpc(self.owner._uuid, playerUUID)
        return true
    end

    function module:Terminate()
        self.playerThreatList = {}
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region DamageModule

---创建受伤模块。
---NpcDamage 是已完成的伤害结算通知；NpcHurtProtector 单独表示护盾被消耗，
---二者均为全局事件，必须由 Lua 按 TargetId 过滤到自身。
local function CreateDamageModule(owner, config)
    local module = CreateModule(owner, "DamageModule", config)

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.NpcDamage),
            GlobalEvent(EWorldEvent.NpcHurtProtector),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
    end

    function module:Update(_)
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcDamage then
            self.owner:OnDamageReceived(...)
            return true
        end

        if eventName == MODULE_EVENT.NpcHurtProtector then
            self.owner:OnProtectorDamaged(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
    end

    function module:Terminate()
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region MonsterDodgeStateModule

---创建怪物专用闪避状态模块。
---该模块与玩家极限闪避 ExtremeDodgeModule 完全独立，只把 Buff Kind 1000527
---存在期间的受击、伤害，以及该状态的进入和退出事件转发给具体怪物。
---状态 Buff 的添加、删除、持续时间和触发次数全部由具体怪物自行管理。
local function CreateMonsterDodgeStateModule(owner, config)
    local module = CreateModule(owner, "MonsterDodgeStateModule", config)
    module.eventStateStack = {}

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        local uuid = self.owner._uuid
        return {
            -- 受击和伤害事件与通用模块共享注册，由 Base 的引用计数避免重复注册。
            GlobalEvent(EWorldEvent.OnNpcBeHitBegin),
            GlobalEvent(EWorldEvent.NpcDamage),
            -- Buff 增删只关心当前怪物，使用按目标注册减少无关事件。
            TargetEvent(EWorldEvent.NpcAddBuff, uuid),
            TargetEvent(EWorldEvent.NpcRemoveBuff, uuid),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
        self.eventStateStack = {}
    end

    function module:Update(_)
        -- 状态持续时间和触发次数由具体怪物管理，本模块不执行逐帧逻辑。
    end

    ---检查当前怪物是否正处于怪物专用闪避状态。
    function module:IsStateActive()
        return self.owner._proxy:CheckBuffByKind(self.owner._uuid, MONSTER_DODGE_STATE_BUFF_KIND)
    end

    ---在 Base 开始分发受击或伤害事件前记录状态。
    ---这样即使普通接口先执行并增删 1000527，专用接口仍按事件发生当刻的状态判断。
    function module:CaptureStateForCurrentEvent()
        table.insert(self.eventStateStack, self:IsStateActive())
    end

    function module:IsStateActiveAtCurrentEvent()
        return self.eventStateStack[#self.eventStateStack] == true
    end

    function module:ReleaseCurrentEventState()
        table.remove(self.eventStateStack)
    end

    ---检查事件中的 Buff 模板是否属于怪物专用闪避状态 Kind。
    ---NpcAddBuff/NpcRemoveBuff 传入的是 BuffTableId，必须通过 CheckBuffKinds 判断 Kind。
    function module:IsStateBuff(buffTableId)
        return self.owner._proxy:CheckBuffKinds(buffTableId, MONSTER_DODGE_STATE_BUFF_KINDS)
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcAddBuff then
            local casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID = ...
            if self:IsStateBuff(buffTableId) then
                self.owner:OnEnterMonsterDodgeState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcBeHitBegin then
            if self:IsStateActiveAtCurrentEvent() then
                self.owner:OnMonsterDodgeStateHitBegin(...)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcDamage then
            if self:IsStateActiveAtCurrentEvent() then
                self.owner:OnMonsterDodgeStateDamage(...)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcRemoveBuff then
            local casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID = ...
            if self:IsStateBuff(buffTableId) then
                self.owner:OnExitMonsterDodgeState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
                return true
            end
            return false
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 怪物专用闪避状态只响应明确的引擎世界事件。
    end

    function module:Terminate()
        -- 卸载模块时不删除 1000527；该 Buff 的生命周期始终由具体怪物负责。
        self.eventStateStack = {}
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region MonsterBlockStateModule

---创建怪物专用格挡状态模块。
---该模块只把 Buff Kind 1000528 存在期间的受击、伤害，以及状态进入和退出事件
---转发给具体怪物；Buff 的添加、删除、持续时间和触发次数均由具体怪物自行管理。
local function CreateMonsterBlockStateModule(owner, config)
    local module = CreateModule(owner, "MonsterBlockStateModule", config)
    module.eventStateStack = {}

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        local uuid = self.owner._uuid
        return {
            -- 受击和伤害事件与通用模块共享注册，由 Base 的引用计数避免重复注册。
            GlobalEvent(EWorldEvent.OnNpcBeHitBegin),
            GlobalEvent(EWorldEvent.NpcDamage),
            -- Buff 增删只关心当前怪物，使用按目标注册减少无关事件。
            TargetEvent(EWorldEvent.NpcAddBuff, uuid),
            TargetEvent(EWorldEvent.NpcRemoveBuff, uuid),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
        self.eventStateStack = {}
    end

    function module:Update(_)
        -- 状态持续时间和触发次数由具体怪物管理，本模块不执行逐帧逻辑。
    end

    ---检查当前怪物是否正处于怪物专用格挡状态。
    function module:IsStateActive()
        return self.owner._proxy:CheckBuffByKind(self.owner._uuid, MONSTER_BLOCK_STATE_BUFF_KIND)
    end

    ---在 Base 开始分发受击或伤害事件前记录状态。
    ---普通接口即使在本次事件中增删 1000528，也不会改变专用接口对事件发生时状态的判断。
    function module:CaptureStateForCurrentEvent()
        table.insert(self.eventStateStack, self:IsStateActive())
    end

    function module:IsStateActiveAtCurrentEvent()
        return self.eventStateStack[#self.eventStateStack] == true
    end

    function module:ReleaseCurrentEventState()
        table.remove(self.eventStateStack)
    end

    ---检查事件中的 Buff 模板是否属于怪物专用格挡状态 Kind。
    function module:IsStateBuff(buffTableId)
        return self.owner._proxy:CheckBuffKinds(buffTableId, MONSTER_BLOCK_STATE_BUFF_KINDS)
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcAddBuff then
            local casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID = ...
            if self:IsStateBuff(buffTableId) then
                self.owner:OnEnterMonsterBlockState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcBeHitBegin then
            if self:IsStateActiveAtCurrentEvent() then
                self.owner:OnMonsterBlockStateHitBegin(...)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcDamage then
            if self:IsStateActiveAtCurrentEvent() then
                self.owner:OnMonsterBlockStateDamage(...)
                return true
            end
            return false
        end

        if eventName == MODULE_EVENT.NpcRemoveBuff then
            local casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID = ...
            if self:IsStateBuff(buffTableId) then
                self.owner:OnExitMonsterBlockState(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
                return true
            end
            return false
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 怪物专用格挡状态只响应明确的引擎世界事件。
    end

    function module:Terminate()
        -- 卸载模块时不删除 1000528；该 Buff 的生命周期始终由具体怪物负责。
        self.eventStateStack = {}
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region KeyframeEventModule

---创建自身技能帧事件模块。
---同一事件按帧配置可能走全局(All)或目标(Self)频道；两个频道都注册，
---才能完整收到自身发出的效果帧事件，且两种派发路径互斥，不会重复回调。
local function CreateKeyframeEventModule(owner, config)
    local module = CreateModule(owner, "KeyframeEventModule", config)

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent),
            TargetEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent, self.owner._uuid),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
    end

    function module:Update(_)
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcSkillActionKeyframeSendEvent then
            self.owner:OnSelfSkillActionKeyframeEvent(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
    end

    function module:Terminate()
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region CounterModule

---C# Tag 列表转为 Lua 数组，事件回调返回后不持有引擎列表。
local function CopyParryTags(tags)
    local result = {}
    if tags then
        for index = 0, tags.Count - 1 do
            result[#result + 1] = tags[index]
        end
    end
    return result
end

local function GetParryActor(owner, uuid)
    local exists, actor = owner._proxy.Level:TryGetActor(uuid)
    if exists then
        return actor
    end
end

---创建通用弹刀模块。Buff 命中与子弹碰撞独立触发，分别维护连续窗口和 Trigger 实例状态。
local function CreateCounterModule(owner, config)
    local module = CreateModule(owner, "CounterModule", config)
    module.buffWindow = nil
    module.missileStates = {}
    module.parryBuffKinds = { module.config.BuffKind }

    function module:IsParryBuff(buffTemplateId)
        return self.owner._proxy:CheckBuffKinds(buffTemplateId, self.parryBuffKinds)
    end

    function module:RefreshBuffWindow(isRemoveEvent)
        local npc = GetParryActor(self.owner, self.owner._uuid)
        local buffIds = {}
        if npc then
            -- 同 Kind 的不同模板共用窗口；读取实际实例，区分连续存在与同步移除再添加。
            local buffs = npc.BuffComponent:GetBuffTable():Copy()
            for index = 0, buffs.Count - 1 do
                local buff = buffs[index]
                if self:IsParryBuff(buff.Template.Id) then
                    buffIds[buff.Id] = true
                end
            end
        end
        if not next(buffIds) then
            self.buffWindow = nil
            return nil
        end

        local window = self.buffWindow
        local continues = window and isRemoveEvent
        if window and not continues then
            for id in pairs(buffIds) do
                if window.buffIds[id] then
                    continues = true
                    break
                end
            end
        end
        -- 移除效果重加 Buff 时，Add 可能早于旧 Remove：没有旧实例延续则开启新窗口。
        -- 反之新 Buff 的添加效果先删旧层时，Remove 先到且已有剩余实例，仍是连续窗口。
        if not continues then
            window = { processing = false, succeeded = false }
            self.buffWindow = window
        end
        window.buffIds = buffIds
        return window
    end

    ---窗口观察在 Base 分发其他模块前执行；禁用时也维护，避免启用后误用旧窗口状态。
    function module:ObserveBuffEvent(eventName, _, _, buffTemplateId)
        if self:IsParryBuff(buffTemplateId) then
            self:RefreshBuffWindow(eventName == MODULE_EVENT.NpcRemoveBuff)
        end
    end

    function module:Init()
        self:RefreshBuffWindow()
        self.initialized = true
    end

    function module:RegisterEvents()
        local uuid = self.owner._uuid
        return {
            TargetEvent(EWorldEvent.NpcBeforeTriggerCounter, uuid),
            TargetEvent(EWorldEvent.NpcAfterTriggerCounter, uuid),
            TargetEvent(EWorldEvent.NpcCounterSuccess, uuid),
            TargetEvent(EWorldEvent.NpcAfterSyncCounterSuccess, uuid),
            TargetEvent(EWorldEvent.NpcAddBuff, uuid),
            TargetEvent(EWorldEvent.NpcRemoveBuff, uuid),
            GlobalEvent(EWorldEvent.MissileHit),
            GlobalEvent(EWorldEvent.NpcCounterSuccessBroadcast),
        }
    end

    function module:Enable()
        self:RefreshBuffWindow()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
        -- 取消未完成请求，保留仍存活资源的成功记录；启禁模块不能重复消费同一资源。
        if self.buffWindow then
            self.buffWindow.processing = false
        end
        for uuid, state in pairs(self.missileStates) do
            if not state.succeeded then
                self.missileStates[uuid] = nil
            end
        end
    end

    function module:Update(_)
        for uuid, state in pairs(self.missileStates) do
            -- 单机成功广播在 Before 后同步到达。旧 Before 直接写 false 无法由 Lua 读取，
            -- 因而下一次更新释放没有广播的 pending；新 Before 返回 false 会当场释放。
            -- 不在子弹销毁事件内清 pending：旧 After 可能先销毁子弹，再收到成功广播。
            if not state.succeeded or not self.owner._proxy:CheckActorExist(uuid) then
                self.missileStates[uuid] = nil
            end
        end
    end

    function module:CanParry(counterNpcUUID)
        local proxy = self.owner._proxy
        return counterNpcUUID ~= self.owner._uuid
            and proxy:CheckNpc(self.owner._uuid) and proxy:CheckNpc(counterNpcUUID)
            and proxy:IsPlayerNpc(counterNpcUUID)
            and not proxy:IsNpcDead(self.owner._uuid) and not proxy:IsNpcDead(counterNpcUUID)
    end

    function module:CompleteParry(state, context)
        -- 必须先标成功再消费/通知；消费、表现和角色事件都可能同步重入判定。
        state.succeeded = true
        state.processing = false
        state.context = nil
        context.ContextId = nil
        context.EventName = "parrysuccess"
        self.owner:OnConsumeParry(context)
        self.owner:OnAfterParry(context)
        self.owner:DispatchLuaEvent(ELuaEventTarget.Npc, EFightLuaEvent.Haru20ParrySuccess, context)
    end

    function module:TryBuffHit(missileUUID, _, launcherNpcUUID)
        if self.config.BuffHitEnabled == false or not self:CanParry(launcherNpcUUID) then
            return false
        end
        local window = self:RefreshBuffWindow()
        if not window or window.processing or window.succeeded then
            return false
        end
        local missile = GetParryActor(self.owner, missileUUID)
        if not missile then
            return false
        end
        local templateId = missile.Template.Id
        local counterTags = self.owner._proxy:GetMissileTemplateTags(templateId)
        if not GameplayTag.CSMatchAnyTag(counterTags, self.config.CounterTags) then
            return false
        end
        local context = {
            SourceType = "BuffHit",
            TriggerNpcUUID = self.owner._uuid,
            CounterNpcUUID = launcherNpcUUID,
            TriggerMissileUUID = 0,
            TriggerMissileTemplateId = 0,
            CounterMissileUUID = missileUUID,
            CounterMissileTemplateId = templateId,
            TriggerTags = {},
            CounterTags = CopyParryTags(counterTags),
            BuffKind = self.config.BuffKind,
            CustomData = {},
        }
        window.processing = true
        local accepted = self.owner:OnBeforeParry(context) ~= false
        -- Before 中删除/重开窗口、禁用或卸载模块时，不可完成旧请求。
        if not accepted or not self.enabled or not window.processing
            or self:RefreshBuffWindow() ~= window or not self:CanParry(launcherNpcUUID) then
            window.processing = false
            return false
        end
        self:CompleteParry(window, context)
        return true
    end

    function module:BeforeCollision(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
        local proxy = self.owner._proxy
        -- 每一条拒绝都明确回写 false；Lua return 不会改变 C# 默认的 Succeed=true。
        proxy:SetTriggerCounterContextValue(contextId, false)
        if self.config.MissileCollisionEnabled == false or not self:CanParry(counterNpcUUID)
            or triggerMissileUUID == 0 or self.missileStates[triggerMissileUUID]
            or not GameplayTag.CSMatchAnyTag(triggerTag, self.config.TriggerTags)
            or not GameplayTag.CSMatchAnyTag(counterTag, self.config.CounterTags) then
            return false
        end
        local context = {
            SourceType = "MissileCollision",
            TriggerNpcUUID = triggerNpcUUID,
            CounterNpcUUID = counterNpcUUID,
            TriggerMissileUUID = triggerMissileUUID,
            TriggerMissileTemplateId = triggerMissileTemplateId,
            CounterMissileUUID = 0,
            CounterMissileTemplateId = 0,
            TriggerTags = CopyParryTags(triggerTag),
            CounterTags = CopyParryTags(counterTag),
            BuffKind = 0,
            ContextId = contextId,
            CustomData = {},
        }
        local state = { processing = true, succeeded = false, context = context }
        self.missileStates[triggerMissileUUID] = state
        local accepted = self.owner:OnBeforeParry(context) ~= false
        if not accepted or not self.enabled or self.missileStates[triggerMissileUUID] ~= state
            or not self:CanParry(counterNpcUUID) then
            if self.missileStates[triggerMissileUUID] == state then
                self.missileStates[triggerMissileUUID] = nil
            end
            context.ContextId = nil
            proxy:SetTriggerCounterContextValue(contextId, false)
            return false
        end

        -- 新条件通过后保留旧钩子。先写 true，随后旧钩子仍可写 false，不能再覆盖其否决。
        proxy:SetTriggerCounterContextValue(contextId, true)
        self.owner:OnBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag,
            triggerMissileTemplateId, triggerMissileUUID, contextId)
        context.ContextId = nil
        if not self.enabled or self.missileStates[triggerMissileUUID] ~= state then
            proxy:SetTriggerCounterContextValue(contextId, false)
            return false
        end
        return true
    end

    function module:ConfirmCollision(_, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
        local state = self.missileStates[triggerMissileUUID]
        local context = state and state.context
        if not context or state.succeeded or not state.processing
            or context.CounterNpcUUID ~= counterNpcUUID
            or context.TriggerMissileTemplateId ~= triggerMissileTemplateId then
            return false
        end
        context.CounterMissileUUID = counterMissileUUID
        context.CounterMissileTemplateId = counterMissileTemplateId
        context.TriggerTags = CopyParryTags(triggerTag)
        context.CounterTags = CopyParryTags(counterTag)
        self:CompleteParry(state, context)
        return true
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcBeforeTriggerCounter then
            return self:BeforeCollision(...)
        end
        if eventName == MODULE_EVENT.NpcCounterSuccessBroadcast then
            return self:ConfirmCollision(...)
        end
        if eventName == MODULE_EVENT.MissileHit then
            return self:TryBuffHit(...)
        end
        if eventName == MODULE_EVENT.NpcAddBuff or eventName == MODULE_EVENT.NpcRemoveBuff then
            local _, _, buffTemplateId = ...
            return self:IsParryBuff(buffTemplateId)
        end
        if eventName == MODULE_EVENT.NpcAfterTriggerCounter then
            self.owner:OnAfterTriggerCounter(...)
            return true
        end

        if eventName == MODULE_EVENT.NpcCounterSuccess then
            self.owner:OnCounterSuccess(...)
            return true
        end

        if eventName == MODULE_EVENT.NpcAfterSyncCounterSuccess then
            self.owner:OnAfterSyncCounterSuccess(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
    end

    function module:Terminate()
        self.buffWindow = nil
        self.missileStates = {}
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region ExtremeDodgeModule

---创建极限闪避事件模块。
---NpcDodge 只通过全局频道派发，因此模块统一注册后由 Base 筛选当前怪物作为攻击者的事件。
---第一版只开放事件扩展接口，不添加 Magic、状态、计时器或其他玩法效果。
local function CreateExtremeDodgeModule(owner, config)
    local module = CreateModule(owner, "ExtremeDodgeModule", config)

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.NpcDodge),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
    end

    function module:Update(_)
        -- 极限闪避结果由 C# 事件驱动，本模块不执行逐帧逻辑。
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.ExtremeDodge then
            self.owner:OnExtremeDodge(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 极限闪避模块只响应明确的 NpcDodge 世界事件。
    end

    function module:Terminate()
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region HitModule

---创建受击模块。
---受击事件只表示目标开始进入受击流程；它不等于 NpcDamage，
---不会携带伤害数值，也不负责伤害结算。
local function CreateHitModule(owner, config)
    local module = CreateModule(owner, "HitModule", config)

    function module:Init()
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.OnNpcBeHitBegin),
        }
    end

    function module:Enable()
        self.enabled = true
    end

    function module:Disable()
        self.enabled = false
    end

    function module:Update(_)
        -- 受击状态和动作推进由 C# 驱动，模块不做逐帧模拟。
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NpcBeHitBegin then
            self.owner:OnHitBegin(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 受击模块只响应明确的引擎世界事件。
    end

    function module:Terminate()
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region NormalBreakModule

---创建普通破韧模块。
---普通破韧只响应 NpcBroken/NpcRecoverBroken 事件，绝不调用 OD Break 接口。
local function CreateNormalBreakModule(owner, config)
    local module = CreateModule(owner, "NormalBreakModule", config)
    module.isNormalBroken = false

    function module:Init()
        self.isNormalBroken = false
        self.owner.isNormalBroken = false
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.NpcBrokenBefore),
            GlobalEvent(EWorldEvent.NpcBrokenAfter),
            GlobalEvent(EWorldEvent.NpcRecoverBrokenBefore),
            GlobalEvent(EWorldEvent.NpcRecoverBrokenAfter),
        }
    end

    function module:Enable()
        self.owner._proxy:SetNpcBreakGaugeActive(self.owner._uuid, true)
        self.enabled = true
    end

    function module:Disable()
        self.owner._proxy:SetNpcBreakGaugeActive(self.owner._uuid, false)
        self.isNormalBroken = false
        self.owner.isNormalBroken = false
        self.enabled = false
    end

    function module:Update(_)
        -- 普通破韧恢复由 C# 自动推进，Lua 每帧无需模拟恢复计时。
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.NormalBrokenBefore then
            self.owner:OnNormalBrokenBefore(...)
            return true
        end

        if eventName == MODULE_EVENT.NormalBrokenAfter then
            self.isNormalBroken = true
            self.owner.isNormalBroken = true
            self.owner:OnNormalBrokenAfter(...)
            return true
        end

        if eventName == MODULE_EVENT.NormalBrokenRecoverBefore then
            self.owner:OnNormalBrokenRecoverBefore(...)
            return true
        end

        if eventName == MODULE_EVENT.NormalBrokenRecoverAfter then
            self.isNormalBroken = false
            self.owner.isNormalBroken = false
            self.owner:OnNormalBrokenRecoverAfter(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- 普通破韧模块只响应明确的引擎世界事件。
    end

    ---锁定削韧，阻止普通韧性被继续削减并进入普通破韧。
    function module:LockBreakGauge()
        self.owner._proxy:ApplyMagic(
            self.owner._uuid,
            self.owner._uuid,
            NORMAL_BREAK_LOCK_MAGIC_ID,
            1
        )
    end

    ---解除削韧锁定。
    function module:UnlockBreakGauge()
        self.owner._proxy:ApplyMagic(
            self.owner._uuid,
            self.owner._uuid,
            NORMAL_BREAK_UNLOCK_MAGIC_ID,
            1
        )
    end

    ---清空普通韧性值。是否进入普通破韧仍由 C# 正式流程判断。
    function module:ClearBreakGauge()
        self.owner._proxy:ApplyMagic(
            self.owner._uuid,
            self.owner._uuid,
            NORMAL_BREAK_CLEAR_MAGIC_ID,
            1
        )
    end

    ---查询普通破韧状态，不读取也不修改 OD 状态。
    function module:IsNormalBroken()
        return self.isNormalBroken
    end

    function module:Terminate()
        self.isNormalBroken = false
        self.owner.isNormalBroken = false
        self.initialized = false
        self.enabled = false
    end

    return module
end

-- endregion

-- region OverDriveModule

---创建 OverDrive 模块。
---OD、OD Break 只响应 OD 专用事件，状态与普通破韧完全独立。
local function CreateOverDriveModule(owner, config)
    local module = CreateModule(owner, "OverDriveModule", config)
    module.state = XHaru20MonsterBase.OverDriveState.None
    module.isOverDriveValueFull = false

    function module:Init()
        self.state = XHaru20MonsterBase.OverDriveState.None
        self.isOverDriveValueFull = false
        self.owner.overDriveState = self.state
        self.initialized = true
    end

    function module:RegisterEvents()
        return {
            GlobalEvent(EWorldEvent.NpcOverDriveFull),
            GlobalEvent(EWorldEvent.NpcEnterOverDrive),
            GlobalEvent(EWorldEvent.NpcODBreakBefore),
            GlobalEvent(EWorldEvent.NpcODBreakAfter),
            GlobalEvent(EWorldEvent.NpcODExitBreakAfter),
        }
    end

    function module:Enable()
        self.owner._proxy:SetNpcOverDriveActive(self.owner._uuid, true)
        self.enabled = true
    end

    function module:Disable()
        self.owner._proxy:SetNpcOverDriveActive(self.owner._uuid, false)
        self:SetState(XHaru20MonsterBase.OverDriveState.None)
        self.isOverDriveValueFull = false
        self.enabled = false
    end

    function module:Update(_)
        -- OD 的数值累计、Break 计时与退出判断均由 C# 推进。
    end

    function module:SetState(state)
        self.state = state
        self.owner.overDriveState = state
    end

    ---执行配置阶段保存的自身 Magic 列表。
    ---默认列表为空，因此基类不会自行引入任何 OD Magic ID。
    function module:ApplyConfiguredEffects(magicIds)
        for _, magicId in ipairs(magicIds or {}) do
            self.owner._proxy:ApplyMagic(self.owner._uuid, self.owner._uuid, magicId, 1)
        end
    end

    function module:HandleEvent(eventName, ...)
        if eventName == MODULE_EVENT.OverDriveFull then
            self.isOverDriveValueFull = true
            self.owner:OnOverDriveFull(...)
            return true
        end

        if eventName == MODULE_EVENT.EnterOverDrive then
            self.isOverDriveValueFull = false
            self:SetState(XHaru20MonsterBase.OverDriveState.OverDrive)
            self:ApplyConfiguredEffects(self.config.EnterMagicIds)
            self.owner:OnEnterOverDrive(...)
            return true
        end

        if eventName == MODULE_EVENT.ODBreakBefore then
            self:SetState(XHaru20MonsterBase.OverDriveState.ODBreakStart)
            self.owner:OnODBreakBefore(...)
            return true
        end

        if eventName == MODULE_EVENT.ODBreakAfter then
            self:SetState(XHaru20MonsterBase.OverDriveState.ODBreakLoop)
            self.owner:OnODBreakAfter(...)
            return true
        end

        if eventName == MODULE_EVENT.ODExitBreakBefore then
            self.owner:OnODExitBreakBefore(...)
            return true
        end

        if eventName == MODULE_EVENT.ODExitBreakAfter then
            self.owner:OnODExitBreakAfter(...)
            self:ApplyConfiguredEffects(self.config.ExitMagicIds)
            self:SetState(XHaru20MonsterBase.OverDriveState.None)
            self.owner:OnExitOverDrive(...)
            return true
        end

        return false
    end

    function module:HandleLuaEvent(_, _)
        -- OD 模块只响应明确的引擎世界事件。
    end

    function module:GetState()
        return self.state
    end

    function module:Terminate()
        self:SetState(XHaru20MonsterBase.OverDriveState.None)
        self.isOverDriveValueFull = false
        self.initialized = false
        self.enabled = false
    end

    return module
end


local MODULE_FACTORIES = {
    ThreatModule = CreateThreatModule,
    HitModule = CreateHitModule,
    DamageModule = CreateDamageModule,
    MonsterDodgeStateModule = CreateMonsterDodgeStateModule,
    MonsterBlockStateModule = CreateMonsterBlockStateModule,
    KeyframeEventModule = CreateKeyframeEventModule,
    CounterModule = CreateCounterModule,
    ExtremeDodgeModule = CreateExtremeDodgeModule,
    NormalBreakModule = CreateNormalBreakModule,
    OverDriveModule = CreateOverDriveModule,
}

-- endregion

-- region Base 生命周期

---脚本初始化总入口。
---严格保持 Awake → Config → Init 顺序；Config 只保存配置，不执行 Magic 或事件效果。
function XHaru20MonsterBase:ScriptInit()
    Base.ScriptInit(self)
    self:Awake()
    self:Config()
    self:HaruInit()
end

---Awake：创建默认运行变量、模块容器和时间字段，不执行具体玩法效果。
function XHaru20MonsterBase:Awake()
    -- 当前帧 deltaTime，由 Update 在非暂停帧写入。
    self.deltaTime = 0
    -- 脚本从初始化后累计的有效运行时间，不包含 deltaTime 为 0 的暂停帧。
    self.scriptRunTime = 0
    -- 初始化后进入有效更新的帧数；暂停帧不计数。
    self.updateFrameCount = 0

    -- 普通破韧与 OD 使用完全独立的状态字段。
    self.isNormalBroken = false
    self.overDriveState = XHaru20MonsterBase.OverDriveState.None

    -- 模块配置只在 Config 阶段写入；模块实例只在 Init 阶段安装。
    self.moduleConfigs = {}
    self.modules = {}
    self.moduleRuntimeOrder = {}
    self.registeredModuleEvents = {}

    self:OnAwake()
end

---Config：保存默认模块配置，并允许具体怪物通过 OnConfig 调整。
---通用基础模块默认启用；怪物专用闪避和格挡状态模块默认禁用。
---此阶段不会激活引擎系统、注册事件或执行 Magic。
function XHaru20MonsterBase:Config()
    self.moduleConfigs.ThreatModule = {
        Enabled = true,
    }
    self.moduleConfigs.HitModule = {
        Enabled = true,
    }
    self.moduleConfigs.DamageModule = {
        Enabled = true,
    }
    self.moduleConfigs.MonsterDodgeStateModule = {
        -- 仅需要怪物专用闪避状态的 NPC 才应在 OnConfig 中开启。
        Enabled = false,
    }
    self.moduleConfigs.MonsterBlockStateModule = {
        -- 仅需要怪物专用格挡状态的 NPC 才应在 OnConfig 中开启。
        Enabled = false,
    }
    self.moduleConfigs.KeyframeEventModule = {
        Enabled = true,
    }
    self.moduleConfigs.CounterModule = {
        Enabled = true,
        -- 两条独立入口，满足任一条即可。技能/动作限制由 OnBeforeParry 决定。
        BuffHitEnabled = true,
        MissileCollisionEnabled = true,
        BuffKind = 1000544, -- 窗口 Buff 的类型，允许任意模板持有此 Kind。
        TriggerTags = { EGameplayTag.Missile_Parry_Trigger_Interrupt },
        CounterTags = { EGameplayTag.Missile_Parry_Counter_Heavy },
    }
    self.moduleConfigs.ExtremeDodgeModule = {
        Enabled = true,
    }
    self.moduleConfigs.NormalBreakModule = {
        Enabled = true,
    }
    self.moduleConfigs.OverDriveModule = {
        Enabled = true,
        EnterMagicIds = {},
        ExitMagicIds = {},
    }

    self:OnConfig()
end

---Haru20 的 Init 阶段：按固定顺序安装模块、激活对应引擎系统、汇总注册事件并完成模块初始化。
---不能命名为 Init，因为 Init 是项目底层创建脚本实例时使用的引擎生命周期入口。
function XHaru20MonsterBase:HaruInit()
    for _, moduleName in ipairs(MODULE_ORDER) do
        local moduleConfig = self.moduleConfigs[moduleName]
        if moduleConfig then
            self:InstallModule(moduleName, moduleConfig)
        end
    end

    self:OnInit()
end

---帧更新入口。
---顺序：父类 Update → 暂停检查 → 时间累计 → 首帧 OnFirstUpdate → 仇恨模块 → 其他模块 → OnUpdate。
---@param dt number
function XHaru20MonsterBase:Update(dt)
    Base.Update(self, dt)

    if dt == 0 then
        return
    end

    self.deltaTime = dt
    self.scriptRunTime = self.scriptRunTime + dt
    self.updateFrameCount = self.updateFrameCount + 1

    if self.updateFrameCount == 1 then
        self:OnFirstUpdate(dt)
    end

    for _, moduleName in ipairs(self.moduleRuntimeOrder) do
        local module = self.modules[moduleName]
        if module and module.enabled then
            module:Update(dt)
        end
    end

    self:OnUpdate(dt)
end

---脚本销毁入口。模块按安装顺序逆序销毁，再交由父类清理 Lua 事件。
function XHaru20MonsterBase:Terminate()
    for index = #self.moduleRuntimeOrder, 1, -1 do
        self:UninstallModule(self.moduleRuntimeOrder[index])
    end

    self:OnTerminate()
    Base.Terminate(self)
end

-- endregion

-- region 模块管理

---安装模块并执行统一生命周期。
---Init 阶段内保持：安装运行对象 → 激活引擎系统 → 注册事件 → 模块 Init。
---@param moduleName string
---@param config table
---@return table|nil
function XHaru20MonsterBase:InstallModule(moduleName, config)
    if self.modules[moduleName] then
        return self.modules[moduleName]
    end

    local factory = MODULE_FACTORIES[moduleName]
    if not factory then
        return nil
    end

    local effectiveConfig = config or {}
    local module = factory(self, effectiveConfig)
    self.modules[moduleName] = module

    -- 动态重装也必须恢复固定顺序，保证 ThreatModule 永远先于其他模块更新。
    local insertIndex = #self.moduleRuntimeOrder + 1
    local moduleOrderIndex = MODULE_ORDER_INDEX[moduleName] or insertIndex
    for index, installedName in ipairs(self.moduleRuntimeOrder) do
        local installedOrderIndex = MODULE_ORDER_INDEX[installedName] or index
        if moduleOrderIndex < installedOrderIndex then
            insertIndex = index
            break
        end
    end
    table.insert(self.moduleRuntimeOrder, insertIndex, moduleName)

    if effectiveConfig.Enabled ~= false then
        -- 先激活模块依赖的引擎系统，但在 Init 完成前暂不允许接收事件或 Update。
        module:Enable()
        module.enabled = false
    end
    self:RegisterModuleEvents(module)
    module:Init()
    if effectiveConfig.Enabled ~= false then
        module.enabled = true
    end

    return module
end

---汇总并注册模块需要的世界事件。
---全局注册和按目标注册都集中在这里，模块无需分别调用两个 Proxy 接口。
function XHaru20MonsterBase:RegisterModuleEvents(module)
    module.eventRegistrations = module:RegisterEvents() or {}
    for _, registration in ipairs(module.eventRegistrations) do
        local eventType, targetUUID = ResolveEventRegistration(registration)
        local registrationKey = GetEventRegistrationKey(eventType, targetUUID)
        local referenceCount = self.registeredModuleEvents[registrationKey] or 0
        if referenceCount == 0 then
            if targetUUID ~= nil then
                self._proxy:RegisterEventByTarget(eventType, targetUUID)
            else
                self._proxy:RegisterEvent(eventType)
            end
        end
        self.registeredModuleEvents[registrationKey] = referenceCount + 1
    end
end

---卸载模块时释放它声明的事件。
---Base 根据同一事件描述自动选择全局或按目标注销，共享事件使用引用计数。
function XHaru20MonsterBase:UnregisterModuleEvents(module)
    for _, registration in ipairs(module.eventRegistrations or {}) do
        local eventType, targetUUID = ResolveEventRegistration(registration)
        local registrationKey = GetEventRegistrationKey(eventType, targetUUID)
        local referenceCount = self.registeredModuleEvents[registrationKey] or 0
        if referenceCount <= 1 then
            if targetUUID ~= nil then
                self._proxy:UnregisterEventByTarget(eventType, targetUUID)
            else
                self._proxy:UnregisterEvent(eventType)
            end
            self.registeredModuleEvents[registrationKey] = nil
        else
            self.registeredModuleEvents[registrationKey] = referenceCount - 1
        end
    end
    module.eventRegistrations = {}
end

---获取已安装模块。
function XHaru20MonsterBase:GetModule(moduleName)
    return self.modules[moduleName]
end

---启用模块。启用后模块恢复接收 Update 和事件。
function XHaru20MonsterBase:EnableModule(moduleName)
    local module = self.modules[moduleName]
    if not module or module.enabled then
        return false
    end

    module:Enable()
    return true
end

---禁用模块。禁用后模块不再接收 Update 和事件。
function XHaru20MonsterBase:DisableModule(moduleName)
    local module = self.modules[moduleName]
    if not module or not module.enabled then
        return false
    end

    module:Disable()
    return true
end

---卸载模块：先禁用并清理，再删除全部运行状态。
function XHaru20MonsterBase:UninstallModule(moduleName)
    local module = self.modules[moduleName]
    if not module then
        return false
    end

    if module.enabled then
        module:Disable()
    end
    self:UnregisterModuleEvents(module)
    module:Terminate()
    self.modules[moduleName] = nil

    for index, installedName in ipairs(self.moduleRuntimeOrder) do
        if installedName == moduleName then
            table.remove(self.moduleRuntimeOrder, index)
            break
        end
    end

    return true
end

---向所有已启用模块分发世界事件，严格按稳定模块顺序执行。
function XHaru20MonsterBase:DispatchModuleEvent(eventName, ...)
    local counterModule = self.modules.CounterModule
    if counterModule and (eventName == MODULE_EVENT.NpcAddBuff or eventName == MODULE_EVENT.NpcRemoveBuff) then
        -- 包括禁用期间在内，先记录窗口变化，再运行可能立即增删 Buff 的其他模块扩展口。
        counterModule:ObserveBuffEvent(eventName, ...)
    end
    local monsterDodgeStateModule = self.modules.MonsterDodgeStateModule
    local monsterBlockStateModule = self.modules.MonsterBlockStateModule
    local shouldCaptureMonsterState = eventName == MODULE_EVENT.NpcBeHitBegin
        or eventName == MODULE_EVENT.NpcDamage
    if shouldCaptureMonsterState and monsterDodgeStateModule and monsterDodgeStateModule.enabled then
        -- 在普通接口执行前固定事件发生当刻的闪避状态，随后仍按模块顺序执行附加通知。
        monsterDodgeStateModule:CaptureStateForCurrentEvent()
    end
    if shouldCaptureMonsterState and monsterBlockStateModule and monsterBlockStateModule.enabled then
        -- 格挡状态也必须在普通接口执行前固定，避免普通逻辑增删 Buff 后改变本次事件判断。
        monsterBlockStateModule:CaptureStateForCurrentEvent()
    end

    local isHandled = false
    for _, moduleName in ipairs(self.moduleRuntimeOrder) do
        local module = self.modules[moduleName]
        if module and module.enabled then
            isHandled = module:HandleEvent(eventName, ...) or isHandled
        end
    end

    if shouldCaptureMonsterState and monsterDodgeStateModule then
        monsterDodgeStateModule:ReleaseCurrentEventState()
    end
    if shouldCaptureMonsterState and monsterBlockStateModule then
        monsterBlockStateModule:ReleaseCurrentEventState()
    end

    -- 只有启用模块实际接收了事件，才在最后调用具体怪物的通用扩展口。
    if isHandled then
        self:OnEvent(eventName, ...)
    end
end

---向所有已启用模块分发 Lua 自定义事件。
function XHaru20MonsterBase:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)

    for _, moduleName in ipairs(self.moduleRuntimeOrder) do
        local module = self.modules[moduleName]
        if module and module.enabled then
            module:HandleLuaEvent(eventType, eventArgs)
        end
    end

    self:OnLuaEvent(eventType, eventArgs)
end

-- endregion

-- region 世界事件统一入口

---攻击子弹命中自身。Buff 弹刀只检查角色 Counter Tag，不改变正常命中/伤害流程。
function XHaru20MonsterBase:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    if targetNpcUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.MissileHit, missileUUID, targetNpcUUID, launcherNpcUUID)
end

---伤害结算事件。NpcDamage 是全局事件，因此必须在此筛选自身目标。
function XHaru20MonsterBase:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    if targetId ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcDamage, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
end

---自身获得 Buff 的事件入口。
---怪物专用闪避状态模块会根据 BuffTableId 判断它是否属于 Kind 1000527。
function XHaru20MonsterBase:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcAddBuff, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

---自身移除 Buff 的事件入口。
---删除事件携带 BuffTableId，模块通过 CheckBuffKinds 判断是否删除了 Kind 1000527。
function XHaru20MonsterBase:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcRemoveBuff, casterNpcUUID, npcUUID, buffTableId, buffKinds, buffUUID)
end

---护盾受损事件。它与 NpcDamage 分开，表示护盾值被消耗，不代表生命值扣除。
function XHaru20MonsterBase:XNpcHurtProtectorArgs(launcherId, targetId, value, totalValue)
    if targetId ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcHurtProtector, launcherId, targetId, value, totalValue)
end

---自身技能帧事件。全局频道事件须按发起者过滤；目标频道事件本身已由 C# 限定为自身。
function XHaru20MonsterBase:OnNpcSkillActionKeyframeSendEvent(launcherUUID, eventName, skillActionId, keyFrameId, skillId)
    if launcherUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcSkillActionKeyframeSendEvent, launcherUUID, eventName, skillActionId, keyFrameId, skillId)
end

---自身作为被弹刀/碰撞盒触发方时的前置通知（ByTarget）。
function XHaru20MonsterBase:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    if triggerNpcUUID ~= self._uuid then
        return
    end
    local module = self.modules.CounterModule
    if not module or not module.enabled then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcBeforeTriggerCounter, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
end

---全局确认广播：只处理自身的、已经通过新 Before 的 Trigger 实例。
function XHaru20MonsterBase:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    if triggerNpcUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcCounterSuccessBroadcast, triggerNpcUUID, counterNpcUUID,
        triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
end

---自身作为被弹刀/碰撞盒触发方时的后置通知（ByTarget）。
function XHaru20MonsterBase:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    self:DispatchModuleEvent(MODULE_EVENT.NpcAfterTriggerCounter, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---自身作为弹刀成功方时的通知（ByTarget）。
function XHaru20MonsterBase:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    self:DispatchModuleEvent(MODULE_EVENT.NpcCounterSuccess, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---自身作为弹刀方、经对手校验确认成功后的原生通知（ByTarget）。
function XHaru20MonsterBase:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    self:DispatchModuleEvent(MODULE_EVENT.NpcAfterSyncCounterSuccess, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

---玩家成功极限闪避当前怪物攻击时的事件入口。
---NpcDodge 为全局事件，因此必须同时过滤攻击者 UUID 和闪避窗口类型。
function XHaru20MonsterBase:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if attackerUUID ~= self._uuid
        or dodgeType ~= EXTREME_DODGE_TYPE
        or not self._proxy:IsPlayerNpc(sourceUUID) then
        return
    end

    self:DispatchModuleEvent(MODULE_EVENT.ExtremeDodge, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
end

---受击开始事件。它与 NpcDamage 完全分离：只代表目标进入受击流程，
---参数为攻击者、受击目标和受击动作类型，不携带任何伤害数值。
function XHaru20MonsterBase:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NpcBeHitBegin, launcherUUID, targetUUID, hitType)
end

---普通破韧前事件。参数与 C# 事件一致：发起者、目标、Magic ID。
function XHaru20MonsterBase:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NormalBrokenBefore, launcherUUID, targetUUID, magicId)
end

---普通破韧后事件。该入口不会触发 OD Break。
function XHaru20MonsterBase:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NormalBrokenAfter, launcherUUID, targetUUID, magicId)
end

---普通破韧恢复前事件。恢复过程由 C# 自动驱动，Lua 只响应事件。
function XHaru20MonsterBase:OnNpcRecoverBrokenBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NormalBrokenRecoverBefore, targetUUID)
end

---普通破韧恢复后事件。
function XHaru20MonsterBase:OnNpcRecoverBrokenAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.NormalBrokenRecoverAfter, targetUUID)
end

---OD 值满事件。
function XHaru20MonsterBase:OnNpcOverDriveFull(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.OverDriveFull, targetUUID)
end

---正式进入 OverDrive 事件。
function XHaru20MonsterBase:OnNpcEnterOverDrive(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.EnterOverDrive, targetUUID)
end

---OD Break Before 事件，与普通破韧 Before 完全分离。
function XHaru20MonsterBase:OnNpcODBreakBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.ODBreakBefore, targetUUID)
end

---OD Break After 事件，与普通破韧 After 完全分离。
function XHaru20MonsterBase:OnNpcODBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.ODBreakAfter, targetUUID)
end

---保留 OD Break 退出前入口。
---当前已确认的引擎枚举中没有对应事件，因此 Base 不注册或模拟该事件；
---若上层以后提供真实入口，可直接调用本函数进入统一模块分发。
function XHaru20MonsterBase:OnNpcODExitBreakBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.ODExitBreakBefore, targetUUID)
end

---OD Break 退出后事件。
function XHaru20MonsterBase:OnNpcODExitBreakAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    self:DispatchModuleEvent(MODULE_EVENT.ODExitBreakAfter, targetUUID)
end

-- endregion

-- region Base 对外便捷接口

function XHaru20MonsterBase:GetThreatList()
    local module = self:GetModule("ThreatModule")
    return module and module:GetThreatList() or {}
end

function XHaru20MonsterBase:GetMaxThreatNpc()
    local module = self:GetModule("ThreatModule")
    return module and module:GetMaxThreatNpc() or 0
end

function XHaru20MonsterBase:SetMaxThreatNpc(playerUUID)
    local module = self:GetModule("ThreatModule")
    return module and module:SetMaxThreatNpc(playerUUID) or false
end

function XHaru20MonsterBase:LockNormalBreakGauge()
    local module = self:GetModule("NormalBreakModule")
    if module then
        module:LockBreakGauge()
    end
end

function XHaru20MonsterBase:UnlockNormalBreakGauge()
    local module = self:GetModule("NormalBreakModule")
    if module then
        module:UnlockBreakGauge()
    end
end

function XHaru20MonsterBase:ClearNormalBreakGauge()
    local module = self:GetModule("NormalBreakModule")
    if module then
        module:ClearBreakGauge()
    end
end

function XHaru20MonsterBase:IsNormalBroken()
    local module = self:GetModule("NormalBreakModule")
    return module and module:IsNormalBroken() or false
end

function XHaru20MonsterBase:GetOverDriveState()
    local module = self:GetModule("OverDriveModule")
    return module and module:GetState() or XHaru20MonsterBase.OverDriveState.None
end

-- endregion

-- region 具体怪物可覆写的空扩展接口

---Awake 完成后的扩展口；只适合创建运行变量。
function XHaru20MonsterBase:OnAwake()
end

---Config 扩展口；只允许保存模块配置，不应执行 Magic 或注册事件。
function XHaru20MonsterBase:OnConfig()
end

---所有模块完成安装与启用后的扩展口。
---仍在创建初始化阶段执行；需要延后的出生效果放在 OnFirstUpdate。
function XHaru20MonsterBase:OnInit()
end

---每次脚本初始化后的首个非暂停帧调用，用于延后执行出生效果。
---在时间和帧计数更新后、所有模块本帧更新前执行；此时仇恨模块尚未补齐本帧列表。
---重新初始化（包括接管控制权）后会再次调用；不表示服务器同步已经完成。
---@param dt number 当前帧间隔
function XHaru20MonsterBase:OnFirstUpdate(dt)
end

---所有启用模块更新完毕后的具体怪物扩展口。
function XHaru20MonsterBase:OnUpdate(_)
end

---模块处理世界事件后的通用扩展口。
function XHaru20MonsterBase:OnEvent(_, ...)
end

---模块处理 Lua 自定义事件后的通用扩展口。
function XHaru20MonsterBase:OnLuaEvent(_, _)
end

---自身进入受击流程时调用；不代表造成或结算了伤害。
---@param launcherUUID number 发起攻击的 Npc UUID
---@param targetUUID number 进入受击的 Npc UUID（恒为 self._uuid）
---@param hitType EConfigHitType 受击动作类型
function XHaru20MonsterBase:OnHitBegin(_, _, _)
end

---自身收到伤害结算时调用。参数与 XFightBase.OnNpcDamageEvent 保持一致。
function XHaru20MonsterBase:OnDamageReceived(_, _, _, _, _, _, _, _, _, _, _, _, _)
end

---自身获得 Kind 1000527 的 Buff、进入怪物专用闪避状态时调用。
---该接口只提供附加通知；状态变量、计时和次数统计由具体怪物自行处理。
function XHaru20MonsterBase:OnEnterMonsterDodgeState(_, _, _, _, _)
end

---自身处于怪物专用闪避状态并进入受击流程时调用。
---普通 OnHitBegin 会按照模块顺序先执行，本接口不会替代或阻断普通受击逻辑。
function XHaru20MonsterBase:OnMonsterDodgeStateHitBegin(_, _, _)
end

---自身处于怪物专用闪避状态并完成伤害结算时调用。
---普通 OnDamageReceived 会按照模块顺序先执行，本接口不会修改或取消本次伤害。
function XHaru20MonsterBase:OnMonsterDodgeStateDamage(_, _, _, _, _, _, _, _, _, _, _, _, _)
end

---自身删除 Kind 1000527 的 Buff、退出怪物专用闪避状态时调用。
---模块只转发删除通知，不会主动删除 Buff，也不会动态卸载自身。
function XHaru20MonsterBase:OnExitMonsterDodgeState(_, _, _, _, _)
end

---自身获得 Kind 1000528 的 Buff、进入怪物专用格挡状态时调用。
---该接口只提供附加通知；状态变量、计时和次数统计由具体怪物自行处理。
function XHaru20MonsterBase:OnEnterMonsterBlockState(_, _, _, _, _)
end

---自身处于怪物专用格挡状态并进入受击流程时调用。
---普通 OnHitBegin 会先执行，本接口不会替代或阻断普通受击逻辑。
function XHaru20MonsterBase:OnMonsterBlockStateHitBegin(_, _, _)
end

---自身处于怪物专用格挡状态并完成伤害结算时调用。
---普通 OnDamageReceived 会先执行，本接口不会修改或取消本次伤害。
function XHaru20MonsterBase:OnMonsterBlockStateDamage(_, _, _, _, _, _, _, _, _, _, _, _, _)
end

---自身删除 Kind 1000528 的 Buff、退出怪物专用格挡状态时调用。
---模块只转发删除通知，不会主动删除 Buff，也不会动态卸载自身。
function XHaru20MonsterBase:OnExitMonsterBlockState(_, _, _, _, _)
end

---自身护盾被消耗时调用；不代表生命值扣减。
function XHaru20MonsterBase:OnProtectorDamaged(_, _, _, _)
end

---自身发出的技能帧效果事件。可通过 eventName、keyFrameId、skillActionId 区分效果。
function XHaru20MonsterBase:OnSelfSkillActionKeyframeEvent(_, _, _, _, _)
end

---通用弹刀条件通过后调用。显式返回 false 拒绝；true/nil 放行。
---默认不限技能或动作；需要限制时由具体怪物在这里实时查询。
---@param context XHaru20ParryContext
---@return boolean
function XHaru20MonsterBase:OnBeforeParry(context)
    return true
end

---确认成功后的默认消费，可由具体怪物完全覆写或调用父类后追加。
---Buff 按 context.BuffKind 删除该类型的全部窗口 Buff；碰撞只删除本次怪物 Trigger 实例。
---保留资源不重置防重资格。C# 碰撞流程仍无条件销毁角色 Counter 子弹。
---@param context XHaru20ParryContext
function XHaru20MonsterBase:OnConsumeParry(context)
    if context.SourceType == "BuffHit" then
        if self._proxy:CheckNpc(context.TriggerNpcUUID) then
            self._proxy:RemoveBuff(context.TriggerNpcUUID, context.BuffKind)
        end
    elseif context.SourceType == "MissileCollision" then
        self._proxy:DestroyMissileByUUID(context.TriggerMissileUUID)
    end
end

---确认成功并执行消费后调用，用于效果和反馈；随后 Base 通知角色 OnParrySuccess。
---context.CounterTags 是本次角色子弹的完整 Tag 数组，可用 GameplayTag.MatchAnyTag 判断。
---@param context XHaru20ParryContext
function XHaru20MonsterBase:OnAfterParry(context)
    if GameplayTag.MatchAnyTag(context.CounterTags, COMMANDER_RED_PARRY_TAGS) then
        local counterNpcUUID = context.CounterNpcUUID
        local proxy = self._proxy
        proxy:ApplyMagic(counterNpcUUID, counterNpcUUID, COMMANDER_RED_PARRY_ENERGY_GROUP_2_MAGIC_ID, 1)
        proxy:ApplyMagic(counterNpcUUID, counterNpcUUID, COMMANDER_RED_PARRY_ENERGY_GROUP_1_MAGIC_ID, 1)
        proxy:ApplyMagic(counterNpcUUID, context.TriggerNpcUUID, COMMANDER_RED_PARRY_DAMAGE_MAGIC_ID, 1)
    end
end

---旧原生 Before 钩子，仅新 Tag/OnBeforeParry 通过后调用；新条件应放 OnBeforeParry。
---旧 contextId 写 false 仍有效，但 Lua 无法读取结果，未确认请求在下一次更新清理。
function XHaru20MonsterBase:OnBeforeTriggerCounter(_, _, _, _, _, _, _)
end

---自身被弹刀/碰撞盒反制后调用。
function XHaru20MonsterBase:OnAfterTriggerCounter(_, _, _, _)
end

---自身作为弹刀方的原生早期通知，不能视为新弹刀成功，不转调 OnParrySuccess。
function XHaru20MonsterBase:OnCounterSuccess(_, _, _, _)
end

---自身作为弹刀方、对手校验成功后的原生通知，与新 Lua 事件独立。
function XHaru20MonsterBase:OnAfterSyncCounterSuccess(_, _, _, _)
end

---玩家成功极限闪避当前怪物攻击时调用。
---第一版只开放接口，不提供任何默认效果。
function XHaru20MonsterBase:OnExtremeDodge(_, _, _, _)
end

function XHaru20MonsterBase:OnNormalBrokenBefore(_, _, _)
    -- 普通破韧发生前给自身添加破韧通知效果。
    self._proxy:ApplyMagic(self._uuid,self._uuid,NORMAL_BREAK_NOTIFY_MAGIC_ID,1)
    -- 给自身添加破韧状态标记。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID, 1)
end

function XHaru20MonsterBase:OnNormalBrokenAfter(_, _, _)
end

function XHaru20MonsterBase:OnNormalBrokenRecoverBefore(_)
    -- 普通韧性开始恢复时移除破韧状态标记。
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID)
end

function XHaru20MonsterBase:OnNormalBrokenRecoverAfter(_)
    -- 普通韧性完成恢复后移除破韧通知效果。
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_NOTIFY_MAGIC_ID)
end

function XHaru20MonsterBase:OnOverDriveFull(_)
end

function XHaru20MonsterBase:OnEnterOverDrive(_)
end

function XHaru20MonsterBase:OnExitOverDrive(_)
end

function XHaru20MonsterBase:OnODBreakBefore(_)
end

function XHaru20MonsterBase:OnODBreakAfter(_)
end

function XHaru20MonsterBase:OnODExitBreakBefore(_)
end

function XHaru20MonsterBase:OnODExitBreakAfter(_)
end

function XHaru20MonsterBase:OnTerminate()
end

-- endregion


--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---声明列表只读使用，校验和去重写入当前怪物实例缓冲，不修改共享默认值。
---玩家正式Exec传入自己的代理，保持控制端随机来源与一次抽签的时机。
---@param playerProxy XDlcCSharpFuncs
---@param targetNpcUUID integer
---@return integer
function XHaru20MonsterBase:SelectKnifeExecutionAction(playerProxy, targetNpcUUID)
    if not self._knifeExecutionCandidates then
        self._knifeExecutionCandidates = {}
    end
    local candidates = self._knifeExecutionCandidates
    for i = #candidates, 1, -1 do
        candidates[i] = nil
    end
    local types = self.DefaultKnifeExecutionTypes
    for i = 1, #types do
        local actionId = types[i]
        if actionId == KNIFE_EXECUTION_TYPE.NORMAL_KNIFE or actionId == KNIFE_EXECUTION_TYPE.QUICK_FLASH or actionId == KNIFE_EXECUTION_TYPE.AIR_PRESS then
            local duplicate = false
            for j = 1, #candidates do
                duplicate = duplicate or candidates[j] == actionId
            end
            if not duplicate then
                candidates[#candidates + 1] = actionId
            end
        else
            XLog.Error("怪物普通刀表现类型无效，怪物UUID:", targetNpcUUID, "动作ID:", actionId)
        end
    end
    if #candidates == 0 then
        return KNIFE_EXECUTION_TYPE.NORMAL_KNIFE
    end
    if #candidates == 1 then
        return candidates[1]
    end
    return candidates[playerProxy:Random(1, #candidates)]
end

---空中处决位置同样通过类声明读取，镜像端无需运行Init。
---@return integer, number
function XHaru20MonsterBase:GetKnifeExecutionAirAnchor()
    return self.KnifeExecutionHeadPartId, self.KnifeExecutionHeadOffsetY
end

return XHaru20MonsterBase
