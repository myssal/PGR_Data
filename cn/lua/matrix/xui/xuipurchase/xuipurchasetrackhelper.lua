--[[ 采购界面埋点：页签停留/详情停留 互斥计时状态机
    规则（需求方 2026-10 定调）：两类计时器全局互斥，
    开启新计时之前先关闭旧计时并将结果上报。
    A=关注点计时(PurchaseUiStay)：选中页签(列+行)即开；
    B=详情计时(PurchaseGiftStay)：点击 gift 打开详情界面时开。
    状态集（§4.0.1）：IDLE(_TimerType==nil) / A_RUN / A_SUSPENDED(挂起保留类型) / B_RUN。
    挂起语义：A 被非详情弹窗盖住=时间轴冻结（记 _FocusSuspendedAt，恢复时平移 _TimerStartAt）；
    B 永不挂起（主界面压栈期间时间照走，详情关闭才是终点）。
    NormalPopup 详情（UiPurchaseBuyTips）开/关均不压栈主界面（主界面 OnEnable 对其关闭失联），
    其 B 结算入口改挂 UI 销毁事件：XUiPurchase OnNotify(EVENT_UI_DESTROY) → OnDetailPopupClosed。
    上报边界：报文只从 FinishCurrent() 内部发出（唯一出口）；
    同一关注点上报频率限制 PurchaseUiStayReportCd（ClientConfig，默认 3s）：
    同一列+行+序的关注点，距上次上报不足 CD 不再发报文（计时照常清）；
    计时单位秒、保留两位小数；同一计时器生命周期至多一条报文。
--]]

local TrackType = { -- file-local 枚举（项目规则）
    Focus = 1,   -- 页签关注点停留
    Detail = 2,  -- 礼包详情停留
}

local REPORT_CD_FALLBACK = 3 -- ClientConfig PurchaseUiStayReportCd 取不到时的兜底（正常走 CS.XGame.ClientConfig:GetFloat）

---@class XUiPurchaseTrackHelper 采购界面埋点互斥计时器
---@field private _ColumnName string 当前关注点列名（持续态，finish 不清）
---@field private _RowName string 当前关注点行名（持续态）
---@field private _RowOrder number 当前关注点行序（持续态）
---@field private _TimerType number|nil nil=无计时(IDLE)，TrackType.Focus/Detail
---@field private _TimerStartAt number 计时起点（realtimeSinceStartup 秒）
---@field private _DetailGiftName string B 专属：礼包名
---@field private _DetailGiftOrder number B 专属：礼包序
---@field private _FocusSuspendedAt number|nil A 被非详情弹窗挂起的时刻，nil=未挂起
---@field private _ReportFunc fun(giftName:string, giftOrder:number) 注入给格子层的 StartDetailTimer 包装（防上行访问）
---@field private _LastFocusReportAtBy table<string,number> A 频控：关注点 key→上次报文时刻（realtimeSinceStartup 秒）
local XUiPurchaseTrackHelper = XClass(nil, "XUiPurchaseTrackHelper")

function XUiPurchaseTrackHelper:Ctor()
    -- 持续态（关注点）：四状态间保留，供 B 报文关联与返回后重开 A
    self._ColumnName = nil
    self._RowName = nil
    self._RowOrder = nil
    -- 计时器态：FinishCurrent 清空
    self._TimerType = nil
    self._TimerStartAt = 0
    self._DetailGiftName = nil
    self._DetailGiftOrder = nil
    self._FocusSuspendedAt = nil
    self._LastFocusReportAtBy = {}
    -- 预创建注入闭包（稳定引用，禁 self.Parent 上行访问的注入载体）
    self._ReportFunc = function(giftName, giftOrder)
        self:StartDetailTimer(giftName, giftOrder)
    end
end

