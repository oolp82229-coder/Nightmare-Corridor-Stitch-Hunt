const EN = {
  title_kicker: "A NIGHTMARE YOU CAN'T OUTRUN", title: "NIGHTMARE CORRIDOR: STITCH HUNT", subtitle: "Don't look back. It learned your footsteps.",
  male_character: "LIN MO", male_role: "MALE PROTAGONIST", female_character: "SU WAN", female_role: "FEMALE SURVIVOR",
  sfx_short: "SFX", on_short: "ON", off_short: "OFF",
  personal_best: "PERSONAL BEST", language: "LANGUAGE", survivor: "SURVIVOR", difficulty: "DIFFICULTY",
  easy: "EASY", normal: "NORMAL", hard: "HARD", start: "START GAME", settings: "SETTINGS", leaderboard: "LEADERBOARD", archives: "HORROR ARCHIVES",
  controls_hint: "A/D or ←/→ move · W/↑ jump · S/↓ slide · Space strobe · swipe to move",
  score: "SCORE", distance: "DISTANCE", best: "BEST", sanity: "SANITY", battery: "STROBE CELL", resume: "RESUME", back_title: "BACK TO TITLE",
  title_full: "Nightmare Corridor: Stitch Hunt", difficulty_easy: "Three lives. Sparse traps, a bright beam, and slower pursuit.", difficulty_normal: "Two lives. Mostly single hazards with an occasional pair.", difficulty_hard: "One hit. Faster pursuit, thicker fog, but fewer back-to-back hazards.",
  settings_kicker: "SURVIVOR CONFIGURATION", bgm: "BGM VOLUME", sfx: "SFX VOLUME", touch_sensitivity: "TOUCH SENSITIVITY", low: "LOW", medium: "MEDIUM", high: "HIGH",
  graphics: "GRAPHICS MODE", power: "POWER SAVE · 512", cinematic: "CINEMATIC ULTRA · 1024", camera_view: "CAMERA VIEW", first_person: "FIRST PERSON · ON", third_person: "THIRD PERSON · ON", vibration: "VIBRATION", close: "CLOSE",
  leaderboard_kicker: "WHO MADE IT FARTHEST?", archives_kicker: "RECOVERED FROM THE DARK", personal_best: "PERSONAL BEST",
  rift_kicker: "THE CORRIDOR TEARS OPEN", rift_title: "CHOOSE ONE BLESSING", rift_subtitle: "The next realm is hungry. Take something with you.", choose: "TAKE THIS",
  qte_kicker: "IT HAS YOU", qte_title: "BREAK FREE!", qte_hint: "Tap, press Space, or swipe — now!", qte_button: "MASH TO ESCAPE",
  paused_kicker: "THE HALL IS LISTENING", paused: "PAUSED", gameover_kicker: "THE STITCHES ARE SET", gameover: "CONSUMED BY THE CORRIDOR",
  retry: "TRY AGAIN", new_record: "NEW PERSONAL BEST", cause: "Taken by the thing in the corridor", cause_monster: "Devoured by the Flesh Amalgam", cause_guillotine: "Sliced by the guillotine", cause_noose: "Caught in the hanging noose", cause_pit: "Swallowed by the blood pit", cause_zombie: "Crushed by the steel locker", cause_barricade: "Crushed against the barricade", cause_bloodhand: "Dragged into the wall by blood hands", locked: "FILE SEALED — recover a tape in a run.",
  lore_progress: "Recovered files: {found} / {total}", event_blackout: "BLACKOUT — the lamps are dead", event_bloodhand: "BLOOD HAND — lane {lane} sealed", event_whispers: "PHANTOM WHISPERS — sedatives restore twice as much",
  invert_warning: "MIND INTRUSION — controls about to turn", invert_active: "LEFT / RIGHT INVERTED", low_sanity: "SANITY CRITICAL — the walls are breathing",
  portal: "SPATIAL RIFT — ENTERING {biome}", ward: "TALISMAN WARD", strobe_ready: "STROBE READY", new_tape: "ARCHIVE RECOVERED: {name}", tape_duplicate: "TAPE RECOVERED · +220",
  pill: "SEDATIVE · +{amount} SANITY", talisman: "TALISMAN WARD REFRESHED", battery_pickup: "CELL RECHARGED", near_miss: "CLOSE ENOUGH TO FEEL ITS BREATH",
  obstacle_jump: "JUMP ↑ · CLEAR THE LOW BARRICADE", obstacle_slide: "SLIDE ↓ · PASS UNDER THE HANGING NET",
  obstacle_dodge: "DODGE ↔ · SWITCH LANES", obstacle_fake: "HALLUCINATION · KEEP RUNNING",
  strobe_toast: "HIGH-VOLTAGE FLASH — IT SCREAMS", qte_success: "YOU BROKE FREE", hit: "WOUNDED — keep moving", paused_description: "Catch your breath. It won't.",
  biome_slaughter: "BLOODY SLAUGHTERHOUSE", biome_puppet: "WATCHING PUPPET HOUSE", biome_mirror: "ENDLESS MIRROR CORRIDOR",
  biome_morgue: "CORRODED SUB-MORGUE", biome_chapel: "CHARRED CHAPEL", biome_lab: "ABYSSAL BIO-LAB",
  buff_overload: "HV OVERLOAD", buff_overload_desc: "Strobe clears farther ahead and refunds charge for every threat it destroys.",
  buff_adrenaline: "ADRENALINE", buff_adrenaline_desc: "Snap between lanes faster and regain 15 SAN.",
  buff_mindaegis: "MIND AEGIS", buff_mindaegis_desc: "Block the next control inversion and regain 20 SAN.",
  buff_bloodpact: "BLOOD PACT", buff_bloodpact_desc: "Gain a permanent score multiplier and recharge 25% of the strobe cell.",
  buff_secondwind: "SECOND WIND", buff_secondwind_desc: "Recover one life, or gain a six-second ward at full health.",
  lore_01_title: "01 · THE FLESH AMALGAM", lore_01_body: "Subject 09 is a predator stitched from nine missing test subjects. High-voltage light drives it back—but never for long.",
  lore_02_title: "02 · LIN MO'S FIELD DOSSIER", lore_02_body: "Former anomaly investigator. He entered the sub-morgue three weeks ago and found a corridor that folds back on itself.",
  lore_03_title: "03 · SU WAN'S LAST ENTRY", lore_03_body: "“My sister calls from beneath the mirror floor. Each time I look down, my reflection has grown another hand.”",
  lore_04_title: "04 · DOLLS & REFLECTIONS", lore_04_body: "Porcelain eyes follow every heartbeat. When sanity fails, false obstacles flicker into the real path.",
  lore_05_title: "05 · COLD STORAGE / DEEP SEA", lore_05_body: "Corrosive growth spread through the morgue. Far below, the bio-lab's specimen tanks broke during a blackout.",
  lore_06_title: "06 · THE CHAPEL PRAYER", lore_06_body: "“This is no hallway. It eats memories. Every rift brings you closer to escape—or to becoming the next stitch.”",
  npc: "CHALLENGER", player: "YOU", no_records: "No escape records yet."
};

