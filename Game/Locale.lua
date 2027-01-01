-- ============================================================================
-- Game/Locale.lua - Bilingual Traditional Chinese (zh-TW) & English (en) UI
-- Covers: 6 Horror Biomes, Dynamic Events, Rift 3-Choice Buffs, QTE,
--         6 Collectible Lore Archives, Settings Panel & Top-10 Leaderboard!
-- ============================================================================

local Locale = {}

local currentLang_ = "zh-TW"

---@type table<string, table<string, string>>
local STRINGS = {
    ["zh-TW"] = {
        game_title = "噩夢迴廊：縫合追獵",
        game_subtitle = "別回頭 · 牠就在陰影深處凝視著你",
        btn_start = "開 始 遊 戲",
        btn_loading = "音訊與著色器預載中…",
        btn_restart = "重新挑戰",
        btn_back_title = "回到主選單",
        btn_resume = "繼續逃亡",
        btn_pause = "暫停",
        btn_lang = "EN",
        btn_close = "關 閉",
        btn_strobe_ready = "爆閃反擊",
        btn_strobe_charge = "蓄能中",

        -- Title utility buttons
        btn_lore = "圖鑑",
        btn_rank = "排行",
        btn_settings = "設定",

        char_male_name = "林默",
        char_male_role = "男主角 · 調查員",
        char_female_name = "蘇晚",
        char_female_role = "女主角 · 倖存者",
        char_status_calm = "神智清醒",
        char_status_tense = "心跳加速",
        char_status_panic = "理智崩潰",
        char_status_dead = "已罹難",

        diff_easy = "簡 單",
        diff_normal = "普 通",
        diff_hard = "困 難",
        diff_tag_easy = "簡單",
        diff_tag_normal = "普通",
        diff_tag_hard = "困難",
        diff_desc_easy = "生命 3 格 · 寬廣手電視野 · 怪物追擊較緩 · 容錯率高",
        diff_desc_normal = "生命 2 格 · 標準恐怖視野 · 均衡追獵張力（推薦）",
        diff_desc_hard = "一擊必殺 · 極限濃霧與重暗角 · 怪物極速敏銳狂追（1.75x 分數）",

        hud_score = "分數",
        hud_distance = "生存距離",
        hud_best = "最高",
        hud_san = "理智 SAN",
        hud_hp = "生命",
        hud_onehit = "一擊必殺",
        hud_battery = "手電筒電量",
        hud_speed = "奔跑速度",
        hud_meter = "m",
        hud_paused = "已暫停",

        controls_hint = "A/D 換道 · W 跳躍 · S 滑鏟 · 空白鍵 爆閃 · Q/E 切換角色 · 1/2/3 難度 · 支援連續滑動",
        best_banner = "歷史最高分 %d  |  最遠距離 %dm",

        -- 6 Biomes
        biome_slaughter = "滴血的廢棄屠宰場",
        biome_puppet = "詭異木偶屋",
        biome_mirror = "無盡鏡像迴廊",
        biome_morgue = "腐蝕地下停屍間",
        biome_chapel = "焦黑詭異教堂",
        biome_lab = "深海異變實驗室",
        portal_entering = "空間撕裂 · 切換領域",
        portal_shield = "空間過門保護 · 前方淨空",

        -- Warning / Event Slots
        warn_invert_soon = "精神干擾！左右即將反轉…",
        warn_invert_active = "⇆ 左右方向已反轉！",
        warn_san_low = "理智崩潰！血脈躁動 · 小心幻覺！",
        warn_talisman = "縫合符佑 · 理智穩定",
        warn_strobe_ready = "高壓電量已滿！按空白鍵或點擊【爆閃反擊】",

        event_blackout = "⚡ 停電危機！頂燈全滅 · 得分 2x",
        event_bloodhand = "🩸 血手封路！第 %d 跑道已遭封鎖",
        event_whispers = "👁 幻聽低語！雜訊干擾 · 藥丸回復 2x",

        -- Rift 3-Choice Buffs
        rift_choice_title = "空間撕裂 · 異界強化三選一",
        rift_choice_sub = "點擊卡片或按 [1 / 2 / 3] 立刻吸收強化",
        buff_overload_title = "高壓超載",
        buff_overload_desc = "爆閃清障範圍擴大至 50m，每次擊碎障礙返還電量",
        buff_adrenaline_title = "腎上腺素",
        buff_adrenaline_desc = "換道更迅捷、滑鏟跳躍無縫銜接，立刻 +15 SAN",
        buff_mindaegis_title = "理智護盾",
        buff_mindaegis_desc = "免疫下一次左右方向反轉干擾，並立刻 +20 SAN",
        buff_bloodpact_title = "血契貪婪",
        buff_bloodpact_desc = "本局所有得分倍率永久 +0.35x，並補充 25% 電量",
        buff_secondwind_title = "絕境求生",
        buff_secondwind_desc = "恢復 1 格生命（滿血改獲 6 秒理智符佑保護）",

        -- Desperate QTE
        qte_title = "死裡逃生 · 掙脫巨爪！",
        qte_action = "狂點螢幕 / 連按空白鍵 / 快速滑動！",
        qte_success = "絕境掙脫！震飛縫合怪 +500",

        -- Toasts (Single Queue, never overlapping!)
        toast_pill = "+%d SAN 鎮定藥丸",
        toast_talisman = "+%d SAN 縫合符佑刷新",
        toast_battery = "+34% 高壓電池",
        toast_strobe = "強光爆閃！震退縫合怪！",
        toast_hallucination = "幻覺識破！+60",
        toast_stumble = "踉蹌！縫合怪逼近了！",
        toast_hit_survive = "重創負傷！剩餘生命 %d · 快拉開距離！",
        toast_aegis_block = "理智護盾抵銷了精神反轉！",
        toast_mirror_ghost = "別回頭…地板裡有東西跟著你",
        toast_tape_new = "📼 解鎖恐怖檔案：%s (+220)",
        toast_tape_dup = "📼 回收實驗錄音帶 (+220)",

        -- Settings Panel
        settings_title = "系統設定",
        set_bgm = "背景音樂 BGM",
        set_sfx = "恐怖音效 SFX",
        set_sens = "觸控靈敏度",
        sens_low = "低",
        sens_medium = "中",
        sens_high = "高",
        set_gfx = "畫質與光影模式",
        gfx_power = "省電順暢",
        gfx_cinematic = "電影級極致光影",
        set_vib = "手機震動回饋",
        opt_on = "開啟",
        opt_off = "關閉",

        -- Leaderboard Panel
        rank_title = "逃亡排行榜 · TOP 10",
        rank_sub = "紀錄最深入噩夢迴廊的十位倖存者",
        rank_col_pos = "名次",
        rank_col_hero = "角色",
        rank_col_diff = "難度",
        rank_col_dist = "距離",
        rank_col_score = "總分",

        -- Lore / Monster Archives Panel
        lore_title = "恐怖檔案與怪物圖鑑",
        lore_progress = "已收集殘頁：%d / %d（奔跑中拾取發光錄音帶解鎖）",
        lore_locked = "【檔案尚未解鎖】在噩夢迴廊中拾取發光實驗錄音帶即可解封。",

        lore_01_title = "#01 怪物圖鑑：血肉縫合怪（09號）",
        lore_01_body = "由九具失蹤受試者強行縫合而成的畸形掠食者。牠畏懼高壓強光——蓄滿手電筒電量觸發【爆閃反擊】，可瞬間灼傷其複眼並將其震退！",
        lore_02_title = "#02 調查員檔案：林默（Leon）",
        lore_02_body = "前異常現象特勤調查員。三週前為了追查地下停屍間失蹤案獨自潛入，隨身攜帶改裝高壓戰術手電，卻發現整座建築的空間已開始自我折疊。",
        lore_03_title = "#03 倖存者日記：蘇晚（Claire）",
        lore_03_body = "她在日記末頁顫抖地寫下：「姐姐的聲音就在鏡子底下喊我…可我不敢低頭，因為每次低頭，我的倒影都比我多長了一隻手。」",
        lore_04_title = "#04 詭異領域守則：木偶與鏡像",
        lore_04_body = "木偶屋內的瓷偶眼珠會追蹤活體心跳；鏡像迴廊的玻璃地面下潛伏著反向鬼影。當理智跌破 40%，切勿相信憑空閃爍的虛假障礙！",
        lore_05_title = "#05 機密報告：冷庫停屍間與深海艙",
        lore_05_body = "B4 腐蝕停屍間的冷氣管線已滲出生物組織；更下層的深海異變實驗室裡，巨型培養艙在停電夜集體爆裂，紅色警報從未停止。",
        lore_06_title = "#06 焦黑聖堂的最後禱詞",
        lore_06_body = "「這不是走廊，是吞噬記憶的迴圈。每一次穿越空間撕裂漩渦，你離出口都更近一寸，也離徹底成為縫合體的一部份更近一寸…」",

        -- Game Over
        gameover_title = "你未能逃離詛咒",
        gameover_new_record = "★ 新紀錄突破！已寫入逃亡排行榜 ★",
        stat_score = "本次分數",
        stat_best_score = "歷史最高分",
        stat_distance = "生存距離",
        stat_best_distance = "最遠生存距離",
        stat_portals = "穿越空間裂縫",
        stat_strobes = "爆閃反擊次數",
        stat_cause = "死亡原因",
        stat_diff = "挑戰難度",

        cause_monster = "被「血肉縫合怪」吞噬",
        cause_guillotine = "遭斷頭台利刃斬殺",
        cause_pit = "墜入沸騰血坑",
        cause_zombie = "遭爬行喪屍撲倒",
        cause_noose = "觸碰垂落絞刑繩",
        cause_barricade = "撞擊詛咒封鎖壁",
        cause_bloodhand = "遭封路巨型血手拖入牆中",
    },

    ["en"] = {
        game_title = "NIGHTMARE CORRIDOR",
        game_subtitle = "DON'T LOOK BACK · SOMETHING WATCHES FROM THE DARK",
        btn_start = "START GAME",
        btn_loading = "DECODING AUDIO & SHADERS...",
        btn_restart = "RETRY",
        btn_back_title = "BACK TO TITLE",
        btn_resume = "RESUME",
        btn_pause = "PAUSE",
        btn_lang = "繁中",
        btn_close = "CLOSE",
        btn_strobe_ready = "STROBE!",
        btn_strobe_charge = "CHARGING",

        btn_lore = "LORE",
        btn_rank = "RANKS",
        btn_settings = "SETUP",

        char_male_name = "LEON",
        char_male_role = "MALE · INVESTIGATOR",
        char_female_name = "CLAIRE",
        char_female_role = "FEMALE · SURVIVOR",
        char_status_calm = "LUCID",
        char_status_tense = "PANICKING",
        char_status_panic = "FRACTURED",
        char_status_dead = "FALLEN",

        diff_easy = "EASY",
        diff_normal = "NORMAL",
        diff_hard = "HARD",
        diff_tag_easy = "EASY",
        diff_tag_normal = "NORMAL",
        diff_tag_hard = "HARD",
        diff_desc_easy = "3 HP · Wide Bright Beam · Slower Monster Pursuit · Forgiving",
        diff_desc_normal = "2 HP · Standard Horror Vision · Balanced Survival Chase",
        diff_desc_hard = "ONE-HIT KILL · Choking Fog & Heavy Vignette · Relentless Monster (1.75x Score)",

        hud_score = "SCORE",
        hud_distance = "DISTANCE",
        hud_best = "BEST",
        hud_san = "SANITY",
        hud_hp = "HP",
        hud_onehit = "1-HIT",
        hud_battery = "STROBE CELL",
        hud_speed = "SPEED",
        hud_meter = "m",
        hud_paused = "PAUSED",

        controls_hint = "A/D Lane · W Jump · S Slide · SPACE Strobe · Q/E Hero · 1/2/3 Difficulty · Chain Swipes Supported",
        best_banner = "BEST SCORE %d  |  BEST DIST %dm",

        biome_slaughter = "BLOODY SLAUGHTERHOUSE",
        biome_puppet = "WATCHING PUPPET HOUSE",
        biome_mirror = "ENDLESS MIRROR CORRIDOR",
        biome_morgue = "CORRODED SUB-MORGUE",
        biome_chapel = "CHARRED CHAPEL",
        biome_lab = "ABYSSAL BIO-LAB",
        portal_entering = "SPATIAL RIFT · REALM SHIFT",
        portal_shield = "RIFT PHASE SHIELD · LANE CLEARED",

        warn_invert_soon = "MIND INTRUSION! CONTROLS FLIPPING...",
        warn_invert_active = "⇆ LEFT / RIGHT INVERTED!",
        warn_san_low = "SANITY CRITICAL! VEINS THROBBING!",
        warn_talisman = "TALISMAN WARD · SANITY STABLE",
        warn_strobe_ready = "BATTERY FULL! PRESS SPACE OR TAP [STROBE!]",

        event_blackout = "⚡ BLACKOUT! LIGHTS DEAD · 2x SCORE",
        event_bloodhand = "🩸 BLOOD HAND! LANE %d SEALED",
        event_whispers = "👁 PHANTOM WHISPERS! 2x PILL HEAL",

        rift_choice_title = "SPATIAL RIFT · CHOOSE 1 BLESSING",
        rift_choice_sub = "TAP CARD OR PRESS [1 / 2 / 3]",
        buff_overload_title = "HV OVERLOAD",
        buff_overload_desc = "Strobe clears 50m ahead & refunds cell charge per smash",
        buff_adrenaline_title = "ADRENALINE",
        buff_adrenaline_desc = "Faster lane snap & seamless jump/slide chains +15 SAN",
        buff_mindaegis_title = "MIND AEGIS",
        buff_mindaegis_desc = "Nullifies next Left/Right control inversion +20 SAN",
        buff_bloodpact_title = "BLOOD PACT",
        buff_bloodpact_desc = "+0.35x permanent score multiplier this run & +25% cell",
        buff_secondwind_title = "SECOND WIND",
        buff_secondwind_desc = "Restore +1 HP (or 6s Talisman Ward if already full)",

        qte_title = "DESPERATE ESCAPE · BREAK FREE!",
        qte_action = "MASH TAP / SPACE / RAPID SWIPE!",
        qte_success = "BROKE FREE! AMALGAM REPELLED +500",

        toast_pill = "+%d SAN SEDATIVE PILLS",
        toast_talisman = "+%d SAN TALISMAN WARD",
        toast_battery = "+34% HV BATTERY",
        toast_strobe = "STROBE BLAST! AMALGAM REPELLED!",
        toast_hallucination = "FAKE HALLUCINATION! +60",
        toast_stumble = "STUMBLED! IT IS RIGHT BEHIND YOU!",
        toast_hit_survive = "WOUNDED! %d HP LEFT · RUN!",
        toast_aegis_block = "MIND AEGIS BLOCKED INVERSION!",
        toast_mirror_ghost = "DON'T LOOK DOWN... SOMETHING CLINGS TO YOUR REFLECTION",
        toast_tape_new = "📼 LORE UNLOCKED: %s (+220)",
        toast_tape_dup = "📼 ARCHIVE TAPE RECOVERED (+220)",

        settings_title = "SYSTEM SETTINGS",
        set_bgm = "BGM VOLUME",
        set_sfx = "HORROR SFX VOLUME",
        set_sens = "TOUCH SENSITIVITY",
        sens_low = "LOW",
        sens_medium = "MED",
        sens_high = "HIGH",
        set_gfx = "GRAPHICS QUALITY",
        gfx_power = "POWER SAVE",
        gfx_cinematic = "CINEMATIC ULTRA",
        set_vib = "HAPTIC VIBRATION",
        opt_on = "ON",
        opt_off = "OFF",

        rank_title = "ESCAPE LEADERBOARD · TOP 10",
        rank_sub = "SURVIVORS WHO RAN DEEPEST INTO THE CORRIDOR",
        rank_col_pos = "#",
        rank_col_hero = "HERO",
        rank_col_diff = "TIER",
        rank_col_dist = "DIST",
        rank_col_score = "SCORE",

        lore_title = "HORROR ARCHIVES & BESTIARY",
        lore_progress = "FILES FOUND: %d / %d (GRAB GLOWING TAPES IN RUNS)",
        lore_locked = "[LOCKED FILE] Collect glowing Experiment Tapes while running to decrypt.",

        lore_01_title = "#01 BESTIARY: FLESH AMALGAM (SUBJECT 09)",
        lore_01_body = "A stitched predator fused from nine missing subjects. Its compound eyes burn under high-voltage strobes—charge your flashlight to blast it back!",
        lore_02_title = "#02 DOSSIER: LEON (INVESTIGATOR)",
        lore_02_body = "Former paranormal investigator who infiltrated the sub-morgue three weeks ago with a modified HV strobe torch, only to find the halls folding infinitely.",
        lore_03_title = "#03 DIARY: CLAIRE (SURVIVOR)",
        lore_03_body = "Her trembling final entry reads: 'My sister keeps calling from beneath the mirror floor... but every time I look down, my reflection has an extra hand.'",
        lore_04_title = "#04 REALM NOTES: DOLLS & MIRRORS",
        lore_04_body = "Porcelain dolls track living heartbeats; reflections beneath the glass corridor cling tightly. Below 40% SAN, beware flickering fake hallucinations.",
        lore_05_title = "#05 INCIDENT LOG: MORGUE & ABYSSAL LAB",
        lore_05_body = "Corrosive biomass leaked through B4 cold-storage vaults. Below it, every specimen tank in the deep-sea bio-lab shattered during the blackout.",
        lore_06_title = "#06 FINAL PRAYER IN THE CHARRED CHAPEL",
        lore_06_body = "'This is no hallway—it is a memory devourer. Every spatial rift brings you closer to escape... or to becoming the next stitch.'",

        gameover_title = "CONSUMED BY THE CURSE",
        gameover_new_record = "★ NEW RECORD! SAVED TO LEADERBOARD ★",
        stat_score = "SCORE",
        stat_best_score = "BEST SCORE",
        stat_distance = "DISTANCE",
        stat_best_distance = "BEST DISTANCE",
        stat_portals = "RIFTS CROSSED",
        stat_strobes = "STROBE BLASTS",
        stat_cause = "CAUSE OF DEATH",
        stat_diff = "DIFFICULTY",

        cause_monster = "Devoured by the Flesh Amalgam",
        cause_guillotine = "Sliced by the Guillotine Blade",
        cause_pit = "Swallowed by the Blood Pit",
        cause_zombie = "Dragged Down by a Crawling Zombie",
        cause_noose = "Snared by a Hanging Noose",
        cause_barricade = "Crushed Against Cursed Barricade",
        cause_bloodhand = "Dragged Into the Wall by Blood Hands",
    },
}

---@param lang string "zh-TW" or "en"
function Locale.SetLang(lang)
    if STRINGS[lang] then
        currentLang_ = lang
    end
end

---@return string
function Locale.GetLang()
    return currentLang_
end

---@return string
function Locale.ToggleLang()
    if currentLang_ == "zh-TW" then
        currentLang_ = "en"
    else
        currentLang_ = "zh-TW"
    end
    return currentLang_
end

---@param key string
---@return string
function Locale.T(key)
    local dict = STRINGS[currentLang_] or STRINGS["zh-TW"]
    return dict[key] or STRINGS["en"][key] or key
end

---@param biomeKey string
---@return string
function Locale.BiomeName(biomeKey)
    return Locale.T("biome_" .. biomeKey)
end

return Locale
