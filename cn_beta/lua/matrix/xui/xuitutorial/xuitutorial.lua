local XUiFightTutorial = require("XUi/XUiFightTutorial/XUiFightTutorial")
local XUiFightTutorialDynamicTable = require("XUi/XUiFightTutorial/XUiFightTutorialDynamicTable")
local XUiFightTutorialTabGrid = require("XUi/XUiFightTutorial/XUiFightTutorialTabGrid")
local XUiTutorialDynamicGrid = require("XUi/XUiTutorial/XUiTutorialDynamicGrid")

---@class XUiTutorial : XUiFightTutorial
local XUiTutorial = XLuaUiManager.Register(XUiFightTutorial, "UiTutorial")

function XUiTutorial:OnAwake()
    self.PanelNr.gameObject:SetActiveEx(false)
    self.BtnCloseDetail.CallBack = handler(self, self.OnBtnBackClick)
    self.PanelBtn1.CallBack = handler(self, self.OnBtnLastClick)
    self.PanelBtn2.CallBack = handler(self, self.OnBtnNextClick)
    self.UiFightTutorialDynamicTable = XUiFightTutorialDynamicTable.New(
        self,
        self.PanelTutorial,
        XUiTutorialDynamicGrid
    )
end

function XUiTutorial:OnEnable(templateId)
    if not XTool.UObjIsNil(self.AnimEnable) then
        self.AnimEnable:Stop()
        self.AnimEnable:Play()
    end

    local configAgency = XMVCA:GetAgency(ModuleId.XUiFightTutorial)
    local config = configAgency:GetConfig(templateId)
    local content = {}
    local index = 1
    for configIndex in pairs(config.Titles) do
        if config.Titles[configIndex] then
            content[index] = {
                Title = config.Titles[configIndex],
                Content = config.Contents[configIndex],
                AssetType = config.AssetTypes[configIndex],
                AssetPath = config.AssetPaths[configIndex],
            }
            index = index + 1
        end
    end

    self.MaxIndex = #content
    self.Tab.gameObject:SetActiveEx(self.MaxIndex > 1)
    self.TabGrid.gameObject:SetActiveEx(true)
    self.TabList = {}
    for tabIndex = 1, self.MaxIndex do
        local tabObject = CS.UnityEngine.GameObject.Instantiate(self.TabGrid, self.Tab)
        self.TabList[tabIndex] = XUiFightTutorialTabGrid.New(tabObject)
    end

    self.TabGrid.gameObject:SetActiveEx(false)
    self.BtnCloseDetail.gameObject:SetActiveEx(false)
    self.CurrentIndex = 0
    self.UiFightTutorialDynamicTable:RefreshList(content, self.CurrentIndex, true)
end

function XUiTutorial:OnDisable()
    if self.TabList then
        for _, tabGrid in pairs(self.TabList) do
            tabGrid:Destroy()
        end
    end

    self.TabList = nil

    if not XTool.UObjIsNil(self.AnimEnable) then
        self.AnimEnable.time = 0
        self.AnimEnable:Evaluate()
        self.AnimEnable:Stop()
    end
end

return XUiTutorial
