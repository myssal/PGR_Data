---@class XHeadPortraitModel : XModelBase
local XHeadPortraitModel = XClass(XModelBase, "XHeadPortraitModel")

local ForeverSaveKey = "Forever"
local ForeverSaveVersion = 1

function XHeadPortraitModel:OnInit()
    -- 设置常量版本使得这个数据块始终保存
    self._SaveUtil:SetCustomVersionGetFunc(function() return ForeverSaveVersion  end, ForeverSaveKey)
end

function XHeadPortraitModel:ClearPrivate()

end

function XHeadPortraitModel:ResetAll()
    self.ReceivedCharacterIds = nil
    self.ConsumedEffectCharacterIds = nil
end

function XHeadPortraitModel:UpdateFullData(data)
    self.ReceivedCharacterIds = data.ReceivedCharacterIds
    self.ConsumedEffectCharacterIds = data.ConsumedEffectCharacterIds
end

function XHeadPortraitModel:GetIsCharacterRewardReceived(characterId)
    if not XTool.IsTableEmpty(self.ReceivedCharacterIds) then
        return table.contains(self.ReceivedCharacterIds, characterId)
    end
    
    return false
end

function XHeadPortraitModel:GetIsConsumedEffect(characterId)
    if not XTool.IsTableEmpty(self.ConsumedEffectCharacterIds) then
        return table.contains(self.ConsumedEffectCharacterIds, characterId)
    end

    return false
end

function XHeadPortraitModel:AddReceivedRewardCharacterId(characterId)
    if self.ReceivedCharacterIds == nil then
        self.ReceivedCharacterIds = { characterId }
    else
        if not self:GetIsCharacterRewardReceived(characterId) then
            table.insert(self.ReceivedCharacterIds, characterId)
        end
    end
end

function XHeadPortraitModel:AddConsumedEffectCharacterId(characterId)
    if self.ConsumedEffectCharacterIds == nil then
        self.ConsumedEffectCharacterIds = { characterId }
    else
        if not self:GetIsConsumedEffect(characterId) then
            table.insert(self.ConsumedEffectCharacterIds, characterId)
        end
    end
end

--region 动态骨骼本地开放缓存记录

local MainlineBattleDynamicEnableKey = "MainlineBattleDynamicEnable"
local SkyGardenDynamicEnableKey = "SkyGardenDynamicEnable"

--- 获取主线战斗是否开启动态头像的缓存，默认关闭
function XHeadPortraitModel:GetMainlineBattleDynamicEnableLocal()
    return self._SaveUtil:GetDataByBlockKey(ForeverSaveKey, MainlineBattleDynamicEnableKey) or false
end

--- 获取空花是否开启动态头像的缓存，默认开启
function XHeadPortraitModel:GetSkyGardenDynamicEnableLocal()
    local mark = self._SaveUtil:GetDataByBlockKey(ForeverSaveKey, SkyGardenDynamicEnableKey)

    if mark == nil then
        mark = true
    end
    
    return mark
end

function XHeadPortraitModel:SetMainlineBattleDynamicEnableLocal(enable)
    self._SaveUtil:SaveDataByBlockKey(ForeverSaveKey, MainlineBattleDynamicEnableKey, enable)
end

function XHeadPortraitModel:SetSkyGardenDynamicEnableLocal(enable)
    self._SaveUtil:SaveDataByBlockKey(ForeverSaveKey, SkyGardenDynamicEnableKey, enable)
end

--endregion

return XHeadPortraitModel
