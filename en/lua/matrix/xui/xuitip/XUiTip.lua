local XUiGridCommon = require("XUi/XUiObtain/XUiGridCommon")
local type = type

local XUiTip = XLuaUiManager.Register(XLuaUi, "UiTip")

function XUiTip:OnAwake()
    self.StrTitle = nil
    self:InitAutoScript()
    if self.TxtDescription then
        self.TxtDescription.onLinkClick = function(arg)
            if XMVCA:IsUiBlocked(XEnumConst.UiBlockType.ItemTipLinkClick) then
                return
            end
            local urlId = tonumber(string.match(arg, "urlId=(.+)"))
            if urlId then
                XFunctionManager.SkipInterface(urlId)
            end
        end
    end
end

function XUiTip:OnStart(data, hideSkipBtn, rootUiName, lackNum, showNum, switchRainbowCard, title, isShowCount)
    local musicKey = self:GetAutoKey(self.BtnBack, "onClick")
    self.SpecialSoundMap[musicKey] = XLuaAudioManager.UiBasicsMusic.Return
    self.HideSkipBtn = hideSkipBtn
    self.RootUiName = rootUiName
    self.Data = data
    self.LackNum = lackNum
    self.ShowNum = showNum -- 兼容自定义数量
    if self.TxtTitle and title then
        self.StrTitle = title
    end
    if self.CountBg then
        if isShowCount == nil then
            isShowCount = true
        end
        self.CountBg.gameObject:SetActiveEx(isShowCount)
    end
    self:PlayAnimation("AnimStart")
    if XDataCenter.UiPcManager.IsPc() then
        if self.Data then
            -- and (self.Data == XDataCenter.ItemManager.ItemId.HongKa or self.Data.Id == XDataCenter.ItemManager.ItemId.HongKa)
            local dataType = type(self.Data)
            local showCurrentRainbow = false
            if dataType == "number" and self.Data == XDataCenter.ItemManager.ItemId.HongKa then
                showCurrentRainbow = true
            elseif dataType == "table" and self.Data.Id == XDataCenter.ItemManager.ItemId.HongKa then
                showCurrentRainbow = true
            end
            if not showCurrentRainbow then
                return
            end
            self:ShowCurrentRainbowCard()
            self.BtnPCSwich.gameObject:SetActiveEx(false)
        end
    end
end

function XUiTip:OnEnable()
    self:Refresh(self.Data)
end

function XUiTip:OnDisable()

end

function XUiTip:OnDestroy()
    if self.TxtDescription then
        self.TxtDescription.onLinkClick = nil
    end
end

function XUiTip:ShowCurrentRainbowCard()
    if self.SwichText then
        self.SwichText.gameObject:SetActiveEx(false)
    end
    if self.TxtCount then
        self.TxtCount.text = XDataCenter.ItemManager.GetCount(XDataCenter.ItemManager.ItemId.HongKa)
    end
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiTip:InitAutoScript()
    self.SpecialSoundMap = {}
    self:AutoAddListener()
    if not self.Txtcall then
        self.Txtcall = self.Transform:Find("SafeAreaContentPane/Txtcall"):GetComponent(typeof(CS.UnityEngine.UI.Text))
    end
    self.Txtcall.gameObject:SetActiveEx(false)
end

function XUiTip:GetAutoKey(uiNode, eventName)
    if not uiNode then
        return
    end
    return eventName .. uiNode:GetHashCode()
end

function XUiTip:RegisterListener(uiNode, eventName, func)
    local key = self:GetAutoKey(uiNode, eventName)
    if not key then
        return
    end
    local listener = self.AutoCreateListeners[key]
    if listener ~= nil then
        uiNode[eventName]:RemoveListener(listener)
    end

    if func ~= nil then
        if type(func) ~= "function" then
            XLog.Error("XUiTip:RegisterListener函数错误, 参数func需要是function类型, func的类型是" .. type(func))
        end

        listener = function(...)
            XLuaAudioManager.PlayBtnMusic(self.SpecialSoundMap[key], eventName)
            func(self, ...)
        end

        uiNode[eventName]:AddListener(listener)
        self.AutoCreateListeners[key] = listener
    end
