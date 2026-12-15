-- MainLineBW 独立枚举，避免向全局 XEnumConst 注入模块私有定义。
return {
    --- 剧情类型，对应 BigWorldMainlineMain.StoryType。
    STORY_TYPE = {
        MAINLINE = 1, -- 主线
        SHORT_STORY = 2, -- 外篇
    },

    --- 时间轴副本类型，对应 MainLine2ExhibitionChapter.FubenType。
    EXHIBITION_FUBEN_TYPE = {
        MAINLINE = 1, -- MainLineBW 继续复用主线类型
    },

    --- 章节选项展示类型，对应 BigWorldMainlineMain.ChapterOptionType。
    CHAPTER_OPTION_TYPE = {
        DIFFICULTY = 1, -- 按 ChapterIds 顺序展示难度下拉选项
        MODE = 2, -- ChapterIds 第一项为剧情，第二项为挑战
    },

    --- 固定模式按钮在 ChapterIds 中的位置，不作为配置标识。
    CHAPTER_MODE_INDEX = {
        STORY = 1,
        CHALLENGE = 2,
    },

    --- 章节难度，对应 BigWorldMainlineChapter.Difficult。
    CHAPTER_DIFFICULTY = {
        NORMAL = 1, -- 普通（剧情）章
        HARD = 2, -- 高难关章
    },

    --- 关卡业务类型，对应 BigWorldMainlineStage.MainlineStageType。
    STAGE_TYPE = {
        NORMAL = 1, -- 普通关
        HARD_MODE = 2, -- 困难模式，使用挑战结算协议
        TRAINING = 3, -- 木桩关
    },

    --- 关卡详情类型，对应 BigWorldMainlineStage.StageDetailType。
    STAGE_DETAIL_TYPE = {
        MOVIE = 1, -- 剧情
        CG = 2, -- CG
        FIGHT_NORMAL = 3, -- 普通战斗
        FIGHT_SPECIAL = 4, -- 特殊战斗
        FIGHT_BOSS = 5, -- Boss 战斗
        FIGHT_CHALLENGE = 6, -- 超难关
    },

    --- 评级标识，对应 BigWorldMainlineChallengeRating.Id。
    CHALLENGE_RATING_ID = {
        NONE = 0, -- Lua 中表示无评级，配表无此项
        B = 1,
        A = 2,
        S = 3,
        S_PLUS = 4,
    },

    --- 成就类型，对应 BigWorldMainlineAchievement.Type。
    ACHIEVEMENT_TYPE = {
        NORMAL = 1, -- 普通成就
        SPECIAL = 2, -- 特殊成就
        HIDE = 3, -- 隐藏成就
    },

    --- 互动内容展示类型，对应 BigWorldMainlineMessageContents.Type。
    MESSAGE_CONTENT_TYPE = {
        NORMAL = 1, -- 普通文本或人物对话
        ITEM_SHOW = 2, -- 物品展示
        WITH_AUDIO = 3, -- 音频通讯
        AVG = 4, -- 播放独立 AVG 剧情
    },

    --- 互动消息阅读状态，由消息 Model、Control 和 UI 共同使用。
    MESSAGE_STATE = {
        NONE = 0, -- 尚未浏览
        READ = 1, -- 已浏览，但仍有未查看内容
        ALL_READ = 2, -- 所有选项分支均已浏览
    },

    SHORT_STORY_GROUP_ID = 0, -- 外篇使用的固定分组 Id

    --- 主线入口标签颜色，颜色值为不带井号的十六进制 RGB。
    MAIN_TAG_COLOR = {
        NEW = "0290FF", -- 新章节标签
        LIMIT_TIME = "6738F8", -- 限时标签
        SPECIAL = "F83847", -- 特殊章节标签
    },

    DEFAULT_CHAPTER_MAP_UI_CLASS_PATH = "XUi/XUiMainLineBW/XUiMainLineBWPanelChapterMap", -- 通用章节地图类路径

    --- ChapterId 对应的章节专属地图类路径，未登记时使用通用章节地图。
    CHAPTER_MAP_UI_CLASS_PATH = {
        -- 测试示例：正式 ChapterId 确定后，替换键值并取消注释。
        -- [正式ChapterId] = "XUi/XUiMainLineBW/CustomChapterMap/XUiMainLineBWPanelChapterMapSkyGarden",
    },
}
