--region 单条头衔声明

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceNameplateDetailNameplateDetail : XUiNode
---@field Nameplate UnityEngine.RectTransform
---@field GridNameplate XUiComponent.XUiButton
---@field GridNameplate_Champion XUiComponent.XUiButton
---@field Tex01 UnityEngine.UI.Text
---@field Tex02 UnityEngine.UI.Text
-- ======== AUTO FIELDS END ========
local XUiGridRaceNameplateDetailNameplateDetail = XClass(XUiNode, "XUiGridRaceNameplateDetailNameplateDetail")

--endregion 单条头衔声明

--region 单条头衔显示

---两种样式互斥显示。冠军判定属于赛事规则，本类只认赛事模块给出的IsChampion
---@param detail XRaceChatNameplateDetail 单条头衔的显示数据
function XUiGridRaceNameplateDetailNameplateDetail:Refresh(detail)
    local isChampion = detail.IsChampion
    self.GridNameplate.gameObject:SetActiveEx(not isChampion)
    self.GridNameplate_Champion.gameObject:SetActiveEx(isChampion)

    local nameplate = isChampion and self.GridNameplate_Champion or self.GridNameplate
    nameplate:SetRawImage(detail.Icon)

    self.Tex01.text = detail.Name
    self.Tex02.text = detail.Desc
end

--endregion 单条头衔显示

--region 模块导出

return XUiGridRaceNameplateDetailNameplateDetail

--endregion 模块导出