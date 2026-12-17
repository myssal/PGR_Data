--v9
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Common/XFightBase")
local XFastBlackboard = require("Tools/Blackboard/XFastBlackboard")
require("Character/Common/XNpcFollowController")
require("Enum/XGameplayTag")
require("Tools/GameplayTag/GameplayTag")
require("Tools/StateMachine/RelinkStateMachine")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---8053光剑机制脚本
---@class XChar8058 : XFightBase
---@field _bb XFastBlackboard|false
---@field SyncValueConfig table<string, table> 同步键、类型和初始值，沿用本体脚本的配置格式。
---@field BOSSuuid number 找不到本体时为0，不能向NpcDie传nil。
---@field Fentan number
---@field Fentanliang number
---@field JuLiJianCe boolean
---@field KaiGuan boolean
---@field Luojian1 number
---@field Luojian2 number
---@field Luojian3 number
---@field Npcuuid number[]
---@field PlayUUID number[]
---@field WuDi boolean
---@field _forceBreakTriggered boolean
---@field _swordInitialized boolean 已执行首次落剑出场，换端不能重播。
---@field _activationDeadline number 首次落剑激活的战斗时间，0表示已激活或取消。
---@field _deathDeadline number 破碎死亡的战斗时间，0表示尚未安排。
---@field _deathRequested boolean 死亡已提交，换端不得再次安排或执行死亡。
---@field _fentanquan boolean
---@field _transferTargetUUID number
---@field _transferRetryTime number
---@field _targetPositionX number
---@field _targetPositionY number
---@field _targetPositionZ number
local XChar8058 = XDlcScriptManager.RegCharScript(8058, "XChar8058", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcAddBuff = EWorldEvent.NpcAddBuff
local NpcCounterSuccess = EWorldEvent.NpcCounterSuccess
local NpcCalcDamageBefore = EWorldEvent.NpcCalcDamageBefore
local NpcDamage = EWorldEvent.NpcDamage
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local Warning = XLog.Warning
local format = string.format
local tostring = tostring
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TRANSFER_RADIUS = 5
local TRANSFER_RETRY_INTERVAL = 0.2
local SWORD_DEATH_DELAY = 0.5
local SWORD_ACTIVATION_DELAY = 1.9
local SYNC_VAR_TYPE = XFastBlackboard.ESyncVarType
XChar8058.SyncValueConfig = {
    BOSSuuid = { 8058901, SYNC_VAR_TYPE.Integer, 0 },
    WuDi = { 8058902, SYNC_VAR_TYPE.Boolean, false },
    JuLiJianCe = { 8058903, SYNC_VAR_TYPE.Boolean, false },
    KaiGuan = { 8058904, SYNC_VAR_TYPE.Boolean, true },
    _fentanquan = { 8058905, SYNC_VAR_TYPE.Boolean, true },
    _forceBreakTriggered = { 8058906, SYNC_VAR_TYPE.Boolean, false },
    _transferTargetUUID = { 8058907, SYNC_VAR_TYPE.Integer, 0 },
    _transferRetryTime = { 8058908, SYNC_VAR_TYPE.Float, 0 },
    _targetPositionX = { 8058909, SYNC_VAR_TYPE.Float, 0 },
    _targetPositionY = { 8058910, SYNC_VAR_TYPE.Float, 0 },
    _targetPositionZ = { 8058911, SYNC_VAR_TYPE.Float, 0 },
    Fentan = { 8058912, SYNC_VAR_TYPE.Integer, 0 },
    Fentanliang = { 8058913, SYNC_VAR_TYPE.Integer, 0 },
    Luojian1 = { 8058914, SYNC_VAR_TYPE.Integer, 0 },
    Luojian2 = { 8058915, SYNC_VAR_TYPE.Integer, 0 },
    Luojian3 = { 8058916, SYNC_VAR_TYPE.Integer, 0 },
    _activationDeadline = { 8058917, SYNC_VAR_TYPE.Float, 0 },
    _deathDeadline = { 8058918, SYNC_VAR_TYPE.Float, 0 },
    _swordInitialized = { 8058919, SYNC_VAR_TYPE.Boolean, false },
    _deathRequested = { 8058920, SYNC_VAR_TYPE.Boolean, false },
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---首次创建只执行一次落剑出场；换端恢复机制状态与绝对截止时间，不调用Init重播出场。
---@param isGainControl boolean
---@return nil
function XChar8058:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:InitSyncValues()
    if self._deathRequested then
        return
    end
    self:RefreshBossUUID()
    if not self._swordInitialized then
        if isGainControl then
            -- 旧会话没有同步快照时无法还原特效UUID和剩余时间，禁止猜测无敌状态或重新出场。
            XLog.Error("[8058] 接管时缺少落剑机制同步快照，请在更新脚本后重新进入战斗。")
            return
        end
        self:SetSyncValue("_swordInitialized", true)
        local posX, posY, posZ = self._proxy:GetNpcPositionOptimise(self._uuid)
        self:SetSyncValue("_targetPositionX", posX)
        self:SetSyncValue("_targetPositionY", posY)
        self:SetSyncValue("_targetPositionZ", posZ)
        self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580109, posX, posY, posZ, posX, posY, posZ, 1) -- 闪光特效。
        local launched, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580107, posX, posY, posZ, posX, posY, posZ, 1)
        self:SetSyncValue("Luojian1", launched and missileUUID or 0)
        self:SetSyncValue("_activationDeadline", self._proxy:GetFightTime() + SWORD_ACTIVATION_DELAY)
    elseif isGainControl and self._proxy:CheckActorExist(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
        if self._deathDeadline > 0 or self._proxy:GetBuffStacks(self._uuid, 8053028) >= 3
            or self.WuDi == false and self._proxy:GetBuffStacks(self._uuid, 8053015) >= 3 then
            self:SetSyncValue("JuLiJianCe", false)
            self:SetSyncValue("_activationDeadline", 0)
            self:CancelTransferTarget()
            self:ScheduleSwordDeath()
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds number
---@param buffUUId number
---@return nil
function XChar8058:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if not self._swordInitialized or self._deathRequested then
        return
    end
    -- 只接受8053审核后转发到这把光剑的请求，不再直接响应1054093加给玩家的8053091。
    if buffId == 8053091 and npcUUID == self._uuid and casterNpcUUID == self.BOSSuuid and not self._forceBreakTriggered then
        self:SetSyncValue("_forceBreakTriggered", true)
        self:SetSyncValue("JuLiJianCe", false)
        self:SetSyncValue("_activationDeadline", 0)
        self:CancelTransferTarget()
        local currentStacks = self._proxy:GetBuffStacks(self._uuid, 8053028) or 0
        for _ = currentStacks + 1, 3 do
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053028, 1, 0, 0)
        end
    end

    -- 只接受本圈点名的存活玩家完成事件，忽略Boss动作FinalMagic和其他落剑的同ID事件。
    if buffId == 8053073 and self.JuLiJianCe == true and casterNpcUUID == self._uuid and npcUUID == self._transferTargetUUID
        and self:IsTransferPlayerAvailable(npcUUID) and self._proxy:CheckNpcDistance(self._uuid, npcUUID, TRANSFER_RADIUS)
        and self._proxy:CheckBuffByKind(npcUUID, 8053070) and not self._proxy:CheckBuffByKind(npcUUID, 8053071) then
        self._proxy:DestroyMissileByUUID(self.Fentan)
        self._proxy:DestroyMissileByUUID(self.Fentanliang)
        self:SetSyncValue("Fentan", 0)
        self:SetSyncValue("Fentanliang", 0)
        self:SetSyncValue("_fentanquan", false)
        self:SetSyncValue("WuDi", true)
        self:SetSyncValue("JuLiJianCe", false)
        self:SetSyncValue("_transferTargetUUID", 0)
        self:SetSyncValue("_transferRetryTime", 0)
        if IsDebug then
            Warning("落剑开启无敌")
        end
    end

    if npcUUID ~= self._uuid then
        return
    end

    -- Boss重加受击标记表示点名玩家失效：恢复黑球8053015的逐层破坏，不直接强制击杀。
    -- 自身落剑的8053012和普通8053077表现事件不改变踩圈成功后的无敌状态。
    if buffId == 8053012 and casterNpcUUID == self.BOSSuuid and not self._forceBreakTriggered then
        self:SetSyncValue("WuDi", false)
    end

    -- 黑球已发射或被Break/FC清理后，不再接受迟到的踩圈点名。
    if buffId == 8053079 then
        self:SetSyncValue("JuLiJianCe", false)
        self:SetSyncValue("_activationDeadline", 0)
        self:CancelTransferTarget()
        self._proxy:DestroyMissileByUUID(self.Fentan)
        self._proxy:DestroyMissileByUUID(self.Fentanliang)
        self:SetSyncValue("Fentan", 0)
        self:SetSyncValue("Fentanliang", 0)
        self:SetSyncValue("_fentanquan", false)
    end

    if self.WuDi == false then
        if buffId == 8053015 then
            self:UpdateSwordBreakEffect(self._proxy:GetBuffStacks(self._uuid, 8053015))
        end
    end

    if buffId == 8053028 then
        if IsDebug then
            Warning(format("落剑收到8053028 Buff：NpcUUID=%s，CasterUUID=%s，当前层数=%s", tostring(self._uuid), tostring(casterNpcUUID), tostring(self._proxy:GetBuffStacks(self._uuid, 8053028))))
        end
        self:UpdateSwordBreakEffect(self._proxy:GetBuffStacks(self._uuid, 8053028))
    end

    if buffId == 8053020 then
        self._proxy:DestroyMissileByUUID(self.Fentan)
        self._proxy:DestroyMissileByUUID(self.Fentanliang)
        self:SetSyncValue("Fentan", 0)
        self:SetSyncValue("Fentanliang", 0)
        self:SetSyncValue("_fentanquan", false)
        self.YuJing2 = false
        self:SetSyncValue("JuLiJianCe", false)
        self:SetSyncValue("_activationDeadline", 0)
        self:CancelTransferTarget()
        self._proxy:RemoveLink(self._uuid, self.LianXian)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8053011, 1, 0, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8072008, 1, 0, 0)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XChar8058:Update(dt)
    Base.Update(self, dt)
    if not self._swordInitialized or self._deathRequested or self._activationDeadline <= 0 and self._deathDeadline <= 0 and self.JuLiJianCe ~= true then
        return
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 框架换端会清空Timer，因此直接按同步的绝对时间续走，不重新等待完整1.9秒或0.5秒。
    local now = self._proxy:GetFightTime()
    if self._deathDeadline > 0 then
        if now >= self._deathDeadline then
            self:SetSyncValue("_deathRequested", true)
            self:SetSyncValue("_deathDeadline", 0)
            if IsDebug then
                Warning("光剑破碎执行死亡")
            end
            -- 显式沿用原来的自身击杀归属，避免原生接口查找默认的击杀者UUID 0。
            self._proxy:NpcDie(self._uuid, 0, self._uuid)
        end
        return
    end
    if self._activationDeadline > 0 and now >= self._activationDeadline then
        self:ActivateSword()
    end
    if self.JuLiJianCe ~= true then
        return
    end

    self.PlayUUID = self._proxy:GetPlayerNpcList()
    local targetUUID = 0
    for i = 1, #self.PlayUUID do
        local playerUUID = self.PlayUUID[i]
        if self:IsTransferPlayerAvailable(playerUUID) and self._proxy:CheckNpcDistance(self._uuid, playerUUID, TRANSFER_RADIUS) then
            -- 已选中的玩家仍在圈内时保留他，其他人进圈不重置正在进行的两秒判定。
            if targetUUID == 0 or playerUUID == self._transferTargetUUID then
                targetUUID = playerUUID
            end
        end
    end

    if targetUUID > 0 then
        if self._transferTargetUUID ~= targetUUID then
            self:CancelTransferTarget()
            self:SetSyncValue("_transferTargetUUID", targetUUID)
        end
        if self.KaiGuan == true then
            self:SetSyncValue("KaiGuan", false)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053010, 1, 0, 0)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8072007, 1, 0, 0)

            if self._fentanquan == true then
                self._proxy:DestroyMissileByUUID(self.Fentan)
                self:SetSyncValue("Fentan", 0)
                --从目标位置向目标位置发特效
                local fenTan, fenTan3 = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580122, self._targetPositionX, self._targetPositionY, self._targetPositionZ, self._targetPositionX, self._targetPositionY, self._targetPositionZ, 1)
                self:SetSyncValue("Fentanliang", fenTan3)
            end

            for i = 1, #self.PlayUUID, 1 do
                if self:IsTransferPlayerAvailable(self.PlayUUID[i]) then
                    self._proxy:ApplyMagic(self._uuid, self.PlayUUID[i], 8053070, 1, 0, 0)
                end
            end
        end
        -- 亮圈开关仅管理表现，不能阻止跨端点名失败后的后续重试。
        self:BuffPanDing()
    else
        self:CancelTransferTarget()
        if self.KaiGuan == false then
            self:SetSyncValue("KaiGuan", true)
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8053011, 1, 0, 0)

            if self._fentanquan == true then
                self._proxy:DestroyMissileByUUID(self.Fentanliang)
                self:SetSyncValue("Fentanliang", 0)
                --从目标位置向目标位置发特效
                local fenTan1, fenTan2 = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580110, self._targetPositionX, self._targetPositionY, self._targetPositionZ, self._targetPositionX, self._targetPositionY, self._targetPositionZ, 1)
                self:SetSyncValue("Fentan", fenTan2)
            end

            for i = 1, #self.PlayUUID, 1 do
                if self:IsTransferPlayerAvailable(self.PlayUUID[i]) then
                    self._proxy:ApplyMagic(self._uuid, self.PlayUUID[i], 8053071, 1, 0, 0)
                end
            end
        end
    end
