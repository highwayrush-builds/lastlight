p = "/downloads/coop-source/scripts/story_runner.gd"
s = open(p, encoding="utf-8").read()
old = '\t\tvar b := UI.button(str(options[i].get("text", "")), 22, 560)'
new = '\t\t# The option IS the line he says: no label, no hint of what follows.\n\t\tvar b := UI.button(str(options[i].get("line", {}).get("text", "")), 22, 640)'
assert old in s
s = s.replace(old, new, 1)
open(p, "w", encoding="utf-8").write(s)
print("choice text now the spoken line")
