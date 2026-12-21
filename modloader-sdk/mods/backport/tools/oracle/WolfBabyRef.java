// Java 26.3 baby wolf oracle (see run_oracle.sh): bakes BabyWolfModel's own layer and runs its own setupAnim for fixed states, one line per part:
//   R <scenario> <part> x y z xRot yRot zRot   the rest pose after baking (before setupAnim)
//   P <scenario> <part> x y z xRot yRot zRot   the pose after setupAnim
//   I <scenario> walkPos walkSpeed xRot yRot tailAngle angry sitting ageScale bodyRoll(-0.16) bodyRoll(0) bodyRoll(-0.2) headRoll
// Floats are printed as raw int bits so the comparison is exact.
import java.lang.reflect.*;
import java.util.*;

public class WolfBabyRef {
    static String bits(float f) { return Integer.toHexString(Float.floatToRawIntBits(f)); }
    public static void main(String[] a) throws Throwable {
        Class<?> BM = Class.forName("net.minecraft.client.model.animal.wolf.BabyWolfModel");
        Class<?> PART = Class.forName("net.minecraft.client.model.geom.ModelPart");
        Class<?> ST = Class.forName("net.minecraft.client.renderer.entity.state.WolfRenderState");
        Object layer = BM.getMethod("createBodyLayer").invoke(null);
        Method[] ms = Class.forName("net.minecraft.client.model.geom.builders.LayerDefinition").getMethods();
        Object root = layer.getClass().getMethod("bakeRoot").invoke(layer);
        Object model = BM.getConstructor(PART).newInstance(root);
        Method getChild = PART.getMethod("getChild", String.class);
        String[] names = {"head", "right_ear", "left_ear", "body", "right_hind_leg", "left_hind_leg", "right_front_leg", "left_front_leg", "tail", "tail_r1"};
        Object[] parts = new Object[names.length];
        Object head = getChild.invoke(root, "head"), tail = getChild.invoke(root, "tail");
        for (int i = 0; i < names.length; ++i)
            parts[i] = i == 1 || i == 2 ? getChild.invoke(head, names[i]) : i == 9 ? getChild.invoke(tail, "tail_r1") : getChild.invoke(root, names[i]);
        Method setup = null;
        for (Method m : model.getClass().getMethods()) if (m.getName().equals("setupAnim") && m.getParameterTypes()[0] == ST) setup = m;
        Method resetPose = null;
        for (Method m : PART.getMethods()) if (m.getName().equals("resetPose")) resetPose = m;
        // scenario: walkPos walkSpeed xRot yRot tailAngle angry sitting ageScale shakeAnim headRollAngle
        float[][] sc = {
            {0.0f, 0.0f, 0.0f, 0.0f, 0.62831855f, 0, 0, 0.5f, 0.0f, 0.0f},
            {3.7f, 0.6f, 12.5f, -33.0f, 0.62831855f, 0, 0, 0.5f, 0.0f, 0.0f},
            {11.25f, 1.0f, -20.0f, 70.0f, 1.5393804f, 1, 0, 0.5f, 0.0f, 0.1f},
            {2.0f, 0.3f, 5.0f, 10.0f, 0.9f, 0, 1, 0.5f, 0.0f, 0.0f},
            {6.5f, 0.8f, 0.0f, 0.0f, 0.62831855f, 0, 0, 0.5f, 0.9f, 0.2f},
            {1.3f, 0.2f, 30.0f, -15.0f, 1.2f, 0, 1, 0.5f, 1.4f, -0.1f},
        };
        StringBuilder out = new StringBuilder();
        for (int s = 0; s < sc.length; ++s) {
            Object st = ST.getConstructor().newInstance();
            float[] v = sc[s];
            ST.getField("walkAnimationPos").setFloat(st, v[0]); ST.getField("walkAnimationSpeed").setFloat(st, v[1]);
            ST.getField("xRot").setFloat(st, v[2]); ST.getField("yRot").setFloat(st, v[3]); ST.getField("tailAngle").setFloat(st, v[4]);
            ST.getField("isAngry").setBoolean(st, v[5] != 0); ST.getField("isSitting").setBoolean(st, v[6] != 0); ST.getField("ageScale").setFloat(st, v[7]);
            ST.getField("shakeAnim").setFloat(st, v[8]); ST.getField("headRollAngle").setFloat(st, v[9]);
            Method roll = ST.getMethod("getBodyRollAngle", float.class);
            out.append("I\t").append(s);
            for (float f : new float[]{v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7]}) out.append('\t').append(bits(f));
            for (float o : new float[]{-0.16f, 0.0f, -0.2f}) out.append('\t').append(bits((Float) roll.invoke(st, o)));
            out.append('\t').append(bits(v[9])).append('\n');
            resetPose.invoke(root);
            for (Object p : parts) resetPose.invoke(p);
            for (int i = 0; i < names.length; ++i) line(out, "R", s, names[i], parts[i], PART);
            setup.invoke(model, st);
            for (int i = 0; i < names.length; ++i) line(out, "P", s, names[i], parts[i], PART);
        }
        System.out.print(out);
    }
    static void line(StringBuilder out, String k, int s, String name, Object p, Class<?> PART) throws Throwable {
        out.append(k).append('\t').append(s).append('\t').append(name);
        for (String f : new String[]{"x", "y", "z", "xRot", "yRot", "zRot"}) out.append('\t').append(bits(PART.getField(f).getFloat(p)));
        out.append('\n');
    }
}
