import ipaddress
import json
import os
import re
import subprocess
import sys
import uuid
from pathlib import Path

BIN = Path("/run/current-system/sw/bin")
NM = "org.freedesktop.NetworkManager"
IPSEC = Path("/run/wrappers/bin/pkexec")

def label(key):
    words = {"prod": "Production", "dev": "Development"}
    return " ".join(words.get(w, w.capitalize()) for w in key.replace("_", "-").split("-"))


def run(*cmd):
    return subprocess.check_output(
        cmd, text=True, env={**os.environ, "LC_ALL": "C"},
        stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=6,
    ).strip()


def primary():
    def prop(path, interface, key):
        data = run(BIN / "busctl", "--system", "--json=short", "get-property",
                   NM, path, interface, key)
        return json.loads(data)["data"]

    path = prop("/org/freedesktop/NetworkManager", NM, "PrimaryConnection")
    kind = prop(path, NM + ".Connection.Active", "Type")
    return {"802-3-ethernet": "ethernet", "802-11-wireless": "wireless"}.get(kind, "")


def probe():
    routes = json.loads(run(BIN / "ip", "-j", "-4", "route", "show", "default"))
    routes = [r for r in routes if r.get("gateway") and "linkdown" not in r.get("flags", [])]
    if not routes:
        return None
    route = min(routes, key=lambda r: r.get("metric", 0))
    gateway = str(ipaddress.IPv4Address(route["gateway"]))
    dev = route["dev"]
    reply = subprocess.run(
        [BIN / "ping", "-4", "-n", "-c", "1", "-W", "1", "-I", dev, gateway],
        text=True, env={**os.environ, "LC_ALL": "C"}, stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=3,
    )
    match = re.search(r"time[=<]([0-9.]+) ms", reply.stdout)
    if reply.returncode == 1:
        latency = None
    elif reply.returncode == 0 and match:
        latency = float(match[1])
    else:
        return None
    return dict(target=f"{dev}/{gateway}", ms=latency)


def ipsec():
    if not (BIN / "hkk-ipsec-status").is_file():
        return []
    raw = run(IPSEC, "--disable-internal-agent", BIN / "hkk-ipsec-status")
    return [dict(kind="IPsec", key=t["name"], label=label(t["name"]),
                 state=t["state"]) for t in json.loads(raw)["tunnels"]]


def network_manager():
    raw = run(BIN / "nmcli", "-t", "-e", "no", "-f", "UUID,TYPE,STATE,NAME",
              "connection", "show")
    result = []
    for line in raw.splitlines():
        fields = line.split(":", 3)
        if len(fields) != 4 or fields[1] not in ("vpn", "wireguard"):
            continue
        key, kind, state, name = fields
        key = str(uuid.UUID(key))
        if kind == "wireguard":
            group = "WireGuard"
        else:
            service = run(BIN / "nmcli", "-g", "vpn.service-type",
                          "connection", "show", "uuid", key)
            group = {"openvpn": "OpenVPN", "strongswan": "IPsec",
                     "libreswan": "IPsec"}.get(service.split(".")[-1], "VPN")
        result.append(dict(kind=group, key=key, label=name,
                           state={"activated": "connected", "activating": "connecting",
                                  "deactivating": "disconnecting"}.get(state, "disconnected")))
    return result


if __name__ == "__main__":
    if sys.argv[1:] == ["probe"]:
        try:
            print(json.dumps(probe()))
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
            print("null")
    elif sys.argv[1:] == ["primary"]:
        try:
            print(primary())
        except (OSError, ValueError, KeyError, subprocess.SubprocessError):
            print("")
    else:
        items, errors = [], []
        for source, provider in (("ipsec", ipsec), ("nm", network_manager)):
            try:
                items.extend(dict(item, backend=source) for item in provider())
            except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
                errors.append("IPsec" if source == "ipsec" else "NetworkManager")
        print(json.dumps(dict(items=items, errors=errors)))
