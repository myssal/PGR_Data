---@class XScenePanelSkin : XUiNode
---皮肤页签面板：皮肤列表数据/选中预览/同步按钮逻辑
---挂在 PanelSkinList 节点上（节点自带 UiObject），页级控件复用场景页同构副本：
---BtnSyncMainScene=同步按钮三态（镜像场景页 RefreshSyncBtnState）、BtnGet=未拥有可跳转获取、
---BtnEffectPreview=效果预览、ToggleSyncMainScene=联动应用勾选、Bg/TxtSceneName=名称标题栏
---（BtnApply 节点闲置：prefab 默认隐藏，皮肤页同步按钮走 BtnSyncMainScene，与场景页同构）
local XScenePanelSkin = XClass(XUiNode, "XScenePanelSkin")

local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
local XDynamicSkinGrid = require("XUi/XUiSceneSettingMain/Grid/XDynamicSkinGrid")

function XScenePanelSkin:OnStart()
    self.DynamicTableSkin = XDynamicTableNormal.New(self.GameObject)
    self.DynamicTableSkin:SetProxy(XDynamicSkinGrid, self)
    self.DynamicTableSkin:SetDelegate(self)
    self.DynamicTableSkin:SetDynamicEventDelegate(function(event, index, grid)
        self:OnDynamicTableEvent(event, index, grid)
    end)

    -- 联动应用勾选框复用 ToggleSyncMainScene 节点（Toggle 型 XUiButton，NameList 绑的是 RectTransform）
    self.BtnLinkApply = self.ToggleSyncMainScene:GetComponent(typeof(CS.XUiComponent.XUiButton))

    -- 注册方式镜像场景页 OnStart（XUiButton.CallBack 直赋）
    self.BtnSyncMainScene.CallBack = function()
        self:OnBtnSyncMainSceneClick()
    end
    self.BtnGet.CallBack = function()
        self:OnBtnGetClick()
    end
    -- Toggle 型 XUiButton：框架 pointer-up 已翻转视觉态，CallBack 收到新状态（1=勾选/0=取消），
    -- 惯用法见 XUiStrongholdBattleRoleRoom:OnBtnSupportToggleClicked
    self.BtnLinkApply.CallBack = function(state)
        self:OnBtnLinkApplyClick(state)
    end
    self.BtnEffectPreview.CallBack = function()
        self:OnBtnSkinEffectPreviewClick()
    end

    -- 皮肤页无随机池/次要设置语义，隐藏 PanelBtn 副本中场景页专属控件
    -- （BtnSyncMainScene/BtnGet 不藏：与场景页同构，由 RefreshSyncBtnState 按状态换显）
    self.ToggleRandomScene.gameObject:SetActiveEx(false)
    self.BtnSceneSetting2.gameObject:SetActiveEx(false)
    self.BtnAdd.gameObject:SetActiveEx(false)
    self.BtnRemove.gameObject:SetActiveEx(false)
end

function XScenePanelSkin:OnEnable()
    -- 装配态变更后重排列表并重标"使用中"（镜像场景页订阅 EVENT_PHOTO_SYNC_CHANGE_TO_MAIN）：
    -- 只在页签可见期订阅，不可见期间的变更由本次 RefreshSkinList 统一取最新装配态
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.RefreshSkinListByServerSync, self)
    self:RefreshSkinList()
end

function XScenePanelSkin:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.RefreshSkinListByServerSync, self)
end

function XScenePanelSkin:OnDestroy()
    -- 销毁链（DestroyChildNodes）不补发 OnDisable：可见态被销毁时监听须在此摘除，防死面板继续收事件
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, self.RefreshSkinListByServerSync, self)
end

