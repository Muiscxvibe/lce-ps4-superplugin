/* Minimal Lua 5.4.8 host for the Backport host tests: the same VM sources as the SDK (modules/script/lua),
 * standard libraries, `arg` = the remaining command-line words. Usage: lua54 script.lua [args...] */
#include <stdio.h>
#include "lua.h"
#include "lualib.h"
#include "lauxlib.h"

int main(int argc, char **argv) {
    if (argc < 2) { fprintf(stderr, "usage: %s script.lua [args...]\n", argv[0]); return 2; }
    lua_State *L = luaL_newstate();
    if (!L) return 2;
    luaL_openlibs(L);
    lua_createtable(L, argc, 0);
    for (int i = 1; i < argc; ++i) { lua_pushstring(L, argv[i]); lua_rawseti(L, -2, i - 1); }
    lua_setglobal(L, "arg");
    int rc = luaL_dofile(L, argv[1]);
    if (rc != LUA_OK) { fprintf(stderr, "%s\n", lua_tostring(L, -1)); lua_close(L); return 1; }
    lua_close(L);
    return 0;
}
