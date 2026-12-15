--v4
local FightBase = require("Common/XFightBase")
---战双2.0角色基类
---@class XHaru2CharBase : XFightBase
---@field _focusInputPending boolean 当前锁定键按压是否等待结算
---@field _focusLongPressDone boolean 当前锁定键长按是否已经处理
---@field _focusOperationKey StatusSyncFight.ENpcOperationKey|false 输入管理器要求的C#锁定键枚举，服务端为false
local XHaru2CharBase = XClass(FightBase, "XHaru2CharBase")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient
local Walk = ENpcMoveType.Walk
local Run = ENpcMoveType.Run
local Sprint = ENpcMoveType.Sprint
local Jump = ENpcAction.Jump
local SwitchSprint = ENpcOperationKey.SwitchSprint
local Focus = ENpcOperationKey.Focus

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SPRINT_INPUT_THRESHOLD = 1
local LOCK_CANCEL_HOLD_TIME = 0.3

-- 这些子弹可正常被闪避，但不会触发 Haru2 的强化闪避反馈。
-- 列表来自 8020 G015 的“正常发射无伤害 Magic 子弹”清单。
XHaru2CharBase.Haru2SeverDodgeIgnoredMissileIds = {
    [8020311] = true,
    [8020312] = true,
    [8020821] = true,
    [8020822] = true,
    [8020914] = true,
    [8021224] = true,
    [8021250] = true,
    [8021314] = true,
    [8021326] = true,
    [8021327] = true,
    [8021512] = true,
    [8021515] = true,
    [8021711] = true,
    [8021811] = true,
    [8021910] = true,
    [8023616] = true,
    [8023617] = true,
    [8023618] = true,
    [8024314] = true,
}

--region 初始化

function XHaru2CharBase:_BaseInit()
    FightBase._BaseInit(self)
    self._focusInputPending = false
    self._focusLongPressDone = false
    self._focusOperationKey = IsClient and CS.StatusSyncFight.ENpcOperationKey.Focus or false

    self:InitHandleJumpTurnSpeedParams() --初始化跳跃相关逻辑

    self._DodgeIsNotCd = true
    self:JumpWeaponHidShowCheckInit()

    --- 初始化隐藏qte按钮
    -- self._proxy:SetPlayerButtonOpEnabled(ENpcOperationKey.RelinkBreakQte, self._uuid, false)

    --- 闪避能量禁止恢复buff
    self._BanDodgeRecoverBuff = 1000515 --这里考虑换个buffId
    --- 闪避能量Check开关
    self._DodgeCheck = true

    -- 属性记录
    self._attribRecordInterval = 0.5
    self._attribRecordTimer = 0
    self._curLifeRatio = 0

    -- 公共Npc
    self._publicNpc = nil
    self._publicNpcMarkBuff = 1000510

    -- 获取本地NPC
    self._localNpc = self._proxy:GetLocalPlayerNpcId()

    self:InitLevel()
end

function XHaru2CharBase:LevelCreateCallBack()
    return self:InitLevel()
end

function XHaru2CharBase:InitLevel()
    local levelId = self._proxy:GetCurrentLevelId()
    local level = self._proxy:GetLevelScriptObject(EScriptType.LevelPresent, levelId) --[[@as XHaru2LevelBase_Present]]
    local _fightControlCenter = level and level._fightControlCenter
    -- XLog.Error("myr: level Id  = " .. tostring(levelId))
    -- XLog.Error("myr: level = " .. tostring(level))
    -- XLog.Error("myr: fightControlCenter  = " .. tostring(_fightControlCenter))
end

function XHaru2CharBase:InitEventCallBackRegister()
    --按需求解除注释进行注册
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)          --OnEnterLevel
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)           -- OnNpcDamageEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore) -- OnNpcCastActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)  -- OnNpcCastActionAfterEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)            --OnNpcDodge

    --self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)         -- OnNpcExitActionEvent
    --self._proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)      -- OnNpcLoadCompleteEvent
    --self._proxy:RegisterEvent(EWorldEvent.Behavior2ScriptMsg)   -- OnBehavior2ScriptMsgEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)    -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) -- OnNpcRemoveBuffEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileHit)           -- OnMissileHitEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileDead)          -- OnMissileDeadEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileCreate)        -- OnMissileCreateEvent

    self._proxy:RegisterEvent(EWorldEvent.PtRateValueChanged)    --OnPtRateValueChanged
    self._proxy:RegisterEvent(EWorldEvent.PtRateLevelChanged)    --OnPtRateLevelChanged
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged) --注册PT状态变化事件

    self:InitParrySuccessEvent() -- 通用弹刀的注册、接收和清理见下方完整区块。
