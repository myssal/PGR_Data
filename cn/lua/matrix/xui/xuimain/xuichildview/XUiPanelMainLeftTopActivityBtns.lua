local XUiFunctionShowControl = require('XUi/XUiCommon/XUiFunctionShow/XUiFunctionShowControl')
--- 主界面左侧右上角通用入口面板
---@class XUiPanelMainLeftTopActivityBtns: XUiFunctionShowControl
local XUiPanelMainLeftTopActivityBtns = XClass(XUiFunctionShowControl, 'XUiPanelMainLeftTopActivityBtns')

-- 红点两层图：Red/Image1 主体 + Red/Image2 扩散动画。预制体已把模板的这两张图登记进 XUiTheme 色组，
-- 克隆出来的按钮不在登记表里，需运行时补登记才能跟随换肤。
-- 取节点走双源：UiObject 条目（别名即 EntryName，克隆体由各自 UiObject 反射）优先，未注册条目的 prefab 按路径兜底；
-- 美术把条目补进 GridBtnActivity 模板/面板的 NameList 后自动切反射源，代码零改动
local RedDotImageList = {
    { EntryName = "RedDotImage1", FindName = "Red/Image1" },
    { EntryName = "RedDotImage2", FindName = "Red/Image2" },
}

---判断控件是否已登记在指定颜色组
---@param theme XUiTheme
---@param groupIndex number
---@param graphic MaskableGraphic
---@return boolean
local function IsRegisteredInThemeColorGroup(theme, groupIndex, graphic)
    local itemList = theme.ThemeColors[groupIndex].ItemList
    for i = 0, itemList.Count - 1 do
        if itemList[i] == graphic then
            return true
        end
    end
    return false
end

---按已登记控件反查它在本面板主题里的颜色组下标
---@param theme XUiTheme
---@param graphic MaskableGraphic
---@return number|nil 未登记返回 nil
local function FindThemeColorGroupIndex(theme, graphic)
    for groupIndex = 0, theme.ThemeColors.Count - 1 do
        if IsRegisteredInThemeColorGroup(theme, groupIndex, graphic) then
            return groupIndex
        end
    end
    return nil
end

function XUiPanelMainLeftTopActivityBtns:OnStart(rootUi)
    self.RootUi = rootUi
    
    XUiFunctionShowControl.OnStart(self)

    self.GridActivityButtonDic = {}
    self.ActiveGridActivityButtonDic = {} -- 显示中的活动按钮
    self.ActiveGridActivityCount = 0 -- 显示中的活动按钮数量
    self.WaitForOpenGridActivityCount = 0
    self.WaitForGridActivityButtonDic = {}

    self.GridBtnActivity.gameObject:SetActiveEx(false)
end

function XUiPanelMainLeftTopActivityBtns:InitActivityBtns()
    -- 批量按钮处理
    local XUiGridActivityButton = require("XUi/XUiMain/XUiChildItem/XUiGridActivityButton")
    local dataSource = XMVCA.XUiMain:GetActivityBtnListByOrder()
    if XTool.IsTableEmpty(dataSource) then
        return
    end

    -- 色组下标按模板红点图反查（美术登记在哪组就跟哪组），勿写死下标
    local theme = self.Parent:GetUiTheme()
    local templateRedDotImages = self:_GetTemplateRedDotImages()
    local themeGroupIndex = self:_GetRedDotThemeColorGroupIndex(theme, templateRedDotImages)
    XUiHelper.RefreshCustomizedList(self.PanelActivityBtn.transform, self.GridBtnActivity.transform, #dataSource, function (i, transform)
        ---@type XUiGridActivityButton
        local grid = self.GridActivityButtonDic[i]
        local config = dataSource[i]
        if not grid then
            grid = XUiGridActivityButton.New(transform, self, config, self.RootUi)
            self.GridActivityButtonDic[i] = grid
            grid:InitEvent(function ()
                if grid:CheckShow() then
                    self:AddActiveGridActivityButtonDic(grid)
                end
            end)
        end
        if grid:CheckShow() then
            self:AddActiveGridActivityButtonDic(grid)
        end

        --判断是否是待开发状态的按钮
        if XTool.IsNumberValid(config.TimeId) then
            local endTime = XFunctionManager.GetEndTimeByTimeId(config.TimeId)
            local now = XTime.GetServerNowTimestamp()

            if now < endTime then
                self.WaitForGridActivityButtonDic[grid] = true
                self.WaitForOpenGridActivityCount = self.WaitForOpenGridActivityCount + 1
            end
        end

        self:_RegisterRedDotThemeColor(theme, themeGroupIndex, templateRedDotImages, grid)
    end)
end

---取模板（列表第 1 格的克隆源）上的红点图：模板图已登记在预制体主题色组里，是反查色组与同步初值的基准
---@return UnityEngine.UI.Image[] 下标与 RedDotImageList 对齐，缺失项为 nil
function XUiPanelMainLeftTopActivityBtns:_GetTemplateRedDotImages()
    local templateImages = {}
    local templateRoot = self.GridBtnActivity.transform
    for i, imageEntry in ipairs(RedDotImageList) do
        templateImages[i] = XUiObjectUtil.GetOrFindImage(self, imageEntry.EntryName, templateRoot, imageEntry.FindName)
    end
    return templateImages
