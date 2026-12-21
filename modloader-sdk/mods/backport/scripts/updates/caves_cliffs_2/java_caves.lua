-- Java 1.18 noise caves (cheese, spaghetti, noodle caves, cave entrances and pillars), computed with Java 26.3's own
-- density functions (worldgen195 jcaves: bit-exact against the game). They replace the stock 1.95 tunnels in chunks
-- generated while the setting is on; existing chunks never change. Ravines, underwater carvers and structures stay.
-- Not yet Java: aquifers (blocks next to water or lava are left as a wall), the deep layer below y 0 (1.95 worlds
-- start at 0; Java's y is used unchanged), and the terrain density is a depth stand-in from each column's surface.
return {
  id = "java_caves", update = "caves_cliffs_2", java = "1.18", title = "Java caves (new chunks)",
  default = true,   -- on with the main switch (the user: the main switch enables everything)
  worldgen = {{key = "backport:java_caves", kind = 6, dimension = 0}},
}
