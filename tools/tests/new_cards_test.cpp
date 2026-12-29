// Plays the cards of expansions/konami.cdb (the cards Konami printed after the game's own card list) in whole
// duels between two computer players, and watches for Lua errors and duels that stop moving.
// Usage (from the repository root): new_cards_test [duels per card] [--list] [card ID ...]
//   Each card gets duels with a Deck made around it: the card itself, the cards its text names, and cards of its
//   archetypes. Both players start with 7 cards in hand and some of the Deck's cards in the Graveyard, so more
//   effects have something to work with.
//   --list: also print the cards that were never Summoned or activated in these duels
#include "duel_harness.h"
#include "../../ocgcore/effect.h"
#include <map>
#include <set>

struct Info { uint32_t code; std::string name, text; std::vector<uint16_t> sets; uint32_t type, level; };
static std::map<uint32_t, Info> g_info;
static std::vector<uint32_t> g_new;
static std::map<std::string, int> g_errors;
static std::map<uint32_t, int> g_used;
static std::map<uint32_t, std::set<uint32_t>> g_effects; // the button texts of the effects each card activated

static uint32_t collect_error(intptr_t pduel, uint32_t) {
	char buf[4096];
	get_log_message(pduel, buf);
	++g_errors[buf];
	return 0;
}
static void load_info(const char* path, bool is_new) {
	sqlite3* db;
	if(sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) return;
	sqlite3_stmt* st;
	sqlite3_prepare_v2(db, "SELECT d.id,t.name,t.desc,d.ot,d.type,d.level,d.alias FROM datas d JOIN texts t ON t.id=d.id", -1, &st, nullptr);
	while(sqlite3_step(st) == SQLITE_ROW) {
		uint32_t code = (uint32_t)sqlite3_column_int(st, 0);
		if(!(sqlite3_column_int(st, 3) & 3) || (sqlite3_column_int(st, 4) & TYPE_TOKEN) || sqlite3_column_int(st, 6))
			continue;
		Info i;
		i.code = code;
		i.name = (const char*)sqlite3_column_text(st, 1);
		i.text = (const char*)sqlite3_column_text(st, 2);
		i.type = (uint32_t)sqlite3_column_int(st, 4);
		i.level = (uint32_t)sqlite3_column_int(st, 5) & 0xff;
		const card_data& cd = g_cards[code];
		for(int k = 0; k < SIZE_SETCODE; ++k)
			if(cd.setcode[k]) i.sets.push_back(cd.setcode[k]);
		g_info[code] = i;
		if(is_new) g_new.push_back(code);
	}
	sqlite3_finalize(st);
	sqlite3_close(db);
}
static bool is_extra(uint32_t type) { return (type & (TYPE_FUSION | TYPE_SYNCHRO | TYPE_XYZ | TYPE_LINK)) != 0; }

// the card, the cards its text names, the cards that name it, and cards of its archetypes
static std::vector<uint32_t> related(const Info& card) {
	static std::map<std::string, uint32_t> by_name;
	if(by_name.empty())
		for(auto& e : g_info) by_name.emplace(e.second.name, e.first);
	std::vector<uint32_t> out;
	for(size_t a = card.text.find('"'); a != std::string::npos; ) {
		size_t b = card.text.find('"', a + 1);
		if(b == std::string::npos) break;
		auto it = by_name.find(card.text.substr(a + 1, b - a - 1));
		if(it != by_name.end() && it->second != card.code) out.push_back(it->second);
		a = card.text.find('"', b + 1);
	}
	std::string quoted = "\"" + card.name + "\"";
	for(auto& e : g_info) {
		if(e.first == card.code) continue;
		bool same = e.second.text.find(quoted) != std::string::npos;
		for(auto s : card.sets)
			for(auto t : e.second.sets)
				if((s & 0xfff) == (t & 0xfff)) same = true;
		// an archetype named in the text ("Magistus" monster)
		if(same) out.push_back(e.first);
	}
	return out;
}
static Deck deck_around(const Info& card, const std::vector<uint32_t>& pool, std::mt19937& rng) {
	Deck d;
	d.name = card.name;
	auto put = [&](uint32_t code, int n) {
		auto& part = is_extra(g_info[code].type) ? d.extra : d.main;
		for(int i = 0; i < n; ++i) part.push_back(code);
	};
	put(card.code, 3);
	std::vector<uint32_t> p = pool;
	std::shuffle(p.begin(), p.end(), rng);
	for(auto c : p) {
		if(is_extra(g_info[c].type) ? d.extra.size() < 15 : d.main.size() < 34) put(c, is_extra(g_info[c].type) ? 1 : 2);
	}
	// staples that help every Deck do something: Polymerization, Monster Reborn, Terraforming, small Tuners and monsters
	for(uint32_t c : { 24094653u, 83764718u, 73628505u, 63977008u, 97268402u, 14558127u, 40044918u, 26202165u, 32807846u })
		if(d.main.size() < 40 && g_info.count(c)) put(c, 1);
	static std::vector<uint32_t> any;
	if(any.empty()) any = g_new;
	while(d.main.size() < 40) {
		uint32_t c = any[rng() % any.size()];
		if(!is_extra(g_info[c].type)) put(c, 1);
	}
	while(d.extra.size() < 12) {
		uint32_t c = any[rng() % any.size()];
		if(is_extra(g_info[c].type)) put(c, 1);
	}
	return d;
}

