--- 定向卡池蓝点
local XRedPointXWheelChairManualLotto = {}

function XRedPointXWheelChairManualLotto.Check(tabId)
    if not XMVCA.XWheelchairManual:GetIsOpen(nil, true) then
        return false
    end

    if not XFunctionManager.JudgeCanOpen(XFunctionManager.FunctionName.Lotto) then
        return false
    end

    -- 页签检测：只检查当前页签
    if XTool.IsNumberValid(tabId) then
        return XMVCA.XWheelchairManual:CheckLottoTabRedPoint(tabId)
    end

    -- 外部入口检测：汇总所有研发页签
    return XMVCA.XWheelchairManual:CheckLottoMainRedPoint()
end

return XRedPointXWheelChairManualLotto