end

function XHaru2CharBase:InitHandleJumpTurnSpeedParams()
    self._proxy:SetNpcJumpLookAtSpeed(self._uuid, 0) --初始甚至成0
    self._jumpTurnSpeed_IdleJumpUp = 700
    self._jumpTurnSpeed_IdleJumpOnAir = 700
    self._jumpTurnSpeed_IdleJumpUpToDown = 550
    self._jumpTurnSpeed_IdleJumpDown = 0
    self._jumpTurnSpeed_IdleJumpDownLoop = 0
    self._jumpTurnSpeed_MoveJumpUp = 700
    self._jumpTurnSpeed_MoveJumpOnAir = 700
    self._jumpTurnSpeed_MoveJumpUpToDown = 550
    self._jumpTurnSpeed_MoveJumpDown = 0
    self._jumpTurnSpeed_MoveJumpDownLoop = 0
end

function XHaru2CharBase:HandleEvent(eventType, eventArgs)
    FightBase.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.EnterLevel then --进入关卡事件，设置相机。
        self._proxy:SetCameraIgnoreHeightLerpOnAir(false)
    end
end

--endregion

--region 通用弹刀成功事件（注册 / 接收 / 扩展 / 清理）

---由 InitEventCallBackRegister 统一调用；继承本 Base 的角色无需重复注册。
function XHaru2CharBase:InitParrySuccessEvent()
    self:RegisterLuaEvent(EFightLuaEvent.Haru20ParrySuccess)
end

---怪物 Base 确认弹刀成功后发送 Lua 事件，在这里转交给实际完成弹刀的角色。
---Buff 命中和子弹碰撞共用此入口；原生 NpcCounterSuccess 仍走原有世界事件流程。
---@param eventType number 来自 EFightLuaEvent
---@param eventArgs table|nil
function XHaru2CharBase:HandleLuaEvent(eventType, eventArgs)
    FightBase.HandleLuaEvent(self, eventType, eventArgs)

    if eventType ~= EFightLuaEvent.Haru20ParrySuccess or not eventArgs then
        return
    end
    if eventArgs.CounterNpcUUID ~= self._uuid then
        return
    end

    -- 这里只按弹刀角色 UUID 归属派发。子弹发出后可能切人，不能再用操控/后台状态拦截成功反馈。
    self:OnParrySuccess(eventArgs)
end

---角色侧弹刀成功反馈扩展口，具体角色覆写本函数即可配置效果。
---仅在怪物 Base 的新弹刀判定确认成功后调用，不从 NpcCounterSuccess 转调。
---context 按只读使用：CounterNpcUUID 是角色，TriggerNpcUUID 是本次被弹开的怪物。
---CounterMissileTemplateId 是角色攻击子弹配置 ID；CounterTags 是其完整实际 Tag（普通 Lua 数组）。
---SourceType 为 "BuffHit" 或 "MissileCollision"；更多字段见 XHaru20ParryContext。
---@param context XHaru20ParryContext
function XHaru2CharBase:OnParrySuccess(context)
end

--endregion

function XHaru2CharBase:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
    FightBase.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffTableId, buffKinds)
end

function XHaru2CharBase:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    FightBase.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
end

--region 跳跃

---跳跃触发逻辑(copy自空花角色)
function XHaru2CharBase:ProcessChangeJumpState()
    -- 留场只停止玩家触发的跳跃，已有跳跃状态维护继续执行。
    if not self:CanRunPlayerInput() then return false end
    -- Check Can Do
    if not self._proxy:IsKeyDown(ENpcOperationKey.Jump) then -- 没有按键也不跳 (低频条件可优先判断)
        return false
    end
    if self._proxy:CheckNpcOnAir(self._uuid) then -- 空中没有二段跳
        return false
    end
    if not (self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.None) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpToStand) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpToStand)) then -- 除跳跃落地阶段外外，其它状态无法跳跃
        return false
    end

    if not (self._proxy:CheckCanCastSkill(self._uuid) and self._proxy:CheckNpcCurActionIsDone(self._uuid)) then --技能状态时需要在技能完成时跳
        return false
    end
    -- Select Do What
    local isHasMoveInput = self._proxy:HasMoveInput()
    -- Do Jump
    if isHasMoveInput then
        self._proxy:Jump(self._uuid, true)
    else
        self._proxy:Jump(self._uuid, false)
    end
