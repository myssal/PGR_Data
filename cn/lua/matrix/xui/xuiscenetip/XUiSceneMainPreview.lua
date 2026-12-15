local XUiSceneMainPreview = XLuaUiManager.Register(XLuaUi, "UiSceneMainPreview")

local ShowCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideCD")
local HideDelayCD = CS.XGame.ClientConfig:GetFloat("ScenePreviewUiHideDelay")


function XUiSceneMainPreview:OnAwake()
    self:AddClickListener()
end

function XUiSceneMainPreview:OnStart(sceneId,openType)
    self.SceneId = sceneId
    self:AutoSetUi()
    self.OpenType=openType
    self.CloseByHand = false

    -- 应用主题界面勾选：装配系统预览且已拥有配套皮肤时显示
    -- ToggleSyncMainScene 为 Toggle 型 XUiButton（NameList 绑的是 RectTransform），勾选态用 Select/Normal 表达
    if not XTool.UObjIsNil(self.ToggleSyncMainScene) then
        self.BtnLinkApply = self.ToggleSyncMainScene:GetComponent(typeof(CS.XUiComponent.XUiButton))
        -- 标准绑定：AddLuaEventListener(类级方法, self) 池化回调零 GC、随节点销毁自动回收；Toggle 回调参数为 0/1
        self.BtnLinkApply:AddLuaEventListener(self.OnToggleSyncMainSceneClick, self)
        -- 进入时按共享勾选态补上预览皮肤，保持勾选与主界面涂装一致。
        if self:IsLinkApplyShow() and XMVCA.XMainUiSkin:ExIsLinkApply() then
            self:ApplyLinkSkinPreview(true)
        end
    end
end

function XUiSceneMainPreview:OnEnable()
    self:StartScheduleToHideUi(HideDelayCD)
    self:Refresh()
    -- 勾选态在 OnEnable 回读共享 ExIsLinkApply：UiSceneTip 叠在本界面之上改过勾选后 Close 回来，
    -- 本界面不走 OnStart 只走 OnEnable，只在 OnStart 读会残留旧态（首开 OnStart→OnEnable 顺序保证 BtnLinkApply 已取）
    self:RefreshSyncBtnState()

    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_PREVIEW)
    XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE)

    self:AddEventListener()
end

function XUiSceneMainPreview:OnDisable()
    self:StopScheduleToHideUi()
    self:RemoveEventListener()
end

function XUiSceneMainPreview:OnDestroy()
    if not self.CloseByHand then
        self.CloseByHand = true
        XDataCenter.PhotographManager.ClearPreviewSceneId()
        XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
        if self.OpenType ~= XPhotographConfigs.PreviewOpenType.SceneSetting then
            XDataCenter.GuideManager.SetDisableGuide(false)
        end
    end
end

function XUiSceneMainPreview:Refresh()
    self.TogPreview.isOn = true
    local isFirst = XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId)
    if self.BtnSwitch then
        self.BtnSwitch:RefreshSelect(isFirst)
    end
    self:RefreshHintText()
    -- Todo 角色特效
end

function XUiSceneMainPreview:StartScheduleToHideUi(time)
    self:StopScheduleToHideUi()
    self.HideTimer = XScheduleManager.ScheduleAtTimestamp(function()
        self.HideTimer = nil
        -- 隐藏动画不加Mask：播放期间点击BtnUiAwake要能打断隐藏（见OnBtnUiClick）
        self:PlayAnimation("UiDisable", function()
            self.IsHiding = false
        end)
        self.IsHiding = true
        self.InTimer = false
    end, XTime.GetServerNowTimestamp() + time)
    self.InTimer = true
end

function XUiSceneMainPreview:StopScheduleToHideUi()
    if XTool.IsNumberValid(self.HideTimer) then
        XScheduleManager.UnSchedule(self.HideTimer)
    end
    self.InTimer = false
    self.IsHiding = false
end

-- 播放Ui渐显动画
function XUiSceneMainPreview:PlayUiShowAnim()
    self:PlayAnimationWithMask("UiEnable", function ()
        -- 开启自动重启倒计时
        self:StartScheduleToHideUi(ShowCD)
    end)
end

