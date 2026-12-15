local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XUiNodeList = require("XUi/XUiCommon/XUiNodeList")

---@class XUiActivityEntryAnniversaryPreHeating : XUiActivityEntryBase
local XUiActivityEntryAnniversaryPreHeating = XClass(XUiActivityEntryBase, "XUiActivityEntryAnniversaryPreHeating")

function XUiActivityEntryAnniversaryPreHeating:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
    self._Images = {}
    -- XUiNodeList 隐藏模板，只按实际图片数量创建/复用 Grid；循环不额外生成假页。
    self._PageList = XUiNodeList.New(self.GridGroupBanner, self.Content, XUiNode, self)
    self._RefreshPageCallback = handler(self, self._RefreshPage)
    -- 清掉已有速度并禁用拖拽、滚轮、惯性；滚动由 Lua 驱动，属性 setter 仍能移动 Content。
    self.ScrollRImgList:StopMovement()
    self.ScrollRImgList.enabled = false
    self._ImageCount = 0
    -- Offset 是 Content 向左移动的距离；CanScroll 等布局尺寸就绪后再确定。
    self._Offset = 0
    self._CanScroll = false
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

function XUiActivityEntryAnniversaryPreHeating:OnShowContent()
    self:OnInitContent()
    local path = self.Config.SubTablePath
    local config
    if not string.IsNilOrEmpty(path) then
        local previewId = tonumber(self.Config.SubTableKey) or 0
        config = self.RootUi:GetControl():GetSubTableRow(path, previewId, "XTableAnniversaryPreHeatingPreview")
    end
    self._ScrollSpeed = config.ScrollSpeed
    self:SetImages(config and config.PreviewUrl or table.empty)
    self:OnRefreshExtra()
end

function XUiActivityEntryAnniversaryPreHeating:SetImages(imagePaths)
    table.clear(self._Images)
    for _, imagePath in ipairs(imagePaths) do
        if not string.IsNilOrEmpty(imagePath) then
            self._Images[#self._Images + 1] = imagePath
        end
    end
    self._ImageCount = #self._Images
    self._PageList:Refresh(self._ImageCount, self._RefreshPageCallback)
    -- 本帧先停止滚动，等正常布局完成后，下一帧只读取一次尺寸，无需强制重排。
    -- ScheduleNextFrame 只负责延后执行，真正的排版由预制体上的布局组件完成。
    self._CanScroll = false
    XScheduleManagerPro.ScheduleNextFrame(self._InitScroll, self)
end

function XUiActivityEntryAnniversaryPreHeating:_InitScroll()
    local itemWidth = self.GridGroupBanner.rect.width
    local contentWidth = self.Content.rect.width
    local viewportWidth = self.ScrollRImgList.viewport.rect.width
    -- 首图移出左侧时，剩余内容仍需覆盖视口；总宽度必须大于“视口 + 一张图”，等于时也不滚。
    self._CanScroll = self._ImageCount > 1 and contentWidth > viewportWidth + itemWidth
    -- 移动一张 Grid 的宽度后，把它放到显示队列的末尾。
    self._ItemWidth = itemWidth
    -- ItemStep 是相邻 Grid 起点的距离，即 itemWidth + spacing。
    -- 当前为等宽图片、无左右 padding：总宽度 = N * itemWidth + (N - 1) * spacing。
    -- 减掉一张图再除以 N - 1，即得到步长；不可滚动时设 0，也避免 0/1 张图除零。
    self._ItemStep = self._CanScroll and (contentWidth - itemWidth) / (self._ImageCount - 1) or 0
    -- 用水平可滚动距离，把 Offset 换算成 horizontalNormalizedPosition。
    self._ScrollWidth = contentWidth - viewportWidth
    -- 每次刷新后从配表第一张、最左侧开始；只有初始化时把位移清零。
    self._Offset = 0
    self.ScrollRImgList.horizontalNormalizedPosition = 0
end

function XUiActivityEntryAnniversaryPreHeating:_RefreshPage(index, grid)
    -- 第 index 张图绑定对应 Grid，并按配表顺序排到 Content 的前 ImageCount 个位置。
    -- GetChild 不过滤隐藏节点；这里把模板和多余复用节点挤到后面，保证第 0 个是显示队首。
    -- 重新打开也会恢复配表顺序，循环时无需另记页码或队首下标。
    grid.Transform:SetSiblingIndex(index - 1)
    grid.GridRImgBanner:SetRawImage(self._Images[index])
end

function XUiActivityEntryAnniversaryPreHeating:OnUpdateExtra(dt)
    if not self._CanScroll then
        return
    end
    self._Offset = self._Offset + self._ScrollSpeed * dt
    -- 一帧可能跨过多张图，用 while 处理这一帧所有需要换位的 Grid。
    while self._Offset >= self._ItemWidth do
        -- 只移到最后一个显示位，隐藏节点继续留在后面；循环顺序不变，只改变显示起点。
        self.Content:GetChild(0):SetSiblingIndex(self._ImageCount - 1)
        -- 换位后布局让其余 Grid 前移 ItemStep，同步减掉它，保持可见图片的位置连续。
        -- 保留间距和这一帧多走的位移；直接置 0 会让下一张突然对齐左边缘。
        self._Offset = self._Offset - self._ItemStep
    end
    self.ScrollRImgList.horizontalNormalizedPosition = self._Offset / self._ScrollWidth
end

function XUiActivityEntryAnniversaryPreHeating:OnDisposeExtra()
    XScheduleManagerPro.UnSchedule(self._InitScroll, self)
    self._PageList = nil
end

function XUiActivityEntryAnniversaryPreHeating:OnRefreshExtra()
    local textKey, current, total = XMVCA.XPreHeatingTask:GetAnniversaryPreHeatingProgress()
    local hasProgress = not string.IsNilOrEmpty(textKey)
    self.ActivityProgress.text = hasProgress and CS.XTextManager.GetText(textKey) or ""
    self.ActivityProgressNumber.text = current .. "/" .. total
    self.ActivityProgress.gameObject:SetActiveEx(hasProgress)
    self.ActivityProgressNumber.gameObject:SetActiveEx(hasProgress)
end

return XUiActivityEntryAnniversaryPreHeating
