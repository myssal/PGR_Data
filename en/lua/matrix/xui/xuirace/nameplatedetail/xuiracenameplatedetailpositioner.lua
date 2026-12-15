--region 定位常量

local RectTransformCornerCount = 4
local BottomLeftCorner = 0
local TopRightCorner = 2

--endregion 定位常量

--region 定位换算

local XUiRaceNameplateDetailPositioner = {}

---@param rect UnityEngine.RectTransform 待取角点的节点
---@param parent UnityEngine.Transform 换算所用的父级坐标系
---@param corners any 复用的角点数组
---@return UnityEngine.Vector3 左下角
---@return UnityEngine.Vector3 右上角
local function GetLocalCorners(rect, parent, corners)
    rect:GetWorldCorners(corners)
    return parent:InverseTransformPoint(corners[BottomLeftCorner]),
        parent:InverseTransformPoint(corners[TopRightCorner])
end

---@param parent UnityEngine.Transform 换算所用的父级坐标系
---@return UnityEngine.Vector2|nil 屏幕左下角，换算失败返回nil
---@return UnityEngine.Vector2|nil 屏幕右上角，换算失败返回nil
local function GetScreenBounds(parent)
    local camera = CS.XUiManager.Instance.UiCamera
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

---面板高度超出屏幕时压缩滚动区，压缩后由调用方重新取面板角点
---@param panelRect UnityEngine.RectTransform 待定位的面板
---@param scrollRect UnityEngine.RectTransform 可压缩的滚动区
---@param parent UnityEngine.Transform 换算所用的父级坐标系
---@param corners any 复用的角点数组
---@param panelHeight number 面板当前高度
---@param screenHeight number 屏幕高度
---@return boolean 是否执行了压缩
local function ShrinkScrollView(panelRect, scrollRect, parent, corners, panelHeight, screenHeight)
    local scrollBottomLeft, scrollTopRight = GetLocalCorners(scrollRect, parent, corners)
    local scrollHeight = scrollRect.rect.height
    local scaledHeight = scrollTopRight.y - scrollBottomLeft.y
    if scrollHeight <= 0 or scaledHeight <= 0 then
        return false
    end
    --父级可能带缩放，按缩放比例折算需要压缩的本地高度
    local height = math.max(0, scrollHeight - (panelHeight - screenHeight) * scrollHeight / scaledHeight)
    scrollRect:SetSizeWithCurrentAnchors(CS.UnityEngine.RectTransform.Axis.Vertical, height)
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(panelRect)
    return true
end

---将面板放在锚点右侧并顶边对齐，右侧放不下时改放左侧，最终整体夹紧在屏幕内。
---锚点由调用方自行决定，本模块不区分聊天气泡与排行榜铭牌。
---@param panelRect UnityEngine.RectTransform 待定位的面板
---@param anchorRect UnityEngine.RectTransform 对齐锚点
---@param scrollRect UnityEngine.RectTransform|nil 面板超高时可压缩的滚动区，为空则不压缩
---@return boolean 锚点有效且完成定位
function XUiRaceNameplateDetailPositioner.RefreshPosition(panelRect, anchorRect, scrollRect)
    --锚点已销毁或暂时隐藏时都无法取到有效角点，直接交由调用方处理。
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
    local screenHeight = screenTopRight.y - screenBottomLeft.y
    local panelHeight = panelTopRight.y - panelBottomLeft.y
    if panelHeight > screenHeight and not XTool.UObjIsNil(scrollRect)
        and ShrinkScrollView(panelRect, scrollRect, parent, corners, panelHeight, screenHeight) then
        panelBottomLeft, panelTopRight = GetLocalCorners(panelRect, parent, corners)
    end

    local anchorBottomLeft, anchorTopRight = GetLocalCorners(anchorRect, parent, corners)
    --锚点可能水平翻转，角点索引不一定对应实际左右边界。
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
    local maxY = screenTopRight.y - topOffset
    local x = anchorRight - leftOffset
    local leftX = anchorLeft - rightOffset
    if x > maxX and leftX >= minX then
        x = leftX
    end
    x = math.max(minX, math.min(x, maxX))
    local y = anchorTopRight.y - topOffset
    y = math.max(minY, math.min(y, maxY))
    panelRect.localPosition = CS.UnityEngine.Vector3(x, y, position.z)
    return true
end

--endregion 定位换算

--region 模块导出

return XUiRaceNameplateDetailPositioner

--endregion 模块导出