const ZH = {
  title_kicker: "一場無法逃離的夢魘", title: "噩夢迴廊：縫合追獵", subtitle: "別回頭。牠已記住你的腳步。",
  male_character: "林默", male_role: "男主角（調查員）", female_character: "蘇晚", female_role: "女主角（倖存者）",
  sfx_short: "音效", on_short: "開", off_short: "關",
  personal_best: "個人最佳", language: "語言", survivor: "倖存者", difficulty: "難度", easy: "簡單", normal: "普通", hard: "困難",
  start: "開始遊戲", settings: "系統設定", leaderboard: "逃亡排行", archives: "恐怖檔案", controls_hint: "A/D 或 ←/→ 換道 · W/↑ 跳躍 · S/↓ 滑鏟 · 空白鍵爆閃 · 滑動操作",
  score: "分數", distance: "距離", best: "最高", sanity: "理智 SAN", battery: "爆閃電池", resume: "繼續逃亡", back_title: "回到主選單",
  difficulty_easy: "三格生命、陷阱稀疏、光束更亮更寬，怪物追擊較慢。", difficulty_normal: "兩格生命，以單一陷阱為主，偶爾同時出現兩個。", difficulty_hard: "一擊必殺、怪物追擊更快、濃霧較重，但連續陷阱較少。",
  settings_kicker: "倖存者系統設定", bgm: "背景音樂音量", sfx: "音效音量", touch_sensitivity: "觸控靈敏度", low: "低", medium: "中", high: "高",
  graphics: "畫質模式", power: "流暢省電 · 512", cinematic: "極致電影 · 1024", camera_view: "遊玩視角", first_person: "第一人稱 · 開", third_person: "第三人稱 · 開", vibration: "震動回饋", close: "關閉",
  leaderboard_kicker: "誰逃得最遠？", archives_kicker: "從黑暗中回收", rift_kicker: "迴廊撕裂了", rift_title: "選擇一項異界祝福", rift_subtitle: "下一個領域飢腸轆轆，帶點東西上路。", choose: "吸收強化",
  qte_kicker: "牠抓住你了", qte_title: "掙脫巨爪！", qte_hint: "狂點、按空白鍵或快速滑動！", qte_button: "狂點掙脫",
  paused_kicker: "迴廊正在聆聽", paused: "已暫停", gameover_kicker: "縫線已經收緊", gameover: "你被迴廊吞噬了", retry: "再次逃亡",
  new_record: "刷新個人紀錄", cause: "被迴廊中的怪物吞噬", cause_monster: "遭血肉縫合怪吞噬", cause_guillotine: "遭斷頭台斬殺", cause_noose: "被垂落的絞刑繩纏住", cause_pit: "墜入血坑", cause_zombie: "撞上大型醫療鐵櫃", cause_barricade: "撞上詛咒封鎖壁", cause_bloodhand: "遭血手拖入牆中", locked: "檔案封存中——在逃亡時找回錄音帶。",
  lore_progress: "已回收檔案：{found} / {total}", event_blackout: "停電危機——燈光全滅", event_bloodhand: "血手封路——第 {lane} 跑道遭封鎖",
  event_whispers: "幻聽低語——鎮定藥效果加倍", invert_warning: "精神干擾——左右即將反轉", invert_active: "左右方向已反轉", low_sanity: "理智崩潰——牆壁正在呼吸",
  portal: "空間撕裂——進入{biome}", ward: "縫合符佑", strobe_ready: "爆閃已就緒", new_tape: "解鎖檔案：{name}", tape_duplicate: "回收錄音帶 · +220",
  pill: "鎮定藥 · 理智 +{amount}", talisman: "符佑倒數已刷新", battery_pickup: "爆閃電池已充能", near_miss: "牠的呼吸擦身而過",
  obstacle_jump: "跳躍 ↑ · 越過低矮拒馬", obstacle_slide: "滑鏟 ↓ · 鑽過懸掛鐵網",
  obstacle_dodge: "左右閃躲 ↔ · 換道避開", obstacle_fake: "理智幻象 · 繼續直行",
  strobe_toast: "高壓爆閃——牠發出尖叫", qte_success: "你掙脫了巨爪", hit: "身負重傷——繼續跑", paused_description: "喘口氣吧。牠不會停下。",
  biome_slaughter: "滴血的廢棄屠宰場", biome_puppet: "詭異木偶屋", biome_mirror: "無盡鏡像迴廊", biome_morgue: "腐蝕地下停屍間", biome_chapel: "焦黑詭異教堂", biome_lab: "深海異變實驗室",
  buff_overload: "高壓超載", buff_overload_desc: "爆閃距離增加，每摧毀一個威脅都能返還電量。",
  buff_adrenaline: "腎上腺素", buff_adrenaline_desc: "換道更迅捷，並恢復 15 點理智。",
  buff_mindaegis: "理智護盾", buff_mindaegis_desc: "抵銷下一次方向反轉，並恢復 20 點理智。",
  buff_bloodpact: "血契貪婪", buff_bloodpact_desc: "永久提高分數倍率，並補充 25% 爆閃電量。",
  buff_secondwind: "絕境求生", buff_secondwind_desc: "恢復一格生命；滿血時獲得六秒符佑。",
  lore_01_title: "01 · 血肉縫合怪", lore_01_body: "09號是由九名失蹤受試者縫合而成的掠食者。高壓強光能將牠逼退——但撐不了太久。",
  lore_02_title: "02 · 林默調查檔案", lore_02_body: "前異常現象調查員。三週前他進入地下停屍間，發現迴廊會不斷折返。",
  lore_03_title: "03 · 蘇晚的最後日記", lore_03_body: "「姐姐在鏡面地板下呼喚我。每次低頭，倒影就多長出一隻手。」",
  lore_04_title: "04 · 木偶與倒影", lore_04_body: "瓷偶的眼睛追蹤每一次心跳。理智崩潰時，虛假的障礙會混入真實道路。",
  lore_05_title: "05 · 冷藏庫與深海", lore_05_body: "腐蝕組織蔓延到停屍間。更深處的生物實驗室在停電時，培養槽全數破裂。",
  lore_06_title: "06 · 聖堂禱詞", lore_06_body: "「這不是走廊，而是吞噬記憶的循環。每次穿越裂縫，你離逃脫更近，也更接近成為下一道縫線。」",
  npc: "挑戰者", player: "你", no_records: "尚無逃亡紀錄。"
};