--- 统一开表：切页签（列+行）开 A 计时。先结算旧计时并上报，再记关注点三字段。
--- 重入守卫：列+行+序与当前一致且 A 在跑且未挂起 → no-op
--- （防 TabSkip→GroupTabSkip 程序化嵌套双跳；防推荐数据异步回调打回旧列的误跳）。
---@param columnName string 列名（TabsCfg[CurGroupTab].GroupName）
---@param rowName string 行名（无行页签列留空，Q2 默认）
---@param rowOrder number 行序（无行页签列 0，Q2 默认）
function XUiPurchaseTrackHelper:StartFocus(columnName, rowName, rowOrder)
    -- 重入守卫（矩阵 A_RUN 行 StartFocus 格的 no-op 分支）
    if self._TimerType == TrackType.Focus
        and self._FocusSuspendedAt == nil
        and self._ColumnName == columnName
        and self._RowName == rowName
        and self._RowOrder == rowOrder then
        return
    end

    self:FinishCurrent()

    self._ColumnName = columnName
    self._RowName = rowName
    self._RowOrder = rowOrder
    self:_OpenFocusTimer()
end

--- 统一开表：点 gift 开详情界面时开 B 计时。先结算旧计时并上报，再记 gift 两字段。
--- B 从点击那一刻起算（Q6 定稿：含弹窗异步加载时间）。
---@param giftName string 礼包名
---@param giftOrder number 礼包序（点击时刻实时序）
function XUiPurchaseTrackHelper:StartDetailTimer(giftName, giftOrder)
    self:FinishCurrent()

    self._DetailGiftName = giftName
    self._DetailGiftOrder = giftOrder
    self._TimerType = TrackType.Detail
    self._TimerStartAt = CS.UnityEngine.Time.realtimeSinceStartup
    self._FocusSuspendedAt = nil
end

--- 结算当前计时并上报（唯一上报出口）。A 报 PurchaseUiStay(4+1 字段)，B 报 PurchaseGiftStay(6+1 字段)。
--- duration 按可见段：A 挂起中结算取"Start→挂起点"段长（挂起段一秒不进 A）；其余取"Start→now"。
--- 单位秒、保留两位小数；同一计时器生命周期至多一条报文。
--- 频控：A 报文（关注点级）距上次 A 上报不足 PurchaseUiStayReportCd 不再发
--- （停留时长不做下限，改为同关注点上报频率限流；计时照常清态）。清计时器态，保留关注点持续态。
function XUiPurchaseTrackHelper:FinishCurrent()
    if self._TimerType == nil then
        return
    end

    local endTime = (self._TimerType == TrackType.Focus and self._FocusSuspendedAt ~= nil)
        and self._FocusSuspendedAt
        or CS.UnityEngine.Time.realtimeSinceStartup
    local duration = endTime - self._TimerStartAt

    local reportSuppressed = false
    if self._TimerType == TrackType.Focus then
        local focusReportKey = (self._ColumnName or "") .. "|" .. (self._RowName or "") .. "|" .. tostring(self._RowOrder or 0)
        local reportCd = CS.XGame.ClientConfig:GetFloat("PurchaseUiStayReportCd")
        if reportCd <= 0 then
            reportCd = REPORT_CD_FALLBACK
        end
        local lastReportAt = self._LastFocusReportAtBy[focusReportKey]
        if lastReportAt == nil or CS.UnityEngine.Time.realtimeSinceStartup - lastReportAt >= reportCd then
            self._LastFocusReportAtBy[focusReportKey] = CS.UnityEngine.Time.realtimeSinceStartup
        else
            reportSuppressed = true
        end
    end

    if not reportSuppressed then
        self:_Report(duration)
    end

    self:_ClearTimerState()
end

--- 接收 XUiPurchase OnDisable：主界面被压栈（详情弹窗/其他弹窗/后台/战斗/正常关闭前的统一信号）。
--- B 在跑 → no-op（详情还在栈上，时间照走）；A 在跑且未挂起 → 记挂起点冻结时间轴（类型保留）。
function XUiPurchaseTrackHelper:OnUiDisable()
    if self._TimerType == TrackType.Detail then
        -- B 详情计时不受主界面压栈影响
        return
    end
    if self._TimerType == TrackType.Focus and self._FocusSuspendedAt == nil then
        self._FocusSuspendedAt = CS.UnityEngine.Time.realtimeSinceStartup
    end
end

