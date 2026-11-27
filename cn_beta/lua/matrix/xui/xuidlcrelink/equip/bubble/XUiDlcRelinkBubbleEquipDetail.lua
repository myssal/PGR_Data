local XUiPanelDlcRelinkEquipDetail = require("XUi/XUiDlcRelink/Equip/Panel/XUiPanelDlcRelinkEquipDetail")
---@class XUiDlcRelinkBubbleEquipDetail : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkBubbleEquipDetail = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkBubbleEquipDetail")

local CSVector2 = CS.UnityEngine.Vector2
local CSVector3 = CS.UnityEngine.Vector3

function XUiDlcRelinkBubbleEquipDetail:OnAwake()
    self:RegisterUiEvents()
    -- 偏移值
    self.Offset = CSVector2(5, 0)
    self:InitDetailScroll()
end

function XUiDlcRelinkBubbleEquipDetail:InitDetailScroll()
    self.ViewportLayout.ChildControlWidth = false
    self.ViewportLayout.ChildControlHeight = false
    -- 整个底板的最大高度，包含上下留白
    self.MaxDetailHeight = self._Control:GetTonumberClientConfig("EquipDetailBubbleMaxHeight")
end

---@param targetTransform UnityEngine.RectTransform
---@param equipUid number 装备Uid
---@param targetTransform UnityEngine.RectTransform 目标节点
---@param callBack function 关闭回调
---@param extraData { IsNotSelf:boolean, IsEventPass:boolean } 额外数据
function XUiDlcRelinkBubbleEquipDetail:OnStart(equipUid, targetTransform, callBack, extraData)
    self.EquipUid = equipUid
    self.TargetTransform = targetTransform
    self.CallBack = callBack
    self.IsNotSelf = extraData and extraData.IsNotSelf or false
    self.IsEventPass = extraData and extraData.IsEventPass or false

    self:RefreshEquipDetail()

    -- 设置锚点与枢轴并进行布局
    self:SetAnchorAndPivot()

    -- 以SafeAreaContentPane节点为根节点进行位置计算
    self.Root = self.PanelDetail.transform.parent

    if self.IsEventPass then
        self.BtnClose.IsEventPass = true
    end
end

function XUiDlcRelinkBubbleEquipDetail:OnEnable()
    if self.CanvasGroupDetail then
        self.CanvasGroupDetail.alpha = 0
    end
    --异形屏适配需要
    XScheduleManagerPro.ScheduleOnce(self._OnLayoutEquipDetailNodeScheduleCb, self, 1)
end

function XUiDlcRelinkBubbleEquipDetail:_OnLayoutEquipDetailNodeScheduleCb()
    self:RefreshDetailHeight()
    self:LayoutPanelDetail()
    if self.CanvasGroupDetail then
        self.CanvasGroupDetail.alpha = 1
    end
end

-- 折叠后先同步内容尺寸，再重算详情面板位置。
function XUiDlcRelinkBubbleEquipDetail:OnEquipDetailLayoutChanged()
    self:RefreshDetailHeight()
    self:LayoutPanelDetail()
end

-- 短内容随内容增高，长内容限制整个底板高度并开启滚动。
function XUiDlcRelinkBubbleEquipDetail:RefreshDetailHeight()
    local viewport = self.DetailScrollRect.viewport
    local content = self.DetailScrollRect.content
    local panel = self.PanelDetail.transform
    local axis = CS.UnityEngine.RectTransform.Axis

    self.DetailScrollRect:StopMovement()
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(content)
    viewport:SetSizeWithCurrentAnchors(axis.Horizontal, content.rect.width)
    viewport:SetSizeWithCurrentAnchors(axis.Vertical, content.rect.height)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(panel)

    -- 用自然底板高度计算超出量，不能直接把视口设为高度上限，否则会多出外层留白。
    local panelHeight = panel.rect.height
    if panelHeight > self.MaxDetailHeight then
        viewport:SetSizeWithCurrentAnchors(axis.Vertical, viewport.rect.height - (panelHeight - self.MaxDetailHeight))
        CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(panel)
    end
end

function XUiDlcRelinkBubbleEquipDetail:SetAnchorAndPivot()
    -- 统一采用中心锚点 + 左下枢轴，便于以左下角作为定位参考
    self.PanelDetail.transform.anchorMin = CSVector2(0.5, 0.5)
    self.PanelDetail.transform.anchorMax = CSVector2(0.5, 0.5)
    self.PanelDetail.transform.pivot = CSVector2(0, 0)
end

