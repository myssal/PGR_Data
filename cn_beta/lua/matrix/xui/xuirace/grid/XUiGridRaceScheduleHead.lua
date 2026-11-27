--region 赛程头像声明

---@class XUiGridRaceScheduleHead : XUiNode
---@field Parent XUiGridRaceScheduleGroup
---@field private _Control XRaceControl 赛事控制器
---@field RImgHead UnityEngine.UI.RawImage|nil 角色头像
---@field ImgNormalBg UnityEngine.UI.Image|nil 队伍底板
---@field ImgKuang UnityEngine.UI.Image|nil 队伍边框
---@field EmptyBg UnityEngine.RectTransform|nil 无角色占位背景
---@field GoTagOut UnityEngine.RectTransform 淘汰标签（调用方经 SetTagOutActivity 显控）
---@field private _IsChampion boolean|nil 是否总冠军头像
---@field private _RoleId number|nil 当前展示角色编号
local XUiGridRaceScheduleHead = XClass(XUiNode, "XUiGridRaceScheduleHead")

--endregion 赛程头像声明

--region 头像初始化与展示

---@param isChampion boolean 是否总冠军
---@param enableClick boolean|nil 是否注册内部点击，默认启用；父级负责点击时传false
---@param resetPosition boolean|nil 是否归零 localPosition，默认归零；保持克隆摆位时传false
function XUiGridRaceScheduleHead:OnStart(isChampion, enableClick, resetPosition)
    self._IsChampion = isChampion
    if enableClick ~= false then
        XUiHelper.RegisterClickEvent(self, self.BtnClick, self.OnBtnClick)
    end
    if resetPosition ~= false then
        self.Transform.localPosition = CS.UnityEngine.Vector3.zero
    end
end

---列表克隆统一入口（XTool.UpdateDynamicItem 回调；升降标记缺省）
---@param roleId number|nil
function XUiGridRaceScheduleHead:Update(roleId)
    self:SetRoleId(roleId)
end

---@param roleId number|nil
---@param isUp boolean|nil
---@param isDown boolean|nil
function XUiGridRaceScheduleHead:SetRoleId(roleId, isUp, isDown)
    local roleCfg
    if XTool.IsNumberValid(roleId) then
        roleCfg = self._Control:GetRaceCharacterById(roleId)
    end
    local hasRole = roleCfg ~= nil and not string.IsNilOrEmpty(roleCfg.Icon)
    if hasRole then
        self._RoleId = roleId
    else
        self._RoleId = nil
    end

    if hasRole or not self._IsChampion then
        self:Open()
    end
    if not XTool.UObjIsNil(self.PanelRole) then
        self.PanelRole.gameObject:SetActiveEx(true)
    end
    self:_SetHeadVisible(hasRole)
    if hasRole and not XTool.UObjIsNil(self.RImgHead) then
        self.RImgHead:SetRawImage(roleCfg.Icon)
    end
    if not XTool.UObjIsNil(self.ImgMask) then
        self.ImgMask.gameObject:SetActiveEx(hasRole and isDown == true)--淘汰
    end
    if not XTool.UObjIsNil(self.ImgWinBg) then
        self.ImgWinBg.gameObject:SetActiveEx(hasRole and not self._IsChampion and isUp == true)--晋升
    end
    self:_RefreshTeamColor(self._RoleId)
end

---淘汰标签显隐（调用方显式控制：队员弹窗等按淘汰态调用）
---@param isActive boolean
function XUiGridRaceScheduleHead:SetTagOutActivity(isActive)
    self.GoTagOut.gameObject:SetActiveEx(isActive)
end

---切换头像与空位背景，边框保持启用；冠军空位关闭整个节点
---@param isVisible boolean 是否有可展示的角色
function XUiGridRaceScheduleHead:_SetHeadVisible(isVisible)
    local headImage = self.RImgHead
    if not XTool.UObjIsNil(headImage) then
        headImage.gameObject:SetActiveEx(isVisible)
    end

    local kuang = self.ImgKuang
    if not XTool.UObjIsNil(kuang) then
        kuang.gameObject:SetActiveEx(true)
    end

    local emptyBg = self.EmptyBg
    if not XTool.UObjIsNil(emptyBg) then
        emptyBg.gameObject:SetActiveEx(not isVisible)
    end

    if not isVisible and self._IsChampion then
        self:Close()
    end
end

--endregion 头像初始化与展示

--region 队伍颜色

---边框使用所属队伍颜色，无角色或无队伍时使用默认颜色
---@param roleId number|nil
function XUiGridRaceScheduleHead:_RefreshTeamColor(roleId)
    local color
    if XTool.IsNumberValid(roleId) then
        color = self._Control:GetTeamColorByCharacterId(roleId)
    end
    if not color then
        color = XUiHelper.Hexcolor2Color(XMVCA.XRace.Enum.TeamDisplayColor.None)
    end

    local kuang = self.ImgKuang
    if not XTool.UObjIsNil(kuang) and kuang.color ~= nil then
        kuang.color = color
    end
end

--endregion 队伍颜色

--region 角色详情交互

---设置自定义点击回调（覆盖默认开详情弹框行为；传 nil fun 恢复默认）
---@param caller table 回调宿主
---@param fun function|nil 回调（收 caller、roleId）
function XUiGridRaceScheduleHead:SetClickBtnCallBack(caller, fun)
    self._ClickCaller = caller
    self._ClickFun = fun
end

function XUiGridRaceScheduleHead:OnBtnClick()
    if self._ClickFun then
        self._ClickFun(self._ClickCaller, self._RoleId)
        return
    end
    if XTool.IsNumberValid(self._RoleId) then
        local align = self.Parent.Transform.anchoredPosition.x < 0 and XEnumConst.Race.TipAlign.Left or XEnumConst.Race.TipAlign.Right
        XLuaUiManager.Open("UiRaceMemberDetail", self._RoleId, self.Parent.Transform, align)
    end
end

--endregion 角色详情交互

--region 赛程头像导出

return XUiGridRaceScheduleHead

--endregion 赛程头像导出
