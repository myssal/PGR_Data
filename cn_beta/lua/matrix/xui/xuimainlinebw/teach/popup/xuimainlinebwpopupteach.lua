local XUiMainLineBWTeachContent = require("XUi/XUiMainLineBW/Teach/Common/XUiMainLineBWTeachContent")

---@class XUiMainLineBWPopupTeach : XBigWorldUi
---@field BtnTanchuangClose XUiComponent.XUiButton
---@field PanelTeachContent UnityEngine.RectTransform
---@field _Control XBigWorldTeachControl
local XUiMainLineBWPopupTeach = XMVCA.XBigWorldUI:Register(nil, "UiMainLineBWPopupTeach")

function XUiMainLineBWPopupTeach:OnAwake()
    self._TeachId = 0

    ---@type XUiMainLineBWTeachContent
    self._ContentUi = XUiMainLineBWTeachContent.New(self.PanelTeachContent, self)

    self:_RegisterButtonClicks()
end

function XUiMainLineBWPopupTeach:OnStart(teachId)
    self._TeachId = teachId

    self._Control:ReadTeach(teachId)
    self._ContentUi:Refresh(teachId)
end

function XUiMainLineBWPopupTeach:OnEnable()
    self:_RegisterListeners()
    self:_RegisterSchedules()
    self:_RegisterRedPointEvents()
end

function XUiMainLineBWPopupTeach:OnDisable()
    self:_RemoveListeners()
    self:_RemoveSchedules()
end

function XUiMainLineBWPopupTeach:OnDestroy()
    XEventManager.DispatchEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_BIG_WORLD_FUNCTION_EVENT_COMPLETE)
end

-- region 按钮事件

function XUiMainLineBWPopupTeach:OnBtnTanchuangCloseClick()
    self:Close()
end

-- endregion

-- region 私有方法

function XUiMainLineBWPopupTeach:_RegisterButtonClicks()
    --在此处注册按钮事件
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnTanchuangCloseClick))
end

function XUiMainLineBWPopupTeach:_RegisterListeners()
    -- 在此处注册事件监听
end

function XUiMainLineBWPopupTeach:_RemoveListeners()
    -- 在此处移除事件监听
end

function XUiMainLineBWPopupTeach:_RegisterSchedules()
    -- 在此处注册定时器
end

function XUiMainLineBWPopupTeach:_RemoveSchedules()
    -- 在此处移除定时器
end

function XUiMainLineBWPopupTeach:_RegisterRedPointEvents()
    -- 在此处注册红点事件
    -- self:AddRedPointEvent(...)
end

-- endregion

return XUiMainLineBWPopupTeach
