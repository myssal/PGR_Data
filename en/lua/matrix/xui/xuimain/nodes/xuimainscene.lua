-- XUiMainScene：XUiNode 子类，承载主界面场景管理（场景加载/切换/释放/引用清理）。
-- 由 XUiMain 创建，挂 UiMain 根 Transform，parent = UiMain，rootUi = UiMain。
-- 场景根 UiSceneInfo/UiModelGo 在 RootUi(XLuaUi) 上，经 self.RootUi 访问；
-- 电量特效（XUiMainBattery）已独立，场景加载后经 OnUiSceneLoaded 转发；镜头切换已移除，统一用场景默认相机；
-- 可切换场景动画（SwitchableScene）由 UiMain（XLuaUi）持有，经 RootUi:SwitchableScenePlay 播放。

local XUiMainScene = XClass(XUiNode, "XUiMainScene")

function XUiMainScene:OnStart(rootUi)
    self.RootUi = rootUi
end

function XUiMainScene:OnEnable()
    self:RefreshScene()
    -- 只在可见/启用期间响应预览切换：不可见期间的变更由本次 OnEnable 的 RefreshScene 按最新状态统一加载
    XEventManager.AddEventListener(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE, self.OnSceneStateChange, self)
    -- 服务端同步场景（获得弹窗点【使用】/拍照同步/场景设置应用）成功后同样要重载，否则主界面停在旧场景；
    -- 必须复用下一帧合并：ChangeDisplay 是先派事件、后写 CurSceneId（XPhotographManager.lua:687-692），
    -- 同步刷新会读到旧 id 被 RefreshSceneIfChanged 早退。
    XEventManager.AddEventListener(XEventId.EVENT_PHOTO_SYNC_CHANGE_BACKGROUND, self.OnSceneStateChange, self)
    XEventManager.AddEventListener(XEventId.EVENT_PRE_ENTER_FIGHT, self.OnPreEnterFight, self)
    -- 剧情播完主界面不会重载，光照得靠这条外部通知补
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_REFRESH_SCENE_LIGHTING, self.OnRefreshSceneLighting, self)
end

function XUiMainScene:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE, self.OnSceneStateChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_PHOTO_SYNC_CHANGE_BACKGROUND, self.OnSceneStateChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_PRE_ENTER_FIGHT, self.OnPreEnterFight, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_REFRESH_SCENE_LIGHTING, self.OnRefreshSceneLighting, self)
    self:StopSceneRefreshSchedule()
    self:ClearSceneReference()
end

function XUiMainScene:OnDestroy()
    XEventManager.RemoveEventListener(XEventId.EVENT_SCENE_UIMAIN_STATE_CHANGE, self.OnSceneStateChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_PHOTO_SYNC_CHANGE_BACKGROUND, self.OnSceneStateChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_PRE_ENTER_FIGHT, self.OnPreEnterFight, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_REFRESH_SCENE_LIGHTING, self.OnRefreshSceneLighting, self)
    self:StopSceneRefreshSchedule()
end

---场景预览态变化：同帧多次切换合并到下一帧处理（handler + handlerObj 即定时器唯一键，不用闭包）
function XUiMainScene:OnSceneStateChange()
    if XScheduleManagerPro.HasSchedule(self._OnSceneRefreshFrame, self) then
        return
    end
    XScheduleManagerPro.ScheduleNextFrame(self._OnSceneRefreshFrame, self)
end

function XUiMainScene:StopSceneRefreshSchedule()
    XScheduleManagerPro.UnSchedule(self._OnSceneRefreshFrame, self)
end

function XUiMainScene:_OnSceneRefreshFrame()
    self:RefreshSceneIfChanged()
end

---场景 id 真变了才重载（不可见期间的预览态变化由 OnEnable 的 RefreshScene 统一加载）
function XUiMainScene:RefreshSceneIfChanged()
    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    if curSceneId == self.CurSceneId then
        return
    end
    self:RefreshScene()
end

