// Java 26.3 mob oracle (reflection only, see run_oracle.sh): one line per living entity type of the game's own registry:
//   M name category width height fireImmune health speed attackDamage followRange knockbackResistance armor flyingSpeed
// A name default min max: every attribute of the registry.
// attributes are the type's DefaultAttributes supplier (NaN where the type does not define the attribute).
import java.lang.reflect.*;
import java.util.*;

public class MobRef {
    static Object sget(String cls, String f) throws Throwable { Field x = Class.forName(cls).getDeclaredField(f); x.setAccessible(true); return x.get(null); }
    static Object call(Object o, String m, Object... a) throws Throwable {
        for (Class<?> c = o.getClass(); c != null; c = c.getSuperclass())
            for (Method k : c.getDeclaredMethods()) {
                if (!k.getName().equals(m) || k.getParameterCount() != a.length) continue;
                try { k.setAccessible(true); return k.invoke(o, a); } catch (IllegalArgumentException e) { continue; }
            }
        for (Class<?> i : o.getClass().getInterfaces())
            for (Method k : i.getMethods()) if (k.getName().equals(m) && k.getParameterCount() == a.length) { k.setAccessible(true); return k.invoke(o, a); }
        throw new NoSuchMethodException(o.getClass() + "." + m);
    }
    static String f(double v) { return Double.isNaN(v) ? "NaN" : String.format(Locale.ROOT, "%.4f", v); }
    public static void main(String[] args) throws Throwable {
        Class.forName("net.minecraft.SharedConstants").getMethod("tryDetectVersion").invoke(null);
        Class.forName("net.minecraft.server.Bootstrap").getMethod("bootStrap").invoke(null);
        Object REG = sget("net.minecraft.core.registries.BuiltInRegistries", "ENTITY_TYPE");
        Class<?> DA = Class.forName("net.minecraft.world.entity.ai.attributes.DefaultAttributes");
        String A = "net.minecraft.world.entity.ai.attributes.Attributes";
        String[] attrs = {"MAX_HEALTH", "MOVEMENT_SPEED", "ATTACK_DAMAGE", "FOLLOW_RANGE", "KNOCKBACK_RESISTANCE", "ARMOR", "FLYING_SPEED"};
        StringBuilder sb = new StringBuilder();
        for (Object t : (Iterable<?>) REG) {
            String name = String.valueOf(call(REG, "getKey", t)).replace("minecraft:", "");
            if (!(Boolean) DA.getMethod("hasSupplier", Class.forName("net.minecraft.world.entity.EntityType")).invoke(null, t)) continue;
            Object sup = DA.getMethod("getSupplier", Class.forName("net.minecraft.world.entity.EntityType")).invoke(null, t);
            sb.append("M\t").append(name).append('\t').append(call(t, "getCategory")).append('\t').append(f((Float) call(t, "getWidth"))).append('\t')
              .append(f((Float) call(t, "getHeight"))).append('\t').append(call(t, "fireImmune"));
            for (String a : attrs) {
                Object h = sget(A, a);
                double v = Double.NaN;
                try { if ((Boolean) call(sup, "hasAttribute", h)) v = (Double) call(sup, "getBaseValue", h); } catch (Throwable e) { }
                sb.append('\t').append(f(v));
            }
            sb.append('\n');
        }
        // A name default min max: every attribute of the game's registry (BuiltInRegistries.ATTRIBUTE)
        Object AREG = sget("net.minecraft.core.registries.BuiltInRegistries", "ATTRIBUTE");
        for (Object a : (Iterable<?>) AREG) {
            String an = String.valueOf(call(AREG, "getKey", a)).replace("minecraft:", "");
            double def = ((Number) call(a, "getDefaultValue")).doubleValue();
            double lo = Double.NaN, hi = Double.NaN;
            try { lo = ((Number) call(a, "getMinValue")).doubleValue(); hi = ((Number) call(a, "getMaxValue")).doubleValue(); } catch (Throwable t) { }
            sb.append("A\t").append(an).append('\t').append(f(def)).append('\t').append(f(lo)).append('\t').append(f(hi)).append('\n');
        }
        // E name category color: the game's mob effects; P name effect duration amplifier: the potions (several lines for a potion with several effects)
        Object EREG = sget("net.minecraft.core.registries.BuiltInRegistries", "MOB_EFFECT");
        for (Object e : (Iterable<?>) EREG) {
            String en = String.valueOf(call(EREG, "getKey", e)).replace("minecraft:", "");
            sb.append("E\t").append(en).append('\t').append(call(e, "getCategory")).append('\t').append(call(e, "getColor")).append('\n');
        }
        Object PREG = sget("net.minecraft.core.registries.BuiltInRegistries", "POTION");
        for (Object po : (Iterable<?>) PREG) {
            String pn = String.valueOf(call(PREG, "getKey", po)).replace("minecraft:", "");
            for (Object inst : (Iterable<?>) call(po, "getEffects")) {
                Object eh = call(inst, "getEffect");
                String en = String.valueOf(call(EREG, "getKey", call(eh, "value"))).replace("minecraft:", "");
                sb.append("P\t").append(pn).append('\t').append(en).append('\t').append(call(inst, "getDuration")).append('\t').append(call(inst, "getAmplifier")).append('\n');
            }
        }
        System.out.print(sb);
    }
}
