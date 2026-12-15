---@class XUiMainPanelBase : XUiNode 主界面位置页面基类
---@field UiTheme XUiTheme
local XUiMainPanelBase = XClass(XUiNode, "XUiMainPanelBase")

---取本面板的 XUiTheme 组件（UiTheme 字段由 InitTheme 装配，构造期未就绪时按需取组件）
---@return XUiTheme|nil
function XUiMainPanelBase:GetUiTheme()
    if not self.UiTheme then
        self.UiTheme = self.Transform:GetComponent(typeof(CS.XUiTheme))
    end
    return self.UiTheme
end

---安全创建本面板的子节点：构造异常只落日志并返回 nil，面板其余部分不受牵连
--- 用于 prefab 与代码版本不同步时（新 Lua + 旧 AB 的过渡期缺节点/缺 UiObject 条目）兜住子节点构造失败
---@param nodeClass table XUiNode 子类的类表
---@param ui UnityEngine.Transform 子节点根
---@return XUiNode|nil
function XUiMainPanelBase:CreateChildNodeSafely(nodeClass, ui)
    local ok, node = xpcall(nodeClass.New, debug.traceback, ui, self)
    if not ok then
        XLog.Error("[" .. self.__cname .. "] 创建子节点失败: " .. tostring(node))
        return nil
    end
    return node
end

function XUiMainPanelBase:InitTheme(transform)
    if transform then
        self.Transform = transform
    end
    self.UiTheme = self:GetUiTheme()
    if not self.UiTheme then
        return
    end

    self.UiTheme:SetColorHandler(handler(self, self.OnHandleColor))
    self.UiTheme:SetPicturePathHandler(handler(self, self.OnHandleBackground))
    self.UiTheme:SetEffectPathHandler(handler(self, self.OnHandleEffect))
end

function XUiMainPanelBase:OnHandleColor(key, graphics)
    if not self.ThemeData then
        return
    end

    if graphics and graphics.color then
        local index = tonumber(key)
        -- 主题色全量替换 RGBA：6位hex无alpha，Hexcolor2Color 默认 alpha=1，即同时覆盖控件原 alpha
        graphics.color = self.ThemeData.Colors[index] or CS.UnityEngine.Color.white
    end
end

function XUiMainPanelBase:OnHandleBackground(key)
    if not self.ThemeData then
        return
    end
    local index = tonumber(key)
    return self.ThemeData.Backgrounds[index]
end

function XUiMainPanelBase:OnHandleEffect(key)
    if not self.ThemeData then
        return
    end
    local index = tonumber(key)
    return self.ThemeData.Effects[index]
end

function XUiMainPanelBase:UpdateTheme(themeData)
    if not themeData or not self.UiTheme then
        return
    end

    self.ThemeData = themeData
    self.UiTheme:RefreshTheme()

    self.ChangeColorFin = true
    self:AfterChangeColorCb()
end

function XUiMainPanelBase:AfterChangeColorCb()
end

-- 特例皮肤特殊 Theme 消费点：默认空，特例 panel 覆写按 extraTheme 字段应用
---@param extraTheme table 特殊 Theme 整行（MainUiSkinThemeExtra.stab 行）
function XUiMainPanelBase:UpdateThemeExtra(extraTheme)
end

function XUiMainPanelBase:OnNotify(evt)
end

function XUiMainPanelBase:OnDestroy()
end

return XUiMainPanelBase