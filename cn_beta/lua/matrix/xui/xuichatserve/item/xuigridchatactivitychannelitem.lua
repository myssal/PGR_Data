--region 定义

---活动聊天子频道选单格子。
---复用世界频道格子的prefab接口，但不带世界频道的招募/回归分支与频道5屏蔽偏移，
---活动频道也不下发在线人数，第三组文案固定留空。
---@class XUiGridChatActivityChannelItem
---@field GameObject UnityEngine.GameObject 格子根节点
---@field Transform UnityEngine.Transform 格子根节点变换
---@field GridChannelItem XUiComponent 频道格子prefab组件，由InitUiObject填充
---@field UiRoot table 界面根节点
local XUiGridChatActivityChannelItem = XClass(nil, "XUiGridChatActivityChannelItem")
local XUiButtonState = CS.UiButtonState

--endregion 定义

--region 初始化

function XUiGridChatActivityChannelItem:Ctor(ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform

    XTool.InitUiObject(self)
end

function XUiGridChatActivityChannelItem:Init(uiRoot)
    self.UiRoot = uiRoot
end

--endregion 初始化

--region 数据刷新

---@param itemData table 含ChannelId(string)、GroupId、Index(组内序号)、IsSelected
function XUiGridChatActivityChannelItem:SetItemData(itemData)
    self.GridChannelItem:SetNameByGroup(0, CS.XTextManager.GetText("ChannelLabel"))
    --活动频道Id是字符串，不适合直接显示，改用组内序号
    self.GridChannelItem:SetNameByGroup(1, tostring(itemData.Index))
    --活动频道不下发在线人数
    self.GridChannelItem:SetNameByGroup(2, "")

    local isCurrentChannel = itemData.ChannelId == XDataCenter.ChatManager.GetActivityChatChannelId(itemData.GroupId)
    self.GridChannelItem:ShowTag(isCurrentChannel)
    self:SetChannelSelected(itemData.IsSelected)
end

function XUiGridChatActivityChannelItem:SetChannelSelected(isSelected)
    local btnState = isSelected and XUiButtonState.Select or XUiButtonState.Normal
    self.GridChannelItem:SetButtonState(btnState)
end

--endregion 数据刷新

--region 模块导出

return XUiGridChatActivityChannelItem

--endregion 模块导出
