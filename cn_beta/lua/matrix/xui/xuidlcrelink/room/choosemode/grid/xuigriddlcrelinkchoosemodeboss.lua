---@class XUiGridDlcRelinkChooseModeBoss : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiGridDlcRelinkChooseModeBossLayout | XUiPanelDlcRelinkChooseModeTraining
local XUiGridDlcRelinkChooseModeBoss = XClass(XUiNode, "XUiGridDlcRelinkChooseModeBoss")

function XUiGridDlcRelinkChooseModeBoss:OnStart()
    self.LevelId = 0

    self.Clean.gameObject:SetActiveEx(false)
    self.RImgSelect.gameObject:SetActiveEx(false)
    self.BtnSelect:AddEventListener(handler(self, self.OnBtnSelectClick))
end

function XUiGridDlcRelinkChooseModeBoss:OnEnable()
    self:RefreshPassState()
end

function XUiGridDlcRelinkChooseModeBoss:GetLevelId()
    return self.LevelId
end

-- 刷新卡片
---@param levelId number 关卡Id
function XUiGridDlcRelinkChooseModeBoss:Refresh(levelId)
    self.LevelId = levelId
    -- boss背景图
    self.Bg:SetRawImageEx(self._Control:GetClientConfig("ChooseModeBossBg", self.Parent.ChapterId))
    -- boss图标
    self.RImgBoss:SetRawImageEx(self._Control:GetLevelIcon(levelId))
    -- boss名称
    self.TxtName.text = self._Control:GetLevelName(levelId)
    -- 评分
    if self.TxtScore then
        self.TxtScore.text = self._Control:GetLevelAbilityLimit(levelId)
    end
    -- 解锁状态
    local isUnlock, desc = self._Control:CheckLevelUnlock(levelId)
    self.RawImgLock.gameObject:SetActiveEx(not isUnlock)
    if not isUnlock then
        self.TxtLock.text = desc
    end
    self:RefreshPassState()
    self:RefreshRedPoint()
end

-- 刷新红点
function XUiGridDlcRelinkChooseModeBoss:RefreshRedPoint()
    local isChapterUnlock = self._Control:CheckChapterUnlock(self.Parent.ChapterId)
    local isShow = isChapterUnlock and self._Control:CheckLevelHasNewUnlock(self.LevelId)
    self.Red.gameObject:SetActiveEx(isShow)
end

function XUiGridDlcRelinkChooseModeBoss:SetSelect(isSelect, isMultiMode)
    self.RImgSelect.gameObject:SetActiveEx(isSelect or isMultiMode)
    self.Normal.gameObject:SetActiveEx(isSelect)
    self.SelectBg.gameObject:SetActiveEx(isMultiMode)
    self.ImgSelect.gameObject:SetActiveEx(isSelect and isMultiMode)
end

function XUiGridDlcRelinkChooseModeBoss:OnBtnSelectClick()
    if not XTool.IsNumberValid(self.LevelId) then
        return
    end
    local chooseModeFight = self:GetChooseModeFight()
    if chooseModeFight and chooseModeFight.OnBossGridClick then
        chooseModeFight:OnBossGridClick(self)
    end
end

---@return XUiPanelDlcRelinkChooseModeFight
function XUiGridDlcRelinkChooseModeBoss:GetChooseModeFight()
    if self.Parent and self.Parent.Parent then
        return self.Parent.Parent
    end
    return nil
end

function XUiGridDlcRelinkChooseModeBoss:RefreshPassState()
    local isPassed = self._Control:CheckLevelPassed(self.LevelId)
    self.Clean.gameObject:SetActiveEx(isPassed)
end

return XUiGridDlcRelinkChooseModeBoss
