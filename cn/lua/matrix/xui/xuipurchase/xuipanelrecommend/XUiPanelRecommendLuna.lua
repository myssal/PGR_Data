local XUiPanelRecommendBase = require("XUi/XUiPurchase/XUiPanelRecommend/XUiPanelRecommendBase")

---@class XUiPanelRecommendLuna : XUiPanelRecommendBase 新手超S限定补给包（露娜 / 伊什梅尔，角色取自礼包奖励）
local XUiPanelRecommendLuna = XClass(XUiPanelRecommendBase, "XUiPanelRecommendLuna")

function XUiPanelRecommendLuna:SetData(data, skipFunc, buyFinished)
    self.Super.SetData(self, data, skipFunc, buyFinished)
    self.BtnCharacterGo.CallBack = handler(self, self.OnBtnCharacterGoClick)

    local package = self.Recommend:GetPurchasePackage()[1]
    local rewards = package:GetRewardGoodsList()
    for i, v in ipairs(rewards) do
        -- 礼包里的角色即为按钮跳转的角色，礼包换角色时无需再改配置
        if self:_IsCharacterReward(v) then
            self.CharacterId = v.TemplateId
        end

        local btn = self[string.format("BtnGift%s", i)]
        if btn then
            btn:SetNameByGroup(0, string.format("x%s", v.Count))
            btn.CallBack = function()
                self:_OpenRewardDetail(v)
            end
        end
    end
end

---与采购详情界面（XUiGridCommon）一致：按 TemplateId 判定道具类型，不依赖下发的 RewardType
function XUiPanelRecommendLuna:_IsCharacterReward(reward)
    local params = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(reward.TemplateId)
    return params.RewardType == XRewardManager.XRewardType.Character
end

---显示奖励详情：角色进角色详情，其余道具进道具Tips（同采购详情界面）
function XUiPanelRecommendLuna:_OpenRewardDetail(reward)
    if self:_IsCharacterReward(reward) then
        -- 暂停自动弹窗
        XDataCenter.AutoWindowManager.StopAutoWindow()
        XLuaUiManager.Open("UiCharacterDetail", reward.TemplateId)
        return
    end
    XLuaUiManager.Open("UiTip", reward, nil, self.RootUi and self.RootUi.Name)
end

function XUiPanelRecommendLuna:OnBtnCharacterGoClick()
    XLuaUiManager.Open("UiCharacterDetail", self.CharacterId)
end

return XUiPanelRecommendLuna
