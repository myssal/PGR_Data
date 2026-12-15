local XUiGridTip = XClass(nil, "XUiGridTip")

function XUiGridTip:Ctor(ui, clickCb)
    XTool.InitUiObjectByUi(self, ui)
    self.ClickCb = clickCb
    
    self.BtnTip.CallBack = function() self:OnClick() end
end

function XUiGridTip:Refresh(data)
    self.Data = data
    self.TxtTips.text = data.Tips
end

function XUiGridTip:OnClick()
    if self.Data.Config.Id == XEnumConst.Ui_MAIN.TerminalTipType.ExpensiveItem then
        XMVCA.XUiMain:RecordPanelTipClicked(self.Data.Config.Id)
    end
    if self.ClickCb then self.ClickCb(self.Data.Config.SkipId) end
end

--=========================================类分界线=========================================--
--主界面会频繁打开，采用常量缓存
local RedPointConditionGroup = {
    Week = {
        XRedPointConditions.Types.CONDITION_MAIN_WEEK
    },
    Friend = {
        XRedPointConditions.Types.CONDITION_MAIN_FRIEND
    },
    Set = {
        XRedPointConditions.Types.CONDITION_MAIN_SET
    },
    Screen = {
        XRedPointConditions.Types.CONDITION_SCENE_SETTING,
        XRedPointConditions.Types.CONDITION_UI_SKIN_NEW
    }
}

local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
local XUiMainSubMenuList = require("XUi/XUiMain/Entries/XUiMainSubMenuList")

---@class XUiMainTerminal 终端界面类
---@field uiMain XUiMain 主界面引用
local XUiMainTerminal = XClass(XUiMainPanelBase, "XUiMainTerminal")

-- 一分钟
local Minute = XScheduleManager.SECOND * 60
-- 主界面音乐条滚动速度（像素/秒）：本面板独立可调，不复用 MusicPlayerTextScrollSpeed（那个与宿舍播放器共用）
local MusicNameScrollSpeed = 40

-- 歌名/作者在 BtnMusicPlayer 的 XUiButton.TxtGroupList 里的分组下标：
-- 组 0 = 各视觉态的 TxtMusicName，组 1 = 各视觉态的 TxtAuthorName（美术在 Inspector 配，SetNameByGroup 一次覆盖同组所有副本）
local MusicNameTextGroupId = 0
local MusicAuthorTextGroupId = 1
local MusicTextGroupCount = 2

local TipsMainViewTextMovePauseInterval = CS.XGame.ClientConfig:GetFloat("TipsMainViewTextMovePauseInterval")

local CsTween = CS.DG.Tweening

-- IsBtnSceneSettingShow 配置为 1 时显示场景设置按钮
local SceneSettingShowConfigValue = 1

-- PanelRightMidSecond 为共享 GO：本类与 BtnMentorEntry/BtnMailEntry/BtnNoticeEntry/BtnTeamEntry（均挂 SkinNode 同名字段）
-- 五节点同体。二级面板显隐由本类（Terminal）唯一驱动（SkinNode:OnStart 收起/RightMid:SetSubPanelShown 经 MenuState 编排展开与收起/Anim:PlayMainEnter 收起），
-- 覆写 Open/Close 同步兄弟节点 Lua 显隐状态：否则 GO 被本类关掉而兄弟 _IsNodeShow 仍为 true，
-- 主界面压栈恢复时 EnableChildNodes 照常派发兄弟 OnEnableUi，_CheckUIActive 检出 activeInHierarchy=false 误报
local SECOND_SIBLING_FIELDS = {
    "BtnMentorEntry",
    "BtnMailEntry",
    "BtnNoticeEntry",
    "BtnTeamEntry",
}

local function ForEachSecondSibling(self, func)
    local skinNode = self.Parent
    if not skinNode then
        return
    end
    for _, field in ipairs(SECOND_SIBLING_FIELDS) do
        local sibling = skinNode[field]
        if sibling and sibling:IsValid() then
            func(sibling)
        end
    end
end

function XUiMainTerminal:Open()
    XUiNode.Open(self)
    -- 先开自己（SetDisplay 置 GO 可见）再同步兄弟：兄弟 OnEnableUi 的 _CheckUIActive 检查时 GO 已可见，不误报
    ForEachSecondSibling(self, function(sibling)
        if not sibling._IsNodeShow then
            sibling:Open()
        end
    end)
end

