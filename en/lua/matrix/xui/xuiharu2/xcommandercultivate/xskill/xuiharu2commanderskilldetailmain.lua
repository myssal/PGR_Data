local XUiHaru2CommanderSkillDetailMainSkillType = require("XUi/XUiHaru2/XCommanderCultivate/XSkill/XUiHaru2CommanderSkillDetailMainSkillType")
local XUiHaru2CommanderSkillDetailMainBonusSkill = require("XUi/XUiHaru2/XCommanderCultivate/XSkill/XUiHaru2CommanderSkillDetailMainBonusSkill")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillDetailMain : XLuaUi
---@field BtnBack XUiComponent.XUiButtonExt
---@field BtnMainUi XUiComponent.XUiButtonExt
---@field BtnHelp XUiComponent.XUiButtonExt
---@field GridChooseSkill UnityEngine.RectTransform
---@field TxtSkillName UnityEngine.UI.Text
---@field RImgCoreSkill UnityEngine.UI.RawImage
---@field RImgIcon UnityEngine.UI.RawImage
---@field RImgVideoPlayer XVideoPlayerUGUI
---@field TxtPreviewSkillDesc UnityEngine.UI.Text
---@field PanelBonusSkill UnityEngine.RectTransform
---@field BtnSkillTabGroup XUiButtonGroup
---@field BtnSkill XUiComponent.XUiButton
---@field GridSkillType UnityEngine.RectTransform
---@field TypeList UnityEngine.RectTransform
---@field PanelBonusContent UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillDetailMain = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderSkillDetailMain")

function XUiHaru2CommanderSkillDetailMain:OnAwake()
    ---@type number 当前选中的主动技id
    self._CurSkillId = 0
    ---@type XUiHaru2CommanderSkillDetailMainBonusSkill[]
    self._BonusSkillPanels = {}
    ---@type XUiHaru2CommanderSkillDetailMainSkillType[]
    self._SkillTags = {}
    ---@type XUiComponent.XUiButton[]
    self._Tabs = {}

    self._CurrentSelect = 0

    -- 帮助按钮暂无功能，默认隐藏
    self.BtnHelp.gameObject:SetActiveEx(false)

    self:RegisterComponentListeners()
end

---@param defaultSkillId number|nil 打开时选中的主动技id
function XUiHaru2CommanderSkillDetailMain:OnStart(defaultSkillId)
    self.BtnMainUi.gameObject:SetActiveEx(not XMVCA.XBigWorldGamePlay:IsInGame())
    self._CurSkillId = self:_GetValidSkillId(defaultSkillId)

    self:RefreshSkillTabList()
end

function XUiHaru2CommanderSkillDetailMain:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.OnDataUpdate, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)
end

function XUiHaru2CommanderSkillDetailMain:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.OnDataUpdate, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)

    self:_StopVideo()
end

function XUiHaru2CommanderSkillDetailMain:OnDestroy()
end