const JA = {
  title_kicker: "逃げきれない悪夢", title: "ナイトメア・コリドー：スティッチ・ハント", subtitle: "振り返るな。足音を覚えられた。",
  male_character: "リン・モー", male_role: "調査員", female_character: "スー・ワン", female_role: "生存者",
  sfx_short: "効果音", on_short: "入", off_short: "切",
  personal_best: "自己ベスト", language: "言語", survivor: "生存者", difficulty: "難易度", easy: "イージー", normal: "ノーマル", hard: "ハード",
  start: "ゲーム開始", settings: "システム設定", leaderboard: "脱出ランキング", archives: "恐怖アーカイブ", controls_hint: "A/D・←/→ レーン移動 · W/↑ ジャンプ · S/↓ スライド · Space フラッシュ · スワイプ操作",
  score: "スコア", distance: "距離", best: "ベスト", sanity: "正気度", battery: "フラッシュ電池", resume: "再開", back_title: "タイトルへ戻る",
  difficulty_easy: "ライフ3。罠は少なめ、光束は明るく広く、追跡も緩やか。", difficulty_normal: "ライフ2。罠は基本1つで、ときどき2つ同時に出現。", difficulty_hard: "一撃で終了。追跡は速く霧は濃いが、連続する罠は少なめ。",
  settings_kicker: "生存者設定", bgm: "BGM音量", sfx: "効果音音量", touch_sensitivity: "タッチ感度", low: "低", medium: "中", high: "高",
  graphics: "画質モード", power: "省電力 · 512", cinematic: "シネマティック · 1024", camera_view: "視点", first_person: "一人称視点 · ON", third_person: "三人称視点 · ON", vibration: "バイブレーション", close: "閉じる",
  leaderboard_kicker: "最も遠くまで逃げたのは？", archives_kicker: "闇から回収された記録", rift_kicker: "回廊が裂ける", rift_title: "祝福をひとつ選べ", rift_subtitle: "次の領域が待ち受ける。何かを持っていけ。", choose: "これを選ぶ",
  qte_kicker: "捕まった", qte_title: "振りほどけ！", qte_hint: "タップ、Space、または素早くスワイプ！", qte_button: "連打して脱出",
  paused_kicker: "廊下が聞いている", paused: "一時停止", gameover_kicker: "縫い目が閉じた", gameover: "回廊に飲み込まれた", retry: "もう一度挑戦",
  new_record: "自己ベスト更新", cause: "回廊の怪物に捕らわれた", cause_monster: "肉の縫合体に飲み込まれた", cause_guillotine: "ギロチンに切り裂かれた", cause_noose: "首吊り縄に捕らわれた", cause_pit: "血の穴に落ちた", cause_zombie: "大型医療ロッカーに激突した", cause_barricade: "呪われた障壁に激突した", cause_bloodhand: "血の手に壁へ引きずり込まれた", locked: "封印中 — 走行中にテープを回収しよう。",
  lore_progress: "回収した記録：{found} / {total}", event_blackout: "停電 — 照明が消えた", event_bloodhand: "血の手 — レーン{lane}封鎖",
  event_whispers: "幻聴 — 鎮静剤の効果が2倍", invert_warning: "精神侵入 — 操作が反転する", invert_active: "左右操作が反転中", low_sanity: "正気度危機 — 壁が息をしている",
  portal: "空間の裂け目 — {biome}へ", ward: "護符の加護", strobe_ready: "フラッシュ準備完了", new_tape: "記録を回収：{name}", tape_duplicate: "テープ回収 · +220",
  pill: "鎮静剤 · 正気度 +{amount}", talisman: "護符の時間を更新", battery_pickup: "電池を充電", near_miss: "吐息がかすめた",
  obstacle_jump: "ジャンプ ↑ · 低い柵を越えろ", obstacle_slide: "スライド ↓ · 吊り網の下をくぐれ",
  obstacle_dodge: "左右へ回避 ↔ · レーンを移動", obstacle_fake: "幻覚 · そのまま走れ",
  strobe_toast: "高電圧フラッシュ — 怪物が叫ぶ", qte_success: "振りほどいた", hit: "負傷 — 走り続けろ", paused_description: "息を整えろ。あれは止まらない。",
  biome_slaughter: "血塗られた屠殺場", biome_puppet: "見つめる人形の館", biome_mirror: "終わりなき鏡の回廊", biome_morgue: "腐食した地下遺体安置所", biome_chapel: "黒焦げの礼拝堂", biome_lab: "深海変異研究所",
  buff_overload: "高電圧過負荷", buff_overload_desc: "フラッシュの範囲が広がり、脅威を壊すたびに電力を回復。",
  buff_adrenaline: "アドレナリン", buff_adrenaline_desc: "レーン移動が速くなり、正気度を15回復。",
  buff_mindaegis: "精神の護り", buff_mindaegis_desc: "次の左右反転を防ぎ、正気度を20回復。",
  buff_bloodpact: "血の契約", buff_bloodpact_desc: "スコア倍率が恒久上昇し、電池を25%充電。",
  buff_secondwind: "起死回生", buff_secondwind_desc: "ライフを1回復。満タンなら6秒間の護符を得る。",
  lore_01_title: "01 · 肉の縫合体", lore_01_body: "被験体09は失踪した9人を縫い合わせた捕食者。高電圧の光で後退するが、長くは続かない。",
  lore_02_title: "02 · リン・モーの調査記録", lore_02_body: "元異常現象調査員。3週間前に地下遺体安置所へ入り、折り畳まれる回廊を発見した。",
  lore_03_title: "03 · スー・ワンの最後の日記", lore_03_body: "「鏡の床の下から姉の声がする。覗くたび、映る私には手がひとつ増えている。」",
  lore_04_title: "04 · 人形と反射像", lore_04_body: "陶器の目は鼓動を追う。正気を失うと、偽の障害物が本当の道に現れる。",
  lore_05_title: "05 · 冷蔵庫と深海", lore_05_body: "腐食した肉が遺体安置所に広がった。深海研究所の培養槽は停電の夜にすべて割れた。",
  lore_06_title: "06 · 礼拝堂の祈り", lore_06_body: "「ここは廊下ではない。記憶を喰らう輪だ。裂け目を越えるたび、脱出にも次の縫い目にも近づく。」",
  npc: "挑戦者", player: "あなた", no_records: "脱出記録はまだありません。"
};

