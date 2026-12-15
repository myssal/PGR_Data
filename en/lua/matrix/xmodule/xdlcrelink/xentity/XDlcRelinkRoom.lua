local XDlcRoom = require("XModule/XDlcRoom/XEntity/XDlcRoom")
---@class XDlcRelinkRoom : XDlcRoom
local XDlcRelinkRoom = XClass(XDlcRoom, "XDlcRelinkRoom")

function XDlcRelinkRoom:OpenMultiplayerRoom()
    XMVCA.XDlcRelink:CommonRunRelinkRoomUiHandle()
end

function XDlcRelinkRoom:PopThenOpenMultiplayerRoom()
    XMVCA.XDlcRelink:CommonRunRelinkRoomUiHandle()
end

function XDlcRelinkRoom:OpenFightUiLoading()
    if XFightUtil.IsDlcSwitchLevel() then
        XLuaUiManager.Open("UiDlcRelinkRankLoading")
    else
        XLuaUiManager.Open("UiDlcRelinkLoadingNew")
    end
end

function XDlcRelinkRoom:CloseFightUiLoading()
    if XFightUtil.IsDlcSwitchLevel() then
        XLuaUiManager.Close("UiDlcRelinkRankLoading")
    else
        XLuaUiManager.Close("UiDlcRelinkLoadingNew")
    end
end

function XDlcRelinkRoom:OnCreateRoom()
    XLuaUiManager.SafeClose("UiLoading")
    XLuaUiManager.SafeClose("UiBlackScreen")
end

function XDlcRelinkRoom:OnRebuildRoom()
    XMVCA.XDlcRelink:ClearPrepRoomData()
    XLuaUiManager.SafeClose("UiDlcRelinkMatching")
    XLuaUiManager.SafeClose("UiDlcRelinkFightCd")
end

function XDlcRelinkRoom:OnEnterWorld()
    XMVCA.XDlcRelink:InitWorld()
end

function XDlcRelinkRoom:OnFightExit()
    XMVCA.XDlcRelink:ClearPrepRoomData()
    XMVCA.XDlcRelink:DisposeWorld()
end

function XDlcRelinkRoom:OnDisconnect()
    -- 断线后，打开界面没有意义，所以覆盖父类方法
    --XMVCA.XDlcRelink:CommonRunRelinkRoomUiHandle()
    XMVCA.XDlcRelink:ClearPrepRoomData()
    XMVCA.XDlcRelink:DisposeWorld()
end

function XDlcRelinkRoom:OnRoomLeaderTimeOut()
    -- 房主超时后的处理
end

function XDlcRelinkRoom:OnKickOut(code)
    XMVCA.XDlcRelink:ClearPrepRoomData()
    XLuaUiManager.SafeClose("UiDlcRelinkMatching")
    XLuaUiManager.SafeClose("UiDlcRelinkFightCd")
    if code == XCode.DlcMultiplayerClose then
        XLuaUiManager.RunMain(true)
    else
        -- 被踢出房间后的处理
        XMVCA.XDlcRelink:CreateActivityRoom("OnKickOut")
    end
end

return XDlcRelinkRoom
