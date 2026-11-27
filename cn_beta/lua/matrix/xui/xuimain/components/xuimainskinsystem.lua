-- XUiMainSkinSystem：主界面皮肤 System 基类。
-- 职责：跟随 XUiMainSkinNode 生命周期的可插拔编排单元，钩子由 SkinNode 统一遍历+xpcall 转发。
-- 新功能优先做成 System 注册进 SkinNode（覆写本类钩子），实在无法编排再继承 XUiMainSkinNode 另起炉灶。
-- 纯逻辑无 GO，持 self.Node 反向取 SkinNode（面板/Parent/其他 System 经 Node:GetSystem）。
local XUiMainSkinSystem = XClass(nil, "XUiMainSkinSystem")

function XUiMainSkinSystem:Ctor(node)
    self.Node = node
end

-- 默认空钩子：子类按需覆写。SkinNode 转发时统一 xpcall 包裹，单个 System 崩不中断后续刷新链。
function XUiMainSkinSystem:OnInit() end
function XUiMainSkinSystem:OnEnable() end
function XUiMainSkinSystem:OnDisable() end
function XUiMainSkinSystem:OnDestroy() end
function XUiMainSkinSystem:OnNotify(evt, ...) end
function XUiMainSkinSystem:OnInitTheme() end
function XUiMainSkinSystem:OnUpdateTheme(themeTemplate) end
function XUiMainSkinSystem:OnSkinSyncChange(skinId) end

return XUiMainSkinSystem
