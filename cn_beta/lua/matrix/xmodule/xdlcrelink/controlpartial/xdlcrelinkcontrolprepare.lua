---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

local PrepConfirmRequestInterval = 0.2 -- 备战确认/取消确认共用的请求间隔（秒）

--region 备战阶段（普通局与终盘Rank共用）
--- 是否处于备战流程
function XDlcRelinkControl:IsInPrepProcess()
    return self:GetPrepStage() ~= XEnumConst.DlcRelink.PrepStage.None
end

--- 获取当前阶段 备战到锁定服务端到点不广播，由客户端本地按LockTime切换阶段
function XDlcRelinkControl:GetPrepStage()
    local data = self._Model:GetPrepRoomData()
    if not data then
        return XEnumConst.DlcRelink.PrepStage.None
    end

    if data.Stage == XEnumConst.DlcRelink.PrepStage.Prep and XTool.IsNumberValid(data.LockTime) and XTime.GetServerNowTimestamp() >= data.LockTime then
        return XEnumConst.DlcRelink.PrepStage.Lock
    end
    return data.Stage
end

--- 是否处于备战锁定阶段（包含本地倒计时到点锁定）
function XDlcRelinkControl:IsPrepLocked()
    return self:GetPrepStage() == XEnumConst.DlcRelink.PrepStage.Lock
end

--- 服务端是否已下发过锁定（全员确认提前锁定）
--- 到点锁定服务端不下发，原始Stage仍为Prep，需由客户端本地补发锁定事件
function XDlcRelinkControl:IsPrepLockNotifiedByServer()
    local data = self._Model:GetPrepRoomData()
    return data and data.Stage == XEnumConst.DlcRelink.PrepStage.Lock
end

--- 获取本局子模式
function XDlcRelinkControl:GetPrepSubMode()
    local data = self._Model:GetPrepRoomData()
    return data and data.SubMode or XEnumConst.DlcRelink.RoomSubMode.Casual
end

--- 玩家是否已确认备战
function XDlcRelinkControl:IsPlayerPrepConfirmed(playerId)
    if self:IsPrepLocked() then
        return true
    end
    local data = self._Model:GetPrepRoomData()
    if not data or not XTool.IsNumberValid(playerId) then
        return false
    end
    return data.ConfirmedPlayerIds[playerId] or false
end

function XDlcRelinkControl:IsSelfPrepConfirmed()
    return self:IsPlayerPrepConfirmed(XPlayer.Id)
end

--- 备战确认/取消确认
---@param confirm boolean true=确认 false=取消确认
function XDlcRelinkControl:RequestPrepConfirm(confirm, cb)
    if self:GetPrepStage() ~= XEnumConst.DlcRelink.PrepStage.Prep then
        return
    end
    local nowTime = CS.UnityEngine.Time.realtimeSinceStartup
    if self._LastPrepConfirmRequestRealtime and nowTime - self._LastPrepConfirmRequestRealtime < PrepConfirmRequestInterval then
        return
    end
    self._LastPrepConfirmRequestRealtime = nowTime
    if self:GetPrepSubMode() == XEnumConst.DlcRelink.RoomSubMode.Rank then
        self:RequestFinalRankingPrepConfirm(confirm, cb)
    else
        self:RequestCasualPrepConfirm(confirm, cb)
    end
end
--endregion

--region 备战倒计时
function XDlcRelinkControl:_GetPrepRemainSeconds(endTime)
    if not XTool.IsNumberValid(endTime) then
        return 0
    end
    local remain = endTime - XTime.GetServerNowTimestamp()
    return remain > 0 and remain or 0
end

--- 距离开战的剩余秒数
function XDlcRelinkControl:GetPrepStartRemainSeconds()
    local data = self._Model:GetPrepRoomData()
    return data and self:_GetPrepRemainSeconds(data.PrepEndTime) or 0
end
--endregion

--region 备战倒计时浮层
--- 进入备战阶段时，打开倒计时浮层
function XDlcRelinkControl:OnEnterPrepStage()
    self:OpenPrepCountDownUi()
end

function XDlcRelinkControl:OpenPrepCountDownUi()
    if self:GetPrepStartRemainSeconds() <= 0 then
        return
    end
    -- 与匹配中界面串行；排队期间备战可能已结束或被清空，出队时二次校验
    self.UiQueue:OpenWithCheck("UiDlcRelinkFightCd", function()
        return self:GetPrepStartRemainSeconds() > 0
    end)
end

function XDlcRelinkControl:ClosePrepCountDownUi()
    local stage = self:GetPrepStage()
    if stage == XEnumConst.DlcRelink.PrepStage.Prep or stage == XEnumConst.DlcRelink.PrepStage.Vote then
        XLog.Error("XDlcRelinkControl:ClosePrepCountDownUi error: 锁定前无法关闭倒计时界面, stage: " .. stage)
        return
    end
    XLuaUiManager.SafeClose("UiDlcRelinkFightCd")
end
--endregion

return XDlcRelinkControl
