import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from check_translations import problems, prompt_problems  # noqa: E402

SRC = 'If this card is Normal Summoned: You can Special Summon 1 Level 4 or lower "Dark Magician" from your hand. ① Once per turn: gain 500 ATK.'


def test_good_translation_has_no_problems():
    az = 'Bu kart Adi Çağırışla çağırılanda: əlindən 1 ədəd Səviyyə 4 və ya aşağı "Dark Magician" Xüsusi Çağırışla çağıra bilərsən. ① Hər növbədə bir dəfə: 500 ATK qazan.'
    assert problems(SRC, az) == []


def test_changed_number_is_reported():
    bad = 'Bu kart Adi Çağırışla çağırılanda: əlindən 1 ədəd Səviyyə 5 və ya aşağı "Dark Magician" çağır. ① Hər növbədə bir dəfə: 500 ATK qazan.'
    assert any("numbers" in p for p in problems(SRC, bad))


def test_translated_card_name_is_reported():
    bad = 'Bu kart çağırılanda: əlindən 1 Səviyyə 4 və ya aşağı "Qaranlıq Sehrbaz" çağır. ① Hər növbədə bir dəfə: 500 ATK qazan.'
    assert any("quoted names" in p for p in problems(SRC, bad))


def test_missing_effect_marker_is_reported():
    bad = 'Bu kart çağırılanda: əlindən 1 Səviyyə 4 və ya aşağı "Dark Magician" çağır. Hər növbədə bir dəfə: 500 ATK qazan.'
    assert any("markers" in p for p in problems(SRC, bad))


def test_empty_or_untranslated_is_reported():
    assert any("empty" in p for p in problems(SRC, ""))
    assert any("untranslated" in p for p in problems(SRC, SRC))


def test_quoted_sentence_may_be_translated():
    src = 'The equipped monster\'s effect "Trap Cards cannot be activated." becomes "Your opponent cannot activate Trap Cards." Equip only to "Jinzo".'
    az = 'Təchiz edilmiş canavarın "Tələ kartları aktivləşdirilə bilməz." effekti "Rəqibin Tələ kartlarını aktivləşdirə bilməz." olur. Yalnız "Jinzo"-ya təchiz et.'
    assert problems(src, az) == []


def test_names_only_text_may_stay_the_same():
    src = '"Gyroid" + "Steamroid"'
    assert problems(src, src) == []


def test_quoted_rule_with_a_name_inside_is_translated():
    src = 'The "Malefic" monster effect, "There can only be 1 face-up "Malefic" monster on the field" changes.'
    az = '"Malefic" canavar effekti olan "Sahədə yalnız 1 üzüyuxarı "Malefic" canavarı ola bilər" ifadəsi dəyişir.'
    assert problems(src, az) == []


def test_prompt_may_count_a_single_card():
    assert prompt_problems("Set a card to the field", "Sahəyə 1 kartı üzüqoylu qoy") == []
    assert prompt_problems("Draw 2 cards", "2 kart çək") == []


def test_prompt_with_another_number_is_reported():
    assert any("numbers" in p for p in prompt_problems("Draw 2 cards", "3 kart çək"))
    assert any("numbers" in p for p in prompt_problems("Draw 1 card", "Kart çək"))
    assert any("numbers" in p for p in prompt_problems("Draw cards", "1 kart çək"))


def test_prompt_keeps_card_names():
    src = 'Add 1 “Dark Magician” to your hand?'
    assert prompt_problems(src, '1 "Dark Magician" əlinə əlavə edilsin?') == []
    assert any("quoted names" in p for p in prompt_problems(src, '1 "Qaranlıq Sehrbaz" əlinə əlavə edilsin?'))
