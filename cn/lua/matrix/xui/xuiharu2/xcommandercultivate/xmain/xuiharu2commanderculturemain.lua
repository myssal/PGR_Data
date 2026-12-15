local XUiHaru2CommanderCultureMainBaseLv = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XUiHaru2CommanderCultureMainBaseLv")
local XUiHaru2CommanderCultureMainSpecialEnhance = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XUiHaru2CommanderCultureMainSpecialEnhance")
local XUiHaru2CommanderBubblePtDetail = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderBubblePtDetail")
local XUiHaru2CommanderCultureMainBubblePartDetail = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XBubble/XUiHaru2CommanderCultureMainBubblePartDetail")
local XUiHaru2CommanderCultureMainAttrInfoDetail = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XBubble/XUiHaru2CommanderCultureMainAttrInfoDetail")
local XUiHaru2CommanderCultureMainBubbleRewardDetail = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XBubble/XUiHaru2CommanderCultureMainBubbleRewardDetail")
local XUiHaru2CommanderSceneHelper = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderSceneHelper")
local XUiHaru2CommanderCultureMainSkillDetail = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XBubble/XUiHaru2CommanderCultureMainSkillDetail")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMain : XLuaUi
---@field BtnMainUi XUiComponent.XUiButtonExt
---@field BtnHelp XUiComponent.XUiButtonExt
---@field PanelTab UnityEngine.RectTransform
---@field BtnTabsGroup XUiButtonGroup
---@field BtnTog0 XUiComponent.XUiButton
---@field BtnTog1 XUiComponent.XUiButton
---@field BtnSkin XUiComponent.XUiButton
---@field BtnBack XUiComponent.XUiButtonExt
---@field BtnReward XUiComponent.XUiButton
---@field PanelBaseLv UnityEngine.RectTransform
---@field PanelSpecialEnhance UnityEngine.RectTransform
---@field PanelBubblePtDetail UnityEngine.RectTransform
---@field PanelBubblePartDetail UnityEngine.RectTransform
---@field PanelBubbleRewardDetail UnityEngine.RectTransform
---@field PanelAttrInfoDetail UnityEngine.RectTransform
---@field PanelSkillDetail UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMain = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderCultureMain")

local TagIndex = {
    Normal = 1,
    Special = 2,
}

-- 子界面（弹窗形式，不自带3D场景）的镜头类型：打开时由主界面播对应镜头动画并隐藏主界面内容
local function GetSubUiCameraType(uiName)
    if uiName == "UiHaru2CommanderSkillEnhanceMain" or uiName == "UiHaru2CommanderSkillDetailMain" then
        return XUiHaru2CommanderSceneHelper.CameraType.Skill
    elseif uiName == "UiHaru2CommanderPtAssign" then
        return XUiHaru2CommanderSceneHelper.CameraType.PtAssign
    end
end

