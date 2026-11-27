---
---@class XUiHeadPortraitDisplayHelper
local XUiHeadPortraitDisplayHelper = XClass(nil, 'XUiHeadPortraitDisplayHelper')



local RoleHeadStyle2GetIcon = {
    [XFashionConfigs.RoleHeadStyle.Small] = function(characterId, isNotSelf, headFashionId, headFashionType) return XMVCA.XCharacter:GetCharSmallHeadIcon(characterId, isNotSelf, headFashionId, headFashionType) end,
    [XFashionConfigs.RoleHeadStyle.Big] = function(characterId, isNotSelf, headFashionId, headFashionType) return XMVCA.XCharacter:GetCharBigHeadIcon(characterId, isNotSelf, headFashionId, headFashionType) end,
    [XFashionConfigs.RoleHeadStyle.Roundness] = function(characterId, isNotSelf, headFashionId, headFashionType) return XMVCA.XCharacter:GetCharRoundnessHeadIcon(characterId) end,
    [XFashionConfigs.RoleHeadStyle.BigRoundness] = function(characterId, isNotSelf, headFashionId, headFashionType) return XMVCA.XCharacter:GetCharBigRoundnessHeadIcon(characterId) end,
}

--- 基础接口，设置图片，如果图片不存在，隐藏节点
function XUiHeadPortraitDisplayHelper.ApplyImage(rootNode, rawImgNode, iconPath)
    if not rootNode or not rawImgNode then
        return false
    end

    if not string.IsNilOrEmpty(iconPath) then
        rootNode.gameObject:SetActiveEx(true)
        rawImgNode:SetRawImage(iconPath)
        
        return true
    else
        rawImgNode:SetRawImage("")
        rootNode.gameObject:SetActiveEx(false)
        
        return false
    end
end

--- 基础接口，加载动效，如果动效资源不存在，隐藏节点
function XUiHeadPortraitDisplayHelper.ApplyVFX(rootNode, loadRoot, assetPath)
    if not rootNode or not loadRoot then
        return false
    end

    if not string.IsNilOrEmpty(assetPath) then
        rootNode.gameObject:SetActiveEx(true)
        loadRoot:LoadPrefab(assetPath)

        return true
    else
        rootNode.gameObject:SetActiveEx(false)
        return false
    end
end

--region 玩家头像

--- 通用接口：头像框和头像是共用配置的，区别在于设置到不同的Ui节点上
---@param headPortraitId number HeadPortrait.stab表的Id
---@param onStaticSetCb fun(imgPath: string, effectPath: string) 设置静态图片的回调，参数是图片路径、特效资源路径
---@param onDynamicSetCb fun(mainSpinePath: string, frontSpinePath: string) 设置动态资源的回调，参数分别是骨骼动画、骨骼动画前景
---@param enableDynamic boolean 是否允许显示动态，不传默认允许
function XUiHeadPortraitDisplayHelper.SetPlayerHeadOrFrame(headPortraitId, onStaticSetCb, onDynamicSetCb, enableDynamic)
    ---@type XTableHeadPortrait
    local headPortraitCfg = XPlayerManager.GetHeadPortraitInfoById(headPortraitId)

    if headPortraitCfg == nil then
        -- 回调必达：配置无效时传空路径清空显示，避免残留上次内容（沿用旧版配置无效隐藏节点的语义）
        if onStaticSetCb then
            onStaticSetCb('', '')
        end
        if onDynamicSetCb then
            onDynamicSetCb('', '')
        end
        return
    end

    -- 默认开启动态
    if enableDynamic == nil then
        enableDynamic = true
    end
    
    local hasMainSpine = not string.IsNilOrEmpty(headPortraitCfg.SpineAssets) and enableDynamic

    -- 处理静态部分
    if onStaticSetCb then
        local staticImg = headPortraitCfg.ImgSrc

        -- 主骨骼动画和静态图片是互斥关系，只能显示其中一个，其他的都是周边点缀不互斥
        if hasMainSpine then
            staticImg = ''
        end
        
        onStaticSetCb(staticImg, headPortraitCfg.Effect)
    end
    
    -- 处理动态部分（回调必达：关动态时传空路径通知接入端隐藏残留的动态节点，与静态侧契约对称）
    if onDynamicSetCb then
        if enableDynamic then
            onDynamicSetCb(headPortraitCfg.SpineAssets, headPortraitCfg.SpineAssetsUp)
        else
            onDynamicSetCb('', '')
        end
    end
end

--endregion

--region 角色头像

--- 设置角色头像（动静态统一入口：配了动态列走动态，否则自动降级静态图）
---@param characterId number Character.stab表的Id
---@param style number 样式枚举 XUiHeadPortraitDisplayHelper.RoleHeadStyle
---@param isNotSelf boolean 是否不是自机
---@param headFashionId number 显式指定涂装Id
---@param headFashionType number 显式指定涂装类型 XFashionConfigs.HeadPortraitType
---@param onStaticSetCb fun(imgPath: string) 设置静态图片的回调，参数是图片路径
---@param onDynamicSetCb fun(mainSpinePath: string) 设置动态资源的回调，参数分别是骨骼动画、骨骼动画前景
---@param enableDynamic boolean 是否允许显示动态，不传默认允许
function XUiHeadPortraitDisplayHelper.SetRoleHeadCommon(characterId, style, isNotSelf, headFashionId, headFashionType, onStaticSetCb, onDynamicSetCb, enableDynamic)

    if not XTool.IsNumberValidEx(characterId) then
        XLog.Error("传入的角色Id无效: " .. tostring(characterId))

        -- 回调必达：Id无效时传空路径清空显示，避免残留上次内容
        if onStaticSetCb then
            onStaticSetCb('')
        end
        if onDynamicSetCb then
            onDynamicSetCb('')
        end
        return
    end

    style = style or XFashionConfigs.RoleHeadStyle.Small

    local getter = RoleHeadStyle2GetIcon[style]

    if not getter then
        XLog.Error("无效的样式类型: " .. tostring(style))

        if onStaticSetCb then
            onStaticSetCb('')
        end
        if onDynamicSetCb then
            onDynamicSetCb('')
        end
        return
    end

    -- 默认开启动态
    if enableDynamic == nil then
        enableDynamic = true
    end

    -- 未显式指定(fashionId, type)时取角色当前佩戴
    local dynamicInfo
    if XTool.IsNumberValid(headFashionId) and headFashionType then
        dynamicInfo = XDataCenter.FashionManager.GetFashionHeadDynamicInfo(headFashionId, headFashionType)
    else
        dynamicInfo = XMVCA.XCharacter:GetCharHeadDynamicInfo(characterId, isNotSelf)
    end
    
    local hasDynamicInfo = dynamicInfo and dynamicInfo.IsDynamic
    local hasMainSpine = hasDynamicInfo and not string.IsNilOrEmpty(dynamicInfo.MainSpineSrc)

    if onDynamicSetCb then
        if enableDynamic and hasDynamicInfo then
            onDynamicSetCb(dynamicInfo.MainSpineSrc)
        else
            -- 回调必达：未配动态列或动态被关时传空路径，通知接入端隐藏残留的动态节点
            onDynamicSetCb('')
        end
    end

    
    -- 动态未配置或被关闭：降级静态图（静态图保持style维度）
    local icon = getter(characterId, isNotSelf, headFashionId, headFashionType)

    if hasMainSpine and enableDynamic then
        icon = ''
    end

    if onStaticSetCb then
        onStaticSetCb(icon)
    end
end

--endregion

return XUiHeadPortraitDisplayHelper