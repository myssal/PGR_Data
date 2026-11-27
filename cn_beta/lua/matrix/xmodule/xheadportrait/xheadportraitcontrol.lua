---@class XHeadPortraitControl : XControl
---@field private _Model XHeadPortraitModel
local XHeadPortraitControl = XClass(XControl, "XHeadPortraitControl", false)

function XHeadPortraitControl:OnInit()
    --初始化内部变量
    self:InitConfig()
end

function XHeadPortraitControl:AddAgencyEvent()
    --control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XHeadPortraitControl:RemoveAgencyEvent()

end

function XHeadPortraitControl:OnRelease()

end

function XHeadPortraitControl:InitConfig()
    --初始化配置表
end


return XHeadPortraitControl
