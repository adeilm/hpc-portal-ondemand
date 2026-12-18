#!/usr/bin/env python3
"""Teste la connexion complète : portail -> Keycloak -> mot de passe (LDAP) -> code TOTP -> portail.

Usage : python3 scripts/test-login.py bob
Le script joue le rôle du téléphone : il lit le secret TOTP affiché à la première
connexion et calcule le code. À utiliser avec un compte de test uniquement.
"""
import base64, hashlib, hmac, html, http.cookiejar, os, re, ssl, struct, sys, time
import urllib.parse, urllib.request

BASE = "https://localhost"
user = sys.argv[1] if len(sys.argv) > 1 else "bob"
env = dict(l.strip().split("=", 1) for l in open(os.path.join(os.path.dirname(__file__), "..", ".env"))
           if "=" in l and not l.startswith("#"))
password = env[f"{user.upper()}_PASSWORD"]

ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE
jar = http.cookiejar.CookieJar()
opener = urllib.request.build_opener(urllib.request.HTTPSHandler(context=ctx),
                                     urllib.request.HTTPCookieProcessor(jar))
opener.addheaders = [("User-Agent", "Mozilla/5.0 (test-login)"),
                     ("Accept", "text/html,application/xhtml+xml,*/*;q=0.8")]

def get(url):
    r = opener.open(url); return r.geturl(), r.read().decode()

def post(url, data):
    r = opener.open(url, urllib.parse.urlencode(data).encode()); return r.geturl(), r.read().decode()

def form_action(page):
    m = re.search(r'<form[^>]*action="([^"]+)"', page)
    return html.unescape(m.group(1))

def totp(secret_raw, t=None):
    counter = int((t or time.time()) // 30)
    mac = hmac.new(secret_raw.encode(), struct.pack(">Q", counter), hashlib.sha1).digest()
    o = mac[-1] & 0x0F
    return "%06d" % ((struct.unpack(">I", mac[o:o + 4])[0] & 0x7FFFFFFF) % 1000000)

def step(msg): print(f"  OK  {msg}")

url, page = get(f"{BASE}/pun/sys/dashboard")
assert "/auth/realms/hpc/" in url, f"pas de redirection vers Keycloak : {url}"
step("le portail renvoie vers la page Keycloak")

url, page = post(form_action(page), {"username": user, "password": password, "credentialId": ""})
if 'name="totpSecret"' in page:
    step("mot de passe accepté (annuaire LDAP) -> configuration du code demandée")
    secret = html.unescape(re.search(r'name="totpSecret"[^>]*value="([^"]+)"', page).group(1))
    url, page = post(form_action(page), {"totp": totp(secret), "totpSecret": secret,
                                         "userLabel": "test", "mode": ""})
elif 'name="otp"' in page:
    sys.exit("  KO  ce compte a déjà un code configuré : le test ne connaît pas le secret")
else:
    sys.exit(f"  KO  mot de passe refusé ou page inattendue : {url}")

assert url.startswith(f"{BASE}/pun/sys/dashboard"), f"retour inattendu : {url}"
assert f"Logged in as {user}" in page or user in page
step(f"code accepté -> tableau de bord ouvert, connecté en tant que {user}")

# ---------- Options : python3 scripts/test-login.py bob --grafana --jupyter ----------
import json

if "--grafana" in sys.argv:
    _, body = get(f"{BASE}/grafana/api/user")
    assert json.loads(body)["login"] == user, body[:200]
    step(f"Grafana ouvert avec la même connexion (utilisateur {user}, sans 2e mot de passe)")
    _, body = get(f"{BASE}/grafana/api/dashboards/uid/cluster-hpc")
    assert json.loads(body)["dashboard"]["title"].startswith("Cluster HPC")
    step("tableau de bord Grafana « Cluster HPC » présent")

CONNECT = re.compile(r'action="/node/(c\d+)/(\d+)/login".*?name="password" value="([^"]+)"', re.S)

if "--jupyter" in sys.argv:
    _, page = get(f"{BASE}/pun/sys/dashboard/batch_connect/sessions")
    before = {(n, p) for n, p, _ in CONNECT.findall(page)}   # sessions déjà ouvertes (ignorées)
    _, page = get(f"{BASE}/pun/sys/dashboard/batch_connect/sys/bc_jupyter/session_contexts/new")
    token = html.unescape(re.search(r'name="authenticity_token" value="([^"]+)"', page).group(1))
    action = html.unescape(re.search(r'<form[^>]*id="new_batch_connect_session_context"[^>]*action="([^"]+)"', page).group(1)
                           if 'id="new_batch_connect_session_context"' in page else
                           re.search(r'<form[^>]*action="(/pun/sys/dashboard/batch_connect/sys/bc_jupyter[^"]+)"', page).group(1))
    url, page = post(BASE + action, {"authenticity_token": token,
                                     "batch_connect_session_context[bc_num_hours]": "1",
                                     "batch_connect_session_context[num_cores]": "1"})
    assert "/batch_connect/sessions" in url, f"demande refusée : {url}"
    step("demande de session Jupyter envoyée à Slurm depuis le portail")

    found = None
    for _ in range(60):
        _, page = get(f"{BASE}/pun/sys/dashboard/batch_connect/sessions")
        found = next(((n, p, pw) for n, p, pw in CONNECT.findall(page) if (n, p) not in before), None)
        if found:
            break
        time.sleep(3)
    else:
        sys.exit("  KO  Jupyter n'a pas démarré en 3 minutes")
    node, port, pw = found
    pw = html.unescape(pw)
    step(f"Jupyter tourne sur le nœud de calcul {node} (port {port})")

    url, page = post(f"{BASE}/node/{node}/{port}/login", {"password": pw})
    _, page = get(f"{BASE}/node/{node}/{port}/lab")
    assert "JupyterLab" in page, page[:300]
    step(f"JupyterLab s'ouvre dans le navigateur via https://localhost/node/{node}/{port}/")
