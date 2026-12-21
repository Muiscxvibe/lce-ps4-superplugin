#!/usr/bin/env python3
import hashlib
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import save_preflight as preflight


def ledger(*lines):
    body = ("LCEIDS 1\n" + "".join(line + "\n" for line in lines)).encode()
    return body + f"sha256 {hashlib.sha256(body).hexdigest()}\n".encode()


def record(*lines):
    body = ("lce-world-mods 1\nmod backport 1.0.0\n" + "".join(line + "\n" for line in lines)).encode()
    return body + f"end {1 + len(lines)}\n".encode()


class PreflightTest(unittest.TestCase):
    def test_ledger_validation(self):
        sample = ledger("block backport:glass 316", "item backport:gem 2283")
        self.assertEqual(preflight.ledger_entries(sample)["block", "backport:glass"], 316)
        for case in [b"", sample.replace(b"316", b"317"), ledger("block backport:glass 0316"),
                     ledger("block backport:glass 316", "block backport:stone 316"),
                     ledger("item backport:gem 1084", "block backport:glass 316"),
                     ledger("block backport:glass 316", "item backport:gem 1084"),
                     ledger("block backport:glass 316", "block backport:glass 317"),
                     ledger("biome backport:grove 65536")]:
            with self.subTest(case=case), self.assertRaises(ValueError):
                preflight.ledger_entries(case)

    def test_record_validation(self):
        self.assertEqual(preflight.record_entries(record("entity backport:bee 0", "entity backport:fox 0"))["entity", "backport:bee"], 0)
        for case in [record("block backport:x 316")[:-1], record("block backport:x 316").replace(b"end 2", b"end 3"),
                     record("block backport:x 316", "item backport:y 1084"), record("block pyrite:x 316"),
                     record("block backport:x 316", "block backport:y 316"), record("entity backport:bee 33")]:
            with self.subTest(case=case), self.assertRaises(ValueError):
                preflight.record_entries(case)

    def test_mapping_and_pairing(self):
        source = preflight.record_entries(record("block backport:glow_lichen_1 316", "block backport:glow_lichen_31 317",
                                                "block backport:white_candle_4 318", "block backport:black_candle_3_lit 366",
                                                "block backport:black_candle_cake_lit 367", "block backport:resin_clump_film_63 368",
                                                "block backport:sculk_vein_16 369", "block backport:another 370",
                                                "item backport:gem 2283", "potion backport:raid 0"))
        target = preflight.record_entries(record("block backport:glow_lichen_0 700", "block backport:glow_lichen_1 316",
                                                "block backport:white_candle 701", "block backport:lit_candles_3_b 702",
                                                "block backport:candle_cake_lit_b 703", "block backport:resin_clump_film_3 704",
                                                "block backport:sculk_vein_1 705", "block backport:another 370",
                                                "item backport:gem 2284", "potion backport:raid 0"))
        usage = {i << 4: 3 for i in (316, 317, 318, 366, 367, 368, 369)} | {(370 << 4) | 9: 11, (316 << 4) | 2: 17}
        out = preflight.compare(source, target, usage=usage)
        self.assertEqual(out["terrain_cells_by_status"], {"remap_required": 21, "unchanged_candidate": 11, "unexpected_expanded_aux": 17})
        pairs = [(r["target_id"], r["target_aux"]) for r in out["terrain_states"] if r["status"] == "remap_required"]
        self.assertEqual(pairs, [(700, 1), (316, 15), (701, 3), (702, 0), (703, 0), (704, 15), (705, 0)])
        self.assertEqual(out["terrain_states"][0]["target_occupant_at_old_id"], "backport:glow_lichen_1")
        self.assertEqual(out["changed_non_block_declarations_not_scanned"],
                         [{"kind": "item", "key": "backport:gem", "source_id": 2283, "target_id": 2284}])
        with self.assertRaisesRegex(ValueError, "expanded source"):
            preflight.compare(target, source)
        with self.assertRaisesRegex(ValueError, "durable ledger disagree"):
            preflight.compare(source, target, preflight.ledger_entries(ledger("block backport:glow_lichen_1 317")))

    def test_high_alias_native_slot_and_inactive_reservation(self):
        source = {("block", "backport:original"): 316, ("block", "backport:other"): 1084,
                  ("block", "backport:big"): 2364, ("block", "backport:fixed"): 400}
        target = {("block", "backport:original"): 1024, ("block", "backport:other"): 316,
                  ("block", "backport:big"): 1025, ("block", "backport:fixed"): 400}
        historical = source | {("block", "backport:retired"): 317}
        usage = {1084 << 4: 1, 2364 << 4: 2, 317 << 4: 3, 318 << 4: 4, 316 << 4: 5, (400 << 4) | 0x800e: 6}
        out = preflight.compare(source, target, source_ledger=historical, usage=usage)
        self.assertEqual(out["target_native_blockers"], [{"id": 1025, "key": "backport:big"}])
        self.assertEqual(out["terrain_cells_by_status"], {"unverified_legacy_alias": 1, "ambiguous_flag_or_id": 2,
                                                          "inactive_source_reservation": 3, "unknown_source_slot": 4,
                                                          "remap_required": 5, "unchanged_candidate": 6})
        alias = next(r for r in out["terrain_states"] if r["status"] == "unverified_legacy_alias")
        self.assertEqual((alias["retail_alias_key"], alias["source_key"]), ("backport:original", "backport:other"))
        self.assertEqual(out["declared_status_counts"]["unrepresentable_source_id"], 1)

    def test_split_histogram(self):
        self.assertEqual(preflight.load_usage(b"lce-terrain-states 1 1 2\n13c0 7\n13c1 3\nend 2\n"),
                         ({"regions": 1, "columns": 2}, {0x13c0: 7, 0x13c1: 3}))
        for case in [b"", b"lce-terrain-states 1 1 1\n13c0 7\n13c0 3\nend 2\n", b"lce-terrain-states 1 1 257\nend 0\n",
                     b"lce-terrain-states 1 1 1\n13c0 1000000\nend 1\n"]:
            with self.subTest(case=case), self.assertRaises(ValueError):
                preflight.load_usage(case)