const KO = {
  title_kicker: "달아날 수 없는 악몽", title: "나이트메어 코리더: 스티치 헌트", subtitle: "뒤돌아보지 마. 발소리를 기억했어.",
  male_character: "린모", male_role: "조사관", female_character: "쑤완", female_role: "생존자",
  sfx_short: "효과음", on_short: "켜짐", off_short: "꺼짐",
  personal_best: "개인 최고 기록", language: "언어", survivor: "생존자", difficulty: "난이도", easy: "쉬움", normal: "보통", hard: "어려움",
  start: "게임 시작", settings: "시스템 설정", leaderboard: "탈출 순위", archives: "공포 기록실", controls_hint: "A/D 또는 ←/→ 이동 · W/↑ 점프 · S/↓ 슬라이드 · Space 섬광 · 스와이프 조작",
  score: "점수", distance: "거리", best: "최고", sanity: "정신력", battery: "섬광 전지", resume: "계속하기", back_title: "타이틀로",
  difficulty_easy: "생명 3개. 함정이 드물고 광선이 밝고 넓으며 추격이 느립니다.", difficulty_normal: "생명 2개. 대부분 함정 하나, 가끔 두 개가 함께 나옵니다.", difficulty_hard: "한 번 맞으면 끝. 추격은 빠르고 안개는 짙지만 연속 함정은 줄었습니다.",
  settings_kicker: "생존자 설정", bgm: "배경 음악 음량", sfx: "효과음 음량", touch_sensitivity: "터치 감도", low: "낮음", medium: "보통", high: "높음",
  graphics: "그래픽 모드", power: "절전 · 512", cinematic: "시네마틱 · 1024", camera_view: "카메라 시점", first_person: "1인칭 · 켜짐", third_person: "3인칭 · 켜짐", vibration: "진동", close: "닫기",
  leaderboard_kicker: "누가 가장 멀리 갔을까?", archives_kicker: "어둠에서 회수한 기록", rift_kicker: "복도가 찢어진다", rift_title: "축복 하나를 선택하라", rift_subtitle: "다음 영역이 기다린다. 무언가 챙겨 가라.", choose: "선택하기",
  qte_kicker: "붙잡혔다", qte_title: "뿌리쳐!", qte_hint: "탭, Space, 또는 빠르게 스와이프!", qte_button: "연타해서 탈출",
  paused_kicker: "복도가 듣고 있다", paused: "일시 정지", gameover_kicker: "바느질이 끝났다", gameover: "복도에 삼켜졌다", retry: "다시 도전",
  new_record: "개인 최고 기록 갱신", cause: "복도의 괴물에게 붙잡혔다", cause_monster: "살점 봉합체에게 삼켜졌다", cause_guillotine: "단두대에 베였다", cause_noose: "매달린 올가미에 붙잡혔다", cause_pit: "핏빛 구덩이에 빠졌다", cause_zombie: "대형 의료 사물함에 부딪혔다", cause_barricade: "저주받은 바리케이드에 부딪혔다", cause_bloodhand: "핏빛 손에 벽으로 끌려갔다", locked: "봉인된 파일 — 달리는 동안 테이프를 찾아라.",
  lore_progress: "회수한 기록: {found} / {total}", event_blackout: "정전 — 조명이 꺼졌다", event_bloodhand: "핏빛 손 — {lane}번 레인 봉쇄",
  event_whispers: "환청 — 진정제 효과 2배", invert_warning: "정신 침입 — 조작이 곧 반전된다", invert_active: "좌우 조작 반전 중", low_sanity: "정신력 위기 — 벽이 숨 쉰다",
  portal: "공간 균열 — {biome} 진입", ward: "부적 보호", strobe_ready: "섬광 준비 완료", new_tape: "기록 해독: {name}", tape_duplicate: "테이프 회수 · +220",
  pill: "진정제 · 정신력 +{amount}", talisman: "부적 시간 갱신", battery_pickup: "전지 충전", near_miss: "숨결이 스쳤다",
  obstacle_jump: "점프 ↑ · 낮은 바리케이드를 넘어", obstacle_slide: "슬라이드 ↓ · 매달린 그물 아래로",
  obstacle_dodge: "좌우 회피 ↔ · 레인 변경", obstacle_fake: "환각 · 계속 달려",
  strobe_toast: "고전압 섬광 — 괴물이 비명을 지른다", qte_success: "붙잡힘에서 탈출했다", hit: "부상 — 계속 달려", paused_description: "숨을 골라. 저것은 멈추지 않아.",
  biome_slaughter: "피투성이 도살장", biome_puppet: "응시하는 인형의 집", biome_mirror: "끝없는 거울 복도", biome_morgue: "부식된 지하 영안실", biome_chapel: "불탄 기괴한 예배당", biome_lab: "심해 변이 연구소",
  buff_overload: "고전압 과부하", buff_overload_desc: "섬광 범위가 늘고 위협을 부술 때마다 전지를 돌려받는다.",
  buff_adrenaline: "아드레날린", buff_adrenaline_desc: "레인 이동이 빨라지고 정신력 15 회복.",
  buff_mindaegis: "정신 방패", buff_mindaegis_desc: "다음 좌우 반전을 막고 정신력 20 회복.",
  buff_bloodpact: "피의 계약", buff_bloodpact_desc: "점수 배율이 영구 상승하고 전지를 25% 충전.",
  buff_secondwind: "기사회생", buff_secondwind_desc: "생명 1 회복. 이미 가득 찼다면 6초 부적 보호.",
  lore_01_title: "01 · 살점 봉합체", lore_01_body: "실험체 09는 실종된 실험 대상 아홉을 꿰맨 포식자다. 고전압 빛에 물러나지만 오래가진 않는다.",
  lore_02_title: "02 · 린모 조사 기록", lore_02_body: "전직 이상현상 조사관. 3주 전 지하 영안실에 들어갔다가 접히는 복도를 발견했다.",
  lore_03_title: "03 · 쑤완의 마지막 일기", lore_03_body: "“거울 바닥 아래에서 언니가 불러. 내려다볼 때마다 비친 내 손이 하나씩 늘어나.”",
  lore_04_title: "04 · 인형과 반영", lore_04_body: "도자기 눈은 심장 박동을 따라간다. 정신력이 무너지면 가짜 장애물이 진짜 길에 나타난다.",
  lore_05_title: "05 · 냉동실과 심해", lore_05_body: "부식된 생체 조직이 영안실을 뒤덮었다. 심해 연구소의 배양 탱크는 정전의 밤에 모두 깨졌다.",
  lore_06_title: "06 · 예배당의 기도", lore_06_body: "“여긴 복도가 아니다. 기억을 먹는 순환이다. 균열을 지날 때마다 탈출에도 다음 바늘땀에도 가까워진다.”",
  npc: "도전자", player: "플레이어", no_records: "아직 탈출 기록이 없습니다."
};

