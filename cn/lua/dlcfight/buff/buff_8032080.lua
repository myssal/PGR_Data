--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032080 : XBuffBase
---@field _hasControl boolean 当前是否持有脚本控制权
---@field _commanderUUID number 已取得按键屏蔽的本端主控指挥官UUID，0表示尚未取得
---@field _exitPending boolean 是否仍等待本次Buff的收枪动作成功释放
---@field _aimExitPrepared boolean 是否已清理本次退出所需的瞄准标记和本地表现
local BuffScript = XDlcScriptManager.RegBuffScript(8032080, "XBuffScript8032080", BuffBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local AIM_MARK_BUFF_KIND = 7000004
local AIM_END_ACTION_ID = 7000042
local AIM_OPERATION_KEY = ENpcOperationKey.Ball2
local CONTROL_UI_TYPE = EFightUiType.Haru2MainLineControl
local UI_STATE_SHOW = 1
local UI_STATE_DISABLE = 3

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 同一指挥官可能被不同持有者的8032080同时屏蔽，最后一份结束才释放本脚本的Player来源。
---@type table<number, number>
local _commanderLockCounts = {}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
function BuffScript:ScriptInit(isGainControl)
    if self._hasControl then
        return
    end
    self._hasControl = true
    self._commanderUUID = 0
    self._exitPending = self._exitPending ~= false
    self._aimExitPrepared = false
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][Init] 诊断版本v3；Buff持有者UUID/当前主控UUID/指挥官UUID：", self._uuid, self._proxy:GetLocalPlayerNpcId(), self._proxy:GetLocalPlayerSelfNpcId())
    end
    -- 初始化只登记请求，下一逻辑帧处理输入抬起和动作，避免同步动作链在Buff初始化期间添加Buff。
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 逻辑帧间隔
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._hasControl then
        return
    end
    local proxy = self._proxy
    -- Buff可挂在Boss或玩家身上；只有本端当前主控是指挥官时才屏蔽，不处理后台指挥官。
    local commanderUUID = proxy:GetLocalPlayerSelfNpcId()
    if commanderUUID == 0 or proxy:GetLocalPlayerNpcId() ~= commanderUUID or not proxy:CheckNpc(commanderUUID) or not proxy.Level:GetActor(commanderUUID).IsLocalPlayer then
        self:RestoreAimButton()
        self._aimExitPrepared = false
        return
    end
    if self._commanderUUID ~= commanderUUID then
        -- 切回指挥官或指挥官对象重建时重新取得屏蔽，旧对象的请求先按原计数释放。
        self:RestoreAimButton()
        if not self._hasControl or proxy:GetLocalPlayerNpcId() ~= commanderUUID then
            return
        end
        self._aimExitPrepared = false
        self._commanderUUID = commanderUUID
        local lockCount = _commanderLockCounts[commanderUUID] or 0
        _commanderLockCounts[commanderUUID] = lockCount + 1
        if lockCount == 0 then
            -- Player来源与角色脚本的Npc来源隔离；同时禁止键盘输入，并隐藏普通及瞄准态的技能2按钮。
            if IsDebug then
                XLog.Warning("[Skill2Diag][8032080][Lock] Buff持有者UUID/屏蔽指挥官UUID/当前主控UUID：", self._uuid, commanderUUID, proxy:GetLocalPlayerNpcId())
            end
            proxy:SetPlayerButtonOpEnabled(AIM_OPERATION_KEY, commanderUUID, false)
            -- 输入接口会同步通知UI；期间最后一份Buff已结束时，不再补写禁用覆盖恢复结果。
            if (_commanderLockCounts[commanderUUID] or 0) > 0 then
                proxy:SetPlayerOperationUiState(CONTROL_UI_TYPE, AIM_OPERATION_KEY, commanderUUID, UI_STATE_DISABLE)
            end
        end
    end
    if not self._hasControl or self._commanderUUID ~= commanderUUID or not self._exitPending or proxy:IsNpcDead(commanderUUID) then
        return
    end
    if not self._aimExitPrepared then
        self._aimExitPrepared = true
        -- 移除开镜标记会通知Char_7000在逻辑帧清理瞄准Buff、技能组和后坐，不复制角色脚本的清理链。
        proxy:RemoveBuff(commanderUUID, AIM_MARK_BUFF_KIND)
        if proxy:GetLocalPlayerNpcId() == commanderUUID then
            proxy:DeactivateCommanderShootingCamera()
            proxy:SetMainLineAimState(false)
        end
    end
    -- 跳过普通动作的打断优先级检查；动作正被同步调用占用时保留请求，下帧再释放，不每帧重播成功的收枪。
    if proxy:CastSkillActionNotCheck(commanderUUID, AIM_END_ACTION_ID, 0, 0) then
        self._exitPending = false
    end
end

---@desc 失去脚本控制权时释放本实例的按键屏蔽。
function BuffScript:CancelControl()
    self._hasControl = false
    self:RestoreAimButton()
    BuffBase.CancelControl(self)
end

---@desc Buff结束时释放本实例的按键屏蔽并执行基类清理。
function BuffScript:Terminate()
    self._hasControl = false
    self:RestoreAimButton()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@desc 最后一份8032080结束时恢复指挥官输入和UI，并交由当前关卡补同步主控角色技能2的Input来源。
