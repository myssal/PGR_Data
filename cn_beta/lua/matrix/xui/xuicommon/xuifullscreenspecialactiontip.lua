---@class XUiFullScreenSpecialActionTip : XLuaUi
local XUiFullScreenSpecialActionTip = XLuaUiManager.Register(XLuaUi, "UiFullScreenSpecialActionTip")
XLuaUiManager.Register(XUiFullScreenSpecialActionTip, "UiFullScreenPhotograph")

---@param specialActionConfig XTableSignBoardSpecialAction
---@param playActionCb function
---@param isShowBreakMask boolean|nil
function XUiFullScreenSpecialActionTip:OnStart(specialActionConfig, playActionCb, isShowBreakMask)
    self.SpecialActionConfig = specialActionConfig
    self.PlayActionCb = playActionCb

    self.BtnMask.gameObject:SetActiveEx(isShowBreakMask == true)
    XUiHelper.RegisterClickEvent(self, self.BtnMask, self.OnBtnMaskClick)
    XUiHelper.RegisterClickEvent(self, self.BtnSpecial1, self.OnBtnSpecial1Click)
    XUiHelper.RegisterClickEvent(self, self.BtnSpecial2, self.OnBtnSpecial2Click)

    self:RefreshButtons()
end

function XUiFullScreenSpecialActionTip:RefreshButtons()
    local config = self.SpecialActionConfig
    if not config then
        return
    end

    if not string.IsNilOrEmpty(config.ActionPath[1]) then
        self.BtnSpecial1:SetRawImage(config.ActionPath[1])
    end

    if not string.IsNilOrEmpty(config.ActionPath[2]) then
        self.BtnSpecial2:SetRawImage(config.ActionPath[2])
    end
end

function XUiFullScreenSpecialActionTip:OnBtnMaskClick()
    -- 由当前承载看板动作的界面负责停止动作、恢复站姿与 UI，并在流程内关闭本界面
    XEventManager.DispatchEvent(XEventId.EVENT_ROLE_ACTION_UIANIM_BREAK)
end

function XUiFullScreenSpecialActionTip:OnBtnSpecial1Click()
    self:PlayAction(1)
end

function XUiFullScreenSpecialActionTip:OnBtnSpecial2Click()
    self:PlayAction(2)
end

---@param index number
function XUiFullScreenSpecialActionTip:PlayAction(index)
    local config = self.SpecialActionConfig
    local actionId = config and config.ActionId[index]
    if not XTool.IsNumberValid(actionId) or not self.PlayActionCb then
        return
    end

    local playActionCb = self.PlayActionCb
    self:Close()
    playActionCb(actionId)
end

return XUiFullScreenSpecialActionTip
