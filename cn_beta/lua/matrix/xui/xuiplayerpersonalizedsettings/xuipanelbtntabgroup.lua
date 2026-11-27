--- 设置界面左侧页签组控制器
--- 管理一级/二级页签构建(功能开关检测), 父子绑定(XUiButtonGroup.SubGroupIndex)与选中分发
---@class XUiPanelBtnTabGroup: XUiNode
---@field ButtonGroup XUiButtonGroup 页签组组件(挂在本节点上, Init 时 GetComponent 获取)
---@field _BtnList XUiComponent.XUiButton[] 参与分组的按钮(仅含功能开关放行的)
---@field _IndexMapTabType table<number, number> 扁平序号 -> 页签类型
---@field _TabTypeMapIndex table<number, number> 页签类型 -> 扁平序号
---@field BtnPredictionNameplate XUiComponent.XUiButton 赛事铭牌页签按钮
local XUiPanelBtnTabGroup = XClass(XUiNode, "XUiPanelBtnTabGroup")

local PersonalizedSettings = XEnumConst.PersonalizedSettings

-- 页签静态配置表(单一事实来源: 按钮列表/索引映射/父子绑定均由本表一趟遍历派生, 杜绝多处手写同步)
-- btnField: prefab 派生引用名 [UI-R4], 二级按钮名待 UI 交付定名
-- parentTabType: 二级页签的父一级页签类型, 二级条目必须排在父一级条目之后
-- functionName: 功能开关检测项, 未配置则常驻解锁
---@class PersonalizedSettingsTabConfig 页签配置项
---@field btnField string prefab 派生按钮引用名
---@field tabType number 页签类型(PersonalizedSettings.BtnTabType)
---@field parentTabType number 父一级页签类型(仅二级条目有)
---@field functionName number 功能开关检测项(XFunctionManager.FunctionName)
---@type PersonalizedSettingsTabConfig[]
local TabConfigList = {
    { btnField = "BtnFirstTouxiang",           tabType = PersonalizedSettings.BtnTabType.HeadPortrait },
    { btnField = "BtnSecondHeadStatic",   tabType = PersonalizedSettings.BtnTabType.HeadPortraitStatic,  parentTabType = PersonalizedSettings.BtnTabType.HeadPortrait },
    { btnField = "BtnSecondHeadDynamic",  tabType = PersonalizedSettings.BtnTabType.HeadPortraitDynamic, parentTabType = PersonalizedSettings.BtnTabType.HeadPortrait },
    { btnField = "BtnFirstTouxiangKuang",      tabType = PersonalizedSettings.BtnTabType.HeadFrame },
    { btnField = "BtnSecondFrameStatic",  tabType = PersonalizedSettings.BtnTabType.HeadFrameStatic,    parentTabType = PersonalizedSettings.BtnTabType.HeadFrame },
    -- xf屏蔽
    -- { btnField = "BtnSecondFrameDynamic", tabType = PersonalizedSettings.BtnTabType.HeadFrameDynamic,   parentTabType = PersonalizedSettings.BtnTabType.HeadFrame },
    { btnField = "BtnXunZhang",           tabType = PersonalizedSettings.BtnTabType.Medal,     functionName = XFunctionManager.FunctionName.Medal },
    { btnField = "BtnMMingPai",           tabType = PersonalizedSettings.BtnTabType.Nameplate, functionName = XFunctionManager.FunctionName.Nameplate },
    { btnField = "BtnliaoTianKuang",      tabType = PersonalizedSettings.BtnTabType.ChatBoard, functionName = XFunctionManager.FunctionName.SocialChat },
    { btnField = "BtnPredictionNameplate", tabType = PersonalizedSettings.BtnTabType.PredictionNameplate },
}

