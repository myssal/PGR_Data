local XUiPacMan2StarGrid = require("XUi/XUiPacMan2/XUiPacMan2StarGrid")

---@class XUiPacMan2StageGrid : XUiNode
---@field _Control XPacMan2Control
local XUiPacMan2StageGrid = XClass(XUiNode, "XUiPacMan2StageGrid")

function XUiPacMan2StageGrid:OnStart()
    self._GridStar = {}
    XUiHelper.RegisterClickEvent(self, self.BtnChapter, function()
        self:OnClick()
    end)
    self._GridRewards = {}
    self.GridStar.gameObject:SetActiveEx(false)
    self.GridReward.gameObject:SetActiveEx(false)

    self._IsPlayAnimationStar = false
    self._IsPassed = nil
    self._StarBegin = 1
    self._StarEnd = 1

    -- 保存GridChapter模板中的默认图片。
    -- 当关卡表未配置StageIcon时恢复该图片，避免出现空白。
    self._DefaultStageIcon = self.RImgStageIcon.texture
end

---@param data XUiPacMan2StageGridData
function XUiPacMan2StageGrid:Update(data)
    self._Data = data
    self.TxtName.text = data.Name

    -- 使用当前关卡配置的主界面图片。
    if not string.IsNilOrEmpty(data.StageIcon) then
        self.RImgStageIcon:SetRawImage(data.StageIcon)
    else
        self.RImgStageIcon.texture = self._DefaultStageIcon
    end
    
    if data.IsPassed then
        self.CommonClear.gameObject:SetActiveEx(true)
        self.PanelLock.gameObject:SetActiveEx(false)
    else
        self.CommonClear.gameObject:SetActiveEx(false)
        if data.IsLock then
            if data.IsLock4Time then
                self.TxtLock.text = self:GetUnlockText(data.Time)
            elseif data.IsLock4PreStage then
                self.TxtLock.text = XUiHelper.GetText("PacMan2PreStage")
            end
            self.PanelLock.gameObject:SetActiveEx(true)
        else
            self.PanelLock.gameObject:SetActiveEx(false)
        end
    end

    if self._IsPassed == nil then
        self._IsPassed = data.IsPassed
    end
    if self._IsPassed ~= data.IsPassed then
        self._IsPassed = data.IsPassed
        self._IsPlayAnimationStar = true
    else
        self._IsPlayAnimationStar = false
    end

    local star = data.Star
    self._StarBegin = self._StarEnd
    self._StarEnd = star
    for i = 1, 3 do
        local grid = self._GridStar[i]
        if not grid then
            local uiStar = CS.UnityEngine.Object.Instantiate(self.GridStar, self.PanelStar)
            grid = XUiPacMan2StarGrid.New(uiStar, self)
            self._GridStar[i] = grid
        end
        grid:Open()
        grid:Update(star >= i)
    end

    local rewardId = data.RewardId
    if rewardId and rewardId ~= 0 then
        local rewardGoodList = XRewardManager.GetRewardList(data.RewardId)
        XTool.UpdateDynamicGridCommon(self._GridRewards, rewardGoodList, self.GridReward)
    else
        for i = 1, #self._GridRewards do
            self._GridRewards[i]:Close()
        end
    end
end

function XUiPacMan2StageGrid:OnClick()
    if self._Data.IsLock then
        if self._Data.IsLock4Time then
            XUiManager.TipMsg(self:GetUnlockText(self._Data.Time))
            return
        end
        if self._Data.IsLock4PreStage then
            XUiManager.TipText("PacMan2PreStage")
            return
        end
        return
    end
    XLuaUiManager.Open("UiPacMan2PopupStageDetail", self._Data.StageId)
end

function XUiPacMan2StageGrid:GetStageId()
    if self._Data then
        return self._Data.StageId
    end
end

function XUiPacMan2StageGrid:CheckInTime()
    if self._Data.IsLock4Time then
        local time = XTime.GetServerNowTimestamp()
        if time >= self._Data.Time then
            return true
        end
    end
    return false
end

function XUiPacMan2StageGrid:UpdateTime()
    if self._Data.IsLock4Time then
        local time = XTime.GetServerNowTimestamp()
        if self._Data.Time - time < 86400 then
            self.TxtLock.text = self:GetUnlockText(self._Data.Time)
            return true
        end
    end
    return false
end

---不足24小时显示剩余时长；达到或超过24小时显示开放日期。
---统一通过Text表中的格式配置生成解锁文案。
---@param unlockTime number 关卡开放时间戳
---@return string
function XUiPacMan2StageGrid:GetUnlockText(unlockTime)
    local currentTime = XTime.GetServerNowTimestamp()
    local remainTime = unlockTime - currentTime

    local timeText
    local formatKey

    if remainTime < 86400 then
        timeText = XUiHelper.GetTime(remainTime, XUiHelper.TimeFormatType.CHATEMOJITIMER)
        formatKey = "PacMan2UnlockCountdownFormat"
    else
        timeText = XUiHelper.GetTimeMonthDay(unlockTime)
        formatKey = "PacMan2UnlockDateFormat"
    end

    return XUiHelper.GetText(formatKey, timeText)
end

function XUiPacMan2StageGrid:PlayAnimationStar()
    if self._IsPlayAnimationStar then
        if self._StarEnd > 0 then
            for i = self._StarBegin, self._StarEnd do
                local star = self._GridStar[i]
                if star then
                    star:PlayAnimation("ImgStarUnlock")
                end
            end
        end
    end
end

return XUiPacMan2StageGrid