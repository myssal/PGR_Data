---
--- 通用角色头像类
--- 非 XUiNode 普通类: 潜在接入方含无 RootUi 的普通类, 无法保证父节点可注册 XUiNode; 本类为叶子组件,
--- 不覆写生命周期回调, 不消费级联/MVCA/动画等 XUiNode 能力, 无不可替代依赖(玩家头像侧 XUiCommonPlayerHead 同因已转)
---@class XUiCommonRoleHead
---@field ImgIcon UnityEngine.UI.RawImage 静态头像节点
---@field SpineRoot UnityEngine.RectTransform 动态头像主挂点
local XUiCommonRoleHead = XClass(nil, "XUiCommonRoleHead")


local XUiHeadPortraitDisplayHelper = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiHeadPortraitDisplayHelper")

---@param ui UnityEngine.Component 头像预制节点引用
---@param parent XLuaUi|XUiNode|nil XUiNode 时代 (ui, parent) 签名兼容保留, 转普通类后不再消费
function XUiCommonRoleHead:Ctor(ui, parent)
    XTool.InitUiObjectByUi(self, ui)

    -- 原 OnStart 的 handler 注册收口到构造期: 规避 XUiNode 版"节点未激活构造时 OnStart 不跑, RefreshShow 拿 nil handler"的时序坑
    self._OnStaticSetHandler = handler(self, self.OnStaticSet)
    self._OnDynamicSetHandler = handler(self, self.OnDynamicSet)
end

--- 显示节点(幂等): 转普通类后自实现, 仅切显隐, 本类无生命周期回调, 不需要 XUiNode 状态机语义
function XUiCommonRoleHead:Open()
    self.GameObject:SetActiveEx(true)
end

--- 隐藏节点(幂等)
function XUiCommonRoleHead:Close()
    self.GameObject:SetActiveEx(false)
end

--- 默认的刷新入口: 节点取自自身UiObject引用, 未配动态列自动降级静态图
function XUiCommonRoleHead:RefreshShow(characterId, style, isNotSelf, headFashionId, headFashionType)
    -- 低配设备 GetIsEnableSelfSpineHeadShow 裸 return(nil), false or nil 会漏成 nil 再落到 Helper 的默认 true, 这里归一成 boolean
    local isDynamic = isNotSelf or XMVCA.XHeadPortrait:GetIsEnableSelfSpineHeadShow() == true

    XUiHeadPortraitDisplayHelper.SetRoleHeadCommon(characterId, style, isNotSelf, headFashionId, headFashionType, self._OnStaticSetHandler, self._OnDynamicSetHandler, isDynamic)
end

function XUiCommonRoleHead:OnStaticSet(img)
    if not XTool.UObjIsNil(self.ImgIcon) then
        if not string.IsNilOrEmpty(img) then
            self.ImgIcon.gameObject:SetActiveEx(true)
            self.ImgIcon:SetRawImage(img)
        else
            self.ImgIcon.gameObject:SetActiveEx(false)
        end
    end
end

function XUiCommonRoleHead:OnDynamicSet(spinePath)
    if not XTool.UObjIsNil(self.SpineRoot) then
        if not string.IsNilOrEmpty(spinePath) then
            self.SpineRoot.gameObject:SetActiveEx(true)
            self.SpineRoot:LoadPrefab(spinePath)
        else
            self.SpineRoot.gameObject:SetActiveEx(false)
        end
    end
end

return XUiCommonRoleHead
