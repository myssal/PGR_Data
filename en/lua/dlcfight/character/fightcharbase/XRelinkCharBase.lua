--v2
local base = require("Common/XFightBase")
---Relink角色底层
---@class XRelinkCharBase : XFightBase
---@field _followController XNpcFollowController 跟随组件
---@field _localNpc number 当前本地操控角色UUID，在初始化和换人完成时刷新。
---@field _isMiddleMouseCursorShown boolean 是否由本角色中键临时显示鼠标；松手、换人和脚本结束时成对释放。
---@field _isFullChainUiHidden boolean 是否由连携特写隐藏 UI；仅释放本次特写设置的隐藏。
---@field _Wrestle2QteTime number 角力奖励QTE延迟时间，允许子类覆盖。
---@field _wrestle2UiRestored boolean 本次角力是否已恢复普通操作UI。
---@field _wrestle2UiHidden boolean 是否由本次角力隐藏普通操作UI。
---@field _wrestle2Interrupted boolean 本次角力是否因控制权变更而中断。
---@field _wrestle2RecoverPending boolean 初始化后是否等待玩法快照就绪再恢复。
---@field _wrestle2QteTimerId number|false 待发送的角力奖励QTE定时器ID；false表示已失效。
local XRelinkCharBase = XClass(base, "XRelinkCharBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local EFightCVAction = require("Enum/XFightCVAction")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient
local Focus = ENpcOperationKey.Focus
local GetMouseButton = IsClient and CS.UnityEngine.Input.GetMouseButton

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MIDDLE_MOUSE_BUTTON = 2 -- Unity 鼠标中键编号。
local FullChainSceneRenderCloseMagic = 1200018
local FullChainSceneRenderHideBuffKind = 1200018
local FullChainFinalSkillActionId = 1200001
local FullChainFinalSkillScreenEffectMagic = 1200021
local FullChainFinalSkillTargetCameraMagic = 12000110
local FullChainFinalSkillTargetEffectMagic = 1200023
local FullChainTheEndBeginsEventName = "FullChainTheEndBegins"
local FullChainMirrorBreakEventName = "FullChainMirrorBreak"
local FullChainInHyperComputeState = 3
local RelinkDodgeEffect2Magic = 10510708
local RelinkBeHitScreenEffectMagic = 1000532
local RelinkLowLifeScreenEffectMagic = 1000533
local RelinkLowLifePercentThreshold = 30
local RelinkReviveMultiParticleMagic = 1000536
local RelinkReviveWaitingMagic = 1000537
local RelinkReviveCompleteMagic = 1000538
local RelinkReviveMultiShaderMagic = 1000539
local RelinkReviveSingleSpeedUpMagic = 1000540
local PoiseBreakActionType = 9
local GenericQTEEffectMagic = 1200010
local LocalCounterProtectionMagic = { Light = 1000547, Heavy = 1000548, DamageReduction = 1000530 }
local LimitSkillActionType = 60 --[极限技消耗下沉] Action表SkillType自定义值：极限技
local WRESTLE2_UI_SYNC_KEY = 1000550
local TankRoleBuffKind = 1000487 -- T位职能标记buff
local TankCounterInvincibleBuffId = 1000550 -- T位重弹刀/精准格挡确认成功奖励：5s无敌buff（时长表侧控制；与上行WRESTLE2_UI_SYNC_KEY同号不同空间：那是NPC黑板key，这是buff ID）
local TankCounterInvincibleEffectMagic = 1000551 -- T位弹刀无敌特效表现magic
local RelinkPerfectDodgeEnergyMagic = 1000549 -- 完美闪避返还50点闪避能量

---@param isGainControl boolean
function XRelinkCharBase:ScriptInit(isGainControl)
    self._isMiddleMouseCursorShown = false
    self:RegisterKeyboard()   --注册按键映射
    self:InitHandleJumpTurnSpeedParams()  --初始化跳跃相关逻辑
    ---- 这其实是每个Npc都在调用Camera的全局开关, 行为树版本也一样，待v0.3或v0.4版本优化
    --self._proxy:SetCameraIgnoreHeightLerpOnAir(false)
    self._DodgeIsNotCd = true
    self:JumpWeaponHidShowCheckInit()
    --- 弹刀无敌通用buff id
    self._counterImmortalMagicId = 1000479
    --- 轻弹刀50霸体buff id
    self._lightCounterSuperArmorBuffId = 1000529
    --- 轻弹刀减伤buff id
    self._lightCounterDamageReduceBuffId = 1000530
    --- 蓝弹刀减伤buff id
    self._blueCounterDamageReduceBuffId = 1000531
    self:RebootCheckInit()--复活初始化
    --- 闪避能量禁止恢复buff
    self._BanDodgeRecoverBuff = 1000515
    --- 闪避能量Check开关
    self._DodgeCheck = true
    --- 只补默认延迟，保留子类设置的角力QTE时机。
    if self._Wrestle2QteTime == nil then
        self._Wrestle2QteTime = 1
    end
    self:CancelWrestle2QteTimer()
    self._wrestle2UiRestored = false
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY)
    local hasWrestleUiState, wrestleUiHidden = self._proxy:TryGetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY)
    self._wrestle2UiHidden = self._wrestle2UiHidden == true or hasWrestleUiState and wrestleUiHidden
    self._wrestle2Interrupted = isGainControl and self._wrestle2UiHidden
    self._wrestle2RecoverPending = true
    --初始化团队极限技使用次数
    -- self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid,1)

    -- 属性记录
    self._attribRecordInterval = 0.5
    self._attribRecordTimer = 0
    self._curLifeRatio = 0

    -- 初始化CV
    self:InitCV()

    -- 公共Npc
    self._publicNpc = nil
    self._publicNpcMarkBuff = 1000510

    -- 快速讯息CD值初始化
    self._quickMessageInitTime = 0
    self._quickMessageCD = 0

    self:RefreshLocalPlayerNpc()

    if self._isFullChainUiHidden == nil then
        self._isFullChainUiHidden = false
    end
    if self._isFullChainSceneHiddenBySelf == nil then
        self._isFullChainSceneHiddenBySelf = false
    end
    self:SyncFullChainSceneRendering()
    self:UpdateLowLifeScreenEffect()

end
--定义UI开关
local UIControl = {
    On = 100,                               --全开
    Off = 10                                --全关
}

---刷新本地操控角色UUID，并补齐当前角色的FullChain事件监听。
function XRelinkCharBase:RefreshLocalPlayerNpc()
    -- 换人事件也会通知其他角色脚本，始终查询本端当前角色，不直接使用事件里的登场UUID。
    self._localNpc = self._proxy:GetLocalPlayerNpcId()
    if self._uuid ~= self._localNpc then
        self:ReleaseMiddleMouseCursor()
    end

    if self._uuid == self._localNpc then
        if self._fullChainRegisteredKeyframeEventByBase == nil then
            self._fullChainRegisteredKeyframeEventByBase =
                self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
        else
            self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
        end

        if self._fullChainRegisteredExitActionEventByBase == nil then
            self._fullChainRegisteredExitActionEventByBase = self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
        else
            self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
        end
    end
end

---@param dt number @ delta time 
function XRelinkCharBase:Update(dt)
    -- 首次Update已晚于玩法全量快照应用，不能在ScriptInit里把尚未恢复的流程当作None。
    if self._wrestle2RecoverPending then
        self._wrestle2RecoverPending = false
        self:RecoverWrestle2Control(false)
    end
    if self._proxy:IsNpcBackState(self._uuid) then -- 在后台不触发逻辑
        return
    end
    -- 鼠标检测只由本机当前主控角色执行。
    if IsClient and self._uuid == self._localNpc then
        self:UpdateMiddleMouseCursor()
    end
    self:JumpWeaponHidShowCheck()
    self:CheckDodgeEnergyAddBanRecover() --检测闪避为0
    self:ProcessChangeMoveState()
    self:ProcessResetSprintMoveTypeOnJump()
    self:ProcessHandleJumpTurnSpeed()
    self:ProcessChangeJumpState()
    --self:RebootCheckUpdate()
    self:UpdateRecordAttribute(dt)
    self:UpdateCV(dt)
end

