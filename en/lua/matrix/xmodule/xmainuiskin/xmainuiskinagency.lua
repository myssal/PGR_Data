-- B4 老玩家迁移幂等边界：服务端扫 HaveBackgroundIds → Background.linkMainUiSkin 补发皮肤（幂等 key = Player.Id + SkinId）。
-- 客户端 ExHandlerLoginData 只接收下发结果写 Model，禁止自行根据 HaveBackgroundIds 补发皮肤（无法幂等 → 重登重复发奖）。

---@class XMainUiSkinAgency : XAgency
---@field private _Model XMainUiSkinModel
local XMainUiSkinAgency = XClass(XAgency, "XMainUiSkinAgency", true)
XClassPartialRequire("XModule/XMainUiSkin/XMainUiSkinConfigAgency", "XMainUiSkinAgency")

local MAINUISKIN_PROTO = {
    ChangeMainUiSkinRequest = "ChangeMainUiSkinRequest",
}

---UI皮肤预览入口类型（04/09 共用 UiSceneUiTip，openType 区分）
XMainUiSkinAgency.PreviewOpenType = {
    Shop = 1,     -- 04：商店等 UI 预览入口进入，不显示联动勾选
    Assembly = 2, -- 09：装配系统进入，显示【应用同主题场景】勾选
}

local LINK_APPLY_KEY_FORMAT = "MainUiSkinLinkApply_%s"
local LINK_APPLY_ON = "true"
local LINK_APPLY_OFF = "false"

function XMainUiSkinAgency:OnInit()
    self:InitConfig()
end

function XMainUiSkinAgency:InitRpc()
    XRpc.NotifyAddMainUiSkin = function(data)
        self:ExHandlerAddMainUiSkin(data)
    end
end

function XMainUiSkinAgency:InitEvent()
    -- 登录下发由 XLoginManager 显式调 ExHandlerLoginData，无需监听登录事件
end

--region ----------public start----------

---@param data table { HaveMainUiSkinIds:int[], UseMainUiSkinId:int }
function XMainUiSkinAgency:ExHandlerLoginData(data)
    self._Model:SetHasSkinIdDic(data.HaveMainUiSkinIds)
    self._Model:SetCurMainUiSkinId(data.UseMainUiSkinId)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_LOGIN_DONE)
end

---@param skinId number
function XMainUiSkinAgency:ExInitCurMainUiSkinId(skinId)
    self._Model:SetCurMainUiSkinId(skinId)
end

---@param data table { MainUiSkinId:int }
function XMainUiSkinAgency:ExHandlerAddMainUiSkin(data)
    self._Model:AddSkin(data.MainUiSkinId)
    self:ExMarkSkinNew(data.MainUiSkinId)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_COUNT_CHANGE)

    -- 05：单独获得 UI 皮肤 → 快捷装配弹窗（抽卡等 IGNORE_UI_ON_DRAW 界面不弹，由展示界面主动弹，Q7 方案）
    for _, uiName in pairs(XDataCenter.PhotographManager.GetIgnoreUiOnDraw()) do
        if XLuaUiManager.IsUiShow(uiName) then
            return
        end
    end

    -- 场景获得弹窗已包含配套UI皮肤时，不再重复打开皮肤获得弹窗
    if XLuaUiManager.IsUiPushing("UiSceneSettingObtain") then
        return
    end
    local obtainUi = XLuaUiManager.GetTopLuaUi("UiSceneSettingObtain")
    if obtainUi and obtainUi.RewardSkinId == data.MainUiSkinId then
        return
    end
    XLuaUiManager.Open("UiSceneSettingObtain", { SkinId = data.MainUiSkinId })
end

---优先返回预览态（0 = 非预览），其次当前装配（两级，无随机池）。
---@return number 0 = 未装配，UI 侧兜底默认皮肤待补
function XMainUiSkinAgency:ExGetCurMainUiSkinId()
    local previewSkinId = self._Model:GetPreviewMainUiSkinId()
    if XTool.IsNumberValid(previewSkinId) then
        return previewSkinId
    end
    return self._Model:GetCurMainUiSkinId()
end

---纯装配态（不含预览）：用于"使用中"标签/排序置顶等只认服务端装配的判断，避免预览态干扰。
---@return number 0 = 未装配
function XMainUiSkinAgency:ExGetMainUiSkinId()
    return self._Model:GetCurMainUiSkinId()
end