end

function XUiTip:AutoAddListener()
    self.AutoCreateListeners = {}
    self:RegisterClickEvent(self.BtnBack, self.OnBtnBackClick)
    self:RegisterClickEvent(self.BtnGet, self.OnBtnGetClick)
    self:RegisterClickEvent(self.BtnOk, self.OnBtnOkClick)
    self:RegisterClickEvent(self.BtnTcanchaungBlack, self.OnBtnTcanchaungBlackClick)
    self:RegisterClickEvent(self.BtnAction, self.OnBtnActionClick)
end

-- auto
function XUiTip:OnBtnBackClick()
    self:Close()
end

function XUiTip:IsGetButtonBlocked()
    local isShieldBusiness = XMVCA.XBigWorldGamePlay:IsInGame() and XMVCA.XBigWorldFunction:GetShieldOfMainBusiness()
    local isUiBlocked = XMVCA:IsUiBlocked(XEnumConst.UiBlockType.ItemTipGet)
    return isUiBlocked or isShieldBusiness
end

function XUiTip:OnBtnGetClick()
    if not self:IsGetButtonBlocked() then
        XLuaUiManager.Open("UiSkip", self.TemplateId, function()
            self:Close()
        end, self.HideSkipBtn)
    end
end

function XUiTip:OnBtnOkClick()
    self:Close()
end

function XUiTip:OnBtnTcanchaungBlackClick()
    local hasConfig = XMVCA.XItem:CheckItemHasConfig(self.TemplateId)
    -- 判断配置表是否存在快捷购买数据
    if not hasConfig then
        XUiManager.TipMsg(CS.XTextManager.GetText("ShopNoGoodsDesc"), XUiManager.UiTipType.Tip)
    else
        XMVCA.XItem:SelectBuyAssetType(self.TemplateId, nil, nil, self.LackNum)
    end
end

function XUiTip:OnBtnActionClick()
    local signBoardActionId = XFubenCharacterTowerConfigs.GetSignBoardActionIdById(self.TemplateId)
    if XTool.IsNumberValid(signBoardActionId) then
        XLuaUiManager.Open("UiCharacterTowerPhotograph", signBoardActionId)
    end
end

function XUiTip:SetUiActive(ui, active)
    if not ui or not ui.gameObject then
        return
    end

    if ui.gameObject.activeSelf == active then
        return
    end

    ui.gameObject:SetActive(active)
end

function XUiTip:ResetUi()
    self:SetUiActive(self.TxtCount, false)
    self:SetUiActive(self.TxtName, false)
    self:SetUiActive(self.ImgQuality, false)
    self:SetUiActive(self.TxtWorldDesc, false)
    self:SetUiActive(self.TxtDescription, false)
    self:SetUiActive(self.BtnGet, false)
    self:SetUiActive(self.CountTitle, false)
    self:SetUiActive(self.BtnAction, false)
    -- 头像组件对称收起(Refresh 内走组件时 Open, ResetUi 收; 覆盖重复刷新/换数据场景防残留)
    if self._PlayerHead then
        self._PlayerHead:Close()
    else
        self:SetUiActive(self.HeadV2P0, false)
    end
end