// Cards whose effect needs something random duels almost never have: what to put where before the duel starts.
// h: hand, f: face-up on the field, s: Set in the Spell & Trap Zone, g: Graveyard, r: banished, e: Extra Deck,
// d: Main Deck, x: the Extra Monster Zone that points to the first two f; the capital letters are the opponent's
struct Setup { uint32_t card; std::vector<std::pair<char, const char*>> cards; int want; };
// what the duel has to show: the card is activated, it is on the field, or its effect with that button text is activated
enum { ACTIVATED = 1, SUMMONED = 2, EFFECT = 16 };
static const std::vector<Setup> SETUPS = {
	{ 97378827, { { 'g', "Cyber Repair Plant" }, { 'g', "Cyber Repair Plant" }, { 'd', "Cyber Dragon" } }, ACTIVATED }, // Cyber Struve
	{ 58704817, { { 'h', "Deep Sea Diva" }, { 'h', "Deep Sea Diva" } }, ACTIVATED }, // White Prosperity
	{ 38578076, { { 'g', "Petit Moth" }, { 'g', "Petit Moth" }, { 'g', "Petit Moth" }, { 'g', "Cocoon of Evolution" }, { 'g', "Cocoon of Evolution" }, { 'g', "Cocoon of Evolution" } }, SUMMONED }, // Perfect Eclosion
	{ 32236916, { { 'e', "Shooting Quasar Dragon" }, { 'e', "Cosmic Quasar Dragon" }, { 'e', "Red Nova Dragon" }, { 'd', "Necrovalley" } }, ACTIVATED }, // Rainbow Bridge Bifrost
	{ 61345801, { { 'h', "Shaddoll Fusion" }, { 'd', "Shaddoll Dragon" }, { 'd', "Shaddoll Core" }, { 'd', "Shaddoll Beast" } }, ACTIVATED }, // Void Unleashing
	{ 72374522, { { 'f', "Starving Venom Fusion Dragon" } }, ACTIVATED }, // Thorns of Violet Poison
	{ 87818869, { { 'f', "Number 39: Utopia" }, { 'e', "Number 99: Utopic Dragon" } }, ACTIVATED }, // Hyper Rank-Up-Magic Ultimate Force
	{ 92058902, { { 'd', "Cyber Dragon" }, { 'd', "Cyber Dragon" }, { 'd', "Cyber Dragon" }, { 'e', "Cyber End Dragon" }, { 'e', "Cyber Twin Dragon" } }, ACTIVATED }, // Future Fusion Nova
	{ 76334960, { { 'g', "Aleister the Invoker" }, { 'h', "Mystical Elf" }, { 'd', "Mystical Elf" }, { 'd', "Summoned Skull" }, { 'e', "Invoked Mechaba" }, { 'e', "Invoked Caliga" }, { 'e', "Invoked Raidjin" } }, ACTIVATED }, // Invocation - "Grail"
	{ 91660361, { { 'r', "Dark Magician" } }, SUMMONED }, // Apprentice Magician of the Lamp
	{ 9843627, { { 'r', "Dark Magician" } }, SUMMONED }, // Illusion Palladium Oracle Mahad
	{ 21606108, { { 'f', "Kuwagata α" }, { 'f', "Petit Moth" }, { 'h', "Petit Moth" } }, ACTIVATED }, // Arachno-Cannibalism
	{ 10361079, { { 'f', "Protector of the Grand Tower" }, { 'g', "Spellbook of Secrets" }, { 'g', "Dark Hole" } }, EFFECT + 1 },
	{ 27937428, { { 'h', "Polymerization" }, { 'h', "Rilliona, the Magistus of Verre" }, { 'h', "Dark Magician" }, { 'F', "Summoned Skull" } }, EFFECT + 0 }, // Invoked Magistus Heruvim
	{ 27937428, { { 'f', "Invoked Magistus Heruvim" }, { 'e', "Invoked Magistus Omega" }, { 'F', "Summoned Skull" } }, EFFECT + 1 },
	{ 91448779, { { 'f', "Trinitas Magistus" }, { 'g', "Rilliona, the Magistus of Verre" } }, EFFECT + 2 },
	{ 17305295, { { 'f', "Craydeath the Four Dimensional Dragon" }, { 'f', "Mystical Elf" }, { 'f', "Mystical Elf" }, { 'f', "Mystical Elf" }, { 'f', "Mystical Elf" } }, EFFECT + 1 },
	{ 30126783, { { 'g', "Dragon's Orb" }, { 'f', "Blue-Eyes White Dragon" }, { 'd', "Blue-Eyes White Dragon" }, { 'd', "Blue-Eyes Alternative White Dragon" } }, EFFECT + 1 },
	{ 57988265, { { 'g', "Ancient Dragon Priestess" }, { 'g', "Rilliona, the Magistus of Verre" } }, EFFECT + 1 },
	{ 35848331, { { 'd', "Vijam the Cubic Seed" }, { 'd', "Cubic Wave" } }, EFFECT + 0 }, // Cubic Vajra
	{ 58704817, { { 'g', "White Prosperity" }, { 'f', "Deep Sea Diva" }, { 'g', "Deep Sea Diva" }, { 'h', "Monster Reborn" } }, EFFECT + 1 },
	{ 62459628, { { 'h', "Dragon's Light and Darkness" }, { 'h', "Blue-Eyes White Dragon" } }, EFFECT + 0 }, // Gandora-X
	{ 62459628, { { 'f', "Gandora-X the Blackmetal Rampaging Dragon" }, { 'h', "Dark Hole" }, { 'd', "Final Geas" } }, EFFECT + 2 },
	{ 90726122, { { 'f', "Rilliona, the Magistus of Verre" } }, EFFECT + 0 }, // Magistus Witchcrafter Aruru
	{ 96034682, { { 'f', "Dark Resonator" }, { 'f', "Mystical Elf" }, { 'f', "Kuriboh" }, { 'd', "Infernity Archfiend" } }, EFFECT + 0 }, // Void Ogre Dragon Zero
	{ 96034682, { { 'f', "Void Ogre Dragon Zero" }, { 'H', "Pot of Greed" }, { 'H', "Raigeki" } }, EFFECT + 1 },
	{ 4621189, { { 'f', "Mystical Elf" }, { 's', "Enhanced Counter" }, { 'H', "Ookazi" }, { 'H', "Ookazi" } }, EFFECT + 1 },
	{ 23540338, { { 'g', "Infernity Spear Bearer" }, { 'g', "Infernity Archfiend" }, { 'd', "Void Purification" } }, EFFECT + 1 },
	{ 54453775, { { 'g', "Dunamis Magistus" }, { 'f', "Number 39: Utopia" }, { 'd', "Rilliona, the Magistus of Verre" } }, EFFECT + 1 },
	{ 59827495, { { 'g', "Rainbow Spider" }, { 'f', "Archfiend Soldier" }, { 'f', "Archfiend Soldier" }, { 'e', "Number 66: Master Key Beetle" }, { 'e', "Number 61: Volcasaurus" } }, EFFECT + 1 },
	{ 83977964, { { 'd', "Magical Citadel of Endymion" } }, EFFECT + 0 }, // Rogue, the Dagger of Endymion
	{ 18016631, { { 'f', "Number 104: Masquerade" }, { 'e', "Number C104: Umbral Horror Masquerade" }, { 'e', "Number 104: Masquerade" } }, ACTIVATED }, // Chaos Barian's Change
	{ 22283204, { { 'f', "Dark Magician" }, { 'e', "Dark Paladin" }, { 'e', "Dark Magician the Dragon Knight" } }, ACTIVATED }, // The Gaze of Timaeus
	{ 77856460, { { 'f', "Mechanicalchaser" }, { 'f', "Mechanicalchaser" }, { 'F', "Summoned Skull" } }, EFFECT + 0 }, // Helping Robo
	{ 85672957, { { 'h', "Mask Change" }, { 'f', "Elemental HERO Burstinatrix" }, { 'g', "Masked HERO Acid" } }, EFFECT + 0 }, // Masked HERO Atomic
	{ 32232538, { { 'f', "D/D Berfomet" }, { 'f', "D/D Berfomet" }, { 'd', "D/D Savant Galilei" } }, EFFECT + 0 }, // Wise King Solomon
	{ 71440209, { { 'g', "Dark Magic Talisman" }, { 'g', "Dark Magician" }, { 'h', "Monster Reborn" } }, ACTIVATED }, // Dark Magic Talisman
	{ 91461780, { { 'h', "Polymerization" }, { 'h', "Blue-Eyes White Dragon" }, { 'h', "Blue-Eyes White Dragon" }, { 'h', "Blue-Eyes White Dragon" } }, SUMMONED },
	{ 91461780, { { 'f', "Blue-Eyes Ultimate Dragon, the God-Surpassing Servant" }, { 'S', "Mirror Force" }, { 'S', "Mirror Force" } }, ACTIVATED },
	{ 38001022, { { 'f', "Number C104: Umbral Horror Masquerade" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" }, { 'H', "Raigeki" } }, ACTIVATED }, // Barian's Seal
	{ 53038955, { { 'h', "Polymerization" }, { 'h', "Dark Magician" }, { 'h', "Blue-Eyes White Dragon" } }, SUMMONED }, // Dark Paladin - Wave-Motion
	{ 53038955, { { 'f', "Dark Paladin - Wave-Motion" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" } }, ACTIVATED },
	{ 9762295, { { 'h', "Mystical Elf" }, { 'g', "Mystical Elf" }, { 'g', "Summoned Skull" } }, ACTIVATED }, // Return Journey to the Light
	{ 39123673, { { 'd', "Magical Citadel of Endymion" } }, ACTIVATED }, // Spell Power Attainment
	{ 54641720, { { 'f', "Destiny HERO - Dreadmaster" }, { 'd', "Destiny HERO - Malicious" }, { 'd', "Destiny HERO - Diamond Dude" } }, EFFECT + 0 }, // Dreadnought Master
	{ 57961015, { { 'f', "Cyber Commander" }, { 'f', "Cyber Commander" }, { 'f', "Cyber Commander" }, { 'F', "Summoned Skull" } }, ACTIVATED }, // Number 96: Dark Manipulator
	{ 3441553, { { 'h', "Inferno of the Sacred Beasts - Uria, Lord of Searing Flames" }, { 'h', "Mystical Elf" }, { 'd', "Illusion Gate" }, { 'F', "Summoned Skull" } }, ACTIVATED }, // Sacred Beasts Skyfall
	{ 5148778, { { 'h', "Polymerization" }, { 'f', "Elemental HERO Flame Wingman" }, { 'f', "Clear Wing Synchro Dragon" } }, SUMMONED }, // Starving Venom Wing Dragon
	{ 5148778, { { 'f', "Starving Venom Wing Dragon" }, { 'H', "Kuriboh" }, { 'H', "Monster Reborn" }, { 'G', "Summoned Skull" } }, EFFECT + 1 },
	{ 5148778, { { 'f', "Starving Venom Wing Dragon" }, { 'S', "Mirror Force" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" } }, EFFECT + 2 },
	{ 5148778, { { 'f', "Starving Venom Wing Dragon" }, { 'H', "Raigeki" }, { 'H', "Raigeki" } }, EFFECT + 3 },
	{ 6772168, { { 'h', "Polymerization" }, { 'h', "Aleister the Invoker" }, { 'h', "Summoned Skull" } }, SUMMONED }, // Invoked Oceanus
	{ 6772168, { { 'g', "Invoked Oceanus" }, { 'f', "Invoked Caliga" } }, EFFECT + 1 },
	{ 8778267, { { 'f', "Blue-Eyes White Dragon" }, { 'h', "Cyber Dragon" }, { 'h', "Cyber Dragon" }, { 'e', "Cyber Twin Dragon" }, { 'F', "Kuriboh" }, { 'F', "Mystical Elf" } }, ACTIVATED }, // Penetration Fusion
	{ 24461358, { { 'd', "Black Luster Ritual" }, { 'h', "Black Luster Ritual" }, { 'd', "Black Luster Soldier" } }, EFFECT + 0 }, // Ragged Records of Rites
	{ 24461358, { { 'g', "Ragged Records of Rites" }, { 'f', "Black Luster Soldier" }, { 'H', "Raigeki" }, { 'H', "Raigeki" } }, EFFECT + 1 },
	{ 30275298, { { 'h', "Polymerization" }, { 'h', "Cyber Dragon" }, { 'h', "Cyber Dragon" }, { 'h', "Cyber Dragon" }, { 'd', "Limiter Removal" } }, EFFECT + 0 }, // Cyber End Dragon, the Final Strike Dragon
	{ 30698243, { { 'f', "Effect Veiler" }, { 'f', "Effect Veiler" }, { 'f', "Effect Veiler" }, { 'f', "Effect Veiler" }, { 'f', "Stardust Dragon" } }, SUMMONED }, // Red Hypernova Dragon
	{ 30698243, { { 'f', "Red Hypernova Dragon" }, { 'e', "Red Nova Dragon" }, { 'F', "Summoned Skull" }, { 'G', "Kuriboh" } }, EFFECT + 0 },
	{ 38354018, { { 'f', "Night Express Knight" }, { 'f', "Night Express Knight" }, { 'd', "Barrage Blast" } }, EFFECT + 0 }, // Superdreadnought Rail Cannon Flying Launcher
	{ 38354018, { { 'f', "Night Express Knight" }, { 'f', "Night Express Knight" }, { 'S', "Mirror Force" }, { 'S', "Mirror Force" } }, EFFECT + 2 },
	{ 45151304, { { 'g', "Zenet-Mose Nekhbet" }, { 'h', "Mystical Elf" }, { 'h', "Summoned Skull" }, { 'd', "Blue-Eyes White Dragon" } }, ACTIVATED }, // Amduat Zenet
	{ 48940617, { { 's', "Zenet Thunder Fall" }, { 'f', "Mystical Elf" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" }, { 'H', "Raigeki" } }, EFFECT + 0 },
	{ 48940617, { { 'g', "Zenet Thunder Fall" }, { 'f', "Blue-Eyes White Dragon" }, { 'f', "Blue-Eyes White Dragon" } }, EFFECT + 1 },
	{ 79791695, { { 'f', "Number C101: Silent Honor DARK" } }, SUMMONED }, // CXyz Hope Chaos Barian Dragon
	{ 79791695, { { 'f', "CXyz Hope Chaos Barian Dragon" }, { 'f', "Number C101: Silent Honor DARK" } }, EFFECT + 1 },
	{ 80635735, { { 'h', "Polymerization" }, { 'h', "Polymerization" }, { 'h', "Aleister the Invoker" }, { 'h', "Cyber Dragon" }, { 'h', "Cyber Dragon" }, { 'e', "Cyber Twin Dragon" } }, SUMMONED }, // Invoked De Anima
	{ 80635735, { { 'f', "Invoked De Anima" }, { 'd', "Aleister the Invoker" }, { 'G', "Breakthrough Skill" }, { 'G', "Galaxy Cyclone" } }, EFFECT + 1 },
	{ 82323997, { { 'f', "Red Nova Dragon" }, { 's', "Assault Mode Activate" } }, SUMMONED }, // Red Nova Dragon/Assault Mode
	{ 82323997, { { 'f', "Red Nova Dragon/Assault Mode" }, { 'g', "Effect Veiler" }, { 'g', "Red Resonator" }, { 'H', "Pot of Greed" }, { 'F', "Summoned Skull" } }, EFFECT + 0 },
	{ 82323997, { { 'f', "Red Nova Dragon/Assault Mode" }, { 'F', "Blue-Eyes White Dragon" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 1 },
	{ 82323997, { { 'e', "Red Nova Dragon" }, { 'f', "Red Dragon Archfiend" }, { 'f', "Red Resonator" }, { 'f', "Red Resonator" }, { 's', "Assault Mode Activate" }, { 'H', "Raigeki" }, { 'H', "Raigeki" } }, EFFECT + 2 },
	{ 15778492, { { 'f', "Mechanicalchaser" }, { 'f', "Mechanicalchaser" }, { 'F', "Summoned Skull" } }, EFFECT + 0 }, // Gaming Gamer GG
	{ 15778492, { { 'f', "Mechanicalchaser" }, { 'f', "Mechanicalchaser" }, { 'F', "Summoned Skull" }, { 'g', "Superdreadnought Rail Cannon Gustav Max" } }, EFFECT + 1 },
	{ 16908882, { { 'f', "Archfiend Soldier" }, { 'f', "Archfiend Soldier" }, { 'f', "Archfiend Soldier" }, { 'd', "Barian's Seal" } }, EFFECT + 0 }, // Number 104: Masquerade V
	{ 22011594, { { 'f', "Necromancer of Dragon Magic" }, { 'e', "Blue-Eyes Ultimate Dragon" }, { 'g', "Blue-Eyes White Dragon" }, { 'g', "Blue-Eyes White Dragon" }, { 'g', "Blue-Eyes White Dragon" } }, EFFECT + 0 },
	{ 29053656, { { 'f', "Red Resonator" }, { 'f', "Night Express Knight" }, { 'g', "Stardust Dragon" } }, EFFECT + 0 }, // Crimson Dragon Quetzalcoatl
	{ 29053656, { { 'f', "Crimson Dragon Quetzalcoatl" }, { 'f', "Stardust Dragon" }, { 'F', "Breaker the Magical Warrior" }, { 'F', "Exiled Force" } }, EFFECT + 1 },
	{ 41763141, { { 'f', "Fata Dragna" }, { 'h', "Polymerization" }, { 'h', "Harpie Lady" }, { 'e', "Mudragon of the Swamp" } }, EFFECT + 1 },
	{ 45223540, { { 'e', "Dark Paladin" }, { 'd', "Dark Magician" }, { 'd', "Buster Blader" } }, EFFECT + 0 }, // Sorcerer of the Swamp
	{ 66787942, { { 'f', "Effect Veiler" }, { 'f', "Giant Soldier of Stone" }, { 'g', "Predaplant Moray Nepenthes" } }, EFFECT + 0 }, // Predaplant Bal Teah
	{ 66787942, { { 'g', "Predaplant Bal Teah" }, { 'g', "Polymerization" }, { 'h', "Cyber Dragon" }, { 'h', "Cyber Dragon" }, { 'e', "Cyber Twin Dragon" }, { 'H', "Kuriboh" }, { 'H', "Monster Reborn" }, { 'G', "Summoned Skull" } }, EFFECT + 1 },
	{ 67809530, { { 'f', "Red Resonator" }, { 'f', "Summoned Skull" }, { 'd', "Fiend Piece Golem" } }, EFFECT + 0 }, // The Crimson King
	{ 67809530, { { 'f', "The Crimson King" }, { 'e', "Red Dragon Archfiend" }, { 'F', "Breaker the Magical Warrior" }, { 'F', "Exiled Force" } }, EFFECT + 1 },
	{ 70383419, { { 'h', "Polymerization" }, { 'h', "Aleister the Invoker" }, { 'h', "Mystical Elf" }, { 'd', "Gamma Summon" } }, EFFECT + 0 }, // Invoked Baybarron
	{ 70383419, { { 'g', "Invoked Baybarron" }, { 'f', "Invoked Caliga" }, { 'F', "Summoned Skull" } }, EFFECT + 1 },
	{ 82692552, { { 'h', "Umi" }, { 'g', "Coralianectes, the Luminous Cradle Dragon" }, { 'h', "Salvage" }, { 'h', "Mermaid Knight" } }, EFFECT + 0 }, // Coralianectes
	{ 87395095, { { 'f', "Mother Grizzly" }, { 'F', "Blue-Eyes White Dragon" }, { 'd', "Giant Soldier of Stone" } }, EFFECT + 0 }, // Half Slice of Nickeline
	{ 87395095, { { 'f', "Half Slice of Nickeline" }, { 'f', "Junk Synchron" }, { 'e', "Black Rose Dragon" }, { 'h', "Giant Soldier of Stone" } }, EFFECT + 1 },
	{ 88300002, { { 'h', "Mystical Elf" } }, EFFECT + 1 }, // Evil Dragon Cards - Earth Dragon
	{ 88300002, { { 'h', "Giant Rat" }, { 'h', "Giant Soldier of Stone" }, { 'F', "Breaker the Magical Warrior" }, { 'F', "Exiled Force" } }, EFFECT + 2 },
	{ 92359409, { { 'f', "Superdreadnought Rail Cannon Gustav Max" }, { 'h', "Kuriboh" }, { 'F', "Breaker the Magical Warrior" }, { 'F', "Exiled Force" } }, EFFECT + 1 }, // Superdreadnought Rail Cannon Gustav Rocket
	{ 9843627, { { 'f', "Illusion Palladium Oracle Mahad" }, { 'g', "Dark Magician" }, { 'F', "Kuriboh" }, { 'F', "Mystical Elf" } }, EFFECT + 1 },
	{ 30875635, { { 'd', "Neo-Spacian Aqua Dolphin" } }, EFFECT + 0 }, // Miracle Ejector
	{ 30875635, { { 'd', "Feather Shot" }, { 'd', "Terra Firma Gravity" } }, EFFECT + 1 },
	{ 49828011, { { 'r', "Officiating Reverie" }, { 'f', "Number 22: Zombiestein" } }, EFFECT + 2 },
	{ 56838842, { { 'f', "Red Resonator" } }, EFFECT + 0 }, // Fiend Piece Golem
	{ 56838842, { { 'f', "Fiend Piece Golem" }, { 'f', "Junk Synchron" }, { 'e', "Red Dragon Archfiend" }, { 'g', "Archfiend Soldier" } }, EFFECT + 2 },
	{ 61345801, { { 'g', "Void Unleashing" }, { 'd', "Infernoid Harmadik" } }, EFFECT + 1 },
	{ 70488851, { { 'g', "Dark Paladin" }, { 'g', "Stardust Dragon" }, { 'g', "Number 39: Utopia" }, { 'g', "Vidolium the Unstable Power Patron of Unity" } }, EFFECT + 4 }, // Vidolium
	{ 10673071, { { 'g', "Aleister the Invoker" } }, EFFECT + 0 }, // Virakam, the Divine Spirit of Artifice
	{ 26364381, { { 'd', "Virgil, Rock Star of the Burning Abyss" }, { 'd', "Mobius the Frost Monarch" }, { 'd', "Full Active Duplex" }, { 'd', "Dual Assembwurm" }, { 'd', "Kaiser Sea Snake" } }, EFFECT + 0 }, // Demiurge Ema
	{ 86319972, { { 'g', "Gamma Summon" }, { 'r', "Invoked Caliga" }, { 'g', "Kycoo the Ghost Destroyer" }, { 'h', "Aleister the Invoker" }, { 'g', "Invocation" } }, EFFECT + 1 },
	{ 87818869, { { 'f', "Number 39: Utopia" }, { 'e', "Number 99: Utopic Dragon" }, { 'F', "Breaker the Magical Warrior" } }, EFFECT + 1 },
	{ 90011273, { { 'f', "Rokket Barrage" }, { 'f', "Starving Venom Fusion Dragon" }, { 'd', "Borrel Supplier" } }, EFFECT + 0 }, // Breachborrel Dragon
	{ 10307853, { { 's', "Garden of Talistones" }, { 'd', "Skill Drain" }, { 'd', "Call of the Haunted" }, { 'd', "Gravity Bind" }, { 'd', "Rivalry of Warlords" }, { 'd', "Gozen Match" } }, EFFECT + 1 }, // Garden of Talistones
	{ 53481938, { { 'f', "Rokket Barrage" }, { 'f', "Booster Dragon" } }, EFFECT + 1 }, // Rokket Barrage
	{ 34298391, { { 's', "Mind Scan" }, { 'g', "Toon Summoned Skull" }, { 'g', "Toon Table of Contents" } }, EFFECT + 1 }, // Mind Scan
	{ 10673071, { { 'f', "Virakam, the Divine Spirit of Artifice" }, { 'f', "Invoked Sorath" }, { 'g', "Mystical Elf" }, { 'H', "Effect Veiler" }, { 'H', "Effect Veiler" }, { 'H', "Effect Veiler" } }, EFFECT + 2 },
	{ 6361316, { { 'd', "Aroma Jar" } }, EFFECT + 0 }, // WAKE CUP! Kuro
	{ 33302589, { { 'f', "Constellar Castor" }, { 'f', "Constellar Pollux" }, { 'e', "Constellar Omega" }, { 'H', "Pot of Greed" }, { 'H', "Raigeki" } }, EFFECT + 1 },
	{ 38984832, { { 'h', "Summoned Skull" } }, ACTIVATED }, // GMX 55th Experiment Report
	{ 43989315, { { 'g', "Invoked Sorath" }, { 'g', "Aleister the Invoker" }, { 'g', "Mystical Elf" }, { 'f', "Summoned Skull" } }, EFFECT + 1 },
	{ 10000101, { { 'h', "Polymerization" }, { 'h', "The Winged Dragon of Ra" }, { 'h', "Helpoemer, Chanter of the Sun God" }, { 'h', "Gil Garth, Exterminator of the Sun God" }, { 'h', "Viser Des Shock, Tormentor of the Sun God" } }, SUMMONED }, // Ra, Sun God of Darkness
	{ 10000101, { { 'f', "The Winged Dragon of Ra, Sun God of Darkness" }, { 'h', "Sun God Domination" }, { 'F', "Summoned Skull" } }, EFFECT + 0 },
	{ 10000101, { { 'f', "The Winged Dragon of Ra, Sun God of Darkness" }, { 'F', "Summoned Skull" } }, EFFECT + 1 },
	{ 11911336, { { 'd', "Aussa the Earth Charmer" }, { 'd', "Eria the Water Charmer" }, { 'd', "Hiita the Fire Charmer" }, { 'd', "Wynn the Wind Charmer" } }, EFFECT + 0 }, // Spellbook of the Grand Circle
	{ 11911336, { { 'g', "Spellbook of the Grand Circle" }, { 'h', "Aussa the Earth Charmer" }, { 'h', "Familiar-Possessed - Aussa" }, { 'e', "Garura, Wings of Resonant Life" } }, EFFECT + 1 },
	{ 13023431, { { 'f', "Chevreuil, Hunting Scout of the Deep Forest" }, { 'f', "Gilford the Legend" }, { 'g', "Marauding Captain" }, { 'F', "Kuriboh" }, { 'F', "Kuriboh" } }, EFFECT + 1 },
	{ 23219323, { { 'f', "Junk Warrior/Assault Mode" }, { 'g', "Junk Warrior" }, { 'h', "Dark Hole" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 0 },
	{ 38129297, { { 'g', "Autorokket Dragon" }, { 'g', "Magnarokket Dragon" }, { 'e', "Borreload Furious Dragon" } }, ACTIVATED }, // Double Interlock
	{ 42138622, { { 's', "Vortex of Time" }, { 's', "Call of the Haunted" }, { 'f', "Zombie Master" }, { 'g', "Mystical Elf" }, { 'F', "Summoned Skull" }, { 'H', "Raigeki" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" } }, ACTIVATED },
	{ 45409943, { { 'f', "Luce the Dusk's Dark" }, { 'f', "Mystical Elf" }, { 'h', "Dark Hole" }, { 'F', "Summoned Skull" } }, EFFECT + 2 },
	{ 46985799, { { 'f', "Black Rose Dragon/Assault Mode" }, { 'H', "Monster Reborn" }, { 'G', "Mystical Elf" } }, EFFECT + 1 },
	{ 46985799, { { 'f', "Black Rose Dragon/Assault Mode" }, { 'f', "Black Rose Dragon" }, { 'h', "Dark Hole" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 2 },
	{ 51548207, { { 'f', "Hollowrokket Dragon" }, { 'f', "Booster Dragon" } }, EFFECT + 0 },
	{ 68508433, { { 'f', "Master Spirit Tech Force - Pendulum Ruler" } }, EFFECT + 0 },
	{ 68508433, { { 'f', "Master Spirit Tech Force - Pendulum Ruler" } }, EFFECT + 2 },
	{ 84464389, { { 'h', "Polymerization" }, { 'd', "Autorokket Dragon" }, { 'f', "Booster Dragon" }, { 'h', "Magnarokket Dragon" } }, EFFECT + 0 }, // Borreload Fatalflare Dragon
	{ 85154941, { { 'g', "Duke Archfiend" }, { 'f', "Crab Turtle" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 1 },
	{ 58769832, { { 'g', "Royal Archfiend" }, { 'f', "Crab Turtle" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 1 },
	{ 94467314, { { 's', "Rain of Frogs" }, { 'f', "Toadally Awesome" }, { 'F', "Summoned Skull" } }, EFFECT + 0 },
	{ 98937206, { { 'f', "Union Carrier" }, { 'f', "Rokket Detonator" }, { 'h', "Magnarokket Dragon" } }, EFFECT + 1 },
	{ 4891376, { { 'f', "Zalen the Shackled Dragon" }, { 's', "Mystical Space Typhoon" }, { 's', "Mystical Space Typhoon" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" }, { 'S', "Mystical Space Typhoon" }, { 'S', "Mystical Space Typhoon" } }, EFFECT + 1 },
	{ 11688916, { { 'f', "Solfachord Primoa" }, { 'f', "Mystical Elf" }, { 'f', "DoSolfachord Cutia" }, { 'f', "ReSolfachord Dreamia" }, { 'e', "GranSolfachord Musecia" }, { 'g', "Solfachord Elegance" } }, EFFECT + 2 },
	{ 33171768, { { 'f', "Axon Kicker Oracle" }, { 'H', "Cyber Dragon" }, { 'H', "Cyber Dragon" } }, EFFECT + 0 },
	{ 33171768, { { 'h', "Polymerization" }, { 'h', "Psychic Snail" }, { 'f', "Junk Warrior" }, { 'g', "Emergency Teleport" }, { 'H', "Raigeki" }, { 'H', "Dark Hole" } }, EFFECT + 1 },
	{ 75527221, { { 's', "Deadly Zombie Breath" }, { 's', "Call of the Haunted" }, { 'g', "Zombie Master" }, { 'f', "Zombie Master" }, { 'F', "Summoned Skull" } }, EFFECT + 0 },
	{ 94503794, { { 'f', "Kerzebs, the Gaoled Glutton" }, { 'h', "Pot of Greed" }, { 'H', "Pot of Greed" } }, EFFECT + 0 },
	{ 94503794, { { 'f', "Kerzebs, the Gaoled Glutton" }, { 'h', "Pot of Greed" }, { 'H', "Pot of Greed" } }, EFFECT + 1 },
	{ 4909946, { { 'h', "Kuriboh" }, { 'd', "Victory Viper XX03" } }, EFFECT + 1 }, // Boss on Parade
	{ 6260560, { { 'f', "Laevateinn the Burning Blade" }, { 'f', "Infernal Flame Emperor" }, { 'g', "Volcanic Shell" } }, EFFECT + 0 },
	{ 11852093, { { 'g', "D/D/D Alfred the Divine Sage King" }, { 'g', "Dark Contract with the Gate" }, { 'g', "Dark Contract with the Swamp King" }, { 'f', "D/D/D Flame King Genghis" }, { 'h', "Soul Release" }, { 'h', "Soul Release" } }, EFFECT + 1 },
	{ 17856505, { { 'f', "Ryu Kokki" }, { 'f', "Ryu Kokki" }, { 'F', "Summoned Skull" } }, EFFECT + 1 }, // Pumpking the Great Ghost King
	{ 17856505, { { 'f', "Ryu Kokki" }, { 'f', "Ryu Kokki" }, { 'F', "Summoned Skull" } }, EFFECT + 2 },
	{ 20049870, { { 'f', "GMX Researcher Selande" }, { 'f', "Evolved Daneen" }, { 'F', "Breaker the Magical Warrior" } }, EFFECT + 2 },
	{ 22106558, { { 'f', "Mechanical Mechanic" }, { 'h', "Banner of Courage" }, { 'h', "Geartown" }, { 'd', "Speedroid Skull Marbles" } }, EFFECT + 2 },
	{ 37458564, { { 'x', "Cyberse Contract Witch" }, { 'f', "Crab Turtle" }, { 'f', "Mystical Elf" }, { 'f', "Toadally Awesome" }, { 'h', "Dark Hole" } }, EFFECT + 1 },
	{ 47247792, { { 'h', "Polymerization" }, { 'h', "Beta The Magnet Warrior" }, { 'h', "Gamma The Magnet Warrior" } }, EFFECT + 0 }, // Conduction Warrior Plasma Magnum
	{ 47247792, { { 'f', "Conduction Warrior Plasma Magnum" }, { 'd', "Valkyrion the Magna Warrior" }, { 'h', "Alpha The Magnet Warrior" } }, EFFECT + 1 },
	{ 50604072, { { 'f', "Crimson Blader/Assault Mode" }, { 'f', "Crimson Blader" }, { 'h', "Dark Hole" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 1 },
	{ 55421040, { { 'h', "Marauding Captain" }, { 'h', "Gilford the Legend" }, { 'e', "Faisan, Hunting Scout of the Deep Forest" } }, ACTIVATED }, // Hunting Horn
	{ 86038337, { { 'h', "Hunting Horn" }, { 'h', "Marauding Captain" }, { 'h', "Marauding Captain" }, { 'g', "Marauding Captain" }, { 'g', "Buster Blader" } }, EFFECT + 1 },
	{ 3957130, { { 'f', "Magnarokket Dragon" }, { 'f', "Autorokket Dragon" }, { 'd', "Rapid Trigger" } }, EFFECT + 0 }, // Trisborrel Dragon
	{ 3957130, { { 'f', "Trisborrel Dragon" }, { 'g', "Metalrokket Dragon" }, { 'f', "Mystical Elf" } }, EFFECT + 1 },
	{ 5848934, { { 'f', "Dark Resonator" }, { 'f', "Marauding Captain" }, { 'g', "Emergency Teleport" } }, EFFECT + 0 }, // Serene Psychic Sorceress
	{ 29927283, { { 'g', "Returned Dino Daneen" }, { 'f', "GMX - ALLOS" }, { 'd', "GMX Researcher Selande" } }, EFFECT + 0 },
	{ 43150717, { { 'f', "Gagaga Magician" }, { 'f', "Mystical Elf" }, { 'f', "Mystical Elf" }, { 'e', "Number 39: Utopia" }, { 'd', "Xyz Reborn" } }, EFFECT + 1 }, // Xyz Lay
	{ 70659412, { { 'f', "Psychic Omnibuster" }, { 'H', "Pot of Greed" }, { 'H', "Pot of Greed" }, { 'H', "Raigeki" } }, EFFECT + 0 },
	{ 95448372, { { 'f', "Gouki The Giant Ogre" }, { 'd', "Dinowrestler Pankratops" } }, EFFECT + 1 }, // Gouki Gameface
	{ 43871165, { { 'f', "Jupredo the Shademachine Power Patron" }, { 'e', "Jupiter the Power Patron of Destruction" } }, EFFECT + 1 },
	{ 43871165, { { 'f', "Jupredo the Shademachine Power Patron" }, { 'e', "Jupiter the Power Patron of Destruction" } }, EFFECT + 2 },
	{ 10266279, { { 'f', "Junoldo the Shadespirit Power Patron" }, { 'e', "Junora the Power Patron of Tuning" } }, EFFECT + 1 },
	{ 10266279, { { 'f', "Junoldo the Shadespirit Power Patron" }, { 'e', "Junora the Power Patron of Tuning" }, { 'g', "Elfnote Lucina" } }, EFFECT + 2 },
	{ 36709484, { { 'f', "DoomZ XII Zero - Drastea" }, { 'd', "Medius the Pure" } }, EFFECT + 0 }, // Theorealize Past Lull
	{ 1595137, { { 'f', "Evolved Daneen" }, { 'h', "GMX Applied Experiment #55" }, { 'h', "GMX Applied Experiment #55" }, { 'd', "Returned Dino Daneen" } }, EFFECT + 1 },
	{ 99311889, { { 'f', "Jupiter the Power Patron of Destruction" }, { 'e', "Junora the Power Patron of Tuning" }, { 'e', "Nerva the Power Patron of Creation" } }, ACTIVATED }, // Prohibitive Power Patron Purview - Vilaea
	{ 65848113, { { 'f', "DoomZ XII End - Drastrius" }, { 'd', "DoomZ Change" } }, SUMMONED }, // DoomZ XIII Over - Graflareio
	{ 65848113, { { 'f', "DoomZ XIII Over - Graflareio" }, { 'd', "DoomZ Raiders" }, { 'h', "Dark Hole" }, { 'F', "Blue-Eyes White Dragon" } }, EFFECT + 2 },
	{ 75191028, { { 'f', "GMX - COMPREX" }, { 'h', "GMX Applied Experiment #55" }, { 'h', "GMX Applied Experiment #55" }, { 'd', "Returned Dino Daneen" }, { 'F', "Summoned Skull" } }, EFFECT + 1 },
};

struct Outcome { bool locked = false; int turns = 0; };
static Outcome play_new(const Deck& d0, const Deck& d1, int level0, int level1, uint32_t seed, const Setup* setup = nullptr) {
	Outcome res;
	intptr_t pduel = create_duel(seed);
	field* f = ((duel*)pduel)->game_field;
	std::mt19937 rng(seed);
	const Deck* decks[2] = { &d0, &d1 };
	for(int p = 0; p < 2; ++p) {
		set_player_info(pduel, p, 12000, 6, 1);
		auto main = decks[p]->main;
		// one copy of the card itself is in the opening hand
		if(!is_extra(g_info[main[0]].type)) new_card(pduel, main[0], p, p, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
		else new_card(pduel, main[1], p, p, LOCATION_HAND, 0, POS_FACEDOWN_DEFENSE);
		main.erase(main.begin());
		std::shuffle(main.begin(), main.end(), rng);
		for(int i = 0; i < 5; ++i) {
			new_card(pduel, main.back(), p, p, LOCATION_GRAVE, 0, POS_FACEUP);
			main.pop_back();
		}
		for(auto code : main) new_card(pduel, code, p, p, LOCATION_DECK, 0, POS_FACEDOWN_DEFENSE);
		for(auto code : decks[p]->extra) new_card(pduel, code, p, p, LOCATION_EXTRA, 0, POS_FACEDOWN_DEFENSE);
	}
	int zone[2][2] = {};
	for(auto& e : setup ? setup->cards : std::vector<std::pair<char, const char*>>()) {
		uint32_t code = 0;
		for(auto& i : g_info)
			if(i.second.name == e.second) code = i.first;
		if(!code) { std::printf("no card is named %s\n", e.second); res.locked = true; continue; }
		const int p = e.first < 'a' ? 1 : 0;
		const char w = (char)(e.first | 0x20);
		const int where = w == 'h' ? LOCATION_HAND : w == 'f' || w == 'x' ? LOCATION_MZONE : w == 's' ? LOCATION_SZONE : w == 'g' ? LOCATION_GRAVE
			: w == 'r' ? LOCATION_REMOVED : w == 'e' ? LOCATION_EXTRA : LOCATION_DECK;
		new_card(pduel, code, p, p, where, w == 'x' ? 5 : (where & LOCATION_ONFIELD) ? zone[p][w == 's']++ : where == LOCATION_DECK ? 1 : 0, // 1: at the bottom
			(where & (LOCATION_DECK | LOCATION_HAND | LOCATION_EXTRA | LOCATION_SZONE)) ? POS_FACEDOWN_DEFENSE : POS_FACEUP_ATTACK);
	}
	start_duel(pduel, 5u << 16);
	ygo::DuelAI ai[2] = { ygo::DuelAI(level0, seed * 2 + 1), ygo::DuelAI(level1, seed * 2 + 2) };
	static uint8_t msg[0x20000];
	std::vector<uint8_t> question;
	int retry = 0, asker = 0, repeats = 0;
	for(long step = 0; step < 60000; ++step) {
		uint32_t r = process(pduel);
		int32_t len = get_message(pduel, msg);
		if((len > 0 && msg[0] == MSG_WIN) || (r & PROCESSOR_END))
			break;
		// every card whose effect is on the chain now, and every card on the field
		for(auto& ch : f->core.current_chain)
			if(ch.triggering_effect) {
				const uint32_t code = ch.triggering_effect->get_handler()->data.code;
				g_used[code] |= 1;
				g_effects[code].insert(ch.triggering_effect->description & 0xf);
				// an effect that an Xyz Monster has from its material carries the material's button text
				const uint32_t text_of = ch.triggering_effect->description >> 4;
				if(text_of != code && g_info.count(text_of)) g_effects[text_of].insert(ch.triggering_effect->description & 0xf);
			}
		for(int p = 0; p < 2; ++p) {
			for(auto c : f->player[p].list_mzone) if(c) g_used[c->data.code] |= 2;
			for(auto c : f->player[p].list_szone) if(c && c->is_position(POS_FACEUP)) g_used[c->data.code] |= 4;
		}
		res.turns = (int)f->infos.turn_id;
		if(res.turns > 16)
			break;
		if(!(r & PROCESSOR_WAITING) || len <= 0)
			continue;
		if(msg[0] == MSG_RETRY) {
			if(++retry > 60 || question.empty()) { res.locked = true; break; }
		} else if(ygo::DuelAI::IsSelectMessage(msg[0])) {
			repeats = (question.size() == (size_t)len && std::equal(question.begin(), question.end(), msg)) ? repeats + 1 : 1;
			if(repeats > SAME_QUESTION_LIMIT) { res.locked = true; break; }
			question.assign(msg, msg + len);
			retry = 0;
			asker = ((msg[0] == MSG_SELECT_SUM) ? msg[2] : msg[1]) & 1;
		} else
			continue;
		auto answer = ai[asker].Respond(pduel, question.data(), question.size(), retry);
		if(ai[asker].Stuck()) { res.locked = true; break; }
		uint8_t buf[SIZE_RETURN_VALUE] = {};
		std::memcpy(buf, answer.data(), std::min<size_t>(answer.size(), sizeof buf));
		set_responseb(pduel, buf);
	}
	end_duel(pduel);
	return res;
}

int main(int argc, char** argv) {
	int duels = 2;
	bool list = false;
	std::set<uint32_t> only;
	for(int i = 1; i < argc; ++i) {
		if(!std::strcmp(argv[i], "--list")) list = true;
		else if(std::atoi(argv[i]) < 1000) duels = std::atoi(argv[i]);
		else only.insert((uint32_t)std::atoi(argv[i]));
	}
	init_engine();
	set_message_handler(collect_error);
	load_info("cards.cdb", false);
	load_info("expansions/konami.cdb", true);
	std::vector<uint32_t> codes;
	for(auto c : g_new)
		if(only.empty() || only.count(c)) codes.push_back(c);
	int played = 0, locked = 0;
	for(auto code : codes) {
		const Info& card = g_info[code];
		auto pool = related(card);
		for(int n = 0; n < duels; ++n) {
			std::mt19937 rng(code + n);
			Deck a = deck_around(card, pool, rng);
			const Info& other = g_info[g_new[rng() % g_new.size()]];
			Deck b = deck_around(other, related(other), rng);
			Outcome o = play_new(a, b, n % 3, (n + 1) % 3, code * 7 + n);
			++played;
			if(o.locked) {
				++locked;
				std::printf("LOCKED %u %s, duel %d (against %u %s)\n", code, card.name.c_str(), n, other.code, other.name.c_str());
			}
		}
	}
	int failed = 0;
	for(auto& setup : SETUPS) {
		if(!g_info.count(setup.card) || !(only.empty() || only.count(setup.card))) continue;
		const Info& card = g_info[setup.card];
		auto pool = related(card);
		auto shown = [&] {
			return setup.want >= EFFECT ? g_effects[setup.card].count(setup.want - EFFECT) != 0 : (g_used[setup.card] & setup.want) != 0;
		};
		g_used.erase(setup.card);
		g_effects.erase(setup.card);
		int n = 0;
		for(; n < 200 && !shown(); ++n) {
			std::mt19937 rng(setup.card + n);
			Deck a = deck_around(card, pool, rng);
			const Info& other = g_info[g_new[rng() % g_new.size()]];
			if(play_new(a, deck_around(other, related(other), rng), n % 3, 0, setup.card + n, &setup).locked) ++locked;
			++played;
		}
		bool ok = shown();
		if(!ok) ++failed;
		std::string what = setup.want == SUMMONED ? "is Summoned" : setup.want == ACTIVATED ? "is activated" : "activates effect " + std::to_string(setup.want - EFFECT);
		std::printf("%s %s %s with what it needs (%d duels)\n", ok ? "ok  " : "FAIL", card.name.c_str(), what.c_str(), n);
	}
	int unused = 0;
	for(auto code : codes) {
		const Info& card = g_info[code];
		if(!g_used.count(code)) {
			++unused;
			if(list) std::printf("NEVER USED %u %s\n", code, card.name.c_str());
		} else if(!(g_used[code] & 1)) {
			if(list) std::printf("NO EFFECT ACTIVATED %u %s\n", code, card.name.c_str());
		}
	}
	for(auto& e : g_errors)
		std::printf("ERROR x%d %s\n", e.second, e.first.c_str());
	std::printf("%d cards, %d duels, %d locked, %d different script errors, %d cards never used\n", (int)codes.size(), played, locked, (int)g_errors.size(), unused);
	bool ok = !locked && !failed && g_errors.empty();
	std::printf("%s\n", ok ? "PASSED" : "FAILED");
	return ok ? 0 : 1;
}