end

---@return nil
function XChar8058:Terminate()
    if self._bb then
        self._bb:Terminate()
        self._bb = false
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---读取已有同步值；只有黑板中不存在的键才登记初始值。
---@return nil
function XChar8058:InitSyncValues()
    if not self._bb then
        self._bb = XFastBlackboard.New(self._proxy, self._uuid, "LightSword", XVarDomain.Npc, true)
    end
    for varName, config in pairs(XChar8058.SyncValueConfig) do
        self._bb:InitBBSyncVar(config[1], config[2], config[3])
        self[varName] = self._bb:GetSyncVarLocal(config[1])
    end
end

---机制变化立即同步；相同值不重复跨语言写入。
---@param varName string
---@param value number|boolean
---@return nil
function XChar8058:SetSyncValue(varName, value)
    if self[varName] == value then
        return
    end
    self[varName] = value
    self._bb:SetSyncVar(XChar8058.SyncValueConfig[varName][1], value)
end

---落剑出场1.9秒后开放判定；先清截止点，避免换端重复激活。
---@return nil
function XChar8058:ActivateSword()
    self:SetSyncValue("_activationDeadline", 0)
    local posX, posY, posZ = self._targetPositionX, self._targetPositionY, self._targetPositionZ
    self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580108, posX, posY, posZ, posX, posY, posZ, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8053012, 1, 0, 0)
    self:SetSyncValue("JuLiJianCe", true)
    local launched, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580110, posX, posY, posZ, posX, posY, posZ, 1)
    self:SetSyncValue("Fentan", launched and missileUUID or 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, 8072006, 1, 0, 0)
