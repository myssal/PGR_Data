local XUiPanelAsset = require("XUi/XUiCommon/XUiPanelAsset")
local XUiMainBattery = require("XUi/XUiMain/Nodes/XUiMainBattery")

local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
---@class XUiMainRightTop : XUiMainPanelBase
local XUiMainRightTop = XClass(XUiMainPanelBase, "XUiMainRightTop")

function XUiMainRightTop:OnStart(rootUi)
    ---@type XUiMain
    self.RootUi = rootUi
    -- 电量功能（显示/状态/特效时间线/限时道具提示）拆到 XUiMainBattery 子节点自治
    ---@type XUiMainBattery
    self.Battery = XUiMainBattery.New(self.Transform, self, rootUi)

    -- PanelAsset 需持有实例：加号点击回调由 XUiPanelAsset.AutoAddListener 注册，
    -- 不持有会被 GC 回收，主界面黑卡/血清/螺母埋点(21/22/23)失去唯一可达路径
    ---@type XUiPanelAsset
    self._PanelAsset = XUiPanelAsset.New(self, self.PanelAsset, XDataCenter.ItemManager.ItemId.FreeGem, XDataCenter.ItemManager.ItemId.ActionPoint, XDataCenter.ItemManager.ItemId.Coin)
end

function XUiMainRightTop:OnNotify(evt)
end

return XUiMainRightTop
