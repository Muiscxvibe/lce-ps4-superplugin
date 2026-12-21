import re, struct
S = "./"   # run in a directory holding pinit.txt = objdump -D -b binary -mi386:x86-64 --start-address=0x585000 --stop-address=0x588000 of the image text segment
lines = open(S + "pinit.txt").read().split("\n")
name_bytes = {}   # stack offset -> bytes
cur_name, cur_id, cur_flags = bytearray(), None, {}
out = []
pending_lea = None
for ln in lines:
    m = re.search(r"movabs \$0x([0-9a-f]+),%r(cx|ax|dx|si|di)", ln)
    if m:
        cur_name += struct.pack("<Q", int(m.group(1), 16))
        continue
    m = re.search(r"movl   \$0x([0-9a-f]+),-0x[0-9a-f]+\(%rbp\)", ln)
    if m and len(m.group(1)) == 8:
        b = struct.pack("<I", int(m.group(1), 16))
        if all(32 <= c < 127 for c in b):
            cur_name += b
        continue
    m = re.search(r"movl   \$0x([0-9a-f]+),0x28\(%rbx\)", ln)
    if m:
        cur_id = int(m.group(1), 16)
        continue
    m = re.search(r"lea    0x[0-9a-f]+\(%rip\),%rax +# 0x(14[23][0-9a-f]+)", ln)
    if m:
        pending_lea = m.group(1)
        continue
    if "mov    %rbx,(%rax)" in ln and pending_lea:
        out.append((pending_lea, cur_id, bytes(cur_name).decode("ascii", "replace")))
        cur_name, cur_id = bytearray(), None
        pending_lea = None
for g, i, n in out:
    print(g, i, n)
print(len(out))