end

---两种破碎标记复用逐层表现，特效UUID同步供接管端继续销毁正确的上一阶段特效。
---@param stacks number
---@return nil
function XChar8058:UpdateSwordBreakEffect(stacks)
    if self._deathDeadline > 0 then
        return
    end
    local posX, posY, posZ = self._targetPositionX, self._targetPositionY, self._targetPositionZ
    if stacks == 1 then
        self._proxy:DestroyMissileByUUID(self.Luojian1)
        self:SetSyncValue("Luojian1", 0)
        local launched, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580112, posX, posY, posZ, posX, posY, posZ, 1)
        self:SetSyncValue("Luojian2", launched and missileUUID or 0)
    elseif stacks == 2 then
        self._proxy:DestroyMissileByUUID(self.Luojian2)
        self:SetSyncValue("Luojian2", 0)
        local launched, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580113, posX, posY, posZ, posX, posY, posZ, 1)
        self:SetSyncValue("Luojian3", launched and missileUUID or 0)
    elseif stacks == 3 then
        self._proxy:DestroyMissileByUUID(self.Luojian3)
        self:SetSyncValue("Luojian3", 0)
        local launched, missileUUID = self._proxy:LaunchMissileFromPosToPosOptimise(self._uuid, 82100704, 80580120, posX, posY, posZ, posX, posY, posZ, 1)
        self:SetSyncValue("Luojian3", launched and missileUUID or 0)
        self:SetSyncValue("JuLiJianCe", false)
        self:SetSyncValue("_activationDeadline", 0)
        self:CancelTransferTarget()
        self:ScheduleSwordDeath()
    end
