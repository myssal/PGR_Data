---@class BigWorldFunctionType
local FunctionType = {
    None = 0,
    MainMenu = 1, -- 功能合集按钮
    Task = 2, -- 任务面板
    Map = 3, -- 地图
    Message = 4, -- 短信
    TaskEntry = 5, -- 任务按钮
    Team = 6, -- 编队
    Bag = 7, -- 背包
    Process = 8, -- 历程
    ScanAbility = 9, -- 鹰眼
    Set = 10, -- 设置
    Teach = 11, -- 教学
    Photo = 12, -- 拍照
    Exit = 13, -- 退出
    Perspective = 14, -- 人称（对应C#枚举 FirstPersonMode）
    News = 15, -- 新闻
    ScanPlusAbility = 16, -- 瑟维斯系统(超级鹰眼)
    SwitchNpc = 17, -- 切人
    SwitchSprint = 18, -- 切换冲刺
    Jump = 19, -- 跳跃
    Walk = 20, -- 走路
    Run = 21, -- 跑步
    Interact = 22, -- 交互
    -- PT系统总开关：普通屏蔽同时关闭玩法、PT入口和能量条
    Haru2PowerTime = 23, -- PT系统（功能及能量条）
    -- 指挥官养成入口，屏蔽状态沿现有通知交由系统客户端处理
    CommanderTraining = 24, -- 指挥官养成
}

return FunctionType
