#!/usr/bin/env python3
# Kleine Helfer für die App-Store-Connect-API (läuft nur in GitHub Actions).
#   asc.py geraet      → stellt sicher, dass im Konto ein Gerät eingetragen ist (Xcode braucht das zum Signieren)
#   asc.py zertweg     → alte Entwicklungs-Zertifikate der Build-Rechner widerrufen (jeder GitHub-Rechner ist neu und hat deren Schlüssel nicht)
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
elif sys.argv[1] == "app":
    d = api("GET", "/v1/apps?filter[bundleId]=" + sys.argv[2] + "&limit=50")
    genau = [a for a in d.get("data", []) if a["attributes"].get("bundleId") == sys.argv[2]]   # nur exakt diese Bundle-ID (nicht z. B. „….widget“)
    for a in d.get("data", []):
        if a not in genau: print("Hinweis: App „%s“ hat die Bundle-ID %s – passt nicht" % (a["attributes"].get("name"), a["attributes"].get("bundleId")), file=sys.stderr)
    if genau: print(genau[0]["id"])   # Apple-ID der App (Zahl) – für den Upload
    sys.exit(0 if genau else 2)