function XUiHaru2CommanderCultureMain:OnAwake()
    self._BtnTogs = {
        self.BtnTog0,
        self.BtnTog1,
    }

    self._CurrentIndex = 0

    self.PanelBaseLv.gameObject:SetActiveEx(true)
    self.PanelSpecialEnhance.gameObject:SetActiveEx(false)

    -- 帮助按钮暂无功能，默认隐藏
    self.BtnHelp.gameObject:SetActiveEx(false)

    self:InitChildUis()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderCultureMain:InitChildUis()
    ---@type XUiHaru2CommanderCultureMainBaseLv
    self._PanelBaseLv = XUiHaru2CommanderCultureMainBaseLv.New(self.PanelBaseLv, self)
    ---@type XUiHaru2CommanderCultureMainSpecialEnhance
    self._PanelSpecialEnhance = XUiHaru2CommanderCultureMainSpecialEnhance.New(self.PanelSpecialEnhance, self)
    ---@type XUiHaru2CommanderBubblePtDetail
    self._PanelBubblePtDetail = XUiHaru2CommanderBubblePtDetail.New(self.PanelBubblePtDetail, self)
    ---@type XUiHaru2CommanderCultureMainBubblePartDetail
    self._PanelBubblePartDetail = XUiHaru2CommanderCultureMainBubblePartDetail.New(self.PanelBubblePartDetail, self)
    ---@type XUiHaru2CommanderCultureMainBubbleRewardDetail
    self._PanelBubbleRewardDetail = XUiHaru2CommanderCultureMainBubbleRewardDetail.New(self.PanelBubbleRewardDetail, self)
    ---@type XUiHaru2CommanderCultureMainAttrInfoDetail
    self._PanelAttrInfoDetail = XUiHaru2CommanderCultureMainAttrInfoDetail.New(self.PanelAttrInfoDetail, self)
    self._PanelAttrInfoDetail:Close()
    ---@type XUiHaru2CommanderCultureMainSkillDetail
    self._PanelSkillDetail = XUiHaru2CommanderCultureMainSkillDetail.New(self.PanelSkillDetail, self)
    self._PanelSkillDetail:Close()
end

function XUiHaru2CommanderCultureMain:OnStart()
    self.BtnMainUi.gameObject:SetActiveEx(not XMVCA.XBigWorldGamePlay:IsInGame())
    self.BtnReward:ShowReddot(false)
    self:InitScene3D()
    self:RefreshUi()
end

---初始化3D场景：加载指挥官模型，并切换到默认页（基础等级）相机
function XUiHaru2CommanderCultureMain:InitScene3D()
    if XTool.UObjIsNil(self.UiModelGo) then
        return
    end

    self._SceneHelper = XUiHaru2CommanderSceneHelper.New(self.UiModelGo, self._Control)
    self._SceneHelper:LoadCommanderModel()
    self._SceneHelper:SwitchCamera(XUiHaru2CommanderSceneHelper.CameraType.BaseLv)
    self._SceneHelper:PlayStartAnimation()
end

---切换到当前页签对应的虚拟相机
function XUiHaru2CommanderCultureMain:_SwitchTabCamera()
    if not self._SceneHelper then
        return
    end

    self._SceneHelper:SwitchCamera(self._CurrentIndex == TagIndex.Special
            and XUiHaru2CommanderSceneHelper.CameraType.SpecialEnhance
            or XUiHaru2CommanderSceneHelper.CameraType.BaseLv)
end

---主界面内容显隐（子界面打开时隐藏；两个内容面板按当前页签恢复）
function XUiHaru2CommanderCultureMain:_SetContentShow(isShow)
    if isShow then
        if self._CurrentIndex == TagIndex.Special then
            self._PanelSpecialEnhance:Open()
        else
            self._PanelBaseLv:Open()
        end
    else
        self._PanelBaseLv:Close()
        self._PanelSpecialEnhance:Close()
    end

    self.PanelTab.gameObject:SetActiveEx(isShow)
    self.BtnBack.gameObject:SetActiveEx(isShow)
    self.BtnMainUi.gameObject:SetActiveEx(isShow and not XMVCA.XBigWorldGamePlay:IsInGame())
    self.BtnSkin.gameObject:SetActiveEx(isShow)
    self.BtnReward.gameObject:SetActiveEx(isShow)

    if isShow then
        -- 恢复时重算条件显隐的按钮（BtnSkin/BtnReward等）
        self:RefreshUi()
    end
end

-- region 子界面（弹窗）开关联动

