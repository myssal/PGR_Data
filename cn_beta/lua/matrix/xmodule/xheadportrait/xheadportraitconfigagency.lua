---@type XHeadPortraitAgency 配置部分类
local XHeadPortraitAgency = XClassPartial("XHeadPortraitAgency")

local TableKey = {
    EvolutionHeadPortraitLink = { DirPath = XConfigUtil.DirectoryType.Share, Identifier = "CharacterId", ReadFunc = XConfigUtil.ReadType.Int },
}

function XHeadPortraitAgency:InitConfig()
    --初始化配置表
    self:InitConfigByTabKey("HeadPortrait", TableKey)
end

--region 原始数据获取

---@return XTableEvolutionHeadPortraitLink
function XHeadPortraitAgency:GetTableEvolutionHeadPortraitLinkById(characterId, notips)
    return self:GetConfigByTabKeyAndIdKey(TableKey.EvolutionHeadPortraitLink, characterId, notips)
end

--endregion

--- 判断是不是动态的，用于分类
function XHeadPortraitAgency:CheckHeadPortraitIsDynamic(id)
    ---@type XTableHeadPortrait
    local cfg = XHeadPortraitConfigs.GetHeadPortraitsCfgById(id)

    if not cfg then
        return false
    end

    return not string.IsNilOrEmpty(cfg.SpineAssets) or not string.IsNilOrEmpty(cfg.SpineAssetsUp) or not string.IsNilOrEmpty(cfg.Effect)
end

--- 是否为受【头像动态效果】开关控制的 Spine 动态头像(关闭后用静态图替换；Effect 特效不随该开关变化，故不计入)
function XHeadPortraitAgency:CheckHeadPortraitIsSpineDynamic(id)
    ---@type XTableHeadPortrait
    local cfg = XHeadPortraitConfigs.GetHeadPortraitsCfgById(id)

    if not cfg then
        return false
    end

    return not string.IsNilOrEmpty(cfg.SpineAssets) or not string.IsNilOrEmpty(cfg.SpineAssetsUp)
end

--- 角色进化动态头像是否解锁：对应角色品质达上限(SSS+)即自动解锁，无需领取
--- 与【玩家进化头像】的解锁条件分离：后者需在相关界面领取，记录在 Model:GetIsCharacterRewardReceived
function XHeadPortraitAgency:GetIsCharacterUnlockEvolutionDynamicHead(characterId)
    local character = XMVCA.XCharacter:GetCharacter(characterId)

    if not character then
        return false
    end

    return character.Quality >= XEnumConst.CHARACTER.MAX_QUALITY
end

return XHeadPortraitAgency
