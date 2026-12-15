local stringIsNilOrEmpty = string.IsNilOrEmpty

---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

-- 本文件负责视野中心关卡特效。
--region 视野中心关卡特效
---刷新视野中心关卡特效。没有正式关卡节点时只隐藏特效。
---@param nodeIndex number 0 表示没有关卡节点
function XUiMainLineBWPanelChapterMap:RefreshViewCenterStageEffect(nodeIndex)
    if nodeIndex == 0 then
        if self.ViewCenterEffectLink then
            self.ViewCenterEffectLink.gameObject:SetActiveEx(false)
        end
        return
    end

    -- 刷新特效显示
    local viewCenterStageNode = self.StageNodeGridList[nodeIndex]
    local effectPath = viewCenterStageNode:GetViewCenterEffectPath()
    local isShowEffect = not stringIsNilOrEmpty(effectPath)
    if self.ViewCenterEffectLink then
        self.ViewCenterEffectLink.gameObject:SetActiveEx(isShowEffect)
    end
    if isShowEffect then
        if not self.ViewCenterEffectLink then
            local linkGo = CS.UnityEngine.GameObject("ViewCenterEffectLink")
            linkGo.transform:SetParent(self.Transform)
            linkGo:AddComponent(typeof(CS.UnityEngine.RectTransform))
            linkGo.transform.localPosition = XLuaVector3.New(0, 0, 0)
            linkGo.transform.localScale = XLuaVector3.New(1, 1, 1)
            XUiHelper.SetCanvasesSortingOrder(linkGo.transform)
            self.ViewCenterEffectLink = linkGo
        end
        self.ViewCenterEffectLink:LoadPrefab(effectPath)
    end
end

--endregion

return XUiMainLineBWPanelChapterMap
