---04 UI效果预览界面（Ui预览入口）+ 09 UI皮肤预览界面-装配系统：共用面板，openType 区分联动勾选
---大厅看板+背景由 UiMain 承载（入口 ExOpenMainUiSkinPreview 已开 UiMain 并设皮肤预览态）
require("XCommon/XUiObjectUtil")
local XUiSceneUiTip = XLuaUiManager.Register(XLuaUi, "UiSceneUiTip")

local ShowCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideCD")
local HideDelayCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideDelay")

-- 09「应用同主题场景」节点：Toggle 型 XUiButton（Normal 空框 / Select 亮勾）。
-- 双源绑定：UiObject NameList 条目优先（美术补注册后自动切反射源），未注册时按路径 Find 兜底
local UiButtonType = typeof(CS.XUiComponent.XUiButton)
local BTN_APPLY_SCENE_PATH = "SafeAreaContentPane/PanelBtnLayout/BtnApplyScene"

function XUiSceneUiTip:OnAwake()
    self:AddClickListener()
end

---@param skinId number
---@param openType number XMainUiSkinAgency.PreviewOpenType.Shop|Assembly
function XUiSceneUiTip:OnStart(skinId, openType)
    self.SkinId = skinId
    self.OpenType = openType
    self.CloseByHand = false

    if self.Scene then
        self.Scene.gameObject:SetActiveEx(false)
    end
    if self.SceneText then
        self.SceneText.gameObject:SetActiveEx(false)
    end
    if self.PanelGrid then
        self.PanelGrid.gameObject:SetActiveEx(false)
    end

    self:InitApplySceneBtn()
    self:RefreshApplySceneButton()
    -- 联动偏好已开时进面板即按共享态预览配套场景，保证勾选视觉与主界面场景一致
    self:ApplyLinkScenePreview(XMVCA.XMainUiSkin:ExIsLinkApply())
end

function XUiSceneUiTip:OnEnable()
    self:StartScheduleToHideUi(HideDelayCD)
    self:AddEventListener()
end

function XUiSceneUiTip:OnDisable()
    self:StopScheduleToHideUi()
    self:RemoveEventListener()
end

function XUiSceneUiTip:OnDestroy()
    self:StopScheduleToHideUi()
    if not self.CloseByHand then
        self.CloseByHand = true
        -- 外部销毁（栈回收等）兜底清理，镜像 XUiSceneMainPreview:OnDestroy 双侧清理
        XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
        self:ClearPreviewState()
        XDataCenter.GuideManager.SetDisableGuide(false)
    end
end

--region 应用同主题场景（09：装配系统皮肤预览；04 商店预览隐藏）
---绑定「应用同主题场景」按钮：Toggle 型 XUiButton，勾选态用 Select/Normal 表达
function XUiSceneUiTip:InitApplySceneBtn()
    self.BtnApplySceneBtn = XUiObjectUtil.GetOrFind(self, "BtnApplyScene", nil, UiButtonType, BTN_APPLY_SCENE_PATH)
    if XTool.UObjIsNil(self.BtnApplySceneBtn) then
        return
    end
    self.BtnApplyScene = self.BtnApplySceneBtn.transform
    -- 标准绑定：AddLuaEventListener(类级方法, self) 池化回调零 GC、随节点销毁自动回收；Toggle 回调参数为 0/1
    self.BtnApplySceneBtn:AddLuaEventListener(self.OnBtnApplySceneClick, self)
end

