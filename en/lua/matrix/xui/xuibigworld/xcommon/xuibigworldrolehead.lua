--- 空花(DLC)角色头像
--- 在原通用流程之前先尝试 DLC 头像, 命中即静态直出; 未命中回落通用管线
--- (动静态判定/互斥/挂载/幂等仍由共用层 XUiCommonRoleHead + XUiHeadPortraitDisplayHelper 承担)
--- 与通用管线的两处差异:
---   1. DLC 层优先: 空花专属时装表 BigWorldFashion.SquareHeadImage 的方图, 指挥官特判(即使为空也不回退)
---   2. 二元组来源: 空花的"当前佩戴头像"存在空花侧(XBigWorldCharacterAgency:GetHeadInfo), 与主游戏角色存档不同源
---@class XUiBigWorldRoleHead : XUiCommonRoleHead
local XUiCommonRoleHead = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiCommonRoleHead")

local XUiBigWorldRoleHead = XClass(XUiCommonRoleHead, "XUiBigWorldRoleHead")

---@param characterId number 角色Id
---@param style number|nil 样式枚举(空花只有方形图, 传 nil 用默认值即可, 静态图由 DLC 层或空花二元组决定)
---@param isNotSelf boolean 是否不是自机
---@param headFashionId number|nil 显式指定涂装Id(不传取空花存档)
---@param headFashionType number|nil 显式指定头像类型(不传取空花存档)
function XUiBigWorldRoleHead:RefreshShow(characterId, style, isNotSelf, headFashionId, headFashionType)
    --- 角色Id必须存在
    if not XTool.IsNumberValidEx(characterId) then
        XLog.Error("无效的角色id:" .. tostring(characterId))
        return
    end

    --- 指挥官特殊处理
    if XMVCA.XBigWorldCharacter:IsCommandant(characterId) then
        local dlcIcon = XMVCA.XBigWorldCharacter:GetSquareHeadIcon(characterId)

        self:OnDynamicSet('')
        self:OnStaticSet(dlcIcon)
        return
    end
    
    -- 有完整限定走默认逻辑
    if headFashionId and headFashionType then
        XUiCommonRoleHead.RefreshShow(self, characterId, style, isNotSelf, headFashionId, headFashionType)
    else
        -- 否则走dlc流程
        
        -- 二元组缺省时取空花自己的头像存档(基类默认读主游戏角色存档, 与空花不同源)
        if not XTool.IsNumberValid(headFashionId) or not headFashionType then
            local headInfo = XMVCA.XBigWorldCharacter:GetHeadInfo(characterId)
            if headInfo then
                headFashionId = headInfo.HeadFashionId
                headFashionType = headInfo.HeadFashionType

                XUiCommonRoleHead.RefreshShow(self, characterId, style, isNotSelf, headFashionId, headFashionType)
                
                return
            end

            local dlcIcon = XMVCA.XBigWorldCharacter:GetSquareHeadIcon(characterId)
            -- 与 XBigWorldCharacterAgency:GetSquareHeadIcon 同口径: 指挥官只认 DLC 方图, 即使为空也不回退
            if not string.IsNilOrEmpty(dlcIcon) or XMVCA.XBigWorldCharacter:IsCommandant(characterId) then
                -- DLC 层没有动态资源(空花时装表无 spine 列), 清掉动态挂点的上次残留
                self:OnDynamicSet('')
                self:OnStaticSet(dlcIcon)
                return
            end
        end

        XUiCommonRoleHead.RefreshShow(self, characterId, style, isNotSelf, headFashionId, headFashionType)

    end

end

return XUiBigWorldRoleHead
