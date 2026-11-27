---@class XHeadPortraitNetworkAgency : XAgency
---@field private _Model XHeadPortraitModel
local XHeadPortraitNetworkAgency = XClass(XAgency, "XHeadPortraitNetworkAgency")

local NetworkLockFlagEnum = {
    ReceiveEvolutionHeadPortraitRewardRequest = 1,
    ConsumeEvolutionHeadPortraitEffectRequest = 2,
}

--region Lock

local LockMaxTime = 60  -- 请求锁兜底超时（秒），正常流程由成功/异常回调提前解锁

--- 检查 flag 是否处于锁定状态。
--- 注意：含超时自动解锁的副作用（命名有意体现 "AndRefresh"），勿视为纯查询。
---@param flag number NetworkLockFlagEnum 值
---@return boolean
function XHeadPortraitNetworkAgency:IsLockedAndRefresh(flag)
    if not self._NetworkRequestLock or not self._NetworkRequestLock[flag] then
        return false
    end

    local passTime = XTime.GetServerNowTimestamp() - self._NetworkRequestLock[flag]
    if passTime > LockMaxTime then
        self:UnlockWithFlag(flag)
        return false
    end

    return true
end

function XHeadPortraitNetworkAgency:LockWithFlag(flag)
    if not self._NetworkRequestLock then
        self._NetworkRequestLock = {}
    end
    self._NetworkRequestLock[flag] = XTime.GetServerNowTimestamp()
end

--- 解锁：置 nil 使 key 真正从表中移除，保证 IsTableEmpty 等检查语义正确
function XHeadPortraitNetworkAgency:UnlockWithFlag(flag)
    if XTool.IsTableEmpty(self._NetworkRequestLock) then
        return
    end
    self._NetworkRequestLock[flag] = nil
end

function XHeadPortraitNetworkAgency:ClearNetLocks()
    self._NetworkRequestLock = nil
end

--endregion

function XHeadPortraitNetworkAgency:InitRpc()
    XRpc.NotifyEvolutionHeadPortraitData = handler(self, self.OnNotifyEvolutionHeadPortraitData)
end

function XHeadPortraitNetworkAgency:InitEvent()
    XEventManager.AddEventListener(XEventId.EVENT_NETWORK_DISCONNECT, self.ClearNetLocks, self)
end

function XHeadPortraitNetworkAgency:RemoveEvent()
    XEventManager.RemoveEventListener(XEventId.EVENT_NETWORK_DISCONNECT, self.ClearNetLocks, self)
end

function XHeadPortraitNetworkAgency:ResetAll()
    self:ClearNetLocks()
end

function XHeadPortraitNetworkAgency:OnRelease()
end

--region Network Request

--- 领取玩家进化奖励
function XHeadPortraitNetworkAgency:DoReceiveEvolutionHeadPortraitRewardRequest(headPortraitId, cb)
    if self:IsLockedAndRefresh(NetworkLockFlagEnum.ReceiveEvolutionHeadPortraitRewardRequest) then
        return
    end
    self:LockWithFlag(NetworkLockFlagEnum.ReceiveEvolutionHeadPortraitRewardRequest)

    XNetwork.Call("ReceiveEvolutionHeadPortraitRewardRequest", { HeadPortraitId = headPortraitId }, function(res)
        self:UnlockWithFlag(NetworkLockFlagEnum.ReceiveEvolutionHeadPortraitRewardRequest)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            if cb then
                cb(false)
            end
            return
        end
        if cb then
            cb(true, res.RewardGoods)
        end
    end, nil, function(exception)
        self:UnlockWithFlag(NetworkLockFlagEnum.ReceiveEvolutionHeadPortraitRewardRequest)
        XUiManager.SystemDialogTip("", CS.XTextManager.GetRpcExceptionCodeText(exception.Code), XUiManager.DialogType.OnlySure)

        if cb then
            cb(false)
        end
    end)
end

--- 上报一次性解锁动画已播放
function XHeadPortraitNetworkAgency:DoConsumeEvolutionHeadPortraitEffectRequest(characterId, cb)
    if self:IsLockedAndRefresh(NetworkLockFlagEnum.ConsumeEvolutionHeadPortraitEffectRequest) then
        return
    end
    self:LockWithFlag(NetworkLockFlagEnum.ConsumeEvolutionHeadPortraitEffectRequest)

    XNetwork.Call("ConsumeEvolutionHeadPortraitEffectRequest", { CharacterId = characterId }, function(res)
        self:UnlockWithFlag(NetworkLockFlagEnum.ConsumeEvolutionHeadPortraitEffectRequest)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            if cb then
                cb(false)
            end
            return
        end
        if cb then
            cb(true, characterId)
        end
    end, nil, function(exception)
        self:UnlockWithFlag(NetworkLockFlagEnum.ConsumeEvolutionHeadPortraitEffectRequest)
        XUiManager.SystemDialogTip("", CS.XTextManager.GetRpcExceptionCodeText(exception.Code), XUiManager.DialogType.OnlySure)

        if cb then
            cb(false)
        end
    end)
end
--endregion

function XHeadPortraitNetworkAgency:OnNotifyEvolutionHeadPortraitData(data)
    -- 兼容两种入参：推送协议 NotifyEvolutionHeadPortraitData（数据在 Data 字段）与登录协议 NotifyLogin 直接下发的 XEvolutionHeadPortraitData
    self._Model:UpdateFullData(data.Data or data)
end

return XHeadPortraitNetworkAgency