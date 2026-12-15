-- 气泡浮层通用助手：只负责"把气泡贴到目标控件的某个角并展开/收起"。
local XUiDlcRelinkBubbleTip = {}

local CSVector2 = CS.UnityEngine.Vector2
local CSVector3 = CS.UnityEngine.Vector3

-- 气泡贴合目标控件的哪个角
XUiDlcRelinkBubbleTip.Corner = {
    BottomLeft = 1,
    TopLeft = 2,
    BottomRight = 3,
    TopRight = 4,
}

-- 取目标控件指定角在其自身 rect 内的坐标
local function GetCornerPoint(rect, corner)
    if corner == XUiDlcRelinkBubbleTip.Corner.TopLeft then
        return rect.xMin, rect.yMax
    elseif corner == XUiDlcRelinkBubbleTip.Corner.BottomRight then
        return rect.xMax, rect.yMin
    elseif corner == XUiDlcRelinkBubbleTip.Corner.TopRight then
        return rect.xMax, rect.yMax
    end
    return rect.xMin, rect.yMin
end

-- 展开气泡并把内容容器贴到目标控件的指定角
-- prefab 约定（不满足则位置偏移）：
--   1. moveTransform 必须是 panel 的【直接子节点】——算出的是 panel 局部坐标，而 anchoredPosition 相对 moveTransform 自己的父节点，隔一层就会多算那层的偏移；
--   2. moveTransform 的 anchorMin/anchorMax 需为 (0.5, 0.5)，否则还要减去父节点的角偏移。
---@param panel UiObject|UnityEngine.RectTransform 气泡根节点
---@param targetTransform UnityEngine.RectTransform 定位参照控件
---@param moveTransform UnityEngine.RectTransform|nil 被移动的内容容器；为空则只开显隐不定位
---@param corner number|nil XUiDlcRelinkBubbleTip.Corner，默认 BottomLeft
function XUiDlcRelinkBubbleTip.ShowPanel(panel, targetTransform, moveTransform, corner)
    if XTool.UObjIsNil(panel) or XTool.UObjIsNil(targetTransform) then
        return
    end

    if not XTool.UObjIsNil(moveTransform) then
        -- 目标指定角的世界坐标 → 气泡根节点局部坐标
        local rect = targetTransform.rect
        local x, y = GetCornerPoint(rect, corner or XUiDlcRelinkBubbleTip.Corner.BottomLeft)
        local cornerWorld = targetTransform:TransformPoint(CSVector3(x, y, 0))
        local localPos = panel.transform:InverseTransformPoint(cornerWorld)
        moveTransform.anchoredPosition = CSVector2(localPos.x, localPos.y)
    end

    panel.gameObject:SetActiveEx(true)
end

-- 收起气泡
---@param panel UiObject 气泡根节点
function XUiDlcRelinkBubbleTip.HidePanel(panel)
    if not XTool.UObjIsNil(panel) then
        panel.gameObject:SetActiveEx(false)
    end
end

-- Ui界面版展开：按字段名从界面取气泡节点，可选写入说明文本
---@param ui XLuaUi|XUiNode Ui界面
---@param targetTransform UnityEngine.RectTransform 定位参照控件
---@param desc string|nil 说明文本；nil = 不改文本（调用方已自行写好），"" = 清空文本
---@param options { PanelKey:string, TextKey:string, MoveKey:string, Corner:number }|nil 覆盖项
function XUiDlcRelinkBubbleTip.Show(ui, targetTransform, desc, options)
    if not ui then
        return
    end
    options = options or {}

    local panel = ui[options.PanelKey or "PanelBubbleDetail"]
    if not panel then
        return
    end

    local text = ui[options.TextKey or "TxtDesc"]
    if text and desc ~= nil then
        text.text = desc
    end

    -- 内容容器：优先用显式指定的字段，否则沿用"文本节点的父节点"这一既有约定
    local moveTransform
    if options.MoveKey then
        local moveNode = ui[options.MoveKey]
        moveTransform = moveNode and moveNode.transform
    elseif text then
        moveTransform = text.transform.parent
    end

    XUiDlcRelinkBubbleTip.ShowPanel(panel, targetTransform, moveTransform, options.Corner)
end

-- Ui界面版收起
---@param ui XLuaUi|XUiNode Ui界面
---@param panelKeyOrOptions string|table|nil 气泡根节点字段名
function XUiDlcRelinkBubbleTip.Hide(ui, panelKeyOrOptions)
    if not ui then
        return
    end
    local panelKey = panelKeyOrOptions
    if type(panelKeyOrOptions) == "table" then
        panelKey = panelKeyOrOptions.PanelKey
    end
    XUiDlcRelinkBubbleTip.HidePanel(ui[panelKey or "PanelBubbleDetail"])
end

-- UiObject展开
---@param panel UiObject 气泡根节点
---@param targetTransform UnityEngine.RectTransform 定位参照控件
---@param corner number|nil XUiDlcRelinkBubbleTip.Corner，默认 BottomLeft
---@param moveKey string|nil 内容容器子节点名，默认 BubbleDetail
function XUiDlcRelinkBubbleTip.ShowFloat(panel, targetTransform, corner, moveKey)
    if XTool.UObjIsNil(panel) then
        return
    end
    local moveTransform = panel:GetObject(moveKey or "BubbleDetail", false)
    XUiDlcRelinkBubbleTip.ShowPanel(panel, targetTransform, moveTransform, corner)
end

-- 初始化UiObject
---@param panel UiObject 气泡根节点
---@param closeBtnKey string|nil 关闭按钮子节点名，默认 BtnDetailClose
function XUiDlcRelinkBubbleTip.InitPanel(panel, closeBtnKey)
    if XTool.UObjIsNil(panel) then
        return
    end
    panel.gameObject:SetActiveEx(false)
    local btnClose = panel:GetObject(closeBtnKey or "BtnDetailClose", false)
    if btnClose then
        btnClose:AddEventListener(function()
            XUiDlcRelinkBubbleTip.HidePanel(panel)
        end)
    end
end

return XUiDlcRelinkBubbleTip