--- 接收 XUiPurchase OnEnable：主界面恢复。
--- B 在跑 → 详情刚关：结算 B 上报 + 用持续态关注点重开 A；
--- A 挂起 → 平移起点恢复（挂起时长不计入）。
function XUiPurchaseTrackHelper:OnUiEnable()
    if self._TimerType == TrackType.Detail then
        self:FinishCurrent()
        -- 用持续态关注点重开 A（防御：首开链无 StartFocus 时 _ColumnName 为 nil 不开）
        if self._ColumnName ~= nil then
            self:_OpenFocusTimer()
        end
        return
    end
    if self._TimerType == TrackType.Focus and self._FocusSuspendedAt ~= nil then
        -- 平移起点：把挂起时长从时间轴上扣除
        local suspendedDuration = CS.UnityEngine.Time.realtimeSinceStartup - self._FocusSuspendedAt
        self._TimerStartAt = self._TimerStartAt + suspendedDuration
        self._FocusSuspendedAt = nil
    end
end

--- 接收 XUiPurchase OnNotify(EVENT_UI_DESTROY)：NormalPopup 详情（UiPurchaseBuyTips）销毁。
--- NormalPopup 开/关均不压栈主界面，主界面 OnEnable 对其关闭失联（IsEnable 守卫早退），
--- 故 B 结算入口挂 UI 销毁事件。仅 B_RUN 态响应：A 在跑/IDLE 时销毁与计时无关（防误结算；
--- Normal 型详情（SceneTip/FashionDetail）压栈主界面时本事件监听已自动解绑，两条路互斥不双报）。
--- 结算后立即重开 A（此刻主界面可见，与 OnUiEnable 的 B 分支同构）。
function XUiPurchaseTrackHelper:OnDetailPopupClosed()
    if self._TimerType ~= TrackType.Detail then
        return
    end
    self:FinishCurrent()
    if self._ColumnName ~= nil then
        self:_OpenFocusTimer()
    end
end

--- 格子层注入用：导出 StartDetailTimer 包装（回调注入，禁 self.Parent 上行访问）。
---@return fun(giftName:string, giftOrder:number)
function XUiPurchaseTrackHelper:GetReportFunc()
    return self._ReportFunc
end

--######################## 私有方法 ########################

--- 开 A 计时（新起时间，清挂起/B 残留字段）。关注点三字段须已写入。
function XUiPurchaseTrackHelper:_OpenFocusTimer()
    self._TimerType = TrackType.Focus
    self._TimerStartAt = CS.UnityEngine.Time.realtimeSinceStartup
    self._FocusSuspendedAt = nil
    self._DetailGiftName = nil
    self._DetailGiftOrder = nil
end

--- 清计时器态（保留关注点持续态）。
function XUiPurchaseTrackHelper:_ClearTimerState()
    self._TimerType = nil
    self._TimerStartAt = 0
    self._DetailGiftName = nil
    self._DetailGiftOrder = nil
    self._FocusSuspendedAt = nil
end

--- 组装报文并发送（eventId 1000054，A/B 双 eventName 分流）。
---@param duration number 停留秒数（保留两位小数）
function XUiPurchaseTrackHelper:_Report(duration)
    local isDetail = self._TimerType == TrackType.Detail

    local dict = {}
    dict["role_id"] = XPlayer.Id
    dict["ui_columns_button"] = self._ColumnName or ""
    dict["ui_rows_button"] = self._RowName or ""
    dict["ui_rows_button_order"] = self._RowOrder or 0
    -- 字段名照需求原文含空格（Q14 待数据侧确认，回退口径 staying_time）
    -- 计时单位秒、精确两位小数（四舍五入非截断，如 2.346→2.35）
    dict["staying time"] = math.floor(duration * 100 + 0.5) / 100
    if isDetail then
        dict["gift_name"] = self._DetailGiftName or ""
        dict["gift_order"] = self._DetailGiftOrder or 0
    end

    local eventName = isDetail and "PurchaseGiftStay" or "PurchaseUiStay"
    if XMain.IsWindowsEditor then
        CS.XRecord.RecordTest(dict, "1000054", eventName)
    else
        CS.XRecord.Record(dict, "1000054", eventName)
    end
end

return XUiPurchaseTrackHelper