end

---取红点图所在的主题颜色组下标：以预制体登记过的模板红点图为基准反查
--- 不能走 SkinNode:FindThemeColorGroup：同一张图还被别的面板主题重复登记，会先命中别人的主题
---@param theme XUiTheme|nil
---@param templateRedDotImages UnityEngine.UI.Image[]
---@return number|nil
function XUiPanelMainLeftTopActivityBtns:_GetRedDotThemeColorGroupIndex(theme, templateRedDotImages)
    if not theme then
        XLog.Error("[" .. self.__cname .. "] 未取到面板 XUiTheme，活动按钮红点无法接入主题色")
        return nil
    end

    local templateImage = templateRedDotImages[1]
    if not templateImage then
        return nil
    end

    local groupIndex = FindThemeColorGroupIndex(theme, templateImage)
    if groupIndex == nil then
        XLog.Error("[" .. self.__cname .. "] 模板红点图未登记进本面板 XUiTheme 颜色组，活动按钮红点无法跟随换肤")
    end
    return groupIndex
end

---克隆按钮的红点图补登记进模板所在色组，并同步模板当前色（登记本身不触发上色）
---@param theme XUiTheme|nil
---@param themeGroupIndex number|nil
---@param templateRedDotImages UnityEngine.UI.Image[]
---@param grid XUiGridActivityButton
function XUiPanelMainLeftTopActivityBtns:_RegisterRedDotThemeColor(theme, themeGroupIndex, templateRedDotImages, grid)
    if not theme or themeGroupIndex == nil then
        return
    end

    for i, imageEntry in ipairs(RedDotImageList) do
        local templateImage = templateRedDotImages[i]
        local cloneImage = XUiObjectUtil.GetOrFindImage(grid, imageEntry.EntryName, nil, imageEntry.FindName)
        if templateImage and cloneImage then
            cloneImage.color = templateImage.color
            if not IsRegisteredInThemeColorGroup(theme, themeGroupIndex, cloneImage) then
                theme:AddThemeColorsItem(cloneImage, themeGroupIndex)
            end
        end
    end
end

--region Timer

function XUiPanelMainLeftTopActivityBtns:CheckActivityBtnTimerStart()
    if self.ActiveGridActivityCount <= 0 and self.WaitForOpenGridActivityCount <= 0 then
        self:StopActivityButtonsTimer()
    elseif (self.ActiveGridActivityCount > 0 or self.WaitForOpenGridActivityCount > 0)
        and not XScheduleManagerPro.HasSchedule(self._OnActivityButtonsTimer, self) then
        self:StartActivityButtonsTimer()
    end
end


function XUiPanelMainLeftTopActivityBtns:StartActivityButtonsTimer()
    XScheduleManagerPro.ScheduleForever(self._OnActivityButtonsTimer, self, XScheduleManagerPro.SECOND)
end

function XUiPanelMainLeftTopActivityBtns:_OnActivityButtonsTimer()
    -- wait列表判断开启
    for grid, v in pairs(self.WaitForGridActivityButtonDic) do
        if grid:CheckShow() then
            self:AddActiveGridActivityButtonDic(grid)
        end
    end

    -- 激活列表判断关闭
    for grid, v in pairs(self.ActiveGridActivityButtonDic) do
        grid:RefreshByTimeUpdate()
        if not grid:CheckShow() then
            self:RemoveActiveGridActivityButtonDic(grid)
        end
    end
end

function XUiPanelMainLeftTopActivityBtns:StopActivityButtonsTimer()
    XScheduleManagerPro.UnSchedule(self._OnActivityButtonsTimer, self)
end

--endregion

function XUiPanelMainLeftTopActivityBtns:AddActiveGridActivityButtonDic(grid)
    if self.ActiveGridActivityButtonDic[grid] then
        return
    end

    self.ActiveGridActivityButtonDic[grid] = true
    self.ActiveGridActivityCount = self.ActiveGridActivityCount + 1
    self:RemoveWaitForGridActivityButtonDic(grid) --每次激活的时候一定要把wait队列的保底剔除
    self:CheckActivityBtnTimerStart()
end

function XUiPanelMainLeftTopActivityBtns:RemoveActiveGridActivityButtonDic(grid)
    if not self.ActiveGridActivityButtonDic[grid] then
        return
    end

    self.ActiveGridActivityButtonDic[grid] = nil
    self.ActiveGridActivityCount = self.ActiveGridActivityCount - 1
    self:CheckActivityBtnTimerStart()
end

function XUiPanelMainLeftTopActivityBtns:RemoveWaitForGridActivityButtonDic(grid)
    if not self.WaitForGridActivityButtonDic[grid] then
        return
    end

    self.WaitForGridActivityButtonDic[grid] = nil
    self.WaitForOpenGridActivityCount = self.WaitForOpenGridActivityCount - 1
    self:CheckActivityBtnTimerStart()
end

return XUiPanelMainLeftTopActivityBtns