def synthetic_region():
    # v13 at (0, 0); type-1 brick palette, every first-layer state 316:0, every second-layer state 317:3 flagged.
    pages = bytearray(256)
    struct.pack_into("<3H", pages, 0, 0x3000, 0x10, 0x10)  # presence of layer 2, then two uniform stock brick states
    struct.pack_into("<2H", pages, 128, (316 << 4), 0x8000 | (317 << 4) | 3)
    pages[140:148] = b"\xff" * 8
    payload = struct.pack(">HHiiqqH", 13, 0x400, 0, 0, 0, 0, 1)
    payload += bytes(32) + b"\x01" + bytes(15) + pages + bytes(4 * 132 + 256 + 2 + 256) + b"\x0a\x00\x00\x00"
    compressed = zlib.compress(payload)
    region = bytearray(12288)
    struct.pack_into("<I", region, 0, 0x201)
    struct.pack_into("<II", region, 8192, len(compressed), len(payload))
    region[8200:8200 + len(compressed)] = compressed
    # Valid, intentionally slow zero-run packing of single bytes to keep a tiny known fixture implementation.
    return struct.pack("<I", len(region)) + b"".join(bytes([byte]) if byte else b"\x00\x01" for byte in region)


def check_scanner(executable):
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "GAMEDATA_00000000"
        content = synthetic_region()
        path.write_bytes(content)
        result = subprocess.run([executable, directory], check=True, capture_output=True)
        assert preflight.load_usage(result.stdout) == ({"regions": 1, "columns": 1}, {0x10: 128, 0x13c0: 64, 0x93d3: 64})
        assert path.read_bytes() == content
        path.write_bytes(content[:-5])
        result = subprocess.run([executable, directory], capture_output=True)
        assert result.returncode == 2 and result.stdout == b"" and b"invalid split region" in result.stderr


def check_lua(executable):
    # The new gameplay lookup functions, independent of the Python destination calculation.
    lua = """
package.path = './scripts/?.lua;' .. package.path
local candle = require('updates.caves_cliffs_1.candles')
local cake = require('updates.caves_cliffs_1.candle_cakes')
local film = require('lib.multiface')
local sculk = require('updates.wild.sculk_growth')
local function emit(old, key, data) print(old .. ' ' .. key .. ' ' .. data) end
for i, colour in ipairs({'','white_','orange_','magenta_','light_blue_','yellow_','lime_','pink_','gray_',
                          'light_gray_','cyan_','purple_','blue_','brown_','green_','red_','black_'}) do
    for _, lit in ipairs({false,true}) do
        local suffix = lit and '_lit' or ''
        emit('backport:' .. colour .. 'candle_cake' .. suffix, cake.key_of(i,lit))
        for n=1,4 do
            emit('backport:' .. colour .. 'candle' .. (n > 1 and ('_'..n) or '') .. suffix, candle.key_of(colour,n,lit))
        end
    end
end
for i = 1,63 do
    for _, prefix in ipairs({'backport:glow_lichen','backport:resin_clump_film'}) do
        emit(prefix .. '_' .. i, film.place(prefix,i))
    end
    emit('backport:sculk_vein_' .. i, sculk.vein_key(i))
end
"""
    result = subprocess.run([str(Path(executable).resolve()), "/dev/stdin"], cwd=Path(__file__).resolve().parents[1],
                            input=lua, text=True, capture_output=True, check=True)
    observed = {old: (key, int(aux)) for old, key, aux in (line.split() for line in result.stdout.splitlines())}
    assert observed == preflight.COLLAPSED


if __name__ == "__main__":
    if "--scanner" in sys.argv:
        at = sys.argv.index("--scanner")
        check_scanner(sys.argv[at + 1])
        del sys.argv[at:at + 2]
        print("terrain scanner fixture: both layers, packed flag and failed input checked")
    if "--lua" in sys.argv:
        at = sys.argv.index("--lua")
        check_lua(sys.argv[at + 1])
        del sys.argv[at:at + 2]
        print(f"Lua state fixture: all {len(preflight.COLLAPSED)} mappings match gameplay")
    unittest.main()