---打开子界面（弹窗）：隐藏主界面内容并播对应镜头Enable动画，子界面关闭后恢复
function XUiHaru2CommanderCultureMain:OpenSubUi(uiName, ...)
    local cameraType = GetSubUiCameraType(uiName)

    if not cameraType then
        XLuaUiManager.Open(uiName, ...)
        return
    end

    -- 子界面可嵌套（强化→详情由强化界面内部打开，相机一致，无需重复处理），只在首个子界面打开时隐藏内容
    self._SubUiCount = (self._SubUiCount or 0) + 1

    if self._SubUiCount == 1 then
        -- 关掉可能开着的气泡Tip
        self._PanelBubblePtDetail:Close()
        self._PanelBubblePartDetail:Close()
        self._PanelBubbleRewardDetail:Close()
        self._PanelAttrInfoDetail:Close()
        self._PanelSkillDetail:Close()

        self:_SetContentShow(false)

        self._SubUiCameraType = cameraType

        -- 技能详情保持当前镜头，不播主界面的镜头切换动画
        if uiName == "UiHaru2CommanderSkillDetailMain" then
            self._SubUiCameraType = nil
        end

        -- 进入子界面播对应镜头Enable动画
        if self._SceneHelper and self._SubUiCameraType then
            if self._SubUiCameraType == XUiHaru2CommanderSceneHelper.CameraType.Skill then
                self._SceneHelper:PlayCameraSkillEnable()
            elseif self._SubUiCameraType == XUiHaru2CommanderSceneHelper.CameraType.PtAssign then
                self._SceneHelper:PlayCameraPtAssignEnable()
            end
        end
    end

    XLuaUiManager.OpenWithCloseCallback(uiName, Handler(self, self._OnSubUiClose), ...)
end

---子界面关闭：恢复主界面内容，相机切回当前页签
function XUiHaru2CommanderCultureMain:_OnSubUiClose()
    self._SubUiCount = (self._SubUiCount or 0) - 1

    if self._SubUiCount > 0 then
        return
    end

    self._SubUiCount = 0

    self:_SetContentShow(true)

    -- 退出子界面播对应镜头Disable动画，播完切回当前页签相机
    local switchTabCb = Handler(self, self._SwitchTabCamera)

    if self._SceneHelper and self._SubUiCameraType == XUiHaru2CommanderSceneHelper.CameraType.Skill then
        self._SceneHelper:PlayCameraSkillDisable(switchTabCb)
    elseif self._SceneHelper and self._SubUiCameraType == XUiHaru2CommanderSceneHelper.CameraType.PtAssign then
        self._SceneHelper:PlayCameraPtAssignDisable(switchTabCb)
    elseif self._SubUiCameraType then
        self:_SwitchTabCamera()
    end

    self._SubUiCameraType = nil

    self:_PlayReturnPanelAnimation()
end

---从其他界面返回时，按当前页签播长版面板进场动画
function XUiHaru2CommanderCultureMain:_PlayReturnPanelAnimation()
    if self._CurrentIndex == TagIndex.Normal then
        self:PlayAnimation("PanelBaseLvEnableLong")
    elseif self._CurrentIndex == TagIndex.Special then
        self:PlayAnimation("PartEnhancementEnableLong")
    end
end

-- endregion

function XUiHaru2CommanderCultureMain:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.RefreshUi, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.RefreshUi, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.RefreshUi, self)

    -- 衣装关闭回调触发时若场景尚未恢复激活，挂起的模型重载在这里补做
    if self._NeedReloadModel then
        self:_TryReloadSceneModel()
    end
end

function XUiHaru2CommanderCultureMain:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.RefreshUi, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.RefreshUi, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.RefreshUi, self)
end

function XUiHaru2CommanderCultureMain:OnDestroy()
end

function XUiHaru2CommanderCultureMain:RegisterComponentListeners()
    self.BtnMainUi:AddEventListener(Handler(self, self.OnBtnMainUiClick))
    self.BtnHelp:AddEventListener(Handler(self, self.OnBtnHelpClick))
    self.BtnSkin:AddEventListener(Handler(self, self.OnBtnSkinClick))
    self.BtnBack:AddEventListener(Handler(self, self.OnBtnBackClick))
    self.BtnReward:AddEventListener(Handler(self, self.OnBtnRewardClick))
    self.BtnTabsGroup:Init(self._BtnTogs, Handler(self, self.OnBtnTabsGroupClick))
    self.BtnTabsGroup:SelectIndex(TagIndex.Normal)
