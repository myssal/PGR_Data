---@class XUiDlcRelinkLvScoreTips : XLuaUi
---@field private _Control XDlcRelinkControl
---@field GroupEquipScore UiObject
---@field GroupTalentScore UiObject
local XUiDlcRelinkLvScoreTips = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkLvScoreTips")

function XUiDlcRelinkLvScoreTips:OnAwake()
    self:RegisterUiEvents()
end

--- 打开评分说明弹窗
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param callbacks { OnEquipUp:function, OnTalentUp:function } 去提升跳转回调
function XUiDlcRelinkLvScoreTips:OnStart(characterId, styleType, callbacks)
    self.CharacterId = characterId
    self.StyleType = styleType
    self.Callbacks = callbacks or {}
    self:Refresh()
end

function XUiDlcRelinkLvScoreTips:Refresh()
    local equipScore = self._Control:GetEquipTotalAbilityByCharacterId(self.CharacterId)
    local talentScore = self._Control:GetTalentTotalScore(self.CharacterId, self.StyleType)
    -- 标题总评分
    self.TxtTitleScore.text = equipScore + talentScore
    -- 装备评分模块
    self:RefreshEquipScore(equipScore)
    -- 天赋评分模块
    self:RefreshTalentScore(talentScore)
end

--region 装备评分模块
function XUiDlcRelinkLvScoreTips:RefreshEquipScore(equipScore)
    local txtScore = self.GroupEquipScore:GetObject("TxtScore", false)
    if txtScore then
        txtScore.text = equipScore
    end
end
--endregion

--region 天赋评分模块
function XUiDlcRelinkLvScoreTips:RefreshTalentScore(talentScore)
    local txtScore = self.GroupTalentScore:GetObject("TxtScore", false)
    if txtScore then
        txtScore.text = talentScore
    end
    local isMax = self._Control:IsTalentTreeMaxLevel(self.CharacterId, self.StyleType)
    local btnTalentUp = self.GroupTalentScore:GetObject("BtnTalentUp", false)
    if btnTalentUp then
        btnTalentUp:SetDisable(isMax, not isMax)
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkLvScoreTips:RegisterUiEvents()
    self.BtnClose:AddEventListener(handler(self, self.OnBtnCloseClick))
    self.BtnClose2:AddEventListener(handler(self, self.OnBtnCloseClick))
    local btnEquipUp = self.GroupEquipScore:GetObject("BtnEquipUp", false)
    if btnEquipUp then
        btnEquipUp:AddEventListener(handler(self, self.OnBtnEquipUpClick))
    end
    local btnTalentUp = self.GroupTalentScore:GetObject("BtnTalentUp", false)
    if btnTalentUp then
        btnTalentUp:AddEventListener(handler(self, self.OnBtnTalentUpClick))
    end
end

function XUiDlcRelinkLvScoreTips:OnBtnCloseClick()
    self:Close()
end

-- 关弹窗并切到角色装备页签
function XUiDlcRelinkLvScoreTips:OnBtnEquipUpClick()
    self:Close()
    if self.Callbacks.OnEquipUp then
        self.Callbacks.OnEquipUp()
    end
end

-- 关弹窗并切到角色天赋页签
function XUiDlcRelinkLvScoreTips:OnBtnTalentUpClick()
    if self._Control:IsTalentTreeMaxLevel(self.CharacterId, self.StyleType) then
        return
    end
    self:Close()
    if self.Callbacks.OnTalentUp then
        self.Callbacks.OnTalentUp()
    end
end
--endregion

return XUiDlcRelinkLvScoreTips