---@param eventType number
---@param eventArgs userdata
function XRelinkCharBase:HandleEvent(eventType, eventArgs) --事件中转站
    if eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent
        and eventArgs.LauncherUUID ~= self._uuid then
        if eventArgs.SkillActionId == FullChainFinalSkillActionId then
            if eventArgs.EventName == FullChainTheEndBeginsEventName then
                self:TryPlayFullChainFinalSkillTargetEffects()
            elseif eventArgs.EventName == FullChainMirrorBreakEventName then
                self:TrySetFullChainSceneHidden(false)
            end
        end

        if self._fullChainRegisteredKeyframeEventByBase then
            return
        end
    end

    if eventType == EWorldEvent.NpcExitAction and eventArgs.LauncherId ~= self._uuid then
        if eventArgs.SkillActionId == FullChainFinalSkillActionId then
            self:TrySetFullChainSceneHidden(false)
        end

        if self._fullChainRegisteredExitActionEventByBase then
            return
        end
    end

    base.HandleEvent(self, eventType, eventArgs)
    if eventType == EWorldEvent.FullChainStageEnd and eventArgs.IsForceEnd then
        -- 强制结束没有正常的放技能回调，主动释放特写 UI 与领域场景隐藏。
        if self._isFullChainUiHidden then
            self:ControlFullChainUI(UIControl.On)
        end
        self:TrySetFullChainSceneHidden(false)
    elseif eventType == EWorldEvent.EnterFullChainHyperCompute
        or eventType == EWorldEvent.FullChainHyperComputeEnd and not eventArgs.IsForceEnd then
        self:TrySetFullChainSceneHidden(true)
    end
    if eventType == EWorldEvent.NpcCastActionByInputActionBefore then
        -- XLog.Warning("InputNPC:" ..eventArgs.LauncherId)
        self:OnNpcCastActionByInputActionBeforeEvent(eventArgs)
    end
    if eventType == EWorldEvent.LockTargetChanged then --锁定变更事件
        self:OnLockTargetChanged(eventArgs.CurTargetUID,eventArgs.LastTargetUID,eventArgs.LockTargetType)
    end
    if eventType == EWorldEvent.EnterLevel then --进入关卡事件，设置相机。
        self._proxy:SetCameraIgnoreHeightLerpOnAir(false)
    end
end

---跳跃武器显隐藏初始化
function XRelinkCharBase:JumpWeaponHidShowCheckInit()
    self.lastActionIsJump = false --上一个状态是否是跳跃
end

---跳跃控制武器显隐
function XRelinkCharBase:JumpWeaponHidShowCheck()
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
function XRelinkCharBase:OnEnterJumpWeaponHide()

end

---退出跳跃隐藏武器
function XRelinkCharBase:OnExitJumpWeaponShow()

end

--region 复活系统
---复活检查初始化
function XRelinkCharBase:RebootCheckInit()
    self.rebootCount = 1 --第几次复活
    self.lastDead = false --默认存活
    self._isWaitingReboot = false
    self._rebootRescuers = {}
end

---复活系统Update检查
function XRelinkCharBase:RebootCheckUpdate()
    
    local isDead = self._proxy:IsNpcDead(self._uuid)
    
    if self.lastDead and (not isDead) then
        self.lastDead = false
        if self.rebootCount< 3 then --小于3次才处理
            if self.rebootCount == 1 then
                self._proxy:ApplyMagic(self._uuid,self._uuid,1000482,1)--下次复活值加1500
                self.rebootCount = 2
            elseif self.rebootCount == 2  then
                self._proxy:ApplyMagic(self._uuid,self._uuid,1000483,1)--下次复活值加3000
                self.rebootCount = 3
            end
        end
    end

    if (not self.lastDead) and isDead then
        self.lastDead = true
    end
    
end
--endregion

---@return nil
function XRelinkCharBase:Terminate()
    self:ReleaseMiddleMouseCursor()
    -- 代理进入Terminate前已清理全部定时器，此处只释放本脚本持有的状态。
    self._wrestle2QteTimerId = false
    self._wrestle2UiRestored = false
    self._wrestle2UiHidden = false
    self._wrestle2RecoverPending = false
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.ReviveValue)
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.Life)
    base.Terminate(self)
    self._isFullChainUiHidden = false
    self:SetFullChainSceneHiddenBySelf(false)
    self._proxy:RemoveBuff(self._uuid, RelinkLowLifeScreenEffectMagic)
end

---@return nil
function XRelinkCharBase:CancelControl()
    self:ReleaseMiddleMouseCursor()
    -- 代理在CancelControl返回后统一清理定时器，先让旧回调失效。
    self._wrestle2QteTimerId = false
    self._wrestle2UiRestored = false
    self._wrestle2Interrupted = true
    self._wrestle2RecoverPending = false
    if XMain.IsClient and self._wrestle2UiHidden and self._uuid == self._proxy:GetLocalPlayerNpcId() then
        self:ControlWrestleUI(UIControl.On)
        self._wrestle2UiHidden = false
        self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY, false)
        self._proxy:Wrestle2SetCounterQteButton(false, false)
    end
    base.CancelControl(self)
    self._proxy:UnregisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.Life)
    self:SetFullChainSceneHiddenBySelf(false)
    self._proxy:RemoveBuff(self._uuid, RelinkLowLifeScreenEffectMagic)
end

--region Keyboard 按键映射
function XRelinkCharBase:RegisterKeyboard()  --按键注册
    -- XLog.Warning("----------准备注册按键映射----------")
    -- XLog.Warning("----------注册按键映射完成----------")
end
--endregion

--region AttackTarget 索敌

--endregion

--region ChangeMoveState 空花角色移动状态逻辑
function XRelinkCharBase:ProcessChangeMoveState()
    -- Try Do = Check Can Do + Select Do What
    local isChange, nextMoveType = self:TryDoChangeMoveState()
    -- Do
    if not isChange then
        return
    end
    self._proxy:SetNpcMoveType(self._uuid, nextMoveType)
end
---决策将要切换的移动状态
---@return boolean,number isChange, ENpcMoveType
function XRelinkCharBase:TryDoChangeMoveState()

    -- Select Do What
    local curMoveType = self._proxy:GetNpcMoveType(self._uuid)      -- Npc当前移动状态
    local nextMoveType = curMoveType                                -- Npc将要切换的移动状态
    local moveNormalizedDist = self._proxy:GetMoveNormalizedDist()  -- 摇杆用力量化长度
    local normalizedWalk2Run = 0.4                                  -- 慢走阈值
    local normalizedRun2Sprint = 1                                  -- 疾跑阈值


    if curMoveType == ENpcMoveType.Walk then
        if moveNormalizedDist >= normalizedWalk2Run and moveNormalizedDist <= normalizedRun2Sprint then                  -- 摇杆大于慢走阈值则切换为普通跑
            nextMoveType = ENpcMoveType.Run
        end
    elseif curMoveType == ENpcMoveType.Run then
        if moveNormalizedDist > 0 and moveNormalizedDist <= normalizedWalk2Run then                                     -- 摇杆小于慢走阈值且不为0则切换为慢走
            nextMoveType = ENpcMoveType.Walk
        end
    elseif curMoveType == ENpcMoveType.Sprint then
        if moveNormalizedDist == 0 then                                                                                 -- 停止输入切换到普通跑
            nextMoveType = ENpcMoveType.Run
        elseif moveNormalizedDist <= normalizedWalk2Run and moveNormalizedDist > normalizedWalk2Run then                -- 摇杆小于慢走阈值且不为0则切换为慢走
            nextMoveType = ENpcMoveType.Walk
        elseif self._proxy:IsKeyDown(ENpcOperationKey.SwitchWalk) then                                                  -- 点击了慢走切换按键则切换为慢走
            nextMoveType = ENpcMoveType.Walk
        elseif self._proxy:IsKeyDown(ENpcOperationKey.SwitchSprint) then                                                -- 点击了疾跑切换则切换为普通跑
            nextMoveType = ENpcMoveType.Run
        end
    end
    return curMoveType ~= nextMoveType, nextMoveType
end
--endregion

--region HandleJumpTurnSpeed 空花角色处理跳跃转向速度
function XRelinkCharBase:InitHandleJumpTurnSpeedParams()
    self._proxy:SetNpcJumpLookAtSpeed(self._uuid, 0)--初始甚至成0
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

function XRelinkCharBase:ProcessHandleJumpTurnSpeed()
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

--region ChangeJumpMoveState 空花角色空中根据输入重置冲刺移动状态
function XRelinkCharBase:ProcessResetSprintMoveTypeOnJump()
    -- Check Can Do
    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Jump) then -- 角色不在跳跃不重置
        return false
    end

    if not (self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.None) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpToStand) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpToStand)) then    -- 除跳跃落地阶段外外，其它状态无法跳跃
        return false
    end

    -- Select Do What
    local curMoveType = self._proxy:GetNpcMoveType(self._uuid)          -- Npc当前移动状态
    local moveNormalizedDist = self._proxy:GetMoveNormalizedDist()      -- 摇杆用力量化长度
    local normalizedRun2Sprint = 1                                      -- 疾跑阈值

    if curMoveType == ENpcMoveType.Sprint and moveNormalizedDist < normalizedRun2Sprint then
        self._proxy:SetNpcMoveType(self._uuid, ENpcMoveType.Run)
    end
