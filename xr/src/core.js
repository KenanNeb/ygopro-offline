// The duel rules engine (ocgcore, built to WebAssembly by xr/core/build.sh) behind a small
// JavaScript interface. Works in the browser and in Node: the caller passes in the module
// factory (the default export of public/core/ocgcore.mjs) and the data from data/core.json.
//
//   const core = await loadCore(createOcgcore, coreData);
//   const duel = core.newDuel({ seed: 1, decks: [deckA, deckB] });
//   duel.run();                 // runs until the engine waits for a player's choice
//   duel.state().phase          // PHASE.MAIN1 ...
//   duel.respond(0);            // answers the choice it waits on
//
// Reading the engine's messages one by one (draws, moves, chains) comes in the next step; for
// now state() and count() read what the engine holds directly.

import { rng } from './sandbox.js';

export const PROCESSOR = {
  WAITING: 0x10000000,
  END: 0x20000000,
  SELECT_IDLECMD: 10,
  SELECT_EFFECTYN: 11,
  SELECT_BATTLECMD: 12,
  SELECT_YESNO: 13,
  SELECT_OPTION: 14,
  SELECT_CARD: 15,
  SELECT_CHAIN: 16,
  SELECT_UNSELECT_CARD: 17,
  SELECT_PLACE: 18,
  SELECT_POSITION: 19,
  SELECT_TRIBUTE_P: 20,
  SELECT_COUNTER: 22,
  SELECT_SUM: 23,
  SELECT_DISFIELD: 24,
  SORT_CARD: 25,
  SELECT_RELEASE: 26,
  SELECT_TRIBUTE: 27,
  ANNOUNCE_RACE: 110,
  ANNOUNCE_ATTRIB: 111,
  ANNOUNCE_LEVEL: 112,
  ANNOUNCE_CARD: 113,
  ANNOUNCE_TYPE: 114,
  ANNOUNCE_NUMBER: 115,
  ANNOUNCE_COIN: 116,
  ROCK_PAPER_SCISSORS: 119,
};

export const LOCATION = {
  DECK: 0x01, HAND: 0x02, MZONE: 0x04, SZONE: 0x08, GRAVE: 0x10, REMOVED: 0x20,
  EXTRA: 0x40, OVERLAY: 0x80, FZONE: 0x100, PZONE: 0x200,
};

export const POS = {
  FACEUP_ATTACK: 0x1, FACEDOWN_ATTACK: 0x2, FACEUP_DEFENSE: 0x4, FACEDOWN_DEFENSE: 0x8,
};

export const PHASE = {
  DRAW: 0x01, STANDBY: 0x02, MAIN1: 0x04, BATTLE_START: 0x08, BATTLE_STEP: 0x10,
  DAMAGE: 0x20, DAMAGE_CAL: 0x40, BATTLE: 0x80, MAIN2: 0x100, END: 0x200,
};

// Answers to SELECT_IDLECMD: (index << 16) | command, or one of the phase moves.
export const IDLE = {
  SUMMON: 0, SPSUMMON: 1, REPOSITION: 2, MSET: 3, SSET: 4, ACTIVATE: 5,
  TO_BATTLE: 6, TO_END: 7, SHUFFLE: 8,
};

export const MASTER_RULE_2020 = 5;
const MESSAGE_CAP = 0x20000;

export function shuffled(list, random) {
  const out = list.slice();
  for (let i = out.length - 1; i > 0; --i) {
    const j = Math.floor(random() * (i + 1));
    [out[i], out[j]] = [out[j], out[i]];
  }
  return out;
}

const encoder = new TextEncoder();

export async function loadCore(factory, data, { onMessage } = {}) {
  const scripts = data.scripts || {};
  const cards = data.cards || {};
  const missing = new Set();
  const module = await factory({
    readScript(name) {
      const key = name.replace(/^.*[\\/]/, '');
      const text = scripts[key];
      if (text == null) {
        missing.add(key);
        return null;
      }
      return encoder.encode(text);
    },
    readCard(code) {
      return cards[String(code)] || null;
    },
    onCoreMessage(type, text) {
      if (onMessage) onMessage(type, text);
    },
  });
  module._xr_init();
  const msg = module._malloc(MESSAGE_CAP);
  const ints = module._malloc(16 * 4);

  class Duel {
    constructor({ seed = 1, decks, lp = 8000, hand = 5, draw = 1, rule = MASTER_RULE_2020, options = 0 }) {
      this.ptr = module._create_duel(seed >>> 0);
      this.ended = false;
      const random = rng(seed ^ 0x5bd1e995);
      for (const p of [0, 1]) {
        module._set_player_info(this.ptr, p, lp, hand, draw);
        const deck = decks[p];
        for (const code of shuffled(deck.main, random))
          module._new_card(this.ptr, code, p, p, LOCATION.DECK, 0, POS.FACEDOWN_DEFENSE);
        for (const code of deck.extra || [])
          module._new_card(this.ptr, code, p, p, LOCATION.EXTRA, 0, POS.FACEDOWN_DEFENSE);
      }
      module._start_duel(this.ptr, ((rule & 0xffff) << 16) | (options & 0xffff));
    }

    // Runs the engine until it waits for a choice or the duel ends. Returns the processor type
    // it waits on (PROCESSOR.SELECT_*), or 0 once the duel is over. Each batch of messages the
    // engine writes goes to onBatch as a Uint8Array copy.
    run(onBatch) {
      if (this.ended) return 0;
      for (let guard = 0; guard < 100000; ++guard) {
        const r = module._process(this.ptr) >>> 0;
        const len = module._get_message(this.ptr, msg);
        if (onBatch && len > 0) onBatch(module.HEAPU8.slice(msg, msg + len));
        if (r & PROCESSOR.END) {
          this.ended = true;
          return 0;
        }
        if (r & PROCESSOR.WAITING) {
          const type = module._xr_wait_type(this.ptr);
          return type < 0 ? 0 : type;
        }
      }
      throw new Error('the duel engine did not stop');
    }

    // The player the engine waits on.
    waitingPlayer() {
      return module._xr_wait_player(this.ptr);
    }

    // The first free zone (0 to 4) of a player's Main Monster Zone (location MZONE) or Spell &
    // Trap Zone (SZONE), or -1.
    freeZone(player, location) {
      return module._xr_free_zone(this.ptr, player, location);
    }

    respond(value) {
      module._set_responsei(this.ptr, value | 0);
    }

    respondBytes(bytes) {
      const buf = module._malloc(Math.max(bytes.length, 1));
      module.HEAPU8.set(bytes, buf);
      module._set_responseb(this.ptr, buf);
      module._free(buf);
    }

    state() {
      module._xr_state(this.ptr, ints);
      const v = module.HEAP32.subarray(ints >> 2, (ints >> 2) + 16);
      return {
        turn: v[0], phase: v[1], turnPlayer: v[2], lp: [v[3], v[4]],
        summonable: v[5], spsummonable: v[6], repositionable: v[7], msetable: v[8],
        ssetable: v[9], attackable: v[10], activatable: v[11],
        toBattle: !!v[12], toMain2: !!v[13], toEnd: !!v[14],
      };
    }

    count(player, location) {
      return module._query_field_count(this.ptr, player, location);
    }

    end() {
      if (this.ptr) module._end_duel(this.ptr);
      this.ptr = 0;
      this.ended = true;
    }
  }

  return {
    module,
    missingScripts: missing,
    newDuel: (opts) => new Duel(opts),
  };
}
