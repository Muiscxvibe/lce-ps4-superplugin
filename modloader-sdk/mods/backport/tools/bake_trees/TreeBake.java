// Bakes samples of Java 26.3's own sapling trees: TreeBake <grower> <samples> [seed0]  -> lines "S <sample>" then "B x y z <blockstate>"
import java.lang.reflect.*;
import java.util.*;
import java.util.function.Predicate;

public class TreeBake {
    static Object get(Class<?> c, String field) throws Throwable { Field f = c.getDeclaredField(field); f.setAccessible(true); return f.get(null); }
    static Object call(Object o, String name, Object... a) throws Throwable {
        Class<?> c = o instanceof Class<?> k ? k : o.getClass();
        Object target = o instanceof Class<?> ? null : o;
        for (Class<?> k = c; k != null; k = k.getSuperclass())
            for (Method m : k.getDeclaredMethods())
                if (m.getName().equals(name) && m.getParameterCount() == a.length) {
                    boolean ok = true;
                    Class<?>[] p = m.getParameterTypes();
                    for (int i = 0; i < p.length; i++) {
                        if (a[i] == null) continue;
                        Class<?> t = p[i];
                        if (t.isPrimitive()) {
                            if (t == int.class && !(a[i] instanceof Integer)) ok = false;
                            if (t == boolean.class && !(a[i] instanceof Boolean)) ok = false;
                            if (t == long.class && !(a[i] instanceof Long)) ok = false;
                        } else if (!t.isInstance(a[i])) ok = false;
                    }
                    if (ok) { m.setAccessible(true); return m.invoke(target, a); }
                }
        for (Class<?> i : allIfaces(c)) for (Method m : i.getMethods()) if (m.getName().equals(name) && m.getParameterCount() == a.length) {
            boolean ok = true; Class<?>[] p = m.getParameterTypes();
            for (int q = 0; q < p.length; q++) { if (a[q] == null) continue; if (p[q].isPrimitive()) continue; if (!p[q].isInstance(a[q])) ok = false; }
            if (ok) { m.setAccessible(true); return m.invoke(target, a); } }
        throw new NoSuchMethodException(c + "." + name);
    }
    static Set<Class<?>> allIfaces(Class<?> c) {
        Set<Class<?>> s = new LinkedHashSet<>();
        for (Class<?> k = c; k != null; k = k.getSuperclass()) for (Class<?> i : k.getInterfaces()) { s.add(i); s.addAll(allIfaces(i)); }
        return s;
    }

    static Map<Long, Object> world = new HashMap<>();
    static Map<Long, Object> placed = new LinkedHashMap<>();
    static Object AIR, DIRT;
    static int ox, oz;
    static long key(Object pos) throws Throwable {
        int x = (Integer) call(pos, "getX"), y = (Integer) call(pos, "getY"), z = (Integer) call(pos, "getZ");
        return ((long) (x + 1024) << 40) | ((long) (y + 1024) << 20) | (long) (z + 1024);
    }
    static Object stateAt(Object pos) throws Throwable {
        long k = key(pos);
        Object s = world.get(k);
        if (s != null) return s;
        int y = (Integer) call(pos, "getY");
        return y < 0 ? DIRT : AIR;
    }

    public static void main(String[] args) throws Throwable {
        String growerName = args[0];
        int samples = Integer.parseInt(args[1]);
        long seed0 = args.length > 2 ? Long.parseLong(args[2]) : 1000;
        Class.forName("net.minecraft.SharedConstants").getMethod("tryDetectVersion").invoke(null);
        Class.forName("net.minecraft.server.Bootstrap").getMethod("bootStrap").invoke(null);
        Class<?> blocks = Class.forName("net.minecraft.world.level.block.Blocks");
        AIR = call(get(blocks, "AIR"), "defaultBlockState");
        DIRT = call(get(blocks, "DIRT"), "defaultBlockState");
        Object provider = call(Class.forName("net.minecraft.data.registries.VanillaRegistries"), "createWorldLookup");
        Class<?> regs = Class.forName("net.minecraft.core.registries.Registries");
        Object cfReg = call(provider, "lookupOrThrow", get(regs, "FEATURE"));
        Class<?> tg = Class.forName("net.minecraft.world.level.block.grower.TreeGrower");
        Object grower = get(tg, growerName);
        boolean mega = args.length > 3 && args[3].equals("mega");
        Class<?> wgl = Class.forName("net.minecraft.world.level.WorldGenLevel");
        Class<?> rsClass = Class.forName("net.minecraft.util.RandomSource");
        Class<?> posClass = Class.forName("net.minecraft.core.BlockPos");
        Object level = Proxy.newProxyInstance(wgl.getClassLoader(), new Class<?>[]{wgl}, (proxy, m, a) -> {
            String n = m.getName();
            switch (n) {
                case "getBlockState": return stateAt(a[0]);
                case "isStateAtPosition": return ((Predicate<Object>) a[1]).test(stateAt(a[0]));
                case "setBlock": {
                    long k = key(a[0]);
                    world.put(k, a[1]);
                    placed.put(k, a[1]);
                    return true;
                }
                case "getMinY": case "getMinBuildHeight": return -64;
                case "getMaxY": return 319;
                case "getMaxBuildHeight": return 320;
                case "getHeight": return 384;
                case "getSeaLevel": return 63;
                case "getFluidState": return call(stateAt(a[0]), "getFluidState");
                case "ensureCanWrite": case "hasChunkAt": case "isLoaded": case "hasChunksAt": case "isInWorldBounds": return true;
                case "getBlockEntity": case "scheduleTick": case "createTick": case "levelEvent": case "gameEvent": case "blockUpdated": case "updateNeighborsAt": case "neighborShapeChanged": case "setBlockEntity": return null;
                case "getGameTime": return 0L;
                case "hashCode": return System.identityHashCode(proxy);
                case "equals": return proxy == a[0];
                case "toString": return "FakeLevel";
            }
            if (m.isDefault()) return InvocationHandler.invokeDefault(proxy, m, a);
            Class<?> r = m.getReturnType();
            if (r == boolean.class) return false;
            if (r == int.class) return 0;
            if (r == long.class) return 0L;
            if (r == float.class) return 0f;
            if (r == double.class) return 0d;
            return null;
        });
        for (int i = 0; i < samples; i++) {
            world.clear(); placed.clear();
            Object random = call(rsClass, "create", seed0 + i);
            Object key = mega ? call(grower, "getConfiguredMegaFeature", random) : call(grower, "getConfiguredFeature", random, false);
            if (key instanceof Optional<?> o) key = o.get();
            Object holder = call(cfReg, "getOrThrow", key);
            Object cf = call(holder, "value");
            Object origin = posClass.getConstructor(int.class, int.class, int.class).newInstance(0, 0, 0);
            Method place = null;
            for (Method m : cf.getClass().getMethods()) if (m.getName().equals("place") && m.getParameterCount() == 4) place = m;
            place.setAccessible(true);
            Object ok = place.invoke(cf, level, null, random, origin);
            System.out.println("S " + i + " " + key + " " + ok);
            for (Map.Entry<Long, Object> e : placed.entrySet()) {
                long k = e.getKey();
                int x = (int) ((k >> 40) & 0xfffff) - 1024, y = (int) ((k >> 20) & 0xfffff) - 1024, z = (int) (k & 0xfffff) - 1024;
                System.out.println("B " + x + " " + y + " " + z + " " + e.getValue());
            }
        }
    }
}
