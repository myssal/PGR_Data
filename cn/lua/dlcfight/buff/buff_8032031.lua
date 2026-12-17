--v9
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032031 : XBuffBase
---@field _transferred boolean 是否已将本次强化交给助战卡俄斯
---@field _retryTimer number 等待助战创建的重试间隔
---@field _effectDelayTimer number 本次获得Buff后全部效果的剩余等待时间
---@field _gainEffectsTriggered boolean 本次PT充能和台词是否已执行或无需重复执行
---@field _onceStateInitialized boolean 是否已初始化本次Buff的一次性同步标记
---@field _ptDrainEnabled boolean 是否仍处理PT额外消耗
---@field _ptEventsRegistered boolean 是否已注册PT事件，兼容旧实例热重载
---@field _ptApplyingEnergy boolean 是否正在补扣，避免自身能量通知再次计入
---@field _ptPendingEnergyDecrease number 尚未补扣的原生PT实际消耗量
---@field _ptPlayerUUID number 待补扣所属的小队玩家UUID，0表示尚未绑定
local BuffScript = XDlcScriptManager.RegBuffScript(8032031, "XBuffScript8032031", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local PowerTimeEnergyChanged = EWorldEvent.PowerTimeEnergyChanged
local PowerTimeStateChanged = EWorldEvent.PowerTimeStateChanged
local Add = CS.StatusSyncFight.EHaru2PTEnergyModifyType.Add
local TeamAtkExec = CS.StatusSyncFight.EHaru2PTState.TeamAtkExec
local FullChain = CS.StatusSyncFight.EHaru2PTState.FullChain

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_FULL_MAGIC_ID = 700990100 -- 纯PT充能，不添加Buff。
local CHAOS_NPC_KIND = 7013
local CHAOS_BREAK_BUFF_ID = 8032029
local BUFF_KIND = 8032031
local EFFECT_DELAY = 0.2
local TRANSFER_RETRY_INTERVAL = 0.2
local PT_GAIN_CAPTION = "Caption10010833"
local ONCE_STATE_BB_DOMAIN = 1 -- XVarDomain.Npc，以持有者区分本次Buff。
local TRANSFERRED_BB_KEY = 803203101 -- 本次强化已交接，不因8032029被消费而重置。
local GAIN_EFFECTS_BB_KEY = 803203102 -- 本次充能和台词已处理。
local PT_NONE_STATE = 0
local PT_END_STATE = 1
local PT_PREPARE_STATE = 2
local PT_PREACTIVATE_STATE = 7

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._transferred = false
    self._retryTimer = 0
    self._effectDelayTimer = 0
    self._gainEffectsTriggered = true
    self._onceStateInitialized = false
    self._ptDrainEnabled = true
    self._ptEventsRegistered = false
    self._ptApplyingEnergy = false
    self._ptPendingEnergyDecrease = 0
    self._ptPlayerUUID = 0
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._ptDrainEnabled = true
    self._ptApplyingEnergy = false
    self._ptPendingEnergyDecrease = 0
    self._ptPlayerUUID = 0
    self:InitOnceState(isGainControl)
    -- 新Buff仍延迟充能；接管读取同步标记，不重复充能或重新授予已消费的强化。
    if not self._gainEffectsTriggered and self._effectDelayTimer <= 0 then
        self._effectDelayTimer = EFFECT_DELAY
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(PowerTimeEnergyChanged)
    self._proxy:RegisterEvent(PowerTimeStateChanged)
    self._ptEventsRegistered = true
end

---只记录所属小队在PT期间的实际消耗，不在原生能量事件栈内修改能量或结束PT。
---@param playerUUID number
---@param currentEnergy number
---@param maxEnergy number
---@param delta number
---@return nil
function BuffScript:OnPowerTimeEnergyChanged(playerUUID, currentEnergy, maxEnergy, delta)
    if not self._ptDrainEnabled or self._ptApplyingEnergy or delta >= 0 then
        return
    end
    local holder = self._proxy.Level:GetActor(self._uuid)
    local controller = holder.OriginController or holder.Controller
    local player = controller and controller.Player
    if not player or not player.IsLocalControl or player.UUID ~= playerUUID then
        return
    end
    local powerTime = player.PowerTimeComponent
    if not powerTime or not powerTime:IsPtActive() or not self:IsPtDrainOwner(controller) then
        return
    end
    -- 原生已耗尽的本轮不再补扣；正向充能和暂停期间不会累计消耗。
    if currentEnergy <= 0 then
        self._ptPendingEnergyDecrease = 0
        return
    end
    self._ptPlayerUUID = playerUUID
    self._ptPendingEnergyDecrease = self._ptPendingEnergyDecrease - delta
end

---@param playerUUID number
---@param prevState number
---@param nextState number
---@return nil
function BuffScript:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
    if playerUUID ~= self._ptPlayerUUID then
        return
    end
    if nextState == PT_NONE_STATE or nextState == PT_END_STATE or nextState == PT_PREPARE_STATE or nextState == PT_PREACTIVATE_STATE then
        -- 上一轮的余量不能带入下一轮PT；强化交接标记不随PT结束重置。
        self._ptPendingEnergyDecrease = 0
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    -- 旧实例热重载只补齐新字段，不重置已经执行的充能和强化交接。
    if self._ptDrainEnabled == nil then
        self._ptDrainEnabled = true
        self._ptApplyingEnergy = false
        self._ptPendingEnergyDecrease = 0
        self._ptPlayerUUID = 0
    end
    if not self._ptEventsRegistered then
        self:InitEventCallBackRegister()
    end
    if dt <= 0 or not self._ptDrainEnabled then
        return
    end
    if not self:ApplyPtExtraDecrease() or not self._ptDrainEnabled then
        return
    end
    -- 热重载不会重新运行旧实例的Ctor；将本次新增字段初始化一次，兼容当前战斗中已有的8032031。
    if self._retryTimer == nil then
        self._retryTimer = 0
        self._transferred = false
    end
    -- 兼容从旧版本热重载的实例：旧初始化已执行充能和台词，不重复补发。
    if self._effectDelayTimer == nil then
        self._effectDelayTimer = 0
        self._gainEffectsTriggered = true
    end
    if not self._onceStateInitialized then
        self:InitOnceState(true)
    end
    -- 转交后只做PT补扣，不再查找助战或补发8032029。
    if self._transferred then
        return
    end
    if self._effectDelayTimer > 0 then
        self._effectDelayTimer = self._effectDelayTimer - dt
        if self._effectDelayTimer > 0 then
            return
        end
        self._effectDelayTimer = 0
    end
    if not self._gainEffectsTriggered then
        -- 先标记再执行，避免同步回调或转交重试重复充能和播放台词。
        self._gainEffectsTriggered = true
        self._proxy:SetBBBoolean(ONCE_STATE_BB_DOMAIN, self._uuid, GAIN_EFFECTS_BB_KEY, true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, PT_FULL_MAGIC_ID, 1)
        if not self._ptDrainEnabled or self._transferred then
            return
        end
        if self._proxy:IsPlayerNpc(self._uuid) then
            -- Caption自带CV，不排队，保持与本次延迟结束一致的触发时机。
            self._proxy:PlayDramaCaption(PT_GAIN_CAPTION, false)
        end
        if not self._ptDrainEnabled or self._transferred then
            return
        end
    end
    self._retryTimer = self._retryTimer - dt
    if self._retryTimer > 0 then
        return
    end
    self._retryTimer = TRANSFER_RETRY_INTERVAL
    local proxy = self._proxy
    local npcUUID = self._uuid
    local holder = proxy.Level:GetActor(npcUUID)
    local controller = holder.OriginController or holder.Controller
    if not controller then
        return
    end
    -- 从持有者自己的编队寻找7013，包含后台助战；不误选其他玩家或Boss召唤的8036。
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    local chaosUUID = 0
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.Template.Kind == CHAOS_NPC_KIND and not npc.IsDead and npc.BuffComponent then
            chaosUUID = npc.UUID
            break
        end
    end
    enumerator:Dispose()
    if chaosUUID == 0 then
        return
    end
    -- 在发出添加请求前记为已交接；跨端同步或强化立即被消费也不能触发第二次授予。
    self._transferred = true
    proxy:SetBBBoolean(ONCE_STATE_BB_DOMAIN, npcUUID, TRANSFERRED_BB_KEY, true)
    if proxy:GetBuffStacks(chaosUUID, CHAOS_BREAK_BUFF_ID) == 0 then
        proxy:ApplyMagic(npcUUID, chaosUUID, CHAOS_BREAK_BUFF_ID, 1)
    end
    -- 保留8032031用于持续PT双倍消耗；8032029仍由原脚本在一次正式破韧后消费。
end

---@return nil
function BuffScript:CancelControl()
    self._ptDrainEnabled = false
    self._ptApplyingEnergy = false
    self._ptPendingEnergyDecrease = 0
    self._ptPlayerUUID = 0
    self._ptEventsRegistered = false
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._ptDrainEnabled = false
    self._ptApplyingEnergy = false
    self._ptPendingEnergyDecrease = 0
    self._ptPlayerUUID = 0
    self._ptEventsRegistered = false
    self._onceStateInitialized = false
    self._transferred = true
    self._retryTimer = 0
    self._effectDelayTimer = 0
    self._gainEffectsTriggered = true
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---同步本次Buff的单次执行标记；仅真正新建Buff时重置，刷新时长和控制权迁移均不重发。
---@param isGainControl boolean
---@return nil
function BuffScript:InitOnceState(isGainControl)
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:RegisterBBSync(ONCE_STATE_BB_DOMAIN, npcUUID, TRANSFERRED_BB_KEY)
    proxy:RegisterBBSync(ONCE_STATE_BB_DOMAIN, npcUUID, GAIN_EFFECTS_BB_KEY)
    if isGainControl then
        local foundTransfer, transferred = proxy:TryGetBBBoolean(ONCE_STATE_BB_DOMAIN, npcUUID, TRANSFERRED_BB_KEY)
        if foundTransfer then
            self._transferred = transferred
        end
        local foundGain, gainTriggered = proxy:TryGetBBBoolean(ONCE_STATE_BB_DOMAIN, npcUUID, GAIN_EFFECTS_BB_KEY)
        if foundGain then
            self._gainEffectsTriggered = gainTriggered
        end
    else
        self._transferred = false
        self._gainEffectsTriggered = false
    end
    proxy:SetBBBoolean(ONCE_STATE_BB_DOMAIN, npcUUID, TRANSFERRED_BB_KEY, self._transferred)
    proxy:SetBBBoolean(ONCE_STATE_BB_DOMAIN, npcUUID, GAIN_EFFECTS_BB_KEY, self._gainEffectsTriggered)
    self._onceStateInitialized = true
end

---PT是小队共享能量；多个角色同时持有此Buff时只由UUID最小的持有者补扣，避免变成三倍或更多。
---@param controller XController
---@return boolean
function BuffScript:IsPtDrainOwner(controller)
    local proxy = self._proxy
    local npcUUID = self._uuid
    local isOwner = true
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.UUID < npcUUID and proxy:GetBuffStacks(npc.UUID, BUFF_KIND) > 0 then
            isOwner = false
            break
        end
    end
    enumerator:Dispose()
    return isOwner
end

---将原生实际消耗额外扣一次；事件只登记，Update结算，不改共享配置或原生私有字段。
---@return boolean 是否可以继续本次Buff更新
function BuffScript:ApplyPtExtraDecrease()
    local decrease = self._ptPendingEnergyDecrease
    if decrease <= 0 then
        return true
    end
    -- 先清除本批次并开启重入屏蔽，补扣产生的能量通知不能再次累计。
    self._ptPendingEnergyDecrease = 0
    local proxy = self._proxy
    local holder = proxy.Level:GetActor(self._uuid)
    local controller = holder.OriginController or holder.Controller
    local player = controller and controller.Player
    if not player or not player.IsLocalControl or player.UUID ~= self._ptPlayerUUID then
        return true
    end
    local powerTime = player.PowerTimeComponent
    if not powerTime or not powerTime:IsPtActive() or not self:IsPtDrainOwner(controller) or powerTime:GetPTEnergy() <= 0 then
        return true
    end
    self._ptApplyingEnergy = true
    local succeeded = powerTime:ModifyPtEnergy(-decrease, Add)
    self._ptApplyingEnergy = false
    if not self._ptDrainEnabled then
        return false
    end
    if not succeeded then
        XLog.Error("[Buff8032031] PT额外消耗失败，持有者UUID/玩家UUID/待扣量：", self._uuid, player.UUID, decrease)
        return true
    end
    -- 指挥官耗尽会由原生ModifyPtEnergy自行结束；普通PT需补发倒计时结束，避免停在零能量。
    -- 合击执行及FullChain不提前打断，仍交给原生退场流程根据零能量结束。
    local state = powerTime.CurrentState
    if powerTime:GetPTEnergy() <= 0 and powerTime:IsPtActive() and state ~= TeamAtkExec and state ~= FullChain then
        proxy.Level.Fight.WorldEventManager:OnPowerTimeCountDownFinish(player, state)
        if self._ptDrainEnabled and powerTime:IsPtActive() and not proxy:Haru2SetPTStateOptimise(PT_END_STATE) then
            XLog.Error("[Buff8032031] PT能量耗尽但结束状态切换失败，持有者UUID/玩家UUID：", self._uuid, player.UUID)
        end
        return false
    end
    return true
end

return BuffScript
