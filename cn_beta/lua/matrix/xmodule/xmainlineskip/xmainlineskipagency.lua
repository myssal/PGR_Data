---@class XMainLineSkipAgency: XAgency
---@field private _Model XMainLineSkipModel
local XMainLineSkipAgency = XClass(XAgency, "XMainLineSkipAgency", false)

local TableKey = {
    MainLineSkipToBigWorld = {
        DirPath = XConfigUtil.DirectoryType.Client,
        Identifier = "Id",
        ReadFunc = XConfigUtil.ReadType.Int
    }
}

function XMainLineSkipAgency:OnInit()
    -- 初始化一些变量
    self:InitConfig()
end

function XMainLineSkipAgency:InitRpc()
    -- 实现服务器事件注册
    -- XRpc.XXX or self:AddRpc
end

function XMainLineSkipAgency:InitEvent()
    -- 实现跨Agency事件注册
    -- self:AddAgencyEvent()
end

function XMainLineSkipAgency:InitConfig()
    -- 初始化配置表
    self:InitConfigByTabKey("MainLineSkip", TableKey)
end

---@return XTableMainLineSkipToBigWorld
function XMainLineSkipAgency:GetSkipToBigWorldConfig(id)
    return self:GetConfigByTabKeyAndIdKey(TableKey.MainLineSkipToBigWorld, id)
end

function XMainLineSkipAgency:GetSkipToBigWorldTaskId(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and config.TaskId or 0
end

function XMainLineSkipAgency:GetSkipToBigWorldTitle(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and config.Title or ""
end

function XMainLineSkipAgency:GetSkipToBigWorldDesc(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and XUiHelper.ReplaceTextNewLine(config.Desc) or ""
end

function XMainLineSkipAgency:GetSkipToBigWorldRewardId(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and config.RewardId or 0
end

function XMainLineSkipAgency:GetSkipToBigWorldConditionId(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and config.ConditionId or 0
end

function XMainLineSkipAgency:GetSkipToBigWorldBackgroundUrl(id)
    local config = self:GetSkipToBigWorldConfig(id)

    return config and config.BackgroundUrl or ""
end

return XMainLineSkipAgency
