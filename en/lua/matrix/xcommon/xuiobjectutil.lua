-- UiObject 双源绑定工具：宿主反射字段优先 + 路径 Find 兜底
-- 通用全局工具（XMain 启动清单 require），任何模块可直接 XUiObjectUtil.Xxx 调用
-- 双源语义：Res/UiObjectRepair 批量补齐 NameList 条目后自动切反射源，未注册条目的旧 prefab 回落 Find——批量补 UiObject 期间代码零改动
-- 双源均未命中 = 绑定配置错误（节点被删/名字不符/条目漏注册），在此 XLog.Error 显形，不让下游静默空白
XUiObjectUtil = XUiObjectUtil or {}

-- 常用 UGUI 组件类型缓存（typeof 一次复用，特化接口免写 typeof）
local UiRawImage = typeof(CS.UnityEngine.UI.RawImage)
local UiImage = typeof(CS.UnityEngine.UI.Image)
local UiText = typeof(CS.UnityEngine.UI.Text)

---核心双源绑定（全参版，自定义组件类型走这里；常用类型优先用下方特化接口）
---@param host table 宿主（XUiNode self，反射字段来源）
---@param name string UiObject 条目名（=反射字段名）
---@param findRoot UnityEngine.Transform|nil 【可空】Find 兜底根节点；缺省 = host.Transform（宿主根，等价手写 self.Xxx or self.Transform:Find("Xxx")）；host 无 Transform 字段时 Find 源禁用，只走反射
---@param compType userdata|nil 【可空】typeof() 组件类型，勿传类名字符串（GetComponent(string) 简单类名匹配，遇 Spine.Slider / UnityEngine.UI.Slider 等顶层同名类型歧义返回 nil）；缺省 = 返回节点原样（Transform 或反射条目组件，类型不定——仅 GetOrFindTransform 特化使用该行为）
---@param findName string|nil 【可空】Find 节点名；缺省 = name（节点名与条目名不同时才需要传，现例：时间块条目 IconTime / 节点 IconCategory）
---@return UnityEngine.Component|nil 两源都拿不到时返回 nil（本工具已 XLog.Error 报绑定配置错误）；节点存在但无 compType 组件时返回 nil（不报，调用方按合法空态处理）
-- 宿主反射字段（InitUiObject 按 UiObject NameList 绑定）与 Find 结果统一走 GetComponent 归一：
-- 字段是 Transform 时在其 GameObject 上找组件；本身已是该组件时返回自身
function XUiObjectUtil.GetOrFind(host, name, findRoot, compType, findName)
    local node = host[name]
    if not node then
        local root = findRoot or host.Transform
        node = root and root:Find(findName or name) or nil
        if not node then
            XLog.Error(string.format(
                "[XUiObjectUtil] 条目 %s 双源绑定失败：宿主 %s 反射字段未命中，Find(%s) 在 %s 下也未命中",
                name, host.__cname or tostring(host), findName or name,
                root and CS.XUnityEx.GetPath(root) or "<无 Find 源>"))
            return nil
        end
    end
    if compType then
        return node:GetComponent(compType)
    end
    return node
end

--region 常用组件特化（内置 typeof，调用方免写；转发核心版，参数语义同核心版注释）

---@param host table 宿主（XUiNode self，反射字段来源）
---@param name string UiObject 条目名（=反射字段名）
---@param findRoot UnityEngine.Transform|nil 【可空】Find 兜底根节点；缺省 = host.Transform
---@param findName string|nil 【可空】Find 节点名；缺省 = name
---@return UnityEngine.UI.RawImage|nil 拿不到返回 nil（合法空态）
function XUiObjectUtil.GetOrFindRawImage(host, name, findRoot, findName)
    return XUiObjectUtil.GetOrFind(host, name, findRoot, UiRawImage, findName)
end

---@param host table 宿主（XUiNode self，反射字段来源）
---@param name string UiObject 条目名（=反射字段名）
---@param findRoot UnityEngine.Transform|nil 【可空】Find 兜底根节点；缺省 = host.Transform
---@param findName string|nil 【可空】Find 节点名；缺省 = name
---@return UnityEngine.UI.Image|nil 拿不到返回 nil（合法空态）
function XUiObjectUtil.GetOrFindImage(host, name, findRoot, findName)
    return XUiObjectUtil.GetOrFind(host, name, findRoot, UiImage, findName)
end

---@param host table 宿主（XUiNode self，反射字段来源）
---@param name string UiObject 条目名（=反射字段名）
---@param findRoot UnityEngine.Transform|nil 【可空】Find 兜底根节点；缺省 = host.Transform
---@param findName string|nil 【可空】Find 节点名；缺省 = name
---@return UnityEngine.UI.Text|nil 拿不到返回 nil（合法空态）
function XUiObjectUtil.GetOrFindText(host, name, findRoot, findName)
    return XUiObjectUtil.GetOrFind(host, name, findRoot, UiText, findName)
end

---@param host table 宿主（XUiNode self，反射字段来源）
---@param name string UiObject 条目名（=反射字段名）
---@param findRoot UnityEngine.Transform|nil 【可空】Find 兜底根节点；缺省 = host.Transform
---@param findName string|nil 【可空】Find 节点名；缺省 = name
---@return UnityEngine.Transform|nil 拿不到返回 nil（合法空态）；反射字段是组件时统一归一到 .transform
function XUiObjectUtil.GetOrFindTransform(host, name, findRoot, findName)
    local node = XUiObjectUtil.GetOrFind(host, name, findRoot, nil, findName)
    if not node then
        return nil
    end
    return node.transform
end

--endregion
