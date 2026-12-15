--region 界面声明

local XUiPanelRaceNameplateDetailPanelNameplateDetail = require("XUi/XUiRace/NameplateDetail/XUiPanelRaceNameplateDetailPanelNameplateDetail")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceNameplateDetail : XLuaUi
---@field BtnClose XUiComponent.XUiButton
---@field PopupRoleDetails UnityEngine.RectTransform
---@field SafeAreaContentPane UnityEngine.RectTransform
---@field RoleDetailView UnityEngine.RectTransform
-- ======== AUTO FIELDS END ========
---@field private _PanelNameplateDetail XUiPanelRaceNameplateDetailPanelNameplateDetail 头衔详情面板
local XUiRaceNameplateDetail = XLuaUiManager.Register(XLuaUi, "UiRaceNameplateDetail")

--endregion 界面声明

--region 生命周期

function XUiRaceNameplateDetail:OnAwake()
    self:InitChildUis()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiRaceNameplateDetail:InitChildUis()
    self._PanelNameplateDetail = XUiPanelRaceNameplateDetailPanelNameplateDetail.New(self.PopupRoleDetails, self)
end

---@param raceTitle table 该玩家当前佩戴的赛事头衔快照
---@param isSelf boolean 是否为自己的头衔
---@param anchorRect UnityEngine.RectTransform 详情贴靠的锚点
---每次打开都会带上本次参数，故不缓存成员，避免复用实例时沿用上一次的锚点
function XUiRaceNameplateDetail:OnEnable(raceTitle, isSelf, anchorRect)
    self._PanelNameplateDetail:Open()
    self._PanelNameplateDetail:Refresh(raceTitle, isSelf, anchorRect)
end

function XUiRaceNameplateDetail:OnBtnCloseClick()
    self:Close()
end

--endregion 生命周期

--region 模块导出

return XUiRaceNameplateDetail

--endregion 模块导出