function XScenePanelSkin:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_INIT then
        grid:Init()
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local skinId = self.SkinIdList[index]
        grid:RefreshDisplay(skinId)
        grid:SetSelect(index == self.CurSelectedSkinIndex)
        if index == self.CurSelectedSkinIndex then
            self.CurSelectedSkinGrid = grid
            -- 镜像场景页：列表默认选中的皮肤即视为已查看，消除其蓝点
            XMVCA.XMainUiSkin:ExRemoveSkinNew(skinId)
            grid:RefreshRedPoint()
        end
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_TOUCHED then
        local skinId = self.SkinIdList[index]
        if self.CurSelectedSkinId == skinId then
            return
        end
        self.CurSelectedSkinId = skinId
        self.CurSelectedSkinIndex = index
        -- 点选即时切换选中高亮，不等下次 reload；先灭旧再亮新，且跳过自身（新==旧时先亮后灭会误灭）
        if self.CurSelectedSkinGrid and self.CurSelectedSkinGrid ~= grid then
            self.CurSelectedSkinGrid:SetSelect(false)
        end
        grid:SetSelect(true)
        self.CurSelectedSkinGrid = grid
        -- 点选即已查看：消除该涂装的蓝点（镜像场景页 RemoveNewSceneTempData）
        XMVCA.XMainUiSkin:ExRemoveSkinNew(skinId)
        grid:RefreshRedPoint()
        self:RefreshSkinDisplay()
        self:RefreshSyncBtnState()
        -- 选中皮肤设预览态，让 UiMain 实时换肤预览
        self:SetSkinPreview(skinId)
    end
end

---显示用当前皮肤：装配态优先，cur=0（新号未装配）兜底默认皮肤，保证列表始终有"使用中"项可置顶。
function XScenePanelSkin:GetDisplayMainUiSkinId()
    local skinId = XMVCA.XMainUiSkin:ExGetMainUiSkinId()
    if not XTool.IsNumberValid(skinId) or skinId == 0 then
        skinId = XMVCA.XMainUiSkin:ExGetDefaultSkinId()
    end
    return skinId
end

---设皮肤预览态并派发事件，让 UiMain 实时换肤预览（参考 XUiSceneTip:OnUIToggleThemeValueChanged）。
function XScenePanelSkin:SetSkinPreview(skinId)
    if not XTool.IsNumberValid(skinId) or skinId == 0 then
        XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
    else
        XMVCA.XMainUiSkin:ExSetPreviewMainUiSkinId(skinId)
    end
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
end

---清皮肤预览态并派发事件，让 UiMain 主题回装配态（参考 XUiSceneTip:ClearThemePackPreview）。
function XScenePanelSkin:ClearSkinPreview()
    if XMVCA.XMainUiSkin:ExGetPreviewMainUiSkinId() ~= 0 then
        XMVCA.XMainUiSkin:ExClearPreviewMainUiSkinId()
        XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, XMVCA.XMainUiSkin:ExGetCurMainUiSkinId())
    end
end

---切页签时选中态重置为大厅装配态
function XScenePanelSkin:ResetSelection()
    self.CurSelectedSkinId = self:GetDisplayMainUiSkinId()
    self.CurSelectedSkinIndex = nil
end

---皮肤列表排序：使用中置顶 → 已拥有优先 → 末级按 Priority 降序（Priority 与上线顺序同增，新的在前，对齐场景页方向）
function XScenePanelSkin:GetSortedSkinIdList()
    local skinIdList = XMVCA.XMainUiSkin:ExGetSkinIdList()
    local curSkinId = self:GetDisplayMainUiSkinId()
    -- 返回表归 agency 所有（空表时是共享只读 table.empty），排序副本不得就地改写入参
    local sortedList = {}
    for i, skinId in ipairs(skinIdList) do
        sortedList[i] = skinId
    end
    table.sort(sortedList, function(a, b)
        local aUsing = (a == curSkinId) and 0 or 1
        local bUsing = (b == curSkinId) and 0 or 1
        if aUsing ~= bUsing then
            return aUsing < bUsing
        end
        --已拥有的排在未拥有的前面
        local hasA = XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(a)
        local hasB = XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(b)
        if hasA ~= hasB then
            return hasA
        end
        local aRow = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(a)
        local bRow = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(b)
        return (aRow and aRow.Priority or 0) > (bRow and bRow.Priority or 0)
    end)
    return sortedList
end

function XScenePanelSkin:RefreshSkinList()
    -- 记下列表本次刷新所用的装配态，供 RefreshSkinListByServerSync 判别装配态是否真的变了
    self._AssemblySkinId = XMVCA.XMainUiSkin:ExGetMainUiSkinId()
    local dataList = self:GetSortedSkinIdList()
    self.SkinIdList = dataList
    self.DynamicTableSkin:SetDataSource(dataList)
    if not self.CurSelectedSkinId then
        self.CurSelectedSkinId = self:GetDisplayMainUiSkinId()
    end
    local _, index = table.contains(dataList, self.CurSelectedSkinId)
    self.CurSelectedSkinIndex = index and index or 1
    self.DynamicTableSkin:ReloadDataASync(self.CurSelectedSkinIndex)
    self:RefreshSkinDisplay()
    self:RefreshSyncBtnState()
    -- 进入皮肤页即预览当前选中皮肤，让 UiMain 实时换肤
    self:SetSkinPreview(self.CurSelectedSkinId)
