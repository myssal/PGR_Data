---@class XMainLineSkipModel : XModelBase
local XMainLineSkipModel = XClass(XModelBase, "XMainLineSkipModel")
function XMainLineSkipModel:OnInit()
    --初始化内部变量
    --这里只定义一些基础数据, 请不要一股脑把所有表格在这里进行解析
end

function XMainLineSkipModel:ClearPrivate()
    --这里执行内部数据清理
    -- XLog.Error("请对内部数据进行清理")
end

function XMainLineSkipModel:ResetAll()
    --这里执行重登数据清理
    -- XLog.Error("重登数据清理")
end

--region ----------public start----------


--endregion ----------public end----------

--region ----------private start----------


--endregion ----------private end----------


return XMainLineSkipModel