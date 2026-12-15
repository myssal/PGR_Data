---@class XUiMainLineBWAchievementList
---@field private _GridTemplate UiObject
---@field private _Container UnityEngine.Transform
---@field private _AchievementTypes table
---@field private _UiObjects UiObject[]
local XUiMainLineBWAchievementList = XClass(nil, "XUiMainLineBWAchievementList")

---@param object UnityEngine.Object|nil
---@param isActive boolean
local function SetObjectActive(object, isActive)
    if object then
        object.gameObject:SetActiveEx(isActive)
    end
end

---@param gridTemplate UiObject 成就网格模板
---@param container UnityEngine.Transform 新网格的父节点
---@param achievementTypes table 成就类型枚举
---@param uiObjects UiObject[]|nil 已存在的可复用网格
function XUiMainLineBWAchievementList:Ctor(gridTemplate, container, achievementTypes, uiObjects)
    self._GridTemplate = gridTemplate
    self._Container = container
    self._AchievementTypes = achievementTypes
    self._UiObjects = uiObjects or {}
end

---@param index number
---@return UiObject
function XUiMainLineBWAchievementList:_EnsureUiObject(index)
    local uiObject = self._UiObjects[index]
    if uiObject then
        return uiObject
    end

    local gameObject = CS.UnityEngine.Object.Instantiate(self._GridTemplate.gameObject, self._Container)
    uiObject = gameObject:GetComponent("UiObject")
    self._UiObjects[index] = uiObject
    return uiObject
end

---@param uiObject UiObject
---@param info XMainLineBWStageAchievementInfo
function XUiMainLineBWAchievementList:_RefreshUiObject(uiObject, info)
    local achievementTypes = self._AchievementTypes
    local isNormal = info.Type == achievementTypes.NORMAL
    local isSpecial = info.Type == achievementTypes.SPECIAL
    local isHiddenType = info.Type == achievementTypes.HIDE

    uiObject:GetObject("RImgNormalOn").gameObject:SetActiveEx(isNormal)
    uiObject:GetObject("RImgNormalOff").gameObject:SetActiveEx(isNormal)
    uiObject:GetObject("RImgSpecialOn").gameObject:SetActiveEx(isSpecial)
    uiObject:GetObject("RImgSpecialOff").gameObject:SetActiveEx(isSpecial)
    -- 详情与结算预制体的隐藏成就节点不完全一致，可选节点缺失时不输出无效错误。
    SetObjectActive(uiObject:GetObject("RImgRealHideOn", false), isHiddenType)
    SetObjectActive(uiObject:GetObject("RImgRealHideOff", false), isHiddenType)
    SetObjectActive(uiObject:GetObject("TagRealHide", false), isHiddenType)

    uiObject:GetObject("PanelOn").gameObject:SetActiveEx(info.IsUnLock)
    uiObject:GetObject("PanelOff").gameObject:SetActiveEx(not info.IsUnLock)
    if info.IsUnLock then
        uiObject:GetObject("TxtNameOn").text = info.Name
        local txtDescOn = uiObject:GetObject("TxtDescOn")
        txtDescOn.text = info.Desc
        txtDescOn.gameObject:SetActiveEx(not string.IsNilOrEmpty(info.Desc))

        local txtConditionOn = uiObject:GetObject("TxtConditionOn")
        txtConditionOn.text = info.BriefDesc
        txtConditionOn.gameObject:SetActiveEx(not string.IsNilOrEmpty(info.BriefDesc))
    else
        uiObject:GetObject("TxtNameOff").text = info.Name
        local txtDescOff = uiObject:GetObject("TxtDescOff")
        txtDescOff.text = info.UndoneDesc
        txtDescOff.gameObject:SetActiveEx(not string.IsNilOrEmpty(info.UndoneDesc))
    end
end

--- 刷新成就网格；隐藏类型在未解锁前不占用展示位置。
---@param achievementInfos XMainLineBWStageAchievementInfo[]
function XUiMainLineBWAchievementList:Refresh(achievementInfos)
    for _, uiObject in ipairs(self._UiObjects) do
        uiObject.gameObject:SetActiveEx(false)
    end

    for index, info in ipairs(achievementInfos) do
        local uiObject = self:_EnsureUiObject(index)
        local isHidden = info.Type == self._AchievementTypes.HIDE and not info.IsUnLock
        uiObject.gameObject:SetActiveEx(not isHidden)
        if not isHidden then
            self:_RefreshUiObject(uiObject, info)
        end
    end
end

return XUiMainLineBWAchievementList
