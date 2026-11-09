---@class XUiPanelSkip
local XUiPanelSkip = XClass(nil, "XUiPanelSkip")

-- 复刷关双倍标识：预热关公告没有任务面板，按活动 Id 或与双倍期同 timeId 判断
-- 依赖预制节点 PanelSkip/TxtContentTitleNotice/Tag（子节点 TxtTag）
local MULTI_REWARD_TAG_ACTIVITY_IDS = { [417] = true }

function XUiPanelSkip:Ctor(ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    XTool.InitUiObject(self)
end

function XUiPanelSkip:Refresh(activityCfg)
    if not activityCfg then return end

    self.TxtContentTimeNotice.text = XActivityConfigs.GetActivityTimeStr(activityCfg.Id)
    self.TxtContentTitleNotice.text = string.gsub(activityCfg.ActivityTitle, "\\n", "\n")
    self.TxtContentNotice.text = string.gsub(activityCfg.ActivityDes, "\\n", "\n")

    local skipId = activityCfg.Params[1]
    CsXUiHelper.RegisterClickEvent(self.BtnGo, function()
        if not XMVCA.XSubPackage:CheckSubpackage() then
            return
        end
        XFunctionManager.SkipInterface(skipId)
    end, true, true)

    self:UpdateMultiRewardTag(activityCfg)
end

---@return string|nil
function XUiPanelSkip:GetMultiRewardTagText(activityCfg)
    if not activityCfg then
        return nil
    end

    if not XDataCenter.FubenRepeatChallengeManager.IsMultiRewardOpen() then
        return nil
    end

    local multiRewardCfg = XDataCenter.FubenRepeatChallengeManager.GetMultiRewardActivityCfg()
    if not multiRewardCfg then
        return nil
    end

    local isMatch = MULTI_REWARD_TAG_ACTIVITY_IDS[activityCfg.Id]
            or (multiRewardCfg.TimeId == activityCfg.TimeId)
    if not isMatch then
        return nil
    end

    local countStr = XTool.ConvertChineseNumberString(multiRewardCfg.Multiple)
    return XUiHelper.GetText("ActivityRepeatChallengeMultiRewardTag1", countStr)
end

---@param activityCfg XTableActivity
function XUiPanelSkip:UpdateMultiRewardTag(activityCfg)
    if XTool.UObjIsNil(self.Tag) then
        return
    end

    local tagText = self:GetMultiRewardTagText(activityCfg)
    self.Tag.gameObject:SetActiveEx(tagText ~= nil)

    if tagText and not XTool.UObjIsNil(self.TxtTag) then
        self.TxtTag.text = tagText
    end
end

return XUiPanelSkip