end

---有效本体UUID直接沿用；初始化没找到或旧本体已销毁时重新查找，仍未找到则保持整数0。
---@return nil
function XChar8058:RefreshBossUUID()
    local bossUUID = self.BOSSuuid or 0
    if bossUUID > 0 and self._proxy:CheckActorExist(bossUUID) then
        return
    end
    bossUUID = 0
    -- GetNpcList返回本次独立快照；只在需要重查本体时请求，不在Update里逐帧创建列表。
    self.Npcuuid = self._proxy:GetNpcList()
    for i = 1, #self.Npcuuid do
        local npcUUID = self.Npcuuid[i]
        if self._proxy:CheckBuffByKind(npcUUID, 8053056) then
            bossUUID = npcUUID
        end
    end
    self:SetSyncValue("BOSSuuid", bossUUID)
end

---两种三层破碎共用死亡截止点；接管已有截止点时保持剩余时间，不重置为0.5秒。
---@return nil
function XChar8058:ScheduleSwordDeath()
    if self._deathRequested or self._deathDeadline > 0 then
        return
    end
    local npcUUID = self._uuid
    local npc = self._proxy.Level:GetActor(npcUUID)
    if not npc or not npc.IsLocalControl or self._proxy:IsNpcDead(npcUUID) then
        return
    end
    self:SetSyncValue("_deathDeadline", self._proxy:GetFightTime() + SWORD_DEATH_DELAY)
