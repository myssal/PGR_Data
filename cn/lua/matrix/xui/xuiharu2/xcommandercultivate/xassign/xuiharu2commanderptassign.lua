local XUiHaru2CommanderPtAssignPtInfo = require("XUi/XUiHaru2/XCommanderCultivate/XAssign/XUiHaru2CommanderPtAssignPtInfo")
local XUiHaru2CommanderBubblePtDetail = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePtDetail")
local XUiHaru2CommanderPtAssignGridPart = require("XUi/XUiHaru2/XCommanderCultivate/XAssign/XUiHaru2CommanderPtAssignGridPart")
local XUiHaru2CommanderPtAssignSkillDetail = require("XUi/XUiHaru2/XCommanderCultivate/XAssign/XUiHaru2CommanderPtAssignSkillDetail")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderPtAssign : XBigWorldUi
---@field BtnBack XUiComponent.XUiButtonExt
---@field BtnMainUi XUiComponent.XUiButtonExt
---@field BtnHelp XUiComponent.XUiButtonExt
---@field PanelPtInfo UnityEngine.RectTransform
---@field BtnAdd XUiComponent.XUiButton
---@field BtnReduce XUiComponent.XUiButton
---@field BtnSave XUiComponent.XUiButton
---@field TxtAvailable UnityEngine.UI.Text
---@field PanelBubblePtDetail UnityEngine.RectTransform
---@field PanelSkillDetail UnityEngine.RectTransform
---@field GridPartAssignPt UnityEngine.RectTransform
---@field Layout UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderPtAssign = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderPtAssign")

function XUiHaru2CommanderPtAssign:OnAwake()
    ---@type XCommanderVersionEntity
    self._VersionEntity = nil
    ---@type XUiHaru2CommanderPtAssignGridPart[]
    self._GridParts = {}

    self:InitChildUis()
    self:RegisterComponentListeners()

    -- 帮助按钮暂无功能，默认隐藏
    self.BtnHelp.gameObject:SetActiveEx(false)
end

function XUiHaru2CommanderPtAssign:InitChildUis()
    ---@type XUiHaru2CommanderPtAssignPtInfo
    self._PanelPtInfo = XUiHaru2CommanderPtAssignPtInfo.New(self.PanelPtInfo, self)
    ---@type XUiHaru2CommanderBubblePtDetail
    self._PanelBubblePtDetail = XUiHaru2CommanderBubblePtDetail.New(self.PanelBubblePtDetail, self)

    self._PanelBubblePtDetail:Close()

    ---@type XUiHaru2CommanderPtAssignSkillDetail
    self._PanelSkillDetail = XUiHaru2CommanderPtAssignSkillDetail.New(self.PanelSkillDetail, self)
    self._PanelSkillDetail:Close()
end

function XUiHaru2CommanderPtAssign:OnStart()
    self.BtnMainUi.gameObject:SetActiveEx(not XMVCA.XBigWorldGamePlay:IsInGame())
    self._VersionEntity = self._Control:GetCurVersionEntity()

    if not self._VersionEntity then
        return
    end

    self._VersionEntity:ClearPreview()

    self:InitGridParts()
    self:Refresh()
end

function XUiHaru2CommanderPtAssign:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.OnPeakUpdate, self)
end

function XUiHaru2CommanderPtAssign:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.OnPeakUpdate, self)
    self:StopEntryAnimationTimer()
end

function XUiHaru2CommanderPtAssign:OnDestroy()
    if self._VersionEntity then
        self._VersionEntity:ClearPreview()
    end
end

