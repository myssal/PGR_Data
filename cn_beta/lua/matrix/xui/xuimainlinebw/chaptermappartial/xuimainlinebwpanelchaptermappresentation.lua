local stringIsNilOrEmpty = string.IsNilOrEmpty

---@type XUiMainLineBWPanelChapterMap
local XUiMainLineBWPanelChapterMap = XClassPartial("XUiMainLineBWPanelChapterMap")

-- 本文件负责视野中心关卡特效。
--region 视野中心关卡特效
-- 刷新视野中心关卡特效
function XUiMainLineBWPanelChapterMap:RefreshViewCenterStageEffect()
    -- 没有正式关卡节点时，隐藏视野中心特效并停止刷新。
    if #self.StageNodeGridList == 0 then
        if self.ViewCenterEffectLink then
            self.ViewCenterEffectLink.gameObject:SetActiveEx(false)
        end
        return
    end

    -- 视野中间关卡节点
    local midLength = -self.PanelStageContent.anchoredPosition.x + self.LocateOffsetX -- 滚动容器移动距离
    ---@type XUiMainLineBWGridStageNode
    local viewCenterStageNode = nil
    for _, stageNode in ipairs(self.StageNodeGridList) do
        if not viewCenterStageNode then
            viewCenterStageNode = stageNode
        else
            local distance = math.abs(midLength - stageNode.ParentGo.anchoredPosition.x)
            local lastDistance = math.abs(midLength - viewCenterStageNode.ParentGo.anchoredPosition.x)
            if distance < lastDistance then
                viewCenterStageNode = stageNode
            end
        end
    end

    -- 刷新特效显示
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
