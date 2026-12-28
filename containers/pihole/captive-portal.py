import asyncio
import hashlib
import ipaddress
import json
import socket
import subprocess
import sys

from pathlib import Path

from dbus_next import BusType, Message, MessageType
from dbus_next.aio import MessageBus


NM = "org.freedesktop.NetworkManager"
ROOT = "/org/freedesktop/NetworkManager"
DBUS = "org.freedesktop.DBus"

CONF = Path("/run/systemd/resolved.conf.d/99-hkk-portal.conf")

FLUSH = "flush set inet hkk_dns portal_dns4\n"

PORTAL = 2
LIMITED = 3


def run(*cmd, data=None):
    return subprocess.check_output(
        cmd,
        input=data,
        text=True,
        timeout=10,
    )


async def call(bus, dest, path, iface, member, sig="", args=None):
    msg = Message(
        destination=dest,
        path=path,
        interface=iface,
        member=member,
        signature=sig,
        body=args or [],
    )

    reply = await asyncio.wait_for(
        bus.call(msg),
        timeout=15,
    )

    if reply.message_type == MessageType.ERROR:
        raise RuntimeError(reply.error_name)

    return reply.body


async def state(bus):
    async def props(path, iface):
        result = await call(
            bus,
            NM,
            path,
            DBUS + ".Properties",
            "GetAll",
            "s",
            [iface],
        )

        return {
            key: value.value
            for key, value in result[0].items()
        }

    owner, = await call(
        bus,
        DBUS,
        "/org/freedesktop/DBus",
        DBUS,
        "GetNameOwner",
        "s",
        [NM],
    )

    active = (await props(ROOT, NM))["PrimaryConnection"]

    if active == "/":
        return None

    con = await props(
        active,
        NM + ".Connection.Active",
    )

    if (
        con["Type"] != "802-11-wireless"
        or con["State"] != 2
        or not con["Default"]
        or not con["Devices"]
    ):
        return None

    dev = await props(
        con["Devices"][0],
        NM + ".Device",
    )

    if (
        dev["ActiveConnection"] != active
        or dev["Dhcp4Config"] == "/"
    ):
        return None

    dhcp = await props(
        dev["Dhcp4Config"],
        NM + ".DHCP4Config",
    )

    raw = dhcp["Options"].get("domain_name_servers")

    if not raw or not isinstance(raw.value, str):
        return None

    index = socket.if_nametoindex(dev["Interface"])

    dns = []

    for value in raw.value.split():
        ip = ipaddress.IPv4Address(value)

        if (
            ip.is_loopback
            or ip.is_multicast
            or ip.is_unspecified
            or ip.is_reserved
        ):
            return None

        dns.append(str(ip))

    if not dns:
        return None

    key = hashlib.sha256(
        json.dumps(
            [
                owner,
                active,
                con["Uuid"],
                index,
                dns,
            ]
        ).encode()
    ).hexdigest()

    return (
        key,
        dev["Ip4Connectivity"],
        index,
        dns[:3],
    )


def enable(key, index, dns):
    entries = ", ".join(
        f"{index} . {ip}"
        for ip in dns
    )

    CONF.parent.mkdir(
        parents=True,
        exist_ok=True,
    )

    scoped = " ".join(
        f"{ip}%{index}"
        for ip in dns
    )

    with CONF.open("x") as f:
        f.write(
            f"# {key}\n"
            "[Resolve]\n"
            "DNS=\n"
            f"DNS={scoped}\n"
        )

    run(
        "nft",
        "-f",
        "-",
        data=(
            FLUSH
            + "add element inet hkk_dns portal_dns4 { "
            + entries
            + " }\n"
        ),
    )

    run(
        "systemctl",
        "reload",
        "systemd-resolved.service",
    )

    configuration = json.loads(
        run("resolvectl", "--json=short", "dns")
    )

    global_dns = next(
        entry for entry in configuration
        if not entry.get("ifindex") and not entry.get("delegate")
    )

    actual = {
        (
            str(ipaddress.ip_address(bytes(server["address"]))),
            server.get("ifindex"),
            server["port"],
        )
        for server in global_dns.get("servers") or []
    }

    expected = {(ip, index, 53) for ip in dns}

    if actual != expected:
        raise RuntimeError(
            f"DNS override failed: expected={expected!r}, actual={actual!r}"
        )

    print(
        "Temporary captive portal DNS enabled",
        flush=True,
    )


def stop(key):
    if not CONF.exists():
        return

    if not CONF.read_text().startswith(f"# {key}\n"):
        return

    CONF.unlink()

    try:
        run(
            "nft",
            "-f",
            "-",
            data=FLUSH,
        )
    finally:
        run(
            "systemctl",
            "reload",
            "systemd-resolved.service",
        )

    print(
        "Default DNS configuration restored",
        flush=True,
    )


async def monitor(key):
    bus = await MessageBus(
        bus_type=BusType.SYSTEM,
    ).connect()

    changed = asyncio.Event()
    lost = False

    def event(msg):
        nonlocal lost

        if msg.message_type != MessageType.SIGNAL:
            return

        if msg.member in (
            "PrepareForSleep",
            "NameOwnerChanged",
        ):
            lost = True

        changed.set()

    bus.add_message_handler(event)

    rules = [
        (
            f"sender='{NM}',"
            f"interface='{DBUS}.Properties',"
            "member='PropertiesChanged',"
            f"path_namespace='{ROOT}'"
        ),
        (
            f"sender='{DBUS}',"
            "member='NameOwnerChanged',"
            f"arg0='{NM}'"
        ),
        (
            "sender='org.freedesktop.login1',"
            "member='PrepareForSleep'"
        ),
    ]

    for rule in rules:
        await call(
            bus,
            DBUS,
            "/org/freedesktop/DBus",
            DBUS,
            "AddMatch",
            "s",
            ["type='signal'," + rule],
        )

    def approved(info):
        return (
            not lost
            and info
            and info[0] == key
            and info[1] in (PORTAL, LIMITED)
        )

    initial = await state(bus)

    if not approved(initial):
        raise RuntimeError(
            "Approval expired or Wi-Fi changed"
        )

    enable(
        key,
        initial[2],
        initial[3],
    )

    if not approved(await state(bus)):
        return

    run(
        "systemd-notify",
        "--ready",
    )

    await call(
        bus,
        NM,
        ROOT,
        NM,
        "CheckConnectivity",
    )

    while not lost:
        changed.clear()

        if not approved(await state(bus)):
            return

        await changed.wait()


async def start(key):
    try:
        await asyncio.wait_for(
            monitor(key),
            timeout=295,
        )
    except asyncio.TimeoutError:
        print(
            "Portal session timed out",
            flush=True,
        )


if __name__ == "__main__":
    action, key = sys.argv[1:]

    if action == "stop":
        stop(key)

    elif action == "start":
        asyncio.run(start(key))
