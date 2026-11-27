---界面涂装新获得蓝点：存在已拥有且未查看（未在皮肤页点选过）的涂装
---用于主界面场景切换入口按钮与场景设置界面「界面」页签
local XRedPointConditionUiSkinNew = {}
local Events = nil

function XRedPointConditionUiSkinNew.Check()
    return XMVCA.XMainUiSkin:ExIsAnySkinNew()
end

function XRedPointConditionUiSkinNew.GetSubEvents()
    if Events then
        return Events
    end
    Events = {
        XRedPointEventElement.New(XEventId.EVENT_MAINUI_SKIN_NEW_CHANGE),
    }
    return Events
end

return XRedPointConditionUiSkinNew
