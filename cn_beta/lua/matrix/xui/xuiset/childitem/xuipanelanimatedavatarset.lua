---@class XUiPanelAnimatedAvatarSet: XUiNode
---@field protected _Control
---@field Parent
---@field TogAnimatedAvatar1 UnityEngine.RectTransform
---@field TogAnimatedAvatar2 UnityEngine.RectTransform
---@field DescriptionType1 UnityEngine.RectTransform
---@field DescriptionType2 UnityEngine.RectTransform
---@field TxtType1 UnityEngine.UI.Text
---@field TxtType2 UnityEngine.UI.Text
local XUiPanelAnimatedAvatarSet = XClass(XUiNode, "XUiPanelAnimatedAvatarSet")

--描述区节点序号(与开关后缀对应：1=战斗界面 2=空中花园)
local DescriptionIndex = {
    MainlineBattle = 1,
    SkyGarden = 2,
}

function XUiPanelAnimatedAvatarSet:OnStart()
    --UiObject 引用绑定的是节点本身，Toggle 组件挂在该节点 GameObject 上，取一次缓存
    self._TogMainlineBattle = self.TogAnimatedAvatar1:GetComponent("Toggle")
    self._TogSkyGarden = self.TogAnimatedAvatar2:GetComponent("Toggle")

    --开/关任一方向的状态变化都切到对应后缀的描述节点(与开关状态方向无关)
    self._TogMainlineBattle.onValueChanged:AddListener(handler(self, self.OnTogMainlineBattleChanged))
    self._TogSkyGarden.onValueChanged:AddListener(handler(self, self.OnTogSkyGardenChanged))
    
    -- 文本是固定的，初始化直接设置
    if self.TxtType1 then
        self.TxtType1.text = XUiHelper.GetText("DynamicPortraitEnableSetText1")
    end

    if self.TxtType2 then
        self.TxtType2.text = XUiHelper.GetText("DynamicPortraitEnableSetText2")
    end
end

--- 铺两个开关的状态(程序化写入触发的描述切换会被末尾的复位覆盖，描述区不会错位)
---@param mainlineBattleEnable boolean 战斗界面开关
---@param skyGardenEnable boolean 空中花园开关
function XUiPanelAnimatedAvatarSet:Refresh(mainlineBattleEnable, skyGardenEnable)
    self._TogMainlineBattle.isOn = mainlineBattleEnable
    self._TogSkyGarden.isOn = skyGardenEnable
    self:SetDescriptionShown(DescriptionIndex.SkyGarden)
end

---@return boolean 战斗界面开关当前状态
function XUiPanelAnimatedAvatarSet:GetMainlineBattleEnable()
    return self._TogMainlineBattle.isOn
end

---@return boolean 空中花园开关当前状态
function XUiPanelAnimatedAvatarSet:GetSkyGardenEnable()
    return self._TogSkyGarden.isOn
end

--- 战斗界面开关任一状态变化 → 显示战斗界面的描述节点
function XUiPanelAnimatedAvatarSet:OnTogMainlineBattleChanged()
    self:SetDescriptionShown(DescriptionIndex.MainlineBattle)
end

--- 空中花园开关任一状态变化 → 显示空中花园的描述节点
function XUiPanelAnimatedAvatarSet:OnTogSkyGardenChanged()
    self:SetDescriptionShown(DescriptionIndex.SkyGarden)
end

--- 描述区只显示指定序号的描述节点
---@param descriptionIndex number
function XUiPanelAnimatedAvatarSet:SetDescriptionShown(descriptionIndex)
    self.DescriptionType1.gameObject:SetActiveEx(descriptionIndex == DescriptionIndex.MainlineBattle)
    self.DescriptionType2.gameObject:SetActiveEx(descriptionIndex == DescriptionIndex.SkyGarden)
end

return XUiPanelAnimatedAvatarSet

-- ======== UI INFO BEGIN ========
--[[
# AnimatedAvatar UI 信息
- GameObject: `AnimatedAvatar`
- Hierarchy 路径: `AnimatedAvatar`
- 基类: XLuaUi

## 节点树（被 UiObject 引用的物体会标注变量名）
```
AnimatedAvatar
└─ Label
└─ TGroupAnimatedAvatarType
  └─ PanelBtn1
    └─ TogType1
      └─ Bg
      └─ TxtType1
    └─ PanelTog
      └─ Image
      └─ TogAnimatedAvatar (被UiObject引用: TogAnimatedAvatar1)
        └─ Background
          └─ Checkmark
        └─ Label
  └─ PanelBtn2
    └─ TogType2
      └─ Bg
      └─ TxtType2
    └─ PanelTog
      └─ Image
      └─ TogAnimatedAvatar (被UiObject引用: TogAnimatedAvatar2)
        └─ Background
          └─ Checkmark
        └─ Label
└─ DescriptionType1 (被UiObject引用: DescriptionType1)
  └─ PanelBg
    └─ Triangle
    └─ Image
  └─ Img
  └─ PanelOption
    └─ TxtType1 (被UiObject引用: TxtType1)
└─ DescriptionType2 (被UiObject引用: DescriptionType2)
  └─ PanelBg
    └─ Triangle
    └─ Image
  └─ Img
  └─ PanelOption
    └─ TxtType2 (被UiObject引用: TxtType2)
```

## UiObject 引用
| 变量名 | 组件类型 | MidPath |
|---|---|---|
| `TogAnimatedAvatar1` | RectTransform | `TGroupAnimatedAvatarType/PanelBtn1/PanelTog/TogAnimatedAvatar` |
| `TogAnimatedAvatar2` | RectTransform | `TGroupAnimatedAvatarType/PanelBtn2/PanelTog/TogAnimatedAvatar` |
| `DescriptionType1` | RectTransform | `DescriptionType1` |
| `DescriptionType2` | RectTransform | `DescriptionType2` |
| `TxtType1` | Text | `DescriptionType1/PanelOption/TxtType1` |
| `TxtType2` | Text | `DescriptionType2/PanelOption/TxtType2` |
]]
-- ======== UI INFO END ========
