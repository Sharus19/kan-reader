"""App Store Connect certificates, for CI clean-up.

Each GitHub build machine is new, so Xcode's automatic signing creates an Apple Development
certificate on every upload, and Apple caps how many an account may have. This script revokes them.

  python scripts/asc_certs.py revoke-own        revoke the development certificates in this
                                                machine's keychain (run after the upload)
  python scripts/asc_certs.py revoke-stale      revoke every development certificate named
                                                "Created via API" (one-time clean-up, run by hand)

Needs ASC_KEY_ID, ASC_ISSUER_ID and the key file at ASC_KEY_PATH.
"""
import json, os, subprocess, sys, time, urllib.request
import jwt  # pyjwt

API = "https://api.appstoreconnect.apple.com/v1"


def token():
    key = open(os.environ["ASC_KEY_PATH"]).read()
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                      key, algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path):
    req = urllib.request.Request(API + path, method=method, headers={"Authorization": "Bearer " + token()})
    with urllib.request.urlopen(req) as r:
        body = r.read()
        return json.loads(body) if body else {}


def dev_certs():
    out = []
    for kind in ["DEVELOPMENT", "IOS_DEVELOPMENT"]:
        out += call("GET", f"/certificates?filter[certificateType]={kind}&limit=200").get("data", [])
    return out


def norm(serial):
    return serial.upper().lstrip("0")


def keychain_serials():
    pems = subprocess.run(["security", "find-certificate", "-a", "-c", "Apple Development", "-p"],
                          capture_output=True, text=True).stdout
    serials = set()
    for block in pems.split("-----END CERTIFICATE-----"):
        if "BEGIN CERTIFICATE" not in block:
            continue
        pem = block.strip() + "\n-----END CERTIFICATE-----\n"
        s = subprocess.run(["openssl", "x509", "-noout", "-serial"], input=pem, capture_output=True, text=True).stdout
        if "=" in s:
            serials.add(norm(s.strip().split("=", 1)[1]))
    return serials


def revoke(certs, why):
    for c in certs:
        a = c["attributes"]
        call("DELETE", f"/certificates/{c['id']}")
        print(f"revoked {a.get('displayName') or a.get('name')} ({a.get('certificateType')}, serial {a.get('serialNumber')}): {why}")
    print(f"{len(certs)} certificate(s) revoked")


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    certs = dev_certs()
    if cmd == "revoke-own":
        mine = keychain_serials()
        revoke([c for c in certs if norm(c["attributes"].get("serialNumber", "")) in mine], "created by this build")
    elif cmd == "revoke-stale":
        revoke([c for c in certs if "Created via API" in (c["attributes"].get("name", "") + c["attributes"].get("displayName", ""))],
               "left over from an earlier build")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
