// Java 26.3 spear oracle (see run_oracle.sh): for each of the seven spears prints the numbers the game itself holds in the item's default components:
//   S name maxDamage enchantability attackDamage attackSpeed | K contact delay dismount(maxTicks,minSpeed,minRel) knockback(...) damage(...) forward damageMultiplier
//   | P attack range (minReach maxReach minCreativeReach maxCreativeReach hitboxMargin mobFactor) | W swing duration ticks | U use effects (canSprint, interactVibrations, speedMultiplier)
// Reflection only (record accessors); nothing from the jar is stored in the repository.
import java.lang.reflect.*;
import java.util.*;

public class SpearRef {
    static Class<?> C(String n) throws Throwable { return Class.forName(n); }
    static Object sget(String cls, String f) throws Throwable { Field x = C(cls).getDeclaredField(f); x.setAccessible(true); return x.get(null); }
    static Object acc(Object o, String m) throws Throwable { Method k = o.getClass().getMethod(m); k.setAccessible(true); return k.invoke(o); }
    static String num(Object v) {
        if (v instanceof Float || v instanceof Double) return String.format(Locale.ROOT, "%.4f", ((Number) v).doubleValue());
        return String.valueOf(v);
    }
    static String cond(Object opt) throws Throwable {
        Optional<?> o = (Optional<?>) opt;
        if (o.isEmpty()) return "-";
        Object c = o.get();
        return acc(c, "maxDurationTicks") + "," + num(acc(c, "minSpeed")) + "," + num(acc(c, "minRelativeSpeed"));
    }
    static Object comp(Object stack, String name) throws Throwable {
        Object t = sget("net.minecraft.core.component.DataComponents", name);
        for (Method m : stack.getClass().getMethods()) if (m.getName().equals("get") && m.getParameterCount() == 1 && m.getParameterTypes()[0].getName().endsWith("DataComponentGetter") == false && m.getParameterTypes()[0].getName().endsWith("DataComponentType")) return m.invoke(stack, t);
        throw new NoSuchMethodException("get");
    }
    public static void main(String[] args) throws Throwable {
        C("net.minecraft.SharedConstants").getMethod("tryDetectVersion").invoke(null);
        C("net.minecraft.server.Bootstrap").getMethod("bootStrap").invoke(null);
        Object prov = C("net.minecraft.data.registries.VanillaRegistries").getMethod("createWorldLookup").invoke(null);
        Object inits = sget("net.minecraft.core.registries.BuiltInRegistries", "DATA_COMPONENT_INITIALIZERS");
        Method build = null;
        for (Method k : inits.getClass().getDeclaredMethods()) if (k.getName().equals("build") && k.getParameterCount() == 1) build = k;
        build.setAccessible(true);
        for (Object pc : (Iterable<?>) build.invoke(inits, prov)) { Method ap = null; for (Method k : pc.getClass().getDeclaredMethods()) if (k.getName().equals("apply") && k.getParameterCount() == 0) ap = k; ap.setAccessible(true); ap.invoke(pc); }
        StringBuilder sb = new StringBuilder();
        for (String m : new String[]{"WOODEN", "STONE", "COPPER", "IRON", "GOLDEN", "DIAMOND", "NETHERITE"}) {
            Object item = sget("net.minecraft.world.item.Items", m + "_SPEAR");
            Object stack = C("net.minecraft.world.item.ItemStack").getConstructor(C("net.minecraft.world.level.ItemLike")).newInstance(item);
            Object kin = comp(stack, "KINETIC_WEAPON"), rng = comp(stack, "ATTACK_RANGE"), sw = comp(stack, "ATTACK_ANIMATION"), ue = comp(stack, "USE_EFFECTS");
            sb.append("K\t").append(m.toLowerCase()).append("_spear\t").append(comp(stack, "MAX_DAMAGE")).append('\t').append(comp(stack, "ENCHANTABLE") == null ? "-" : acc(comp(stack, "ENCHANTABLE"), "value"))
              .append('\t').append(acc(kin, "contactCooldownTicks")).append('\t').append(acc(kin, "delayTicks")).append('\t').append(cond(acc(kin, "dismountConditions")))
              .append('\t').append(cond(acc(kin, "knockbackConditions"))).append('\t').append(cond(acc(kin, "damageConditions")))
              .append('\t').append(num(acc(kin, "forwardMovement"))).append('\t').append(num(acc(kin, "damageMultiplier"))).append('\t').append(kin.getClass().getMethod("computeDamageUseDuration").invoke(kin));
            sb.append("\tP");
            for (String f : new String[]{"minReach", "maxReach", "minCreativeReach", "maxCreativeReach", "hitboxMargin", "mobFactor"}) sb.append('\t').append(num(acc(rng, f)));
            sb.append("\tW\t").append(acc(sw, "duration")).append('\t').append(acc(sw, "type"));
            sb.append("\tU\t").append(acc(ue, "canSprint")).append('\t').append(acc(ue, "interactVibrations")).append('\t').append(num(acc(ue, "speedMultiplier"))).append('\n');
        }
        System.out.print(sb);
    }
}