function BuffScript:RestoreAimButton()
    local commanderUUID = self._commanderUUID
    if not commanderUUID or commanderUUID == 0 then
        return
    end
    -- 先释放本实例归属，防止恢复接口同步回调再次扣减；失败请求单独交给关卡，不靠Buff继续更新。
    self._commanderUUID = 0
    local lockCount = _commanderLockCounts[commanderUUID]
    if not lockCount then
        XLog.Error("[8032080] 按键屏蔽计数缺失，无法确认剩余归属；指挥官UUID：", commanderUUID)
        return
    end
    lockCount = lockCount - 1
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][Release] Buff持有者UUID/原指挥官UUID/剩余屏蔽数/持有控制权/当前主控UUID：", self._uuid, commanderUUID, lockCount, self._hasControl, self._proxy:GetLocalPlayerNpcId())
    end
    if lockCount > 0 then
        _commanderLockCounts[commanderUUID] = lockCount
        return
    end
    _commanderLockCounts[commanderUUID] = nil
    local proxy = self._proxy
    local inputPending = not BuffScript.TryRestoreCommanderAimInput(proxy, commanderUUID)
    local uiPending = not BuffScript.TryRestoreCommanderAimUi(proxy, commanderUUID)
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][RestoreResult] 原指挥官UUID/输入待重试/UI待重试/当前主控UUID：", commanderUUID, inputPending, uiPending, proxy:GetLocalPlayerNpcId())
    end
    -- 即使指挥官恢复已完成，也登记一次当前主控的Input来源补同步，覆盖8032081在切人后移除屏蔽的路径。
    local levelScript = proxy:GetLevelScriptObject(EScriptType.LevelPresent, proxy.Level.LevelId)
    if levelScript and levelScript.QueueCommanderAimButtonRestore and levelScript:QueueCommanderAimButtonRestore(commanderUUID, inputPending, uiPending) then
        return
    end
    if inputPending or uiPending then
        if not levelScript or not levelScript._terminated then
            XLog.Error("[8032080] 按键恢复未完成且关卡没有接收请求；关卡/指挥官/输入/UI：", proxy.Level.LevelId, commanderUUID, inputPending, uiPending)
        end
    end
end

---@desc 仅恢复原指挥官的Player来源输入；旧单位销毁或新屏蔽已接管时，旧请求结束。
---@param proxy XDlcCSharpFuncs
---@param commanderUUID number 原本被屏蔽的指挥官UUID
---@return boolean 是否已完成或已被新屏蔽接管
function BuffScript.TryRestoreCommanderAimInput(proxy, commanderUUID)
    if (_commanderLockCounts[commanderUUID] or 0) > 0 or not proxy:CheckNpc(commanderUUID) then
        return true
    end
    if not proxy.Level:GetActor(commanderUUID).IsLocalPlayer then
        return false
    end
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][InputRestore] 输入目标UUID/当前主控UUID：", commanderUUID, proxy:GetLocalPlayerNpcId())
    end
    proxy:SetPlayerButtonOpEnabled(AIM_OPERATION_KEY, commanderUUID, true)
    return true
end

---@desc Player来源UI属于全局；原指挥官不可用时通过当前本端玩家恢复，不转移输入恢复目标。
---@param proxy XDlcCSharpFuncs
---@param commanderUUID number 优先用于恢复UI的原指挥官UUID
---@return boolean 是否已完成或已被新屏蔽接管
function BuffScript.TryRestoreCommanderAimUi(proxy, commanderUUID)
    -- 新指挥官实例上的屏蔽同样占用全局UI，不能被旧实例的延迟恢复解除。
    for _, lockCount in pairs(_commanderLockCounts) do
        if lockCount > 0 then
            if IsDebug then
                XLog.Warning("[Skill2Diag][8032080][UiRestoreSkipped] 仍有屏蔽接管；原指挥官UUID/屏蔽数/当前主控UUID：", commanderUUID, lockCount, proxy:GetLocalPlayerNpcId())
            end
            return true
        end
    end
    local uiNpcUUID = commanderUUID
    if uiNpcUUID == 0 or not proxy:CheckNpc(uiNpcUUID) or not proxy.Level:GetActor(uiNpcUUID).IsLocalPlayer then
        uiNpcUUID = proxy:GetLocalPlayerNpcId()
    end
    if uiNpcUUID == 0 or not proxy:CheckNpc(uiNpcUUID) or not proxy.Level:GetActor(uiNpcUUID).IsLocalPlayer then
        return false
    end
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][UiRestoreSend] 原指挥官UUID/UI目标UUID/UI目标Kind/当前主控UUID/当前指挥官UUID：", commanderUUID, uiNpcUUID, proxy:GetNpcKind(uiNpcUUID), proxy:GetLocalPlayerNpcId(), proxy:GetLocalPlayerSelfNpcId())
    end
    proxy:SetPlayerOperationUiState(CONTROL_UI_TYPE, AIM_OPERATION_KEY, uiNpcUUID, UI_STATE_SHOW)
    if IsDebug then
        XLog.Warning("[Skill2Diag][8032080][UiRestoreReturned] 恢复接口已返回，不代表按钮已显示；UI目标UUID：", uiNpcUUID)
    end
    return true
end

return BuffScript
