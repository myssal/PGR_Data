-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightDanmakuGridDanmaku : XUiNode 弹幕发送分页格（一页=文本列+表情列）
---@field GoPanelText UnityEngine.RectTransform
---@field GoPanelEmoji UnityEngine.RectTransform
---@field DanmakuTextCellView UnityEngine.RectTransform
---@field DanmakuEmojiCellView UnityEngine.RectTransform
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightDanmakuSendDetailView
---@field _Control XRaceControl
local XUiRaceFightDanmakuGridDanmaku = XClass(XUiNode, "XUiRaceFightDanmakuGridDanmaku")

function XUiRaceFightDanmakuGridDanmaku:OnStart()
    ---@type XUiRaceFightTextDanmakuSendCell[]
    self._TextCells = {}
    ---@type XUiRaceFightEmojiDanmakuSendCell[]
    self._EmojiCells = {}
end

function XUiRaceFightDanmakuGridDanmaku:OnEnable()
end

function XUiRaceFightDanmakuGridDanmaku:OnDisable()
end

function XUiRaceFightDanmakuGridDanmaku:OnDestroy()
end

---曲线滚动表回调入口：按分页MO初始化一页——整页同类型，按MO类型显隐对应列并克隆格子（每个格子用Id自初始化）
---@param pageMO XRaceFightDanmakuSendPageMO
function XUiRaceFightDanmakuGridDanmaku:Refresh(pageMO)
    if not pageMO then
        --无分页数据：双列全隐（防克隆格残留上次内容的脏路径加载）
        self.GoPanelText.gameObject:SetActiveEx(false)
        self.GoPanelEmoji.gameObject:SetActiveEx(false)
        return
    end
    local enum = require("XModule/XRace/XRaceEnum")
    local isTextPage = pageMO:GetType() ~= enum.DanmakuType.Emoji
    self.GoPanelText.gameObject:SetActiveEx(isTextPage)
    self.GoPanelEmoji.gameObject:SetActiveEx(not isTextPage)

    if isTextPage then
        --文本列（模板GridText在PanelText下克隆）
        local XUiRaceFightTextDanmakuSendCell = require("XUi/XUiRace/FightMain/Danmaku/Send/XUiRaceFightTextDanmakuSendCell")
        XTool.UpdateDynamicItem(self._TextCells, pageMO:GetIdList(), self.DanmakuTextCellView, XUiRaceFightTextDanmakuSendCell, self)
        --对侧表情列整体隐藏（父级已隐，逐格Close保持生命周期干净；缓存保留翻回即用）
        self:_HideCells(self._EmojiCells)
    else
        --表情列（模板GridEmoji在PanelEmoji下克隆）
        local XUiRaceFightEmojiDanmakuSendCell = require("XUi/XUiRace/FightMain/Danmaku/Send/XUiRaceFightEmojiDanmakuSendCell")
        XTool.UpdateDynamicItem(self._EmojiCells, pageMO:GetIdList(), self.DanmakuEmojiCellView, XUiRaceFightEmojiDanmakuSendCell, self)
        --对侧文本列整体隐藏（父级已隐，逐格Close保持生命周期干净；缓存保留翻回即用）
        self:_HideCells(self._TextCells)
    end
end

function XUiRaceFightDanmakuGridDanmaku:GetVisibleCells()
    if self.GoPanelText.gameObject.activeSelf then
        return self._TextCells
    end
    if self.GoPanelEmoji.gameObject.activeSelf then
        return self._EmojiCells
    end
end

---隐藏当前列的全部缓存格子（保留缓存池：克隆到历史最大数量后翻页纯显隐，不再重新克隆）
---@param cells XUiNode[]
function XUiRaceFightDanmakuGridDanmaku:_HideCells(cells)
    for i = 1, #cells do
        local cell = cells[i]
        if cell and cell:IsValid() and cell:IsNodeShow() then
            cell:Close()
        end
    end
end

return XUiRaceFightDanmakuGridDanmaku

-- ======== UI INFO BEGIN ========
--[[
# GridDanmaku UI 信息
- GameObject: `GridDanmaku`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuSendDetailView/ScrollView/Viewport/Content/GridDanmaku`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
GridDanmaku
└─ PanelText (被UiObject引用: GoPanelText)
  └─ GridText
    └─ ImgBg
    └─ TxtDanmaku
└─ PanelEmoji (被UiObject引用: GoPanelEmoji)
  └─ GridEmoji
    └─ ImgBg
    └─ RImgDanmaku
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `GoPanelText` | RectTransform | `PanelText` |
| `GoPanelEmoji` | RectTransform | `PanelEmoji` |
| `DanmakuTextCellView` | RectTransform | `PanelText/GridText` |
| `DanmakuEmojiCellView` | RectTransform | `PanelEmoji/GridEmoji` |

## 子 UI 引用
| 变量名 | 目标 UI |
|---|---|
| `DanmakuTextCellView` | `GridText` |
| `DanmakuEmojiCellView` | `GridEmoji` |
]]
-- ======== UI INFO END ========
