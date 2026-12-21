// Java 26.3 block / item oracle for the Backport parity checks (reflection only: compile with javac 21, run on the Java 25
// runtime with the 26.3 client jar and the launcher libraries on the class path; see run_oracle.sh).
// Output: tab separated lines, one per registered block or item of the real game registries after Bootstrap.bootStrap:
//   B name destroy resistance light friction speed jump needsTool sound igniteOdds burnOdds collision states randomTick lightSet soundVolume soundPitch
//   I name maxStack maxDamage foodNutrition foodSat canAlwaysEat enchantability armor toughness attackDamage knockbackResistance toolSpeed
// Nothing from the jar is stored in the repository: the run writes to a cache directory.
import java.lang.reflect.*;
import java.util.*;

public class BlockRef {
    static Class<?> C(String n) throws Throwable { return Class.forName(n); }
    static Field fld(Class<?> c, String n) throws Throwable {
        for (; c != null; c = c.getSuperclass()) {
            try { Field f = c.getDeclaredField(n); f.setAccessible(true); return f; } catch (NoSuchFieldException e) { }
        }
        throw new NoSuchFieldException(n);
    }
    static Object get(Object o, String n) throws Throwable { return fld(o.getClass(), n).get(o); }
    static Object call(Object o, String m, Object... a) throws Throwable {
        for (Class<?> c = o.getClass(); c != null; c = c.getSuperclass())
            for (Method k : c.getDeclaredMethods()) {
                if (!k.getName().equals(m) || k.getParameterCount() != a.length) continue;
                Class<?>[] p = k.getParameterTypes(); boolean ok = true;
                for (int i = 0; i < a.length; i++) if (a[i] != null && !box(p[i]).isInstance(a[i])) { ok = false; break; }
                if (ok) { k.setAccessible(true); return k.invoke(o, a); }
            }
        for (Class<?> i : o.getClass().getInterfaces())
            for (Method k : i.getMethods()) if (k.getName().equals(m) && k.getParameterCount() == a.length) { k.setAccessible(true); return k.invoke(o, a); }
        throw new NoSuchMethodException(o.getClass() + "." + m);
    }
    static Class<?> box(Class<?> c) {
        if (!c.isPrimitive()) return c;
        if (c == int.class) return Integer.class; if (c == long.class) return Long.class; if (c == float.class) return Float.class;
        if (c == double.class) return Double.class; if (c == boolean.class) return Boolean.class; return c;
    }
    static Object sget(String cls, String f) throws Throwable { Field x = C(cls).getDeclaredField(f); x.setAccessible(true); return x.get(null); }
    static String fmt(Object v) {
        if (v instanceof Float || v instanceof Double) return String.format(Locale.ROOT, "%.4f", ((Number) v).doubleValue());
        return String.valueOf(v);
    }
    public static void main(String[] args) throws Throwable {
        Class.forName("net.minecraft.SharedConstants").getMethod("tryDetectVersion").invoke(null);
        Class.forName("net.minecraft.server.Bootstrap").getMethod("bootStrap").invoke(null);
        Object prov = C("net.minecraft.data.registries.VanillaRegistries").getMethod("createWorldLookup").invoke(null);
        Object inits = sget("net.minecraft.core.registries.BuiltInRegistries", "DATA_COMPONENT_INITIALIZERS");
        for (Object pc : (Iterable<?>) call(inits, "build", prov)) call(pc, "apply");
        Object REG = sget("net.minecraft.core.registries.BuiltInRegistries", "BLOCK");
        Object IREG = sget("net.minecraft.core.registries.BuiltInRegistries", "ITEM");
        Map<Object, String> sounds = new IdentityHashMap<>();
        for (Field f : C("net.minecraft.world.level.block.SoundType").getDeclaredFields())
            if (Modifier.isStatic(f.getModifiers()) && f.getType() == C("net.minecraft.world.level.block.SoundType")) { f.setAccessible(true); sounds.put(f.get(null), f.getName()); }
        Object fire = sget("net.minecraft.world.level.block.Blocks", "FIRE");
        StringBuilder sb = new StringBuilder();
        if (args.length > 0 && args[0].equals("-lightstates")) {   // every state of every block whose states differ in light
            for (Object b : (Iterable<?>) REG) {
                java.util.List<?> all = (java.util.List<?>) call(call(b, "getStateDefinition"), "getPossibleStates");
                java.util.Set<Object> ls = new java.util.HashSet<>();
                for (Object s2 : all) ls.add(call(s2, "getLightEmission"));
                if (ls.size() < 2) continue;
                String name = String.valueOf(call(REG, "getKey", b)).replace("minecraft:", "");
                for (Object s2 : all) { String t = String.valueOf(s2); sb.append("S\t").append(name).append('\t').append(t.substring(t.indexOf('[') + 1, t.length() - 1)).append('\t').append(call(s2, "getLightEmission")).append('\n'); }
            }
            System.out.print(sb);
            return;
        }
        if (args.length > 0 && args[0].equals("-states")) {   // -states name...: every state of the named blocks with its light level
            for (int ai = 1; ai < args.length; ai++) {
                Object b = call(REG, "getValue", C("net.minecraft.resources.Identifier").getMethod("parse", String.class).invoke(null, "minecraft:" + args[ai]));
                for (Object s2 : (java.util.List<?>) call(call(b, "getStateDefinition"), "getPossibleStates"))
                    sb.append("S\t").append(args[ai]).append('\t').append(s2).append('\t').append(call(s2, "getLightEmission")).append('\n');
            }
            System.out.print(sb);
            return;
        }
        for (Object b : (Iterable<?>) REG) {
            String name = String.valueOf(call(REG, "getKey", b)).replace("minecraft:", "");
            Object st = call(b, "defaultBlockState");
            Object light = call(st, "getLightEmission");
            boolean col = true;
            try { col = (Boolean) get(get(b, "properties"), "hasCollision"); } catch (Throwable t) { try { col = (Boolean) get(b, "hasCollision"); } catch (Throwable t2) { } }
            int ign = 0, burn = 0;
            try { ign = (Integer) call(fire, "getIgniteOdds", st); burn = (Integer) call(fire, "getBurnOdds", st); } catch (Throwable t) { }
            Object stateDef = call(b, "getStateDefinition");
            int states = ((java.util.List<?>) call(stateDef, "getPossibleStates")).size();
            TreeSet<Integer> lights = new TreeSet<>();
            for (Object s2 : (java.util.List<?>) call(stateDef, "getPossibleStates")) lights.add((Integer) call(s2, "getLightEmission"));
            Object snd = get(b, "soundType");
            sb.append("B\t").append(name).append('\t').append(fmt(get(st, "destroySpeed"))).append('\t').append(fmt(get(b, "explosionResistance")))
              .append('\t').append(light).append('\t').append(fmt(get(b, "friction"))).append('\t').append(fmt(get(b, "speedFactor")))
              .append('\t').append(fmt(get(b, "jumpFactor"))).append('\t').append(get(st, "requiresCorrectToolForDrops")).append('\t')
              .append(sounds.getOrDefault(snd, "?")).append('\t').append(ign).append('\t').append(burn).append('\t').append(col)
              .append('\t').append(states).append('\t').append(call(b, "isRandomlyTicking", st)).append('\t').append(lights.toString().replaceAll("[\\[\\] ]", "")).append('\t').append(fmt(get(snd, "volume"))).append('\t').append(fmt(get(snd, "pitch"))).append('\n');
        }
        for (Object it : (Iterable<?>) IREG) {
            String name = String.valueOf(call(IREG, "getKey", it)).replace("minecraft:", "");
            Object comps = call(it, "components");
            Object dc = C("net.minecraft.core.component.DataComponents");
            Object stack = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "MAX_STACK_SIZE"));
            Object dmg = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "MAX_DAMAGE"));
            Object food = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "FOOD"));
            Object ench = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "ENCHANTABLE"));
            Object attrs = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "ATTRIBUTE_MODIFIERS"));
            double armor = 0, tough = 0, atk = 0, kb = 0;
            if (attrs != null) {
                for (Object e : (Iterable<?>) call(attrs, "modifiers")) {
                    String an = String.valueOf(call(call(e, "attribute"), "getRegisteredName"));
                    double amt = ((Number) call(call(e, "modifier"), "amount")).doubleValue();
                    if (an.endsWith("armor")) armor += amt; else if (an.endsWith("armor_toughness")) tough += amt;
                    else if (an.endsWith("attack_damage")) atk += amt; else if (an.endsWith("knockback_resistance")) kb += amt;
                }
            }
            double speed = 0;
            Object tool = call(comps, "get", sget("net.minecraft.core.component.DataComponents", "TOOL"));
            if (tool != null) {
                for (Object rule : (Iterable<?>) call(tool, "rules")) {
                    Object sp = call(rule, "speed");
                    if (sp instanceof java.util.Optional && ((java.util.Optional<?>) sp).isPresent()) { double v = ((Number) ((java.util.Optional<?>) sp).get()).doubleValue(); if (v < 100) speed = Math.max(speed, v); }   // a sword's cobweb rule is Float.MAX_VALUE
                }
            }
            try {   // T item effect duration: what a flower gives a suspicious stew (SuspiciousEffectHolder.tryGet)
                Object holder = Class.forName("net.minecraft.world.level.block.SuspiciousEffectHolder").getMethod("tryGet", Class.forName("net.minecraft.world.level.ItemLike")).invoke(null, it);
                if (holder != null) {
                    Object EREG = sget("net.minecraft.core.registries.BuiltInRegistries", "MOB_EFFECT");
                    for (Object en : (Iterable<?>) call(call(holder, "getSuspiciousEffects"), "effects")) {
                        String eff = String.valueOf(call(EREG, "getKey", call(call(en, "effect"), "value"))).replace("minecraft:", "");
                        sb.append("T\t").append(name).append('\t').append(eff).append('\t').append(call(en, "duration")).append('\n');
                    }
                }
            } catch (Throwable t) { }
            sb.append("I\t").append(name).append('\t').append(stack).append('\t').append(dmg == null ? 0 : dmg).append('\t');
            if (food == null) sb.append("0\t0\tfalse");
            else sb.append(call(food, "nutrition")).append('\t').append(fmt(call(food, "saturation"))).append('\t').append(call(food, "canAlwaysEat"));
            sb.append('\t').append(ench == null ? 0 : call(ench, "value")).append('\t').append(fmt(armor)).append('\t').append(fmt(tough)).append('\t').append(fmt(atk)).append('\t').append(fmt(kb)).append('\t').append(fmt(speed)).append('\n');
        }
        System.out.print(sb);
    }
}