end

---跳跃武器显隐藏初始化
function XHaru2CharBase:JumpWeaponHidShowCheckInit()
    self.lastActionIsJump = false --上一个状态是否是跳跃
end

---跳跃控制武器显隐
function XHaru2CharBase:JumpWeaponHidShowCheck()
    local isJumping = self._proxy:CheckNpcAction(self._uuid, ENpcAction.Jump) --当前是否在跳跃中
    if self.lastActionIsJump and (not isJumping) then
        self:OnExitJumpWeaponShow()
    end

    if (not self.lastActionIsJump) and isJumping then
        self:OnEnterJumpWeaponHide()
    end
    self.lastActionIsJump = isJumping
end

---进入跳跃隐藏武器
function XHaru2CharBase:OnEnterJumpWeaponHide()

end

---退出跳跃隐藏武器
function XHaru2CharBase:OnExitJumpWeaponShow()

end

---处理跳跃转向速度(copy自空花角色)
function XHaru2CharBase:ProcessHandleJumpTurnSpeed()
    -- Check Can Do
    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Jump) then -- 不是跳跃状态不设置速度
        return
    end
    -- Select & Do
    if self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpUp) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_IdleJumpUp)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpOnAir) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_IdleJumpOnAir)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpUpToDown) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_IdleJumpUpToDown)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpDown) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_IdleJumpDown)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpDownLoop) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_IdleJumpDownLoop)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpUp) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_MoveJumpUp)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpOnAir) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_MoveJumpOnAir)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpUpToDown) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_MoveJumpUpToDown)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpDown) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_MoveJumpDown)
    elseif self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpDownLoop) then
        self._proxy:SetNpcJumpLookAtSpeed(self._uuid, self._jumpTurnSpeed_MoveJumpDownLoop)
    end
end

--endregion

--region 完美闪避

function XHaru2CharBase:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    FightBase.OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    self:CheckDodgeEnergyAddBanRecover();
end

function XHaru2CharBase:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if (SourceUUID ~= self._uuid) then
        return
    end
    if (Type == 1) then
        if not self._DodgeIsNotCd then
            return
        end

        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510701, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510702, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510703, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10510705, 1)

        self._DodgeIsNotCd = false

        self._proxy:AddTimerTask(1, function()
            self._DodgeIsNotCd = true
        end)
    end
end

-- 子弹黑名单只影响强化闪避的额外奖励与表现，不会取消玩家本次普通闪避。
function XHaru2CharBase:IsHaru2SeverDodgeIgnoredMissile(MissileTemplateId)
    return XHaru2CharBase.Haru2SeverDodgeIgnoredMissileIds[MissileTemplateId] == true
end

function XHaru2CharBase:HandleHaru2SeverDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    if SourceUUID ~= self._uuid then
        return false
    end
    if Type ~= 1 then
        return false
    end
    if self:IsHaru2SeverDodgeIgnoredMissile(MissileTemplateId) then
        return false
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009044, 0, 0, 0) --额外无敌1.5s
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009045, 0, 0, 0) --闪避特效
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009046, 0, 0, 0) --场景压暗
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009047, 0, 0, 0) --闪避反击标记
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009219, 0, 0, 0) --闪避停顿
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009252, 0, 0, 0) --镜头旋转
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009526, 0, 0, 2) --红球数量+2
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009527, 0, 0, 2) --蓝球数量+2
    self._proxy:ApplyMagic(self._uuid, self._uuid, 7009754, 2, 0, 1) --PT能量+20

    local heightDiff, distance = nil, nil
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    local targetPos = self._proxy:GetNpcPosition(AttackerUUID)
    local heightDiff = targetPos.y - selfPos.y
    local distance = self._proxy:GetNpcDistance(self._uuid, AttackerUUID, true)

    -- 注意：先判 nil，再 math.abs，否则 heightDiff 为 nil 会报错
    if heightDiff == nil or distance == nil then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009254, 0, 0, 0) --远距离镜头偏移
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009253, 0, 0, 0) --闪避FOV拉大
    elseif math.abs(heightDiff) <= 2 and distance <= 10 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009251, 0, 0, 0) --镜头偏移
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009253, 0, 0, 0) --闪避FOV拉大
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7009254, 0, 0, 0) --远距离镜头偏移
    end
    self._proxy:ApplyMagic(self._uuid, AttackerUUID, 7009219, 0, 0, 0)

    return true