function XUiMainTerminal:Close()
    -- 先同步关兄弟（OnDisable 方向框架不做 activeInHierarchy 检查，任意顺序安全）再关自己（SetDisplay 隐藏共享 GO）
    ForEachSecondSibling(self, function(sibling)
        if sibling._IsNodeShow then
            sibling:Close()
        end
    end)
    XUiNode.Close(self)
end

function XUiMainTerminal:OnStart(uiMain, skinNode)
    self.UiMain = uiMain
    -- XTool.InitUiObjectByUi(self, self.UiMain.PanelRightMidSecond)
    self.GridTips = {}
    self:InitUi()
    self:InitCallback()
    -- 二级菜单列表归本面板：ui=GroupBtnLayout2（经 PanelRightMidSecond 反射），条目由远端配置驱动渲染；
    -- 皮肤根由工厂显式传入并原样下传，列表侧不依赖节点层级
    self.SubMenuList = XUiMainSubMenuList.New(self.GroupBtnLayout2, self, self.UiMain, skinNode)
end

function XUiMainTerminal:OnEnable(uiMain)
    XEventManager.AddEventListener(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH, self.RefreshGridTips, self)
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_TERMINAL_NEED_REFRESH, self.RefreshGridTips, self)
    -- 切歌（手动切/自动下一首/登录恢复 BGM 都会派发，XMusicPlayerAgency 播放时广播）：文案与滚动要跟着换
    XEventManager.AddEventListener(XEventId.EVENT_MUSIC_PLAYER_CHANGE, self.RefreshMusicPlayerInfo, self)
    self:Show()
end

function XUiMainTerminal:Show()
    -- 时间显示：新 UiMain 由 XUiMainClock 统一刷新；旧 UiMain 无 ClockNode 时终端自刷兜底
    if self.UiMain.ClockNode then
        self.UiMain.ClockNode:RefreshTime()
    else
        self:RefreshTime()
        if not self.TimerId then
            self.TimerId = XScheduleManager.ScheduleForever(function()
                self:RefreshTime()
            end, Minute)
        end
    end
    local isPc = XDataCenter.UiPcManager.IsPc()
    self.ImgBattery.transform.parent.gameObject:SetActiveEx(not isPc)
    --刷新播放器
    self:RefreshMusicPlayer()
    --刷新子菜单
    self:RefreshSubMenu()
    --刷新提示栏
    self:RefreshGridTips()
    --开始歌名滚动
    self:StartMusicNameScroll()

    --改变状态-触发红点检查
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
    CsXGameEventManager.Instance:Notify(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
    XRedPointManager.Check(self.ScreenPointId)
    XDataCenter.UiPcManager.OnUiEnable(self, "OnBtnTanchuangCloseBig")
end

function XUiMainTerminal:OnDisable()
    if self.TimerId then
        XScheduleManager.UnSchedule(self.TimerId)
        self.TimerId = nil
    end

    for _, node in ipairs(self._MusicPlayerNodes) do
        self:KillMusicPlayerNodeTween(node)
    end
    
    --改变状态-触发红点检查
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
    CsXGameEventManager.Instance:Notify(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
    XDataCenter.UiPcManager.OnUiDisableAbandoned(true, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH, self.RefreshGridTips, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_TERMINAL_NEED_REFRESH, self.RefreshGridTips, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MUSIC_PLAYER_CHANGE, self.RefreshMusicPlayerInfo, self)
end

function XUiMainTerminal:OnRelease()
    self:RemoveItemListener()
end

function XUiMainTerminal:InitCallback()
    --界面关闭
    self.BtnTanchuangCloseBig.CallBack = function()
        self:OnBtnTanchuangCloseBig()
    end
    --音乐播放
    self.BtnMusicPlayer.CallBack = function() 
        self:OnBtnMusicPlayerClick()
    end
    --活动日历
    self.BtnWeek.CallBack = function() 
        self:OnBtnWeekClick()
    end
    --场景切换
    self.BtnScreen.CallBack = function()
        XDataCenter.PhotographManager.OpenUiSceneSetting()
    end
    --拍照分享
    self.BtnScreenShot.CallBack = function() 
        self:OnBtnScreenShotClick()
    end
    --好友/社交
    self.BtnSocial.CallBack = function() 
        self:OnBtnSocialClick() 
    end
    --系统设置
    self.BtnSet.CallBack = function()
        self:OnBtnSetClick()
    end
end

function XUiMainTerminal:InitUi()
    self:InitMusicPlayerNodes()

    -- TODO[GridTip 节点不存在，先跳过，待 prefab 补节点后恢复]
    if not XTool.UObjIsNil(self.GridTip) then
        self.GridTip.gameObject:SetActiveEx(false)
    end

    --按钮筛选显示
    self.BtnWeek.gameObject:SetActiveEx(XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ActivityCalendar) and not XUiManager.IsHideFunc)
    self.BtnScreenShot.gameObject:SetActiveEx(not XUiManager.IsHideFunc)

    self.BtnSocial.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.SocialFriend) and not XUiManager.IsHideFunc)
    self.BtnSet.gameObject:SetActiveEx(not XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Setting))
    
    --红点注册
    --self.WeekPointId = self:AddRedPointEvent(self.BtnWeek, self.CheckBtnWeekRedPoint, self, RedPointConditionGroup.Week)
    self:AddRedPointEvent(self.BtnSocial.ReddotObj, self.CheckBtnSocialRedPoind, self, RedPointConditionGroup.Friend)
    self:AddRedPointEvent(self.BtnSet, self.CheckBtnSetRedPoint, self, RedPointConditionGroup.Set)

    self.ScreenPointId = self:AddRedPointEvent(self.BtnScreen, self.CheckBtnScreenRedPoint, self, RedPointConditionGroup.Screen)