end
--endregion

--region ChangeJumpState 空花角色跳跃状态逻辑
function XRelinkCharBase:ProcessChangeJumpState()
    -- Check Can Do
    if not self._proxy:IsKeyDown(ENpcOperationKey.Jump) then                                -- 没有按键也不跳 (低频条件可优先判断)
        return false
    end
    if self._proxy:CheckNpcOnAir(self._uuid) then                                           -- 空中没有二段跳
        return false
    end
    if not (self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.None) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.IdleJumpToStand) or
            self._proxy:CheckNpcJumpState(self._uuid, ENpcJumpState.MoveJumpToStand)) then    -- 除跳跃落地阶段外外，其它状态无法跳跃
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
--endregion

--region 属性记录
function XRelinkCharBase:UpdateLowLifeScreenEffect()
    -- 对应红血条绑定：按 float 计算并使用 Math.Round 的取偶规则，百分比 < 30 时维持残血屏幕Buff。
    local shouldShow = false
    if not self._proxy:IsNpcBackState(self._uuid) then
        local currentLife = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life)
        local maxLife = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
        local percent = 0
        if maxLife ~= 0 then
            -- Lua number 是 double；逐步转回 float，避免 29.5% 附近与UI的实际判定不同。
            currentLife, maxLife = string.unpack("ff", string.pack("ff", currentLife, maxLife))
            local ratio = string.unpack("f", string.pack("f", currentLife / maxLife))
            percent = string.unpack("f", string.pack("f", ratio * 100))
        end

        local roundedPercent = math.floor(percent)
        local fraction = percent - roundedPercent
        if fraction > 0.5 or (fraction == 0.5 and roundedPercent % 2 ~= 0) then
            roundedPercent = roundedPercent + 1
        end
        shouldShow = roundedPercent < RelinkLowLifePercentThreshold
    end

    local hasBuff = self._proxy:CheckBuffByKind(self._uuid, RelinkLowLifeScreenEffectMagic)
    if shouldShow and not hasBuff then
        self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkLowLifeScreenEffectMagic, 1)
    elseif not shouldShow and hasBuff then
        -- 回血退出红血条或角色进入后台时结束持续特效，避免残留。
        self._proxy:RemoveBuff(self._uuid, RelinkLowLifeScreenEffectMagic)
    end
end

function XRelinkCharBase:UpdateRecordAttribute(dt)
    -- 计时器确保不会频繁记录
    if self._attribRecordTimer <= 0 then
        self._attribRecordTimer = self._attribRecordInterval

        -- 记录属性
        self._curLifeRatio = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life) / self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    end

    -- 更新计时器
    self._attribRecordTimer = self._attribRecordTimer - dt
end
--endregion

--region CV相关
function XRelinkCharBase:InitCV()
    --- CV事件magic (CV事件是指，通过magic的同步特性通知在服务器运行的[关卡logic]脚本播放一些特定的互动语音)
    self._cvEventMagics = {
        PraiseCounterSuccess = 1000509,
        LowLifeWarning = 1000511
    }

    -- CV残血阈值
    --- 是否在残血状态下
    self._cvIsInLowLifeMode = false
    --- 残血的血量归一化阈值（必须0 - 1）
    self._cvLowLifeRatioThreshold = 0.5

    -- CV 救和被救相关
    --[[
        被救援逻辑：起身时，若有玩家参与了救助，且一定范围内存在其他玩家，则播放语音
        救援逻辑：在开始救助他人时，确保
            当前公共播音冷却不在CD（防俩倒地的人贴一起，救的时候连播两声）并且
            对被救助目标的独立冷却（防止对同一目标多次播放）不在CD的话,
            才能播放语音
    ]]
    --- 在倒地期间是否有玩家参与了救助
    self._cvHasBeenRescuedByOther = false
    --- 倒地起身时，检测该范围内是否存在玩家来决定是否需要播出语音
    self._cvRescuedByOtherSuccessCheckRadius = 15
    --- 自身救助其他倒地玩家时播出语音的公共冷却时间
    self._cvRescueOtherPlayerPublicCd = 5
    --- 自身救助其他倒地玩家时播出语音的公共冷却计时器
    self._cvRescueOtherPlayerCdPublicTimer = 0
    --- 自身救助其他倒地玩家时，对于每个角色播出语音的冷却时间
    self._cvRescueOtherPlayerForEachCd = 5
    --- 自身救助其他倒地玩家时，对于每个角色的救助冷却计时器
    --- @type table<int, float>
    self._cvRescueOtherPlayerForEachCdTimer = {}
end

function XRelinkCharBase:UpdateCV(dt)
    --region 残血CV更新逻辑
    local isLowLife = self._curLifeRatio <= self._cvLowLifeRatioThreshold
    if not self._cvIsInLowLifeMode and isLowLife then
        -- 由非残血进入残血状态
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.LowLifeWarning, 1)
    end
    self._cvIsInLowLifeMode = isLowLife
    --endregion

    --region 救助CV相关冷却更新
    -- 防止浮点数不精确问题，统一到 -1 时才停止更新计时器

    -- 公共救人CV冷却更新
    if self._cvRescueOtherPlayerCdPublicTimer >= -1 then
        self._cvRescueOtherPlayerCdPublicTimer = self._cvRescueOtherPlayerCdPublicTimer - dt
    end

    -- 对目标救人CV冷却更新
    for playerUUID, timer in pairs(self._cvRescueOtherPlayerForEachCdTimer) do
        if self._cvRescueOtherPlayerForEachCdTimer[playerUUID] >= -1 then
            XLog.Debug(string.format("目标%d救助冷却%.2f", playerUUID, self._cvRescueOtherPlayerForEachCdTimer[playerUUID]))
            self._cvRescueOtherPlayerForEachCdTimer[playerUUID] = self._cvRescueOtherPlayerForEachCdTimer[playerUUID] - dt
        end
    end
    --endregion
end
--endregion

--region EventCallBack 事件回调
function XRelinkCharBase:InitEventCallBackRegister()
    --按需求解除注释进行注册
    XLog.Warning("开始注册")

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)            -- OnNpcDamageEvent
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)      -- OnNpcBeHitBegin
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)         -- OnNpcCastActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)         -- OnNpcCastActionAfterEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionByInputActionBefore)         -- OnNpcCastActionByInputActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)               -- OnNpcDieEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)            -- OnNpcReviveEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)        -- OnNpcWaitReviveEvent
    --self._proxy:RegisterEvent(EWorldEvent.NpcLoadComplete)      -- OnNpcLoadCompleteEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)               --OnNpcDodge
    --self._proxy:RegisterEvent(EWorldEvent.Behavior2ScriptMsg)   -- OnBehavior2ScriptMsgEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)           -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)        -- OnNpcRemoveBuffEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileHit)           -- OnMissileHitEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileDead)          -- OnMissileDeadEvent
    --self._proxy:RegisterEvent(EWorldEvent.MissileCreate)        -- OnMissileCreateEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcWrestleReversal) --注册角力弹开事件
    self._proxy:RegisterEvent(EWorldEvent.NpcMultiParrySucceed)
    self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)      -- OnLockTargetChanged
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart)      --OnFullChainSkillStart
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillEnd)        --OnFullChainSkillEnd
    self._proxy:RegisterEvent(EWorldEvent.CastFullChainFinalSkill)        --OnCastFullChainFinalSkill
    self._proxy:RegisterEvent(EWorldEvent.CastTwoChainSkill)       --OnCastTwoChainSkill
    self._proxy:RegisterEvent(EWorldEvent.FullChainStageEnd)        --OnFullChainStageEnd
    self._proxy:RegisterEvent(EWorldEvent.FullChainShowStart) --OnFullChainShowStart
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcWrestleStart)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Result)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Start)          -- OnWrestle2Start
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2End)            -- OnWrestle2End
    self._proxy:RegisterEvent(EWorldEvent.MasterControllerChanged)
    self._proxy:RegisterEvent(EWorldEvent.NpcMultiParryStart)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCure)

    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeginRescue)
    self._proxy:RegisterEvent(EWorldEvent.OnNpcEndRescue)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.ReviveValue)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, ENpcAttrib.Life)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcCounterSuccess, self._uuid)  -- OnNpcCounterSuccess
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterSyncCounterSuccess, self._uuid) -- OnNpcAfterSyncCounterSuccess

    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)        --OnEnterLevel
    self._proxy:RegisterEvent(EWorldEvent.RelinkPlayerNpcReplaced) -- 替换API完成后刷新本地角色。
    self._proxy:RegisterEvent(EWorldEvent.SwitchChar) -- 普通换人完成后刷新本地角色。