end

function XUiHaru2CommanderCultureMain:OnBtnMainUiClick()
    XLuaUiManager.RunMain(true)
end

function XUiHaru2CommanderCultureMain:OnBtnHelpClick()
end

function XUiHaru2CommanderCultureMain:OnBtnSkinClick()
    -- 衣装界面关闭后场景内模型可能已更换，强制重载
    self._Control:OpenFashionUi(Handler(self, self.OnFashionUiClosed))
end

---衣装界面关闭：重载场景内指挥官模型，并播返回长动画
function XUiHaru2CommanderCultureMain:OnFashionUiClosed()
    self:_TryReloadSceneModel()
    self:_PlayReturnPanelAnimation()
end

---重载场景内指挥官模型；3D场景未激活时挂起，待OnEnable恢复后补做（未激活节点下加载模型会导致渲染组件Awake不执行）
function XUiHaru2CommanderCultureMain:_TryReloadSceneModel()
    if not self._SceneHelper then
        return
    end

    if XTool.UObjIsNil(self.UiModelGo) or not self.UiModelGo.activeInHierarchy then
        self._NeedReloadModel = true
        return
    end

    self._NeedReloadModel = false
    self._SceneHelper:ReloadCommanderModel()
end

function XUiHaru2CommanderCultureMain:OnBtnBackClick()
    self:Close()
end

function XUiHaru2CommanderCultureMain:OnBtnRewardClick()
    self:ShowBubbleRewardDetail()
end

function XUiHaru2CommanderCultureMain:OnBtnTabsGroupClick(index)
    -- 特殊强化未解锁：拦截切页并提示解锁条件
    if index == TagIndex.Special and not self:_IsSpecialTabUnlock() then
        self:_TipSpecialTabLock()
        return
    end

    if self._CurrentIndex == index then
        return
    end

    self._CurrentIndex = index
    if index == TagIndex.Normal then
        self._PanelBaseLv:Open()
        self._PanelSpecialEnhance:Close()

        self:PlayAnimation("PanelBaseLvEnable")
    else
        self._PanelBaseLv:Close()
        self._PanelSpecialEnhance:Open()

        -- 切换到特殊强化播面板进场动画
        self:PlayAnimation("PartEnhancementEnable")
    end

    -- 切换页面对应的虚拟相机
    self:_SwitchTabCamera()

    self:RefreshBtnReward()
end

function XUiHaru2CommanderCultureMain:RefreshUi()
    -- 子界面（弹窗）打开期间主界面内容整体隐藏，等关闭恢复时再重算，避免保存巅峰等事件把按钮刷出来
    if (self._SubUiCount or 0) > 0 then
        return
    end

    if not self._Control:IsDataValid() then
        return
    end

    self:RefreshTab()
    self:RefreshBtnSkin()
    self:RefreshBtnReward()
end

---页签状态（基础等级满级显示MAX；可解锁加成技时基础页签挂蓝点，有未使用巅峰点时特殊强化页签挂蓝点）
function XUiHaru2CommanderCultureMain:RefreshTab()
    self.BtnTog0:ShowTag(self._Control:IsBaseLevelMax())
    self.BtnTog0:ShowReddot(self._Control:HasUnlockableBonusSkill())

    -- 特殊强化未解锁：页签Disable态，点击走OnBtnTabsGroupClick拦截提示；解锁后显示MAX标签
    -- 仅在锁定状态变化时切换按钮状态，避免解锁后重复刷新把选中态打回Normal
    local isSpecialLock = not self:_IsSpecialTabUnlock()

    self.BtnTog1:ShowTag(false)
    self.BtnTog1:ShowReddot(self._Control:HasRemainPeakPoints())
    if self._IsSpecialTabLock ~= isSpecialLock then
        self._IsSpecialTabLock = isSpecialLock

        self.BtnTog1:SetDisable(isSpecialLock)
    end