---成功派发 EVENT_MAINUI_SKIN_SYNC_CHANGE（只刷 UI 主题，不重载场景）。
---bLinkApply 勾上且皮肤有对应联动场景时，串行调 ChangeDisplay 同步换场景（先皮后场景：皮肤副作用小，半成功时至少主题已换）。
---@param skinId number
---@param cb function|nil
---@param bForceLink boolean|nil 主题包整体应用传 true：无视 ExIsLinkApply 勾选态强制联动场景
function XMainUiSkinAgency:ExChangeMainUiSkin(skinId, cb, bForceLink)
    if not self._Model:IsHasSkin(skinId) then
        XUiManager.TipCode(XCode.XMainUiSkinNotOwn)
        return
    end
    XNetwork.Call(MAINUISKIN_PROTO.ChangeMainUiSkinRequest, { MainUiSkinId = skinId }, function(res)
        if res.Code ~= XCode.Success then
            XUiManager.TipCode(res.Code)
            return
        end
        self._Model:SetCurMainUiSkinId(skinId)
        XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_SYNC_CHANGE, skinId)

        -- 联动串行：bLinkApply 勾上（或主题包强制联动）+ 皮肤有对应场景 → 串行换场景
        if self:ExIsLinkApply() or bForceLink == true then
            local linkBg = self:ExGetLinkBackground(skinId)
            if linkBg ~= 0 and XDataCenter.PhotographManager.CheckSceneIsHaveById(linkBg) then
                -- 清两侧预览态：防 GetCurSceneId 返 PreviewSceneId 传错 sceneId 给 ChangeDisplay
                XDataCenter.PhotographManager.ClearPreviewSceneId()
                self:ExClearPreviewMainUiSkinId()
                local curChara = XDataCenter.DisplayManager.GetDisplayChar()
                XDataCenter.PhotographManager.ChangeDisplay(linkBg, curChara.Id, curChara.FashionId, function()
                    if cb then cb() end
                end)
                return
            end
        end
        if cb then cb() end
    end)
end

---@param skinId number
---@return boolean
function XMainUiSkinAgency:ExCheckSkinIsHaveById(skinId)
    return self._Model:IsHasSkin(skinId)
end

---@param skinId number 0 = 清除预览
function XMainUiSkinAgency:ExSetPreviewMainUiSkinId(skinId)
    self._Model:SetPreviewMainUiSkinId(skinId)
end

function XMainUiSkinAgency:ExClearPreviewMainUiSkinId()
    self._Model:ClearPreviewMainUiSkinId()
end

---@return number 0 = 非预览
function XMainUiSkinAgency:ExGetPreviewMainUiSkinId()
    return self._Model:GetPreviewMainUiSkinId()
end

---联动勾选本地态：XSaveTool 单 key 双入口直接读写，非事件同步（避免双入口时序窗口不一致，设计 C14）。
---默认 true：联动是主推体验，key 缺失/换设备回退勾选态。用字符串哨兵而非裸布尔，因 XSaveTool.SaveData 把 false 当删除（XSaveTool.lua:206）。
---@return boolean
function XMainUiSkinAgency:ExIsLinkApply()
    return XSaveTool.GetData(string.format(LINK_APPLY_KEY_FORMAT, XPlayer.Id)) ~= LINK_APPLY_OFF
end

---@param isLink boolean
function XMainUiSkinAgency:ExSetLinkApply(isLink)
    XSaveTool.SaveData(string.format(LINK_APPLY_KEY_FORMAT, XPlayer.Id), isLink == true and LINK_APPLY_ON or LINK_APPLY_OFF)
end

---@param skinId number
function XMainUiSkinAgency:ExMarkSkinNew(skinId)
    self._Model:MarkSkinNew(skinId)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_NEW_CHANGE)
end

---@param skinId number
---@return boolean
function XMainUiSkinAgency:ExCheckSkinIsNew(skinId)
    return self._Model:IsSkinNew(skinId)
end

---是否有已拥有且未查看的新涂装：入口按钮与界面页签蓝点的唯一判定源
---@return boolean
function XMainUiSkinAgency:ExIsAnySkinNew()
    return self._Model:IsAnySkinNew()
end

---@param skinId number
function XMainUiSkinAgency:ExRemoveSkinNew(skinId)
    -- 已读是幂等操作，本就未标记时不广播，避免点选格子时刷一串无意义的红点重检
    if not self._Model:IsSkinNew(skinId) then
        return
    end
    self._Model:RemoveSkinNew(skinId)
    XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_SKIN_NEW_CHANGE)
end