end

---替换API成功后刷新本地角色，避免后续UI操作继续使用已销毁角色的UUID。
---@param controllerId number 被替换玩家的控制器ID
---@param oldNpcUUID number 已被替换的角色UUID
---@param newNpcUUID number 新角色UUID，0表示替换失败
---@param npcId number 新角色的NPC配置ID
function XRelinkCharBase:OnRelinkPlayerNpcReplaced(controllerId, oldNpcUUID, newNpcUUID, npcId)
    base.OnRelinkPlayerNpcReplaced(self, controllerId, oldNpcUUID, newNpcUUID, npcId)
    if newNpcUUID == 0 then
        return
    end

    self:RefreshLocalPlayerNpc()
end

---普通换人完成后刷新本地角色，后台角色脚本也更新同一份本地角色引用。
---@param outNpcUUID number 退场角色UUID
---@param inNpcUUID number 登场角色UUID
---@param keyId number 触发换人的操作键
---@param switchContext table 换人上下文，部分换人流程为空
function XRelinkCharBase:OnSwitchChar(outNpcUUID, inNpcUUID, keyId, switchContext)
    base.OnSwitchChar(self, outNpcUUID, inNpcUUID, keyId, switchContext)
    self:RefreshLocalPlayerNpc()
end

function XRelinkCharBase:HandleLuaEvent(eventType, eventArgs)
end

function XRelinkCharBase:OnNpcCastActionByInputActionBeforeEvent(args)
    local skillId = args.SkillId
    local launcher = args.LauncherUUID
    local contextId = args.ContextId

    if not launcher == self._uuid then
        return
    end
   --检查当前是否拥有锁定目标
    local locktaregetid,npcid = self._proxy:GetLockTarget()--转换新索敌目标为npcuuid
    if npcid == 0 and locktaregetid == 0 then
        return
    end
    local targetPos = self._proxy:GetSearchTargetPosition(locktaregetid) -- 获取技能目标位置
    --XLog.Warning("新索敌目标"..locktaregetid)
    self._proxy:SetCastSkillByInputActionBeforeValue(contextId, ESkillTargetType.Npc, npcid, targetPos,locktaregetid) --设置技能上下文
end

function XRelinkCharBase:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    self:CheckDodgeEnergyAddBanRecover();
    if launcherId ~= self._uuid then
        return
    end

    local actionType = self._proxy:GetActionType(skillId)
    if actionType == PoiseBreakActionType then
        -- 破韧动作起手时由释放者统一播放特效，不依赖角色帧事件。
        self._proxy:ApplyMagic(self._uuid, self._uuid, GenericQTEEffectMagic, 1)
    elseif actionType == LimitSkillActionType then
        -- 极限技起手消耗1次团队使用次数。
        local remainCount = self._proxy:GetTeamWorkSkillNpcRemainUseCount(self._uuid)
        if remainCount > 0 then
            self._proxy:SetTeamWorkSkillNpcRemainUseCount(self._uuid, remainCount - 1)
        end
    end
end

function XRelinkCharBase:OnNpcCastActionBeforeEvent(SkillId, LauncherId, TargetId, TargetSceneObjId, IsAbort)
    --[[--技能目标为自己，返回
    if TargetId == self._uuid then
        return
    end

    --技能目标为空，执行搜索
    if TargetId == 0 then
        --新索敌节点逻辑处理（新锁定包装了npc与部位，在锁定前无法分拆）
        local searchtarget = self._proxy:GetFirstSearchTarget(self._uuid,ENpcTargetType.Enemy) --新索敌获取权重最高目标，搜寻规则见表
        --搜索目标为空，返回
        if searchtarget == 0 then
            return
        end
        self._proxy:SetSoftLock(LauncherId,searchtarget) --直接使用新索敌获得目标设置为软锁目标，新索敌获得的id不可读，为组合生成内容
        local locktargetid, npcid = self._proxy:GetLockTarget()--转换新索敌目标为搜索目标id，npcuuid
        self._proxy:SetNpcFocusTarget(LauncherId, npcid)  --镜头锁定
    end
    if TargetId ~= 0 then
        local locktargetid,npcid = self._proxy:GetLockTarget()--转换新索敌目标为npcuuid
        self:CheckFocusTarget()
        if locktargetid == 0 then
            return
        end
    end]]
end

function XRelinkCharBase:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end

    -- 下面这段是怪物放狂暴技时，获得丽芙罩子，会弹出给丽芙点赞的快速讯息的逻辑
    -- 这个只是临时做法，可拓展性非常低
    -- 第一步先保证自己不是放罩子丽芙，且获得的是罩子的减伤buff
    local livBuffId = 105308003
    if casterNpcUUID ~= npcUUID and buffId == livBuffId then
        XLog.Debug("已获得丽芙的罩子BUFF")
        -- 第二步先判断下CD，因为丽芙的罩子是不停的给人加BUFF，不能重复触发
        local nowTime = self._proxy:GetFightTime()
        if nowTime > self._quickMessageInitTime + self._quickMessageCD then
            XLog.Debug("CD判断已通过")
            -- 第三步遍历所有角色，看看存不存在带狂暴技标记1000497 buff的单位
            local npcList = self._proxy:GetNpcList()      --获取NPC列表
            local BuffID = 1000497                                  --狂暴技buff
            for _, npc in ipairs(npcList) do
                if self._proxy:CheckBuffByKind(npc,BuffID) then
                    XLog.Debug("有人处于狂暴状态！！")
                    -- 到此已经全部判断完毕，最后再随机生一个夸夸讯息
                    -- 这代码写得太丑陋了，之后一定要把这个变成通用规则
                    local messageId = 6
                    self._proxy:ShowQuickMessage(messageId)
                    XLog.Debug("已发送")
                    self._quickMessageCD = 30
                    self._quickMessageInitTime = self._proxy:GetFightTime()
                    break
                end
            end
        end
    end

end

function XRelinkCharBase:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    -- 保留子类回调入口，破韧按钮资格由C#查询目标状态控制。
end

function XRelinkCharBase:OnNpcDodge(SourceUUID, AttackerUUID, Type, MissileTemplateId)
    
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
        self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkDodgeEffect2Magic, 1) -- 极限闪避通用特效2。
        self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkPerfectDodgeEnergyMagic, 1) -- 完美闪避返还50点闪避能量。

        self._DodgeIsNotCd = false

        self._proxy:AddTimerTask(  1,  function()
            self._DodgeIsNotCd = true
        end)
    end
end

function XRelinkCharBase:OnLockTargetChanged(CurTargetUID,LastTargetUID,LockTargetType) --监听锁定变更事件
    --[[
    local locktarget,_ = self._proxy:GetLockTarget()
    if locktarget == 0 then --无锁定时移除镜头维持逻辑
        self._proxy:RemoveNpcFocusTarget(self._uuid)
    end
    --]]
end

function XRelinkCharBase:CheckDodgeEnergyAddBanRecover()
    if self._DodgeCheck == true and self._proxy:GetNpcAttribValue(self._uuid,ENpcAttrib.DodgeEnergy) == 0 then
        --XLog.Warning("闪避为0时禁用")
        self._DodgeCheck = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._BanDodgeRecoverBuff, 1)
    elseif self._proxy:GetNpcAttribValue(self._uuid,ENpcAttrib.DodgeEnergy) > 0 then
        self._DodgeCheck = true
        self._proxy:RemoveBuffByKindAndCount(self._uuid,self._BanDodgeRecoverBuff,0)
    end
end

function XRelinkCharBase:CheckFocusTarget() --若当前有锁定，但是通过拖动镜头移除了镜头维持目标，重新设置
    local focustargetid = self._proxy:GetNpcFocusTarget(self._uuid)
    local _,locknpc = self._proxy:GetLockTarget()
    --XLog.Warning("确认镜头维持目标"..focustargetid)
    --XLog.Warning("确认"..locknpc)
    if focustargetid == 0 and locknpc ~= 0 then
        --XLog.Warning("重锁")
        self._proxy:SetNpcFocusTarget(self._uuid, locknpc)
    end
end

