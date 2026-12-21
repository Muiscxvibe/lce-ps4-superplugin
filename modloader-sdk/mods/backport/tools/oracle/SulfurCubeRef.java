// Java 26.3 sulfur cube oracle (see run_oracle.sh): the game's own methods on plain numbers, one line per case. SulfurCube's helpers are private instance methods that read no fields,
// so an uninitialised SulfurCube (Unsafe.allocateInstance, no constructor, no level) runs them. Lines:
//   F friction modifier result            computeModifiedFriction(friction, modifier)           (LivingEntity, private static)
//   H xd zd scale  eye(3) look(3) centre(3) -> x y         applyHorizontalHitAngleScale
//   V scale hp vp  eye look centre height   -> x y         applyVerticalHitAnglePowerTransfer
//   P scale hp vp orig_h orig_v  feet(3) target(3) -> x y   applyVerticalPositionAnglePowerRotation
//   A attribute base n (op amount)*          -> value       AttributeInstance.getValue with real modifiers
//   S fuse -> min max                         PrimedTnt.getRandomShortFuse bounds (nextInt(max(1, fuse / 4)) + fuse / 8)
//   W fuse swell lit                          TntRenderer.getSwellAmount / isLit
// Inputs come from stdin (the same lines without the result), so the Lua port is run on exactly the numbers the game saw.
import java.lang.reflect.*;
import java.util.*;

