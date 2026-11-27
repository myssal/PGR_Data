---@class XCommanderEntityBase : XEntity
---@field private _OwnControl XCommanderControl
---@field private _Model XCommanderModel
local XCommanderEntityBase = XClass(XEntity, "XCommanderEntityBase")

function XCommanderEntityBase:IsNil()
    return true
end

return XCommanderEntityBase