end

---装配态变更（本页应用成功或其他入口应用）后重排列表、重标"使用中"，镜像 XUiSceneSettingMain:RefreshPanelSceneByServerSync。
---本事件点选预览也会派发，只认装配态 id 变化，避免浏览时列表重排跳动。
function XScenePanelSkin:RefreshSkinListByServerSync()
    if XMVCA.XMainUiSkin:ExGetMainUiSkinId() == self._AssemblySkinId then
        return
    end
    self.CurSelectedSkinId = self:GetDisplayMainUiSkinId()
    self:RefreshSkinList()
end

function XScenePanelSkin:RefreshSkinDisplay()
    if not self.CurSelectedSkinId then
        return
    end
    local row = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(self.CurSelectedSkinId)
    if not row then
        return
    end
    -- 刷名称
    self.TxtSceneName.text = row.Name or ""
end

-- 刷新皮肤同步按钮状态（镜像 XUiSceneSettingMain:RefreshSyncBtnState，按钮槽内 BtnSyncMainScene/BtnGet 换显）
-- 文案复用场景页 SceneSetting* key：SetName 会改写按钮全部状态的 Text，每态必须重设（场景页同款）；
-- prefab 上的按钮文案仅为初值，首次刷新即被覆盖
function XScenePanelSkin:RefreshSyncBtnState()
    local stateEnum = XEnumConst.Ui_MAIN.UiSceneSettingMainBtnSyncState
    local skinId = self.CurSelectedSkinId
    if not skinId then
        self.BtnLinkApply.gameObject:SetActiveEx(false)
        return
    end

    -- 界面页联动勾选显隐：皮肤 LinkBackground 有值（有配套场景）且联动物体被玩家持有才显示 ToggleSyncMainScene
    local linkBg = XMVCA.XMainUiSkin:ExGetLinkBackground(skinId)
    local hasOwnedLinkScene = XTool.IsNumberValid(linkBg) and XDataCenter.PhotographManager.CheckSceneIsHaveById(linkBg)
    self.BtnLinkApply.gameObject:SetActiveEx(hasOwnedLinkScene)

    -- 主题包整体一致性：联动勾选 + 有配套场景 + 配套场景已拥有 → 判装配态场景/皮肤是否都指向该配套组合
    local bLinkApply = XMVCA.XMainUiSkin:ExIsLinkApply()
    local bThemePackInconsistent = bLinkApply and hasOwnedLinkScene
        and not XMVCA.XMainUiSkin:ExIsThemePackConsistent(linkBg, skinId)

    -- 使用中只认装配态（ExGetMainUiSkinId），避免 SetSkinPreview 预览态被误判为"使用中"
    if XMVCA.XMainUiSkin:ExGetMainUiSkinId() == skinId then
        if bThemePackInconsistent then
            -- 皮肤已是大厅当前皮肤，但场景不是配套场景（整体不一致）→ 整体亮起【应用】
            self.BtnGet.gameObject:SetActiveEx(false)
            self.BtnSyncMainScene.gameObject:SetActiveEx(true)
            self.BtnSyncMainScene:SetName(XUiHelper.GetText('SkinSettingApply'))
            self.BtnSyncMainScene:SetButtonState(0)
            self.BtnTongBlackState = stateEnum.Enable
        else
            --禁用，并显示"使用中"
            self.BtnGet.gameObject:SetActiveEx(false)
            self.BtnSyncMainScene.gameObject:SetActiveEx(true)
            self.BtnSyncMainScene:SetName(XUiHelper.GetText('SceneSettingUsing'))
            self.BtnSyncMainScene:SetButtonState(3)
            self.BtnTongBlackState = stateEnum.Using
        end
    elseif not XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(skinId) then
        local skipId = XMVCA.XMainUiSkin:ExGetSkipId(skinId)
        if XTool.IsNumberValid(skipId) and skipId ~= 0 then
            self.BtnSyncMainScene.gameObject:SetActiveEx(false)
            self.BtnGet.gameObject:SetActiveEx(true)
        else
            self.BtnSyncMainScene.gameObject:SetActiveEx(true)
            self.BtnGet.gameObject:SetActiveEx(false)
            --禁用,并显示"未解锁"
            self.BtnSyncMainScene:SetName(XUiHelper.GetText('SceneSettingLock'))
            self.BtnSyncMainScene:SetButtonState(3)
            self.BtnTongBlackState = stateEnum.Lock
        end
    else
        --开启
        self.BtnGet.gameObject:SetActiveEx(false)
        self.BtnSyncMainScene.gameObject:SetActiveEx(true)
        local isThemePackNotApplied = bThemePackInconsistent and XDataCenter.PhotographManager.GetCurSceneId() ~= linkBg
        local textKey = isThemePackNotApplied and 'SkinSettingApply' or 'SceneSettingNormal'
        self.BtnSyncMainScene:SetName(XUiHelper.GetText(textKey))

        self.BtnSyncMainScene:SetButtonState(0)
        self.BtnTongBlackState = stateEnum.Enable
    end

    -- 联动勾选选中态回设（显隐已在函数顶部按 LinkBackground 处理）；
    -- 本节点是 Toggle 型 XUiButton 而非 Unity Toggle，勾选态用 Select/Normal 表达）
    self.BtnLinkApply:SetButtonState(XMVCA.XMainUiSkin:ExIsLinkApply() and CS.UiButtonState.Select or CS.UiButtonState.Normal)
