#!/usr/bin/env python3
"""Compare a pre-1745f600 Backport registry with the grouped 1745f600 layout. Read only."""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re


KINDS = {"item", "block", "effect", "enchant", "biome", "potion"}
LEDGER_IDS = KINDS - {"potion"}   # potion and entity world sidecars carry the name and ID 0
STOCK_LIMIT = 365
TARGET_LIMIT = 1024
SDK_STOCK_HOLES = {254, 262, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 294, 314, 315, 316, 317, 318}
BUNDLED_STOCK = {253, 261}
COLOURS = ("", "white_", "orange_", "magenta_", "light_blue_", "yellow_", "lime_", "pink_", "gray_", "light_gray_",
           "cyan_", "purple_", "blue_", "brown_", "green_", "red_", "black_")
FILMS = ("backport:glow_lichen", "backport:resin_clump_film", "backport:sculk_vein")


def uint(text, maximum):
    if not re.fullmatch(r"0|[1-9][0-9]{0,9}", text) or int(text) > maximum:
        raise ValueError(f"noncanonical or out-of-range integer {text!r}")
    return int(text)


def key_ok(key):
    return len(key) < 64 and ".." not in key and re.fullmatch(r"[a-z0-9_]{2,31}:[a-z0-9_./#-]+", key)


def block_item_id(block):
    return block if block < 256 else block + 768


def checked_entries(entries, ledger):
    keyed, numeric = {}, {}
    for kind, key, number in entries:
        if not key_ok(key) or (kind, key) in keyed:
            raise ValueError(f"invalid or duplicate key {kind} {key}")
        keyed[kind, key] = number
        if not ledger and kind in {"entity", "potion"}:
            if number != 0:
                raise ValueError(f"named kind has numeric id {kind} {key} {number}")
            continue
        slots = [(kind, number)]
        if kind == "block":
            slots.append(("item", block_item_id(number)))
        for slot in slots:
            if slot in numeric:
                raise ValueError(f"numeric {slot[0]} id {slot[1]} owned by both {numeric[slot]} and {key}")
            numeric[slot] = key
    return keyed


def ledger_entries(raw):
    # ledger.cpp accepts an empty file for fresh allocators. It cannot prove a historical map.
    if len(raw) < 81 or not raw.startswith(b"LCEIDS 1\n") or not re.fullmatch(rb"sha256 [0-9a-f]{64}\n", raw[-72:]):
        raise ValueError("missing canonical LCEIDS 1 header or SHA-256 trailer")
    body, digest = raw[:-72], raw[-65:-1]
    if hashlib.sha256(body).hexdigest().encode() != digest:
        raise ValueError("ledger SHA-256 mismatch")
    entries = []
    for line in body.decode("ascii").split("\n")[1:-1]:
        fields = line.split(" ")
        if len(fields) != 3 or fields[0] not in KINDS:
            raise ValueError(f"invalid ledger line {line!r}")
        kind, key, number = fields
        entries.append((kind, key, uint(number, 9999999 if kind in {"item", "block"} else 65535)))
    if not body.endswith(b"\n"):
        raise ValueError("unterminated ledger entry")
    return checked_entries(entries, ledger=True)


def record_entries(raw):
    lines = raw.decode("ascii").split("\n")
    if len(lines) < 3 or lines[0] != "lce-world-mods 1" or lines[-2] != f"end {len(lines) - 3}" or lines[-1]:
        raise ValueError("incomplete or noncanonical lce-world-mods 1 record")
    entries, mods = [], set()
    for line in lines[1:-2]:
        fields = line.split(" ")
        if len(fields) != 3 or any(not re.fullmatch(r"[!-~]+", f) for f in fields):
            raise ValueError(f"invalid record line {line!r}")
        kind, key, number = fields
        if kind == "mod":
            if ":" in key or key in mods:
                raise ValueError(f"invalid or duplicate provider {key}")
            mods.add(key)
        else:
            if kind not in KINDS | {"entity"}:
                raise ValueError(f"unknown saved registry {kind}")
            entries.append((kind, key, uint(number, 0xffffffff)))
    for _, key, _ in entries:
        if key.split(":", 1)[0] not in mods:
            raise ValueError(f"content owner not recorded for {key}")
    return checked_entries(entries, ledger=False)


