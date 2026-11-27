---@class XBigWorldTeachAgency : XAgency
---@field private _Model XBigWorldTeachModel
local XBigWorldTeachAgency = XClass(XAgency, "XBigWorldTeachAgency")

---空花界面名 → 主线独立副本界面名（主线大世界用 Haru2 prefab 副本，空花保持原界面）。
---未登记的界面名原样返回（主线无副本的界面继续用空花版，不会拼出不存在的 UI 名）。
local TeachUiNameMap = {
    UiBigWorldTeachMain = "UiMainLineBWTeachMain",
    UiBigWorldTeachTips = "UiMainLineBWTeachTips",
    UiBigWorldPopupTeach = "UiMainLineBWPopupTeach",
}

---按当前玩法归属解析教学界面名：主线返回独立副本名，其他原样返回。
---@param sgUiName string 空花侧界面名
---@return string 当前玩法实际打开的界面名
local function GetTeachUiName(sgUiName)
    local agency = XMVCA.XBigWorldGamePlay:GetCurrentAgency()
    if agency and agency:GetDataBelongType() == XEnumConst.BWDataBelong.MainLine then
        return TeachUiNameMap[sgUiName] or sgUiName
    end
    return sgUiName
end

function XBigWorldTeachAgency:OnInit()
    -- 初始化一些变量
    self._IsIgnoreNotify = false

    self._IsTipsShow = false
end

function XBigWorldTeachAgency:InitRpc()
    self:AddRpc("NotifyBigWorldHelpCourseUnlock", handler(self, self.OnNotifyBigWorldHelpCourseUnlock))
end

function XBigWorldTeachAgency:InitEvent()
    --给新手引导用的事件
    XEventManager.AddEventListener("EVENT_OPEN_BIG_WORLD_TEACH", self.OpenTeachTipUi, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_TIP_CLOSE, self.OnTeachTipClose, self)
    XEventManager.AddEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_HELP_COURSE_UNLOCK_TRIGGER, self.OnUnlockTrigger, self)
end

function XBigWorldTeachAgency:RemoveEvent()
    --给新手引导用的事件
    XEventManager.RemoveEventListener("EVENT_OPEN_BIG_WORLD_TEACH", self.OpenTeachTipUi, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_TEACH_TIP_CLOSE, self.OnTeachTipClose, self)
    XEventManager.RemoveEventListener(XMVCA.XBigWorldService.DlcEventId.EVENT_HELP_COURSE_UNLOCK_TRIGGER, self.OnUnlockTrigger, self)
end

function XBigWorldTeachAgency:OnNotifyBigWorldHelpCourseUnlock(data)
    self._Model:AddTeachUnlockServerData(data.Data)

    if not self._IsIgnoreNotify then
        self._Model:AddTeachQueue(data.Data)
        self:TryShowTeach()
    end
end

---图文是否允许在当前世界查看（数据表 BelongType：留空不限制，1仅空花，2仅主线）。
---@param teachId number
---@return boolean
function XBigWorldTeachAgency:CheckHelpCourseCanViewInCurrentWorld(teachId)
    local belongType = self._Model:GetBigWorldHelpCourseBelongTypeById(teachId)

    if belongType == XEnumConst.BWDataBelong.BigWorld or belongType == XEnumConst.BWDataBelong.MainLine then
        return belongType == XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType()
    end

    return true
end

function XBigWorldTeachAgency:TryShowTeach()
    if XMVCA.XBigWorldGamePlay:IsInGame() and not self._IsTipsShow then
        local data = self._Model:GetTeachFromQueue()

        if data then
            if not self:CheckHelpCourseCanViewInCurrentWorld(data.Id) then
                --当前世界不可查看的图文塞回队首，切换到归属世界后再弹
                self._Model:AddTeachQueueFront(data)
                return false
            end

            local teachId = data.Id

            if self:CheckTeachIsForce(teachId) then
                return XMVCA.XBigWorldUI:Open(GetTeachUiName("UiBigWorldPopupTeach"), teachId)
            else
                self._IsTipsShow = true
                XMVCA.XBigWorldUI:Open(GetTeachUiName("UiBigWorldTeachTips"), teachId)
            end
        end
    end
    return false
end

function XBigWorldTeachAgency:UpdateTeachUnlockServerData(teachDatas)
    self._Model:UpdateTeachUnlockServerData(teachDatas)
end

function XBigWorldTeachAgency:RequestBigWorldHelpCourseUnlock(teachId, isRead, isIgnoreNotify)
    local isMask = self:CheckTeachIsForce(teachId)

    self._IsIgnoreNotify = isIgnoreNotify or false
    XNetwork.Call("BigWorldHelpCourseUnlockRequest", {
        CourseId = teachId,
        IsRead = isRead or false,
    }, function(res)
        self._IsIgnoreNotify = false
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
    end, nil, nil, nil, not isMask)
end

function XBigWorldTeachAgency:OnUnlockTrigger(type, targetId)
    local dict = self._Model:GetUnlockTriggerDict()
    local typeDict = dict[type]
    if XTool.IsTableEmpty(typeDict) then
        return
    end
    local teachId = typeDict[targetId]
    if not teachId or teachId <= 0 then
        return
    end
    if self:CheckTeachUnlock(teachId) then
        return
    end
    self:RequestBigWorldHelpCourseUnlock(teachId, false, true)
end

function XBigWorldTeachAgency:OnShowTeach(data)
    local teachId = data.TeachId

    if not self._Model:CheckTeachIsUnlock(teachId) then
        self:RequestBigWorldHelpCourseUnlock(teachId)
    end
end

function XBigWorldTeachAgency:OnTeachTipClose()
    self._IsTipsShow = false
end

function XBigWorldTeachAgency:OnOpenTeachPopup(data)
    self:OpenTeachTipUi(data.TeachId)
end

function XBigWorldTeachAgency:CheckTeachIsForce(teachId)
    return self._Model:GetBigWorldHelpCourseIsForceById(teachId)
end

function XBigWorldTeachAgency:CheckHasUnReadTeach()
    local unlockTeach = self._Model:GetTeachUnlockServerDatas()

    if not XTool.IsTableEmpty(unlockTeach) then
        for _, data in ipairs(unlockTeach) do
            if not data.IsRead and not self._Model:GetBigWorldHelpCourseIsHideById(data.Id)
                    and self:CheckHelpCourseCanViewInCurrentWorld(data.Id) then
                return true
            end
        end
    end

    return false
end

function XBigWorldTeachAgency:CheckTeachUnlock(teachId)
    return self._Model:CheckTeachIsUnlock(teachId)
end

function XBigWorldTeachAgency:OpenTeachMainUi()
    XMVCA.XBigWorldUI:Open(GetTeachUiName("UiBigWorldTeachMain"))
end

function XBigWorldTeachAgency:OpenTeachTipUi(teachId)
    if not teachId then
        return
    end
    teachId = tonumber(teachId)
    if XTool.IsNumberValid(teachId) then
        if not self:CheckTeachUnlock(teachId) then
            self:RequestBigWorldHelpCourseUnlock(teachId, false, true)
        end

        XMVCA.XBigWorldUI:Open(GetTeachUiName("UiBigWorldPopupTeach"), teachId)
    end
end

return XBigWorldTeachAgency
