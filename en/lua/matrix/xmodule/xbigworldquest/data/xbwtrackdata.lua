---@class XBWTrackData
local XBWTrackData = XClass(nil, "XBWTrackData")

function XBWTrackData:Ctor()
    self:Reset()
end

function XBWTrackData:Reset()
    self._HostId = 0
    self._BTreeClassification = 0
end

function XBWTrackData:Init(hostId, bTreeClassification)
    self._HostId = hostId
    self._BTreeClassification = bTreeClassification
end

function XBWTrackData:GetHostId()
    return self._HostId
end

function XBWTrackData:GetBTreeClassification()
    return self._BTreeClassification
end

---@param other XBWTrackData
function XBWTrackData:Equal(other)
    return other and other._HostId == self._HostId and other._BTreeClassification == self._BTreeClassification
end

function XBWTrackData:EqualValue(hostId, bTreeClassification)
    return hostId == self._HostId and bTreeClassification == self._BTreeClassification
end

return XBWTrackData