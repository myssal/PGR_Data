local RectTransformCornerCount = 4
local BottomLeftCorner = 0
local TopRightCorner = 2
local PopupMarginX = 50
local PopupMarginY = 50
local ScreenTopMargin = 50

local XUiHaru2CommanderBubblePositioner = {}

---@param rect UnityEngine.RectTransform 待取角点的节点
---@param parent UnityEngine.Transform 换算所用的父级坐标系
---@param corners any 复用的角点数组
local function GetLocalCorners(rect, parent, corners)
    rect:GetWorldCorners(corners)
    return parent:InverseTransformPoint(corners[BottomLeftCorner]),
        parent:InverseTransformPoint(corners[TopRightCorner])
end

---@param parent UnityEngine.Transform 换算所用的父级坐标系
local function GetScreenBounds(parent)
    local canvas = parent:GetComponentInParent(typeof(CS.UnityEngine.Canvas))
    local camera

    if XTool.UObjIsNil(canvas) or canvas.renderMode ~= CS.UnityEngine.RenderMode.ScreenSpaceOverlay then
        camera = CS.XUiManager.Instance.UiCamera

        if not XTool.UObjIsNil(canvas) and not XTool.UObjIsNil(canvas.worldCamera) then
            camera = canvas.worldCamera
        end
    end

    local utility = CS.UnityEngine.RectTransformUtility
    local screen = CS.UnityEngine.Screen
    local hasBottomLeft, bottomLeft = utility.ScreenPointToLocalPointInRectangle(
        parent, CS.UnityEngine.Vector2(0, 0), camera)
    local hasTopRight, topRight = utility.ScreenPointToLocalPointInRectangle(
        parent, CS.UnityEngine.Vector2(screen.width, screen.height), camera)

    if not hasBottomLeft or not hasTopRight then
        return nil, nil
    end

    return bottomLeft, topRight
end

---面板右下角优先对齐锚点左下角，并向左、向上留出间距；左侧放不下时改放右侧，最终夹紧在屏幕内。
---@param panelRect UnityEngine.RectTransform 待定位的面板
---@param anchorRect UnityEngine.RectTransform 点击目标锚点
---@return boolean 锚点有效且完成定位
function XUiHaru2CommanderBubblePositioner.RefreshPosition(panelRect, anchorRect)
    if XTool.UObjIsNil(anchorRect) or not anchorRect.gameObject.activeInHierarchy then
        return false
    end

    local parent = panelRect.parent
    local screenBottomLeft, screenTopRight = GetScreenBounds(parent)

    if not screenBottomLeft then
        return false
    end

    local corners = CS.System.Array.CreateInstance(typeof(CS.UnityEngine.Vector3), RectTransformCornerCount)
    local panelBottomLeft, panelTopRight = GetLocalCorners(panelRect, parent, corners)
    local anchorBottomLeft, anchorTopRight = GetLocalCorners(anchorRect, parent, corners)
    local anchorLeft = math.min(anchorBottomLeft.x, anchorTopRight.x)
    local anchorRight = math.max(anchorBottomLeft.x, anchorTopRight.x)
    local position = panelRect.localPosition
    local leftOffset = panelBottomLeft.x - position.x
    local rightOffset = panelTopRight.x - position.x
    local bottomOffset = panelBottomLeft.y - position.y
    local topOffset = panelTopRight.y - position.y
    local minX = screenBottomLeft.x - leftOffset
    local maxX = screenTopRight.x - rightOffset
    local minY = screenBottomLeft.y - bottomOffset
    local maxY = screenTopRight.y - topOffset - ScreenTopMargin
    local x = anchorLeft - rightOffset - PopupMarginX
    local rightX = anchorRight - leftOffset + PopupMarginX

    if x < minX and rightX <= maxX then
        x = rightX
    end

    x = math.max(minX, math.min(x, maxX))

    local anchorBottom = math.min(anchorBottomLeft.y, anchorTopRight.y)
    local y = anchorBottom - bottomOffset + PopupMarginY
    y = math.max(minY, math.min(y, maxY))
    panelRect.localPosition = CS.UnityEngine.Vector3(x, y, position.z)

    return true
end

return XUiHaru2CommanderBubblePositioner
