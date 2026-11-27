--v1
-- @resource-collect reviewed c60c42e2da34ccbca978570f23d98fd744f250b2761f459a746e22ff995dddca
-- 动力甲五级：击杀UT收益增加百分之一百。指挥官原546负责基础奖励，本新增Buff只补一份同额奖励。
-- 为保持原546只改数值，不包装或改写它的函数；本人真实死亡归属、正式处决和已有词缀成功通知均独立核验。
-- 固定值集中在Ctor：普通击杀10点、普通处决15点、快速处决20点；一点等于属性48原始值10000。
-- 只接受固定一级入口；按当前默认阵营位交集排除友方，适用于6018及没有阵营关系覆盖的当前关卡。
-- 以后若配置独立NpcCampRelationship，须接正式敌对查询；当前GetNpcCamp不能代替自定义关系表。
-- 与原546合计分别20/30/40点。能量包拾取、独立561奖励及其他回能来源不属于本Buff的翻倍范围。
-- 一个目标的一次生命只补到对应总额；死亡/处决通知先后顺序不同只补差额，普通通知不能降回快速档。
-- Buff获得前已经死亡的目标不追溯补奖；目标复活或新实体加载时清理旧生命记录，重新取得控制权不重复补旧奖励。
-- 只使用正式proxy和事件参数。按目标保存普通整数/布尔字典，Ctor创建后复用，不创建奖励记录模块或递归。
-- 移除清理：结束后不再发UT补奖，清空七组本地字典及监听；保留目标同步消费凭据，重加不补旧击杀，已获得UT不追扣。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100825 : XBuffBase
---@field _killPoints number
---@field _normalPoints number
---@field _quickPoints number
---@field _energyPerPoint number
---@field _successEvent number
---@field _deathMagic table<number, number>
---@field _awardedPoints table<number, number>
---@field _confirmedRank table<number, number>
---@field _pendingMagic table<number, number>
---@field _frozenKill table<number, number>
---@field _frozenNormal table<number, number>
---@field _frozenQuick table<number, number>
---@field _targetRecordTables table<table<number, number>> 本实例七组记录字典引用，构造一次用于结束时原地清空
---@field _quickMagics table<number, boolean>
---@field _hasControl boolean
---@field _terminated boolean
---@field _isDebug boolean
---@field _recordBBKeys table<number>
---@field _ownerBBKey number
---@field _magicBBKey number
---@field _pointsBBKey number
---@field _rankBBKey number
---@field _killBBKey number
---@field _normalBBKey number
---@field _quickBBKey number
local XBuffScript7100825 = XDlcScriptManager.RegBuffScript(7100825, "XBuffScript7100825", Base)
--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100825:Ctor()
    self._killPoints = 10
    self._normalPoints = 15
    self._quickPoints = 20
    self._energyPerPoint = 10000
    self._successEvent = 32005
    self._deathMagic = {}
    self._awardedPoints = {}
    self._confirmedRank = {}
    self._pendingMagic = {}
    self._frozenKill = {}
    self._frozenNormal = {}
    self._frozenQuick = {}
    self._targetRecordTables = { self._deathMagic, self._awardedPoints, self._confirmedRank, self._pendingMagic, self._frozenKill, self._frozenNormal, self._frozenQuick }
    self._luaEventDict = {}
    self._quickMagics = { [7100114] = true, [7100115] = true, [7100116] = true, [7100117] = true, [7100118] = true, [7100119] = true, [7100128] = true, [7100136] = true, [7100137] = true }
    self._hasControl = false
    self._terminated = false
    self._isDebug = XMain.IsDebug
    self._ownerBBKey = 71008250
    self._magicBBKey = 71008251
    self._pointsBBKey = 71008252
    self._rankBBKey = 71008253
    self._killBBKey = 71008254
    self._normalBBKey = 71008255
    self._quickBBKey = 71008256
    self._recordBBKeys = { 71008250, 71008251, 71008252, 71008253, 71008254, 71008255, 71008256 }
end

---@param isGainControl boolean
function XBuffScript7100825:ScriptInit(isGainControl)
    if self._terminated then
        return
    end
    Base.ScriptInit(self, isGainControl)
    if self._proxy:GetBuffLevel() ~= 1 then
        XLog.Error("[动力甲五级UT] 入口只支持等级1，角色=" .. self._uuid .. "，Buff=7100825")
        return
    end
    self._hasControl = true
    self:RegisterLuaEvent(self._successEvent)
    -- 正式接口返回本次Npc列表；仅初始化时读取，不在Update逐帧创建列表。
    -- 新实例对已经死亡的实体只登记零收益基线，不能因重加Buff追溯上一轮击杀。
    local npcList = self._proxy:GetNpcList()
    for index = 1, #npcList do
        local targetId = npcList[index]
        if targetId ~= self._uuid then
            if self._proxy:IsNpcDead(targetId) then
                if not self:RestoreTargetRecord(targetId) then
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._magicBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._pointsBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._rankBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._killBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._normalBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._quickBBKey, 0)
                    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._ownerBBKey, self._uuid)
                    self:RestoreTargetRecord(targetId)
                end
            else
                self:ClearTarget(targetId)
            end
        end
    end
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 角色=" .. self._uuid .. "，Buff=7100825，额外奖励=" .. self._killPoints .. "/" .. self._normalPoints .. "/" .. self._quickPoints .. "点，基础奖励由546处理")
    end
