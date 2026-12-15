-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMemberDetail : XLuaUi 角色详情Tip弹框（壳：关闭+内容视图挂载+跟随定位；内容统一走 XUiRaceCharDetailView）
---@field RoleDetailView UiObject 内容视图挂载点（XUiRaceCharDetailView）
---@field BtnClose XUiComponent.XUiButton 关闭按钮
-- ======== AUTO FIELDS END ========
---@field _Control XRaceControl
---@field private _CharDetailView XUiRaceCharDetailView
local XUiRaceMemberDetail = XLuaUiManager.Register(XLuaUi, "UiRaceMemberDetail")

function XUiRaceMemberDetail:OnAwake()
    self.BtnClose:AddLuaEventListener(self._OnBtnCloseClick, self)
end

--region ui event

function XUiRaceMemberDetail:_OnBtnCloseClick()
    self:Close()
end

--endregion

function XUiRaceMemberDetail:OnStart(roleId, dimObj, alignment)
    local endTime = self._Control:GetTime()
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
            return
        end
    end)

    --内容填充委托内容视图
    local XUiRaceCharDetailView = require("XUi/XUiRace/MemberDetailPopup/XUiRaceCharDetailView")
    self._CharDetailView = XUiRaceCharDetailView.New(self.RoleDetailView, self)
    self._CharDetailView:SetRoleId(roleId)

    if XTool.UObjIsNil(dimObj) then
        return
    end

    --防止Ui闪一下：下一帧激活+重排+定位（Pro 类级回调，参数经黑板传递）
    self._TipAlign = alignment
    self._TipDimObj = dimObj
    self.RoleDetailView.gameObject:SetActive(false)
    XScheduleManagerPro.ScheduleNextFrame(XUiRaceMemberDetail._OnNextFrameScheduleCb, self)
end

function XUiRaceMemberDetail:OnDestroy()
    XScheduleManagerPro.UnSchedule(XUiRaceMemberDetail._OnNextFrameScheduleCb, self)
end

--region 私有

---下一帧回调（防闪一帧）：激活+强制重排+跟随定位
function XUiRaceMemberDetail:_OnNextFrameScheduleCb()
    self.RoleDetailView.gameObject:SetActive(true)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.RoleDetailView.transform)
    self:_UpdatePos(self._TipAlign, self._TipDimObj)
end

---内容面板跟随目标节点定位（左/右对齐+边界钳制）
function XUiRaceMemberDetail:_UpdatePos(alignment, dimObj)
    --经 transform 收口取 RectTransform（注入类型不定，组件字段统一从 transform 链取）
    local panel = self.RoleDetailView.transform
    local posX = 0
    local pos = panel.parent:InverseTransformPoint(dimObj.position)
    local centerW = self.SafeAreaContentPane.rect.width / 2
    local centerH = self.SafeAreaContentPane.rect.height / 2
    local tipW = panel.rect.width
    local tipH = panel.rect.height
    local minW = tipW - centerW
    local maxW = centerW - tipW
    local minH = tipH - centerH
    local maxH = centerH

    if alignment == XEnumConst.Race.TipAlign.Left then
        panel.pivot = Vector2(1, 1)
        posX = pos.x - dimObj.rect.width * dimObj.localScale.x * dimObj.pivot.x
        posX = math.max(posX, minW)
    else
        panel.pivot = Vector2(0, 1)
        posX = pos.x + dimObj.rect.width * dimObj.localScale.x * (1 - dimObj.pivot.x)
        posX = math.min(posX, maxW)
    end
    local posY = pos.y + dimObj.rect.height * dimObj.localScale.y * (1 - dimObj.pivot.y)
    posY = math.min(math.max(posY, minH), maxH)

    panel.localPosition = Vector3(posX, posY, 0)
end

--endregion

return XUiRaceMemberDetail