end

--PTUI关闭控制
function XHaru2CharBase:PTUIcontrol(IsOn)
    if IsOn == true then
        IsOn = 1
    elseif IsOn == false then
        IsOn = 3
    end
    local ownerNpcUuid = self._uuid
    if ownerNpcUuid == 0 then
        return
    end
    self._proxy:SetNpcUiState(EFightUiType.Haru2Joystick, ownerNpcUuid, IsOn)  --摇杆
    self._proxy:SetNpcUiState(EFightUiType.Haru2Control, ownerNpcUuid, IsOn)   --右侧面板
    self._proxy:SetNpcUiState(EFightUiType.Haru2Energy, ownerNpcUuid, IsOn)    --能量条
    self._proxy:SetNpcUiState(EFightUiType.Haru2HpBar, ownerNpcUuid, IsOn)     --血条
    self._proxy:SetNpcUiState(EFightUiType.Haru2Portrait, ownerNpcUuid, IsOn)  --头像
    self._proxy:SetNpcUiState(EFightUiType.Haru2PTPanel, ownerNpcUuid, IsOn)   --PT按钮
    self._proxy:SetNpcUiState(EFightUiType.Haru2ComboRate, ownerNpcUuid, IsOn) --评分按钮
end

function XHaru2CharBase:CheckDodgeEnergyAddBanRecover()
    if self._DodgeCheck == true and self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.DodgeEnergy) == 0 then
        --XLog.Warning("闪避为0时禁用")
        self._DodgeCheck = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._BanDodgeRecoverBuff, 1)
    elseif self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.DodgeEnergy) > 0 then
        self._DodgeCheck = true
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._BanDodgeRecoverBuff, 0)
    end
end

--endregion

--region 手动锁定

---@desc 锁定键短按松手时设置或切换硬锁；长按达到0.3秒取消软锁和硬锁，松手不再切换。
---@return void
function XHaru2CharBase:HardLockInput()
    -- AI队友不消费当前玩家的锁定键；角色自己的AI选敌不受此入口影响。
    local proxy = self._proxy
    if not IsClient or self._uuid ~= proxy:GetLocalPlayerNpcId() or not self:CanRunPlayerInput() or proxy:IsNpcDead(self._uuid) then
        self._focusInputPending = false
        self._focusLongPressDone = false
        return
    end

    -- 输入禁用可能补发Up，只清理本次按压，不把它当作玩家短按。
    local fight = proxy.Level.Fight
    if not fight.ShouldUpdateLevel or not fight.InputManager:CheckOperationEnabled(self._focusOperationKey) then
        self._focusInputPending = false
        self._focusLongPressDone = false
        return
    end

    -- 长按取消后可能收不到Up；新的Down允许直接开始下一次按压。
    if proxy:IsKeyDown(Focus) and (not self._focusInputPending or self._focusLongPressDone) then
        self._focusInputPending = true
        self._focusLongPressDone = false
    end
    if not self._focusInputPending then
        return
    end

    local isHold, holdTime = proxy:IsKeyHold(Focus)
    if not self._focusLongPressDone and isHold and holdTime >= LOCK_CANCEL_HOLD_TIME then
        self._focusLongPressDone = true
        if proxy:GetCurLockTargetType() ~= ELockTargetType.ForceLock then
            proxy:CancelHardLockTarget(self._uuid)
            proxy:CancelSoftLockTarget(self._uuid)
        end
    end

    if not proxy:IsKeyUp(Focus) then
        -- 输入被更高优先级Context接管或松手丢失时，丢弃未完成按压。
        if not isHold then
            self._focusInputPending = false
            self._focusLongPressDone = false
        end
        return
    end

    local longPressDone = self._focusLongPressDone
    self._focusInputPending = false
    self._focusLongPressDone = false
    if longPressDone then
        return
    end

    local lockType = proxy:GetCurLockTargetType()
    if lockType == ELockTargetType.ForceLock then
        return
    elseif lockType == ELockTargetType.SoftLock then
        local targetUID = proxy:GetLockTarget()
        if targetUID ~= 0 then
            proxy:SetHardLock(self._uuid, targetUID)
        end
    else
        proxy:SetHardLockBySearch(self._uuid)
    end

    local _, targetNpcUUID = proxy:GetLockTarget()
    if targetNpcUUID ~= 0 then
        proxy:SetNpcFocusTarget(self._uuid, targetNpcUUID)
    end
