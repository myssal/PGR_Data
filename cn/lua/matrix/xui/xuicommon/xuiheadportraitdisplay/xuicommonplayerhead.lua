--- 通用玩家头像类
--- 非 XUiNode 普通类: 潜在接入方含无 RootUi 的普通类(如奖励格 XUiGridCommon), 无法保证父节点可注册 XUiNode;
--- 且本类为叶子组件, 不覆写生命周期回调, 不消费级联/MVCA 等 XUiNode 能力, 无不可替代依赖;
--- 唯一需要保留的动画能力(PlayAnimation/GetTimelineTransform)按 XUiNode 同款接口自带实现
---@class XUiCommonPlayerHead
---@field ImgIcon UnityEngine.UI.RawImage 静态头像节点
---@field PortraitEffectRoot UnityEngine.RectTransform 静态头像特效挂点
---@field ImgIconFrame UnityEngine.UI.RawImage 静态头像框节点
---@field FrameEffectRoot UnityEngine.RectTransform 静态头像框特效挂点
---@field SpineMainRoot UnityEngine.RectTransform 动态头像主挂点
---@field SpineFrontRoot UnityEngine.RectTransform 动态头像前景挂点
---@field SpineFrameRoot UnityEngine.RectTransform 动态头像框挂点
local XUiCommonPlayerHead = XClass(nil, "XUiCommonPlayerHead")

local XUiHeadPortraitDisplayHelper = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiHeadPortraitDisplayHelper")

---@param ui UnityEngine.Component 头像预制节点引用
---@param parent XLuaUi|XUiNode|nil XUiNode 时代 (ui, parent) 签名兼容保留, 转普通类后不再消费
function XUiCommonPlayerHead:Ctor(ui, parent)
    XTool.InitUiObjectByUi(self, ui)

    -- 原 OnStart 的 handler 注册收口到构造期: 规避 XUiNode 版"节点未激活构造时 OnStart 不跑, RefreshShow 拿 nil handler"的时序坑
    self._OnHeadPortraitStaticSetHandler = handler(self, self.OnHeadPortraitStaticSet)
    self._OnHeadPortraitDynamicSetHandler = handler(self, self.OnHeadPortraitDynamicSet)

    self._OnHeadFrameStaticSetHandler = handler(self, self.OnHeadFrameStaticSet)
    self._OnHeadFrameDynamicSetHandler = handler(self, self.OnHeadFrameDynamicSet)
end

--- 显示节点(幂等): 转普通类后自实现, 仅切显隐, 本类无生命周期回调, 不需要 XUiNode 状态机语义
function XUiCommonPlayerHead:Open()
    self.GameObject:SetActiveEx(true)
end

--- 隐藏节点(幂等)
function XUiCommonPlayerHead:Close()
    self.GameObject:SetActiveEx(false)
end

--- 播放节点下 Animation/<animeName> 的 TimeLine 动画, 接口与 XUiNode:PlayAnimation 一致; 具体动画名由外部传入
---@param animeName string Animation 下的动画节点名
---@param finCb function|nil 播放结束回调
---@param beginCb function|nil 开始播放回调
---@param wrapMode UnityEngine.Playables.DirectorWrapMode|nil
function XUiCommonPlayerHead:PlayAnimation(animeName, finCb, beginCb, wrapMode)
    local animTrans = self:GetTimelineTransform(animeName)
    if not animTrans or not animTrans.gameObject.activeInHierarchy then
        return
    end

    if beginCb then
        beginCb()
    end

    animTrans:PlayTimelineAnimation(finCb, nil, wrapMode or CS.UnityEngine.Playables.DirectorWrapMode.Hold)
end

---@param animeName string Animation 下的动画节点名
---@return UnityEngine.Transform|nil
function XUiCommonPlayerHead:GetTimelineTransform(animeName)
    if XTool.UObjIsNil(self.Transform) then
        return nil
    end

    local animRoot = self.Transform:Find("Animation")
    if XTool.UObjIsNil(animRoot) then
        return nil
    end

    local animTrans = animRoot:FindTransform(animeName)
    if XTool.UObjIsNil(animTrans) or not animTrans.gameObject.activeInHierarchy then
        return nil
    end

    return animTrans
end

--- 默认的刷新入口, 基于通用头像配置
function XUiCommonPlayerHead:RefreshShow(headPortraitId, headFrameId, isNotSelf, forceStatic, hideFrontSpine)
    -- 低配设备 GetIsEnableSelfSpineHeadShow 裸 return(nil), false or nil 会漏成 nil 再落到 Helper 的默认 true, 这里归一成 boolean
    local isDynamic = isNotSelf or XMVCA.XHeadPortrait:GetIsEnableSelfSpineHeadShow() == true

    if forceStatic then
        isDynamic = false
    end
    
    self._IsHideFrontSpine = hideFrontSpine

    XUiHeadPortraitDisplayHelper.SetPlayerHeadOrFrame(headPortraitId, self._OnHeadPortraitStaticSetHandler, self._OnHeadPortraitDynamicSetHandler, isDynamic)

    XUiHeadPortraitDisplayHelper.SetPlayerHeadOrFrame(headFrameId, self._OnHeadFrameStaticSetHandler, self._OnHeadFrameDynamicSetHandler, isDynamic)