-- 被弹刀方确认成功后，再发放公共弹刀收益。
function XRelinkCharBase:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if self._uuid ~= counterNpcUUID then
        return
    end

    -- T位重弹刀/精准格挡确认成功：额外发5s无敌，与下方普通弹刀收益叠加。
    -- 双校验：角色侧反制弹 = Heavy/Block_Precise，怪物侧触发弹 = Sustain/Interrupt（白名单天然排除多人弹刀 MultiInteract）。
    if GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Heavy, EGameplayTag.Missile_Parry_Counter_Block_Precise })
            and GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain, EGameplayTag.Missile_Parry_Trigger_Interrupt })
            and self._proxy:CheckBuffByKind(self._uuid, TankRoleBuffKind) then
        self._proxy:AddBuff(self._uuid, TankCounterInvincibleBuffId)
        self._proxy:ApplyMagic(self._uuid, self._uuid, TankCounterInvincibleEffectMagic, 1) -- 无敌特效表现
    end

    XLog.Warning(string.format("[RelinkCounter] success uuid=%s trigger=%s counter=%s", tostring(self._uuid), tostring(triggerTag), tostring(counterTag)))
    local isHeavyCounter = GameplayTag.CSMatchAnyTag(counterTag, {
        EGameplayTag.Missile_Parry_Counter_Heavy,
        EGameplayTag.Missile_Parry_Counter_Block_Precise,
        EGameplayTag.Missile_Parry_Counter_Block_Normal,
    })
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, {EGameplayTag.Missile_Parry_Counter_Light})

    if GameplayTag.CSMatchAnyTag(triggerTag, {EGameplayTag.Missile_Parry_Trigger_MultiInteract}) then
        XLog.Warning("[RelinkCounter] multi parry branch")
        -- 多人弹刀后续单独迭代，先保留原有处理：只给无敌，不触发普通弹刀CV
        --self._proxy:ApplyMagic(self._uuid, self._uuid, self._counterImmortalMagicId, 1)
        if isHeavyCounter then 
            self._proxy:AddBuff(self._uuid, self._lightCounterSuperArmorBuffId)
            self._proxy:AddBuff(self._uuid, self._blueCounterDamageReduceBuffId)
        return
        end
    end

    if isLightCounter then
        XLog.Warning("[RelinkCounter] light counter branch")
        -- 轻弹刀成功后触发短时减伤和霸体
        self._proxy:AddBuff(self._uuid, self._lightCounterSuperArmorBuffId)
        self._proxy:AddBuff(self._uuid, self._lightCounterDamageReduceBuffId)
        return
    end

    if not isHeavyCounter then
        XLog.Warning("[RelinkCounter] skip non-heavy counter branch")
        return
    end

    XLog.Warning("[RelinkCounter] heavy counter branch")
    -- 重弹刀成功后触发现有普通弹刀收益
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._counterImmortalMagicId, 1)

    -- CV: 重弹刀成功，通知关卡找玩家夸一句
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._cvEventMagics.PraiseCounterSuccess, 1)
end

function XRelinkCharBase:OnNpcWrestleReversal(launcherNpcUUID, targetNpcUUID)
    if self._uuid ~= targetNpcUUID then
        -- XLog.Debug("角力的不是我")
        -- 完成角力后，其他玩家可以点快速讯息给角力者点赞
        local index = math.random(1, 3)
        local messageid = 8
        if index == 2 then
            messageid = 9
        elseif index == 3 then
            messageid = 10
        end
        -- 给个1.5秒的延迟，等演出结束后再发
        self._proxy:AddTimerTask(1.5, function()
        self._proxy:ShowQuickMessage(messageid)
    end)
        
        return
    end

end

function XRelinkCharBase:OnNpcMultiParrySucceed(launcherNpcUUID, targetNpcUUID)
    -- 完成多人弹刀后，所有玩家都可以点快速讯息，然后从3个中随机发一个
    local index = math.random(1, 3)
    local messageid = 8
    if index == 2 then
        messageid = 9
    elseif index == 3 then
        messageid = 10
    end
    self._proxy:ShowQuickMessage(messageid)
end

-- 本地弹刀成功先提供短时霸体/无敌，指定弹刀分支额外给减伤；持续时间由配置控制，反击仍等待同步确认。
function XRelinkCharBase:OnNpcCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    base.OnNpcCounterSuccess(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    if counterNpcUUID ~= self._uuid then
        return
    end
    -- 精准格挡优先给短时无敌，即使对方是多人弹刀也不降为霸体。
    if GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Block_Precise }) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.Heavy, 1)
        return
    end

    -- 多人弹刀时，普通格挡也给短时无敌；轻重弹刀统一给霸体并额外减伤。
    if GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_MultiInteract }) then
        if GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Block_Normal }) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.Heavy, 1)
        else
            self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.Light, 1)
            if GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light,
                EGameplayTag.Missile_Parry_Counter_Heavy }) then
                self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.DamageReduction, 1)
            end
        end
        return
    end

    -- 非多人弹刀时，强弹刀给短时无敌，轻弹刀给短时霸体并额外减伤。
    if GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Heavy }) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.Heavy, 1)
    elseif GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light }) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.Light, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, LocalCounterProtectionMagic.DamageReduction, 1)
    end
end

function XRelinkCharBase:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainStartNpcId)
    if curChainStartNpcId ~= self._uuid then
        return
    end

    if chainLevel > 1 then
        self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.ResponseFullChain, EAudioLuaFuncSyncType.ExcludeScriptController)
    end

    self:ControlUltUI(UIControl.Off)
end

function XRelinkCharBase:OnFullChainSkillEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainEndNpcId)
    if curChainEndNpcId ~= self._uuid then
        return
    end

    if chainLevel == 1 then
        self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.ActivateFullChain, EAudioLuaFuncSyncType.All)
    end

    if chainLevel == 2 then
        self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.NotifyFullChain, EAudioLuaFuncSyncType.All)
    end

    self:ControlUltUI(UIControl.On)
end

function XRelinkCharBase:OnFullChainShowStart(gameplayActive, chainNpcList, chainLevel)
    --XLog.Warning("进入表演")
    self:ControlFullChainUI(UIControl.Off)
end

function XRelinkCharBase:OnCastTwoChainSkill(chainLevel, chainNpcList)
    self:ControlFullChainUI(UIControl.On)
end

function XRelinkCharBase:OnCastFullChainFinalSkill(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel)
    self:ControlFullChainUI(UIControl.On)
    local isInChainList = false
    for i, player in ipairs(chainNpcList) do
        if player == self._uuid then
            isInChainList = true
            break
        end
    end

    if not isInChainList then
        return
    end

    -- 如果触发了fc,tc，则在3个预制message中随机选一个发，给队友点赞
    local index = math.random(1, 3)
    local messageid = 8
    if index == 2 then
        messageid = 9
    elseif index == 3 then
        messageid = 10
    end
    self._proxy:ShowQuickMessage(messageid)
end

function XRelinkCharBase:OnNpcWrestleStart(launcherNpcUUID, targetNpcUUID, succeed)
    if targetNpcUUID ~= self._uuid then
        return
    end
    --[已废弃-待review] 角力1.0入场语音：仅旧角力(XGameplayWrestle)发此事件，角力2.0不触发
    --self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.EnterMultiQTE, EAudioLuaFuncSyncType.All)
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
function XRelinkCharBase:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    if not XMain.IsClient or tRoleUUID ~= self._uuid or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    if result ~= EWrestle2Result.Success or self._wrestle2UiRestored or self._wrestle2Interrupted then
        return
    end

    -- 成功结果立即恢复UI，End只兜底；奖励QTE使用当前子类配置的延迟。
    self._wrestle2UiRestored = true
    self._wrestle2UiHidden = false
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY, false)
    self:ControlWrestleUI(UIControl.On)
    local qteTimerId = 0
    qteTimerId = self._proxy:AddTimerTask(self._Wrestle2QteTime, function()
        -- RemoveTimerTask延后回收任务，按独立任务ID过滤同帧仍到期的旧回调。
        if self._wrestle2QteTimerId ~= qteTimerId or self._wrestle2Interrupted then
            return
        end
        self._wrestle2QteTimerId = false
        if self._uuid == self._proxy:GetLocalPlayerNpcId() then
            self._proxy:Wrestle2SetCounterQteButton(true, true, true)
        end
    end)
    self._wrestle2QteTimerId = qteTimerId
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param isResume boolean
function XRelinkCharBase:OnWrestle2Start(bossUUID, tRoleUUID, wrestleId, isResume)
    base.OnWrestle2Start(self, bossUUID, tRoleUUID, wrestleId, isResume)
    if not XMain.IsClient or tRoleUUID ~= self._uuid or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    -- 活动快照仍是有效角力，不把isResume本身当作失败。
    self:CancelWrestle2QteTimer()
    self._wrestle2Interrupted = false
    self._wrestle2RecoverPending = false
    -- 仅本地角色自己进入角力时隐藏普通操作UI，重连恢复角力时同样生效。
    self._wrestle2UiRestored = false
    self._wrestle2UiHidden = true
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY, true)
    self._proxy:Wrestle2SetCounterQteButton(false, false)
    self:ControlWrestleUI(UIControl.Off)
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
function XRelinkCharBase:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    base.OnWrestle2End(self, bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    if not XMain.IsClient or tRoleUUID ~= self._uuid or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    -- 成功结束保留尚未到期的奖励QTE；失败和异常打断必须使其失效。
    if result ~= EWrestle2Result.Success or self._wrestle2Interrupted then
        self:CancelWrestle2QteTimer()
        self._wrestle2Interrupted = true
        self._proxy:Wrestle2SetCounterQteButton(false, false, true)
    end
    self._wrestle2UiHidden = false
    self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY, false)
    if not self._wrestle2UiRestored then
        self._wrestle2UiRestored = true
        self:ControlWrestleUI(UIControl.On)
    end
