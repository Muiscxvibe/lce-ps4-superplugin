# Backport checklist the user pasted on 2026-11-29 (blank lines collapsed)

1. New redstone blocks and components

Honey block (1.15)

Sticky piston interactions, entity dragging, sliding, fall damage reduction and separation from slime blocks.

Target block (1.16)

Projectile detection, analogue signal strength and redstone dust redirection.

Lightning rod (1.17)

Lightning detection, attraction and redstone output.

Sculk sensor (1.19)

Wireless redstone, vibration detection, wool occlusion, signal strength and activation cooldowns.

Calibrated sculk sensor (1.20)

Frequency filtering, extended detection range and different activation timings.

Chiseled bookshelf (1.20)

Six individual storage slots, comparator output and automated book insertion and extraction.

Amethyst block resonance (1.20)

Relaying vibrations between sculk sensors for long-distance wireless redstone.

Decorated pot (1.20.3)

Item storage, comparator readings, hopper interactions and projectile destruction.

Additional component    Version    Functionality to backport
Crafter    1.21    Automated crafting, inventory, disabled slots, comparator output
Copper bulb    1.21    Toggleable redstone-powered light and memory cell
Copper door    1.21    Redstone activation and oxidation
Copper trapdoor    1.21    Redstone activation and oxidation
Copper grate    1.21    Non-conductive, waterloggable block
Creaking heart    1.21.4    Distance-based comparator output
Dried ghast    1.21.6    Waterlogged state transitions and piston movement
Copper chest    1.21.9    Automated item storage and sorting
Copper golem statue    1.21.9    Four comparator-readable poses
Shelf    1.21.9    Redstone-powered hotbar swapping
Oxidized lightning rods    1.21.9    Oxidation and waxing variants
Potent sulfur    26.2    Geysers, entity movement and sculk vibrations
Wool stairs and slabs    26.3    Vibration dampening

Minecraft+5
2. Redstone engine changes
These are just as important as adding the new blocks. LCE already implements many of these mechanics, but they need testing and patching wherever they differ from modern Java.
Redstone dust
- [ ] Modern redstone cross and dot modes
- [ ] Manually toggling between cross and dot
- [ ] Directional power transmission
- [ ] Upward redstone connections
- [ ] Downward redstone connections
- [ ] Target block wire redirection
- [ ] Strong powering
- [ ] Weak powering
- [ ] Signal attenuation
- [ ] Transparent block interactions
- [ ] Conductive block interactions
- [ ] Block update propagation
- [ ] Directional update order
- [ ] Neighbor update priorities
- [ ] Chunk boundary interactions
- [ ] Redstone wire rendering
Java 1.16 substantially changed the way redstone dust connects to and powers surrounding blocks. 
Minecraft Wiki+1

Pistons and sticky pistons
- [ ] Java-compatible piston timings
- [ ] Extension and retraction priorities
- [ ] Quasi-connectivity parity
- [ ] Block update detection
- [ ] Zero-tick piston behavior
- [ ] Short-pulse block dropping
- [ ] Block push limits
- [ ] Slime block adhesion
- [ ] Honey block adhesion
- [ ] Honey and slime separation
- [ ] Entity pushing
- [ ] Entity dragging
- [ ] Piston collision boxes
- [ ] Immovable block rules
- [ ] Movable block entity rules
- [ ] Block destruction rules
- [ ] Waterlogged block movement
- [ ] Moving block entity serialization
- [ ] Simultaneous piston activation
- [ ] Flying machine compatibility
- [ ] Piston sound and particle changes
LCE allows pistons to move some containers that Java cannot. I'd preserve that functionality as an optional Legacy compatibility setting. 
Minecraft Wiki+1