-- data 可以是 XItemData / XEquipData / XCharacterData / XFashionData
function XUiTip:Refresh(data)
    self.Data = data
    if not data then
        XLog.Error("XUiTip:Refresh错误: 参数data不能为空")
        return
    end

    self:ResetUi()
    --UI数据
    local tipNotShowCount = false --不显示道具数量
    local tipShowBlackBg = false  --显示黑色背景(针对纯白色道具Icon)
    if type(data) == "number" then
        self.TemplateId = data
    else
        if data.IsTempItemData then
            self:SetTempData(data)
            return
        end
        self.TemplateId = data.TemplateId and data.TemplateId or data.Id
        tipNotShowCount = data.TipNotShowCount or false
        tipShowBlackBg = data.TipShowBlackBg or false
    end

    if
        self.TemplateId == XDataCenter.ItemManager.ItemId.AndroidHongKa or
        self.TemplateId == XDataCenter.ItemManager.ItemId.IosHongKa
    then
        self.TemplateId = XDataCenter.ItemManager.ItemId.HongKa
    end

    local goodsShowParams = XGoodsCommonManager.GetGoodsShowParamsByTemplateId(self.TemplateId)

    --- 表情包和聊天框不显示数量
    if goodsShowParams.RewardType == XRewardManager.XRewardType.ChatEmoji
        or goodsShowParams.RewardType == XRewardManager.XRewardType.ChatBoard then
        tipNotShowCount = true
    end
    -- 获取途径按钮

    local skipIdParams = XGoodsCommonManager.GetGoodsSkipIdParams(self.TemplateId)
    if skipIdParams and #skipIdParams > 0 and not self:IsGetButtonBlocked() then
        self:SetUiActive(self.BtnGet, true)
    end

    -- 快捷兑换按钮
    if XDataCenter.ItemManager.IsFastTrading(self.TemplateId) and
        XDataCenter.ItemManager.JudjeCanFastTrading(self.RootUiName)
    then
        self:SetUiActive(self.BtnTcanchaungBlack, true)
    end

    -- 名称
    if self.TxtName and goodsShowParams.Name then
        self.TxtName.text = goodsShowParams.Name
        self:SetUiActive(self.TxtName, true)
    end

    -- 数量
    if self.TxtCount then
        if tipNotShowCount then
            self:SetUiActive(self.TxtCount, false)
            self:SetUiActive(self.CountTitle, false)
        else
            local count = nil
            if self.ShowNum then
                count = self.ShowNum
            elseif XMVCA.XItem:CheckItemHasGroupConfig(self.TemplateId) then
                count = XMVCA.XItem:GetGroupSubItemCount(self.TemplateId)
            else
                count = XGoodsCommonManager.GetGoodsCurrentCount(self.TemplateId)
            end
            self.TxtCount.text = count or 0
            self:SetUiActive(self.TxtCount, true)
            self:SetUiActive(self.CountTitle, true)
        end
    end

    -- 图标
    -- 头像/头像框奖励接通用头像组件(HeadV2P0 为 UiTip prefab 按需摆放的头像预制节点): 组件内部出静态图/特效/spine
    -- 走组件则旧图标/旧特效路径让位(表现收敛在头像预制内部); prefab 无该引用时沿用旧路径, 行为不变
    local headPortraitCfg = XHeadPortraitConfigs.GetHeadPortraitsCfg()[goodsShowParams.TemplateId]
    local headPortraitType = headPortraitCfg and headPortraitCfg.Type
    local isHeadFrameReward = headPortraitType == XHeadPortraitConfigs.HeadType.HeadFrame
    local isHeadPortraitByDisplay = not XTool.UObjIsNil(self.HeadV2P0)
        and goodsShowParams.RewardType == XRewardManager.XRewardType.HeadPortrait
        and (headPortraitType == XHeadPortraitConfigs.HeadType.HeadPortrait or isHeadFrameReward)

    if isHeadPortraitByDisplay then
        -- 头像与头像框共用同一张配置表, 按类型决定占组件的头像域还是头像框域(另一侧传 nil, 由组件清空)
        local headPortraitId, headFrameId
        if isHeadFrameReward then
            headFrameId = self.TemplateId
        else
            headPortraitId = self.TemplateId
        end
        -- 奖励场景无"本人头像"语义, isNotSelf 固定 true 强制动态(低配/战斗/空花园的默认限制不适用)
        self._PlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.HeadV2P0, self, self._PlayerHead, headPortraitId, headFrameId, true)
        -- Open 复活预制根节点(else 分支 Close 过则根已隐藏, RefreshShow 只切子节点), 幂等
        self._PlayerHead:Open()
        self:SetUiActive(self.RImgIcon, false)
        self:SetUiActive(self.HeadIconEffect, false)
        self:SetUiActive(self.HeadFrameEffect, false)
    else
        -- 换数据/重复刷新时对称收起组件, 防上次头像内容残留; 组件未创建时收预制根节点(兜底 prefab 默认激活态)
        if self._PlayerHead then
            self._PlayerHead:Close()
        else
            self:SetUiActive(self.HeadV2P0, false)
        end
    end

    if self.RImgIcon and self.RImgIcon:Exist() then
        local icon = goodsShowParams.Icon

        if goodsShowParams.BigIcon then
            icon = goodsShowParams.BigIcon
        end

        if not isHeadPortraitByDisplay and icon and #icon > 0 then
            self.RImgIcon:SetRawImage(icon)
            self:SetUiActive(self.RImgIcon, true)
        end

        if self.ImgBlackBg then
            self.ImgBlackBg.gameObject:SetActiveEx(tipShowBlackBg or false)
        end
    end

    -- 特效
    if self.HeadIconEffect and not isHeadPortraitByDisplay then
        local effect = goodsShowParams.Effect
        if effect and headPortraitType == XHeadPortraitConfigs.HeadType.HeadPortrait then
            self.HeadIconEffect.gameObject:LoadPrefab(effect)
            self.HeadIconEffect.gameObject:SetActiveEx(true)
            self.HeadIconEffect:Init()
        else
            self.HeadIconEffect.gameObject:SetActiveEx(false)
        end
    end

    if self.HeadFrameEffect and not isHeadPortraitByDisplay then
        local effect = goodsShowParams.Effect
        if effect and isHeadFrameReward then
            self.HeadFrameEffect.gameObject:LoadPrefab(effect)
            self.HeadFrameEffect.gameObject:SetActiveEx(true)
            self.HeadFrameEffect:Init()
        else
            self.HeadFrameEffect.gameObject:SetActiveEx(false)
        end
    end

    -- 品质底图
    self:RefreshQualityIcon(goodsShowParams.Quality, goodsShowParams.QualityIcon)

    -- 世界观描述
    if self.TxtWorldDesc then
        local worldDesc = XGoodsCommonManager.GetGoodsWorldDesc(self.TemplateId)

        ---黑岩超难关藏品特殊处理
        if self.TemplateId == XEnumConst.SpecialHandling.DEADCollectiblesId then
            worldDesc = XUiHelper.ReplaceUnicodeSpace(worldDesc)
        end

        if worldDesc and #worldDesc then
            self.TxtWorldDesc.text = XUiHelper.ReplaceTextNewLine(worldDesc)
            self:SetUiActive(self.TxtWorldDesc, true)
        end
    end

    -- 描述
    if self.TxtDescription then
        local desc = XGoodsCommonManager.GetGoodsDescription(self.TemplateId)
        if desc and #desc > 0 then
            self.TxtDescription.text = desc
            self:SetUiActive(self.TxtDescription, true)
        end
    end

    -- 动作
    if self.BtnAction then
        local signBoardActionId = XFubenCharacterTowerConfigs.GetSignBoardActionIdById(self.TemplateId)
        self:SetUiActive(self.BtnAction, XTool.IsNumberValid(signBoardActionId))
    end

    --DIY套装
    if self.PanelSuit then
        local isSuit = XMVCA.XBigWorldCommanderDIY:CheckTemplateIsSuit(self.TemplateId)
        self.PanelSuit.gameObject:SetActiveEx(isSuit)
    end

    self:RefreshLabel(self.TemplateId)

    if XTool.DebugIsShowItemIdOnUi() then
        if self.StrTitle == nil then
            self.StrTitle = self.TxtTitle.text
        end
        local id
        if type(self.Data) == "number" then
            id = self.Data
        else
            id = self.Data.TemplateId or self.Data.Id or "??"
        end
        local extra = ""
        local combineCfg = XMVCA.XItem:GetItemCombineById(self.TemplateId)
        if combineCfg then
            local groupCfgs = XMVCA.XItem:GetItemCombinesByGroupId(combineCfg.GroupId)
            local parts = {}
            for _, cfg in ipairs(groupCfgs) do
                local cnt = XDataCenter.ItemManager.GetItemRawCount(cfg.ItemId)
                table.insert(parts, string.format("%s*%s", cfg.ItemId, cnt))
            end
            if #parts > 0 then
                extra = string.format("(GroupId:%s %s)", combineCfg.GroupId, table.concat(parts, "  "))
            end
            self.TxtTitle.text = self.StrTitle .. extra
        else
            self.TxtTitle.text = self.StrTitle .. string.format("(Id:%s)", id)
        end


        self.TxtTitle.transform:SetSizeWithCurrentAnchors(CS.UnityEngine.RectTransform.Axis.Horizontal, 800)
    end