-- 计算 target 在本 UI 根节点坐标空间中的边界（左、右、上、下）
function XUiDlcRelinkBubbleEquipDetail:GetBoundsInRoot(target)
    if not target or not self.Root then
        return 0, 0, 0, 0
    end
    -- 单节点矩形：基于 Rect + Pivot 计算四角，再转换到 root 坐标
    local root = self.Root
    local rect = target.rect
    local pivot = target.pivot
    local w, h = rect.width, rect.height
    local x0 = -pivot.x * w
    local y0 = -pivot.y * h

    -- 以首点初始化 min/max
    local p = root:InverseTransformPoint(target:TransformPoint(CSVector3(x0, y0, 0)))
    local minX, maxX = p.x, p.x
    local minY, maxY = p.y, p.y

    -- 其余三点迭代更新
    p = root:InverseTransformPoint(target:TransformPoint(CSVector3(x0, y0 + h, 0)))
    if p.x < minX then minX = p.x end
    if p.x > maxX then maxX = p.x end
    if p.y < minY then minY = p.y end
    if p.y > maxY then maxY = p.y end

    p = root:InverseTransformPoint(target:TransformPoint(CSVector3(x0 + w, y0 + h, 0)))
    if p.x < minX then minX = p.x end
    if p.x > maxX then maxX = p.x end
    if p.y < minY then minY = p.y end
    if p.y > maxY then maxY = p.y end

    p = root:InverseTransformPoint(target:TransformPoint(CSVector3(x0 + w, y0, 0)))
    if p.x < minX then minX = p.x end
    if p.x > maxX then maxX = p.x end
    if p.y < minY then minY = p.y end
    if p.y > maxY then maxY = p.y end

    local left, right, top, bottom = minX, maxX, maxY, minY
    return left, right, top, bottom
end

-- 获取根画布（本 UI 根 RectTransform）的边界（最小X、最大X、最大Y、最小Y）
function XUiDlcRelinkBubbleEquipDetail:GetRootLimits()
    local rect = self.Root and self.Root.rect
    if not rect then
        return -10000, 10000, 10000, -10000
    end
    local halfW = rect.width * 0.5
    local halfH = rect.height * 0.5
    local minX = -halfW
    local maxX = halfW
    local maxY = halfH
    local minY = -halfH
    return minX, maxX, maxY, minY
end

-- 按目标边界定位面板，保持右侧优先和顶部对齐规则。
---@param nodeRt UnityEngine.RectTransform
---@param targetTransform UnityEngine.RectTransform
function XUiDlcRelinkBubbleEquipDetail:LayoutPanelByTarget(nodeRt, targetTransform)
    local nodeRect = nodeRt.rect
    local nodeW, nodeH = nodeRect.width, nodeRect.height

    local minX, maxX, maxY, minY = self:GetRootLimits()
    local tLeft, tRight, tTop, tBottom = self:GetBoundsInRoot(targetTransform)

    -- 水平方向：默认放在目标右侧；若越界则放在左侧
    local x = tRight + self.Offset.x
    if x + nodeW > maxX then
        x = tLeft - nodeW - self.Offset.x
        if x < minX then
            x = math.max(minX, math.min(x, maxX - nodeW))
        end
    end

    -- 垂直方向：默认顶部对齐；若底部越界则底部对齐
    local y = tTop - nodeH - self.Offset.y
    if y < minY then
        y = tBottom + self.Offset.y
        if y + nodeH > maxY then
            y = math.max(minY, math.min(y, maxY - nodeH))
        end
    end

    nodeRt.anchoredPosition = CSVector2(x, y)
end

-- 计算并设置 PanelDetail 的位置
function XUiDlcRelinkBubbleEquipDetail:LayoutPanelDetail()
    self:LayoutPanelByTarget(self.PanelDetail.transform, self.TargetTransform)
end

function XUiDlcRelinkBubbleEquipDetail:RefreshEquipDetail()
    if not self.EquipDetailNode then
        ---@type XUiPanelDlcRelinkEquipDetail
        self.EquipDetailNode = XUiPanelDlcRelinkEquipDetail.New(self.PanelEquipDetail, self, self.IsNotSelf)
    end
    self.EquipDetailNode:Open()
    self.EquipDetailNode:Refresh(self.EquipUid)
end

-- 条件词条解锁判定（气泡场景：他人按成员当前穿戴判定；自己按装备穿戴者当前穿戴判定，未穿戴无角色上下文恒解锁）
---@param attribute XDlcRelinkEquipAttribute
---@return boolean, string 是否解锁, 未解锁时的描述
function XUiDlcRelinkBubbleEquipDetail:CheckEquipFactorIsUnlock(attribute)
    if not XTool.IsNumberValid(self.EquipUid) then
        return true, ""
    end
    if not self._Control:CheckFactorIsConditionalFactor(attribute.FactorId) then
        return true, ""
    end

    if not self.IsNotSelf then
        -- 自己：按该装备当前穿戴者的整套穿戴判定
        return self._Control:CheckEquipFactorIsUnlockByWearer(attribute.FactorId, self.EquipUid)
    end

    ---@type XDlcRelinkOtherDataProvider
    local provider = self._Control:GetDataProvider(true)
    local characterId = provider:GetCharacterId()
    local equipUids = provider:GetWearEquipUids()
    if not XTool.IsNumberValid(characterId) or XTool.IsTableEmpty(equipUids) then
        return true, ""
    end
    return self._Control:CheckEquipFactorIsUnlock(attribute.FactorId, characterId, equipUids, true)
end

function XUiDlcRelinkBubbleEquipDetail:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkBubbleEquipDetail:OnBtnCloseClick()
    if self.CallBack then
        self.CallBack()
    end
    self:Close()
end

return XUiDlcRelinkBubbleEquipDetail