Observers
- [ ] Block-state change detection
- [ ] Pulse duration
- [ ] Update scheduling
- [ ] Piston movement interactions
- [ ] Fluid update detection
- [ ] Crop growth detection
- [ ] Copper oxidation detection
- [ ] New plant growth detection
- [ ] New block-state detection
- [ ] Sculk sensor interactions
- [ ] Observer clock consistency
Repeaters and comparators
- [ ] Tick scheduling
- [ ] Repeater locking
- [ ] Repeater priority
- [ ] Comparator update delays
- [ ] Subtraction mode
- [ ] Comparison mode
- [ ] Analog signal accuracy
- [ ] Container fullness calculations
- [ ] Reading containers through solid blocks
- [ ] Side-input handling
- [ ] Simultaneous signal changes
Other existing components
- [ ] Redstone torch burnout
- [ ] Redstone torch update timing
- [ ] Redstone torch texture changes
- [ ] Pressure plate entity detection
- [ ] Weighted pressure plate calculations
- [ ] Tripwire and tripwire hook behavior
- [ ] Button activation durations
- [ ] Projectile-activated buttons
- [ ] Daylight detector calculations
- [ ] Trapped chest signal output
- [ ] Redstone lamp timing
- [ ] Door and trapdoor state synchronization
- [ ] Redstone-powered bells
- [ ] TNT ignition and explosion interactions
- [ ] Note block instrument detection
- [ ] Note block activation updates
3. Comparator functionality
Every new comparator-readable block needs to be integrated with the existing comparator system.
Block    Output
Bee nest    Honey level
Beehive    Honey level
Lava cauldron    Fill state
Powder snow cauldron    Fill level
Respawn anchor    Charge level
Sculk sensor    Detected vibration frequency
Calibrated sculk sensor    Filtered vibration frequency
Chiseled bookshelf    Last interacted slot
Decorated pot    Item fullness
Crafter    Occupied and disabled slots
Copper bulb    On/off state
Copper chest    Inventory fullness
Copper golem statue    Current pose
Creaking heart    Distance to linked creaking
Jukebox    Updated music disc values

Minecraft Wiki+2
4. Dispenser and dropper functionality
- [ ] Harvest honeycombs using shears
- [ ] Collect honey bottles
- [ ] Collect water bottles
- [ ] Equip saddles onto supported mobs
- [ ] Equip horse armour
- [ ] Equip llama carpets
- [ ] Equip chests onto compatible animals
- [ ] Shear mooshrooms
- [ ] Shear snow golems
- [ ] Place powder snow
- [ ] Collect powder snow
- [ ] Wax copper blocks
- [ ] Convert dirt into mud using water bottles
- [ ] Deploy chest boats
- [ ] Equip camel saddles
- [ ] Insert discs into jukeboxes
- [ ] Insert items into decorated pots
- [ ] Brush armadillos
- [ ] Launch wind charges
- [ ] Modern projectile knockback
- [ ] Equip nautilus armour
- [ ] Equip nautilus saddles
- [ ] Spawn sulfur cubes from buckets
- [ ] Insert blocks into sulfur cubes
- [ ] Remove sulfur cube blocks using shears
- [ ] Updated bone meal interactions
- [ ] Updated spawn egg behavior
- [ ] Modern projectile velocity and randomness

Minecraft Wiki+3
5. Hoppers and item transportation
- [ ] Modern hopper transfer timing
- [ ] Hopper cooldown synchronization
- [ ] Hopper locking
- [ ] Hopper insertion rules
- [ ] Hopper extraction rules
- [ ] Hopper minecart behavior
- [ ] Item entity collection
- [ ] Optimized item searches
- [ ] Full block detection above hoppers
- [ ] Chiseled bookshelf interaction
- [ ] Jukebox interaction
- [ ] Decorated pot interaction
- [ ] Crafter interaction
- [ ] Disabled crafter slot handling
- [ ] Copper chest interaction
- [ ] Modern inventory stacking rules
- [ ] Item component and NBT comparisons
- [ ] Non-stackable item sorting compatibility
Java 1.20.5 introduced hopper performance improvements that would be particularly useful on PS4. 
Minecraft Wiki+1

6. Wireless redstone system
The sculk system requires an entirely new game-event infrastructure in LCE.
Game events must propagate into sensors before being converted into conventional redstone signals.
- [ ] Game event registry
- [ ] Vibration frequencies 1–15
- [ ] Vibration propagation speed
- [ ] Distance-based signal strength
- [ ] Vibration event priorities
- [ ] Wool vibration blocking
- [ ] Sneaking behavior
- [ ] Sculk sensor cooldown
- [ ] Sculk sensor activation phase
- [ ] Calibrated sensor filtering
- [ ] Amethyst resonance
- [ ] Vibration chaining
- [ ] Waterlogged sensor behavior
- [ ] Sculk shrieker interactions
- [ ] Warden vibration detection
- [ ] Sculk catalyst spreading
- [ ] Cross-chunk vibration propagation
- [ ] Entity movement events
- [ ] Block placement and destruction events
- [ ] Projectile events
- [ ] Inventory interaction events
- [ ] Fluid events
- [ ] Explosion events
- [ ] Geyser eruption events
- [ ] Entity bouncing events
7. New mobs affecting automation
Mob    Version    Technical purpose
Bee    1.15    Honey farms
Piglin    1.16    Automatic bartering
Hoglin    1.16    Food and leather farms
Strider    1.16    Lava transportation
Zoglin    1.16    Mob interactions
Goat    1.17    Ramming and horn farms
Axolotl    1.17    Aquatic mob interactions
Glow squid    1.17    Glow ink farms
Allay    1.19    Automatic item collection and sorting
Frog    1.19    Froglight farms
Tadpole    1.19    Frog breeding systems
Warden    1.19    Vibration detection
Sniffer    1.20    Automated plant collection
Camel    1.20    Entity transportation
Armadillo    1.20.5    Scute farms
Breeze    1.21    Wind-powered activation
Bogged    1.21    Mob farms
Creaking    1.21.4    Player gaze detection and resin farming
Happy ghast    1.21.6    Entity transportation
Copper golem    1.21.9    Automatic item sorting
Nautilus    1.21.11    Aquatic transportation
Zombie nautilus    1.21.11    Aquatic entity interactions
Camel husk    1.21.11    Mob farming
Parched    1.21.11    Mob farming
Sulfur cube    26.2    Physical machinery and redstone-triggered TNT interactions

