// Java 26.3 camel oracle (see run_oracle.sh): bakes AdultCamelModel's own layer and prints every part, depth first:
//   R <depth> <path> x y z xRot yRot zRot sx sy sz        the baked rest pose (parent-relative, Java pixels / radians)
//   C <path> <cube count> then per cube: minX minY minZ maxX maxY maxZ (parent-relative, pixels)
// Floats are printed as raw int bits so the comparison is exact.
import java.lang.reflect.*;
import java.util.*;

public class CamelRef {
    static String bits(float f) { return Integer.toHexString(Float.floatToRawIntBits(f)); }
    static StringBuilder out = new StringBuilder();
    public static void main(String[] a) throws Throwable {
        String cls = a.length > 0 ? a[0] : "net.minecraft.client.model.animal.camel.CamelModel";
        Class<?> M = Class.forName(cls);
        Class<?> PART = Class.forName("net.minecraft.client.model.geom.ModelPart");
        Object layer = M.getMethod("createBodyLayer").invoke(null);
        Object root = layer.getClass().getMethod("bakeRoot").invoke(layer);
        walk(root, "root", 0, PART);
        System.out.print(out);
    }
    @SuppressWarnings("unchecked")
    static void walk(Object p, String path, int depth, Class<?> PART) throws Throwable {
        out.append("R\t").append(depth).append('\t').append(path);
        for (String f : new String[]{"x", "y", "z", "xRot", "yRot", "zRot", "xScale", "yScale", "zScale"}) out.append('\t').append(bits(PART.getField(f).getFloat(p)));
        out.append('\n');
        Field cf = null;
        for (Field f : PART.getDeclaredFields()) if (f.getType() == List.class && f.getName().equals("cubes")) cf = f;
        if (cf != null) {
            cf.setAccessible(true);
            List<Object> cubes = (List<Object>) cf.get(p);
            for (Object c : cubes) {
                out.append("C\t").append(path);
                for (String f : new String[]{"minX", "minY", "minZ", "maxX", "maxY", "maxZ"}) out.append('\t').append(bits(c.getClass().getField(f).getFloat(c)));
                out.append('\n');
            }
        }
        Field kf = null;
        for (Field f : PART.getDeclaredFields()) if (f.getType() == Map.class && f.getName().equals("children")) kf = f;
        if (kf != null) {
            kf.setAccessible(true);
            Map<String, Object> kids = (Map<String, Object>) kf.get(p);
            for (Map.Entry<String, Object> e : kids.entrySet()) walk(e.getValue(), path + "/" + e.getKey(), depth + 1, PART);
        }
    }
}
