-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightEmojiDanmakuSendCell : XUiNode 表情弹幕发送格
---@field BtnSendDanmaku CS.UnityEngine.UI.Button 发送按钮
---@field RImgDanmaku UnityEngine.UI.RawImage
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightDanmakuGridDanmaku
---@field _Control XRaceControl
local XUiRaceFightEmojiDanmakuSendCell = XClass(XUiNode, "XUiRaceFightEmojiDanmakuSendCell")

function XUiRaceFightEmojiDanmakuSendCell:OnStart()
    self.BtnSendDanmaku:AddLuaEventListener(self._OnBtnSendDanmakuClick, self)
    --prefab模板上RImgDanmaku可能预填了占位路径，初始隐藏防克隆激活时XLoadRawImage自动加载脏路径
    self.RImgDanmaku.gameObject:SetActiveEx(false)
end

function XUiRaceFightEmojiDanmakuSendCell:OnEnable()
end

function XUiRaceFightEmojiDanmakuSendCell:OnDisable()
end

function XUiRaceFightEmojiDanmakuSendCell:OnDestroy()
end

--region ui event

function XUiRaceFightEmojiDanmakuSendCell:_OnBtnSendDanmakuClick()
    if not XTool.IsNumberValid(self._DanmakuId) then
        return
    end
    if self._Control:GetFightControl():GetDanmakuControl():SendLocalDanmaku(self._DanmakuId) then
        self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL)
    end
end

--endregion

---动态列表入口：按弹幕Id初始化表情格（无有效路径时隐藏图标，防残留脏路径加载）
---@param danmakuId number
---@param index number
function XUiRaceFightEmojiDanmakuSendCell:Update(danmakuId, index)
    self._DanmakuId = danmakuId
    local config = self._Control:GetConfigControl():GetRaceDanmakuById(danmakuId)
    local iconPath = config and config.Content
    if not string.IsNilOrEmpty(iconPath) then
        self.RImgDanmaku:SetRawImage(iconPath)
        self.RImgDanmaku.gameObject:SetActiveEx(true)
    else
        self.RImgDanmaku.gameObject:SetActiveEx(false)
    end
end

return XUiRaceFightEmojiDanmakuSendCell

-- ======== UI INFO BEGIN ========
--[[
# GridEmoji UI 信息
- GameObject: `GridEmoji`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuSendDetailView/ScrollView/Viewport/Content/GridDanmaku/PanelEmoji/GridEmoji`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
GridEmoji
└─ ImgBg
└─ RImgDanmaku (被UiObject引用: RImgDanmaku)
└─ BtnSendDanmaku (被UiObject引用: BtnSendDanmaku)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `RImgDanmaku` | RawImage | `RImgDanmaku` |
| `BtnSendDanmaku` | Button | `BtnSendDanmaku` |
]]
-- ======== UI INFO END ========
