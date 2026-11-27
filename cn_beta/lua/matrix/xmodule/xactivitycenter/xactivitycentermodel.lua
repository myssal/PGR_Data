---@class XActivityCenterModel : XModelBase
local XActivityCenterModel = XClass(XModelBase, "XActivityCenterModel")

function XActivityCenterModel:OnInit()
    --初始化内部变量
    -- Model 只存运行时数据，配置读取走 Agency 的 _TabConfig
    self._ActivityStatusMap = {}    -- activityId → {IsOpen, IsCompleted, RedPointShow}
end

function XActivityCenterModel:ClearPrivate()
    --这里执行内部数据清理
    self._ActivityStatusMap = {}
end

function XActivityCenterModel:ResetAll()
    --这里执行重登数据清理
    self._ActivityStatusMap = {}
end

----------public start----------

--region 运行时数据存取

---设置活动状态
---@param activityId number
---@param status table {IsOpen, IsCompleted, RedPointShow}
function XActivityCenterModel:SetActivityStatus(activityId, status)
    -- 不 new 新表，直接赋值（status 由 Agency 传入时使用成员变量）
    self._ActivityStatusMap[activityId] = status
end

---获取活动状态
function XActivityCenterModel:GetActivityStatus(activityId)
    return self._ActivityStatusMap[activityId]
end

---清除活动状态
function XActivityCenterModel:RemoveActivityStatus(activityId)
    self._ActivityStatusMap[activityId] = nil
end

--endregion

return XActivityCenterModel