end

---音乐播放入口单个视觉态下的显示节点
---@class XUiMainTerminalMusicText
---@field Component UnityEngine.UI.Text
---@field PivotX number 绑定期缓存：pivot 运行期不变，避免每次测量都读一次 Vector2

---@class XUiMainTerminalMusicNode
---@field Content UnityEngine.RectTransform 裁剪框容器（自带 RectMask2D，文本的父节点）
---@field FrameWidth number 绑定期缓存的裁剪框宽度
---@field LayoutGroup XAutoLayoutGroup|nil 裁剪框上的横向布局组：对齐是居中，超框重排会把文本拉回中间，量完必须关掉
---@field Texts XUiMainTerminalMusicText[]
---@field TweenList table 本态在播的文字滚动补间，重开与禁用时按此收口

-- 音乐播放入口显示节点：唯一数据源是按钮的文本分组（组 0 = 各视觉态的 TxtMusicName，组 1 = 各视觉态的 TxtAuthorName），
-- 裁剪框与背景条从文本的父链上取，不按名字找层级，也不再去枚举 NormalObj/PressObj 这些状态根
function XUiMainTerminal:InitMusicPlayerNodes()
    -- 重建绑定前先停掉上一轮的补间：旧节点表被丢弃后补间会失去引用，继续跑在新表指向的同一批 transform 上
    local previousNodes = self._MusicPlayerNodes
    if previousNodes then
        for _, node in ipairs(previousNodes) do
            self:KillMusicPlayerNodeTween(node)
        end
    end

    self._MusicPlayerNodes = {}
    local button = self.BtnMusicPlayer
    if button.TxtGroupList.Count < MusicTextGroupCount then
        XLog.Error("[XUiMainTerminal] BtnMusicPlayer 的 TxtGroupList 未配置歌名/作者分组，音乐文案与滚动都不会生效")
        return
    end

    local nameTxtList = button.TxtGroupList[MusicNameTextGroupId].TxtList
    local authorTxtList = button.TxtGroupList[MusicAuthorTextGroupId].TxtList
    if nameTxtList.Count ~= authorTxtList.Count then
        XLog.Error("[XUiMainTerminal] TxtGroupList 里歌名副本数(" .. nameTxtList.Count
            .. ")与作者副本数(" .. authorTxtList.Count .. ")不一致，缺失的那个状态不会滚动")
    end

    -- 按裁剪框归组：同一个裁剪框下的歌名 + 作者就是同一个视觉态副本
    local nodeByContentId = {}
    for _, groupId in ipairs({ MusicNameTextGroupId, MusicAuthorTextGroupId }) do
        local txtList = button.TxtGroupList[groupId].TxtList
        for i = 0, txtList.Count - 1 do
            local text = txtList[i]
            local contentRect = text.rectTransform.parent:GetComponent(typeof(CS.UnityEngine.RectTransform))
            local contentId = contentRect.gameObject:GetInstanceID()
            local node = nodeByContentId[contentId]
            if not node then
                -- 裁剪框（自带 RectMask2D）在背景条里是偏的，绑定时对齐一次并顺手取宽度，运行期不再重算
                node = {
                    Content = contentRect,
                    FrameWidth = self:CenterMusicClipFrame(contentRect),
                    LayoutGroup = contentRect:GetComponent(typeof(CS.XAutoLayoutGroup)),
                    Texts = {},
                    TweenList = {},
                }
                nodeByContentId[contentId] = node
                table.insert(self._MusicPlayerNodes, node)
            end
            table.insert(node.Texts, { Component = text, PivotX = text.rectTransform.pivot.x })
        end
    end