---显隐 + 勾选态：仅装配系统入口、且玩家已拥有配套场景时显示
function XUiSceneUiTip:RefreshApplySceneButton()
    if XTool.UObjIsNil(self.BtnApplyScene) then
        return
    end
    local linkBg = XMVCA.XMainUiSkin:ExGetLinkBackground(self.SkinId)
    local isAssembly = self.OpenType == XMVCA.XMainUiSkin.PreviewOpenType.Assembly
    local isShow = isAssembly and XTool.IsNumberValid(linkBg)
        and XDataCenter.PhotographManager.CheckSceneIsHaveById(linkBg)
    self.BtnApplyScene.gameObject:SetActiveEx(isShow)
    if not isShow then
        return
    end
    self.BtnApplySceneBtn:SetButtonState(XMVCA.XMainUiSkin:ExIsLinkApply()
        and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

---勾选=主界面场景临时切到皮肤配套场景；取消=回大厅场景
function XUiSceneUiTip:OnBtnApplySceneClick(state)
    local isOn = state == 1
    XMVCA.XMainUiSkin:ExSetLinkApply(isOn)
    self:RefreshApplySceneButton()
    self:ApplyLinkScenePreview(isOn)
end

---@param isOn boolean 勾选=预览皮肤配套场景；取消=回大厅场景
function XUiSceneUiTip:ApplyLinkScenePreview(isOn)
    local isAssembly = self.OpenType == XMVCA.XMainUiSkin.PreviewOpenType.Assembly
    local linkBg = XMVCA.XMainUiSkin:ExGetLinkBackground(self.SkinId)
    if not isAssembly or not XTool.IsNumberValid(linkBg)
        or not XDataCenter.PhotographManager.CheckSceneIsHaveById(linkBg) then
        return
    end
    if isOn then
        XDataCenter.PhotographManager.SetPreviewSceneId(linkBg)
    else
        XDataCenter.PhotographManager.ClearPreviewSceneId()
    end
    -- 只改预览态并广播，由主界面按自身可见时机（XUiMainScene 监听本事件）决定何时重载场景
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE)
end
--endregion

--region 返回按钮几秒不操作隐藏
function XUiSceneUiTip:AddClickListener()
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.BtnUiAwake, self.OnBtnUiAwakeClick)
end

function XUiSceneUiTip:OnBtnBackClick()
    self.CloseByHand = true
    -- 镜像 XUiSceneTip:OnBtnBackClick 退出链（清预览态→恢复引导→收主界面→关自己）：
    -- 皮肤预览态双侧清理之一，防残留 PreviewMainUiSkinId 影响下次主界面装配（同 XUiSceneMainPreview:ClearPreviewData）
    XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
    self:ClearPreviewState()
    XDataCenter.GuideManager.SetDisableGuide(false)
    -- 04获得弹窗/09设置皮肤页两入口均有下层界面待返回，收掉主界面让其回栈顶
    -- （SceneTip 仅 SceneSetting 入口需要，本 UI 两入口皆然，无需分支）
    XLuaUiManager.RemoveTopOne('UiMain')
    self.Super.Close(self)
end

function XUiSceneUiTip:StartScheduleToHideUi(time)
    self:StopScheduleToHideUi()
    self.HideTimer = XScheduleManager.ScheduleAtTimestamp(function()
        self.HideTimer = nil
        -- 隐藏动画不加Mask：播放期间点击BtnUiAwake要能打断隐藏（见OnBtnUiAwakeClick）
        self:PlayAnimation("UiDisable", function()
            self.IsHiding = false
        end)
        self.IsHiding = true
        self.InTimer = false
    end, XTime.GetServerNowTimestamp() + time)
    self.InTimer = true
end

function XUiSceneUiTip:StopScheduleToHideUi()
    if XTool.IsNumberValid(self.HideTimer) then
        XScheduleManager.UnSchedule(self.HideTimer)
    end
    self.InTimer = false
    self.IsHiding = false
end

function XUiSceneUiTip:PlayUiShowAnim()
    self:PlayAnimationWithMask("UiEnable", function()
        self:StartScheduleToHideUi(ShowCD)
    end)
end

function XUiSceneUiTip:OnBtnUiAwakeClick()
    -- 隐藏动画播放中：打断隐藏（Stop后Evaluate回到可见初态），重启隐藏倒计时
    -- StopAnimation第二参在C#侧语义为isClearFinishCallBack，false=Stop时触发完成回调以复位IsHiding
    if self.IsHiding then
        self:StopAnimation("UiDisable", false, true)
        self:StartScheduleToHideUi(ShowCD)
        return
    end
    if not self.InTimer then
        self:PlayUiShowAnim()
    else
        self:StartScheduleToHideUi(ShowCD)
    end
end
--endregion

function XUiSceneUiTip:AddEventListener()
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.OnScenePreviewStateChange, self)
end

function XUiSceneUiTip:RemoveEventListener()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.OnScenePreviewStateChange, self)
end

function XUiSceneUiTip:OnScenePreviewStateChange()
    self:RefreshApplySceneButton()
end

function XUiSceneUiTip:ClearPreviewState()
    XDataCenter.PhotographManager.ClearPreviewSceneId()
end

return XUiSceneUiTip