const LANGUAGES = { en: EN, "zh-TW": ZH, ja: JA, ko: KO };
const BIOME_NAMES = {
  en: ["BLOODY SLAUGHTERHOUSE", "WATCHING PUPPET HOUSE", "ENDLESS MIRROR CORRIDOR", "CORRODED SUB-MORGUE", "CHARRED CHAPEL", "ABYSSAL BIO-LAB"],
  "zh-TW": ["滴血的廢棄屠宰場", "詭異木偶屋", "無盡鏡像迴廊", "腐蝕地下停屍間", "焦黑詭異教堂", "深海異變實驗室"],
  ja: ["血塗られた屠殺場", "見つめる人形の館", "終わりなき鏡の回廊", "腐食した地下遺体安置所", "黒焦げの礼拝堂", "深海変異研究所"],
  ko: ["피투성이 도살장", "응시하는 인형의 집", "끝없는 거울 복도", "부식된 지하 영안실", "불탄 기괴한 예배당", "심해 변이 연구소"]
};

export class Locale {
  constructor(language = "en") {
    this.language = LANGUAGES[language] ? language : "en";
  }
  set(language) {
    if (LANGUAGES[language]) this.language = language;
  }
  t(key, vars = {}) {
    const text = LANGUAGES[this.language][key] ?? EN[key] ?? key;
    return text.replace(/\{(\w+)\}/g, (_, name) => String(vars[name] ?? `{${name}}`));
  }
  biome(index) {
    return (BIOME_NAMES[this.language] || BIOME_NAMES.en)[index] || BIOME_NAMES.en[index];
  }
}