--- 初始化页签组
--- 入参为内容类型(XHeadPortraitConfigs.HeadType, 外部 Open 直传), 面板内经 Type2Tab 翻译为页签类型后定位
---@param defaultSelectHeadType number 默认选中的内容类型
---@param selectCb function(tabType) 选中页签回调, 参数为页签类型(PersonalizedSettings.BtnTabType); 选中带二级的一级页签时, XUiButtonGroup 会自动选中首个二级页签并触发其回调
function XUiPanelBtnTabGroup:Init(defaultSelectHeadType, selectCb)
    if not self.ButtonGroup then
        -- 本面板挂载在 PanelTouxiangGroup 节点上, 节点 UiObject 引用的页签按钮已由 XTool.InitUiObject 绑定为面板字段
        self.ButtonGroup = self.Transform:GetComponent("XUiButtonGroup")
        if XTool.UObjIsNil(self.ButtonGroup) then
            XLog.Error("XUiPanelBtnTabGroup Init XUiButtonGroup component missing, node: " .. self.GameObject.name)
            return
        end
    end

    self._BtnList = {}
    -- 扁平序号 -> 页签类型, 供选中回调翻译(回调收到的是 XUiButtonGroup 的扁平序号, 对外部无意义)
    self._IndexMapTabType = {}
    -- 页签类型 -> 扁平序号, 供默认选中定位
    self._TabTypeMapIndex = {}

    for _, tabConfig in ipairs(TabConfigList) do
        local btn = self[tabConfig.btnField]
        if btn == nil then
            XLog.Error("XUiPanelBtnTabGroup Init tab button missing, btnField: " .. tabConfig.btnField)
        elseif self:_IsTabFunctionOpen(tabConfig) then
            table.insert(self._BtnList, btn)
            local flatIndex = #self._BtnList
            btn.SubGroupIndex = self:_GetSubGroupIndex(tabConfig)
            self._IndexMapTabType[flatIndex] = tabConfig.tabType
            self._TabTypeMapIndex[tabConfig.tabType] = flatIndex
            btn:SetButtonState(CS.UiButtonState.Normal)
        else
            btn:SetButtonState(CS.UiButtonState.Disable)
            local functionName = tabConfig.functionName
            btn:AddEventListener(function()
                XUiManager.TipError(XFunctionManager.GetFunctionOpenCondition(functionName))
            end)
        end
    end

    local defaultSelectTabType = PersonalizedSettings.Type2Tab[defaultSelectHeadType]
    if defaultSelectTabType == PersonalizedSettings.BtnTabType.PredictionNameplate and not XMVCA.XRace:GetTitleActivityId() then
        defaultSelectTabType = PersonalizedSettings.BtnTabType.Nameplate
    end
    self:RefreshPredictionNameplateVisible()
    if defaultSelectTabType == nil and defaultSelectHeadType ~= nil then
        XLog.Error("XUiPanelBtnTabGroup Init defaultSelectHeadType invalid: " .. tostring(defaultSelectHeadType))
    end
    -- 解析失败或对应页签被功能开关排除时, 兜底回退首个一级页签(头像), XUiButtonGroup 会自动展开并选中其首个二级页签
    local defaultSelectIndex = self._TabTypeMapIndex[defaultSelectTabType] or self._TabTypeMapIndex[PersonalizedSettings.BtnTabType.HeadPortrait]

    self.ButtonGroup:Init(self._BtnList, function(flatIndex)
        local tabType = self._IndexMapTabType[flatIndex]
        if tabType and selectCb then
            selectCb(tabType)
        end
    end)

    if XTool.IsNumberValid(defaultSelectIndex) then
        self.ButtonGroup:SelectIndex(defaultSelectIndex)
    end
end

--- 选中指定页签
--- 外部按内容定向(如打开界面即选中某选项所属的二级页签)时同步按钮选中态, 走与用户点击一致的切换链路
---@param tabType number 页签类型(PersonalizedSettings.BtnTabType)
function XUiPanelBtnTabGroup:SelectTabType(tabType)
    if not self.ButtonGroup then
        return
    end

    local flatIndex = self._TabTypeMapIndex[tabType]
    if not XTool.IsNumberValid(flatIndex) then
        return
    end

    self.ButtonGroup:SelectIndex(flatIndex)
    return true
end

--- 按页签类型设置蓝点(一级/二级页签通用)
---@param tabType number 页签类型(PersonalizedSettings.BtnTabType)
---@param isShow boolean 是否显示蓝点
function XUiPanelBtnTabGroup:ShowTabRedPoint(tabType, isShow)
    -- 页签初始化前映射尚未建立: 面板早期的预览刷新可能先于 Init 触发
    local flatIndex = self._TabTypeMapIndex and self._TabTypeMapIndex[tabType]
    if not XTool.IsNumberValid(flatIndex) then
        return
    end

    local tabButton = self._BtnList[flatIndex]
    if tabButton == nil then
        return
    end

    tabButton:ShowReddot(isShow)
end

---保留索引映射，只切换按钮可见性，避免活动状态变化时重复注册按钮事件。
function XUiPanelBtnTabGroup:RefreshPredictionNameplateVisible()
    if self.BtnPredictionNameplate then
        self.BtnPredictionNameplate.gameObject:SetActiveEx(XMVCA.XRace:GetTitleActivityId() ~= nil)
    end
end

---赛事铭牌红点由主界面汇总，页签组只负责按钮显示。
---@param show boolean 是否显示红点
function XUiPanelBtnTabGroup:ShowPredictionNameplateRedPoint(show)
    if self.BtnPredictionNameplate then
        self.BtnPredictionNameplate:ShowReddot(show)
    end
end

--- 二级页签的父子绑定: SubGroupIndex = 父一级的扁平序号, XUiButtonGroup 依此实现折叠/展开/选子亮父/单父展开
--- 一级页签为 0(组件默认值, 不参与分组)
function XUiPanelBtnTabGroup:_GetSubGroupIndex(tabConfig)
    if not tabConfig.parentTabType then
        return 0
    end
    local parentIndex = self._TabTypeMapIndex[tabConfig.parentTabType]
    if not XTool.IsNumberValid(parentIndex) then
        XLog.Error("XUiPanelBtnTabGroup _GetSubGroupIndex parent tab not in group, btnField: " .. tabConfig.btnField)
        return 0
    end
    return parentIndex
end

--- 有功能开关配置的页签走开启检测, 未配置的页签常驻解锁
function XUiPanelBtnTabGroup:_IsTabFunctionOpen(tabConfig)
    if not tabConfig.functionName then
        return true
    end
    return XFunctionManager.DetectionFunction(tabConfig.functionName, false, true)
end

return XUiPanelBtnTabGroup
