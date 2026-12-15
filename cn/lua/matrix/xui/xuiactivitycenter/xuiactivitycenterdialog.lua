---活动中心规则弹窗：纯展示壳，Rules 文案由打开方推入（XUiActivityHelpComponent 点击时传入）
---节点绑定走 XUiObjectUtil 双源：UiObject 反射优先 + 路径 Find 兜底（prefab 补注册条目后代码零改动）
---内容区是自绘富文本 XUiRichTextCustomRender（支持 <b>/下划线/超链接/CJK 禁则），不是 UnityEngine.UI.Text
local UiRichText = typeof(CS.XUiComponent.XUiRichTextCustomRender)
local UiButton = typeof(CS.UnityEngine.UI.Button)

local XUiActivityCenterDialog = XLuaUiManager.Register(XLuaUi, "UiActivityCenterDialog")

function XUiActivityCenterDialog:OnAwake()
    -- TxtInfo 节点自带 ContentSizeFitter，长文本自动撑高并在 PanelTextList 内滚动
    self.TxtInfo = XUiObjectUtil.GetOrFind(self, "TxtInfo", nil, UiRichText,
        "SafeAreaContentPane/PanelTextList/Viewport/TxtInfo")
    -- 关闭按钮：prefab 里是通用关闭按钮实例节点 BtnTanchuangClose（自带 XUiButton）；
    -- 同级的 BtnClose 是 0×0 的废弃残留节点（美术换按钮后未删），不要再绑它
    self.BtnClose = XUiObjectUtil.GetOrFind(self, "BtnTanchuangClose", nil, UiButton,
        "SafeAreaContentPane/PanelDialog/BtnTanchuangClose")
    -- 标准按钮绑定：AddLuaEventListener(类级方法, self)，池化零 GC，随节点销毁自动回收
    self.BtnClose:AddLuaEventListener(self.OnBtnCloseClick, self)
end

---@param content string 规则文案（主表 Rules：字面 \n 换行 + 富文本标签，与 XUiFubenDialog 同口径）
function XUiActivityCenterDialog:OnStart(content)
    self.TxtInfo.text = string.gsub(content, "\\n", "\n")
end

function XUiActivityCenterDialog:OnBtnCloseClick()
    self:Close()
end

return XUiActivityCenterDialog
