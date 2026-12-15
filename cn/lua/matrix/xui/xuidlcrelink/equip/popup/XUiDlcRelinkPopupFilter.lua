local XUiGridDlcRelinkPopupFilterTab = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkPopupFilterTab")
---@class XUiDlcRelinkPopupFilter : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkPopupFilter = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkPopupFilter")

-- 单选按钮组筛选维度描述：{ 控件字段名, 缓存key }
local FILTER_GROUPS = {
    { Field = "TypeReform", CacheKey = "ReformedType" },
    { Field = "TypeQuality", CacheKey = "EquipQuality" },
    { Field = "TypeDiscard", CacheKey = "EquipDiscard" },
}

function XUiDlcRelinkPopupFilter:OnAwake()
    self.GridCharacteristic.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiGridDlcRelinkPopupFilterTab[]
    self.CharacteristicGridList = {}
    self.CurSelectGrid = nil
end

---@param equipMainFactorIds table<number> 装备主属性Id列表
---@param equipFilterCache XDlcRelinkEquipFilterCache 装备筛选缓存
---@param updateCallback function 更新回调
---@param callback function 关闭回调
function XUiDlcRelinkPopupFilter:OnStart(equipMainFactorIds, equipFilterCache, updateCallback, callback)
    self.EquipMainFactorIds = equipMainFactorIds
    self.EquipFilterCache = equipFilterCache or {}
    self.UpdateCallback = updateCallback
    self.Callback = callback
    self:EnsureCacheDefaults()

    for _, group in ipairs(FILTER_GROUPS) do
        self:InitBtnGroup(self[group.Field], group.CacheKey)
    end
end

function XUiDlcRelinkPopupFilter:OnEnable()
    for _, group in ipairs(FILTER_GROUPS) do
        self:SyncBtnGroup(self[group.Field], self.EquipFilterCache[group.CacheKey])
    end
    self:RefreshCharacteristic()
end

--region 按钮组筛选（单选）
-- 初始化单选按钮组：再次点击已选项则取消选择（置 0）
---@param btnGroup XUiButtonGroup
function XUiDlcRelinkPopupFilter:InitBtnGroup(btnGroup, cacheKey)
    if not btnGroup or not btnGroup.TabBtnList then
        return
    end
    btnGroup:InitBtns(btnGroup.TabBtnList:ToArray(), function(index)
        if self.EquipFilterCache[cacheKey] == index then
            self.EquipFilterCache[cacheKey] = 0
        else
            self.EquipFilterCache[cacheKey] = index
        end
        self:InvokeUpdateCallback()
    end)
end

-- 按缓存值同步按钮组选中态：>0 选中对应项，否则取消选中
---@param btnGroup XUiButtonGroup
function XUiDlcRelinkPopupFilter:SyncBtnGroup(btnGroup, value)
    if not btnGroup then
        return
    end
    if XTool.IsNumberValid(value) then
        if btnGroup.CurSelectId ~= value then
            btnGroup:SelectIndex(value, false)
        end
    else
        btnGroup:CancelSelect()
    end
end

-- 统一初始化筛选缓存的默认值
function XUiDlcRelinkPopupFilter:EnsureCacheDefaults()
    local cache = self.EquipFilterCache
    cache.FactorIds = cache.FactorIds or {}
    for _, group in ipairs(FILTER_GROUPS) do
        cache[group.CacheKey] = cache[group.CacheKey] or 0
    end
end
--endregion

--region 刷新
---@param equipMainFactorIds table<number> 装备主属性Id列表
---@param equipFilterCache XDlcRelinkEquipFilterCache 装备筛选缓存
function XUiDlcRelinkPopupFilter:RefreshFilter(equipMainFactorIds, equipFilterCache)
    self.EquipMainFactorIds = equipMainFactorIds
    self.EquipFilterCache = equipFilterCache or {}
    self:EnsureCacheDefaults()

    for _, group in ipairs(FILTER_GROUPS) do
        self:SyncBtnGroup(self[group.Field], self.EquipFilterCache[group.CacheKey])
    end
    self:RefreshCharacteristic()
end
--endregion

--region 词条筛选（多选区，当前单选语义）
function XUiDlcRelinkPopupFilter:RefreshCharacteristic()
    local isEmpty = XTool.IsTableEmpty(self.EquipMainFactorIds)
    if isEmpty then
        for _, grid in pairs(self.CharacteristicGridList) do
            grid:Close()
        end
        self.TypeCharacteristic.gameObject:SetActiveEx(false)
        return
    end

    self.TypeCharacteristic.gameObject:SetActiveEx(true)
    for index, factorId in ipairs(self.EquipMainFactorIds) do
        local grid = self.CharacteristicGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridCharacteristic, self.PanelCharacteristic)
            grid = XUiGridDlcRelinkPopupFilterTab.New(go, self, handler(self, self.OnBtnCharacteristicClick))
            self.CharacteristicGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(factorId)
        local isSelected = table.contains(self.EquipFilterCache.FactorIds, factorId)
        grid:SetSelect(isSelected)
        if isSelected then
            self.CurSelectGrid = grid
        end
    end

    for index = #self.EquipMainFactorIds + 1, #self.CharacteristicGridList do
        local grid = self.CharacteristicGridList[index]
        if grid then
            grid:Close()
        end
    end
end

-- 词条单选：点击已选项取消，点击新项切换
---@param grid XUiGridDlcRelinkPopupFilterTab
function XUiDlcRelinkPopupFilter:OnBtnCharacteristicClick(grid)
    local factorId = grid.FactorId
    local curFactorId = self.EquipFilterCache.FactorIds[1] or 0
    local isSelected = curFactorId == factorId
    if isSelected then
        self.EquipFilterCache.FactorIds[1] = nil
        grid:SetSelect(false)
        self.CurSelectGrid = nil
    else
        self.EquipFilterCache.FactorIds[1] = factorId
        if self.CurSelectGrid then
            self.CurSelectGrid:SetSelect(false)
        end
        grid:SetSelect(true)
        self.CurSelectGrid = grid
    end

    self:InvokeUpdateCallback()
end
--endregion

--region 回调与按钮
function XUiDlcRelinkPopupFilter:InvokeUpdateCallback()
    if self.UpdateCallback then
        self.UpdateCallback()
    end
end

function XUiDlcRelinkPopupFilter:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkPopupFilter:OnBtnCloseClick()
    self:Close()
    if self.Callback then
        self.Callback()
    end
end
--endregion

return XUiDlcRelinkPopupFilter
