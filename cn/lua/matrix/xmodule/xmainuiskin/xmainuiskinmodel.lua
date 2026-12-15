---@class XMainUiSkinModel : XModelBase
local XMainUiSkinModel = XClass(XModelBase, "XMainUiSkinModel")

function XMainUiSkinModel:OnInit()
    self._CurMainUiSkinId = 0       -- 0 = 未装配
    self._HasSkinIdDic = {}         -- skinId → true，登录重建
    self._PreviewMainUiSkinId = 0  -- 0 = 非预览
    self._NewSkinTempData = {}      -- 新获得皮肤蓝点临时缓存，重登清除
end

function XMainUiSkinModel:ClearPrivate()
    self._CurMainUiSkinId = 0
    self._HasSkinIdDic = {}
    self._PreviewMainUiSkinId = 0
    self._NewSkinTempData = {}
end

function XMainUiSkinModel:ResetAll()
    self._CurMainUiSkinId = 0
    self._HasSkinIdDic = {}
    self._PreviewMainUiSkinId = 0
    self._NewSkinTempData = {}
end

--region ----------public start----------

---@param skinId number
function XMainUiSkinModel:SetCurMainUiSkinId(skinId)
    self._CurMainUiSkinId = skinId
end

---@return number
function XMainUiSkinModel:GetCurMainUiSkinId()
    return self._CurMainUiSkinId
end

---登录重建拥有列表（清空后填充）
---@param ids number[]
function XMainUiSkinModel:SetHasSkinIdDic(ids)
    self._HasSkinIdDic = {}
    if ids then
        for _, skinId in ipairs(ids) do
            self._HasSkinIdDic[skinId] = true
        end
    end
end

---@param skinId number
function XMainUiSkinModel:AddSkin(skinId)
    self._HasSkinIdDic[skinId] = true
end

---@param skinId number
---@return boolean
function XMainUiSkinModel:IsHasSkin(skinId)
    return self._HasSkinIdDic[skinId] ~= nil
end

---@param skinId number 0 = 清除预览
function XMainUiSkinModel:SetPreviewMainUiSkinId(skinId)
    self._PreviewMainUiSkinId = skinId
end

---@return number 0 = 非预览
function XMainUiSkinModel:GetPreviewMainUiSkinId()
    return self._PreviewMainUiSkinId
end

function XMainUiSkinModel:ClearPreviewMainUiSkinId()
    self._PreviewMainUiSkinId = 0
end

---@param skinId number
function XMainUiSkinModel:MarkSkinNew(skinId)
    self._NewSkinTempData[skinId] = true
end

---@param skinId number
---@return boolean
function XMainUiSkinModel:IsSkinNew(skinId)
    return self._NewSkinTempData[skinId] == true
end

---@param skinId number
function XMainUiSkinModel:RemoveSkinNew(skinId)
    self._NewSkinTempData[skinId] = nil
end

---是否有已拥有且未查看的新涂装：入口按钮与界面页签蓝点的聚合判定源
---@return boolean
function XMainUiSkinModel:IsAnySkinNew()
    for skinId in pairs(self._NewSkinTempData) do
        -- 标记只在获得时写入，换号/重登后拥有列表会整体重建，按当前持有过滤
        if self._HasSkinIdDic[skinId] then
            return true
        end
    end
    return false
end

--endregion ----------public end----------

return XMainUiSkinModel