end

---@param quality number
---@param qualityIcon string
function XUiTip:RefreshQualityIcon(quality, qualityIcon)
    if self.ImgQuality and quality then
        XUiHelper.SetQualityIcon(self, self.ImgQuality, quality)
        self:SetUiActive(self.ImgQuality, true)
    end
end

--===============
--显示临时道具(非背包道具或者需要改数据的道具)
--===============
function XUiTip:SetTempData(data)
    -- 名称
    if self.TxtName and data.Name then
        self.TxtName.text = data.Name
        self:SetUiActive(self.TxtName, true)
    end
    -- 数量
    if self.TxtCount and data.Count then
        -- data.Count 可能会与 XUiGridCommon 冲突
        self.TxtCount.text = data.OwnCount or data.Count
        self:SetUiActive(self.TxtCount, true)
        self:SetUiActive(self.CountTitle, true)
    end
    -- 图标
    if self.RImgIcon and self.RImgIcon:Exist() and data.Icon then
        self.RImgIcon:SetRawImage(data.Icon)
        self:SetUiActive(self.RImgIcon, true)
    end
    -- 品质底图
    self:RefreshQualityIcon(data.Quality, data.QualityIcon)
    -- 世界观描述
    if self.TxtWorldDesc and data.WorldDesc then
        self.TxtWorldDesc.text = data.WorldDesc
        self:SetUiActive(self.TxtWorldDesc, true)
    end
    -- 描述
    if self.TxtDescription and data.Description then
        self.TxtDescription.text = data.Description
        self:SetUiActive(self.TxtDescription, true)
    end

    -- 获取途径按钮
    local skipIdParams = data.TemplateId and XGoodsCommonManager.GetGoodsSkipIdParams(data.TemplateId)
    if skipIdParams and #skipIdParams > 0 and not self:IsGetButtonBlocked() then
        self.TemplateId = data.TemplateId
        self:SetUiActive(self.BtnGet, true)
    end
    self:RefreshLabel(self.TemplateId)
