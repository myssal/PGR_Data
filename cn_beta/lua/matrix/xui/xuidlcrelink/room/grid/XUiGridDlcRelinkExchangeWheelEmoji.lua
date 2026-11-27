local XUiCommonDraggable = require("XUi/XUiCommon/XCommonDrag/XUiCommonDraggable")

---@class XUiGridDlcRelinkExchangeWheelEmoji : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkPopupExchangeWheel
local XUiGridDlcRelinkExchangeWheelEmoji = XClass(XUiNode, "XUiGridDlcRelinkExchangeWheelEmoji")

function XUiGridDlcRelinkExchangeWheelEmoji:OnStart()
    self.ImgBg.gameObject:SetActiveEx(false)
    self.ImgSelect.gameObject:SetActiveEx(false)
    self.PanelTag.gameObject:SetActiveEx(false)
    if self.ImgOnDrag then
        self.ImgOnDrag.gameObject:SetActiveEx(false)
    end
    self.BtnEmoji:AddEventListener(handler(self, self.OnBtnEmojiClick))
    if self.BtnDelete then
        self.BtnDelete:AddEventListener(handler(self, self.OnBtnDeleteClick))
    end

    self.DefaultLayer = self.Canvas.sortingOrder

    self.IsWheelSlot = false -- 是否是表情轮盘槽位
    self.WheelIndex = nil -- 轮盘槽位索引
end

function XUiGridDlcRelinkExchangeWheelEmoji:OnDestroy()
    if self._Draggable then
        self._Draggable:Destroy()
        self._Draggable = nil
    end
end

function XUiGridDlcRelinkExchangeWheelEmoji:SetIsWheelSlot(isWheelSlot)
    self.IsWheelSlot = isWheelSlot or false
end

function XUiGridDlcRelinkExchangeWheelEmoji:GetIsWheelSlot()
    return self.IsWheelSlot
end

function XUiGridDlcRelinkExchangeWheelEmoji:SetWheelIndex(wheelIndex)
    self.WheelIndex = wheelIndex
end

function XUiGridDlcRelinkExchangeWheelEmoji:GetWheelIndex()
    return self.WheelIndex
end

function XUiGridDlcRelinkExchangeWheelEmoji:GetEmojiId()
    return self.EmojiId
end

function XUiGridDlcRelinkExchangeWheelEmoji:Refresh(emojiId)
    self.EmojiId = emojiId
    if not XTool.IsNumberValid(emojiId) then
        self:HideAll()
        return
    end

    local emojiType = self._Control:GetTextEmojiType(emojiId)
    self.PanelEmoji.gameObject:SetActiveEx(emojiType == XEnumConst.DlcRelink.ChatType.Emoji)
    self.PanelTalk.gameObject:SetActiveEx(emojiType == XEnumConst.DlcRelink.ChatType.Text)

    if emojiType == XEnumConst.DlcRelink.ChatType.Emoji then
        local icon = self._Control:GetTextEmojiIcon(emojiId)
        self.ImgEmoji:SetSprite(icon)
        self.TxtDescribe.text = self._Control:GetTextEmojiConnotationDesc(emojiId)
    elseif emojiType == XEnumConst.DlcRelink.ChatType.Text then
        self.TxtTalk.text = self._Control:GetTextEmojiText(emojiId)
    end
end

-- 隐藏所有
function XUiGridDlcRelinkExchangeWheelEmoji:HideAll()
    self.PanelEmoji.gameObject:SetActiveEx(false)
    self.PanelTalk.gameObject:SetActiveEx(false)
    self.ImgSelect.gameObject:SetActiveEx(false)
    self.PanelTag.gameObject:SetActiveEx(false)
    if self.ImgOnDrag then
        self.ImgOnDrag.gameObject:SetActiveEx(false)
    end
end

-- 选择
function XUiGridDlcRelinkExchangeWheelEmoji:SetSelect(isSelect)
    self.ImgSelect.gameObject:SetActiveEx(isSelect)
end