function XUiSceneMainPreview:AutoSetUi()
    local tags = XPhotographConfigs.GetBackgroundTagById(self.SceneId)
    local sceneName = XPhotographConfigs.GetBackgroundNameById(self.SceneId)

    for i = 1, 2 do
        local name = "Function" .. i
        local txtName = "TxtFunction" .. i
        if not string.IsNilOrEmpty(tags[i])then
            self[name].gameObject:SetActiveEx(true)
            self[txtName].text = tags[i]
        else
            self[name].gameObject:SetActiveEx(false)
        end
    end

    self.SceneName.text = sceneName
    self.TogPreview.isOn = true
    self.Scene.gameObject:SetActiveEx(false)
    self.SceneText.gameObject:SetActiveEx(false)

    if self.SwitchBtn == nil then return end
    if not XTool.IsTableEmpty(XPhotographConfigs.GetBackgroundSwitchDescById(self.SceneId)) then
        local btn = require("XUi/XUiSceneTip/XUiSwitchBtn")
        local isFirst = XDataCenter.PhotographManager:IsBtnSwitchFirst(self.SceneId)
        self.BtnSwitch = btn.New(self.SwitchBtn, isFirst, self.SceneId, function ()
            self:OnBtnUiClick()
        end)
    else
        self.SwitchBtn.gameObject:SetActiveEx(false)
    end
    self.SceneText.gameObject:SetActiveEx(false)
end

function XUiSceneMainPreview:AddClickListener()
    self:RegisterClickEvent(self.TogPreview, self.OnTogPreviewClick)
    self:RegisterClickEvent(self.BtnBack, self.Close)
    self:RegisterClickEvent(self.BtnUiAwake, self.OnBtnUiClick)
end

-- 唤醒Ui
function XUiSceneMainPreview:OnBtnUiClick()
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

function XUiSceneMainPreview:OnTogPreviewClick()
    if not self.InTimer then
        self:PlayUiShowAnim()
        self.TogPreview.isOn = true
    else
        XDataCenter.PhotographManager.ClearPreviewSceneId()
        XLuaUiManager.Open("UiSceneTip", self.SceneId,self.OpenType)
        --self.Super.Close(self)
        -- XLuaUiManager.Close("UiMain")
        XDataCenter.GuideManager.SetDisableGuide(false)
    end
end

---勾选 → 亮起 + UI 皮肤替换为配套皮肤；取消 → 恢复玩家当前皮肤
function XUiSceneMainPreview:OnToggleSyncMainSceneClick(state)
    local isOn = state == 1
    XMVCA.XMainUiSkin:ExSetLinkApply(isOn)
    self:ApplyLinkSkinPreview(isOn)
end

function XUiSceneMainPreview:ApplyLinkSkinPreview(isOn)
    local linkSkinId = isOn and XMVCA.XMainUiSkin:ExGetThemePackSkinId(self.SceneId) or 0
    if XTool.IsNumberValid(linkSkinId) then
        XMVCA.XMainUiSkin:ExSetPreviewMainUiSkinId(linkSkinId)
    else
        XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
    end
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
end

function XUiSceneMainPreview:IsLinkApplyShow()
    local linkSkinId = XMVCA.XMainUiSkin:ExGetThemePackSkinId(self.SceneId)
    return self.OpenType == XPhotographConfigs.PreviewOpenType.SceneSetting
        and XTool.IsNumberValid(linkSkinId)
        and XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(linkSkinId)
end

function XUiSceneMainPreview:RefreshSyncBtnState()
    if not self.BtnLinkApply then
        return
    end
    local isShow = self:IsLinkApplyShow()
    self.BtnLinkApply.gameObject:SetActiveEx(isShow)
    if not isShow then
        return
    end

    self.BtnLinkApply:SetButtonState(XMVCA.XMainUiSkin:ExIsLinkApply() and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XUiSceneMainPreview:Close()
    if not self.InTimer then 
        self:PlayUiShowAnim()
    else
        self:ClearPreviewData()
    end
    self.CloseByHand = true
end

function XUiSceneMainPreview:AddEventListener()
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
end

function XUiSceneMainPreview:RemoveEventListener()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_PREVIEW_STATE_CHANGE, self.PlayChangeModeAnim, self)
end

function XUiSceneMainPreview:PlayChangeModeAnim()
    self:PlayAnimationWithMask("DarkEnable", function ()
        XEventManager.DispatchEvent(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE)
        self:Refresh()
        self:PlayAnimationWithMask("DarkDisable")
    end)
end

function XUiSceneMainPreview:ClearPreviewData()
    XDataCenter.PhotographManager.ClearPreviewSceneId()
    XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
    --XLuaUiManager.Remove("UiSceneTip")
    self.Super.Close(self)
    if self.OpenType == XPhotographConfigs.PreviewOpenType.SceneSetting then
        XLuaUiManager.CloseWithCallback("UiMain", function()
            XDataCenter.GuideManager.SetDisableGuide(false)
        end)
    end
    
end

function XUiSceneMainPreview:RefreshHintText()
    local hintText = XPhotographConfigs.GetBackgroundHintText(self.SceneId)
    if string.IsNilOrEmpty(hintText) then
        self.PanelHintText.gameObject:SetActiveEx(false)
    else
        self.PanelHintText.gameObject:SetActiveEx(true)
        self.HintText.text = XUiHelper.ReplaceTextNewLine(hintText)
    end
end