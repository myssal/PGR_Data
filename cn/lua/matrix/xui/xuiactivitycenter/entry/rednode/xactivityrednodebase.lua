local XRedNodeBase = require("XRedPoint/XRedNodeBase")
local RedPointFirstType = require("XRedPoint/XRedPointFirstType")

---@class XActivityRedNodeBase : XRedNodeBase
--- 配置层：持 Config, 走 Agency 配置 checker + 业务红点 + 子节点聚合
local XActivityRedNodeBase = XClass(XRedNodeBase, "XActivityRedNodeBase")

---@param config table 主表整行
function XActivityRedNodeBase:Ctor(config)
    -- XClass.create 已自动调 XRedNodeBase:Ctor(config) 设好 Parent/Children/_Dirty/_LastRed/_GameObjects 等
    -- 父 Ctor 用 config table 作 Key, 此处覆盖为 config.Id（与 _NodeByKey 复合 string key 一致）
    self.Key = config and config.Id or 0
    self.Config = config
    self.ActivityId = config and config.Id or 0
    self.FirstKey = "ActivityCenter_" .. tostring(self.ActivityId)
    -- 默认 Once 首亮（子类可 override 成 Daily/Weekly/ActivityCycle 或 nil 关闭首亮）
    self.FirstCheckTimeType = RedPointFirstType.Once
end

---配置红点（通用, 子类不覆盖）: Agency._CalculateRedPointConfigRedPoint + First 检查
---@return boolean
function XActivityRedNodeBase:CheckConfigRedPoint()
    if not self.Config then return false end
    local agency = XMVCA.XActivityCenter
    local cfgRed = agency:ExCheckConfigRedPointOnly(self.Config)
    if cfgRed then return true end
    if self.FirstCheckTimeType and not agency:IsActivityHidden(self.Config) then
        return agency:_CheckFirst(self.Config, self.FirstCheckTimeType, self.FirstKey)
    end
    return false
end

---业务红点（子类 override）, Base 默认 false
---@return boolean
function XActivityRedNodeBase:CheckEntryRedPoint()
    return false
end

---子类 override 声明子节点定义列表; 无子节点返回空表（空集合不返回 nil，调用方可直接遍历）
---@return table[] 空表表示没有子节点 { Key=, RPCondition=, RPCustomCheck=, FirstCheckTimeType= }
function XActivityRedNodeBase:OnInitChildren()
    return table.empty
end

---_CalculateRedPoint override: 配置 or 业务 or 子节点任一亮
function XActivityRedNodeBase:_CalculateRedPoint()
    if self:CheckConfigRedPoint() then return true end
    if self:CheckEntryRedPoint() then return true end
    for _, child in pairs(self.Children) do
        if child:IsRed() then return true end
    end
    return false
end

---活动因"完成后隐藏"不再显示入口时，红点也不参与页签/根节点聚合，
---否则会出现没有入口却亮红点的幽灵红点（父链聚合读的就是本方法）
function XActivityRedNodeBase:IsRed()
    local agency = XMVCA.XActivityCenter
    -- 无入口不参与聚合：完成隐藏 + 列表门控隐藏（TST 失效 / OpenCondition 未通过）
    if agency:ExIsActivityHiddenByComplete(self.ActivityId) or agency:IsActivityHidden(self.Config) then
        return false
    end
    return self._LastRed
end

---业务调（玩家点击查看时）: 存时间戳 + SetDirty
---已读过就不写：点条目/切页签自动选中/刷新都会进来，避免反复 SaveData
function XActivityRedNodeBase:MarkFirstRead()
    if not self.FirstCheckTimeType then return end
    if not XMVCA.XActivityCenter:_CheckFirst(self.Config, self.FirstCheckTimeType, self.FirstKey) then
        return
    end
    XSaveTool.SaveData(self.FirstKey, XTime.GetServerNowTimestamp())
    self:SetDirty()
end

---tab 迁移 hook（限时→常驻等）, 子类 override
function XActivityRedNodeBase:OnTabTransition(oldTab, newTab)
end

---限时功能是否已到期（限时→常驻迁移判断）
---通用口径：TemporaryShowTime 失效即到期，Agency 将本节点 MoveNode 到常驻 Tab(tab.3) 并回调 OnTabTransition
---无 TST 不迁移（expectedTabKey 短路已保证其在应属页签）；
---TimeLimit/Novice/Festival 型 TST 失效由 Agency 10s 巡检回收节点，不进本迁移链
---子类仍可 override 接入活动自身业务信号
---@return boolean
function XActivityRedNodeBase:_CheckTimeLimitExpired()
    local cfg = self.Config
    if not cfg or not XTool.IsNumberValid(cfg.TemporaryShowTime) then
        return false
    end
    return not XFunctionManager.CheckInTimeByTimeId(cfg.TemporaryShowTime, false)
end

return XActivityRedNodeBase
