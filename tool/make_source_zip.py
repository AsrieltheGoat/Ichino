import os, zipfile
root = r"E:\projects\Ichino"
out = os.path.join(root, "dist", "Ichino-2.0.0-source.zip")
skip = {".dart_tool", "build", ".research", ".tools", ".idea", ".gradle_user_home", ".git", "ephemeral", ".gradle", "Pods", ".symlinks"}
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for base, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in skip and not d.startswith(".")]
        for f in files:
            p = os.path.join(base, f); rel = os.path.relpath(p, root).replace("\\", "/")
            if rel.startswith("dist/") or rel.endswith(".log"): continue
            z.write(p, rel)
print(os.path.getsize(out))
