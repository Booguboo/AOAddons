-- BossCaller: Russian/English interface strings.

local Locale = {}

local STRINGS = {
    ru = {
        tabTitle = "BossCaller",
        selectBoss = "Выберите босса слева",
        notificationsTitle = "Уведомления",
        showPanel = "Показать панель",
        showFightWindow = "Окно боя",
        fightHeader = "Таймер боя: %s   HP босса: %s",
        mechanicsTitle = "Механики босса",
        mechanicsForBoss = "Механики: %s",
        mechanicsEmpty = "Механики для этого босса пока не добавлены.",
        mechanicsSelectBoss = "Выберите босса во вкладке BossCaller.",
        playSound = "Слушать",
        sound1 = "Звук 1 (Tick)",
        sound2 = "Звук 2 (Def)",
        sound3 = "Звук 3 (Kick)",
        mechStart = "Начало боя",
        mechRukaki = "Призраки рубаки",
        mechTopot = "Сокрушительный топот — нажать деф на середине каста",
        mechCharoplety = "Призраки чароплёта",
        mechIgnition = "Воспламенение — почистить после каста",
        mechMobs = "Мобы — убить",
        mechColumn70 = "Одержимая бричка 70% — зайти за колону",
        mechGromily = "Призраки громилы — развести",
        mechSmash = "Размашистый удар — нажать деф",
        mechSaboteur = "Призрак диверсанта — засапать и убить",
        mechAddlater = "Дебафф #ADDLATER — управлять бричкой / почистить",
        mechColumn30 = "30% HP — зайти за колону, хилить до конца боя",
        mechCrystals = "Триумфальная колонна 75% — убить все кристаллы",
        panelHandle = "BossCaller — панель уведомлений",
        panelBody = "Здесь будут отображаться текстовые уведомления.",
        sectionSadrok = "Садрок",
        sectionCitadel = "Цитадель Нихаза",
        sectionObservatory = "Обсерватория",
        turn1 = "Первый оборот",
        turn2 = "Второй оборот",
        turn3 = "Третий оборот",
        turn4 = "Четвёртый оборот",
        turn5 = "Пятый оборот",
        bossBrichka = "Бричка",
        bossVdova = "Вдова",
        bossBartosh = "Бартош",
        bossGrigory = "Григорий",
        bossMobs = "Мобы",
        bossKhedus = "Хедус",
        bossAvior = "Авиор",
        bossMirakh = "Мирах",
        bossIranokh = "Иранох",
        bossDeadKing = "Мёртвый Король",
        bossBloodyEye = "Кровавое Око",
        bossNihil = "Нихиль",
        bossTalos = "Талос",
        bossMechBogatyr = "Механический богатырь",
        bossKhykhdun = "Хыхдун Третий",
        bossKanaan = "Канаан",
        bossEvrial = "Эвриаль",
        bossAtZako = "Ат-Зако",
        bossGreatDragon = "Великий Дракон",
        bossArmand = "Арманд ди Дисер",
        bossKayradzh = "Кайрадж",
        bossSmeyana = "Смеяна",
        bossTep = "Тэп",
        bossConclave = "Конклав",
        bossIero = "Иеро",
        bossKopyto = "Копыто",
        bossProphet = "Пророк",
        bossSkitalets = "Скиталец",
        bossKosmos = "Космос",
    },
    en = {
        tabTitle = "BossCaller",
        selectBoss = "Select a boss on the left",
        notificationsTitle = "Notifications",
        showPanel = "Show panel",
        showFightWindow = "Fight window",
        fightHeader = "Fight timer: %s   Boss HP: %s",
        mechanicsTitle = "Boss mechanics",
        mechanicsForBoss = "Mechanics: %s",
        mechanicsEmpty = "No mechanics have been added for this boss yet.",
        mechanicsSelectBoss = "Select a boss in the BossCaller tab.",
        playSound = "Play",
        sound1 = "Sound 1 (Tick)",
        sound2 = "Sound 2 (Def)",
        sound3 = "Sound 3 (Kick)",
        mechStart = "Fight start",
        mechRukaki = "Ghost cutthroats",
        mechTopot = "Crushing stomp — use defense mid-cast",
        mechCharoplety = "Ghost spellcasters",
        mechIgnition = "Ignition — cleanse after cast",
        mechMobs = "Mobs — kill",
        mechColumn70 = "Possessed carriage 70% — hide behind the column",
        mechGromily = "Ghost bruisers — spread out",
        mechSmash = "Sweeping strike — use defense",
        mechSaboteur = "Ghost saboteur — soak and kill",
        mechAddlater = "Debuff #ADDLATER — control carriage / cleanse",
        mechColumn30 = "30% HP — hide behind the column, heal until the end",
        mechCrystals = "Triumphal column 75% — destroy all crystals",
        panelHandle = "BossCaller — notification panel",
        panelBody = "Text notifications will be displayed here.",
        sectionSadrok = "Sadrok",
        sectionCitadel = "Citadel of Nihaz",
        sectionObservatory = "Observatory",
        turn1 = "First turn",
        turn2 = "Second turn",
        turn3 = "Third turn",
        turn4 = "Fourth turn",
        turn5 = "Fifth turn",
        bossBrichka = "Brichka",
        bossVdova = "Vdova",
        bossBartosh = "Bartosh",
        bossGrigory = "Grigory",
        bossMobs = "Mobs",
        bossKhedus = "Khedus",
        bossAvior = "Avior",
        bossMirakh = "Mirakh",
        bossIranokh = "Iranokh",
        bossDeadKing = "Dead King",
        bossBloodyEye = "Bloody Eye",
        bossNihil = "Nihil",
        bossTalos = "Talos",
        bossMechBogatyr = "Mechanical Bogatyr",
        bossKhykhdun = "Khykhdun the Third",
        bossKanaan = "Kanaan",
        bossEvrial = "Evrial",
        bossAtZako = "At-Zako",
        bossGreatDragon = "Great Dragon",
        bossArmand = "Armand di Diser",
        bossKayradzh = "Kayradzh",
        bossSmeyana = "Smeyana",
        bossTep = "Tep",
        bossConclave = "Conclave",
        bossIero = "Iero",
        bossKopyto = "Kopyto",
        bossProphet = "Prophet",
        bossSkitalets = "Skitalets",
        bossKosmos = "Kosmos",
    },
}

local language = "ru"

function Locale.SetLanguage(lang)
    if lang == "ru" or lang == "en" then
        language = lang
    end
end

function Locale.GetLanguage()
    return language
end

function Locale.Get(key)
    local tableForLang = STRINGS[language] or STRINGS.ru
    local value = tableForLang[key]
    if value == nil then
        value = STRINGS.ru[key]
    end
    return value or tostring(key)
end

function Locale.GetIn(lang, key)
    local tableForLang = STRINGS[lang] or STRINGS.ru
    local value = tableForLang[key]
    if value == nil then
        value = STRINGS.ru[key]
    end
    return value or tostring(key)
end

Global("BCLocale", Locale)
