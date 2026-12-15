-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightDanmakuPageTag : XUiNode 发送面板页码标签
---@field GoImgOn UnityEngine.RectTransform
---@field GoImgOff UnityEngine.RectTransform
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightDanmakuSendDetailView
---@field _Control XRaceControl
local XUiRaceFightDanmakuPageTag = XClass(XUiNode, "XUiRaceFightDanmakuPageTag")

function XUiRaceFightDanmakuPageTag:OnStart()
end

function XUiRaceFightDanmakuPageTag:OnEnable()
end

function XUiRaceFightDanmakuPageTag:OnDisable()
end

function XUiRaceFightDanmakuPageTag:OnDestroy()
end

---动态列表入口：记录页序
---@param pageIndex number
---@param index number
function XUiRaceFightDanmakuPageTag:Update(pageIndex, index)
    self._PageIndex = pageIndex
end

---刷新选中态
---@param isSelected boolean
function XUiRaceFightDanmakuPageTag:Refresh(isSelected)
    self.GoImgOn.gameObject:SetActiveEx(isSelected)
    self.GoImgOff.gameObject:SetActiveEx(not isSelected)
end

return XUiRaceFightDanmakuPageTag

-- ======== UI INFO BEGIN ========
--[[
# PageTag UI 信息
- GameObject: `PageTag`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuSendDetailView/GoPageTagGroup/PageTag`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
PageTag
└─ ImgOn (被UiObject引用: GoImgOn)
└─ ImgOff (被UiObject引用: GoImgOff)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `GoImgOn` | RectTransform | `ImgOn` |
| `GoImgOff` | RectTransform | `ImgOff` |
]]
-- ======== UI INFO END ========
