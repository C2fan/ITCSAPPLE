#!/usr/bin/env python3
# Kleine Helfer für die App-Store-Connect-API (läuft nur in GitHub Actions).
#   asc.py geraet      → stellt sicher, dass im Konto ein Gerät eingetragen ist (Xcode braucht das zum Signieren)
#   asc.py zertweg     → alte Entwicklungs-Zertifikate der Build-Rechner widerrufen (jeder GitHub-Rechner ist neu und hat deren Schlüssel nicht)
#   asc.py hochladen <ipa> <appId> <version> <build>  → .ipa selbst über die API zu App Store Connect hochladen (buildUploads)
#   asc.py app <id>    → prüft, ob es in App Store Connect schon eine App mit dieser Bundle-ID gibt (Exit 0 = ja, 2 = nein)
import json, os, random, sys, time, urllib.request, urllib.error
import jwt  # pip install pyjwt cryptography

KID, ISS, KEY = os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"], open(os.environ["ASC_KEY_PATH"]).read()


def token():
    return jwt.encode({"iss": ISS, "iat": int(time.time()), "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KID, "typ": "JWT"})


def api(method, path, body=None, still=False):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            b = r.read()
            return json.loads(b) if b else {}
    except urllib.error.HTTPError as e:
        t = e.read().decode()[:800]
        if still: return {"_fehler": e.code, "_text": t}
        print("App-Store-Connect-Fehler", e.code, t); sys.exit(1)


if sys.argv[1] == "geraet":
    d = api("GET", "/v1/devices?filter[platform]=IOS&filter[status]=ENABLED&limit=1")
    if d.get("data"):
        print("Gerät vorhanden:", d["data"][0]["attributes"].get("name"))
    else:   # Platzhalter (verbraucht 1 von 100 Geräteplätzen) – sonst kann Xcode ohne Mac nicht signieren
        udid = "00008110-" + "".join(random.choice("0123456789ABCDEF") for _ in range(16))
        api("POST", "/v1/devices", {"data": {"type": "devices", "attributes": {"name": "ITCS-Build (Platzhalter)", "platform": "IOS", "udid": udid}}})
        print("Platzhalter-Gerät eingetragen:", udid)
elif sys.argv[1] == "zertweg":
    d = api("GET", "/v1/certificates?filter[certificateType]=DEVELOPMENT,IOS_DEVELOPMENT&limit=200")
    n = 0
    for c in d.get("data", []):
        a = c["attributes"]
        r = api("DELETE", "/v1/certificates/" + c["id"], still=True)
        if r.get("_fehler"):   # z. B. Sideloadly-Zertifikat: darf nur der Apple-Support widerrufen → in Ruhe lassen
            print("Bleibt (nicht per API widerrufbar):", a.get("name"), "/", a.get("displayName"))
        else:
            n += 1; print("Widerrufen:", a.get("name"), "/", a.get("displayName"), "/", a.get("expirationDate"))
    print(n, "von", len(d.get("data", [])), "Entwicklungs-Zertifikaten widerrufen")
elif sys.argv[1] == "status":   # was ist mit den hochgeladenen Builds dieser App passiert?
    bid = sys.argv[2]
    d = api("GET", "/v1/apps?filter[bundleId]=" + bid + "&limit=50")
    apps = [a for a in d.get("data", []) if a["attributes"].get("bundleId") == bid]
    if not apps: print("- **%s**: keine App in App Store Connect" % bid); sys.exit(0)
    a = apps[0]; print("- **%s** (%s, Apple-ID %s)" % (a["attributes"].get("name"), bid, a["id"]))
    b = api("GET", "/v1/builds?filter[app]=" + a["id"] + "&sort=-uploadedDate&limit=8", still=True)
    L = b.get("data", []) if not b.get("_fehler") else []
    if not L: print("    - noch kein Build bei Apple angekommen")
    for x in L:
        t = x["attributes"]; print("    - Build %s: %s · hochgeladen %s%s" % (t.get("version"), t.get("processingState"), (t.get("uploadedDate") or "")[:16].replace("T", " "), " · abgelaufen" if t.get("expired") else ""))
    u = api("GET", "/v1/apps/" + a["id"] + "/buildUploads?limit=8", still=True)
    for x in (u.get("data", []) if not u.get("_fehler") else []):
        t = x["attributes"]; st = t.get("state") or {}
        print("    - Upload %s: %s %s" % (t.get("cfBundleVersion"), st.get("state", st) if isinstance(st, dict) else st, "; ".join(str(e.get("description") or e.get("code")) for e in (st.get("errors") or [])) if isinstance(st, dict) else ""))
elif sys.argv[1] == "hochladen":   # eigener Upload über die neue API – altool/Xcode bleiben auf den GitHub-Macs bei „AWAITING_UPLOAD“ hängen
    import hashlib
    ipa, aid, mv, bn = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
    groesse = os.path.getsize(ipa); md5 = hashlib.md5(open(ipa, "rb").read()).hexdigest()
    print("Datei", ipa, groesse, "Bytes, MD5", md5)
    def nochmal(f, *a, **k):
        for v in range(6):
            r = f(*a, **k)
            if not (isinstance(r, dict) and r.get("_fehler") in (500, 502, 503, 504, "netz")): return r
            print("  … Apple antwortet nicht (", r.get("_fehler"), ") – Versuch", v + 2); time.sleep(20 * (v + 1))
        return r
    def api2(method, path, body=None):
        try: return api(method, path, body, still=True)
        except Exception as e: return {"_fehler": "netz", "_text": str(e)}
    r = nochmal(api2, "POST", "/v1/buildUploads", {"data": {"type": "buildUploads",
        "attributes": {"cfBundleShortVersionString": mv, "cfBundleVersion": bn, "platform": "IOS"},
        "relationships": {"app": {"data": {"type": "apps", "id": aid}}}}})
    if r.get("_fehler"):
        print("Upload anlegen ging nicht:", r.get("_fehler"), r.get("_text")); sys.exit(1)
    uid = r["data"]["id"]; print("buildUpload", uid)
    r = nochmal(api2, "POST", "/v1/buildUploadFiles", {"data": {"type": "buildUploadFiles",
        "attributes": {"fileName": os.path.basename(ipa), "fileSize": groesse, "uti": "com.apple.ipa", "assetType": "ASSET"},
        "relationships": {"buildUpload": {"data": {"type": "buildUploads", "id": uid}}}}})
    if r.get("_fehler"):
        print("Datei anmelden ging nicht:", r.get("_fehler"), r.get("_text")); sys.exit(1)
    fid = r["data"]["id"]; ops = r["data"]["attributes"].get("uploadOperations") or []
    print("buildUploadFile", fid, "–", len(ops), "Teile")
    with open(ipa, "rb") as f:
        for n, op in enumerate(ops, 1):
            f.seek(op.get("offset", 0)); teil = f.read(op["length"])
            kopf = {h["name"]: h["value"] for h in (op.get("requestHeaders") or [])}
            for v in range(8):
                try:
                    q = urllib.request.Request(op["url"], data=teil, method=op.get("method", "PUT"), headers=kopf)
                    with urllib.request.urlopen(q, timeout=300) as rr: rr.read()
                    print("  Teil %d/%d ok (%d Bytes)" % (n, len(ops), len(teil))); break
                except Exception as e:
                    print("  Teil %d/%d Versuch %d: %s" % (n, len(ops), v + 1, e)); time.sleep(15 * (v + 1))
            else:
                print("Teil", n, "ließ sich nicht hochladen"); sys.exit(1)
    r = nochmal(api2, "PATCH", "/v1/buildUploadFiles/" + fid, {"data": {"type": "buildUploadFiles", "id": fid,
        "attributes": {"sourceFileChecksums": {"file": {"hash": md5, "algorithm": "MD5"}}, "uploaded": True}}})
    if r.get("_fehler"):
        print("Abschließen ging nicht:", r.get("_fehler"), r.get("_text")); sys.exit(1)
    print("Hochgeladen und abgeschlossen – Apple verarbeitet jetzt.")
    for m in range(10):   # kurz nachsehen, ob Apple den Upload annimmt
        time.sleep(30)
        u = api2("GET", "/v1/buildUploads/" + uid)
        st = (u.get("data") or {}).get("attributes", {}).get("state") or {}
        print("  Zustand:", json.dumps(st, ensure_ascii=False)[:600])
        if isinstance(st, dict) and st.get("state") in ("COMPLETE", "FAILED"):
            if st.get("state") == "FAILED": sys.exit(3)
            break
elif sys.argv[1] == "vertzert":   # eigenes Verteilungs-Zertifikat + App-Store-Profile für dieses Bauen anlegen (Xcode signiert sonst in der Cloud)
    import base64, subprocess
    ordner, bids = sys.argv[2], sys.argv[3:]
    os.makedirs(ordner, exist_ok=True)
    k, c = os.path.join(ordner, "key.pem"), os.path.join(ordner, "csr.pem")
    wf = os.path.join(ordner, "weg.txt"); weg = open(wf).read().split() if os.path.exists(wf) else []
    if os.path.exists(os.path.join(ordner, "cid.txt")):   # schon in diesem Lauf angelegt (nächste App) → wiederverwenden
        cid = open(os.path.join(ordner, "cid.txt")).read().strip(); print("Zertifikat wiederverwendet", cid)
    else:
        subprocess.run(["openssl", "genrsa", "-out", k, "2048"], check=True, capture_output=True)
        subprocess.run(["openssl", "req", "-new", "-key", k, "-out", c, "-subj", "/CN=ITCS Build/C=DE"], check=True, capture_output=True)
        r = api("POST", "/v1/certificates", {"data": {"type": "certificates", "attributes": {"csrContent": open(c).read(), "certificateType": "DISTRIBUTION"}}}, still=True)
        if r.get("_fehler"):
            print("Zertifikat anlegen ging nicht:", r.get("_fehler"), r.get("_text")); sys.exit(1)
        cid = r["data"]["id"]; open(os.path.join(ordner, "cert.cer"), "wb").write(base64.b64decode(r["data"]["attributes"]["certificateContent"]))
        open(os.path.join(ordner, "cid.txt"), "w").write(cid)
        weg.append("certificates/" + cid); open(wf, "w").write("\n".join(weg)); print("Zertifikat", cid, r["data"]["attributes"].get("name"))
    for bid in bids:
        d = api("GET", "/v1/bundleIds?filter[identifier]=" + bid + "&limit=50")
        b = [x for x in d.get("data", []) if x["attributes"].get("identifier") == bid]
        if not b: print("Keine Bundle-ID", bid); continue
        if not bid.endswith(".widget"):   # 874 Push-Mitteilungen für die App einschalten (gibt es schon → Apple meldet 409, egal)
            c = api("POST", "/v1/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities", "attributes": {"capabilityType": "PUSH_NOTIFICATIONS"},
                "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": b[0]["id"]}}}}}, still=True)
            print("Push:", bid, "eingeschaltet" if not c.get("_fehler") else ("schon an" if c.get("_fehler") == 409 else "ging nicht (%s)" % c.get("_fehler")))
        r = api("POST", "/v1/profiles", {"data": {"type": "profiles", "attributes": {"name": "ITCS Build %s %d" % (bid, int(time.time())), "profileType": "IOS_APP_STORE"},
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": b[0]["id"]}}, "certificates": {"data": [{"type": "certificates", "id": cid}]}}}}, still=True)
        if r.get("_fehler"): print("Profil für", bid, "ging nicht:", r.get("_fehler"), r.get("_text")); continue
        open(os.path.join(ordner, bid + ".mobileprovision"), "wb").write(base64.b64decode(r["data"]["attributes"]["profileContent"]))
        weg.append("profiles/" + r["data"]["id"]); print("Profil", bid)
    open(wf, "w").write("\n".join(weg))
elif sys.argv[1] == "aufraeumen":   # das für dieses Bauen angelegte Zertifikat + Profile wieder entfernen (Apple erlaubt nur wenige Verteilungs-Zertifikate)
    for x in reversed([z for z in open(sys.argv[2]).read().split() if z]):
        r = api("DELETE", "/v1/" + x, still=True); print("entfernt" if not r.get("_fehler") else "nicht entfernt", x)
elif sys.argv[1] == "bundles":   # Bundle-IDs anlegen, falls es sie noch nicht gibt (dann kann man die App in App Store Connect anlegen)
    import re
    for bid in sys.argv[2:]:
        d = api("GET", "/v1/bundleIds?filter[identifier]=" + bid + "&limit=50")
        if any(x["attributes"].get("identifier") == bid for x in d.get("data", [])): print("vorhanden:", bid); continue
        name = "ITCS " + re.sub(r"[^A-Za-z0-9 ]", " ", bid.replace("de.ibiscontroll.itcs.", "").replace("ä", "ae").replace("ö", "oe").replace("ü", "ue")).strip()
        r = api("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": bid, "name": name, "platform": "IOS"}}}, still=True)
        print(("angelegt: %s (%s)" % (bid, name)) if not r.get("_fehler") else ("ging nicht: %s %s" % (bid, r.get("_text"))))
elif sys.argv[1] == "app":
    d = api("GET", "/v1/apps?filter[bundleId]=" + sys.argv[2] + "&limit=50")
    genau = [a for a in d.get("data", []) if a["attributes"].get("bundleId") == sys.argv[2]]   # nur exakt diese Bundle-ID (nicht z. B. „….widget“)
    for a in d.get("data", []):
        if a not in genau: print("Hinweis: App „%s“ hat die Bundle-ID %s – passt nicht" % (a["attributes"].get("name"), a["attributes"].get("bundleId")), file=sys.stderr)
    if genau: print(genau[0]["id"])   # Apple-ID der App (Zahl) – für den Upload
    sys.exit(0 if genau else 2)
