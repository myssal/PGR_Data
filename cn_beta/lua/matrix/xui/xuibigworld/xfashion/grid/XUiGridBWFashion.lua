---@class XUiGridBWFashion : XUiNode
---@field GameObject UnityEngine.GameObject
---@field Transform UnityEngine.Transform
---@field Parent XUiPanelBWCoating
---@field _Control
local XUiGridBWFashion = XClass(XUiNode, "XUiGridBWFashion")

local GridType = {
    Fashion = 1,
    Weapon = 2,
    Head = 3,
}

local ColorEnum = {
    White = CS.UnityEngine.Color.white,
    WhiteWithAlpha = CS.UnityEngine.Color(1, 1, 1, 0.6)
}

function XUiGridBWFashion:OnStart(gridType)
    self._GridType = gridType
    self:InitCb()
    self:InitView()
end

function XUiGridBWFashion:InitCb()
    if self.BtnClick then
        self.BtnClick:AddEventListener(handler(self, self.OnBtnClick))
    end
end

function XUiGridBWFashion:InitView()
end

function XUiGridBWFashion:Refresh(charId, fashion, select, index)
    if self._GridType == GridType.Fashion then
        self:RefreshFashion(charId, fashion, select)
    elseif self._GridType == GridType.Weapon then
        self:RefreshWeapon(charId, fashion, select)
    elseif self._GridType == GridType.Head then
        self:RefreshHead(charId, fashion, select)
    end
    self._Index = index
end

function XUiGridBWFashion:RefreshFashion(charId, fashion, select)
    if self.RoleHeadV2P0 then
        self.CommonRoleHead = XUiHelper.RefreshOrInitBigWorldRoleHead(self.RoleHeadV2P0, self, self.CommonRoleHead, charId, nil, nil, fashion)
    else
        local t = XDataCenter.FashionManager.GetFashionTemplate(fashion)
        self.RImgIcon:SetRawImage(t.Icon)
    end


    local dressFashion = XMVCA.XBigWorldCharacter:GetFashionId(charId)
    if dressFashion == fashion then
        self.ImgLock.gameObject:SetActiveEx(false)
        self.ImgUse.gameObject:SetActiveEx(true)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.White.a
        else
            self.RImgIcon.color = ColorEnum.White
        end
    elseif XMVCA.XBigWorldCharacter:CheckFashionUnlock(charId, fashion) then
        self.ImgLock.gameObject:SetActiveEx(false)
        self.ImgUse.gameObject:SetActiveEx(false)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.White.a
        else
            self.RImgIcon.color = ColorEnum.White
        end
    else
        self.ImgLock.gameObject:SetActiveEx(true)
        self.ImgUse.gameObject:SetActiveEx(false)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.WhiteWithAlpha.a
        else
            self.RImgIcon.color = ColorEnum.WhiteWithAlpha
        end
    end
    self:SetSelect(select == fashion)
    self.ImgColor.gameObject:SetActiveEx(XMVCA.XBigWorldCharacter:CheckFashionHasColor(fashion))
end

function XUiGridBWFashion:RefreshWeapon(charId, fashion, select)
end

function XUiGridBWFashion:RefreshHead(charId, fashion, select)
    if self.RoleHeadV2P0 then
        self.CommonRoleHead = XUiHelper.RefreshOrInitBigWorldRoleHead(self.RoleHeadV2P0, self, self.CommonRoleHead, charId, nil, nil, fashion.HeadFashionId, fashion.HeadFashionType)
    else
        self.RImgIcon:SetRawImage(fashion.Icon)
    end
    
    local isUsing = XMVCA.XBigWorldCharacter:CheckHeadUsing(charId, fashion.HeadFashionId, fashion.HeadFashionType)
    local isUnlock = XMVCA.XBigWorldCharacter:CheckHeadUnlock(charId, fashion.HeadFashionId, fashion.HeadFashionType)

    if isUsing then --已穿戴
        self.ImgLock.gameObject:SetActiveEx(false)
        self.ImgUse.gameObject:SetActiveEx(true)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.White.a
        else
            self.RImgIcon.color = ColorEnum.White
        end
    elseif isUnlock then --已解锁
        self.ImgLock.gameObject:SetActiveEx(false)
        self.ImgUse.gameObject:SetActiveEx(false)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.White.a
        else
            self.RImgIcon.color = ColorEnum.White
        end
    else -- 未获得
        self.ImgLock.gameObject:SetActiveEx(true)
        self.ImgUse.gameObject:SetActiveEx(false)
        if self.RoleHeadV2P0CanvasGroup then
            self.RoleHeadV2P0CanvasGroup.alpha = ColorEnum.WhiteWithAlpha.a
        else
            self.RImgIcon.color = ColorEnum.WhiteWithAlpha
        end
    end
    local isSelect = fashion.HeadFashionId == select.HeadFashionId and fashion.HeadFashionType == select.HeadFashionType
    self:SetSelect(isSelect)
    self.ImgTagDefault.gameObject:SetActiveEx(false)
end

function XUiGridBWFashion:IsSelect()
    return self.ImgSelected.gameObject.activeInHierarchy
end

function XUiGridBWFashion:SetSelect(select)
    self.ImgSelected.gameObject:SetActiveEx(select)
end

function XUiGridBWFashion:OnBtnClick()
    self.Parent:OnTouchGrid(self._Index, self)
end

return XUiGridBWFashion