end

---@return nil
function XChar8058:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(NpcAddBuff) -- 添加buff
    self._proxy:RegisterEventByTarget(NpcCounterSuccess, self._uuid) --注册反击
    self._proxy:RegisterEventByTarget(NpcCalcDamageBefore, self._uuid) --注册伤害前事件
    self._proxy:RegisterEvent(NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(NpcCastActionBefore) --注册技能释放事件
end

---踩圈与点名只使用仍存在、存活且在线的玩家，尸体不能占用一次性判定。
---@param npcUUID number
---@return boolean
function XChar8058:IsTransferPlayerAvailable(npcUUID)
    return npcUUID > 0 and self._proxy:CheckActorExist(npcUUID) and self._proxy:IsPlayerNpc(npcUUID)
        and not self._proxy:IsNpcDead(npcUUID) and not self._proxy:CheckNpcIsDisconnect(npcUUID)
end

---离圈、换目标或机制终止时清除原目标的点名链，同时作废尚未发送的重试。
---@return nil
function XChar8058:CancelTransferTarget()
    local targetUUID = self._transferTargetUUID or 0
    self:SetSyncValue("_transferTargetUUID", 0)
    self:SetSyncValue("_transferRetryTime", 0)
    if targetUUID > 0 and self._proxy:CheckActorExist(targetUUID) and self._proxy:CheckActorExist(self._uuid) then
        self._proxy:ApplyMagic(self._uuid, targetUUID, 8053071, 1, 0, 0)
    end
end

---等待负判定Buff移除同步后再尝试点名；已开始的两秒倒计时不重复添加或刷新。
---@return nil
function XChar8058:BuffPanDing()
    local targetUUID = self._transferTargetUUID
    local now = self._proxy:GetFightTime()
    if now < self._transferRetryTime then
        return
    end
    self:SetSyncValue("_transferRetryTime", now + TRANSFER_RETRY_INTERVAL)
    if self._proxy:CheckBuffByKind(targetUUID, 8053071) or not self._proxy:CheckBuffByKind(targetUUID, 8053070) then
        self._proxy:ApplyMagic(self._uuid, targetUUID, 8053070, 1, 0, 0)
        return
    end
    -- 上一轮仍残留的完成标记也会排斥8053072，清除后等待目标端回同步。
    if self._proxy:CheckBuffByKind(targetUUID, 8053073) then
        self._proxy:RemoveBuff(targetUUID, 8053073)
        return
    end
    if self._proxy:CheckBuffByKind(targetUUID, 8053072) or self._proxy:CheckBuffByKind(targetUUID, 8053076) then
        return
    end
    self._proxy:ApplyMagic(self._uuid, targetUUID, 8053072, 1, 0, 0)
end

return XChar8058
