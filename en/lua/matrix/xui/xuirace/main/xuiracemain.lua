-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMain : XLuaUi 赛马主界面
---@field PanelTopView UiObject 顶部视图挂载点
---@field PanelCenterView UiObject 中部视图挂载点
---@field PanelBottomView UiObject 底部视图挂载点
-- ======== AUTO FIELDS END =====---
---@field _Control XRaceControl
---@field _3DCamera XUiPanelRace3DCamera
---@field _TopView XUiRaceMainTopView
---@field _CenterView XUiRaceMainCenterView
---@field _BottomView XUiRaceMainBottomView
local XUiRaceMain = XLuaUiManager.Register(XLuaUi, "UiRaceMain")

--region 生命周期

function XUiRaceMain:OnStart()
    self._TopView = require("XUi/XUiRace/Main/XUiRaceMainTopView").New(self.PanelTopView, self)
    self._CenterView = require("XUi/XUiRace/Main/XUiRaceMainCenterView").New(self.PanelCenterView, self)
    self._BottomView = require("XUi/XUiRace/Main/XUiRaceMainBottomView").New(self.PanelBottomView, self)
    self._3DCamera = require("XUi/XUiRace/Panel/XUiPanelRace3DCamera").New(self.UiModelGo.transform, self, XEnumConst.Race.SceneType.Main)

    self._FinishShowNodes = {}
    local nodeNames = self._Control:GetConfigControl():GetClientConfigs("MainViewFinishShowNode")
    for _, nodeName in ipairs(nodeNames) do
        local node = self.UiSceneInfo.GameObject.transform:Find(nodeName)
        if XTool.UObjIsNil(node) then
            XLog.Error("MainViewFinishShowNode 找不到场景节点：" .. nodeName)
        else
            self._FinishShowNodes[#self._FinishShowNodes + 1] = node.gameObject
        end
    end
    self:_RefreshFinishShowNodes()

    self._EndTime = self._Control:GetTime()
    self:_CountDown()

    self._IsOpeningFinished = false
    local animStart = self.UiModelGo.transform:Find("Animation/AnimStart")
    if not XTool.UObjIsNil(animStart) then
        animStart:PlayTimelineAnimation(handler(self, self._OnOpeningFinished))
    else
        self._IsOpeningFinished = true
    end
    -- 首次初始化开始统计，内部切页返回时不重复覆盖开始时间。
    XMVCA.XFunction:EnterFunction(XFunctionManager.FunctionName.Race)
end

function XUiRaceMain:OnEnable()
    self._IsMainEnabled = true
    self:_RefreshFinishShowNodes()
    if self._IsOpeningFinished then
        self._3DCamera:ShowRoundRole()
        self:_PlayPlatformDown()
    end
    self:_CheckGameStartPopup()
    self:_CheckLastRound()
    --首次进入查未看过的竞猜结算，自动结算关闭回到本界面时接着查赛后小报，判定都在Control里
    self._Control:CheckMainAutoPopup()
end

function XUiRaceMain:OnDisable()
    self._IsMainEnabled = false
end

function XUiRaceMain:OnDestroy()
    self._FinishShowNodes = nil
    self._Control:SetRoleRandomSite(nil)
    self._Control:ResetAutoPopupState()
end

function XUiRaceMain:OnRelease()
    -- 最终释放玩法主界面时结束统计；隐藏界面、切换内部页面不结束。
    XMVCA.XFunction:ExitFunction(XFunctionManager.FunctionName.Race)
end

--endregion

--region 私有

function XUiRaceMain:_RefreshFinishShowNodes()
    local isFinished = self._Control:IsAllMatchFinish()
    for _, node in ipairs(self._FinishShowNodes) do
        node:SetActiveEx(isFinished)
    end
end

function XUiRaceMain:_OnOpeningFinished()
    self._IsOpeningFinished = true
    if self._IsMainEnabled then
        self._3DCamera:ShowRoundRole()
        self:_PlayPlatformDown()
    end
end


---请求上一把比赛预测结果（回包后子视图经回包事件自治刷新）
function XUiRaceMain:_CheckLastRound()
    local lastId = self._Control:GetLastGuessRoundId()
    if not lastId then
        return
    end
    if self._Control:IsExistGuessResultData(lastId) then
        return
    end
    self._Control:RequestGuessSingleRoundResult(lastId)
end

function XUiRaceMain:_CountDown()
    self:SetAutoCloseInfo(self._EndTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
        self:_CheckGameStartPopup()
    end)
    self:_CheckGameStartPopup()
end

---开场弹窗检查：进界面/倒计时秒级复查（比赛已开始且未弹过则弹开始弹窗；防重 _CheckOpenStartGamePopup）
function XUiRaceMain:_CheckGameStartPopup()
    local roundInfo = self._Control:GetCurRoundInfo()

    local isOpenUiRacePopupGameStart = false
    -- 进入活动主界面时比赛已经开始了，则弹比赛开始弹框
    if self._Control:CheckShowGameStart() then
        if not self._CheckOpenStartGamePopup then
            if roundInfo.State == XEnumConst.Race.RoundState.InProgress then
                XLuaUiManager.Open("UiRacePopupGameStart")
                isOpenUiRacePopupGameStart = false
            end
            self._CheckOpenStartGamePopup = true
        end
    end
    if isOpenUiRacePopupGameStart and roundInfo.State == XEnumConst.Race.RoundState.InProgress then
        if not XMVCA.XRace:IsRunninghMatch() then
            self._Control:OpenSettlePanel()
        end
    end
end

function XUiRaceMain:_PlayPlatformDown()
    local platform = self.UiSceneInfo.Transform:FindTransform("Racing_BanjiangtaiAni")
    if XTool.UObjIsNil(platform) then
        return
    end
    ---@type UnityEngine.Animator
    local animator = platform:GetComponent(typeof(CS.UnityEngine.Animator))
    if XTool.UObjIsNil(animator) then
        return
    end
    animator:Play("FloorDownLoop")
end

--endregion

return XUiRaceMain