end

--endregion

--region 工具接口

---尝试获取公共Npc，有可能为nil
function XHaru2CharBase:TryGetPublicNpc()
    if self._publicNpc ~= nil and self._proxy:CheckNpc(self._publicNpc) then
        return self._publicNpc
    end

    for i, npc in ipairs(self._proxy:GetNpcList()) do
        if self._proxy:CheckBuffByKind(self._uuid, self._publicNpcMarkBuff) then
            self._publicNpc = npc
            break
        end
    end

    return self._publicNpc
end

---@param uiState int UI状态：1显示，3未启用
function XHaru2CharBase:ApplySkillExUIState(uiState)
    -- 保留当前操控角色缓存给其他角色逻辑使用，但不再用它作为公共UI的控制者
    local localNpc = self._proxy:GetLocalPlayerNpcId()
    if localNpc ~= 0 then
        self._localNpc = localNpc
    end

    -- 公共UI按发起控制的角色UUID独立记录，避免多个角色互相提前释放Npc来源状态
    local ownerNpcUuid = self._uuid
    if ownerNpcUuid == 0 then
        return
    end

    -- 整层显隐：SetNpcUiState以当前角色为控制者，直接开关整个UI面板的根节点，
    -- 不依赖UI是否绑定Npc；任一角色仍要求屏蔽时，公共UI都不会被其他角色提前打开。
    -- 目标血条(Haru2TargetInfo)的Boss节点挂在面板根节点下，会随父层级一起隐藏。
    self._proxy:SetNpcUiState(EFightUiType.Haru2Joystick, ownerNpcUuid, uiState)   --摇杆
    self._proxy:SetNpcUiState(EFightUiType.Haru2Control, ownerNpcUuid, uiState)    --右侧面板
    self._proxy:SetNpcUiState(EFightUiType.Haru2Energy, ownerNpcUuid, uiState)     --能量条
    self._proxy:SetNpcUiState(EFightUiType.Haru2HpBar, ownerNpcUuid, uiState)      --血条
    self._proxy:SetNpcUiState(EFightUiType.Haru2Portrait, ownerNpcUuid, uiState)   --头像
    self._proxy:SetNpcUiState(EFightUiType.Haru2PTPanel, ownerNpcUuid, uiState)    --PT按钮
    self._proxy:SetNpcUiState(EFightUiType.Haru2TargetInfo, ownerNpcUuid, uiState) --目标血条
    self._proxy:SetNpcUiState(EFightUiType.Haru2LockTarget, ownerNpcUuid, uiState) --锁定框和韧性条
    self._proxy:SetNpcUiState(EFightUiType.Haru2ComboRate, ownerNpcUuid, uiState)  --PT评分

    -- 输入仍按角色自身隔离，释放UI控制权时只恢复该角色的操作状态
    local operationEnabled = uiState ~= 3
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Attack, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball1, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball2, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball3, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Ball4, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Focus, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Jump, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Move, ownerNpcUuid, operationEnabled)
    self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.ExSkill, ownerNpcUuid, operationEnabled)
end

---@param hideOrNot boolean true隐藏 false显示
function XHaru2CharBase:ControlSkillExUI(hideOrNot)
    -- 非当前角色不能申请屏蔽，但必须允许释放自己此前持有的控制权
    if hideOrNot and self._uuid ~= self._proxy:GetCurChar() then
        return
    end

    -- 角色脚本可能每帧重申状态，相同状态无需重复写入所有UI和输入开关
    if self._skillExUIHidden == hideOrNot then
        return
    end

    self._skillExUIHidden = hideOrNot --当前是否处于技能屏蔽UI状态
    self:ApplySkillExUIState(hideOrNot and 3 or 1)