8. Farming mechanics and resources
These should be backported if you want modern Java farm tutorials to work.

1.15: Buzzy Bees
- Bee pollination and crop growth
- Honey harvesting
- Honeycomb harvesting
- Bee breeding
- Bee nests and beehives
- Honey bottles and honeycomb blocks
1.16: Nether Update
- Basalt generators
- Soul soil
- Soul fire
- Blue ice generator interactions
- Crimson and warped fungi
- Nylium spreading
- Nether vegetation growth
- Piglin bartering
- Hoglin breeding
- Updated gold farms
- Respawn anchors
- Crying obsidian
- Ancient debris and netherite
- Modern Nether mob spawning
- Zero-tick plant growth exploit fixes
1.17: Caves & Cliffs
- Copper ore and raw copper
- Copper oxidation
- Copper waxing
- Amethyst growth
- Budding amethyst
- Pointed dripstone growth
- Renewable lava
- Renewable clay dependencies
- Moss spreading
- Automatic moss farms
- Azalea growth
- Big dripleaf pressure detection and redstone locking
- Powder snow accumulation
- Glow berry growth
- Waterlogged rails
1.18: Caves & Cliffs Part II
- Modern hostile mob spawning light requirements
- Per-player mob caps
- Simulation distance
- Expanded world height
- Negative Y coordinates
- Updated ore distribution
- Updated biome-dependent spawning
1.19: The Wild Update
- Mangrove propagule growth
- Mangrove tree farms
- Renewable mud
- Renewable clay
- Froglight production
- Frog breeding
- Sculk spreading
- Renewable sculk experience farms
- Allay duplication
- Waterlogged leaves
- Chest boats
1.20: Trails & Tales
- Bamboo wood processing
- Cherry tree farms
- Pitcher plant growth
- Torchflower growth
- Sniffer seed production
- Updated villager mechanics
- Updated vibration frequencies
- Updated jukebox automation
1.21: Tricky Trials
- Automated crafting
- Wind charge interactions
- Trial spawners
- Ominous trial spawners
- Breeze farms
- New copper processing
- Updated raid mechanics and raid farm compatibility
1.21.4 through 26.3
- Pale oak tree farms
- Resin production
- Creaking mechanics
- Eyeblossom state changes
- Leaf litter production
- Wildflower production
- Bush and firefly bush growth
- Dried ghast hydration
- Copper golem sorting
- Sulfur cube breeding, growth and block absorption
- Sulfur spike growth
- Sulfur geysers
- Poplar tree farms
- Red shrub propagation
- Shelf mushroom growth
9. All new wooden redstone variants
Each new wood type should have the relevant components, crafting recipes and block properties.
Wood type    Added
Crimson    1.16
Warped    1.16
Mangrove    1.19
Bamboo    1.20
Cherry    1.20
Pale oak    1.21.4
Poplar    26.3