end

---把裁剪框对齐到背景条（父节点）水平中心
---@param contentRect UnityEngine.RectTransform
---@return number 裁剪框宽度（顺带返回，免得再读一次 rect）
function XUiMainTerminal:CenterMusicClipFrame(contentRect)
    local barRect = contentRect.parent:GetComponent(typeof(CS.UnityEngine.RectTransform))
    -- rect 是结构体：各取一次存局部，别 center / xMin / xMax 各读一遍
    local barBox = barRect.rect
    local contentBox = contentRect.rect
    -- 居中量用 anchoredPosition 表达（UI 布局惯例，写回只传 float）；local 与它的差是锚点常量，取一次即可
    local anchorOffset = contentRect.localPosition.x - contentRect.anchoredPosition.x
    local targetLocalX = barBox.center.x - contentBox.center.x
    contentRect:SetAnchoredPositionX(targetLocalX - anchorOffset)
    return contentBox.width
end

function XUiMainTerminal:RefreshTime()
    local timeOfNow = XTime.GetServerNowTimestamp()
    local dayOfWeek = os.date("%A", timeOfNow)
    self.TxtDate.text = os.date("%m/%d", timeOfNow)
    self.TxtWeekday.text = CS.XTextManager.GetText(dayOfWeek)
    self.BtnWeek:SetNameByGroup(0, os.date("%d", timeOfNow))
    self.BtnWeek:SetNameByGroup(1, os.date("%a", timeOfNow))
    self.TxtTime.text = XTime.TimestampToGameDateTimeString(timeOfNow, "HH:mm")
end

function XUiMainTerminal:RefreshMusicPlayer()
    if XUiManager.IsHideFunc then
        self.BtnMusicPlayer.gameObject:SetActiveEx(false)
    end

    -- 播放列表为空（如分包未下载）时取不到在播曲目，回退到专辑配置
    local template = XMVCA.XMusicPlayer:GetCurCommonBgnCO()
    if not template then
        local albumId = XMVCA.XAudio:GetUiMainNeedPlayedAlbumId()
        template = XMVCA.XAudio:GetAlbumTemplateById(albumId)
    end
    if not template then
        return
    end

    -- 文本走 XUiButton 的文本分组：一次调用覆盖该组在 Normal/Press 等所有状态下的副本，状态增减都不用改这里
    self.BtnMusicPlayer:SetNameByGroup(MusicNameTextGroupId, string.gsub(XUiHelper.ReplaceTextNewLine(template.Name), "\n", ""))
    local author = template.Composer
    if not string.IsNilOrEmpty(template.ComposeBrief) then
        author = template.ComposeBrief
    end
    self.BtnMusicPlayer:SetNameByGroup(MusicAuthorTextGroupId, string.gsub(XUiHelper.ReplaceTextNewLine(author), "\n", ""))
end

---切歌 / 关播放器后统一收口：重刷歌名作者并重排滚动
---（切歌走 EVENT_MUSIC_PLAYER_CHANGE；关播放器也可能切过歌，所以两个入口都落到这里）
function XUiMainTerminal:RefreshMusicPlayerInfo()
    self:RefreshMusicPlayer()
    self:StartMusicNameScroll()
end

function XUiMainTerminal:RefreshSubMenu()
    -- 新版 prefab 子菜单为静态按钮（Content 下 GroupBtn/GroupBtnLayout1），不再走动态表
    local isShowConfig = CS.XGame.ClientConfig:GetInt("IsBtnSceneSettingShow") == SceneSettingShowConfigValue
    self.BtnScreen.gameObject:SetActiveEx(not XUiManager.IsHideFunc and isShowConfig)
end

function XUiMainTerminal:RefreshGridTips()
    -- TODO[GridTip 节点不存在，提示栏刷新待 prefab 补节点后恢复]
    if XTool.UObjIsNil(self.GridTip) then
        return
    end
    local tips = XMVCA.XUiMain:GetScrollTipList(true)
    for idx, value in ipairs(tips) do
        local grid = self.GridTips[idx]
        if not grid then
            local ui
            if idx == 1 then
                ui = self.GridTip
            else
                ui = XUiHelper.Instantiate(self.GridTip, self.PanelMobileList)
            end
            grid = XUiGridTip.New(ui, handler(self, self.OnGridTipClick))
            self.GridTips[idx] = grid
        end
        grid:Refresh(value)
    end

    local tipCount = #tips
    for idx, grid in ipairs(self.GridTips) do
        grid.GameObject:SetActiveEx(idx <= tipCount)
    end
    local childCount = self.PanelMobileList.childCount
    self.ScrollView.transform:SetSiblingIndex(childCount - 1)