end

--- 引用重定向(预制节点名与约定不一致时, 由接入端传入实际引用重定向)
---@param imgIcon UnityEngine.UI.RawImage 静态头像节点
---@param portraitEffectRoot UnityEngine.RectTransform 静态头像特效挂点
---@param imgIconFrame UnityEngine.UI.RawImage 静态头像框节点
---@param frameEffectRoot UnityEngine.RectTransform 静态头像框特效挂点
---@param spineMainRoot UnityEngine.RectTransform 动态头像主挂点
---@param spineFrontRoot UnityEngine.RectTransform 动态头像前景挂点
---@param spineFrameRoot UnityEngine.RectTransform 动态头像框挂点
function XUiCommonPlayerHead:RedirectUiObject(imgIcon, portraitEffectRoot, imgIconFrame, frameEffectRoot, spineMainRoot, spineFrontRoot, spineFrameRoot)
    self.ImgIcon = imgIcon
    self.PortraitEffectRoot = portraitEffectRoot
    self.ImgIconFrame = imgIconFrame
    self.FrameEffectRoot = frameEffectRoot
    self.SpineMainRoot = spineMainRoot
    self.SpineFrontRoot = spineFrontRoot
    self.SpineFrameRoot = spineFrameRoot
end

--region 头像

function XUiCommonPlayerHead:OnHeadPortraitStaticSet(imgPath, effectPath)
    if not XTool.UObjIsNil(self.ImgIcon) then
        if not string.IsNilOrEmpty(imgPath) then
            self.ImgIcon.gameObject:SetActiveEx(true)
            self.ImgIcon:SetRawImage(imgPath)
        else
            self.ImgIcon.gameObject:SetActiveEx(false)
        end
    end

    if not XTool.UObjIsNil(self.PortraitEffectRoot) then
        if not string.IsNilOrEmpty(effectPath) then
            self.PortraitEffectRoot.gameObject:SetActiveEx(true)
            self.PortraitEffectRoot:LoadPrefab(effectPath)
        else
            self.PortraitEffectRoot.gameObject:SetActiveEx(false)
        end
    end
end

function XUiCommonPlayerHead:OnHeadPortraitDynamicSet(spineAsset, frontSpineAsset)
    if not XTool.UObjIsNil(self.SpineMainRoot) then
        if not string.IsNilOrEmpty(spineAsset) then
            self.SpineMainRoot.gameObject:SetActiveEx(true)
            self.SpineMainRoot:LoadPrefab(spineAsset)
        else
            self.SpineMainRoot.gameObject:SetActiveEx(false)
        end
    end

    if not XTool.UObjIsNil(self.SpineFrontRoot) then
        if not string.IsNilOrEmpty(frontSpineAsset) and not self._IsHideFrontSpine then
            self.SpineFrontRoot.gameObject:SetActiveEx(true)
            self.SpineFrontRoot:LoadPrefab(frontSpineAsset)
        else
            self.SpineFrontRoot.gameObject:SetActiveEx(false)
        end
    end
end

--endregion

--region 头像框

function XUiCommonPlayerHead:OnHeadFrameStaticSet(imgPath, effectPath)
    if not XTool.UObjIsNil(self.ImgIconFrame) then
        if not string.IsNilOrEmpty(imgPath) then
            self.ImgIconFrame.gameObject:SetActiveEx(true)
            self.ImgIconFrame:SetRawImage(imgPath)
        else
            self.ImgIconFrame.gameObject:SetActiveEx(false)
        end
    end

    if not XTool.UObjIsNil(self.FrameEffectRoot) then
        if not string.IsNilOrEmpty(effectPath) then
            self.FrameEffectRoot.gameObject:SetActiveEx(true)
            self.FrameEffectRoot:LoadPrefab(effectPath)
        else
            self.FrameEffectRoot.gameObject:SetActiveEx(false)
        end
    end
end

--- 框仅有主要骨骼动效
function XUiCommonPlayerHead:OnHeadFrameDynamicSet(spineAsset)
    if not XTool.UObjIsNil(self.SpineFrameRoot) then
        if not string.IsNilOrEmpty(spineAsset) then
            self.SpineFrameRoot.gameObject:SetActiveEx(true)
            self.SpineFrameRoot:LoadPrefab(spineAsset)
        else
            self.SpineFrameRoot.gameObject:SetActiveEx(false)
        end
    end
end

--endregion

return XUiCommonPlayerHead