end

---特殊强化是否解锁（跟随当前版本巅峰功能解锁）
---@return boolean
function XUiHaru2CommanderCultureMain:_IsSpecialTabUnlock()
    local versionEntity = self._Control:GetCurVersionEntity()

    return versionEntity ~= nil and versionEntity:IsUnlock()
end

---特殊强化页签锁定提示（当前版本巅峰功能解锁条件）
function XUiHaru2CommanderCultureMain:_TipSpecialTabLock()
    local versionEntity = self._Control:GetCurVersionEntity()

    if not versionEntity then
        return
    end

    local desc = XConditionManager.GetConditionDescById(versionEntity:GetCondition())

    if not string.IsNilOrEmpty(desc) then
        XUiManager.TipMsg(desc)
    end
end

---外观按钮（形象功能开启且不在副本中时显示）
function XUiHaru2CommanderCultureMain:RefreshBtnSkin()
    local isShow = self._Control:IsFashionOpen() and not XMVCA.XBigWorldGamePlay:IsInGame()

    self.BtnSkin.gameObject:SetActiveEx(isShow)
end

---补给包入口（特殊强化页签，且当前版本巅峰满级后显示）
function XUiHaru2CommanderCultureMain:RefreshBtnReward()
    local isShow = false

    if self._CurrentIndex == TagIndex.Special then
        local versionEntity = self._Control:GetCurVersionEntity()

        if versionEntity then
            isShow = versionEntity:IsSupplyEnable()
        end
    end

    self.BtnReward.gameObject:SetActiveEx(isShow)

    if isShow then
        self:RefreshBtnRewardInfo()
    end
end

function XUiHaru2CommanderCultureMain:RefreshBtnRewardInfo()
    local versionEntity = self._Control:GetCurVersionEntity()

    if not versionEntity then
        return
    end

    local supply, threshold = versionEntity:GetSupplyProgress()

    self.BtnReward:SetNameByGroup(0, string.format("%d/%d", supply, threshold))
    self.BtnReward:SetFillAmount(supply / (threshold == 0 and 1 or threshold))
end

-- region 气泡Tip

---强化点发放规则Tip
---@param entity XCommanderVersionEntity
function XUiHaru2CommanderCultureMain:ShowBubblePtDetail(entity)
    self._PanelBubblePtDetail:Open()
    self._PanelBubblePtDetail:Refresh(entity)
end

---基础属性说明Tip
function XUiHaru2CommanderCultureMain:ShowAttrInfoDetail()
    self._PanelAttrInfoDetail:Open()
    self._PanelAttrInfoDetail:Refresh(XUiHelper.GetText("CommanderBaseAttrRuleDesc"))
end

---部件属性Tip
---@param entity XCommanderModuleEntity
function XUiHaru2CommanderCultureMain:ShowBubblePartDetail(entity, anchorRect)
    self._PanelBubblePartDetail:Open()
    self._PanelBubblePartDetail:Refresh(entity, anchorRect)
end

---特殊增幅技能Tip
---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderCultureMain:ShowBubbleSkillDetail(skillShow, anchorRect)
    if not skillShow then
        return
    end

    self._PanelSkillDetail:Open()
    self._PanelSkillDetail:Refresh(skillShow, anchorRect)
end

---补给包说明Tip
function XUiHaru2CommanderCultureMain:ShowBubbleRewardDetail()
    local versionEntity = self._Control:GetCurVersionEntity()

    if not versionEntity then
        return
    end

    self._PanelBubbleRewardDetail:Open()
    self._PanelBubbleRewardDetail:Refresh(versionEntity)
end

-- endregion

return XUiHaru2CommanderCultureMain