def authoritative_view(record, ledger):
    if ledger is not None:
        for (kind, key), number in record.items():
            if kind in LEDGER_IDS and ledger.get((kind, key)) != number:
                raise ValueError(f"world record and durable ledger disagree for {kind} {key} {number}")
    return {number: key for (kind, key), number in record.items() if kind == "block"}


def collapsed_states():
    """old key -> (count/colour/face-preserving new key, aux), all old aux values were zero."""
    states = {}
    for colour, prefix in enumerate(COLOURS):
        group, aux = divmod(colour, 16)
        for lit in (False, True):
            suffix = "_lit" if lit else ""
            group_suffix = "_b" if group else ""
            states[f"backport:{prefix}candle_cake{suffix}"] = (f"backport:candle_cake{suffix}{group_suffix}", aux)
            for count in range(1, 5):
                key = f"backport:{prefix}candle" + (f"_{count}" if count > 1 else "") + suffix
                value = (f"backport:lit_candles_{count}{group_suffix}", aux) if lit else (f"backport:{prefix}candle", count - 1)
                states[key] = value
    for prefix in FILMS:
        for mask in range(1, 64):
            group, aux = divmod(mask, 16)  # D/U/N/S/W/E = 1/2/4/8/16/32
            states[f"{prefix}_{mask}"] = (f"{prefix}_{group}", aux)
    assert len(states) == len(set(states.values())) == 359
    return states


COLLAPSED = collapsed_states()
GROUPED = {key for key, _ in COLLAPSED.values()}


def block_move(key, aux, target):
    dst, data = COLLAPSED.get(key, (key, aux))
    if key in COLLAPSED and aux != 0:
        return {"status": "unexpected_expanded_aux", "source_key": key}
    row = {"source_key": key, "target_key": dst, "target_aux": data}
    number = target.get(("block", dst))
    if number is None:
        return row | {"status": "target_key_missing"}
    row["target_id"] = number
    if not target_block_slot(number):
        return row | {"status": "impossible_target_slot"}
    return row


def target_block_slot(number):
    return number in SDK_STOCK_HOLES or STOCK_LIMIT < number <= TARGET_LIMIT


def terrain_state(raw, source, target, target_ids, historical):
    source_id = (raw & 0x7fff) >> 4
    aux = raw & 15
    flags = raw & 0x8000
    key = source.get(source_id)
    occupant = target_ids.get(source_id)
    row = {"packed": f"0x{raw:04x}", "source_id": source_id, "source_aux": aux}
    if flags:
        row["stored_flag"] = "0x8000"
        # The storage getter strips this bit. In old 12-bit declarations it can also be id + 2048.
        alternative = source.get(raw >> 4) or historical.get(raw >> 4)
        if alternative:
            return row | {"status": "ambiguous_flag_or_id", "full_id_candidate": alternative}
    if occupant:
        row["target_occupant_at_old_id"] = occupant
    if source_id > TARGET_LIMIT:
        # Retail terrain dispatch 0x5b513d selects id - 768 in this range. Neither a ledger row nor
        # the lower alias proves which meaning survived a prior read/save round trip.
        alias = source_id - 768
        potentials = {"status": "unverified_legacy_alias", "retail_alias_id": alias}
        if alias in source:
            potentials["retail_alias_key"] = source[alias]
        if key:
            potentials |= block_move(key, aux, target)
            potentials["status"] = "unverified_legacy_alias"
        return row | potentials
    if key is None:
        if source_id in historical:
            return row | {"status": "inactive_source_reservation", "reserved_source_key": historical[source_id]}
        if source_id in SDK_STOCK_HOLES or source_id > STOCK_LIMIT or occupant:
            return row | {"status": "unknown_source_slot"}
        if source_id in BUNDLED_STOCK:
            return row | {"status": "unverified_bundled_provider"}
        return row | {"status": "outside_known_sdk_space"}
    if source_id not in SDK_STOCK_HOLES and source_id <= STOCK_LIMIT:
        return row | {"status": "impossible_source_slot", "source_key": key}
    move = block_move(key, aux, target)
    if "status" in move:
        return row | move
    number, data = move["target_id"], move["target_aux"]
    status = "unchanged_candidate" if (number, data, move["target_key"]) == (source_id, aux, key) else "remap_required"
    return row | move | {"status": status}


