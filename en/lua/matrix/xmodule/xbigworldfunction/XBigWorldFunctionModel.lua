local XBWFunctionControllerGroup = require("XModule/XBigWorldFunction/XCommon/XBWFunctionControllerGroup")

---@class XBigWorldFunctionModel : XModel
local XBigWorldFunctionModel = XClass(XModel, "XBigWorldFunctionModel")

function XBigWorldFunctionModel:OnInit()
    -- 初始化内部变量
    -- 这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
    ---@type table<number, XBWFunctionControllerGroup>
    self._ShieldControllerMap = {}
    
    self._CurrentShieldFunction = {}
    -- UI 隐藏缓存独立于原功能缓存，仅供显示查询使用。
    self._HiddenFunctionUiDict = {}
    --主线商业功能屏蔽
    self._ShieldOfMainBusiness = true
    self._ShieldOfBackgroundDownload = true
end

function XBigWorldFunctionModel:ClearPrivate()
end

function XBigWorldFunctionModel:ResetAll()
    self._ShieldControllerMap = {}

    self:ClearCurrentShield()
    self:SetHiddenFunctionUiTypes(nil)
end

-- 完整替换 UI 快照；缺字段或空表均清除上次缓存。
function XBigWorldFunctionModel:SetHiddenFunctionUiTypes(hiddenUiTypes)
    for functionType, _ in pairs(self._HiddenFunctionUiDict) do
        self._HiddenFunctionUiDict[functionType] = nil
    end
    if hiddenUiTypes then
        for functionType, hidden in pairs(hiddenUiTypes) do
            if hidden then
                self._HiddenFunctionUiDict[functionType] = true
            end
        end
    end
end

-- 不修改功能状态，UI 消费者自行叠加原业务显隐条件。
function XBigWorldFunctionModel:CheckFunctionUiHidden(functionType)
    return self._HiddenFunctionUiDict[functionType] == true
end

function XBigWorldFunctionModel:AddCurrentShield(functionType)
    self._CurrentShieldFunction[functionType] = true
end

function XBigWorldFunctionModel:SetShieldState(functionType, value)
    self._CurrentShieldFunction[functionType] = value
end

function XBigWorldFunctionModel:RemoveCurrentShield(functionType)
    self._CurrentShieldFunction[functionType] = nil
end

function XBigWorldFunctionModel:ClearCurrentShield()
    if XTool.IsTableEmpty(self._CurrentShieldFunction) then
        return
    end
    for k, _ in pairs(self._CurrentShieldFunction) do
        self._CurrentShieldFunction[k] = nil
    end
end

function XBigWorldFunctionModel:CheckCurrentShield(functionType)
    return self._CurrentShieldFunction[functionType]
end

function XBigWorldFunctionModel:IsSetShield(functionType)
    return self._CurrentShieldFunction[functionType] ~= nil
end

---@param functionType number
---@param controller XBWFunctionController
function XBigWorldFunctionModel:RegisterFunctionController(functionType, controller)
    local controllerGroup = self._ShieldControllerMap[functionType]

    if not controllerGroup then
        controllerGroup = XBWFunctionControllerGroup.New(functionType)
        self._ShieldControllerMap[functionType] = controllerGroup
    end

    controllerGroup:AddController(controller)
end

function XBigWorldFunctionModel:RegisterFunctionControllerByMethod(functionType, target, method)
    local controllerGroup = self._ShieldControllerMap[functionType]

    if not controllerGroup then
        controllerGroup = XBWFunctionControllerGroup.New(functionType)
        self._ShieldControllerMap[functionType] = controllerGroup
    end

    controllerGroup:AddControllerByMethod(target, method)
end

---@param functionType number
---@param controller XBWFunctionController
function XBigWorldFunctionModel:RemoveFunctionController(functionType, controller)
    local controllerGroup = self._ShieldControllerMap[functionType]

    if controllerGroup then
        controllerGroup:RemoveController(controller)
    end
end

function XBigWorldFunctionModel:RemoveFunctionControllerByMethod(functionType, target, method)
    local controllerGroup = self._ShieldControllerMap[functionType]

    if controllerGroup then
        controllerGroup:RemoveControllerByMethod(target, method)
    end
end

---@return XBWFunctionControllerGroup
function XBigWorldFunctionModel:GetFunctionControllerGroup(functionType)
    return self._ShieldControllerMap[functionType]
end

function XBigWorldFunctionModel:GetShieldOfMainBusiness()
    return self._ShieldOfMainBusiness
end

function XBigWorldFunctionModel:GetShieldOfBackgroundDownload()
    return self._ShieldOfBackgroundDownload
end


return XBigWorldFunctionModel
