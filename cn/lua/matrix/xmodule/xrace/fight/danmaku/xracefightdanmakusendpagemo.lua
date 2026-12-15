---@class XRaceFightDanmakuSendPageMO 发送弹幕分页数据（一页=同类型弹幕Id切片）
---@field private _Index number 页序（1基，按文本页→表情页连续编号）
---@field private _Type number 页类型 XRaceEnum.DanmakuType（整页同为文本或表情）
---@field private _IdList number[] 本页弹幕Id列表
---@field private _Count number 本页弹幕条数
local XRaceFightDanmakuSendPageMO = XClass(nil, "XRaceFightDanmakuSendPageMO")

function XRaceFightDanmakuSendPageMO:Ctor()
    self._Index = 0
    self._Type = 0
    self._IdList = {}
    self._Count = 0
end

---设置分页数据（idList为nil时保留原表；传入的切片列表所有权转移给本MO）
---@param index number 页序（1基）
---@param danmakuType number XRaceEnum.DanmakuType
---@param idList number[]
function XRaceFightDanmakuSendPageMO:SetData(index, danmakuType, idList)
    self._Index = index
    self._Type = danmakuType
    if idList then
        self._IdList = idList
    end
    self._Count = #self._IdList
end

---@return number
function XRaceFightDanmakuSendPageMO:GetIndex()
    return self._Index
end

---页类型：区分本页是表情还是文本
---@return number XRaceEnum.DanmakuType
function XRaceFightDanmakuSendPageMO:GetType()
    return self._Type
end

---@return number[]
function XRaceFightDanmakuSendPageMO:GetIdList()
    return self._IdList
end

---@return number
function XRaceFightDanmakuSendPageMO:GetCount()
    return self._Count
end

return XRaceFightDanmakuSendPageMO
