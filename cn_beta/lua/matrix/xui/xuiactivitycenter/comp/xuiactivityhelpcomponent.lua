local XUiActivityFuncBtnComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityFuncBtnComponentBase")

local UiButton = typeof(CS.UnityEngine.UI.Button)

---@class XUiActivityHelpComponent : XUiActivityFuncBtnComponentBase
---帮助按钮组件：接线全在本组件，主面板只注册组件并推送 Refresh/Hide
---BtnHelp 由宿主 UiObject 条目反射取得（同 GotoBtn）；**不写死层级路径**——换宿主/挪节点时把 BtnHelp
---注册进该宿主的 UiObject 即可，组件零改动；未注册时按条目名兜底 Find（同样不涉及具体层级）
---点击打开 UiActivityCenterDialog 展示主表 Rules；显隐口径：Rules 为空 → 隐藏，有内容 → 显示
local XUiActivityHelpComponent = XClass(XUiActivityFuncBtnComponentBase, "XUiActivityHelpComponent")

---字段兜底：反射不到时按条目名补齐（不给具体路径，避免把宿主布局约定焊进组件）
function XUiActivityHelpComponent:InitBtn()
    self.BtnHelp = self.BtnHelp or XUiObjectUtil.GetOrFind(self, "BtnHelp", nil, UiButton)
end

---按钮字段名 ≠ Btn，按基类接缝 override GetBtn（不走 self.Btn 单槽别名）
---取不到时自行报错（override 后不再经过基类 GetBtn 的诊断），不静默
---@return XUiComponent.XUiButton|UnityEngine.UI.Button|nil
function XUiActivityHelpComponent:GetBtn()
    if not self.BtnHelp then
        XLog.Error(string.format("%s:GetBtn() 取不到 BtnHelp：宿主 UiObject 未注册该条目，且按条目名 Find 也未命中",
            tostring(self.__cname)))
    end
    return self.BtnHelp
end

---宿主没有 BtnHelp 时显隐是合法空态（组件可被任何宿主复用），不因缺按钮报错
function XUiActivityHelpComponent:Show(show)
    if not self.BtnHelp then
        return
    end
    XUiActivityFuncBtnComponentBase.Show(self, show)
end

function XUiActivityHelpComponent:OnStart()
    -- 标准按钮绑定：AddLuaEventListener(类级方法, self)——池化回调零 GC、重复注册即覆盖、随节点销毁自动回收
    -- （旧的 AddEventListener(handler(obj, cb)) / XUiHelper.RegisterClickEvent 每次建委托，且后者绑到 UGUI onClick，
    --  对 XUiButton 根本不触发）
    self:GetBtn():AddLuaEventListener(self._OnHelpClick, self)
end

---按活动配置推显隐与文案（幂等，随内容层切换可重复推）
---@param activityId number
function XUiActivityHelpComponent:Refresh(activityId)
    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    local rules = cfg and cfg.Rules
    local hasRules = not string.IsNilOrEmpty(rules)
    self._RulesText = hasRules and rules or nil
    self:Show(hasRules)
end

---空态显隐推入口：ShowEmptyContent 只关内容层不清活动语义，Help 无 Entry 生命周期可依赖，须由主面板显式推隐藏
function XUiActivityHelpComponent:Hide()
    self:Show(false)
end

function XUiActivityHelpComponent:_OnHelpClick()
    XLuaUiManager.Open("UiActivityCenterDialog", self._RulesText)
end

return XUiActivityHelpComponent
