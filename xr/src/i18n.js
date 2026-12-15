// Interface words of the XR front end. Card names and texts come from the locale card databases.
const STRINGS = {
  az: {
    enterVR: 'VR-a gir', enterAR: 'AR-ı aç (telefon)', noXR: 'Bu cihazda VR/AR yoxdur, siçanla sınayın',
    draw: 'Kart çək', phase: 'Növbəti faza', swap: 'Tərəfi dəyiş', lpMe: 'Mənim LP −500', lpOpp: 'Rəqib LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Mövqe', toGrave: 'Qəbirə', banish: 'Sürgün', toHand: 'Ələ', toDeck: 'Destəyə', set: 'Gizli qoy', cancel: 'Ləğv',
    place: 'Masanı qoymaq üçün stola toxunun', replace: 'Yenidən yerləşdir', bigger: 'Böyüt', smaller: 'Kiçilt',
    pickZone: 'Kartı qoymaq üçün zonaya toxunun', turn: 'Növbə', player: 'Oyunçu',
    phases: ['Çəkmə', 'Hazırlıq', 'Əsas 1', 'Döyüş', 'Əsas 2', 'Son'],
    actions: { summon: 'Çağır', spsummon: 'Xüsusi çağır', mset: 'Gizli qoy', sset: 'Gizli qoy', reposition: 'Mövqeyi dəyiş', activate: 'Aktivləşdir', attack: 'Hücum et', toBattle: 'Döyüş fazası', toMain2: 'Əsas faza 2', endTurn: 'Növbəni bitir' },
    opponent: 'Rəqib', autoChose: 'Seçimi indilik özüm etdim', waitTurn: 'Rəqibin növbəsidir', duelOver: 'Duel bitdi', youWin: 'Siz qazandınız', youLose: 'Rəqib qazandı', stuck: 'Duel bu seçimdə dayandı: bu kartın seçimi hələ dəstəklənmir', noRules: 'Qayda mühərriki yüklənmədi, sərbəst masa açıldı',
    errors: { occupied: 'Bu zona doludur', 'not-monster': 'Bura yalnız canavar qoyulur', 'not-spell-trap': 'Bura sehr və tələ qoyulur', 'not-field-spell': 'Bura sahə sehri qoyulur', 'not-extra': 'Bu kart əlavə destəyə getmir', 'extra-card': 'Əlavə destə kartı ora getmir', 'not-owner': 'Bu kart rəqibindir', 'deck-empty': 'Destə boşdur' },
  },
  ru: {
    enterVR: 'Войти в VR', enterAR: 'Открыть AR (телефон)', noXR: 'VR/AR нет на этом устройстве, попробуйте мышью',
    draw: 'Взять карту', phase: 'Следующая фаза', swap: 'Сменить сторону', lpMe: 'Мои LP −500', lpOpp: 'LP соперника −500', lpUp: 'LP +500',
    flip: 'Перевернуть', position: 'Позиция', toGrave: 'В кладбище', banish: 'Изгнать', toHand: 'В руку', toDeck: 'В колоду', set: 'Скрыто', cancel: 'Отмена',
    place: 'Коснитесь стола, чтобы поставить поле', replace: 'Переставить', bigger: 'Больше', smaller: 'Меньше',
    pickZone: 'Коснитесь зоны для карты', turn: 'Ход', player: 'Игрок',
    phases: ['Взятие', 'Ожидание', 'Основная 1', 'Битва', 'Основная 2', 'Конец'],
    actions: { summon: 'Призвать', spsummon: 'Особый призыв', mset: 'Скрыто', sset: 'Скрыто', reposition: 'Сменить позицию', activate: 'Активировать', attack: 'Атаковать', toBattle: 'Фаза битвы', toMain2: 'Основная фаза 2', endTurn: 'Закончить ход' },
    opponent: 'Соперник', autoChose: 'Этот выбор пока сделан автоматически', waitTurn: 'Ход соперника', duelOver: 'Дуэль окончена', youWin: 'Вы победили', youLose: 'Соперник победил', stuck: 'Дуэль остановилась: этот выбор карты пока не поддерживается', noRules: 'Движок правил не загрузился, открыт свободный стол',
    errors: { occupied: 'Зона занята', 'not-monster': 'Только монстры', 'not-spell-trap': 'Только заклинания и ловушки', 'not-field-spell': 'Только полевое заклинание', 'not-extra': 'Карта не идёт в доп. колоду', 'extra-card': 'Карта доп. колоды туда не идёт', 'not-owner': 'Это карта соперника', 'deck-empty': 'Колода пуста' },
  },
  tr: {
    enterVR: "VR'ye gir", enterAR: "AR'yi aç (telefon)", noXR: 'Bu cihazda VR/AR yok, fareyle deneyin',
    draw: 'Kart çek', phase: 'Sonraki faz', swap: 'Taraf değiştir', lpMe: 'LP\'m −500', lpOpp: 'Rakip LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Pozisyon', toGrave: 'Mezarlığa', banish: 'Sürgün', toHand: 'Ele', toDeck: 'Desteye', set: 'Kapalı koy', cancel: 'İptal',
    place: 'Alanı koymak için masaya dokunun', replace: 'Yeniden yerleştir', bigger: 'Büyüt', smaller: 'Küçült',
    pickZone: 'Kartı koymak için bölgeye dokunun', turn: 'Tur', player: 'Oyuncu',
    phases: ['Çekme', 'Hazırlık', 'Ana 1', 'Savaş', 'Ana 2', 'Bitiş'],
    actions: { summon: 'Çağır', spsummon: 'Özel çağır', mset: 'Kapalı koy', sset: 'Kapalı koy', reposition: 'Pozisyon değiştir', activate: 'Etkinleştir', attack: 'Saldır', toBattle: 'Savaş fazı', toMain2: 'Ana faz 2', endTurn: 'Turu bitir' },
    opponent: 'Rakip', autoChose: 'Bu seçim şimdilik otomatik yapıldı', waitTurn: 'Rakibin turu', duelOver: 'Düello bitti', youWin: 'Kazandınız', youLose: 'Rakip kazandı', stuck: 'Düello bu seçimde durdu: bu kartın seçimi henüz desteklenmiyor', noRules: 'Kural motoru yüklenemedi, serbest masa açıldı',
    errors: { occupied: 'Bölge dolu', 'not-monster': 'Sadece canavar', 'not-spell-trap': 'Sadece büyü ve tuzak', 'not-field-spell': 'Sadece alan büyüsü', 'not-extra': 'Bu kart ekstra desteye gitmez', 'extra-card': 'Ekstra deste kartı oraya gitmez', 'not-owner': 'Bu kart rakibin', 'deck-empty': 'Deste boş' },
  },
  en: {
    enterVR: 'Enter VR', enterAR: 'Start AR (phone)', noXR: 'No VR/AR on this device, try with the mouse',
    draw: 'Draw', phase: 'Next phase', swap: 'Swap side', lpMe: 'My LP −500', lpOpp: 'Opponent LP −500', lpUp: 'LP +500',
    flip: 'Flip', position: 'Position', toGrave: 'To GY', banish: 'Banish', toHand: 'To hand', toDeck: 'To deck', set: 'Set', cancel: 'Cancel',
    place: 'Tap the table to place the field', replace: 'Place again', bigger: 'Bigger', smaller: 'Smaller',
    pickZone: 'Tap a zone for the card', turn: 'Turn', player: 'Player',
    phases: ['Draw', 'Standby', 'Main 1', 'Battle', 'Main 2', 'End'],
    actions: { summon: 'Summon', spsummon: 'Special Summon', mset: 'Set', sset: 'Set', reposition: 'Change position', activate: 'Activate', attack: 'Attack', toBattle: 'Battle Phase', toMain2: 'Main Phase 2', endTurn: 'End turn' },
    opponent: 'Opponent', autoChose: 'This choice was made automatically for now', waitTurn: "Opponent's turn", duelOver: 'Duel over', youWin: 'You won', youLose: 'Your opponent won', stuck: 'The duel stopped at a choice this card needs, which is not supported yet', noRules: 'The rules engine did not load, so the free table is open',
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
