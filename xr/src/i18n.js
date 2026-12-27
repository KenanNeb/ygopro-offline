// Interface words of the XR front end. Card names and texts come from the locale card databases.
const STRINGS = {
  az: {
    offline: { ready: 'Oyun cihazda saxlandı: internetsiz də açılır', update: 'Yeni versiya hazırdır', reload: 'Yenilə', install: 'Quraşdır' },
    enterVR: 'VR-a gir', enterAR: 'AR-ı aç (telefon)', noXR: 'Bu cihazda VR/AR yoxdur, siçanla sınayın',
    draw: 'Kart çək', phase: 'Növbəti faza', swap: 'Tərəfi dəyiş', lpMe: 'Mənim LP −500', lpOpp: 'Rəqib LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Mövqe', toGrave: 'Qəbirə', banish: 'Sürgün', toHand: 'Ələ', toDeck: 'Destəyə', set: 'Gizli qoy', cancel: 'Ləğv',
    place: 'Masanı qoymaq üçün stola toxunun', replace: 'Yenidən yerləşdir', bigger: 'Böyüt', smaller: 'Kiçilt',
    exitVR: 'VR-dan çıx', recenter: 'Masanı qarşına gətir', noMotion: 'Telefonun hərəkət sensoru cavab vermir', newDuel: 'Yeni duel', exitAR: 'Kameranı bağla', soundOn: 'Səs: açıq', soundOff: 'Səs: bağlı', monsters3d: 'Canavarlar: 3D', monstersCards: 'Canavarlar: kart', dropNo: 'Bu kartı ora qoymaq olmaz',
    pickZone: 'Kartı qoymaq üçün zonaya toxunun', turn: 'Növbə', player: 'Oyunçu',
    phases: ['Çəkmə', 'Hazırlıq', 'Əsas 1', 'Döyüş', 'Əsas 2', 'Son'],
    actions: { summon: 'Çağır', spsummon: 'Xüsusi çağır', mset: 'Gizli qoy', sset: 'Gizli qoy', reposition: 'Mövqeyi dəyiş', activate: 'Aktivləşdir', attack: 'Hücum et', toBattle: 'Döyüş fazası', toMain2: 'Əsas faza 2', endTurn: 'Növbəni bitir' },
    opponent: 'Rəqib', autoChose: 'Seçimi indilik özüm etdim', waitTurn: 'Rəqibin növbəsidir', duelOver: 'Duel bitdi', youWin: 'Siz qazandınız', youLose: 'Rəqib qazandı', stuck: 'Duel bu seçimdə dayandı: bu kartın seçimi hələ dəstəklənmir', noRules: 'Qayda mühərriki yüklənmədi, sərbəst masa açıldı',
    zones: { hand: 'Əl', mzone: 'Canavar zonası', szone: 'Sehr/Tələ zonası', field: 'Sahə zonası', emz: 'Əlavə canavar zonası', grave: 'Qəbir', banished: 'Sürgün', extra: 'Əlavə destə', deck: 'Destə', overlay: 'Material', theirs: 'rəqib' },
    prompt: {
      goFirst: 'Duelə birinci siz başlayırsınız?', yesno: 'Bəli, yoxsa xeyr?', option: 'Birini seçin', chain: 'Zəncirə effekt əlavə edirsiniz?', chainForced: 'Bu effekt aktivləşməlidir', cards: 'Kart seçin', tribute: 'Qurban seçin',
      place: 'Kart üçün zona seçin', disfield: 'Zona seçin', position: 'Mövqe seçin', sum: 'Cəmi tamamlayan kartları seçin', counter: 'Götürüləcək sayğacları seçin', sort: 'Kartları sıraya düzün',
      race: 'Tip seçin', attribute: 'Atribut seçin', number: 'Rəqəm seçin', name: 'Kart adı seçin', rps: 'Daş, qayçı, kağız',
      confirm: 'Təsdiqlə', yes: 'Bəli', no: 'Xeyr', pass: 'Zəncir qurma', finish: 'Bitir', reset: 'Sıfırla', anyOrder: 'Fərq etməz', more: 'Daha çox', back: 'Geri',
      positions: { 1: 'Açıq hücum', 2: 'Gizli hücum', 4: 'Açıq müdafiə', 8: 'Gizli müdafiə' }, hands: ['Qayçı', 'Daş', 'Kağız'],
      notAccepted: 'Bu seçim qəbul olunmadı, başqasını seçin', chooseForMe: 'Mənim əvəzimə seç', waitOther: 'Növbəti seçim 2-ci oyunçunundur',
    },
    online: { title: 'Onlayn duel', server: 'Server ünvanı', name: 'Adınız', deck: 'Destə', fromFile: 'Fayldan (.ydk)', pickFile: 'Destə faylını seçin', badFile: 'Faylda destə tapılmadı', password: 'Otaq şifrəsi (boş qala bilər)', join: 'Qoşul', connecting: 'Serverə qoşulur…', waitingOpponent: 'Rəqib gözlənilir', opponent: 'Rəqib', yourTurn: 'Sizin növbəniz', theirTurn: 'Rəqibin növbəsi', hands: 'Siz / rəqib', surrender: 'Təslim ol', errors: { full: 'Otaq doludur', deck: 'Server bu destəni qəbul etmədi', version: 'Serverin versiyası bu oyunla uyğun gəlmir', join: 'Otağa qoşulmaq olmadı', disconnected: 'Serverlə əlaqə kəsildi', other: 'Server xəta qaytardı' } },
    errors: { occupied: 'Bu zona doludur', 'not-monster': 'Bura yalnız canavar qoyulur', 'not-spell-trap': 'Bura sehr və tələ qoyulur', 'not-field-spell': 'Bura sahə sehri qoyulur', 'not-extra': 'Bu kart əlavə destəyə getmir', 'extra-card': 'Əlavə destə kartı ora getmir', 'not-owner': 'Bu kart rəqibindir', 'deck-empty': 'Destə boşdur' },
  },
  ru: {
    offline: { ready: 'Игра сохранена на устройстве: откроется и без интернета', update: 'Готова новая версия', reload: 'Обновить', install: 'Установить' },
    enterVR: 'Войти в VR', enterAR: 'Открыть AR (телефон)', noXR: 'VR/AR нет на этом устройстве, попробуйте мышью',
    draw: 'Взять карту', phase: 'Следующая фаза', swap: 'Сменить сторону', lpMe: 'Мои LP −500', lpOpp: 'LP соперника −500', lpUp: 'LP +500',
    flip: 'Перевернуть', position: 'Позиция', toGrave: 'В кладбище', banish: 'Изгнать', toHand: 'В руку', toDeck: 'В колоду', set: 'Скрыто', cancel: 'Отмена',
    place: 'Коснитесь стола, чтобы поставить поле', replace: 'Переставить', bigger: 'Больше', smaller: 'Меньше',
    exitVR: 'Выйти из VR', recenter: 'Стол перед собой', noMotion: 'Датчик движения телефона не отвечает', newDuel: 'Новая дуэль', exitAR: 'Закрыть камеру', soundOn: 'Звук: вкл', soundOff: 'Звук: выкл', monsters3d: 'Монстры: 3D', monstersCards: 'Монстры: карты', dropNo: 'Эту карту нельзя положить туда',
    pickZone: 'Коснитесь зоны для карты', turn: 'Ход', player: 'Игрок',
    phases: ['Взятие', 'Ожидание', 'Основная 1', 'Битва', 'Основная 2', 'Конец'],
    actions: { summon: 'Призвать', spsummon: 'Особый призыв', mset: 'Скрыто', sset: 'Скрыто', reposition: 'Сменить позицию', activate: 'Активировать', attack: 'Атаковать', toBattle: 'Фаза битвы', toMain2: 'Основная фаза 2', endTurn: 'Закончить ход' },
    opponent: 'Соперник', autoChose: 'Этот выбор пока сделан автоматически', waitTurn: 'Ход соперника', duelOver: 'Дуэль окончена', youWin: 'Вы победили', youLose: 'Соперник победил', stuck: 'Дуэль остановилась: этот выбор карты пока не поддерживается', noRules: 'Движок правил не загрузился, открыт свободный стол',
    zones: { hand: 'Рука', mzone: 'Зона монстров', szone: 'Зона заклинаний/ловушек', field: 'Зона поля', emz: 'Доп. зона монстров', grave: 'Кладбище', banished: 'Изгнанные', extra: 'Доп. колода', deck: 'Колода', overlay: 'Материал', theirs: 'соперник' },
    prompt: {
      goFirst: 'Вы ходите первым?', yesno: 'Да или нет?', option: 'Выберите вариант', chain: 'Добавить эффект в цепь?', chainForced: 'Этот эффект нужно активировать', cards: 'Выберите карту', tribute: 'Выберите жертву',
      place: 'Выберите зону для карты', disfield: 'Выберите зону', position: 'Выберите позицию', sum: 'Выберите карты на нужную сумму', counter: 'Выберите счётчики для снятия', sort: 'Расставьте карты по порядку',
      race: 'Выберите тип', attribute: 'Выберите атрибут', number: 'Выберите число', name: 'Выберите название карты', rps: 'Камень, ножницы, бумага',
      confirm: 'Подтвердить', yes: 'Да', no: 'Нет', pass: 'Без цепи', finish: 'Готово', reset: 'Сбросить', anyOrder: 'Любой порядок', more: 'Ещё', back: 'Назад',
      positions: { 1: 'Открытая атака', 2: 'Закрытая атака', 4: 'Открытая защита', 8: 'Закрытая защита' }, hands: ['Ножницы', 'Камень', 'Бумага'],
      notAccepted: 'Этот выбор не принят, выберите другой', chooseForMe: 'Выбрать за меня', waitOther: 'Следующий выбор за игроком 2',
    },
    online: { title: 'Онлайн-дуэль', server: 'Адрес сервера', name: 'Ваше имя', deck: 'Колода', fromFile: 'Из файла (.ydk)', pickFile: 'Выберите файл колоды', badFile: 'В файле нет колоды', password: 'Пароль комнаты (можно пусто)', join: 'Подключиться', connecting: 'Подключение к серверу…', waitingOpponent: 'Ждём соперника', opponent: 'Соперник', yourTurn: 'Ваш ход', theirTurn: 'Ход соперника', hands: 'Вы / соперник', surrender: 'Сдаться', errors: { full: 'Комната заполнена', deck: 'Сервер не принял эту колоду', version: 'Версия сервера не подходит к этой игре', join: 'Не удалось войти в комнату', disconnected: 'Связь с сервером прервалась', other: 'Сервер вернул ошибку' } },
    errors: { occupied: 'Зона занята', 'not-monster': 'Только монстры', 'not-spell-trap': 'Только заклинания и ловушки', 'not-field-spell': 'Только полевое заклинание', 'not-extra': 'Карта не идёт в доп. колоду', 'extra-card': 'Карта доп. колоды туда не идёт', 'not-owner': 'Это карта соперника', 'deck-empty': 'Колода пуста' },
  },
  tr: {
    offline: { ready: 'Oyun cihaza kaydedildi: internetsiz de açılır', update: 'Yeni sürüm hazır', reload: 'Yenile', install: 'Yükle' },
    enterVR: "VR'ye gir", enterAR: "AR'yi aç (telefon)", noXR: 'Bu cihazda VR/AR yok, fareyle deneyin',
    draw: 'Kart çek', phase: 'Sonraki faz', swap: 'Taraf değiştir', lpMe: 'LP\'m −500', lpOpp: 'Rakip LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Pozisyon', toGrave: 'Mezarlığa', banish: 'Sürgün', toHand: 'Ele', toDeck: 'Desteye', set: 'Kapalı koy', cancel: 'İptal',
    place: 'Alanı koymak için masaya dokunun', replace: 'Yeniden yerleştir', bigger: 'Büyüt', smaller: 'Küçült',
    exitVR: "VR'den çık", recenter: 'Masayı önüne getir', noMotion: 'Telefonun hareket sensörü yanıt vermiyor', newDuel: 'Yeni düello', exitAR: 'Kamerayı kapat', soundOn: 'Ses: açık', soundOff: 'Ses: kapalı', monsters3d: 'Canavarlar: 3D', monstersCards: 'Canavarlar: kart', dropNo: 'Bu kart oraya konamaz',
    pickZone: 'Kartı koymak için bölgeye dokunun', turn: 'Tur', player: 'Oyuncu',
    phases: ['Çekme', 'Hazırlık', 'Ana 1', 'Savaş', 'Ana 2', 'Bitiş'],
    actions: { summon: 'Çağır', spsummon: 'Özel çağır', mset: 'Kapalı koy', sset: 'Kapalı koy', reposition: 'Pozisyon değiştir', activate: 'Etkinleştir', attack: 'Saldır', toBattle: 'Savaş fazı', toMain2: 'Ana faz 2', endTurn: 'Turu bitir' },
    opponent: 'Rakip', autoChose: 'Bu seçim şimdilik otomatik yapıldı', waitTurn: 'Rakibin turu', duelOver: 'Düello bitti', youWin: 'Kazandınız', youLose: 'Rakip kazandı', stuck: 'Düello bu seçimde durdu: bu kartın seçimi henüz desteklenmiyor', noRules: 'Kural motoru yüklenemedi, serbest masa açıldı',
    zones: { hand: 'El', mzone: 'Canavar bölgesi', szone: 'Büyü/Tuzak bölgesi', field: 'Alan bölgesi', emz: 'Ekstra canavar bölgesi', grave: 'Mezarlık', banished: 'Sürgün', extra: 'Ekstra deste', deck: 'Deste', overlay: 'Materyal', theirs: 'rakip' },
    prompt: {
      goFirst: 'Düelloya siz mi başlıyorsunuz?', yesno: 'Evet mi, hayır mı?', option: 'Birini seçin', chain: 'Zincire etki ekliyor musunuz?', chainForced: 'Bu etki etkinleşmeli', cards: 'Kart seçin', tribute: 'Kurban seçin',
      place: 'Kart için bölge seçin', disfield: 'Bölge seçin', position: 'Pozisyon seçin', sum: 'Toplamı tamamlayan kartları seçin', counter: 'Kaldırılacak sayaçları seçin', sort: 'Kartları sıraya koyun',
      race: 'Tür seçin', attribute: 'Nitelik seçin', number: 'Sayı seçin', name: 'Kart adı seçin', rps: 'Taş, kağıt, makas',
      confirm: 'Onayla', yes: 'Evet', no: 'Hayır', pass: 'Zincir yok', finish: 'Bitir', reset: 'Sıfırla', anyOrder: 'Fark etmez', more: 'Daha fazla', back: 'Geri',
      positions: { 1: 'Açık saldırı', 2: 'Kapalı saldırı', 4: 'Açık savunma', 8: 'Kapalı savunma' }, hands: ['Makas', 'Taş', 'Kağıt'],
      notAccepted: 'Bu seçim kabul edilmedi, başka seçin', chooseForMe: 'Benim yerime seç', waitOther: 'Sıradaki seçim 2. oyuncunun',
    },
    online: { title: 'Çevrimiçi düello', server: 'Sunucu adresi', name: 'Adınız', deck: 'Deste', fromFile: 'Dosyadan (.ydk)', pickFile: 'Deste dosyasını seçin', badFile: 'Dosyada deste bulunamadı', password: 'Oda şifresi (boş kalabilir)', join: 'Bağlan', connecting: 'Sunucuya bağlanılıyor…', waitingOpponent: 'Rakip bekleniyor', opponent: 'Rakip', yourTurn: 'Sizin turunuz', theirTurn: 'Rakibin turu', hands: 'Siz / rakip', surrender: 'Teslim ol', errors: { full: 'Oda dolu', deck: 'Sunucu bu desteyi kabul etmedi', version: 'Sunucu sürümü bu oyunla uyumlu değil', join: 'Odaya girilemedi', disconnected: 'Sunucuyla bağlantı koptu', other: 'Sunucu hata döndürdü' } },
    errors: { occupied: 'Bölge dolu', 'not-monster': 'Sadece canavar', 'not-spell-trap': 'Sadece büyü ve tuzak', 'not-field-spell': 'Sadece alan büyüsü', 'not-extra': 'Bu kart ekstra desteye gitmez', 'extra-card': 'Ekstra deste kartı oraya gitmez', 'not-owner': 'Bu kart rakibin', 'deck-empty': 'Deste boş' },
  },
  en: {
    offline: { ready: 'The game is saved on this device and opens without internet', update: 'A new version is ready', reload: 'Reload', install: 'Install' },
    enterVR: 'Enter VR', enterAR: 'Start AR (phone)', noXR: 'No VR/AR on this device, try with the mouse',
    draw: 'Draw', phase: 'Next phase', swap: 'Swap side', lpMe: 'My LP −500', lpOpp: 'Opponent LP −500', lpUp: 'LP +500',
    flip: 'Flip', position: 'Position', toGrave: 'To GY', banish: 'Banish', toHand: 'To hand', toDeck: 'To deck', set: 'Set', cancel: 'Cancel',
    place: 'Tap the table to place the field', replace: 'Place again', bigger: 'Bigger', smaller: 'Smaller',
    exitVR: 'Leave VR', recenter: 'Table in front of me', noMotion: 'The phone\'s motion sensor is not answering', newDuel: 'New duel', exitAR: 'Close camera', soundOn: 'Sound: on', soundOff: 'Sound: off', monsters3d: 'Monsters: 3D', monstersCards: 'Monsters: cards', dropNo: 'That card can’t go there',
    pickZone: 'Tap a zone for the card', turn: 'Turn', player: 'Player',
    phases: ['Draw', 'Standby', 'Main 1', 'Battle', 'Main 2', 'End'],
    actions: { summon: 'Summon', spsummon: 'Special Summon', mset: 'Set', sset: 'Set', reposition: 'Change position', activate: 'Activate', attack: 'Attack', toBattle: 'Battle Phase', toMain2: 'Main Phase 2', endTurn: 'End turn' },
    opponent: 'Opponent', autoChose: 'This choice was made automatically for now', waitTurn: "Opponent's turn", duelOver: 'Duel over', youWin: 'You won', youLose: 'Your opponent won', stuck: 'The duel stopped at a choice this card needs, which is not supported yet', noRules: 'The rules engine did not load, so the free table is open',
    zones: { hand: 'Hand', mzone: 'Monster Zone', szone: 'Spell/Trap Zone', field: 'Field Zone', emz: 'Extra Monster Zone', grave: 'GY', banished: 'Banished', extra: 'Extra Deck', deck: 'Deck', overlay: 'Material', theirs: 'opponent' },
    prompt: {
      goFirst: 'Do you go first?', yesno: 'Yes or no?', option: 'Choose one', chain: 'Add an effect to the chain?', chainForced: 'This effect has to be activated', cards: 'Choose cards', tribute: 'Choose Tributes',
      place: 'Choose a zone for the card', disfield: 'Choose a zone', position: 'Choose a position', sum: 'Choose cards that make the total', counter: 'Choose counters to remove', sort: 'Put the cards in order',
      race: 'Declare a Type', attribute: 'Declare an Attribute', number: 'Choose a number', name: 'Declare a card name', rps: 'Rock, paper, scissors',
      confirm: 'Confirm', yes: 'Yes', no: 'No', pass: 'No chain', finish: 'Finish', reset: 'Reset', anyOrder: 'Any order', more: 'More', back: 'Back',
      positions: { 1: 'Face-up Attack', 2: 'Face-down Attack', 4: 'Face-up Defense', 8: 'Face-down Defense' }, hands: ['Scissors', 'Rock', 'Paper'],
      notAccepted: 'That choice was not accepted, pick another', chooseForMe: 'Choose for me', waitOther: 'The next choice is player 2\'s',
    },
    online: { title: 'Online duel', server: 'Server address', name: 'Your name', deck: 'Deck', fromFile: 'From a file (.ydk)', pickFile: 'Choose the deck file', badFile: 'No deck found in the file', password: 'Room password (may be empty)', join: 'Join', connecting: 'Connecting to the server…', waitingOpponent: 'Waiting for an opponent', opponent: 'Opponent', yourTurn: 'Your turn', theirTurn: "Opponent's turn", hands: 'You / opponent', surrender: 'Surrender', errors: { full: 'The room is full', deck: 'The server did not accept this deck', version: "The server's version does not match this game", join: 'Could not join the room', disconnected: 'The connection to the server was lost', other: 'The server returned an error' } },
    errors: { occupied: 'Zone is taken', 'not-monster': 'Monsters only', 'not-spell-trap': 'Spells and traps only', 'not-field-spell': 'Field spells only', 'not-extra': 'Not an Extra Deck card', 'extra-card': 'Extra Deck cards cannot go there', 'not-owner': "That is your opponent's card", 'deck-empty': 'Deck is empty' },
  },
};

export function pickLanguage(search, navLang) {
  const q = new URLSearchParams(search).get('lang');
  if (q && STRINGS[q]) return q;
  const n = String(navLang ?? '').slice(0, 2);
  return STRINGS[n] ? n : 'az';
}

export function strings(lang) { return STRINGS[lang] ?? STRINGS.az; }
export const LANGUAGES = Object.keys(STRINGS);