function XUiMainScene:RefreshScene()
    XDataCenter.PhotographManager.GetNextRandomSceneId() -- 进行一次场景随机

    local curSceneId = XDataCenter.PhotographManager.GetCurSceneId()
    if curSceneId ~= self._LastSceneId then
        self.RootUi.SkinNode.Other:OnChangeSync()
    end
    self._LastSceneId = curSceneId
    self.CurSceneId = curSceneId
    local curSceneTemplate = XDataCenter.PhotographManager.GetSceneTemplateById(curSceneId)
    if curSceneTemplate == nil then
        -- 场景表缺失/场景 id 非法（测试环境或重登后状态不完整）时不要抛异常，否则 UiMain:OnStart 直接中断
        XLog.Error("[XUiMainScene] 场景模板缺失，跳过本次场景刷新 sceneId=" .. tostring(curSceneId))
        return
    end
    -- 模型 prefab URL 取自场景表 SceneModel.ModelPath（按场景关联，不同场景→不同 UiModel 实例），
    -- 不再用 UiData.UiModelUrl（主界面 UI 配表不持有模型 URL；UiMain 该列为空）。
    -- LoadUiScene 为 XLuaUi 方法，经 RootUi 调用（主题已在 SkinNode:OnEnable 先刷）
    local curSceneUrl, curModelUrl = XSceneModelConfigs.GetSceneAndModelPathById(curSceneTemplate.SceneModelId)
    XDataCenter.SetManager.SetSceneUIType()
    self.RootUi:LoadUiScene(curSceneUrl, curModelUrl, function() self:OnUiSceneLoaded(curSceneTemplate.ParticleGroupName) end, false)
end

function XUiMainScene:OnUiSceneLoaded(particleGroupName)
    -- 场景异步加载完成，UiSceneInfo 已设：设场景动画 handler（原 XUiMain:OnEnable 调，因 OnEnable 早于异步场景加载移至此）
    XUiHelper.SetSceneAnimHandler(self.RootUi)
    -- 电量特效节点在场景加载后重建（节点自治）
    self.RootUi.SkinNode.RightTop.Battery:InitSceneRoot(particleGroupName)
    -- 看板创建改由模型事件驱动：瞬时读当前挂载点广播，不持有 UiModel 引用；无模型时 nil
    local modelParent = nil
    if self.RootUi.UiModel then
        modelParent = self.RootUi.UiModel.UiModelParent
    end
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, modelParent)
    -- SwitchableScene 由 UiMain 持有
    self.RootUi:SwitchableScenePlay(self.CurSceneId, self.RootUi.UiSceneInfo.Transform)
end

--- 重绑主界面光照：剧情场景的 GI/LUT 盖在主界面上后定向重绑场景根的光照数据。
function XUiMainScene:OnRefreshSceneLighting()
    local sceneInfo = self.RootUi and self.RootUi.UiSceneInfo
    local setting = sceneInfo and sceneInfo.SceneSetting
    if XTool.UObjIsNil(setting) then
        return
    end
    CS.XGraphicManager.BindScene(setting)
    setting:ReapplyLighting()
end

function XUiMainScene:OnPreEnterFight()
    -- 进入战斗前释放主界面场景；广播 nil 让 PanelOther 销毁看板（合法空态）
    self.RootUi:LoadUiScene("", "")
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, nil)
end

--- 清除场景引用，避免场景加载前使用
function XUiMainScene:ClearSceneReference()
    self.RootUi.SkinNode.RightTop.Battery:ClearSceneReference()
end

--- 皮肤主体热重载后回绑场景侧跨节点引用（ReloadSkinNode 调）：场景未变不重载场景，
--- 只把绑在旧皮肤壳上的电量特效根补到新 Battery，并按 OnUiSceneLoaded 同款广播模型挂点
--- 让新 Other 重建看板（旧 Other 随旧壳销毁，其 OnDestroy 已注销监听，本事件只达新实例）
function XUiMainScene:RebindSkinNode()
    local curSceneTemplate = XDataCenter.PhotographManager.GetSceneTemplateById(self.CurSceneId)
    self.RootUi.SkinNode.RightTop.Battery:InitSceneRoot(curSceneTemplate.ParticleGroupName)
    local modelParent = nil
    if self.RootUi.UiModel then
        modelParent = self.RootUi.UiModel.UiModelParent
    end
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, modelParent)
end

return XUiMainScene