function XUiHaru2CommanderSkillDetailMain:RegisterComponentListeners()
    self.BtnBack:AddEventListener(Handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(Handler(self, self.OnBtnMainUiClick))
    self.BtnHelp:AddEventListener(Handler(self, self.OnBtnHelpClick))
end

function XUiHaru2CommanderSkillDetailMain:OnBtnBackClick()
    self:Close()
end

function XUiHaru2CommanderSkillDetailMain:OnBtnMainUiClick()
    XLuaUiManager.RunMain(true)
end

function XUiHaru2CommanderSkillDetailMain:OnBtnHelpClick()
end

function XUiHaru2CommanderSkillDetailMain:OnBtnSkillTabGroupClick(index)
    if self._CurrentSelect == index then
        return
    end

    local skillEntitys = self._Control:GetSkillEntitys()
    local skillEntity = skillEntitys[index]

    if skillEntity and not skillEntity:IsUnlocked() then
        XUiManager.TipMsg(skillEntity:GetUnlockConditionDesc())
        return
    end

    if skillEntity then
        self._CurSkillId = skillEntity:GetSkillId()
    end

    self._CurrentSelect = index
    self:RefreshSkillDetail()
end

function XUiHaru2CommanderSkillDetailMain:OnDataUpdate()
    self._CurSkillId = self:_GetValidSkillId(self._CurSkillId)

    self:RefreshSkillTabList()
    self:RefreshSkillDetail()
end

function XUiHaru2CommanderSkillDetailMain:OnSkillUnlock()
    self:RefreshSkillTabList()
    self:RefreshSkillDetail()
end

---刷新主动技页签列表（数据源直接传实体列表，选中态由格子从界面读取，避免每行构建数据表）
function XUiHaru2CommanderSkillDetailMain:RefreshSkillTabList()
    local skillEntitys = self._Control:GetSkillEntitys()

    if XTool.IsTableEmpty(skillEntitys) then
        for i = 1, #self._Tabs do
            self._Tabs[i].gameObject:SetActiveEx(false)
        end

        return
    end

    local buttons = {}
    local selectIndex = 1

    for i, skillEntity in ipairs(skillEntitys) do
        local tab = self._Tabs[i]

        if not tab then
            tab = i == 1 and self.BtnSkill or XUiHelper.Instantiate(self.BtnSkill, self.BtnSkillTabGroup.transform)

            self._Tabs[i] = tab
        end

        table.insert(buttons, tab)
        tab.gameObject:SetActiveEx(true)
        tab:SetDisable(not skillEntity:IsUnlocked())
        tab:SetRawImage(skillEntity:GetIcon())

        -- 罗马角标：按已激活阶数显示（0阶隐藏）；贴图读Const表，未配置保持预制体默认图
        local stage = skillEntity:GetActiveStage()

        tab:SetSpriteVisible(stage > 0)

        if stage > 0 then
            local levelIcon = self._Control:GetBonusSkillStageIcon(stage)

            if not string.IsNilOrEmpty(levelIcon) then
                tab:SetSprite(levelIcon)
            end
        end

        if skillEntity:GetSkillId() == self._CurSkillId then
            selectIndex = i
        end
    end

    for i = #buttons + 1, #self._Tabs do
        self._Tabs[i].gameObject:SetActiveEx(false)
    end

    self.BtnSkillTabGroup:Init(buttons, Handler(self, self.OnBtnSkillTabGroupClick))
    self.BtnSkillTabGroup:SelectIndex(selectIndex)
end

---刷新技能详情内容
function XUiHaru2CommanderSkillDetailMain:RefreshSkillDetail()
    local skillEntity = self._Control:GetSkillEntityById(self._CurSkillId)

    if not skillEntity then
        return
    end

    self.TxtSkillName.text = skillEntity:GetName()
    self.TxtPreviewSkillDesc.text = XUiHelper.ReplaceTextNewLine(skillEntity:GetDesc())

    local icon = skillEntity:GetIcon()
    local coreIcon = skillEntity:GetCoreIcon()

    if not string.IsNilOrEmpty(icon) then
        self.RImgIcon:SetImage(icon)
    end
    if not string.IsNilOrEmpty(coreIcon) then
        self.RImgCoreSkill:SetImage(coreIcon)
    end

    self:_PlayVideo(skillEntity:GetVideoId())
    self:RefreshBonusSkillList(skillEntity)
    self:RefreshTagList(skillEntity)
end

---刷新加成技列表（按阶级顺序依次罗列）
---@param skillEntity XCommanderSkillEntity
function XUiHaru2CommanderSkillDetailMain:RefreshBonusSkillList(skillEntity)
    local bonusEntitys = skillEntity:GetBonusSkillEntitys()

    if XTool.IsTableEmpty(bonusEntitys) then
        -- 节点统一Close保证生命周期；模板从未生成过节点时直接隐藏
        if XTool.IsTableEmpty(self._BonusSkillPanels) then
            self.PanelBonusSkill.gameObject:SetActiveEx(false)
        else
            for _, panel in ipairs(self._BonusSkillPanels) do
                panel:Close()
            end
        end

        return
    end

    for i, bonusEntity in ipairs(bonusEntitys) do
        local panel = self._BonusSkillPanels[i]

        if not panel then
            local ui = i == 1 and self.PanelBonusSkill or XUiHelper.Instantiate(self.PanelBonusSkill, self.PanelBonusContent)

            panel = XUiHaru2CommanderSkillDetailMainBonusSkill.New(ui, self)
            self._BonusSkillPanels[i] = panel
        end

        panel:Open()
        panel:Refresh(bonusEntity)
    end

    for i = #bonusEntitys + 1, #self._BonusSkillPanels do
        self._BonusSkillPanels[i]:Close()
    end
end

---刷新加成技列表（按阶级顺序依次罗列）
---@param skillEntity XCommanderSkillEntity
function XUiHaru2CommanderSkillDetailMain:RefreshTagList(skillEntity)
    local tags = skillEntity:GetTags()

    if XTool.IsTableEmpty(tags) then
          for _, tag in ipairs(self._SkillTags) do
              tag:Close()
          end

        return
    end

    for i, tag in ipairs(tags) do
        local grid = self._SkillTags[i]

        if not grid then
            local ui = i == 1 and self.GridSkillType or XUiHelper.Instantiate(self.GridSkillType, self.TypeList)

            grid = XUiHaru2CommanderSkillDetailMainSkillType.New(ui, self)
            self._SkillTags[i] = grid
        end

        grid:Open()
        grid:Refresh(tag)
    end

    for i = #tags + 1, #self._SkillTags do
        self._SkillTags[i]:Close()
    end
end

---@return number 有效的主动技id（无效时取第一个主动技）
function XUiHaru2CommanderSkillDetailMain:_GetValidSkillId(skillId)
    if XTool.IsNumberValid(skillId) and self._Control:GetSkillEntityById(skillId) then
        return skillId
    end

    local skillEntitys = self._Control:GetSkillEntitys()

    if not XTool.IsTableEmpty(skillEntitys) then
        return skillEntitys[1]:GetSkillId()
    end

    return 0
end

---@param videoId number
function XUiHaru2CommanderSkillDetailMain:_PlayVideo(videoId)
    if not XTool.IsNumberValid(videoId) then
        return
    end

    self.RImgVideoPlayer:SetInfoByVideoId(videoId)
    self.RImgVideoPlayer:Prepare()
end

function XUiHaru2CommanderSkillDetailMain:_StopVideo()
    if self.RImgVideoPlayer then
        self.RImgVideoPlayer:Stop()
    end
end

return XUiHaru2CommanderSkillDetailMain

-- ======== UI INFO BEGIN ========
--[[
# UiHaru2CommanderSkillDetailMain UI 信息
- GameObject: `UiHaru2CommanderSkillDetailMain`
- Hierarchy 路径: `UiHaru2CommanderSkillDetailMain`
- 基类: XBigWorldUi

## XMVCA
- Model: `Product/Lua/Matrix/XModule/XCommander/XCommanderModel.lua`
- Control: `Product/Lua/Matrix/XModule/XCommander/XCommanderControl.lua`
- Agency: `Product/Lua/Matrix/XModule/XCommander/XCommanderAgency.lua`

## 节点树（被 UiObject 引用的物体会标注变量名）
```
UiHaru2CommanderSkillDetailMain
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
  └─ PanelSkillTab
    └─ Scroll View (被UiObject引用: DTNSkillTab)
      └─ Viewport
        └─ Content
          └─ GridSkillTab
            └─ UiBigWorldGridMainSkill
              └─ ImgNextTarget
              └─ ImgNor
              └─ RImgSkillIcon
              └─ Image
                └─ ImgBg
                └─ ImgIcon
              └─ PanelLock
                └─ ImgBlackMask
                └─ ImgLock
              └─ PanelCanActivate
              └─ TagNext
                └─ Bg
                └─ TxtNext
              └─ ImgSelect
              └─ Red
                └─ Image2
                └─ Image1
                └─ Animation
                  └─ AnimEnable
  └─ PanelSkillinfo (被UiObject引用: PanelSkillinfo)
    └─ PanelTitle (被UiObject引用: PanelTitle)
      └─ ItemChooseSkill
        └─ ImgNextTarget
        └─ ImgNor
        └─ RImgSkillIcon
        └─ Image
          └─ ImgBg
          └─ ImgIcon
        └─ PanelLock
          └─ ImgBlackMask
          └─ ImgLock
        └─ PanelCanActivate
        └─ TagNext
          └─ Bg
          └─ TxtNext
        └─ ImgSelect
        └─ Red
          └─ Image2
          └─ Image1
          └─ Animation
            └─ AnimEnable
      └─ TxtSkillName (被UiObject引用: TxtSkillName)
      └─ PanelSkillType (被UiObject引用: PanelSkillType)
        └─ Image
        └─ TxtSkillType (被UiObject引用: TxtSkillType)
      └─ Img_Line
    └─ Scroll ViewSkillDec (被UiObject引用: SViewSkillDec)
      └─ Viewport
        └─ Content (被UiObject引用: PanelSkillContent)
          └─ GridSkillDec (被UiObject引用: PanelSkillDesc)
            └─ PanelCoreskill (被UiObject引用: PanelCoreSkill)
              └─ ImgCoreSkill (被UiObject引用: RImgCoreSkill)
            └─ PanelPreviewSkillDec (被UiObject引用: PanelPreviewSkillDesc)
              └─ VideoPreviewSkill
                └─ Mask
                  └─ VideoPlayer (被UiObject引用: RImgVideoPlayer)
                  └─ FxScreenNoise
                    └─ Noise_a
                      └─ Noise2_1
              └─ TxtPreviewSkillDec (被UiObject引用: TxtPreviewSkillDec)
            └─ PanellBonusSkill (被UiObject引用: PanelBonusSkill)
              └─ ImgBg
              └─ ImgIconBg
              └─ RawImage (被UiObject引用: RImgIcon)
              └─ TxtBonusSkillName (被UiObject引用: TxtBonusSkillName)
              └─ TxtBonusSkillDec (被UiObject引用: TxtBonusSkillDesc)
              └─ TxtActive (被UiObject引用: TxtActive)
      └─ Scrollbar
        └─ Handle
  └─ Dark
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `BtnBack` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnBack` |
| `BtnMainUi` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnMainUi` |
| `BtnHelp` | XUiButtonExt | `SafeAreaContentPane/UiBigWorldTopControlWhite/BtnHelp` |
| `DTNSkillTab` | XDynamicTableNormal | `SafeAreaContentPane/PanelSkillTab/Scroll View` |
| `GridSkillTab` | DynamicGrid | `SafeAreaContentPane/PanelSkillTab/Scroll View/Viewport/Content/GridSkillTab` |
| `PanelSkillinfo` | RectTransform | `SafeAreaContentPane/PanelSkillinfo` |
| `PanelTitle` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/PanelTitle` |
| `GridChooseSkill` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/PanelTitle/ItemChooseSkill` |
| `TxtSkillName` | Text | `SafeAreaContentPane/PanelSkillinfo/PanelTitle/TxtSkillName` |
| `TxtSkillType` | Text | `SafeAreaContentPane/PanelSkillinfo/PanelTitle/PanelSkillType/TxtSkillType` |
| `PanelSkillType` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/PanelTitle/PanelSkillType` |
| `SViewSkillDec` | ScrollRect | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec` |
| `PanelSkillContent` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content` |
| `PanelSkillDesc` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec` |
| `PanelCoreSkill` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanelCoreskill` |
| `RImgCoreSkill` | RawImage | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanelCoreskill/ImgCoreSkill` |
| `PanelPreviewSkillDesc` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanelPreviewSkillDec` |
| `RImgVideoPlayer` | XVideoPlayerUGUI | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanelPreviewSkillDec/VideoPreviewSkill/Mask/VideoPlayer` |
| `TxtPreviewSkillDec` | Text | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanelPreviewSkillDec/TxtPreviewSkillDec` |
| `PanelBonusSkill` | RectTransform | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanellBonusSkill` |
| `RImgIcon` | RawImage | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanellBonusSkill/RawImage` |
| `TxtBonusSkillName` | Text | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanellBonusSkill/TxtBonusSkillName` |
| `TxtBonusSkillDesc` | Text | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanellBonusSkill/TxtBonusSkillDec` |
| `TxtActive` | Text | `SafeAreaContentPane/PanelSkillinfo/Scroll ViewSkillDec/Viewport/Content/GridSkillDec/PanellBonusSkill/TxtActive` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `GridSkillTab` | `GridSkillTab` |
| `GridChooseSkill` | `ItemChooseSkill` |
]]
-- ======== UI INFO END ========

