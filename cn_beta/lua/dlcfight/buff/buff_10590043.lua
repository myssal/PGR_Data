--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript10590043 : XBuffBase
---@field _sourceId number|false 本会话的主弹UUID
---@field _actionId number|false 本会话的动作ID
---@field _castId number|false 本会话的动作批次ID
---@field _ending boolean 是否已经结束
---@field _needsInit boolean 是否等待正常生成
---@field _needsRestoreCleanup boolean 是否等待重连清理
local Buff = XDlcScriptManager.RegBuffScript(10590043, "XBuffScript10590043", Base)
local SessionKey, NpcKey = 10599980, 10599981
local DanceMissiles = { [10591212] = true, [10591213] = true, [10591214] = true,
    [10591215] = true, [10591216] = true }

-- 仅由10599917确认免费门槛/付费后交接；付费到0仍允许生成最后一个分身。
---@param proxy XDlcCSharpFuncs
---@param missile userdata
---@param owner number
function Buff.TryStartDance(proxy, missile, owner)
    if not missile or missile.Template.Id ~= 10591212 or not missile.Launcher
        or missile.Launcher.UUID ~= owner or not missile.Launcher.IsLocalControl then return end
    if proxy:IsNpcDead(owner) or not proxy:CheckBuffByKind(owner, 10599917) then
        proxy:DestroyMissileByUUID(missile.UUID)
        return
    end
    local npc = proxy.Level:GetActor(owner)
    if not npc then proxy:DestroyMissileByUUID(missile.UUID); return end
    -- 管理Buff已在新锚点定位成功后、新主弹生成前清旧，此处不能再次按同批次清理新主弹。
    local id = npc.BuffComponent:DoTryAddBuff(10590043, 1, nil, npc,
        missile.SkillActionId, missile.SkillActionCastId, missile.UUID)
    if not id or id <= 0 then
        proxy:DestroyMissileByUUID(missile.UUID)
        XLog.Error("[暗比分身] 生命周期10590043添加失败，请检查原表/导出。")
    end
end

---@param key number
---@return number
function Buff:ReadInt(key)
    local found, value = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, key)
    return found and value or 0
end

---@param npcId number
---@return boolean
function Buff:CastDanceAction(npcId)
    local npc = self._proxy.Level:GetActor(npcId)
    local action = npc and npc.SkillActionComponent:GetSkillAction(1059032)
    if not action then return false end
    -- 使用动作原表已有StartTime/EndTime截段，不等4.2秒总时长造成动画空档。
    return self._proxy:CastActionEx(npcId, 1059032, action.Template.StartTime, action.Template.EndTime)
end

---@param isGainControl boolean
function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._ending = false
    self._needsInit = not isGainControl
    self._needsRestoreCleanup = isGainControl
    self._sourceId, self._actionId, self._castId = false, false, false
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, SessionKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, NpcKey)
    if isGainControl then
        -- 引擎随后可能立即移除动作挂接Buff；必须先恢复身份，不能等首帧才读取。
        self:RestoreResourceIdentity()
    end
end

function Buff:RestoreResourceIdentity()
    local npc = self._proxy.Level:GetActor(self._uuid)
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if found then
        self._sourceId = host.Context.SourceMissileUuid
        self._actionId, self._castId = host.SkillActionId, host.SkillActionCastId
    end
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

function Buff:OnNpcAddBuffEvent(caster, target, buffId, kinds, runtimeId)
    Base.OnNpcAddBuffEvent(self, caster, target, buffId, kinds, runtimeId)
    if target ~= self._uuid or buffId ~= 10590043 or runtimeId ~= self._buffUUID then return end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(runtimeId)
    if found then
        -- 入表后记录身份，外部在第一次Update之前移除Buff也能清掉主弹。
        self._sourceId = host.Context.SourceMissileUuid
        self._actionId, self._castId = host.SkillActionId, host.SkillActionCastId
    end
end

---@param host userdata
---@return boolean
function Buff:InitDance(host)
    local sourceId = host.Context.SourceMissileUuid
    local missile = self._proxy.Level:GetActor(sourceId)
    if not self._proxy:CheckBuffByKind(self._uuid, 10599917)
        or self._proxy:IsNpcDead(self._uuid) or not missile or not missile.Launcher
        or missile.Launcher.UUID ~= self._uuid or missile.Template.Id ~= 10591212 then
        self._proxy:DestroyMissileByUUID(sourceId)
        return false
    end
    self._sourceId = sourceId
    self._actionId, self._castId = host.SkillActionId, host.SkillActionCastId
    -- 固定寿命直接读取原表10590043.Duration，不再按能量延长或重连重置。
    if host.IsEnd then return false end
    -- 同步黑板仅记录资源身份；时间完全使用Buff生命周期。
    if self:ReadInt(SessionKey) == self._buffUUID then
        return self:ReadInt(NpcKey) > 0 and self._proxy:CheckActorExist(self:ReadInt(NpcKey))
    end
    local position = missile.Position
    local rotation = missile.Rotation.eulerAngles
    local npcId = self._proxy:GenerateNpcForParent(self._uuid, 1159, self._proxy:GetNpcCamp(self._uuid), position, rotation, true)
    if npcId <= 0 then
        XLog.Error("[暗比分身] 1159召唤失败。")
        return false
    end
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, SessionKey, self._buffUUID)
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, NpcKey, npcId)
    self._proxy:ApplyMagic(self._uuid, npcId, 10590044, 1)
    -- 主弹是位置来源；覆盖Npc出生贴地修正，确保分身和主弹同坐标。
    self._proxy:SetNpcPosition(npcId, position)
    -- 只在新分身生成时播放，本体作发射者；重连接管已有会话在上方直接返回。
    local launched = self._proxy:LaunchMissileFromPosToPos(self._uuid, 10591801, 10591222, position, position, 1)
    if not launched then
        XLog.Error("[暗比分身] 10591222生成特效发射失败：" .. tostring(launched))
    end
    return self:CastDanceAction(npcId)
