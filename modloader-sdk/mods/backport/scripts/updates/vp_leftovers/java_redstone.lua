-- Java redstone (opt-in, default off; stock 1.95 redstone stays untouched when it is off).
-- The behaviours live in the plugin's native patches, which read this setting ("feature.java_redstone", together with the
-- main switch "backport.enabled") from the saved settings or the config file about once a second, so they follow the
-- Mods menu at once and a world survives the setting being flipped (nothing is saved in the world by the patches).
-- Today the option makes pistons treat every block with a block entity (chests, furnaces, dispensers, signs, skulls,
-- beacons and the like) as immovable, as Java's PistonBaseBlock.isPushable does. Details: PARITY.md "Java redstone".
local def = {
  id = "java_redstone", update = "vp_leftovers", java = "26.3", title = "Java redstone",
  default = false,
}
return def