---返全配表 skinId（非玩家持有）；预览 grid 列全部皮肤，逐格用 ExCheckSkinIsHaveById 查持有。
---@return number[]
function XMainUiSkinAgency:ExGetSkinIdList()
    return self:GetSkinList()
end

---@param skinId number
---@return MainUiSkinThemeData|nil
function XMainUiSkinAgency:ExGetThemeData(skinId)
    return self:GetThemeData(skinId)
end

---@return number
function XMainUiSkinAgency:ExGetDefaultSkinId()
    return self:GetDefaultSkinId()
end

---@param skinId number
---@return number
function XMainUiSkinAgency:ExGetLinkBackground(skinId)
    return self:GetLinkBackground(skinId)
end

---@param backgroundId number
---@return number
function XMainUiSkinAgency:ExGetSkinByBackground(backgroundId)
    return self:GetSkinByBackground(backgroundId)
end

---@param skinId number
---@return number 0=无跳转
function XMainUiSkinAgency:ExGetSkipId(skinId)
    return self:GetSkipId(skinId)
end

---@param skinId number
---@return string[]|table
function XMainUiSkinAgency:ExGetTags(skinId)
    return self:GetTags(skinId)
end

---@param skinId number
---@return string
function XMainUiSkinAgency:ExGetPrefabUrl(skinId)
    return self:GetPrefabUrl(skinId)
end

---@param skinId number
---@return XTableMainUiSkin|nil 整行（Name/Icon/BigIcon/Quality 展示用）
function XMainUiSkinAgency:ExGetMainUiSkinRow(skinId)
    return self:GetMainUiSkin(skinId)
end

---主题包 = 场景 + Background.LinkMainUiSkin 派生（D1 拍板）。
---@param sceneId number
---@return number 0=无配套皮肤（该场景无主题包）
function XMainUiSkinAgency:ExGetThemePackSkinId(sceneId)
    if not sceneId or not XTool.IsNumberValid(sceneId) then
        return 0
    end
    return self:ExGetSkinByBackground(sceneId)
end

---组合包礼包 item → 主题包场景Id（7.0 主题包投放规格：ItemType=16 礼包 + SubTypeParams[0]=AutoUse(5) +
---SubTypeParams[1]=RewardId；Reward.tab 把 RewardId 拆两个子奖励 = 场景 + UI皮肤，RewardGoods 各配一条）。
---展开后同时含 Background 与 MainUiSkin 两类型 → 判定为主题包，返场景Id；其余（含非礼包/配置缺失）返 0。
---类型判定用 XArrangeConfigs.GetType(TemplateId)（ID 段推导），不依赖展开结果的 RewardType 字段。
---@param itemId number 礼包 item id
---@return number 0=非主题包礼包
function XMainUiSkinAgency:ExGetThemePackSceneIdByItemId(itemId)
    if not itemId or not XTool.IsNumberValid(itemId) then
        return 0
    end
    -- 礼包 item 只可能在 Item 段（GetType=1）；先判段避免对场景/皮肤等 id 调 GetItemTemplate 刷错误日志
    if XArrangeConfigs.GetType(itemId) ~= XArrangeConfigs.Types.Item then
        return 0
    end
    local template = XDataCenter.ItemManager.GetItemTemplate(itemId)
    if not template or template.ItemType ~= XItemConfigs.ItemType.Gift then
        return 0
    end
    local giftType = template.GiftType
    local giftItemUseType = XDataCenter.ItemManager.GiftItemUseType
    if giftType ~= giftItemUseType.Reward
        and giftType ~= giftItemUseType.OptionalReward
        and giftType ~= giftItemUseType.AutoUse then
        return 0
    end
    local rewardId = template.SubTypeParams and template.SubTypeParams[2]
    if not XTool.IsNumberValid(rewardId) then
        return 0
    end
    local rewardList = XRewardManager.GetRewardList(rewardId)
    if not rewardList then
        return 0
    end
    local sceneId, hasSkin = 0, false
    for _, reward in pairs(rewardList) do
        local arrangeType = XArrangeConfigs.GetType(reward.TemplateId)
        if arrangeType == XArrangeConfigs.Types.Background then
            sceneId = reward.TemplateId
        elseif arrangeType == XArrangeConfigs.Types.MainUiSkin then
            hasSkin = true
        end
    end
    if sceneId ~= 0 and hasSkin then
        return sceneId
    end
    return 0
end

