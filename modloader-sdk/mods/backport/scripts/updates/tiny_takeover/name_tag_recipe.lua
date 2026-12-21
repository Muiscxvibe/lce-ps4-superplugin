-- Java 26.1 Tiny Takeover: a name tag from 1 paper and 1 nugget of any metal (#minecraft:metal_nuggets), shaped as in
-- Java 26.3's name_tag.json (read from the jar): ` X` / `# `, the nugget top right and the paper bottom left (not stacked: the first 26.1 snapshot was). Produces the stock name tag. The copper nugget row needs Backport's copper nugget.
return {
  id = "name_tag_recipe", update = "tiny_takeover", java = "26.1", title = "Name tag recipe", default = true,
  recipes = {
    {key = "backport:name_tag_iron", result = "minecraft:name_tag", count = 1, width = 2, height = 2, cells = {false, "minecraft:iron_nugget", "minecraft:paper", false}},
    {key = "backport:name_tag_gold", result = "minecraft:name_tag", count = 1, width = 2, height = 2, cells = {false, "minecraft:gold_nugget", "minecraft:paper", false}},
    {key = "backport:name_tag_copper", result = "minecraft:name_tag", count = 1, width = 2, height = 2,
     cells = {false, "backport:copper_nugget", "minecraft:paper", false}, when = "copper_nugget"},
  },
}