end

---@desc 找目标并设置软锁
function XHaru2CharBase:TrySetSkillTarget()
    local targetId, targetNpcId = self._proxy:GetLockTarget()
    if targetId ~= 0 and targetNpcId ~= 0 then
        return
    end
    local searchTargetId = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    if searchTargetId == 0 then
        return
    end
    self._proxy:SetSoftLock(self._uuid, searchTargetId)
end

--endregion

--region PT

---PT状态发生变化
---@param PlayerUUID number 玩家UUID
---@param PrevState EHaru2PTState 变化前状态
---@param NextState EHaru2PTState 变化后状态
function XHaru2CharBase:OnPowerTimeStateChanged(PlayerUUID, PrevState, NextState)
    FightBase.OnPowerTimeStateChanged(self, PlayerUUID, PrevState, NextState)
end

--endregion


--region PT评分

---@desc pt评分值变化
---@param value int
---@param deltaValue int
function XHaru2CharBase:OnPtRateValueChanged(playerUUID, value, level, levelMin, levelMax, delta, dropPending, showPanel,
                                             settlementCompleted)
    FightBase.OnPtRateValueChanged(self, playerUUID, value, level, levelMin, levelMax, delta, dropPending, showPanel,
        settlementCompleted)
    --[[
    if deltaValue > 0 then
        print(string.format("[Haru2PtRateValueDebug]:PtValue Added!current value=%s, delta value=%d", value, deltaValue))
    else
        print(string.format("[Haru2PtRateValueDebug]:PtValue reduced!current value=%s, delta value=%d", value, deltaValue))
    end
    ]] --
end

---@desc pt评分状态变化
---@param oldLevel int
---@param newLevel int
---@param isTimeOutDrop boolean
function XHaru2CharBase:Haru2OnPTRankChangeAfter(oldRank, newState)
    FightBase.Haru2OnPTRankChangeAfter(self, oldRank, newState)
    --print(string.format("[Haru2PtRateLevelDebug]:OldLevel=%s, NewLevel=%d", oldRank, newState))
end

--endregion

---按角色输入切换冲刺，移动阈值与 3005 保持一致。
---@return nil
function XHaru2CharBase:ProcessSwitchSprint()
    local proxy = self._proxy
    local npcId = self._uuid
    if not IsClient or npcId ~= proxy:GetLocalPlayerNpcId() or not self:CanRunPlayerInput() then
        return
    end
    if self._isInCombat or not proxy:IsKeyDown(SwitchSprint) then
        return
    end
    if proxy:CheckNpcOnAir(npcId) or proxy:CheckNpcAction(npcId, Jump) then
        return
    end

    local moveType = proxy:GetNpcMoveType(npcId)
    if moveType == Sprint then
        proxy:SetNpcMoveType(npcId, Run)
    elseif (moveType == Walk or moveType == Run) and proxy:GetMoveNormalizedDist() >= SPRINT_INPUT_THRESHOLD then
        proxy:SetNpcMoveType(npcId, Sprint)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number @ delta time
function XHaru2CharBase:Update(dt)
    if self._proxy:IsNpcBackState(self._uuid) then -- 在后台不触发逻辑
        self._focusInputPending = false
        self._focusLongPressDone = false
        return
    end
    self:JumpWeaponHidShowCheck()
    self:HardLockInput()                 --手动锁定
    self:CheckDodgeEnergyAddBanRecover() --检测闪避为0
    self:ProcessHandleJumpTurnSpeed()
    self:ProcessChangeJumpState()
    self:ProcessSwitchSprint()
end

---@desc 失去控制权时丢弃锁定键按压，避免重新获得控制后结算旧输入。
---@return void
function XHaru2CharBase:CancelControl()
    self._focusInputPending = false
    self._focusLongPressDone = false
    FightBase.CancelControl(self)
end

---@desc 回收时清理锁定键按压，并由父类注销Lua事件；子类须保留Base.Terminate调用。
---@return void
function XHaru2CharBase:Terminate()
    self._focusInputPending = false
    self._focusLongPressDone = false
    FightBase.Terminate(self)
end

return XHaru2CharBase
