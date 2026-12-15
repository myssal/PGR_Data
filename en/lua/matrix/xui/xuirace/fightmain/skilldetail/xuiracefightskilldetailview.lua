local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightSkillDetailView : XUiNode 技能详情面板视图（折叠开关 + 角色信息 + 内容面板持有）
---@field BtnClose XUiComponent.XUiButtonExt 折叠按钮（收起态）
---@field BtnClose02 XUiComponent.XUiButtonExt 折叠按钮（展开态）
---@field BtnCloseMask XUiComponent.XUiButtonExt 空白区域关闭按钮
---@field SkillLayout UnityEngine.RectTransform 技能详情内容挂载点（LayoutView 宿主节点）
---@field TxtName UnityEngine.UI.Text 角色名
---@field TxtNum UnityEngine.UI.Text 赛道名
---@field ImgBg01 UnityEngine.UI.Image 底板
---@field ImgBg UnityEngine.UI.Image 队伍换色底板（红/蓝）
---@field PanelHead UiObject 头像
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMain
---@field _Control XRaceControl
---@field private _HeadCell XUiGridRaceScheduleHead|nil 内嵌赛程头像格
local XUiRaceFightSkillDetailView = XClass(XUiNode, "XUiRaceFightSkillDetailView")

--region 根动画名收敛（主界面只传语义 Key，动画名变化只改这里）
XUiRaceFightSkillDetailView._RootAnim = {
    Expand = "PanelSkillDetailExpand",  --展开
    Storage = "PanelSkillDetailStorage" --收起
}
--endregion

function XUiRaceFightSkillDetailView:InitComponents()
    self.BtnCloseMask:AddLuaEventListener(self._OnBtnCloseMaskClick, self)
    self.BtnClose:AddLuaEventListener(self._OnBtnCloseClick, self)
    if self.BtnClose02 then
        self.BtnClose02:AddLuaEventListener(self._OnBtnCloseClick, self)
    end
end

function XUiRaceFightSkillDetailView:OnStart()
    self:InitComponents()
    --折叠状态（初始 false=收起，BtnClose 显示/BtnClose02 隐藏靠 prefab 默认值）
    self._IsExpanded = false
    self.BtnCloseMask.gameObject:SetActive(false)
    --内嵌赛程头像格：禁用点击防局内误弹局外详情，关闭归零保持 prefab 摆位
    if not XTool.UObjIsNil(self.PanelHead) then
        self._HeadCell = XUiGridRaceScheduleHead.New(self.PanelHead, self, false, false, false)
    end
    --内容面板懒创建（首次展开时构建，保持原有时机）
    self._SkillDetailLayoutView = nil
end

function XUiRaceFightSkillDetailView:OnEnable()
    self:AddUIEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_ROOT_UI_ANIM_FIN, self._OnRootUiAnimFin, self)
end

function XUiRaceFightSkillDetailView:OnDisable()
    self:RemoveUIEventListener(XMVCA.XRace.EventIds.EVENT_VIEW_ROOT_UI_ANIM_FIN, self._OnRootUiAnimFin, self)
end

function XUiRaceFightSkillDetailView:OnDestroy()
    self._HeadCell = nil
end

---region ui event

---折叠按钮（一期原时序）：翻转展开状态 → 按钮立即互换 → 播根动画 → 刷新内容
---（根级 Timeline 挂在主界面根 Animation 目录，View 不直接播，统一走 EVENT_VIEW_PLAY_ROOT_UI_ANIM）
---BtnClose=展开按钮（收起态显示）；BtnClose02=收起按钮（展开态显示）
function XUiRaceFightSkillDetailView:_OnBtnCloseClick()
    self._IsExpanded = not self._IsExpanded
    self:_SwitchBtn(self._IsExpanded)
    local animKey = self._IsExpanded and "Expand" or "Storage"
    if not XUiRaceFightSkillDetailView._RootAnim[animKey] then
        XLog.Warning("[SkillDetailView] 未配置的动画 Key=" .. tostring(animKey))
        return
    end
    self:DispatchUIEvent(XMVCA.XRace.EventIds.EVENT_VIEW_PLAY_ROOT_UI_ANIM, animKey)
    self:UpdateSkillInfo(self:_GetCurCharacterId(), self:_GetCurIndex())