public class SulfurCubeRef {
    static Object sget(String cls, String f) throws Throwable { Field x = Class.forName(cls).getDeclaredField(f); x.setAccessible(true); return x.get(null); }
    public static void main(String[] args) throws Throwable {
        Class.forName("net.minecraft.SharedConstants").getMethod("tryDetectVersion").invoke(null);
        Class.forName("net.minecraft.server.Bootstrap").getMethod("bootStrap").invoke(null);
        Class<?> cube = Class.forName("net.minecraft.world.entity.monster.cubemob.SulfurCube");
        Field uf = Class.forName("sun.misc.Unsafe").getDeclaredField("theUnsafe"); uf.setAccessible(true);
        Object unsafe = uf.get(null);
        Object o = unsafe.getClass().getMethod("allocateInstance", Class.class).invoke(unsafe, cube);
        Class<?> vec3c = Class.forName("net.minecraft.world.phys.Vec3"), vec2c = Class.forName("net.minecraft.world.phys.Vec2");
        Constructor<?> v3 = vec3c.getConstructor(double.class, double.class, double.class);
        Method m1 = cube.getDeclaredMethod("applyHorizontalHitAngleScale", float.class, vec2c, vec3c, vec3c, vec3c); m1.setAccessible(true);
        Method m2 = cube.getDeclaredMethod("applyVerticalHitAnglePowerTransfer", float.class, float.class, float.class, vec3c, vec3c, vec3c, float.class); m2.setAccessible(true);
        Method m3 = cube.getDeclaredMethod("applyVerticalPositionAnglePowerRotation", float.class, float.class, float.class, float.class, float.class, vec3c, vec3c); m3.setAccessible(true);
        Constructor<?> v2 = vec2c.getConstructor(float.class, float.class);
        Field fx = vec2c.getField("x"), fy = vec2c.getField("y");
        Class<?> le = Class.forName("net.minecraft.world.entity.LivingEntity");
        Method cmf = le.getDeclaredMethod("computeModifiedFriction", float.class, float.class); cmf.setAccessible(true);
        Class<?> tnt = Class.forName("net.minecraft.client.renderer.entity.TntRenderer");
        Method swell = tnt.getMethod("getSwellAmount", float.class), lit = tnt.getMethod("isLit", float.class);
        Class<?> attrC = Class.forName("net.minecraft.world.entity.ai.attributes.Attributes");
        Class<?> aiC = Class.forName("net.minecraft.world.entity.ai.attributes.AttributeInstance"), amC = Class.forName("net.minecraft.world.entity.ai.attributes.AttributeModifier");
        Class<?> opC = Class.forName("net.minecraft.world.entity.ai.attributes.AttributeModifier$Operation");
        Class<?> idC = Class.forName("net.minecraft.resources.Identifier");
        Scanner in = new Scanner(System.in);
        StringBuilder sb = new StringBuilder();
        while (in.hasNextLine()) {
            String line = in.nextLine().trim();
            if (line.isEmpty()) continue;
            String[] t = line.split("\\s+");
            double[] d = new double[t.length];
            for (int i = 1; i < t.length; i++) { try { d[i] = Double.parseDouble(t[i]); } catch (Exception e) { d[i] = 0; } }
            switch (t[0]) {
                case "F" -> sb.append(String.format(Locale.ROOT, "F %s %s %.9f\n", t[1], t[2], (Float) cmf.invoke(null, (float) d[1], (float) d[2])));
                case "H" -> {
                    Object r = m1.invoke(o, (float) d[3], v2.newInstance((float) d[1], (float) d[2]), v3.newInstance(d[4], d[5], d[6]), v3.newInstance(d[7], d[8], d[9]), v3.newInstance(d[10], d[11], d[12]));
                    sb.append(String.format(Locale.ROOT, "H %s %.9f %.9f\n", line.substring(2), (Float) fx.get(r), (Float) fy.get(r)));
                }
                case "V" -> {
                    Object r = m2.invoke(o, (float) d[1], (float) d[2], (float) d[3], v3.newInstance(d[4], d[5], d[6]), v3.newInstance(d[7], d[8], d[9]), v3.newInstance(d[10], d[11], d[12]), (float) d[13]);
                    sb.append(String.format(Locale.ROOT, "V %s %.9f %.9f\n", line.substring(2), (Float) fx.get(r), (Float) fy.get(r)));
                }
                case "P" -> {
                    Object r = m3.invoke(o, (float) d[1], (float) d[2], (float) d[3], (float) d[4], (float) d[5], v3.newInstance(d[6], d[7], d[8]), v3.newInstance(d[9], d[10], d[11]));
                    sb.append(String.format(Locale.ROOT, "P %s %.9f %.9f\n", line.substring(2), (Float) fx.get(r), (Float) fy.get(r)));
                }
                case "W" -> sb.append(String.format(Locale.ROOT, "W %s %.9f %s\n", t[1], (Float) swell.invoke(null, (float) d[1]), lit.invoke(null, (float) d[1])));
                case "S" -> { int fuse = (int) d[1]; sb.append(String.format(Locale.ROOT, "S %d %d %d\n", fuse, fuse / 8, Math.max(1, fuse / 4) - 1 + fuse / 8)); }
                case "A" -> {
                    // A attribute base n (op amount)*: op 0 add_value, 1 add_multiplied_base, 2 add_multiplied_total
                    Object holder = sget("net.minecraft.world.entity.ai.attributes.Attributes", t[1].toUpperCase(Locale.ROOT));
                    Object inst = null;
                    for (Constructor<?> c : aiC.getDeclaredConstructors()) { Class<?>[] p = c.getParameterTypes(); if (p.length == 2 && p[1] == java.util.function.Consumer.class) { c.setAccessible(true); inst = c.newInstance(holder, (java.util.function.Consumer<Object>) x -> {}); } }
                    int n = (int) d[3];
                    Object[] ops = opC.getEnumConstants();
                    for (int i = 0; i < n; i++) {
                        Object id = idC.getMethod("withDefaultNamespace", String.class).invoke(null, "m" + i);
                        Object mod = amC.getConstructor(idC, double.class, opC).newInstance(id, d[5 + 2 * i], ops[(int) d[4 + 2 * i]]);
                        aiC.getMethod("addTransientModifier", amC).invoke(inst, mod);
                    }
                    sb.append(String.format(Locale.ROOT, "A %s %.9f\n", line.substring(2), (Double) aiC.getMethod("getValue").invoke(inst)));
                }
                default -> {}
            }
        }
        System.out.print(sb);
    }
}
