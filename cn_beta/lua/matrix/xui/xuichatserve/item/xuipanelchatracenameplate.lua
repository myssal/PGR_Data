---@class XUiPanelChatRaceNameplate : XUiNode 聊天气泡上的赛事铭牌容器
---@field GridNameplate XUiComponent.XUiButton 普通铭牌模板
---@field GridNameplate_Champion XUiComponent.XUiButton 冠军铭牌模板
---@field private _Templates table<number, XUiComponent.XUiButton> 样式到模板本体的映射
---@field private _Nameplates table<number, XUiChatRaceNameplateItem[]> 样式到节点池的映射，池内索引1为模板本体
---@field private _RaceTitle table|nil 当前气泡的赛事头衔快照，点击时才解析成详情
---@field private _IsSelf boolean 当前气泡是否由自己发送
---@field private _ClickCallback function|nil 宿主气泡注册的铭牌点击回调
local XUiPanelChatRaceNameplate = XClass(XUiNode, "XUiPanelChatRaceNameplate")

--region 常量与类型

---两种铭牌样式各自独立成池，互不复用
local NameplateStyle = {
    Normal = 1,
    Champion = 2,
}

---池内索引1固定为模板本体，不做克隆
local TemplateIndex = 1

---@class XUiChatRaceNameplateItem
---@field Button XUiComponent.XUiButton 铭牌节点
---@field Icon string 该节点当前已加载的图标路径，用于跳过重复加载

--endregion 常量与类型

--region 初始化

function XUiPanelChatRaceNameplate:OnStart()
    self:_EnsureInit()
end

---宿主气泡注册点击回调，本类不认识聊天主界面，只负责把点击抛出去
---@param callback function 形参为(raceTitle, isSelf)
function XUiPanelChatRaceNameplate:SetClickCallback(callback)
    self._ClickCallback = callback
end

---节点可能在隐藏状态下被刷新，此时OnStart尚未触发，刷新入口需自行保证初始化已完成
function XUiPanelChatRaceNameplate:_EnsureInit()
    if self._Nameplates then
        return
    end

    self._Templates = {
        [NameplateStyle.Normal] = self.GridNameplate,
        [NameplateStyle.Champion] = self.GridNameplate_Champion,
    }
    self._Nameplates = {}

    for _, style in pairs(NameplateStyle) do
        local template = self._Templates[style]
        local nameplates = {}
        if not XTool.UObjIsNil(template) then
            template.gameObject:SetActiveEx(false)
            -- 模板本体直接作为池内首项使用，数量不够时才克隆
            nameplates[TemplateIndex] = { Button = template, Icon = "" }
            template:AddEventListener(handler(self, self.OnGridNameplateClick))
        end
        self._Nameplates[style] = nameplates
    end
end

--endregion 初始化

--region 铭牌显示

---@param raceTitle table|nil 服务器下发的赛事头衔快照
---@param isSelf boolean 该气泡是否由自己发送
function XUiPanelChatRaceNameplate:Refresh(raceTitle, isSelf)
    self:_EnsureInit()

    --只留快照，详情在点击时才向赛事模块现算，避免每条消息都提前解析一遍
    self._RaceTitle = raceTitle
    self._IsSelf = isSelf

    local icons = XMVCA.XRace:ExGetChatNameplateIcons(raceTitle)
    local usedCounts = {}
    for _, style in pairs(NameplateStyle) do
        usedCounts[style] = 0
    end

    local showCount = 0
    for _, iconData in ipairs(icons) do
        local style = iconData.IsChampion and NameplateStyle.Champion or NameplateStyle.Normal
        local index = usedCounts[style] + 1
        local nameplate = self:_GetOrCreateNameplate(style, index)
        if nameplate then
            usedCounts[style] = index
            showCount = showCount + 1

            -- 气泡上还有其他兄弟节点，逐项置底既能按业务顺序排列，
            -- 又能保证两种样式的铭牌整体落在兄弟节点的最后一段，不依赖模板的初始位置
            nameplate.Button.transform:SetAsLastSibling()
            if nameplate.Icon ~= iconData.Icon then
                nameplate.Button:SetRawImage(iconData.Icon)
                nameplate.Icon = iconData.Icon
            end
            nameplate.Button.gameObject:SetActiveEx(true)
        end
    end

    -- 多余节点只隐藏不移动，下次复用时会被重新置底
    for style, nameplates in pairs(self._Nameplates) do
        for index = usedCounts[style] + 1, #nameplates do
            nameplates[index].Button.gameObject:SetActiveEx(false)
        end
    end

    if showCount > 0 then
        self:Open()
    else
        self:Close()
    end
end

---@param style number NameplateStyle枚举值
---@param index number 同样式节点池内的序号，从1开始
---@return XUiChatRaceNameplateItem|nil 模板缺失时返回nil
function XUiPanelChatRaceNameplate:_GetOrCreateNameplate(style, index)
    local nameplates = self._Nameplates[style]
    local nameplate = nameplates[index]
    if nameplate then
        return nameplate
    end

    local template = self._Templates[style]
    if XTool.UObjIsNil(template) then
        return nil
    end

    local button = XUiHelper.Instantiate(template, self.Transform)
    --监听只在节点创建时绑定一次：气泡走对象池复用，放到Refresh里会反复叠加
    button:AddEventListener(handler(self, self.OnGridNameplateClick))
    nameplate = { Button = button, Icon = "" }
    nameplates[index] = nameplate
    return nameplate
end

---两种样式共用同一处理函数：点哪一块打开的都是该玩家当前佩戴的全部头衔
function XUiPanelChatRaceNameplate:OnGridNameplateClick()
    if not self._ClickCallback or not self._RaceTitle then
        return
    end
    self._ClickCallback(self._RaceTitle, self._IsSelf)
end

--endregion 铭牌显示

return XUiPanelChatRaceNameplate
