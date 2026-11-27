--- 主线任务负责显示额外信息小关卡入口的组件
---@class XUiMainLineBWPanelMessageCom: XUiNode
---@field protected _Control XMainLineBWControl
---@field Parent XUiMainLineBWPanelChapterMap
---@field private _MessageRootById table<number, UnityEngine.Transform>
---@field private _MessageRoots table<UnityEngine.Transform, boolean>
local XUiMainLineBWPanelMessageCom = XClass(XUiNode, "XUiMainLineBWPanelMessageCom")
local XUiGridMainLineBWMessage = require("XUi/XUiMainLineBW/Component/UiMainLineBWPanelMessageCom/XUiGridMainLineBWMessage")

function XUiMainLineBWPanelMessageCom:OnStart(chapterId, stageId)
    self.ChapterId = chapterId
    self.StageId = stageId

    if self.MessageGrid then
        self.MessageGrid.gameObject:SetActiveEx(false)
    end

    ---@type table<number, XUiGridMainLineBWMessage>
    self._MessageGridDict = {}
    self._MessageRootById = {}
    self._MessageRoots = {}
    self:InitGrids()
end

function XUiMainLineBWPanelMessageCom:OnEnable()
    self:Refresh()
    self._Control.MessageControl:AddEventListener(self._Control.MessageControl.EventIds.MessageStateChanged, self._OnMessageStateChangedEvent, self)
end

function XUiMainLineBWPanelMessageCom:OnDisable()
    self._Control.MessageControl:RemoveEventListener(self._Control.MessageControl.EventIds.MessageStateChanged, self._OnMessageStateChangedEvent, self)
end

--- 统一刷新入口与挂点；共享挂点只要有一个可显示入口就保持显示。
function XUiMainLineBWPanelMessageCom:Refresh()
    for root in pairs(self._MessageRoots) do
        self._MessageRoots[root] = false
    end
    local messageVisibility = {}
    for id in pairs(self._MessageGridDict) do
        local isShow = self._Control.MessageControl:CheckMessageCanShowById(id)
        messageVisibility[id] = isShow
        if isShow then
            self._MessageRoots[self._MessageRootById[id]] = true
        end
    end
    for root, isShow in pairs(self._MessageRoots) do
        root.gameObject:SetActiveEx(isShow)
    end
    for id, grid in pairs(self._MessageGridDict) do
        if messageVisibility[id] then
            grid:Open()
            grid:Refresh()
        else
            grid:Close()
        end
    end
end

function XUiMainLineBWPanelMessageCom:InitGrids()
    local messagePositionIds = self._Control.MessageControl:GetMessagePositionIdsByChapterId(self.ChapterId)
    if XTool.IsTableEmpty(messagePositionIds) then
        XLog.Error("[MainLineBW][Message配置错误]章节：" .. tostring(self.ChapterId) .. "对应的 MessagePositionIds 字段为空")
        return
    end

    if not self.MessageGrid then
        XLog.Error("[MainLineBW][UI引用错误]不存在MessageGrid节点的引用")
        return
    end

    for _, id in ipairs(messagePositionIds) do
        local uiPosIndex = self._Control.MessageControl:GetMessageUiPositionIndex(id)
        if XTool.IsNumberValidEx(uiPosIndex) then
            local uiRoot = self:_GetMessageUiRootByIndex(uiPosIndex)
            if uiRoot then
                self:_SetMessageGridWithId(id, uiRoot.transform)
            end
        end
    end
end

function XUiMainLineBWPanelMessageCom:_GetMessageUiRootByIndex(index)
    return self["MessagePos" .. index]
end

function XUiMainLineBWPanelMessageCom:_SetMessageGridWithId(id, transformRoot)
    local go = XUiHelper.Instantiate(self.MessageGrid, transformRoot)
    go.transform:SetLocalPosition(0, 0, 0)
    go.transform:SetLocalScale(1, 1, 1)
    local grid = XUiGridMainLineBWMessage.New(go, self, id)

    self._MessageGridDict[id] = grid
    self._MessageRootById[id] = transformRoot
    self._MessageRoots[transformRoot] = false
end

function XUiMainLineBWPanelMessageCom:_OnMessageStateChangedEvent(messagePosId, newState)
    self:Refresh()
end

return XUiMainLineBWPanelMessageCom