end

function XUiMainTerminal:AddItemListener(itemId)
    XDataCenter.ItemManager.AddCountUpdateListener(itemId, function()
        self:RefreshGridTips()
        XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_EXPENSIVE_ITEM_CHANGE)
    end, self)
end

function XUiMainTerminal:RemoveItemListener()
    XDataCenter.ItemManager.RemoveCountUpdateListener(self)
end

--region   ------------------界面事件 start-------------------

-- 大弹窗关闭：无条件收起二级面板（原版 SetSubPanelTerminal 无条件 Close 的防失步语义）。
-- 展开态走完整收起过渡（动画/Terminal/相机归 MenuState 编排）；已收起/失步态直接归位 GO 不播动画
function XUiMainTerminal:OnBtnTanchuangCloseBig()
    local rightMid = self.UiMain.SkinNode.RightMid
    if rightMid.IsShowSubPanel then
        rightMid:SetSubPanelShown(false)
    else
        rightMid:SetSubPanelTerminal(false)
    end
end

--音乐播放器
function XUiMainTerminal:OnBtnMusicPlayerClick()
    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.UiMainMusicAlbum) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnMusicPlayer)
    XLuaUiManager.OpenWithCloseCallback("UiMusicPlayerMain", handler(self, self.RefreshMusicPlayerInfo))
end

--活动日历
function XUiMainTerminal:OnBtnWeekClick()
    XDataCenter.ActivityCalendarManager.SaveWeekClick()
    if self.WeekPointId then
        XRedPointManager.Check(self.WeekPointId)
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnWeek)
    XLuaUiManager.Open("UiWeekCalendar")
end

--拍照分享
function XUiMainTerminal:OnBtnScreenShotClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Photograph) then
        return
    end

    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnScreenShot)
    XLuaUiManager.Open("UiPhotograph")
end

--好友/社交
function XUiMainTerminal:OnBtnSocialClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.SocialFriend) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnSocial)
    XLuaUiManager.Open("UiSocial")
    
    -- 消除红点
    XPlayerManager.RequestRecordPlayerPoint(XFunctionConfig.FunctionalShowId.UiMainTerminalSocial, XFunctionConfig.RedPointType.NewbieFirstShow)
end

--系统设置
function XUiMainTerminal:OnBtnSetClick()
    if not XFunctionManager.DetectionFunction(XFunctionManager.FunctionName.Setting) then
        return
    end
    XUiHelper.RecordBuriedSpotTypeLevelOne(XGlobalVar.BtnBuriedSpotTypeLevelOne.BtnUiMainBtnSet)
    XLuaUiManager.Open("UiSet", false)
end

function XUiMainTerminal:StartMusicNameScroll()
    -- 先停上一轮补间，避免在滚动中途读到偏移后的位置当基准
    for _, node in ipairs(self._MusicPlayerNodes) do
        self:KillMusicPlayerNodeTween(node)
        -- 上一轮结束时是关着的，量位置前先打开
        if node.LayoutGroup then
            node.LayoutGroup.enabled = true
        end
    end

    local measureNode = self:GetMusicMeasureNode()
    -- 分组没配时绑定期已报错、节点表为空，这里直接不滚，别让主界面 Show 崩在配置缺口上
    if not measureNode then
        return
    end
    -- 先重排：XAutoLayoutGroup 只在重排时把子节点摆到新位置，基准位置要从重排后取
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(measureNode.Content)

    -- 一次遍历同时拿基准位置与左右边界：anchoredPosition 是结构体，每条文本只读一次；宽度用 preferredWidth（float）
    local baseXList, leftEdge, rightEdge = {}, nil, nil
    for i, musicText in ipairs(measureNode.Texts) do
        local rectTransform = musicText.Component.rectTransform
        local anchoredX = rectTransform.anchoredPosition.x
        local width = musicText.Component.preferredWidth
        baseXList[i] = anchoredX
        local left = anchoredX - width * musicText.PivotX
        local right = left + width
        if leftEdge == nil or left < leftEdge then leftEdge = left end
        if rightEdge == nil or right > rightEdge then rightEdge = right end
    end

    local frameWidth = measureNode.FrameWidth
    local textWidth = rightEdge - leftEdge
    local overflow = textWidth - frameWidth
    -- 不超框：文本在裁剪框内居中；超框：头部贴框，整段滚出框后重来
    local textLeft
    if overflow > 0 then
        textLeft = -leftEdge
    else
        textLeft = (frameWidth - textWidth) / 2 - leftEdge
    end
    local duration = textWidth / MusicNameScrollSpeed

    for _, node in ipairs(self._MusicPlayerNodes) do
        -- 摆位与补间都只传浮点（SetAnchoredPositionX / DOAnchorPosX），不读不建 Vector3
        for i, musicText in ipairs(node.Texts) do
            local rectTransform = musicText.Component.rectTransform
            local startX = baseXList[i] + textLeft
            rectTransform:SetAnchoredPositionX(startX)
            if overflow > 0 then
                table.insert(node.TweenList, self:CreateMusicTextTween(rectTransform, startX - textWidth, duration))
            end
        end
        -- 量完就关：它居中对齐，之后任何一次重排都会把摆好的起点改回居中
        if node.LayoutGroup then
            node.LayoutGroup.enabled = false
        end
    end