end

function XBuffScript7100825:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)
    self._proxy:RegisterEvent(EWorldEvent.NpcExecuteEnemySuccess)
end
--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param reviveType number
---@param reviveId number
function XBuffScript7100825:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if not self._hasControl or self._terminated or isPlayer or killerUUID ~= self._uuid or npcUUID == self._uuid then
        return
    end
    if npcKind ~= ENpcKind.NormalMonster and npcKind ~= ENpcKind.EliteMonster and npcKind ~= ENpcKind.BossMonster then
        return
    end
    if self._deathMagic[npcUUID] ~= nil or not self._proxy:CheckNpc(npcUUID) or not self._proxy:IsNpcDead(npcUUID) then
        return
    end
    -- 正式GetNpcCamp返回位掩码；同值和拥有共同阵营位都属于默认友方，不能获得击杀补奖。
    -- 上方CheckNpc确保目标有效；此接口没有无效Npc保护，不能对已销毁目标调用。
    local launcherCamp = self._proxy:GetNpcCamp(self._uuid)
    local targetCamp = self._proxy:GetNpcCamp(npcUUID)
    if launcherCamp == 0 or targetCamp == 0 or (launcherCamp & targetCamp) ~= 0 then
        return
    end
    if self:RestoreTargetRecord(npcUUID) then
        return
    end
    self._deathMagic[npcUUID] = magicId
    self._awardedPoints[npcUUID] = 0
    self._frozenKill[npcUUID] = self._killPoints
    self._frozenNormal[npcUUID] = self._normalPoints
    self._frozenQuick[npcUUID] = self._quickPoints
    local rank = self:GetRewardRank(magicId)
    local confirmedRank = self._confirmedRank[npcUUID] or 0
    local pendingMagic = self._pendingMagic[npcUUID] or 0
    if pendingMagic ~= 0 and pendingMagic ~= magicId then
        confirmedRank = 0
    end
    if confirmedRank > rank then
        rank = confirmedRank
    end
    self._confirmedRank[npcUUID] = rank
    self:SaveTargetRecord(npcUUID)
    self:GrantExtraReward(npcUUID)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XBuffScript7100825:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if self._terminated or not self._hasControl then
        return
    end
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self:ClearTarget(npcUUID)
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XBuffScript7100825:OnNpcLoadCompleteEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if self._terminated or not self._hasControl then
        return
    end
    Base.OnNpcLoadCompleteEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self:ClearTarget(npcUUID)
end
--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param args userdata
function XBuffScript7100825:HandleEvent(eventType, args)
    if self._terminated then
        return
    end
    Base.HandleEvent(self, eventType, args)
    if self._hasControl and not self._terminated and eventType == EWorldEvent.NpcExecuteEnemySuccess and args.Npc and args.Target and args.Npc.UUID == self._uuid then
        self:ConfirmExecution(args.Target.UUID, 2, 0)
    end
end

---@param eventType number
---@param args table
function XBuffScript7100825:HandleLuaEvent(eventType, args)
    if self._terminated then
        return
    end
    Base.HandleLuaEvent(self, eventType, args)
    if not self._hasControl or self._terminated or eventType ~= self._successEvent or not args or args.LauncherUUID ~= self._uuid or args.DeathConfirmed ~= true then
        return
    end
    local isFormalFlash = args.FromBuff7100529 == true and (args.SkillId == 7000119 or args.SkillId == 7000120) and args.SkillActionId == args.SkillId and args.DeathMagicId == 7100113 and (args.OriginStage == "initial" or args.OriginStage == "chain")
    local isOldFlash = args.FromBuff7100524 == true and (args.SkillActionId == 7000088 or args.SkillActionId == 7000089) and args.DeathMagicId == 7100113
    if isFormalFlash or isOldFlash then
        self:ConfirmExecution(args.TargetUUID, 3, args.DeathMagicId)
    elseif (args.FromBuff7100529 == true or args.FromBuff7100524 == true) and self._quickMagics[args.DeathMagicId] then
        self:ConfirmExecution(args.TargetUUID, 3, args.DeathMagicId)
    end
end

function XBuffScript7100825:CancelControl()
    self._hasControl = false
    for targetId in pairs(self._confirmedRank) do
        if self._deathMagic[targetId] == nil then
            self._confirmedRank[targetId] = nil
        end
    end
    Base.CancelControl(self)
end

function XBuffScript7100825:Terminate()
    if self._terminated then
        return
    end
    self._terminated = true
    self._hasControl = false
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    self._proxy:UnregisterEvent(EWorldEvent.NpcLoadComplete)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExecuteEnemySuccess)
    Base.Terminate(self)
    -- 只清本实例的本地记录；目标黑板已消费凭据须保留，避免重加Buff补发旧击杀。
    for index = 1, #self._targetRecordTables do
        local records = self._targetRecordTables[index]
        for targetId in pairs(records) do
            records[targetId] = nil
        end
    end
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 入口结束，停止额外UT并清空待结算记录；角色=" .. tostring(self._uuid) .. "，Buff=7100825，实例=" .. tostring(self._buffUUID) .. "；已结算能量与目标防重复凭据保留")
    end