end

---@param levelId number
---@return nil
function XRelinkCharBase:OnMasterControllerChanged(levelId)
    base.OnMasterControllerChanged(self, levelId)
    self:RecoverWrestle2Control(true)
end

function XRelinkCharBase:OnNpcMultiParryStart(launcherNpcUUID, targetNpcUUID, succeed)
    if targetNpcUUID ~= self._uuid then
        -- 非多人弹刀角色，在多人弹刀触发后添加标记（用于处理角力与弹刀复用动作，弹刀流程需要打断效果）
        self._proxy:ApplyMagic(self._uuid,self._uuid,1000517,1) --buff标记持续3s，且仅处理支援qte
        return
    end
    --[已废弃-待review] 联弹入场语音：联弹玩法不再投放（1000517支援qte标记为战斗逻辑，保留）
    --self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.EnterMultiQTE, EAudioLuaFuncSyncType.All)

end

function XRelinkCharBase:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid,self._uuid,1000480,1)--死亡次数标记buff，每次一次都加一层
end

function XRelinkCharBase:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    if npcUUID == self._uuid then
        self:OnSelfReviveEvent()

        local template = self._proxy:GetNpcTemplate(self._uuid)
        if template.Id == 1051 or template.Id == 1056 then
            if self._proxy:CheckNpcOnAir(self._uuid) then
                if self._proxy:CheckBuffByKind(self._uuid, 10513101) then
                    self._proxy:CastAction(self._uuid, 1051057)
                else
                    self._proxy:CastAction(self._uuid, 1051010)
                end
            end
        end
    end
end

function XRelinkCharBase:OnSelfReviveEvent()
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000478,1)--复活无敌
    self._proxy:ApplyMagic(self._uuid,self._uuid,1000477,1)--复活特效
    self:ResetRebootRescueState()
    self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiParticleMagic)
    self._proxy:RemoveBuff(self._uuid, RelinkReviveWaitingMagic)
    self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiShaderMagic)
    self._proxy:RemoveBuff(self._uuid, RelinkReviveSingleSpeedUpMagic)

    -- 播放被救的语音
    if self._cvHasBeenRescuedByOther then
        -- 检测是否有其他玩家在范围内
        local hasPlayerInRange = false
        for key, player in ipairs(self._proxy:GetPlayerNpcList()) do
            if player ~= self._uuid and self._proxy:CheckNpcDistance(self._uuid, player, self._cvRescuedByOtherSuccessCheckRadius) then
                hasPlayerInRange = true
                break
            end
        end

        -- 播放被救的感谢语音
        if hasPlayerInRange then
            self._cvRescueVoiceTime = self._proxy:GetFightTime()
            self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.RescuedByTeammate, EAudioLuaFuncSyncType.All)
        end
    end

    -- 重置被救播CV的状态
    self._cvHasBeenRescuedByOther = false
    -- 重置救人播CV的状态
    self._cvRescueOtherPlayerCdPublicTimer = 0
    self._cvRescueOtherPlayerForEachCdTimer = {}
end

function XRelinkCharBase:OnNpcWaitReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid then
        self:OnSelfWaitReviveEvent()
    end
end

function XRelinkCharBase:OnSelfWaitReviveEvent()
    -- 挂掉时弹快速讯息：救救我
    self._proxy:ShowQuickMessage(4)
    self._isWaitingReboot = true
    self._rebootRescuers = {}
    self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiParticleMagic)
    self._proxy:RemoveBuff(self._uuid, RelinkReviveCompleteMagic)
    self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiShaderMagic)
    self._proxy:ApplyMagic(self._uuid,self._uuid,RelinkReviveWaitingMagic,1)
end

-- 血量变化同步残血屏幕效果；复活值满时立即播放进度完成效果。
function XRelinkCharBase:OnNpcEnergyChange(npcUUID, attribId, delta)
    base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid then
        return
    end

    if attribId == ENpcAttrib.Life then
        self:UpdateLowLifeScreenEffect()
        return
    end

    if attribId ~= ENpcAttrib.ReviveValue or not self._isWaitingReboot then
        return
    end

    local currentValue = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.ReviveValue)
    local maxValue = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.ReviveValue)
    if maxValue <= 0 or currentValue < maxValue then
        return
    end

    self:ResetRebootRescueState()
    self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkReviveCompleteMagic, 1)
end

function XRelinkCharBase:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkBeHitScreenEffectMagic, 1)
end

function XRelinkCharBase:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillId, magicTags)
    if targetId ~= self._uuid then
        return
    end
end

function XRelinkCharBase:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    if targetId ~= self._uuid then
        return
    end

    -- 复活事件后会补发同一时刻的回血通知，已播被救语音时不重复感谢。
    if self._cvRescueVoiceTime ~= nil then
        if self._cvRescueVoiceTime ~= self._proxy:GetFightTime() then
            self._cvRescueVoiceTime = nil
        elseif magicId == 0 and skillActionId == 0 then
            self._cvRescueVoiceTime = nil
            return
        end
    end

    if launcherId == 0 or launcherId == self._uuid then
        return
    end

    local maxLife = self._proxy:GetNpcAttribMaxValue(targetId, ENpcAttrib.Life)
    local curLife = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
    local tarLifeRatio = (curLife + value) / maxLife

    if self._cvIsInLowLifeMode and tarLifeRatio > self._cvLowLifeRatioThreshold then
        self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.PowerUpOrHealFromTeammate, EAudioLuaFuncSyncType.All)
    end
end

function XRelinkCharBase:ControlFullChainUI(SwitchType)    --FullChain控制UI隐藏
    self._isFullChainUiHidden = SwitchType == UIControl.Off
    if SwitchType == UIControl.Off then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,3)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,3)         --隐藏右侧面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo,self._localNpc,3)              --隐藏目标面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTip,self._localNpc,3)          --隐藏关卡面板
        self._proxy:SetLevelUiState(EFightUiType.CommonRollNumber,self._localNpc,3)          --隐藏伤害飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonBuff,self._localNpc,3)          --隐藏buff飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget,self._localNpc,3)          --隐藏锁定面板
        self._proxy:SetLevelUiState(EFightUiType.CommonMenu,self._localNpc,3)                --隐藏从菜单面板
        self._proxy:SetLevelUiState(EFightUiType.CommonEnergy,self._localNpc,3)          --隐藏能量条面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkTeamInfo,self._localNpc,3)            --隐藏队伍信息面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkGameplay,self._localNpc,3)            --隐藏玩法面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkControl,self._localNpc,3)     --隐藏DLC额外面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkChat,self._localNpc,3)    --隐藏聊天记录
        self._proxy:SetLevelUiState(EFightUiType.RelinkRoulette,self._localNpc,3)    --隐藏聊天轮盘
        self._proxy:SetLevelUiState(EFightUiType.RelinkTeammateIndicator,self._localNpc,3)    --隐藏队友信息
        self._proxy:SetLevelUiState(EFightUiType.RelinkTips,self._localNpc,3)    --隐藏任务
        self._proxy:SetLevelUiState(EFightUiType.RelinkMechanicInfo,self._localNpc,3)    --隐藏机制进度
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,false)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,3) 


    elseif SwitchType == UIControl.On then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,1)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,1)         --隐藏右侧面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo,self._localNpc,1)              --隐藏目标面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTip,self._localNpc,1)          --隐藏关卡面板
        self._proxy:SetLevelUiState(EFightUiType.CommonRollNumber,self._localNpc,1)          --隐藏伤害飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonBuff,self._localNpc,1)          --隐藏buff飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget,self._localNpc,1)          --隐藏锁定面板
        self._proxy:SetLevelUiState(EFightUiType.CommonMenu,self._localNpc,1)                --隐藏从菜单面板
        self._proxy:SetLevelUiState(EFightUiType.CommonEnergy,self._localNpc,1)          --隐藏能量条面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkTeamInfo,self._localNpc,1)            --隐藏队伍信息面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkGameplay,self._localNpc,1)            --隐藏玩法面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkControl,self._localNpc,1)     --隐藏DLC额外面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkChat,self._localNpc,1)    --隐藏聊天记录
        self._proxy:SetLevelUiState(EFightUiType.RelinkRoulette,self._localNpc,1)    --隐藏聊天轮盘
        self._proxy:SetLevelUiState(EFightUiType.RelinkTeammateIndicator,self._localNpc,1)    --隐藏队友信息
        self._proxy:SetLevelUiState(EFightUiType.RelinkTips,self._localNpc,1)    --隐藏任务
        self._proxy:SetLevelUiState(EFightUiType.RelinkMechanicInfo,self._localNpc,1)    --隐藏机制进度
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,true)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,1)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,1)
    end