end

function XUiTip:OnGetEvents()
    return {
        XEventId.EVENT_ITEM_FAST_TRADING
    }
end

function XUiTip:OnNotify(evt, ...)
    if evt == XEventId.EVENT_ITEM_FAST_TRADING then
        self:Refresh(self.Data)
        local arg = { ... }
        --购买后，调整缺少数量
        local lackNum = arg[1]
        if lackNum then
            self.LackNum = lackNum
        end
    end
end

function XUiTip:RefreshLabel(templateId)
    self.Txtcall.gameObject:SetActiveEx(false)
    if self.GoodsLabel then
        self.GoodsLabel:Close()
    end
    if not XTool.IsNumberValid(templateId) then
        return
    end
    if not XUiConfigs.CheckHasLabel(templateId) then
        return
    end
    if not self.GoodsLabel then
        local trans = (self.RImgIcon and self.RImgIcon:Exist()) and self.RImgIcon.transform or nil
        if not trans then
            return
        end
        self.GoodsLabel = XUiHelper.CreateGoodsLabel(templateId, trans, self.PanelPet)
    end
    self.GoodsLabel:Refresh(templateId, self.PanelPet ~= nil)
    self.Txtcall.text = XUiConfigs.GetLabelDescription(templateId)
    self.Txtcall.gameObject:SetActiveEx(true)
end

return XUiTip
