-- XUiMainSkinMenuState：主界面菜单状态机（纯 XClass，无 GO）。
-- 持 _RightMidType + IsShow* 状态查询 + OnShow* 切换编排（设状态 + 调 Anim 播菜单动画 + 广播事件）。
-- 构造注入 node(SkinNode) + anim(XUiMainSkinAnim)。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")
local XUiMainCamera = require("XUi/XUiMain/Nodes/XUiMainCamera")

local XUiMainSkinMenuState = XClass(XUiMainSkinSystem, "XUiMainSkinMenuState")

local MenuType = require("XUi/XUiMain/Components/XUiMainMenuType")

-- self.Node 由构造链上基类 XUiMainSkinSystem.Ctor(node) 自动注入（勿显式调 Super.Ctor，XClass 链已调过一次会双重调用）
function XUiMainSkinMenuState:Ctor(node, anim)
    self.Anim = anim
    self._RightMidType = MenuType.Main
end

-- ============================================================
-- 生命周期（由 SkinNode:OnEnable/OnDisable 经 _ForEachSystem 统一转发；自管 CHAT 事件订阅）
-- ============================================================

function XUiMainSkinMenuState:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_OPEN, self.OnChatOpen, self)
    XEventManager.AddEventListener(XEventId.EVENT_CHAT_CLOSE, self.OnChatClose, self)
end

function XUiMainSkinMenuState:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_OPEN, self.OnChatOpen, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_CHAT_CLOSE, self.OnChatClose, self)
end

-- 聊天进出编排：MenuState 协调 → Anim 播动画
function XUiMainSkinMenuState:OnChatOpen()
    self.Anim:PlayMainChatIn()
end

function XUiMainSkinMenuState:OnChatClose()
    self.Anim:PlayMainChatOut()
end

-- ============================================================
-- 状态查询
-- ============================================================

function XUiMainSkinMenuState:IsShowTerminal()
    -- PanelRightMidSecond 经 SkinNode 反射字段；activeInHierarchy 判可见
    local panel = self.Node.PanelRightMidSecond
    return self:GetRightMidType() == MenuType.Second
        or panel.gameObject.activeInHierarchy
end

function XUiMainSkinMenuState:IsShowCalendar()
    return self:GetRightMidType() == MenuType.Calendar
end

function XUiMainSkinMenuState:IsShowMain()
    return self:GetRightMidType() == MenuType.Main
end

-- 引导态重置主菜单（供 SkinNode:OnEnable 转发调用，不直接碰 _RightMidType）
function XUiMainSkinMenuState:ResetToMain()
    self._RightMidType = MenuType.Main
end

-- 外部强制同步菜单态（不播动画，仅设状态+广播）；供 RightMid 经 Parent:GetSystem("MenuState") 调
function XUiMainSkinMenuState:SetRightMidType(menuType)
    self._RightMidType = menuType
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self:GetRightMidType())
end

-- 当前菜单态查询
function XUiMainSkinMenuState:GetRightMidType()
    return self._RightMidType
end

-- ============================================================
-- 切换编排
-- ============================================================

function XUiMainSkinMenuState:UpdateRightMenu()
    if self:IsShowTerminal() then
        self:OnShowTerminal()
    elseif self:IsShowCalendar() then
        self:OnShowCalendar()
    else
        self:OnShowMain()
    end
end

function XUiMainSkinMenuState:OnShowMain(playAnimation)
    local prevType = self:GetRightMidType()
    if playAnimation == nil then playAnimation = self.Node.Parent.NewOpen end
    self.Anim:PlayMainEnter(prevType, playAnimation)
    self:SetRightMidType(MenuType.Main)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.Main)
end

function XUiMainSkinMenuState:OnShowTerminal(playAnimation, onTransitionEnd)
    if playAnimation == nil then playAnimation = self.Node.Parent.NewOpen end
    self.Anim:PlayTerminalEnter(playAnimation, onTransitionEnd)
    self:SetRightMidType(MenuType.Second)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.MainRightMidSecondEnter)
end

function XUiMainSkinMenuState:OnShowCalendar(playAnimation)
    if playAnimation == nil then playAnimation = self.Node.Parent.NewOpen end
    self.Anim:PlayCalendarEnter(playAnimation)
    self:SetRightMidType(MenuType.Calendar)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CAMERA_CHANGE, XUiMainCamera.CameraIndex.MainLeftCalendarEnter)
end

return XUiMainSkinMenuState