For each wood type, implement buttons, pressure plates, doors, trapdoors, fence gates, slabs, stairs and shelves. Also account for differences in flammability, waterlogging and block conductivity.
10. Copper infrastructure
Copper needs its own shared system because multiple modern redstone components depend on it.
- [ ] Copper ore
- [ ] Deepslate copper ore
- [ ] Raw copper
- [ ] Raw copper blocks
- [ ] Copper ingots
- [ ] Copper nuggets
- [ ] Copper blocks
- [ ] Cut copper
- [ ] Cut copper stairs
- [ ] Cut copper slabs
- [ ] Chiseled copper
- [ ] Copper grates
- [ ] Copper bulbs
- [ ] Copper doors
- [ ] Copper trapdoors
- [ ] Copper chests
- [ ] Copper golems
- [ ] Copper golem statues
- [ ] Lightning rods
- [ ] All applicable oxidation stages
- [ ] All applicable waxed variants
- [ ] Random oxidation ticking
- [ ] Neighbor-dependent oxidation
- [ ] Axe scraping
- [ ] Honeycomb waxing
- [ ] Lightning deoxidation
- [ ] Observer interactions
- [ ] Oxidation-dependent light emission
- [ ] Oxidation-dependent trumpet note block sounds
11. Chunk loading and game ticking
This will probably be one of the hardest parts to reproduce on PS4.
- [ ] Java-compatible 20 TPS simulation
- [ ] Scheduled block ticks
- [ ] Scheduled fluid ticks
- [ ] Random ticking
- [ ] Block entity ticking
- [ ] Entity ticking
- [ ] Tick priorities
- [ ] Simulation distance
- [ ] Chunk ticket system
- [ ] Portal-based chunk loading
- [ ] End portal chunk loading
- [ ] Ender pearl chunk loading
- [ ] Ender pearl stasis chambers
- [ ] Forced chunk loading
- [ ] Cross-dimensional entity transportation
- [ ] Cross-dimensional portal cooldowns
- [ ] Active dimension tracking
- [ ] Saving pending block updates
- [ ] Restoring pending block updates
- [ ] Multiplayer ticking consistency
- [ ] Split-screen ticking consistency
Important: Modern Java removed permanent spawn chunks in 1.21.9. Ender pearls, portals and forced chunk loading now provide alternative ways of keeping chunks active. 
Minecraft+1

12. Technical exploits and compatibility
Some machines depend on unintended Minecraft behavior. These should be individually tested against your target Java version, rather than blindly implemented.
Mechanic    Compatibility requirement
TNT duplication    Test current Java behavior
Carpet duplication    Test current Java behavior
Rail duplication    Test current Java behavior
String duplication    Version-specific behavior
Sand duplication    Gravity block and portal behavior
Concrete powder duplication    Gravity block and portal behavior
Bedrock breaking    Version-specific behavior
Update suppression    Block update engine behavior
Update skipping    Neighbor update processing
Zero-tick machinery    Piston and scheduled tick behavior
Directional machinery    Direction-dependent update order
Locational machinery    Position-dependent update behavior
Portal slicing    Portal and block update behavior

I'd make exploit compatibility configurable rather than enforcing it for every LCE world.
13. Experimental Java features
These should be optional because they are not standard vanilla behavior.

Redstone experiments:
- Reduced unnecessary neighbor updates
- Optimized redstone wire calculations
- Updating connected signal strengths before notifying neighbors
- Directional update ordering
- Left-first update preference
Minecart experiments:
- Adjustable maximum minecart speed
- Updated movement physics
- Improved track transitions
- Updated derailment behavior
- Updated minecart collision behavior
Mojang introduced these experiments in Java 1.21.2. 
Minecraft Wiki+1

14. PS4 LCE engine modifications
Beyond the gameplay features, your C++ mod will need infrastructure for registering and storing them.
System    Difficulty
Expanded block registry    Very high
Expanded item registry    Very high
New block states and metadata    Very high
Custom block entities    High
New entity registration    High
Save format extensions    Very high
Chunk serialization    Very high
Network packet extensions    Very high
Crafting recipe registration    Medium
Loot table support    Medium
Block tags and material properties    Medium
Custom inventory GUIs    High
Texture atlas expansion    High
Block model rendering    High
Sound registration    Medium
Particle registration    Medium
Collision shape registration    High
Game event system    Very high
World generation extensions    Very high
Backward-compatible world saves    Very high

These difficulties are my engineering estimates, not measurements from your existing mod loader.
15. Performance optimizations
Given the PS4 hardware, I would also implement the following:
- Event-driven redstone processing
- Deduplicated neighbor updates
- Optimized hopper inventory searches
- Cached block-state properties
- Spatial indexing for sculk vibrations
- Efficient scheduled tick queues
- Reduced block entity allocations
- Dirty-state caching
- Incremental chunk saving
- Efficient block-state compression
- Object pooling
- Reduced unnecessary entity ticking
- Redstone profiling tools
- Per-chunk performance statistics
Optimizations must not change observable redstone timing or update order unless enabled through a separate setting.
16. Recommended development order
1

Phase 1Engine infrastructure

Block registries, block states, items and save compatibility

2

Phase 2Java redstone parity

Dust, pistons, observers, comparators and tick scheduling

3

Phase 3Essential new components

Honey blocks, target blocks, copper bulbs and crafters

4

Phase 4Advanced automation

Hoppers, dispensers, bookshelves, pots and jukeboxes

5

Phase 5Wireless redstone

Game events, sculk sensors and amethyst resonance

6

Phase 6Technical entities

Bees, allays, copper golems, breezes and sulfur cubes

7

Phase 7World mechanics

Chunk loading, portals, spawning and farming

8

Phase 8Testing and optimization

Java parity, PS4 performance, multiplayer and save integrity

The most important thing is to achieve behavioral parity, not just feature parity.