end
--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param magicId number
---@return number
function XBuffScript7100825:GetRewardRank(magicId)
    if self._quickMagics[magicId] then
        return 3
    elseif magicId == 7100120 then
        return 2
    end
    return 1
end

---@param targetId number
---@param rank number
---@param deathMagic number
function XBuffScript7100825:ConfirmExecution(targetId, rank, deathMagic)
    if self._terminated or not self._hasControl then
        return
    end
    if not targetId or targetId == 0 or targetId == self._uuid or not self._proxy:CheckNpc(targetId) or not self._proxy:IsNpcDead(targetId) then
        return
    end
    local actualMagic = self._deathMagic[targetId]
    if actualMagic ~= nil and deathMagic ~= 0 and actualMagic ~= deathMagic then
        return
    end
    local oldRank = self._confirmedRank[targetId] or 0
    if rank > oldRank then
        self._confirmedRank[targetId] = rank
        self._pendingMagic[targetId] = deathMagic
    end
    if actualMagic ~= nil then
        self:SaveTargetRecord(targetId)
        self:GrantExtraReward(targetId)
    end
end

---@param targetId number
function XBuffScript7100825:GrantExtraReward(targetId)
    if not self._hasControl or self._terminated then
        return
    end
    local rank = self._confirmedRank[targetId] or 1
    local points = self._frozenKill[targetId]
    if rank == 3 then
        points = self._frozenQuick[targetId]
    elseif rank == 2 then
        points = self._frozenNormal[targetId]
    end
    local oldPoints = self._awardedPoints[targetId] or 0
    if points <= oldPoints then
        return
    end
    self._awardedPoints[targetId] = points
    self:SaveTargetRecord(targetId)
    local rawValue = (points - oldPoints) * self._energyPerPoint
    self._proxy:ChangeAttribValue(self._uuid, 48, rawValue, 0)
    if self._terminated or not self._hasControl then
        return
    end
    if self._isDebug then
        XLog.Debug("[动力甲五级UT] 角色=" .. self._uuid .. "，目标=" .. targetId .. "，死亡Magic=" .. self._deathMagic[targetId] .. "，档位=" .. rank .. "，本次额外原始值=" .. rawValue .. "，累计额外=" .. points .. "点")
    end
end

---@param targetId number
function XBuffScript7100825:ClearTarget(targetId)
    if self._terminated or not self._hasControl then
        return
    end
    self._deathMagic[targetId] = nil
    self._awardedPoints[targetId] = nil
    self._confirmedRank[targetId] = nil
    self._pendingMagic[targetId] = nil
    self._frozenKill[targetId] = nil
    self._frozenNormal[targetId] = nil
    self._frozenQuick[targetId] = nil
    if self._proxy:CheckNpc(targetId) then
        self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._ownerBBKey, 0)
    end
end

---@param targetId number
---@return boolean
function XBuffScript7100825:RestoreTargetRecord(targetId)
    for index = 1, #self._recordBBKeys do
        self._proxy:RegisterBBSync(XVarDomain.Npc, targetId, self._recordBBKeys[index])
    end
    local hasOwner, ownerId = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._ownerBBKey)
    if not hasOwner or ownerId == 0 then
        return false
    end
    if ownerId ~= self._uuid then
        -- 同一生命只有一个真实击杀者；其他角色已登记时不能覆盖其同步凭据。
        return true
    end
    local hasMagic, magic = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._magicBBKey)
    local hasPoints, points = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._pointsBBKey)
    local hasRank, rank = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._rankBBKey)
    local hasKill, killPoints = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._killBBKey)
    local hasNormal, normalPoints = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._normalBBKey)
    local hasQuick, quickPoints = self._proxy:TryGetBBInt(XVarDomain.Npc, targetId, self._quickBBKey)
    if not hasMagic or not hasPoints or not hasRank or not hasKill or not hasNormal or not hasQuick then
        XLog.Error("[动力甲五级UT] 目标同步奖励记录不完整，角色=" .. self._uuid .. "，目标=" .. targetId .. "，停止重复补奖")
        return true
    end
    self._deathMagic[targetId] = magic
    self._awardedPoints[targetId] = points
    self._confirmedRank[targetId] = rank
    self._frozenKill[targetId] = killPoints
    self._frozenNormal[targetId] = normalPoints
    self._frozenQuick[targetId] = quickPoints
    return true
end

---@param targetId number
function XBuffScript7100825:SaveTargetRecord(targetId)
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._magicBBKey, self._deathMagic[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._pointsBBKey, self._awardedPoints[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._rankBBKey, self._confirmedRank[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._killBBKey, self._frozenKill[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._normalBBKey, self._frozenNormal[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._quickBBKey, self._frozenQuick[targetId])
    self._proxy:SetBBInt(XVarDomain.Npc, targetId, self._ownerBBKey, self._uuid)
end

return XBuffScript7100825
