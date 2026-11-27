---@class XMainLineSkipControl : XControl
---@field private _Model XMainLineSkipModel
local XMainLineSkipControl = XClass(XControl, "XMainLineSkipControl", false)

function XMainLineSkipControl:OnInit()
    --初始化内部变量
    self:InitConfig()
end

function XMainLineSkipControl:AddAgencyEvent()
    --control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XMainLineSkipControl:RemoveAgencyEvent()

end

function XMainLineSkipControl:OnRelease()
    -- XLog.Error("这里执行Control的释放")
end

function XMainLineSkipControl:InitConfig()
    --初始化配置表
end


return XMainLineSkipControl