---@class XUiActivitySignContentView 活动中心·签到内容区驱动适配器（按 Welfare.FunctionType 选控制器）
---三种驱动形态只在这一层收敛一次，Entry 侧只认 Refresh/Show/Hide/Dispose 四个动作：
---Plain = 普通类，Ctor(ui, rootUi)，自身不管显隐；
---Node  = 真 XUiNode，Ctor(ui, parent)，必须 Open，随父节点父子链释放。
local XUiSignPrefabContent = require("XUi/XUiSignIn/XUiSignPrefabContent")
local XUiSignThreeDay = require("XUi/XUiSignIn/XUiSignThreeDay")
local XUiSClassConstructWelfare = require("XUi/XUiSClassConstructWelfare/XUiSClassConstructWelfare")

---驱动形态
---@enum XUiActivitySignContentKind
local ContentKind = {
    Plain = 1,
    Node = 2,
}

---@class XUiActivitySignContentDefine
---@field cls table 驱动类
---@field kind number 驱动形态（ContentKind）
---@field isShow boolean|nil Refresh 第二参，nil 视为 true
---@field onRefresh fun(view: table, signInId: number)|nil 需要特殊参数形态时覆盖默认刷新

---@type table<number, XUiActivitySignContentDefine>|nil
local _defines

---FunctionType → 驱动定义：新增一种签到形态在此登记一行，Entry 无需改动
---@return table<number, XUiActivitySignContentDefine>
local function GetDefines()
    if not _defines then
        local FunctionType = XAutoWindowConfigs.AutoFunctionType
        _defines = {
            [FunctionType.SClassConstructNovice] = {
                cls = XUiSClassConstructWelfare,
                kind = ContentKind.Plain,
            },
            -- isShow=false 只显示三日领取区，关掉 Prefab 里的月卡 Plus 推广区（与福利中心同源同参）
            [FunctionType.ThreeDayCard] = {
                cls = XUiSignThreeDay,
                kind = ContentKind.Node,
                isShow = false,
            },
        }
    end
    return _defines
end

---未登记的类型一律按普通签到轮次驱动，与登记表出现之前的行为一致
local DEFAULT_DEFINE = {
    cls = XUiSignPrefabContent,
    kind = ContentKind.Plain,
}

---@class XUiActivitySignContentView
local XUiActivitySignContentView = XClass(nil, "XUiActivitySignContentView")

---@param functionType number|nil
---@return XUiActivitySignContentDefine
function XUiActivitySignContentView.GetDefine(functionType)
    if not XTool.IsNumberValid(functionType) then
        return DEFAULT_DEFINE
    end
    return GetDefines()[functionType] or DEFAULT_DEFINE
end

---@param ui UnityEngine.GameObject|UnityEngine.Transform|UnityEngine.Component 子 Prefab 根节点
---@param entry XUiActivityEntryBase
---@param functionType number|nil
---@return XUiActivitySignContentView
function XUiActivitySignContentView.NewByFunctionType(ui, entry, functionType)
    return XUiActivitySignContentView.New(ui, entry, XUiActivitySignContentView.GetDefine(functionType))
end

---@param ui UnityEngine.GameObject|UnityEngine.Transform|UnityEngine.Component 子 Prefab 根节点
---@param entry XUiActivityEntryBase
---@param define XUiActivitySignContentDefine
function XUiActivitySignContentView:Ctor(ui, entry, define)
    self._Define = define
    self._IsShow = define.isShow ~= false

    if define.kind == ContentKind.Node then
        -- 父节点挂 Entry 而非 RootUi：Entry Close 会摘掉 Lua 事件监听，Release 时随 ReleaseChildNodes 级联释放；
        -- 挂 Center 的话 Center 切活动销毁子 Prefab 后会留下悬垂节点与残留监听
        self._View = define.cls.New(ui, entry)
        -- 真 Node 的字段在 OnStart 才就绪（如 XUiSignThreeDay.Grids），必须先 Open 再 Refresh
        self._View:Open()
        return
    end
    self._View = define.cls.New(ui, entry.RootUi)
end

---@param signInId number
function XUiActivitySignContentView:Refresh(signInId)
    local define = self._Define
    if define.onRefresh then
        define.onRefresh(self._View, signInId)
        return
    end
    self._View:Refresh(signInId, self._IsShow)
end

---自带 Open/Close 的驱动自己管显隐；普通类由宿主整体显隐，这里不转发
function XUiActivitySignContentView:Show()
    if self._View.Open then
        self._View:Open()
    end
end

function XUiActivitySignContentView:Hide()
    if self._View.Close then
        self._View:Close()
    end
end

function XUiActivitySignContentView:Dispose()
    -- Node 正常路径已被 ReleaseChildNodes 级联释放，这里兜非级联路径，避免二次 Release
    if self._Define.kind == ContentKind.Node and self._View:IsValid() then
        self._View:Release()
    end
    self._View = nil
    self._Define = nil
end

return XUiActivitySignContentView
