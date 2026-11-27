--V4.9 换皮版：预制 UiFightHackerGameV449 与 V440 结构完全一致（224 节点 / 17 绑定同序），逻辑整体复用
--棋盘美术走 V4.9 独立配置，不再与 V4.4 共用（V4.4 那边仍用 6xxx / 57~60 / 空洞 -1）：
--  行为表 DoShowMiniLineGameV49 传 gameId=7
--  -> ConnectingLineActivity 7（莱亚好感）+ ConnectingLineStage 7001~7003
--  -> ConnectingLineGrid 7001xx~7003xx -> ConnectingLineHead 61~63（V449 头像/格子图，共 3 种）、空洞 -2（V449 空洞图）
local XUiFightHackerGameV440 = require("XUi/XUiConnectingLine/XUiFightHackerGameV440")
local XUiFightHackerGameV449 = XLuaUiManager.Register(XUiFightHackerGameV440, "UiFightHackerGameV449")

---@class XUiFightHackerGameV449:XUiFightHackerGameV440

--- 连线前头像底板按种类显示对应颜色（取 Head 表的 GridHeadBg），只作用于 V4.9，V4.4 逻辑不动
function XUiFightHackerGameV449:SetUiAvatar()
    XUiFightHackerGameV440.SetUiAvatar(self)

    local game = self._Control:GetGame()
    for column, avatars in pairs(self._Avatars) do
        for row, avatar in pairs(avatars) do
            local grid = game:GetGrid(column, row)
            local headBg = grid and grid:GetHeadBg()
            if headBg and headBg ~= "" then
                avatar.ImageBg:SetSprite(headBg)
            end
        end
    end
end

--- ESC 与点击"重置"按钮同效果：440 的 ESC 是直接 Close，行为树等不到小游戏胜利点击会卡死，
--- V4.9 不用 440 注册的 ESC 回调，这里换成自己的（只作用于 V4.9）
function XUiFightHackerGameV449:OnEnable(...)
    XUiFightHackerGameV440.OnEnable(self, ...)

    XScheduleManagerPro.UnSchedule(XUiFightHackerGameV440._OnCheckEscapeScheduleCb, self)
    XScheduleManagerPro.ScheduleNextFrame(XUiFightHackerGameV449._OnCheckEscapeScheduleCb, self)
end

function XUiFightHackerGameV449:OnDisable()
    XScheduleManagerPro.UnSchedule(XUiFightHackerGameV449._OnCheckEscapeScheduleCb, self)
    XUiFightHackerGameV440.OnDisable(self)
end

function XUiFightHackerGameV449:_OnCheckEscapeScheduleCb()
    if CS.UnityEngine.Input.GetKeyDown(CS.UnityEngine.KeyCode.Escape) then
        -- 只在棋盘显示期间、且没有确认弹窗时响应，避免重复弹出重置确认
        if self.PanelGame and self.PanelGame.gameObject.activeSelf
                and not XLuaUiManager.IsUiShow("UiDialog") then
            self:OnClickReset()
        end
    end
    XScheduleManagerPro.ScheduleNextFrame(XUiFightHackerGameV449._OnCheckEscapeScheduleCb, self)
end

return XUiFightHackerGameV449
