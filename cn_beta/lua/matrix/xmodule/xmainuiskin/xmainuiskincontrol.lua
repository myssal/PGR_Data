---@class XMainUiSkinControl : XControl
---@field private _Model XMainUiSkinModel
local XMainUiSkinControl = XClass(XControl, "XMainUiSkinControl", true)
XClassPartialRequire("XModule/XMainUiSkin/XMainUiSkinConfigControl", "XMainUiSkinControl")

function XMainUiSkinControl:OnInit()
    self:InitConfig()
end

function XMainUiSkinControl:AddAgencyEvent()
end

function XMainUiSkinControl:RemoveAgencyEvent()
end

function XMainUiSkinControl:OnRelease()
end

--region ----------public start----------

function XMainUiSkinControl:GetCurMainUiSkinId()
    return self._Agency:ExGetCurMainUiSkinId()
end

---@param skinId number
---@param cb function|nil
function XMainUiSkinControl:ChangeMainUiSkin(skinId, cb)
    self._Agency:ExChangeMainUiSkin(skinId, cb)
end

---@param skinId number
---@return boolean
function XMainUiSkinControl:IsSkinOwned(skinId)
    return self._Agency:ExCheckSkinIsHaveById(skinId)
end

---@param skinId number
function XMainUiSkinControl:SetPreviewMainUiSkinId(skinId)
    self._Agency:ExSetPreviewMainUiSkinId(skinId)
end

function XMainUiSkinControl:ClearPreviewMainUiSkinId()
    self._Agency:ExClearPreviewMainUiSkinId()
end

---@return number
function XMainUiSkinControl:GetPreviewMainUiSkinId()
    return self._Agency:ExGetPreviewMainUiSkinId()
end

---@param skinId number
function XMainUiSkinControl:MarkSkinNew(skinId)
    self._Agency:ExMarkSkinNew(skinId)
end

---@param skinId number
---@return boolean
function XMainUiSkinControl:CheckSkinIsNew(skinId)
    return self._Agency:ExCheckSkinIsNew(skinId)
end

---@param skinId number
function XMainUiSkinControl:RemoveSkinNew(skinId)
    self._Agency:ExRemoveSkinNew(skinId)
end

---@return number[]
function XMainUiSkinControl:GetSkinIdList()
    return self._Agency:ExGetSkinIdList()
end

--endregion ----------public end----------

--TODO: 补转发 GetThemeData / GetDefaultSkinId / GetLinkBackground / GetSkinByBackground / OpenMainUiSkinPreview

return XMainUiSkinControl
