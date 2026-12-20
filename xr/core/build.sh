#!/usr/bin/env bash
# Builds the duel rules engine (ocgcore + Lua 5.4) to WebAssembly for the XR front end.
# Needs an activated Emscripten SDK (emcc on PATH) and Lua 5.4 sources.
#
#   xr/core/build.sh <lua-source-dir>
#
# <lua-source-dir> is the folder that holds lua.h and lapi.c (lua-5.4.x/src). Lua is compiled
# as C++, as ocgcore requires (Lua errors become C++ exceptions). Output:
#   xr/public/core/ocgcore.mjs and ocgcore.wasm
set -euo pipefail

if [ $# -ne 1 ] || [ ! -f "$1/lua.h" ]; then
	echo "usage: $0 <lua-source-dir containing lua.h>" >&2
	exit 2
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
XR="$(dirname "$HERE")"
ROOT="$(dirname "$XR")"
LUA="$(cd "$1" && pwd)"
OBJ="$XR/core/obj"
OUT="$XR/public/core"
mkdir -p "$OBJ" "$OUT"

FLAGS=(-O2 -fexceptions)
CXXFLAGS=("${FLAGS[@]}" -std=c++17 -I"$LUA" -I"$ROOT/ocgcore" -I"$ROOT/gframe")

jobs="$(nproc 2>/dev/null || echo 2)"
compile() {
	local src="$1" obj="$2"; shift 2
	if [ ! -f "$obj" ] || [ "$src" -nt "$obj" ]; then
		em++ "$@" -c "$src" -o "$obj"
	fi
}
export -f compile

pids=()
for src in "$LUA"/*.c; do
	name="$(basename "$src" .c)"
	case "$name" in lua|luac) continue ;; esac
	compile "$src" "$OBJ/lua_$name.o" -x c++ "${CXXFLAGS[@]}" &
	pids+=($!)
	if [ "${#pids[@]}" -ge "$jobs" ]; then wait "${pids[0]}"; pids=("${pids[@]:1}"); fi
done
# gframe/duel_ai.cpp is the desktop client's computer opponent; it needs only the engine.
for src in "$ROOT"/ocgcore/*.cpp "$ROOT/gframe/duel_ai.cpp" "$HERE/glue.cpp"; do
	name="$(basename "$src" .cpp)"
	compile "$src" "$OBJ/core_$name.o" "${CXXFLAGS[@]}" &
	pids+=($!)
	if [ "${#pids[@]}" -ge "$jobs" ]; then wait "${pids[0]}"; pids=("${pids[@]:1}"); fi
done
for pid in "${pids[@]}"; do wait "$pid"; done

EXPORTS='["_malloc","_free","_xr_init","_xr_wait_type","_xr_wait_player","_xr_free_zone","_xr_state","_xr_cards","_xr_list","_xr_wait_info","_xr_choice_cards","_xr_choice_options","_xr_ai_new","_xr_ai_free","_xr_ai_hint","_xr_ai_respond","_xr_ai_hand","_create_duel","_start_duel","_preset_duel_options","_end_duel","_set_player_info","_get_log_message","_get_message","_process","_new_card","_query_card","_query_field_count","_query_field_card","_query_field_info","_set_responsei","_set_responseb"]'

em++ "${FLAGS[@]}" "$OBJ"/*.o -o "$OUT/ocgcore.mjs" \
	-sMODULARIZE=1 -sEXPORT_ES6=1 -sEXPORT_NAME=createOcgcore \
	-sENVIRONMENT=web,node -sALLOW_MEMORY_GROWTH=1 -sSTACK_SIZE=4194304 \
	-sEXPORTED_FUNCTIONS="$EXPORTS" -sEXPORTED_RUNTIME_METHODS='["HEAPU8","HEAP32"]'

ls -l "$OUT"
