// Interface words of the XR front end. Card names and texts come from the locale card databases.
const STRINGS = {
  az: {
    enterVR: 'VR-a gir', enterAR: 'AR-ı aç (telefon)', noXR: 'Bu cihazda VR/AR yoxdur, siçanla sınayın',
    draw: 'Kart çək', phase: 'Növbəti faza', swap: 'Tərəfi dəyiş', lpMe: 'Mənim LP −500', lpOpp: 'Rəqib LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Mövqe', toGrave: 'Qəbirə', banish: 'Sürgün', toHand: 'Ələ', toDeck: 'Destəyə', set: 'Gizli qoy', cancel: 'Ləğv',
    place: 'Masanı qoymaq üçün stola toxunun', replace: 'Yenidən yerləşdir', bigger: 'Böyüt', smaller: 'Kiçilt',
    pickZone: 'Kartı qoymaq üçün zonaya toxunun', turn: 'Növbə', player: 'Oyunçu',
    phases: ['Çəkmə', 'Hazırlıq', 'Əsas 1', 'Döyüş', 'Əsas 2', 'Son'],
    errors: { occupied: 'Bu zona doludur', 'not-monster': 'Bura yalnız canavar qoyulur', 'not-spell-trap': 'Bura sehr və tələ qoyulur', 'not-field-spell': 'Bura sahə sehri qoyulur', 'not-extra': 'Bu kart əlavə destəyə getmir', 'extra-card': 'Əlavə destə kartı ora getmir', 'not-owner': 'Bu kart rəqibindir', 'deck-empty': 'Destə boşdur' },
  },
  ru: {
    enterVR: 'Войти в VR', enterAR: 'Открыть AR (телефон)', noXR: 'VR/AR нет на этом устройстве, попробуйте мышью',
    draw: 'Взять карту', phase: 'Следующая фаза', swap: 'Сменить сторону', lpMe: 'Мои LP −500', lpOpp: 'LP соперника −500', lpUp: 'LP +500',
    flip: 'Перевернуть', position: 'Позиция', toGrave: 'В кладбище', banish: 'Изгнать', toHand: 'В руку', toDeck: 'В колоду', set: 'Скрыто', cancel: 'Отмена',
    place: 'Коснитесь стола, чтобы поставить поле', replace: 'Переставить', bigger: 'Больше', smaller: 'Меньше',
    pickZone: 'Коснитесь зоны для карты', turn: 'Ход', player: 'Игрок',
    phases: ['Взятие', 'Ожидание', 'Основная 1', 'Битва', 'Основная 2', 'Конец'],
    errors: { occupied: 'Зона занята', 'not-monster': 'Только монстры', 'not-spell-trap': 'Только заклинания и ловушки', 'not-field-spell': 'Только полевое заклинание', 'not-extra': 'Карта не идёт в доп. колоду', 'extra-card': 'Карта доп. колоды туда не идёт', 'not-owner': 'Это карта соперника', 'deck-empty': 'Колода пуста' },
  },
  tr: {
    enterVR: "VR'ye gir", enterAR: "AR'yi aç (telefon)", noXR: 'Bu cihazda VR/AR yok, fareyle deneyin',
    draw: 'Kart çek', phase: 'Sonraki faz', swap: 'Taraf değiştir', lpMe: 'LP\'m −500', lpOpp: 'Rakip LP −500', lpUp: 'LP +500',
    flip: 'Çevir', position: 'Pozisyon', toGrave: 'Mezarlığa', banish: 'Sürgün', toHand: 'Ele', toDeck: 'Desteye', set: 'Kapalı koy', cancel: 'İptal',
    place: 'Alanı koymak için masaya dokunun', replace: 'Yeniden yerleştir', bigger: 'Büyüt', smaller: 'Küçült',
    pickZone: 'Kartı koymak için bölgeye dokunun', turn: 'Tur', player: 'Oyuncu',
    phases: ['Çekme', 'Hazırlık', 'Ana 1', 'Savaş', 'Ana 2', 'Bitiş'],
    errors: { occupied: 'Bölge dolu', 'not-monster': 'Sadece canavar', 'not-spell-trap': 'Sadece büyü ve tuzak', 'not-field-spell': 'Sadece alan büyüsü', 'not-extra': 'Bu kart ekstra desteye gitmez', 'extra-card': 'Ekstra deste kartı oraya gitmez', 'not-owner': 'Bu kart rakibin', 'deck-empty': 'Deste boş' },
  },
  en: {
    enterVR: 'Enter VR', enterAR: 'Start AR (phone)', noXR: 'No VR/AR on this device, try with the mouse',
    draw: 'Draw', phase: 'Next phase', swap: 'Swap side', lpMe: 'My LP −500', lpOpp: 'Opponent LP −500', lpUp: 'LP +500',
    flip: 'Flip', position: 'Position', toGrave: 'To GY', banish: 'Banish', toHand: 'To hand', toDeck: 'To deck', set: 'Set', cancel: 'Cancel',
    place: 'Tap the table to place the field', replace: 'Place again', bigger: 'Bigger', smaller: 'Smaller',
    pickZone: 'Tap a zone for the card', turn: 'Turn', player: 'Player',
    phases: ['Draw', 'Standby', 'Main 1', 'Battle', 'Main 2', 'End'],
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
