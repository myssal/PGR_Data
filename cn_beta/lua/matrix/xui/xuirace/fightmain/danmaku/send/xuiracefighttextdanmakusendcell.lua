-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightTextDanmakuSendCell : XUiNode 文本弹幕发送格
---@field BtnSendDanmaku CS.UnityEngine.UI.Button 发送按钮
---@field TxtDanmaku UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightDanmakuGridDanmaku
---@field _Control XRaceControl
local XUiRaceFightTextDanmakuSendCell = XClass(XUiNode, "XUiRaceFightTextDanmakuSendCell")

function XUiRaceFightTextDanmakuSendCell:OnStart()
    self.BtnSendDanmaku:AddLuaEventListener(self._OnBtnSendDanmakuClick, self)
end

function XUiRaceFightTextDanmakuSendCell:OnEnable()
end

function XUiRaceFightTextDanmakuSendCell:OnDisable()
end

function XUiRaceFightTextDanmakuSendCell:OnDestroy()
end

--region ui event

function XUiRaceFightTextDanmakuSendCell:_OnBtnSendDanmakuClick()
    if not XTool.IsNumberValid(self._DanmakuId) then
        return
    end
    if self._Control:GetFightControl():GetDanmakuControl():SendLocalDanmaku(self._DanmakuId) then
        self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL)
    end
end

--endregion

---动态列表入口：按弹幕Id初始化文本格
---@param danmakuId number
---@param index number
function XUiRaceFightTextDanmakuSendCell:Update(danmakuId, index)
    self._DanmakuId = danmakuId
    local config = self._Control:GetConfigControl():GetRaceDanmakuById(danmakuId)
    self.TxtDanmaku.text = (config and config.Content) or ""
end

return XUiRaceFightTextDanmakuSendCell

-- ======== UI INFO BEGIN ========
--[[
# GridText UI 信息
- GameObject: `GridText`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuSendDetailView/ScrollView/Viewport/Content/GridDanmaku/PanelText/GridText`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
GridText
└─ ImgBg
└─ TxtDanmaku (被UiObject引用: TxtDanmaku)
└─ BtnSendDanmaku (被UiObject引用: BtnSendDanmaku)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `TxtDanmaku` | Text | `TxtDanmaku` |
| `BtnSendDanmaku` | Button | `BtnSendDanmaku` |
]]
-- ======== UI INFO END ========