end

function XUiRaceFightSkillDetailView:_OnBtnCloseMaskClick()
    if self._IsExpanded then
        self:_OnBtnCloseClick()
    end
end

---endregion

---region event

---主界面根动画播完抛回（AnimFin）：按钮按一期原时序已在点击时即时互换；
---Fin 事件保留作动画完成通知，后续需要等动画的表现挂此处
---@param animKey string 动画语义 Key
---@param state any 动画完成状态
function XUiRaceFightSkillDetailView:_OnRootUiAnimFin(animKey, state)
end

---endregion

---按钮显隐互换（一期原时序：点击瞬间两方向都立即切）
---BtnCloseMask/BtnClose02 随展开显示；BtnClose（展开按钮）随收起显示
---@param isExpanded boolean 展开状态
function XUiRaceFightSkillDetailView:_SwitchBtn(isExpanded)
    self.BtnCloseMask.gameObject:SetActive(isExpanded)
    if self.BtnClose02 then
        self.BtnClose02.gameObject:SetActive(isExpanded)
        self.BtnClose.gameObject:SetActive(not isExpanded)
    end
end

---region 播放接口

---按选中角色刷新技能详情（对外）：展开态填数据（懒创建内容面板），收起态不做事
---@param characterId number 角色Id
---@param index number 赛道索引
function XUiRaceFightSkillDetailView:UpdateSkillInfo(characterId, index)
    if not self._IsExpanded then
        return
    end
    --角色信息（头像/名字/赛道/队伍换色，prefab 引用挂 View 层）
    local config = self._Control:GetConfigControl():GetRaceCharacterById(characterId)
    if self._HeadCell then
        self._HeadCell:SetRoleId(characterId)
    end
    self.TxtName.text = config.Name
    self.TxtNum.text = self._Control:GetRoadNameByIndex(index)
    self:_RefreshTeamColor(characterId)

    if not self._SkillDetailLayoutView then
        local XUiRaceFightSkillDetailLayoutView = require("XUi/XUiRace/FightMain/SkillDetail/XUiRaceFightSkillDetailLayoutView")
        self._SkillDetailLayoutView = XUiRaceFightSkillDetailLayoutView.New(self.SkillLayout, self)
        self._SkillDetailLayoutView:Open()
    end
    self._SkillDetailLayoutView:SetRaceId(characterId, index)
end

---队伍换色：按角色所属队伍同步刷 TxtName 与 ImgBg01（红/蓝；无队伍不动）
---@param characterId number
function XUiRaceFightSkillDetailView:_RefreshTeamColor(characterId)
    local teamColor = self._Control:GetTeamColorByCharacterId(characterId)
    if not teamColor then
        return
    end
    if not XTool.UObjIsNil(self.TxtName) then
        self.TxtName.color = teamColor
    end
    if not XTool.UObjIsNil(self.ImgBg01) then
        self.ImgBg01.color = teamColor
    end
end

---查询当前展开状态（主界面埋点 Record(4/5) 分支判断用）
---@return boolean
function XUiRaceFightSkillDetailView:IsExpanded()
    return self._IsExpanded
end

---endregion

---取当前选中角色Id/索引（主界面状态经 FightControl 查询）
---@return number
function XUiRaceFightSkillDetailView:_GetCurCharacterId()
    local index = self:_GetCurIndex()
    return self.Parent._RaceIds[index]
end

---@return number
function XUiRaceFightSkillDetailView:_GetCurIndex()
    return self._Control:GetFightControl():GetSelectedIndex()
end

return XUiRaceFightSkillDetailView
