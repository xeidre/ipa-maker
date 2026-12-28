"""Stappen rond Claude: opdracht klaarzetten, app vastzetten, resultaat opslaan."""
import datetime, json, os, pathlib, re, shutil, subprocess, sys
R = pathlib.Path(__file__).resolve().parent.parent
W = R / ".taak"
ID, VRAAG, TAAK = os.environ.get("APP_ID", ""), os.environ.get("VRAAG", "").strip(), os.environ.get("TAAK", "")
if not re.fullmatch(r"app-[a-z0-9]{4,20}", ID): sys.exit("Ongeldig app-id")
if not re.fullmatch(r"t-[a-z0-9]{4,30}", TAAK): sys.exit("Ongeldig taak-id")
APP = R / "apps" / ID

def lees(p, anders):
    try: return json.loads(p.read_text())
    except (OSError, ValueError): return anders
def schrijf(p, d): p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
def info(): return lees(APP / "info.json", {"id": ID, "naam": "Nieuwe app", "versies": [], "fouten": []})
def nu(): return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

def klaarzetten():
    if not VRAAG: sys.exit("Lege opdracht")
    W.mkdir(exist_ok=True)
    nieuw = not (APP / "app.json").exists()
    if nieuw: shutil.copytree(R / "voorbeeld", APP, dirs_exist_ok=True)
    i = info(); d = [f"De app staat in apps/{ID}/."]
    if nieuw:
        d.append("Dit is een nieuwe app. De map bevat enkel een leeg startpunt: vervang naam, icoon, kleuren en code volledig.")
    else:
        d.append("Dit is een bestaande app. Lees eerst de code. Eerdere opdrachten en jouw antwoorden, oud naar nieuw:")
        d += [f"<versie nr=\"{v['n']}\">\n<opdracht>{v['vraag']}</opdracht>\n<antwoord>{v['antwoord']}</antwoord>\n</versie>" for v in i["versies"][-15:]]
    d.append(f"De opdracht van nu:\n<opdracht>\n{VRAAG}\n</opdracht>\nVoer die uit, bouw de app en eindig met je slotantwoord.")
    (W / "opdracht.txt").write_text("\n\n".join(d))

def vastzetten():
    """Buiten de app-map telt niets van wat Claude schreef; bundleId en versie liggen vast."""
    subprocess.run(["git", "checkout", "-q", "HEAD", "--", "tools", "lib", "voorbeeld", "maker", ".github", "CLAUDE.md"], cwd=R, check=True)
    subprocess.run(["git", "clean", "-fdq", "tools", "lib"], cwd=R, check=True)
    c = lees(APP / "app.json", None)
    if not isinstance(c, dict): sys.exit("BOUWFOUT: app.json is niet leesbaar")
    c["bundleId"] = "be.xeidre." + ID.replace("-", "")
    c["versie"] = len(info()["versies"]) + 1
    c.pop("rechten", None)
    schrijf(APP / "app.json", c)

def antwoord():
    u = lees(W / "claude.json", {})
    if isinstance(u, list): u = next((x for x in reversed(u) if x.get("type") == "result"), {})
    return u

def melding():
    u = antwoord(); t = str(u.get("result") or "").strip()
    if not u: return "Claude kon niet starten of was te lang bezig. Kijk of CLAUDE_CODE_OAUTH_TOKEN goed is ingesteld in GitHub."
    if u.get("is_error"):
        if u.get("subtype") == "error_max_turns": return "Deze opdracht was te groot voor één keer. Probeer het in kleinere stappen."
        if re.search(r"limit|credit", t, re.I): return "Je Claude-limiet is bereikt. " + t[:300]
        if re.search(r"401|auth|log ?in|token", t, re.I): return "Claude kon niet aanmelden. Maak een nieuw token met: claude setup-token. " + t[:200]
        return "Claude stopte met een fout. " + t[:300]
    log = (W / "bouw.log").read_text(errors="replace") if (W / "bouw.log").exists() else ""
    r = [x for x in log.splitlines() if "error:" in x or "BOUWFOUT" in x or "Undefined" in x]
    return "De app kon niet gebouwd worden. " + " ".join(r)[:400]

def opslaan(gelukt):
    ipa = W / "app.ipa"; gelukt = gelukt and ipa.exists()
    bron = W / "resultaat"; shutil.rmtree(bron, ignore_errors=True)
    if gelukt: shutil.copytree(APP, bron, ignore=shutil.ignore_patterns("versies", "info.json"))
    def git(*a, ok=True): return subprocess.run(["git", *a], cwd=R, check=ok)
    tak = os.environ.get("GITHUB_REF_NAME", "main")
    for poging in range(6):  # een andere app kan tegelijk klaar zijn
        git("fetch", "-q", "origin", tak); git("reset", "-q", "--hard", "FETCH_HEAD"); git("clean", "-fdq", "apps")
        i = info(); i["taak"] = TAAK; i["gelukt"] = gelukt; APP.mkdir(parents=True, exist_ok=True)
        if gelukt:
            for f in APP.iterdir():
                if f.name in ("versies", "info.json"): continue
                shutil.rmtree(f) if f.is_dir() else f.unlink()
            shutil.copytree(bron, APP, dirs_exist_ok=True)
            c = lees(APP / "app.json", {}); n = c["versie"]
            (APP / "versies").mkdir(exist_ok=True); shutil.copy(ipa, APP / "versies" / f"{n}.ipa")
            i["naam"], i["bundleId"] = c["naam"], c["bundleId"]
            i["versies"].append({"n": n, "vraag": VRAAG, "antwoord": str(antwoord().get("result") or "Klaar.").strip(),
                                 "grootte": ipa.stat().st_size, "datum": nu()})
        else:
            i["fouten"] = (i["fouten"] + [{"vraag": VRAAG, "melding": melding(), "datum": nu()}])[-10:]
        schrijf(APP / "info.json", i)
        lijst = []
        for p in (R / "apps").glob("*/info.json"):
            x = lees(p, None)
            if x: lijst.append({"id": x["id"], "naam": x["naam"], "versie": len(x["versies"]),
                                "datum": max([v["datum"] for v in x["versies"] + x["fouten"]] or [""])})
        schrijf(R / "apps" / "index.json", sorted(lijst, key=lambda x: x["datum"], reverse=True))
        git("add", "-A", "apps"); git("commit", "-qm", f"{i['naam']}: " + (f"versie {len(i['versies'])}" if gelukt else "mislukt"))
        if git("push", "-q", "origin", f"HEAD:{tak}", ok=False).returncode == 0: break
    else: sys.exit("Opslaan in GitHub is niet gelukt")
    if not gelukt: sys.exit(i["fouten"][-1]["melding"])

{"klaarzetten": klaarzetten, "vastzetten": vastzetten, "gelukt": lambda: opslaan(True), "mislukt": lambda: opslaan(False)}[sys.argv[1]]()