end

---整段文字滚出裁剪框后从起点重来（Restart）：此刻窗内已无内容，瞬跳回起点看不出来
function XUiMainTerminal:CreateMusicTextTween(textRectTransform, targetX, duration)
    return textRectTransform:DOAnchorPosX(targetX, duration, false):SetEase(CsTween.Ease.Linear)
        :SetLoops(-1, CsTween.LoopType.Restart):SetDelay(TipsMainViewTextMovePauseInterval)
end

---测量节点：各视觉态里只有当前那份是激活的，未激活的态不参与布局、量出来是旧宽度，故统一用激活态量
---@return XUiMainTerminalMusicNode|nil 分组未配置时为空
function XUiMainTerminal:GetMusicMeasureNode()
    for _, node in ipairs(self._MusicPlayerNodes) do
        if node.Content.gameObject.activeInHierarchy then
            return node
        end
    end
    return self._MusicPlayerNodes[1]
end

-- 停止某状态节点的歌名滚动并清空记录（重开、切歌、界面禁用时统一收口）
function XUiMainTerminal:KillMusicPlayerNodeTween(node)
    for _, tween in ipairs(node.TweenList) do
        tween:Kill()
    end
    node.TweenList = {}
end

function XUiMainTerminal:OnGridTipClick(skipId)
    XFunctionManager.SkipInterface(skipId)
    -- if tipType == XEnumConst.Ui_MAIN.TerminalTipType.MonthlyCard then
    --     XDataCenter.PurchaseManager.SetYKContinueBuy()
    --     XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.YK)
    -- elseif tipType == XEnumConst.Ui_MAIN.TerminalTipType.Gift then
    --     XLuaUiManager.Open("UiPurchase", XPurchaseConfigs.TabsConfig.LB)
    -- elseif tipType == XEnumConst.Ui_MAIN.TerminalTipType.Dorm then
    --     XHomeDormManager.EnterDorm(XPlayer.Id, nil, false, function()
    --         XLuaUiManager.Open("UiDormTerminalSystem")
    --     end)
    -- end
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
    CsXGameEventManager.Instance:Notify(XEventId.EVENT_MAINUI_TERMINAL_STATUS_CHANGE)
end

--endregion------------------界面事件 finish------------------

--region   ------------------红点检查 start-------------------
function XUiMainTerminal:CheckBtnWeekRedPoint(count)
    self.BtnWeek:ShowReddot(count >= 0 and XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.ActivityCalendar))
end

function XUiMainTerminal:CheckBtnSocialRedPoind(count)
    self.BtnSocial:ShowReddot(count >= 0 and XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.SocialFriend))
end

function XUiMainTerminal:CheckBtnSetRedPoint(count)
    self.BtnSet:ShowReddot(count >= 0)
end

function XUiMainTerminal:CheckBtnScreenRedPoint(count)
    self.BtnScreen:ShowReddot(count >= 0)
end
--endregion------------------红点检查 finish------------------

---@overload
function XUiMainTerminal:AfterChangeColorCb()
    -- 主题颜色变化后：新版 prefab 子菜单为静态按钮，无需动态表重建；仅红点检查
    XRedPointManager.Check(self.ScreenPointId)
end

return XUiMainTerminal