end

function XRelinkCharBase:ControlUltUI(SwitchType)    --大招控制UI隐藏
    if SwitchType == UIControl.Off then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,3)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,3)         --隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,false)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,3) 

    elseif SwitchType == UIControl.On then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,1)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,1)         --隐藏右侧面板
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,true)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,1)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,1)
    end
end

function XRelinkCharBase:ControlWrestleUI(SwitchType)    --角力控制UI隐藏
    if SwitchType == UIControl.Off then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,3)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,3)         --隐藏右侧面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo,self._localNpc,3)              --隐藏目标面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTip,self._localNpc,3)          --隐藏关卡面板
        self._proxy:SetLevelUiState(EFightUiType.CommonRollNumber,self._localNpc,3)          --隐藏伤害飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonBuff,self._localNpc,3)          --隐藏buff飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget,self._localNpc,3)          --隐藏锁定面板
        self._proxy:SetLevelUiState(EFightUiType.CommonMenu,self._localNpc,3)                --隐藏从菜单面板
        self._proxy:SetLevelUiState(EFightUiType.CommonEnergy,self._localNpc,3)          --隐藏能量条面板
        --self._proxy:SetLevelUiState(EFightUiType.RelinkTeamInfo,self._localNpc,3)            --隐藏队伍信息面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkGameplay,self._localNpc,3)            --隐藏玩法面板
        --self._proxy:SetLevelUiState(EFightUiType.RelinkControl,self._localNpc,3)     --隐藏DLC额外面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkChat,self._localNpc,3)    --隐藏聊天记录
        self._proxy:SetLevelUiState(EFightUiType.RelinkRoulette,self._localNpc,3)    --隐藏聊天轮盘
        --self._proxy:SetLevelUiState(EFightUiType.RelinkTeammateIndicator,self._localNpc,3)    --隐藏队友信息
        self._proxy:SetLevelUiState(EFightUiType.RelinkTips,self._localNpc,3)    --隐藏任务
        self._proxy:SetLevelUiState(EFightUiType.RelinkMechanicInfo,self._localNpc,3)    --隐藏机制进度
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,false)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,3) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,3)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,3) 

    elseif SwitchType == UIControl.On then
        self._proxy:SetLevelUiState(EFightUiType.CommonJoystick,self._localNpc,1)            --隐藏摇杆
        self._proxy:SetLevelUiState(EFightUiType.CommonControl,self._localNpc,1)         --隐藏右侧面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTargetInfo,self._localNpc,1)              --隐藏目标面板
        self._proxy:SetLevelUiState(EFightUiType.CommonTip,self._localNpc,1)          --隐藏关卡面板
        self._proxy:SetLevelUiState(EFightUiType.CommonRollNumber,self._localNpc,1)          --隐藏伤害飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonBuff,self._localNpc,1)          --隐藏buff飘字
        self._proxy:SetLevelUiState(EFightUiType.CommonLockTarget,self._localNpc,1)          --隐藏锁定面板
        self._proxy:SetLevelUiState(EFightUiType.CommonMenu,self._localNpc,1)                --隐藏从菜单面板
        self._proxy:SetLevelUiState(EFightUiType.CommonEnergy,self._localNpc,1)          --隐藏能量条面板
        --self._proxy:SetLevelUiState(EFightUiType.RelinkTeamInfo,self._localNpc,1)            --隐藏队伍信息面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkGameplay,self._localNpc,1)            --隐藏玩法面板
        -- self._proxy:SetLevelUiState(EFightUiType.RelinkControl,self._localNpc,1)     --隐藏DLC额外面板
        self._proxy:SetLevelUiState(EFightUiType.RelinkChat,self._localNpc,1)    --隐藏聊天记录
        self._proxy:SetLevelUiState(EFightUiType.RelinkRoulette,self._localNpc,1)    --隐藏聊天轮盘
        --self._proxy:SetLevelUiState(EFightUiType.RelinkTeammateIndicator,self._localNpc,1)    --隐藏队友信息
        self._proxy:SetLevelUiState(EFightUiType.RelinkTips,self._localNpc,1)    --隐藏任务
        self._proxy:SetLevelUiState(EFightUiType.RelinkMechanicInfo,self._localNpc,1)    --隐藏机制进度
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball4,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move,self._localNpc,true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill,self._localNpc,true)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonJoystick,ENpcOperationKey.Move,self._localNpc,1)
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Dodge,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Focus,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.ExSkill,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball1,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball2,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball3,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Ball4,self._localNpc,1) 
        self._proxy:SetLevelOperationUiState(EFightUiType.CommonControl,ENpcOperationKey.Attack,self._localNpc,1)
    end
end

function XRelinkCharBase:OnNpcBeginRescueEvent(npcUUID, npcPlaceId, npcKind, isPlayer, rescuerUUID)
    -- 我开始被救
    if npcUUID == self._uuid then
        self:OnSelfBeginRescue(rescuerUUID)
        -- 如果没人救过我，则标记为有人救过了
        if not self._cvHasBeenRescuedByOther then
            self._cvHasBeenRescuedByOther = true
        end
    end

    -- 我开始救人
    if rescuerUUID == self._uuid then
        -- 如果公共冷却还在转，则不给播
        if self._cvRescueOtherPlayerCdPublicTimer >= 0 then
            return
        end

        if self:ContainsKey(self._cvRescueOtherPlayerForEachCdTimer, npcUUID) then
            -- 这个人最近被播过语音了，看看对他的冷却到了没
            local timer = self._cvRescueOtherPlayerForEachCdTimer[npcUUID]
            if timer >= 0 then
                return
            else
                -- 冷却好了，播
                self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.StartRescueTeammate, EAudioLuaFuncSyncType.All)
                self._cvRescueOtherPlayerForEachCdTimer[npcUUID] = self._cvRescueOtherPlayerForEachCd
                self._cvRescueOtherPlayerCdPublicTimer = self._cvRescueOtherPlayerPublicCd
            end
        else
            -- 对这人没播过救助语音，播一下
            self._proxy:PlayNpcCV(self._uuid, 0, EFightCVAction.StartRescueTeammate, EAudioLuaFuncSyncType.All)
            self._cvRescueOtherPlayerForEachCdTimer[npcUUID] = self._cvRescueOtherPlayerForEachCd
            self._cvRescueOtherPlayerCdPublicTimer = self._cvRescueOtherPlayerPublicCd
        end
    end
end

function XRelinkCharBase:OnNpcEndRescueEvent(npcUUID, npcPlaceId, npcKind, isPlayer, rescuerUUID)
    if npcUUID ~= self._uuid then
        return
    end

    self:OnSelfEndRescue(rescuerUUID)
end
--endregion

--region 工具封装
--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

--- 本地角色在自由视角下按住中键时临时显示鼠标，沿用部位轮盘的滑动与松手判定。
---@return nil
function XRelinkCharBase:UpdateMiddleMouseCursor()
    local proxy = self._proxy
    if self._isMiddleMouseCursorShown then
        -- 松手当帧保留最终鼠标坐标供轮盘提交，下一逻辑帧再恢复光标锁定。
        if not GetMouseButton(MIDDLE_MOUSE_BUTTON) and not proxy:IsKeyUp(Focus) then
            self:ReleaseMiddleMouseCursor()
        end
    elseif proxy:IsKeyDown(Focus) and GetMouseButton(MIDDLE_MOUSE_BUTTON) and proxy:IsCameraControlInFreeDragMode() then
        -- 仅中键实际按住且当前为自由视角时申请一次，普通光标模式及键盘锁定键不切换。
        CS.StatusSyncFight.XFightClient.SetControlCameraByDrag(true)
        self._isMiddleMouseCursorShown = true
    end
end

