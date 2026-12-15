-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceFightDanmakuDanmakuIRollCell : XUiNode 弹幕滚动单元
---@field TxtDanmaku UnityEngine.UI.Text
---@field RImgDanmaku UnityEngine.UI.RawImage
---@field GoIsSelfTextFX UnityEngine.RectTransform 本人文本弹幕特效
---@field GoIsSelfImgFX UnityEngine.RectTransform 本人表情弹幕特效
-- ======== AUTO FIELDS END ========
local XUiRaceFightDanmakuDanmakuIRollCell = XClass(XUiNode, "XUiRaceFightDanmakuDanmakuIRollCell")

function XUiRaceFightDanmakuDanmakuIRollCell:OnStart()
    self._CellId = nil
end

function XUiRaceFightDanmakuDanmakuIRollCell:OnEnable()
end

function XUiRaceFightDanmakuDanmakuIRollCell:OnDisable()
end

function XUiRaceFightDanmakuDanmakuIRollCell:OnDestroy()
end

--region 数据刷新

---刷新弹幕：按弹幕Id查表填充内容，同步飞行条目Id与本人标记（查表失败则不写CellId）
---@param danmakuId number 弹幕配置Id
---@param cellId number 飞行条目Id（发射序号，供反查飞行表与回收校验）
---@param isLocalPlayer boolean 是否本人弹幕（后续框选/高亮等额外表现依据）
---@return boolean 是否成功（false=配置缺失，发射方应回收）
function XUiRaceFightDanmakuDanmakuIRollCell:Refresh(danmakuId, cellId, isLocalPlayer)
    self._CellId = nil
    self._IsLocalPlayer = isLocalPlayer and true or false
    local config = self._Control:GetConfigControl():GetRaceDanmakuById(danmakuId)
    if not config then
        return false
    end
    self._CellId = cellId
    local XRaceEnum = XMVCA.XRace.Enum
    local isEmoji = config.Type == XRaceEnum.DanmakuType.Emoji
    if isEmoji then
        self.TxtDanmaku.gameObject:SetActiveEx(false)
        self.RImgDanmaku.gameObject:SetActiveEx(true)
        self.RImgDanmaku:SetRawImage(config.Content)
    else
        self.RImgDanmaku.gameObject:SetActiveEx(false)
        self.TxtDanmaku.gameObject:SetActiveEx(true)
        self.TxtDanmaku.text = config.Content or ""
    end
    --本人弹幕特效：先全关（防池复用残留），再按内容类型点亮对应FX（非本人保持全关）
    self:_ResetSelfFx()
    if self._IsLocalPlayer then
        if self.GoIsSelfTextFX and not isEmoji then
            self.GoIsSelfTextFX.gameObject:SetActiveEx(true)
        end
        if self.GoIsSelfImgFX and isEmoji then
            self.GoIsSelfImgFX.gameObject:SetActiveEx(true)
        end
    end
    --内容变化后强制重建布局，确保宽度实时（Transform 基类 Ctor 即持有，无 OnStart 时序依赖）
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
    --量宽缓存（GetUIRectWidthHeight 扩展 out 传参零装箱；宽度只随内容变化，发射时GetWidth纯读）
    local width = self.Transform:GetUIRectWidthHeight()
    self._Width = width or 0
    return true
end

---关闭本人FX（出生即调/Refresh前调；引用字段未注入时按子节点名兜底查找一次）
function XUiRaceFightDanmakuDanmakuIRollCell:_ResetSelfFx()
    if not self.GoIsSelfTextFX then
        self.GoIsSelfTextFX = XUiHelper.TryGetComponent(self.Transform, "IsSelfTextFX")
    end
    if not self.GoIsSelfImgFX then
        self.GoIsSelfImgFX = XUiHelper.TryGetComponent(self.Transform, "IsSelfImgFX")
    end
    if self.GoIsSelfTextFX then
        self.GoIsSelfTextFX.gameObject:SetActiveEx(false)
    end
    if self.GoIsSelfImgFX then
        self.GoIsSelfImgFX.gameObject:SetActiveEx(false)
    end
end

--endregion

--region 滚动控制

---设置飞行X坐标（发射时调用；飞行状态寄生于cell，飞行表仅引用cell）
---@param x number 出生X坐标
---@param endX number 回收判定X坐标
function XUiRaceFightDanmakuDanmakuIRollCell:SetFlyRange(x, endX)
    self._X = x
    self._EndX = endX
end

---帧推进：X左移speed*dt，出界返回true（由调用方回收）
---@param dt number 帧间隔秒
---@param speed number 滚动速度（像素/秒）
---@return boolean 是否出界
function XUiRaceFightDanmakuDanmakuIRollCell:UpdateRoll(dt, speed)
    local x = self._X - speed * dt
    self._X = x
    if x <= self._EndX then
        return true
    end
    self.Transform:SetAnchoredPositionX(x)
    return false
end

---设置锚点位置（父节点为轨道Node，Y已由轨道锚定，仅动X；单轴扩展零GC，XUnityEx）
---@param x number
function XUiRaceFightDanmakuDanmakuIRollCell:SetAnchoredPosition(x)
    self.Transform:SetAnchoredPositionX(x)
end

---获取弹幕宽度（Refresh时已量宽缓存，纯读零分配）
---@return number
function XUiRaceFightDanmakuDanmakuIRollCell:GetWidth()
    return self._Width or 0
end

---是否本人弹幕（Refresh时写入，供后续额外表现/交互判断）
---@return boolean
function XUiRaceFightDanmakuDanmakuIRollCell:GetIsLocalPlayer()
    return self._IsLocalPlayer == true
end

---显示
function XUiRaceFightDanmakuDanmakuIRollCell:Show()
    self.GameObject:SetActiveEx(true)
end

---隐藏（回池前调用）
function XUiRaceFightDanmakuDanmakuIRollCell:Hide()
    self.GameObject:SetActiveEx(false)
end

--endregion

return XUiRaceFightDanmakuDanmakuIRollCell

-- ======== UI INFO BEGIN ========
--[[
# DanmakuIRollCell UI 信息
- GameObject: `DanmakuIRollCell`
- Hierarchy 路径: `SafeAreaContentPane/PanelDanmakuSystemView/PanelDanmakuContent/GoDanmakuItemPool/DanmakuIRollCell`
- 基类: XUiNode

## 节点树（被 UiObject 引用的物体会标注变量名）
```
DanmakuIRollCell
└─ TxtDanmaku (被UiObject引用: TxtDanmaku)
└─ RImgDanmaku (被UiObject引用: RImgDanmaku)
└─ IsSelfTextFX (被UiObject引用: GoIsSelfTextFX)
└─ IsSelfImgFX (被UiObject引用: GoIsSelfImgFX)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `TxtDanmaku` | Text | `TxtDanmaku` |
| `RImgDanmaku` | RawImage | `RImgDanmaku` |
| `GoIsSelfTextFX` | RectTransform | `IsSelfTextFX` |
| `GoIsSelfImgFX` | RectTransform | `IsSelfImgFX` |
]]
-- ======== UI INFO END ========