function XUiHaru2CommanderPtAssign:RegisterComponentListeners()
    self.BtnBack:AddEventListener(Handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(Handler(self, self.OnBtnMainUiClick))
    self.BtnHelp:AddEventListener(Handler(self, self.OnBtnHelpClick))
    self.BtnSave:AddEventListener(Handler(self, self.OnBtnSaveClick))
end

function XUiHaru2CommanderPtAssign:OnBtnBackClick()
    if self._VersionEntity and self._VersionEntity:HasPreviewChanged() then
        XUiManager.DialogTip(nil, XUiHelper.GetText("CommanderPtAssignExitUnsaved"), nil, nil, Handler(self, function()
            self:Close()
        end))
    else
        self:Close()
    end
end

function XUiHaru2CommanderPtAssign:OnBtnMainUiClick()
    XLuaUiManager.RunMain(true)
end

function XUiHaru2CommanderPtAssign:OnBtnHelpClick()
end

function XUiHaru2CommanderPtAssign:OnBtnSaveClick()
    if not self._VersionEntity or not self._VersionEntity:HasPreviewChanged() then
        return
    end

    local moduleLevels = {}
    local moduleEntitys = self._VersionEntity:GetModuleEntitys()

    -- 保存前记录各模块实际等级，用于保存成功后判断是否触发升级动画
    local oldLevels = {}

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in pairs(moduleEntitys) do
            moduleLevels[moduleEntity:GetModuleId()] = moduleEntity:GetPreviewLevel()
            oldLevels[moduleEntity:GetModuleId()] = moduleEntity:GetLevel()
        end
    end

    XMVCA.XCommander:RequestCommanderAllocatePeak(self._VersionEntity:GetVersionId(), moduleLevels, Handler(self, function()
        XUiManager.TipMsg(XUiHelper.GetText("CommanderPtAssignSaveSuccess"))

        -- 实际升级的卡片播放LeveUp动画
        for _, gridPart in ipairs(self._GridParts) do
            local moduleEntity = gridPart:GetModuleEntity()
            if moduleEntity and moduleEntity:GetLevel() > (oldLevels[moduleEntity:GetModuleId()] or 0) then
                gridPart:PlayAnimation("LeveUp")
            end
        end
    end))
end

---初始化部件格子（GridPartAssignPt 按模块数量克隆）
function XUiHaru2CommanderPtAssign:InitGridParts()
    local moduleEntitys = self._VersionEntity:GetModuleEntitys()

    if XTool.IsTableEmpty(moduleEntitys) then
        for i = 1, #self._GridParts do
          self._GridParts[i]:Close()
        end

        return
    end

    -- 先克隆完全部卡片再统一刷新：刷新会在卡片内产出动态子节点（属性行/点数格），边克隆边刷新会把先刷新卡片的动态子节点携带进后续克隆体
    for i, moduleEntity in ipairs(moduleEntitys) do
        local grid = self._GridParts[i]

        if not grid then
            local ui = i == 1 and self.GridPartAssignPt or XUiHelper.Instantiate(self.GridPartAssignPt, self.Layout)

            grid = XUiHaru2CommanderPtAssignGridPart.New(ui, self)
            self._GridParts[i] = grid
        end
    end

    for i, moduleEntity in ipairs(moduleEntitys) do
        local grid = self._GridParts[i]

        grid:Open()
        grid:Refresh(moduleEntity)
    end

    for i = #moduleEntitys + 1, #self._GridParts do
        self._GridParts[i]:Close()
    end

    -- 列表进场动画：间隔0.06s依次播放
    self:PlayEntryAnimations()
end

---列表进场动画：单定时器逐张错峰播放，界面关闭即停止，避免悬挂定时器持有卡片引用
function XUiHaru2CommanderPtAssign:PlayEntryAnimations()
    self:StopEntryAnimationTimer()

    self._EntryAnimGrids = {}

    for _, grid in ipairs(self._GridParts) do
        if grid:IsNodeShow() then
            grid:SetEntryAnimationHide()
            table.insert(self._EntryAnimGrids, grid)
        end
    end

    if XTool.IsTableEmpty(self._EntryAnimGrids) then
        return
    end

    self._EntryAnimIndex = 0
    self:_OnEntryAnimTick()
    XScheduleManagerPro.Schedule(self._OnEntryAnimTick, self, XScheduleManager.SECOND * 0.06, 0, XScheduleManager.SECOND * 0.06)
end

function XUiHaru2CommanderPtAssign:_OnEntryAnimTick()
    self._EntryAnimIndex = (self._EntryAnimIndex or 0) + 1

    local grid = self._EntryAnimGrids[self._EntryAnimIndex]

    if not grid then
        self:StopEntryAnimationTimer()
        return
    end

    grid:PlayEntryAnimation()
end

function XUiHaru2CommanderPtAssign:StopEntryAnimationTimer()
    XScheduleManagerPro.UnSchedule(self._OnEntryAnimTick, self)
    self._EntryAnimGrids = nil
    self._EntryAnimIndex = nil
end

function XUiHaru2CommanderPtAssign:Refresh()
    if not self._VersionEntity then
        return
    end

    self._PanelPtInfo:Refresh(self._VersionEntity)
    self:RefreshGridParts()
    self:RefreshBottom()
end

function XUiHaru2CommanderPtAssign:RefreshGridParts()
    for _, grid in ipairs(self._GridParts) do
        grid:RefreshProgress()
        grid:RefreshAttrRows()
        grid:RefreshSkills()
        grid:RefreshBtnState()
    end
end

function XUiHaru2CommanderPtAssign:RefreshBottom()
    local remainPoints = self:GetRemainPoints()
    local textKey = remainPoints > 0 and "CommanderPtAssignRemainAvailable" or "CommanderPtAssignRemainEmpty"

    self.TxtAvailable.text = XUiHelper.GetText(textKey, remainPoints)
    self.BtnSave:SetDisable(not self._VersionEntity:HasPreviewChanged())
end

---@return number 剩余可分配点数
function XUiHaru2CommanderPtAssign:GetRemainPoints()
    if not self._VersionEntity then
        return 0
    end

    return self._VersionEntity:GetPreviewRemainPoints()
end

---@param gridPart XUiHaru2CommanderPtAssignGridPart
function XUiHaru2CommanderPtAssign:OnPartAddClick(gridPart)
    local entity = gridPart:GetModuleEntity()

    if not entity then
        return
    end

    local previewLevel = entity:GetPreviewLevel()

    if previewLevel >= entity:GetMaxLevel() then
        return
    end

    if self:GetRemainPoints() < entity:GetCostPointsByLevel(previewLevel + 1) then
        return
    end

    entity:SetPreviewLevel(previewLevel + 1)
    self._PanelSkillDetail:Close()

    self:RefreshGridParts()
    self:RefreshBottom()
end

---@param gridPart XUiHaru2CommanderPtAssignGridPart
function XUiHaru2CommanderPtAssign:OnPartReduceClick(gridPart)
    local entity = gridPart._ModuleEntity

    if not entity then
        return
    end

    local previewLevel = entity:GetPreviewLevel()

    if previewLevel <= 0 then
        return
    end

    entity:SetPreviewLevel(previewLevel - 1)
    self._PanelSkillDetail:Close()

    self:RefreshGridParts()
    self:RefreshBottom()
end

---巅峰数据更新（保存返回）：清除预览并刷新
function XUiHaru2CommanderPtAssign:OnPeakUpdate()
    if self._VersionEntity then
        self._VersionEntity:ClearPreview()
    end

    self:Refresh()
end

---模块技能详情Tip
---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderPtAssign:ShowBubbleSkillDetail(skillShow, anchorRect)
    if not skillShow then
        return
    end

    self._PanelSkillDetail:Open()
    self._PanelSkillDetail:Refresh(skillShow, anchorRect)
end

---强化点发放规则Tip
---@param entity XCommanderVersionEntity
function XUiHaru2CommanderPtAssign:ShowBubblePtDetail(entity)
    self._PanelBubblePtDetail:Open()
    self._PanelBubblePtDetail:Refresh(entity)
end

return XUiHaru2CommanderPtAssign

-- ======== UI INFO BEGIN ========
--[[
# UiHaru2CommanderPtAssign UI 信息
- GameObject: `UiHaru2CommanderPtAssign`
- Hierarchy 路径: `UiHaru2CommanderPtAssign`
- 基类: XBigWorldUi

## XMVCA
- Model: `Product/Lua/Matrix/XModule/XCommander/XCommanderModel.lua`
- Control: `Product/Lua/Matrix/XModule/XCommander/XCommanderControl.lua`
- Agency: `Product/Lua/Matrix/XModule/XCommander/XCommanderAgency.lua`

## 节点树（被 UiObject 引用的物体会标注变量名）
```
UiHaru2CommanderPtAssign
└─ Animation
└─ FullScreenBackground
  └─ RawImage
└─ SafeAreaContentPane
  └─ UiBigWorldTopControlWhite
    └─ BtnBack
      └─ Normal
        └─ ImgNormalKuai
        └─ ImgIcon
        └─ Txt
      └─ PreSelect
        └─ ImgNormalKuai
        └─ ImgNormalKuai2
        └─ ImgIcon
        └─ Txt
      └─ Press
        └─ ImgNormalKuai
        └─ ImgIcon
        └─ Txt
      └─ Select
      └─ Disable
      └─ PcControlBlack
        └─ PcKeyboard
          └─ TxtPc
        └─ PcHandle
          └─ ImgHandle1
          └─ PCText
          └─ ImgHandle2
    └─ BtnMainUi
      └─ Normal
        └─ ImgNormalKuai
        └─ ImgIcon
        └─ Txt
      └─ PreSelect
        └─ ImgNormalKuai
        └─ ImgNormalKua2
        └─ ImgIcon
        └─ Txt
      └─ Press
        └─ ImgNormalKuai
        └─ ImgIcon
        └─ Txt
      └─ Select
      └─ Disable
      └─ PcControlBlack
        └─ PcKeyboard
          └─ TxtPc
        └─ PcHandle
          └─ ImgHandle1
          └─ PCText
          └─ ImgHandle2
    └─ BtnHelp
      └─ Normal
        └─ ImgNormalKuai
        └─ ImgIcon
      └─ PreSelect
        └─ ImgNormalKuai
        └─ ImgIcon
      └─ Press
        └─ ImgNormalKuai
        └─ ImgIcon
      └─ PcControlBlack
        └─ PcKeyboard
          └─ TxtPc
        └─ PcHandle
          └─ ImgHandle1
          └─ PCText
          └─ ImgHandle2
  └─ PanelPtInfo
    └─ ImgLvBg
    └─ RImgChapterLogo
    └─ GroupActiveInfo
      └─ TxtActiveTitle
      └─ TxtActiveNum
      └─ BtnAttrInfo
        └─ Nor
          └─ Image
        └─ Press
          └─ Image
    └─ GroupPtValue
      └─ Txt
      └─ TxtNextPtValue
  └─ PanelAssign
    └─ Layout
      └─ GridPartAssignPt
        └─ RImgBg
        └─ GridPart
          └─ ImgBg
          └─ ImgCowndown (被UiObject引用: ImgCowndown)
          └─ RImgPartIcon (被UiObject引用: RImgPartIcon)
          └─ TxtProgress (被UiObject引用: TxtProgress)
        └─ PanelAttr
          └─ GridAttr
            └─ TxtAttrName (被UiObject引用: TxtAttrName)
            └─ TxtAttrValue (被UiObject引用: TxtAttrValue)
        └─ BtnAdd (被UiObject引用: BtnAdd)
          └─ Normal
            └─ ImgNormal
          └─ Press
            └─ ImgNormal
          └─ Select
          └─ Disable
            └─ ImgNormal
            └─ Image1
              └─ Image2
        └─ BtnReduce (被UiObject引用: BtnReduce)
          └─ Normal
            └─ ImgNormal
          └─ Press
            └─ ImgNormal
          └─ Select
          └─ Disable
            └─ ImgNormal
            └─ Image1
        └─ TxtAssignPtNum (被UiObject引用: TxtAssignPtNum)
    └─ BtnSave (被UiObject引用: BtnSave)
      └─ Normal
        └─ ImgNormal
        └─ Txt
      └─ Press
        └─ ImgNormal
        └─ Txt
      └─ Select
      └─ Disable
        └─ Image
        └─ Txt
      └─ Red
        └─ Red
          └─ Image2
          └─ Image1
          └─ Animation
            └─ AnimEnable
    └─ PanelAvailablePt
      └─ ImgBg
      └─ GroupTxt
        └─ TxtAvailableTitle (被UiObject引用: TxtAvailableTitle)
        └─ TxtAvailable (被UiObject引用: TxtAvailable)
  └─ PanelBubblePtDetail
    └─ BtnDetailClose
    └─ BubbleDetail
      └─ TxtNextPt
      └─ Spacing
      └─ SliderExp
        └─ Background
          └─ Image
        └─ Fill Area
          └─ Fill
      └─ Spacing
      └─ UiTxtDesc
  └─ Dark
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `BtnBack` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnBack` |
| `BtnMainUi` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnMainUi` |
| `BtnHelp` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnHelp` |
| `PanelPtInfo` | RectTransform | `SafeAreaContentPane/PanelPtInfo` |
| `ImgCowndown` | Image | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/GridPart/ImgCowndown` |
| `RImgPartIcon` | RawImage | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/GridPart/RImgPartIcon` |
| `TxtProgress` | Text | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/GridPart/TxtProgress` |
| `TxtAttrName` | Text | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/PanelAttr/GridAttr/TxtAttrName` |
| `TxtAttrValue` | Text | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/PanelAttr/GridAttr/TxtAttrValue` |
| `BtnAdd` | XUiButton | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/BtnAdd` |
| `BtnReduce` | XUiButton | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/BtnReduce` |
| `TxtAssignPtNum` | Text | `SafeAreaContentPane/PanelAssign/Layout/GridPartAssignPt/TxtAssignPtNum` |
| `BtnSave` | XUiButton | `SafeAreaContentPane/PanelAssign/BtnSave` |
| `TxtAvailableTitle` | Text | `SafeAreaContentPane/PanelAssign/PanelAvailablePt/GroupTxt/TxtAvailableTitle` |
| `TxtAvailable` | Text | `SafeAreaContentPane/PanelAssign/PanelAvailablePt/GroupTxt/TxtAvailable` |
| `PanelBubblePtDetail` | RectTransform | `SafeAreaContentPane/PanelBubblePtDetail` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `PanelPtInfo` | `PanelPtInfo` |
| `PanelBubblePtDetail` | `PanelBubblePtDetail` |
]]
-- ======== UI INFO END ========