end

function Buff:ClearDance()
    self._ending = true
    if self._sourceId and self._sourceId > 0 then
        self._proxy:DestroyMissileByUUID(self._sourceId)
    end
    -- 只有当前会话的资源所有者能清整条链；旧Buff延迟移除不能清掉已替换的新组。
    if self:ReadInt(SessionKey) == self._buffUUID and self._actionId and self._castId then
        local actors = self._proxy.Level:GetActorListCopy()
        for i = 0, actors.Count - 1 do
            local actor = actors[i].Actor
            if actor and actor.ActorType == CS.StatusSyncFight.EActorType.Missile
                and actor.Launcher and actor.Launcher.UUID == self._uuid and DanceMissiles[actor.Template.Id]
                and actor.SkillActionId == self._actionId and actor.SkillActionCastId == self._castId then
                self._proxy:DestroyMissileByUUID(actor.UUID)
            end
        end
    end
    if self:ReadInt(SessionKey) == self._buffUUID then
        local npcId = self:ReadInt(NpcKey)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, SessionKey, 0)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, NpcKey, 0)
        if npcId > 0 and self._proxy:CheckActorExist(npcId) then
            -- 用分身当前坐标、本体作发射者，避免随后清分身子弹时删掉消散特效。
            local position = self._proxy:GetNpcPosition(npcId)
            local launched = self._proxy:LaunchMissileFromPosToPos(self._uuid, 10591801, 10591222, position, position, 1)
            if not launched then
                XLog.Error("[暗比分身] 10591222消散特效发射失败：" .. tostring(launched))
            end
            self._proxy:DestroyAllMissileDependOnLauncher(npcId)
            self._proxy:DestroyNpcDelay(npcId)
        end
    end
    self._sourceId, self._actionId, self._castId = false, false, false
    self._needsRestoreCleanup = false
end

---@param dt number
function Buff:Update(dt)
    Base.Update(self, dt)
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return end
    if self._needsRestoreCleanup then
        -- 最小恢复策略：提前结束旧分身，不续播、不重置寿命或发放生成收益。
        self:ClearDance()
        npc.BuffComponent:TryRemoveBuff(self._buffUUID, CS.StatusSyncFight.EBuffEndType.TimeUp)
        return
    end
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found then return end
    if self._needsInit then
        self._needsInit = false
        self._sourceId = host.Context.SourceMissileUuid
        self._actionId, self._castId = host.SkillActionId, host.SkillActionCastId
        if not self:InitDance(host) then self._ending = true end
    end
    local npcId = self:ReadInt(SessionKey) == self._buffUUID and self:ReadInt(NpcKey) or 0
    if self._ending or host.IsEnd or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, 10599917)
        or npcId <= 0 or not self._proxy:CheckActorExist(npcId) or self._proxy:IsNpcDead(npcId)
        or not self._sourceId or not self._proxy:CheckActorExist(self._sourceId) then
        self:ClearDance()
        npc.BuffComponent:TryRemoveBuff(self._buffUUID, CS.StatusSyncFight.EBuffEndType.TimeUp)
        return
    end
    -- 接续分身动作只判断动作是否结束，不手算时间、不再发送循环帧事件。
    if not self._proxy:CheckNpcCurrentAction(npcId, 1059032) then
        if not self:CastDanceAction(npcId) then
            self:ClearDance()
            npc.BuffComponent:TryRemoveBuff(self._buffUUID, CS.StatusSyncFight.EBuffEndType.TimeUp)
        end
    end
end

function Buff:Terminate()
    self:ClearDance()
    if self:ReadInt(SessionKey) == 0 and self._proxy:CheckActorExist(self._uuid) then
        self._proxy:UnregisterBBSync(XVarDomain.Npc, self._uuid, SessionKey)
        self._proxy:UnregisterBBSync(XVarDomain.Npc, self._uuid, NpcKey)
    end
    Base.Terminate(self)
end

return Buff