def compare(source, target, source_ledger=None, target_ledger=None, usage=None):
    source_ids, target_ids = authoritative_view(source, source_ledger), authoritative_view(target, target_ledger)
    if not any(k.startswith("backport:") for k in source_ids.values()) or not any(k.startswith("backport:") for k in target_ids.values()):
        raise ValueError("both records must contain Backport block declarations")
    unexpected = (set(source_ids.values()) & (GROUPED - COLLAPSED.keys())) | (set(target_ids.values()) & (COLLAPSED.keys() - GROUPED))
    if unexpected:
        raise ValueError(f"records do not match expanded source and grouped target layouts: {min(unexpected)}")
    historical = {n: key for (kind, key), n in (source_ledger or {}).items() if kind == "block"}
    # Archived records describe every registered key, not that every key occurred in the save.
    declared = []
    for ident, key in sorted(source_ids.items()):
        if ident <= 2047:
            declared.append(terrain_state(ident << 4, source_ids, target, target_ids, historical))
        else:
            declared.append({"source_id": ident, "source_key": key, "status": "unrepresentable_source_id"})
    nonblocks = []
    for (kind, key), ident in sorted(source.items()):
        if kind == "block":
            continue
        number = target.get((kind, key))
        if number != ident:
            nonblocks.append({"kind": kind, "key": key, "source_id": ident, "target_id": number})
    result = {"declared_blocks": declared, "declared_status_counts": dict(Counter(r["status"] for r in declared)),
              "declaration_counts": {"source_blocks": len(source_ids), "target_blocks": len(target_ids)},
              "target_native_blockers": [{"id": ident, "key": key} for ident, key in sorted(target_ids.items()) if not target_block_slot(ident)],
              "changed_non_block_declarations_not_scanned": nonblocks}
    if usage is not None:
        used = [terrain_state(w, source_ids, target, target_ids, historical) | {"cells": n} for w, n in sorted(usage.items())]
        cells = Counter()
        for row in used:
            cells[row["status"]] += row["cells"]
        result.update(terrain_states=used, terrain_cells_by_status=dict(cells))
    return result


def load_usage(raw):
    lines = raw.decode("ascii").split("\n")
    if len(lines) < 3 or not re.fullmatch(r"lce-terrain-states 1 [1-9][0-9]* [1-9][0-9]*", lines[0]) or lines[-1]:
        raise ValueError("incomplete or empty lce-terrain-states 1 report")
    regions, columns = map(int, lines[0].split()[2:])
    if lines[-2] != f"end {len(lines) - 3}":
        raise ValueError("wrong terrain report row count")
    states = {}
    for line in lines[1:-2]:
        m = re.fullmatch(r"([0-9a-f]{4}) ([1-9][0-9]{0,19})", line)
        if not m or not int(m[1], 16) or int(m[1], 16) in states:
            raise ValueError(f"invalid or duplicate terrain state {line!r}")
        states[int(m[1], 16)] = int(m[2])
    if columns > regions * 256 or sum(states.values()) > columns * 16 * 4096 * 2:
        raise ValueError("terrain report exceeds maximum cells for its split regions")
    return {"regions": regions, "columns": columns}, states


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("source-record", "target-record", "source-ledger", "target-ledger", "terrain-states"):
        p.add_argument(f"--{name}", type=Path, required=name in {"source-record", "target-record"})
    p.add_argument("--fixture", action="store_true", help="label replayed fresh-ledger declarations, never actual save IDs")
    a = p.parse_args()
    if a.fixture and a.terrain_states:
        p.error("never compare replayed fixture IDs to actual saved terrain")
    evidence = {"input_sha256": {}, "mode": "fixture" if a.fixture else "records", "world_safe_to_open": "not-certified",
                "scope": "copied PS4 split-region terrain only; no inventory, entity/block-entity NBT, ticks, owned tall/infinite stores, or rewrite"}

    def read(path, label, parser):
        if path is None:
            return None
        data = path.read_bytes()
        evidence["input_sha256"][label] = hashlib.sha256(data).hexdigest()
        return parser(data)

    try:
        source = read(a.source_record, "source_record", record_entries)
        target = read(a.target_record, "target_record", record_entries)
        sledger = read(a.source_ledger, "source_ledger", ledger_entries)
        tledger = read(a.target_ledger, "target_ledger", ledger_entries)
        terrain = read(a.terrain_states, "terrain_states", load_usage)
        if terrain:
            evidence["scanned"] = terrain[0]
        evidence |= compare(source, target, sledger, tledger, terrain[1] if terrain else None)
    except (OSError, ValueError) as e:
        p.exit(2, f"preflight refused input: {e}\n")
    print(json.dumps(evidence, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
