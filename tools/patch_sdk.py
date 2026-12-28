"""Past de SDK aan zodat apps die ermee gelinkt zijn ook op iOS 8 starten.

In iOS 9 verhuisden klassen als NSURLSession van Foundation naar CFNetwork. Een app die
CFNetwork als vindplaats noteert, crasht op iOS 8 bij het opstarten. We halen die klassen
uit CFNetwork.tbd; build.sh laat ze dan pas op het toestel opzoeken.
"""
import re, sys, pathlib
sdk = pathlib.Path(sys.argv[1])
p = sdk / "System/Library/Frameworks/CFNetwork.framework/CFNetwork.tbd"
t = p.read_text()
klassen = set()
def leeg(m):
    if m.group(1).startswith("objc-classes"):
        klassen.update(re.findall(r"\w+", m.group(2)))
    return m.group(1) + "[ ]"
t, n = re.subn(r"((?:objc-classes|objc-ivars):\s*)\[([^\]]*)\]", leeg, t)
assert n, "CFNetwork.tbd ziet er anders uit dan verwacht"
# Constanten als NSURLErrorDomain verhuisden mee
losse = set()
def zonder_ns(m):
    namen = [x.strip(" '\n") for x in m.group(2).split(",")]
    losse.update(x for x in namen if x.startswith("_NS"))
    return m.group(1) + "[ " + ", ".join(x for x in namen if x and not x.startswith("_NS")) + " ]"
t = re.sub(r"(\bsymbols:\s*)\[([^\]]*)\]", zonder_ns, t)
p.write_text(t)
s = sdk / "usr/lib/libSystem.B.tbd"
s.write_text(re.sub(r"/usr/lib/system/liblaunch\.dylib,\s*", "", s.read_text()))
print("SDK aangepast")
(sdk.parent / "zoek-op-toestel.txt").write_text(
    "".join(f"-Wl,-U,_OBJC_{soort}_$_{k[1:]}\n" for k in sorted(klassen) for soort in ("CLASS", "METACLASS"))
    + "".join(f"-Wl,-U,{x}\n" for x in sorted(losse)))
# Enkele basisfuncties ontbreken in deze SDK-stubs, terwijl elk iOS-toestel ze heeft.
t = s.read_text()
rest = "".join(x.read_text() for x in (sdk / "usr/lib/system").glob("*.tbd"))
mist = [n for n in """memcpy memmove memset memcmp memchr memccpy bzero bcopy bcmp strchr strrchr index rindex strcmp strncmp strcpy
strncpy strlcpy strlcat strlen strnlen strstr strcat strncat memset_pattern4 memset_pattern8 memset_pattern16""".split()
        if not re.search(rf"[\s,\[]_{n}[\s,\]]", rest)]
t, n = re.subn(r"(symbols:\s*\[ )", r"\1" + "".join(f"_{x}, " for x in mist), t, count=1)
assert n
s.write_text(t); print("Toegevoegd:", *mist)