--- 只释放本角色通过中键申请的鼠标显示计数，不覆盖其他界面的鼠标状态。
---@return nil
function XRelinkCharBase:ReleaseMiddleMouseCursor()
    if not self._isMiddleMouseCursorShown then
        return
    end

    self._isMiddleMouseCursorShown = false
    CS.StatusSyncFight.XFightClient.SetControlCameraByDrag(false)
end

--- 通用角力恢复只负责UI和旧奖励，不访问怪物脚本或怪物效果。
---@param isControllerChanged boolean 是否为已确认的换主控事件。
---@return nil
function XRelinkCharBase:RecoverWrestle2Control(isControllerChanged)
    if not XMain.IsClient or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end
    if not isControllerChanged and self._proxy:Wrestle2GetFlowType() == 1 then
        return
    end

    self:CancelWrestle2QteTimer()
    self._wrestle2Interrupted = true
    self._proxy:Wrestle2SetCounterQteButton(false, false)
    if self._wrestle2UiHidden then
        self._wrestle2UiHidden = false
        self._proxy:SetBBBoolean(XVarDomain.Npc, self._uuid, WRESTLE2_UI_SYNC_KEY, false)
        self._wrestle2UiRestored = true
        self:ControlWrestleUI(UIControl.On)
    end
end

---@return nil
function XRelinkCharBase:CancelWrestle2QteTimer()
    local qteTimerId = self._wrestle2QteTimerId
    self._wrestle2QteTimerId = false
    if qteTimerId and qteTimerId > 0 then
        self._proxy:RemoveTimerTask(qteTimerId)
    end
end

-- 对应Relink复活救援人数：记录新救援发送者，按人数切换待机、单人和多人效果。
function XRelinkCharBase:OnSelfBeginRescue(rescuerUUID)
    if not rescuerUUID or not self._isWaitingReboot or self._rebootRescuers[rescuerUUID] then
        return
    end

    local oldCount = self:GetRebootRescuerCount()
    self._rebootRescuers[rescuerUUID] = true
    self:TryChangeRebootRescueEffect(oldCount, oldCount + 1)
end

-- 对应Relink复活救援人数：移除离开的救援发送者，按人数回退效果。
function XRelinkCharBase:OnSelfEndRescue(rescuerUUID)
    if not rescuerUUID or not self._isWaitingReboot or not self._rebootRescuers[rescuerUUID] then
        return
    end

    local oldCount = self:GetRebootRescuerCount()
    self._rebootRescuers[rescuerUUID] = nil
    self:TryChangeRebootRescueEffect(oldCount, oldCount - 1)
end

-- 对应Relink复活救援人数：统计当前有效的救援发送者。
function XRelinkCharBase:GetRebootRescuerCount()
    local count = 0
    for _, isRescuing in pairs(self._rebootRescuers) do
        if isRescuing then
            count = count + 1
        end
    end
    return count
end

-- 对应Relink复活救援人数：只在 0、1、多人三个状态之间切换复活效果。
function XRelinkCharBase:TryChangeRebootRescueEffect(oldCount, newCount)
    local oldState = math.min(oldCount, 2)
    local newState = math.min(newCount, 2)
    if oldState == newState then
        return
    end

    if newState == 0 then
        self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiParticleMagic)
        self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiShaderMagic)
        self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkReviveWaitingMagic, 1)
        return
    end

    if newState == 1 then
        self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiParticleMagic)
        self._proxy:RemoveBuff(self._uuid, RelinkReviveMultiShaderMagic)
        if not self._proxy:CheckBuffByKind(self._uuid, RelinkReviveSingleSpeedUpMagic) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkReviveSingleSpeedUpMagic, 1)
        end
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkReviveMultiParticleMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, RelinkReviveMultiShaderMagic, 1)
end

-- 对应Relink复活救援人数：复活完成后清空救援的运行状态。
function XRelinkCharBase:ResetRebootRescueState()
    self._isWaitingReboot = false
    self._rebootRescuers = {}
end

-- 对应FullChain爆炸帧：每个客户端只让本地操控角色播放屏幕特效，并选择目标播放镜头与爆炸特效。
function XRelinkCharBase:TryPlayFullChainFinalSkillTargetEffects()
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainFinalSkillScreenEffectMagic, 1)

    local targetUuid = self:GetFullChainFinalSkillTarget()
    if targetUuid then
        self._proxy:ApplyMagic(self._uuid, targetUuid, FullChainFinalSkillTargetCameraMagic, 1)
        self._proxy:ApplyMagic(self._uuid, targetUuid, FullChainFinalSkillTargetEffectMagic, 1)
    end
end

-- 对应FullChain爆炸镜头索敌：Boss优先，其次当前锁定目标，最后选择最近敌人。
function XRelinkCharBase:GetFullChainFinalSkillTarget()
    local nearestBossUuid = nil
    local nearestBossDistance = nil
    for _, npcUuid in ipairs(self._proxy:GetNpcList()) do
        if self:IsValidFullChainFinalSkillTarget(npcUuid)
            and self._proxy:GetNpcKind(npcUuid) == ENpcKind.BossMonster then
            local distance = self._proxy:GetNpcDistance(self._uuid, npcUuid, true)
            if nearestBossDistance == nil or distance < nearestBossDistance then
                nearestBossUuid = npcUuid
                nearestBossDistance = distance
            end
        end
    end

    if nearestBossUuid then
        return nearestBossUuid
    end

    local focusTargetUuid = self._proxy:GetNpcFocusTarget(self._uuid)
    if self:IsValidFullChainFinalSkillTarget(focusTargetUuid) then
        return focusTargetUuid
    end

    local nearestEnemyUuid = self._proxy:SearchNpc(self._uuid, ENpcCampType.Camp2, ENpcTargetType.Enemy, 999, -1)
    if self:IsValidFullChainFinalSkillTarget(nearestEnemyUuid) then
        return nearestEnemyUuid
    end

    return nil
end

-- 对应FullChain爆炸镜头候选过滤：只接受存在、存活且与本地角色敌对的Npc。
function XRelinkCharBase:IsValidFullChainFinalSkillTarget(targetUuid)
    return targetUuid ~= nil
        and targetUuid ~= 0
        and self._proxy:CheckNpc(targetUuid)
        and not self._proxy:IsNpcDead(targetUuid)
        and not self._proxy:CompareNpcCamp(self._uuid, targetUuid)
end

-- 对应FullChain领域本地表现：只允许当前客户端的本地角色增减一次场景隐藏引用。
function XRelinkCharBase:TrySetFullChainSceneHidden(isHidden)
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    self:SetFullChainSceneHiddenBySelf(isHidden)
end

-- 对应FullChain场景隐藏：添加Buff持有隐藏，破镜、动作退出和回收时移除Buff恢复场景。
function XRelinkCharBase:SetFullChainSceneHiddenBySelf(isHidden)
    local isCurrentlyHidden = self._isFullChainSceneHiddenBySelf == true
    if isCurrentlyHidden == isHidden then
        return
    end

    if isHidden then
        -- 断线重连时Buff随快照同步过来但不会重新激活，场景隐藏实际未生效；先移除再添加，让隐藏效果重新执行一次
        if self._proxy:CheckBuffByKind(self._uuid, FullChainSceneRenderHideBuffKind) then
            self._proxy:RemoveBuff(self._uuid, FullChainSceneRenderHideBuffKind)
        end
        self._proxy:ApplyMagic(self._uuid, self._uuid, FullChainSceneRenderCloseMagic, 1)
    else
        self._proxy:RemoveBuff(self._uuid, FullChainSceneRenderHideBuffKind)
    end
    self._isFullChainSceneHiddenBySelf = isHidden
end

-- 对应初始化、重连和换主控：根据权威FullChain领域状态校正本地场景隐藏引用。
function XRelinkCharBase:SyncFullChainSceneRendering()
    if self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    local fullChainContext = self._proxy:GetFullChainContext()
    -- C#枚举在Lua中是userdata，需GetHashCode()转数字后再比较
    local shouldHide = fullChainContext ~= nil
        and fullChainContext.GameplayActive
        and fullChainContext.CurFullChainState:GetHashCode() == FullChainInHyperComputeState
    self:SetFullChainSceneHiddenBySelf(shouldHide)
end

---尝试获取公共Npc，有可能为nil
function XRelinkCharBase:TryGetPublicNpc()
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

--- 检测KeyValuePair样的table是否包含指定key
--- @param targetTable table @ 目标table
--- @param targetKey @ 目标键
--- @return boolean @ 是否包含key
function XRelinkCharBase:ContainsKey(targetTable, targetKey)
    local result = false
    for key, val in pairs(targetTable) do
        if key == targetKey then
            result = true
            break
        end
    end

    return result
end
--endregion

return XRelinkCharBase