-- 使用中
function XUiGridDlcRelinkExchangeWheelEmoji:SetTag(isTag)
    self.PanelTag.gameObject:SetActiveEx(isTag)
end

-- 点击
function XUiGridDlcRelinkExchangeWheelEmoji:OnBtnEmojiClick()
    if self.IsWheelSlot then
        self.Parent:OnClickWheelEmoji(self)
    else
        self.Parent:OnClickListEmoji(self)
    end
end

-- 拖拽中显示
function XUiGridDlcRelinkExchangeWheelEmoji:SetOnDrag(isOnDrag)
    if self.ImgOnDrag then
        self.ImgOnDrag.gameObject:SetActiveEx(isOnDrag)
    end
end

-- 删除
function XUiGridDlcRelinkExchangeWheelEmoji:OnBtnDeleteClick()
    if not self.IsWheelSlot then
        return
    end
    self.Parent:OnClickDeleteWheelEmoji(self)
end

-- 是否启用按钮
function XUiGridDlcRelinkExchangeWheelEmoji:SetBtnEnable(isEnabled)
    self.BtnEmoji.enabled = isEnabled
end

--region 拖拽相关
function XUiGridDlcRelinkExchangeWheelEmoji:InitGridDraggable()
    if self._Draggable then
        return
    end

    self:SetBtnEnable(false) -- 禁用按钮事件，点击改由拖拽源 OnClick 派发
    ---@type XUiCommonDraggable
    self._Draggable = XUiCommonDraggable.New(self.Transform, {
        Context = self.Parent.DragContext,
        Mode = XEnumConst.CommonDrag.TriggerMode.Press,
        CanDrag = function()
            return XTool.IsNumberValid(self:GetEmojiId()) and not self.Parent.DragLocked
        end,
        GetPayload = function()
            return {
                EmojiId = self:GetEmojiId(),
                IsWheelSlot = self.IsWheelSlot,
                WheelIndex = self.WheelIndex,
            }
        end,
        CloneFactory = function(payload) return self.Parent:CreateDragClone(payload) end,
        CloneRecycle = function(cloneObj)
            if cloneObj then
                cloneObj:Close()
            end
        end,
        OnClick = function() self:OnBtnEmojiClick() end,
        ProgressTarget = self.Transform,
        ProgressAnchor = XEnumConst.CommonDrag.AnchorType.TopRight,
    })
end

-- 设为拖拽克隆体样式：置顶、锚点居中、禁射线
function XUiGridDlcRelinkExchangeWheelEmoji:SetupAsDragClone(order)
    self:SetOnDrag(true)
    self:SetOverrideSorting(true)
    self:SetLayerOrder(order)

    local center = CS.UnityEngine.Vector2(0.5, 0.5)
    self.Transform.anchorMin = center
    self.Transform.anchorMax = center
    self.Transform.pivot = center

    ---@type UnityEngine.CanvasGroup
    local canvasGroup = self.GameObject:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
    if XTool.UObjIsNil(canvasGroup) then
        canvasGroup = self.GameObject:AddComponent(typeof(CS.UnityEngine.CanvasGroup))
    end
    canvasGroup.blocksRaycasts = false
end

-- 设置 Canvas 覆盖排序
function XUiGridDlcRelinkExchangeWheelEmoji:SetOverrideSorting(isOverride)
    if not self.Canvas then
        return
    end
    self.Canvas.overrideSorting = isOverride
end

-- 设置 Canvas 层级
function XUiGridDlcRelinkExchangeWheelEmoji:SetLayerOrder(order)
    if not self.Canvas then
        return
    end
    self.Canvas.sortingOrder = order or self.DefaultLayer
end

-- 还原 Canvas 默认层级
function XUiGridDlcRelinkExchangeWheelEmoji:RestoreLayerOrder()
    if not self.Canvas then
        return
    end
    self.Canvas.sortingOrder = self.DefaultLayer
end
--endregion

return XUiGridDlcRelinkExchangeWheelEmoji
