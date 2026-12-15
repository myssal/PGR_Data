---@class XHeadPortraitAgency : XAgency
---@field private _Model XHeadPortraitModel
local XHeadPortraitAgency = XClass(XAgency, "XHeadPortraitAgency", true)
--部分类require
XClassPartialRequire("XModule/XHeadPortrait/XHeadPortraitConfigAgency", "XHeadPortraitAgency")

function XHeadPortraitAgency:OnInit()
    --初始化一些变量
    self:InitConfig()

    ---@type XHeadPortraitNetworkAgency
    self.NetworkAgency = self:AddSubAgency(require("XModule/XHeadPortrait/SubModule/Network/XHeadPortraitNetworkAgency"))
end

function XHeadPortraitAgency:InitRpc()
    --实现服务器事件注册
    --XRpc.XXX or self:AddRpc
end

function XHeadPortraitAgency:InitEvent()
    --实现跨Agency事件注册
    --self:AddAgencyEvent()
end

--- 判断当前状态下是否开启动态骨骼头像显示的总入口(只针对玩家自己的头像）
function XHeadPortraitAgency:GetIsEnableSelfSpineHeadShow()
    -- 低性能设备始终不开启
    if XHardwareManager.GetIsLowMemoryDevice() then
        return false
    end
    
    -- 具体环境分流
    if CS.XBigWorldHelper.IsInsideSkyGarden() then
        return self:GetSkyGardenDynamicEnableLocal()
    elseif XFightUtil.IsFighting() then
        return self:GetMainlineBattleDynamicEnableLocal()
    else
        return true
    end
end

function XHeadPortraitAgency:GetIsCharacterRewardReceived(characterId)
    return self._Model:GetIsCharacterRewardReceived(characterId)
end

--- 玩家进化头像奖励是否可领取：仅配置了进化头像奖励的角色可达；品质达 SSS+ 且未领取
---@param characterId number
---@return boolean
function XHeadPortraitAgency:GetIsCharacterCanReceiveReward(characterId)
    local character = XMVCA.XCharacter:GetCharacter(characterId)

    if character == nil then
        return false
    end

    -- 无进化头像奖励配置的角色不可领取：排除初始非S机体、独域机体、联动机体等不适用角色
    local evolutionConfig = self:GetTableEvolutionHeadPortraitLinkById(characterId, true)
    if not (evolutionConfig and XTool.IsNumberValidEx(evolutionConfig.HeadPortraitId)) then
        return false
    end

    local quality = character.Quality or 0
    local isUnlocked =  quality >= XEnumConst.CHARACTER.MAX_QUALITY
    local isReceived = XMVCA.XHeadPortrait:GetIsCharacterRewardReceived(characterId)
    local isClaimable = isUnlocked and not isReceived
    
    return isClaimable
end

function XHeadPortraitAgency:GetIsConsumedEffect(characterId)
    return self._Model:GetIsConsumedEffect(characterId)
end

function XHeadPortraitAgency:AddReceivedRewardCharacterId(characterId)
    self._Model:AddReceivedRewardCharacterId(characterId)
end

function XHeadPortraitAgency:AddConsumedEffectCharacterId(characterId)
    self._Model:AddConsumedEffectCharacterId(characterId)
end

--- 指定类型(头像/头像框)按动态/静态分类分别统计未查看的新获得项, 一趟遍历同时产出两组结果
---@param headType number XHeadPortraitConfigs.HeadType
---@return boolean hasNewStatic 静态分类是否还有未查看的新获得项
---@return boolean hasNewDynamic 动态分类是否还有未查看的新获得项
function XHeadPortraitAgency:CheckIsNewHeadPortraitByDynamic(headType)
    local hasNewStatic = false
    local hasNewDynamic = false
    local headConfigList = XDataCenter.HeadPortraitManager.GetUnlockedHeadPortraitIds(headType)
    for _, headConfig in pairs(headConfigList) do
        if XDataCenter.HeadPortraitManager.CheckIsNewHeadPortraitById(headConfig.Id) then
            if self:CheckHeadPortraitIsDynamic(headConfig.Id) then
                hasNewDynamic = true
            else
                hasNewStatic = true
            end

            -- 两组都已命中, 无需继续遍历
            if hasNewStatic and hasNewDynamic then
                break
            end
        end
    end

    return hasNewStatic, hasNewDynamic
end

--region LocalSave

--- 获取主线战斗是否开启动态头像的缓存，默认关闭
function XHeadPortraitAgency:GetMainlineBattleDynamicEnableLocal()
    return self._Model:GetMainlineBattleDynamicEnableLocal()
end

--- 获取空花是否开启动态头像的缓存，默认开启
function XHeadPortraitAgency:GetSkyGardenDynamicEnableLocal()
    return self._Model:GetSkyGardenDynamicEnableLocal()
end

function XHeadPortraitAgency:SetMainlineBattleDynamicEnableLocal(enable)
    self._Model:SetMainlineBattleDynamicEnableLocal(enable)
end

function XHeadPortraitAgency:SetSkyGardenDynamicEnableLocal(enable)
    self._Model:SetSkyGardenDynamicEnableLocal(enable)
end

--endregion

return XHeadPortraitAgency