end

function XScenePanelSkin:OnBtnLinkApplyClick(state)
    -- 镜像 XUiSceneSettingMain:OnUiSetRadioClick（读勾选态 → ExSetLinkApply → 刷新同步按钮）。
    -- 本节点是 Toggle 型 XUiButton：框架 pointer-up 已翻转视觉态，state 即新勾选态（1=勾选/0=取消）
    local isOn = state == 1
    XMVCA.XMainUiSkin:ExSetLinkApply(isOn)
    self:RefreshSyncBtnState()
end

-- 镜像 XUiSceneSettingMain:OnBtnSyncMainSceneClick：联动勾选且配套场景已拥有时整体应用主题包，否则只换皮肤
function XScenePanelSkin:OnBtnSyncMainSceneClick()
    --判断按钮是否可交互
    local stateEnum = XEnumConst.Ui_MAIN.UiSceneSettingMainBtnSyncState
    if self.BtnTongBlackState == stateEnum.Enable then
        local skinId = self.CurSelectedSkinId
        if XMVCA.XMainUiSkin:ExIsLinkApply() then
            local linkBg = XMVCA.XMainUiSkin:ExGetLinkBackground(skinId)
            if XTool.IsNumberValid(linkBg) and linkBg ~= 0 and XDataCenter.PhotographManager.CheckSceneIsHaveById(linkBg) then
                XMVCA.XMainUiSkin:ExApplyThemePack(linkBg, skinId, function ()
                    self:RefreshSyncBtnState()
                    XUiManager.TipText("MainUiSkinThemeApplySuccess")
                end)
                return
            end
        end
        --执行应用
        XMVCA.XMainUiSkin:ExChangeMainUiSkin(skinId, function ()
            self:RefreshSyncBtnState()
            XUiManager.TipText("MainUiSkinApplySuccess")
        end)
    elseif self.BtnTongBlackState == stateEnum.Lock then
        --提示其解锁方式
        local row = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(self.CurSelectedSkinId)
        XUiManager.TipError(row and row.LockDec or "")
    end
end

-- 镜像 XUiSceneSettingMain:OnBtnGetClick
function XScenePanelSkin:OnBtnGetClick()
    local skipId = XMVCA.XMainUiSkin:ExGetSkipId(self.CurSelectedSkinId)

    if XTool.IsNumberValid(skipId) then
        XFunctionManager.SkipInterface(skipId)
    end
end

function XScenePanelSkin:OnBtnSkinEffectPreviewClick()
    -- 与场景页 BtnEffectPreview 同款：DarkEnable 过渡期间全局 Mask 拦截点击，
    -- Dark 全屏层（根级 SafeAreaContentPane/Dark）在预览 UI 打开期间兜底防穿透，
    -- 预览关闭回来由 XUiSceneSettingMain:OnEnable 的 DarkDisable 复原
    self.Parent:PlayAnimationWithMask("DarkEnable", function()
        XMVCA.XMainUiSkin:ExOpenMainUiSkinPreview(self.CurSelectedSkinId, "UiSceneUiTip", XMVCA.XMainUiSkin.PreviewOpenType.Assembly)
    end)
end

return XScenePanelSkin
