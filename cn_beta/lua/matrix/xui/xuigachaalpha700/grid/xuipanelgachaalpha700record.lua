---@class XUiPanelGachaAlpha700Record : XUiNode
---@field Parent XUiGachaAlpha700Log
local XUiPanelGachaAlpha700Record = XClass(XUiNode, "XUiPanelGachaAlpha700Record")

function XUiPanelGachaAlpha700Record:OnStart()
    self._RecordRows = {}
    self._RecordRowCounts = {}
    self.GridLogHigh.gameObject:SetActiveEx(false)
    self.GridLogMid.gameObject:SetActiveEx(false)
    self.GridLogLow.gameObject:SetActiveEx(false)
    self._TypeText = {}
    self:SetTypeText()
end

function XUiPanelGachaAlpha700Record:SetTypeText()
    self._TypeText[XArrangeConfigs.Types.Item] = CS.XTextManager.GetText("TypeItem")
    self._TypeText[XArrangeConfigs.Types.Character] = function(templateId)
        local characterType = XMVCA.XCharacter:GetCharacterType(templateId)
        if characterType == XEnumConst.CHARACTER.CharacterType.Normal then
            return CS.XTextManager.GetText("TypeCharacter")
        elseif characterType == XEnumConst.CHARACTER.CharacterType.Isomer then
            return CS.XTextManager.GetText("TypeIsomer")
        end
    end
    self._TypeText[XArrangeConfigs.Types.Weapon] = CS.XTextManager.GetText("TypeWeapon")
    self._TypeText[XArrangeConfigs.Types.Wafer] = CS.XTextManager.GetText("TypeWafer")
    self._TypeText[XArrangeConfigs.Types.Fashion] = CS.XTextManager.GetText("TypeFashion")
    self._TypeText[XArrangeConfigs.Types.Furniture] = CS.XTextManager.GetText("TypeFurniture")
    self._TypeText[XArrangeConfigs.Types.HeadPortrait] = CS.XTextManager.GetText("TypeHeadPortrait")
    self._TypeText[XArrangeConfigs.Types.ChatEmoji] = CS.XTextManager.GetText("TypeChatEmoji")
    self._TypeText[XArrangeConfigs.Types.Background] = CS.XTextManager.GetText("TypeBackground")
end

function XUiPanelGachaAlpha700Record:RefreshUiShow(gachaConfig)
    for template, rows in pairs(self._RecordRows) do
        self._RecordRowCounts[template] = 0
        for _, row in ipairs(rows) do
            row.GameObject:SetActiveEx(false)
        end
    end
    self.TxtLogCount.text = XUiHelper.GetText("DrawLogCpunt", CS.XGame.ClientConfig:GetInt("DrawLogLimit"))

    self._GachaConfig = gachaConfig
    local clearStr = CS.XTextManager.GetText("ClearMinimumGuarantee")
    local notClearStr = CS.XTextManager.GetText("GachaMinCount", XDataCenter.GachaManager.GetMissTimes(gachaConfig.Id), gachaConfig.PropStartTimes)
    self.TxtEnsureCount.text = XDataCenter.GachaManager.IsClearMinimumGuarantee(gachaConfig.Id) and clearStr or notClearStr

    local gachaLogList = XDataCenter.GachaManager.GetGachaLogById(gachaConfig.Id)
    local name
    local quality
    local fromName
    local time
    for _, v in pairs(gachaLogList) do
        if v.RewardGoods.ConvertFrom ~= 0 then
            local fromGoods = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(v.RewardGoods.ConvertFrom)
            local Goods = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(v.RewardGoods.TemplateId)
            quality = fromGoods.Quality
            quality = quality or 1
            fromName = fromGoods.Name
            if fromGoods.TradeName then
                fromName = string.format("%s.%s", fromName, fromGoods.TradeName)
            end
            name = Goods.Name
            time = XTime.TimestampToGameDateTimeString(v.GachaTime)
            self:SetLogData(fromName, v.RewardGoods.ConvertFrom, name, time, quality)
        else
            local Goods = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(v.RewardGoods.TemplateId)
            quality = Goods.Quality
            quality = quality or 1
            name = Goods.Name
            if Goods.TradeName then
                name = string.format("%s.%s", name, Goods.TradeName)
            end
            time = XTime.TimestampToGameDateTimeString(v.GachaTime)
            self:SetLogData(name, v.RewardGoods.TemplateId, nil, time, quality)
        end
    end
end

function XUiPanelGachaAlpha700Record:SetLogData(name, templateId, from, time, quality)
    local itemType = XArrangeConfigs.GetType(templateId)
    local template
    if itemType == XArrangeConfigs.Types.Character then
        template = quality >= XItemConfigs.Quality.Three and self.GridLogHigh or self.GridLogMid
    elseif quality == XItemConfigs.Quality.Six then
        template = self.GridLogHigh
    elseif quality == XItemConfigs.Quality.Five then
        template = self.GridLogMid
    else
        template = self.GridLogLow
    end

    self._RecordRows[template] = self._RecordRows[template] or {}
    local rows = self._RecordRows[template]
    local index = (self._RecordRowCounts[template] or 0) + 1
    self._RecordRowCounts[template] = index
    local tmpObj = rows[index]
    if not tmpObj then
        local go = CS.UnityEngine.Object.Instantiate(template, self.PanelContent)
        tmpObj = XTool.InitUiObjectByUi({}, go.transform)
        rows[index] = tmpObj
    end
    tmpObj.TxtName.text = name

    if type(self._TypeText[itemType]) == "function" then
        tmpObj.TxtType.text = self._TypeText[itemType](templateId)
    else
        tmpObj.TxtType.text = self._TypeText[itemType]
    end

    if not from then
        tmpObj.TxtTo.gameObject:SetActiveEx(false)
    else
        tmpObj.TxtTo.text = CS.XTextManager.GetText("ToOtherThing", from)
    end
    tmpObj.TxtTime.text = time
    tmpObj.GameObject:SetActiveEx(true)
end

return XUiPanelGachaAlpha700Record