---购买确认/详情弹窗内商品格禁跳预览判定（bug 1295606）：直接场景/UI 皮肤，或主题包礼包 item。
---其余类型返回 false 保持 XUiGridCommon 默认跳转；输入异常一律 false。
---@param rewardType number 格子 GoodsShowParams.RewardType（XRewardManager.XRewardType）
---@param templateId number 格子归一后的 TemplateId
---@return boolean true=禁跳
function XMainUiSkinAgency:ExIsPurchaseNoJumpReward(rewardType, templateId)
    if rewardType == XRewardManager.XRewardType.Background
        or rewardType == XRewardManager.XRewardType.MainUiSkin then
        return true
    end
    if rewardType == XRewardManager.XRewardType.Item then
        return self:ExGetThemePackSceneIdByItemId(templateId) ~= 0
    end
    return false
end

---打开主题包预览（02）：UiSceneTip 主题包模式。对称 XPhotographManager.OpenScenePreview(:912)。
---@param sceneId number
function XMainUiSkinAgency:ExOpenThemePackPreview(sceneId)
    if not sceneId or not XTool.IsNumberValid(sceneId) then
        return
    end
    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    XDataCenter.PhotographManager.SetPreviewSceneId(sceneId)
    XDataCenter.GuideManager.SetDisableGuide(true)
    XLuaUiManager.Open("UiMain")
    XLuaUiManager.Open("UiSceneTip", sceneId, XPhotographConfigs.PreviewOpenType.ThemePack)
end

---主题包整体一致性判定：装配态场景与装配态皮肤是否都指向该主题包的配套组合。
---配套对：(sceneId, skinId)。装配场景 == sceneId 且 装配皮肤 == skinId → 一致（正在使用该主题包）。
---否则不一致（任一偏了都亮【应用】）。装配皮肤用纯装配态 ExGetMainUiSkinId（不含预览）；
---装配场景用 GetCurSceneId（与 RefreshSyncBtnState "使用中"判定同源，含随机场景兜底语义）。
---@param sceneId number 选中项配套场景
---@param skinId number 选中项配套皮肤
---@return boolean true=整体一致（正在使用主题包）
function XMainUiSkinAgency:ExIsThemePackConsistent(sceneId, skinId)
    if not XTool.IsNumberValid(sceneId) or sceneId == 0 then
        return false
    end
    if not XTool.IsNumberValid(skinId) or skinId == 0 then
        return false
    end
    local curSkin = self:ExGetMainUiSkinId()
    if not XTool.IsNumberValid(curSkin) or curSkin == 0 then
        curSkin = self:ExGetDefaultSkinId()
    end
    local curScene = XDataCenter.PhotographManager.GetCurSceneId()
    return curScene == sceneId and curSkin == skinId
end

---主题包整体应用（05 立即使用 / 06 勾选应用共用收口）。
---先皮肤后场景；皮肤未拥有 → 退化为只换场景（Q10 拍板）。
---@param sceneId number
---@param skinId number
---@param cb function|nil
function XMainUiSkinAgency:ExApplyThemePack(sceneId, skinId, cb)
    local curChara = XDataCenter.DisplayManager.GetDisplayChar()
    if not XTool.IsNumberValid(skinId) or skinId == 0 or not self:ExCheckSkinIsHaveById(skinId) then
        XDataCenter.PhotographManager.ChangeDisplay(sceneId, curChara.Id, curChara.FashionId, function()
            if cb then cb() end
        end)
        return
    end
    self:ExChangeMainUiSkin(skinId, cb, true)
end

--endregion ----------public end----------

--region ----------private start----------

---打开皮肤预览：设预览态 → 开 UiMain（监听 EVENT_MAINUI_SKIN_SYNC_CHANGE 刷主题 D3）→ 开预览 UI。对称 XPhotographManager.OpenScenePreview(:912)。
---@param skinId number
---@param customUiName string|nil
---@param customOpenType number|nil
function XMainUiSkinAgency:ExOpenMainUiSkinPreview(skinId, customUiName, customOpenType, arg1, arg2, arg3)
    if not skinId or not XTool.IsNumberValid(skinId) then
        return
    end
    if not XMVCA.XSubPackage:CheckSubpackage() then
        return
    end
    self:ExSetPreviewMainUiSkinId(skinId)
    XDataCenter.GuideManager.SetDisableGuide(true)
    XLuaUiManager.Open("UiMain")
    local uiName = not string.IsNilOrEmpty(customUiName) and customUiName or "UiMainUiSkinPreview"
    XLuaUiManager.Open(uiName, skinId, customOpenType, arg1, arg2, arg3)
end
--endregion ----------private end----------

return XMainUiSkinAgency
