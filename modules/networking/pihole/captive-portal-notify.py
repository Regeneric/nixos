import asyncio
import runpy
import sys

from dbus_next import BusType, MessageType
from dbus_next.aio import MessageBus


# Reuse the system service's NetworkManager implementation.
backend = runpy.run_path(sys.argv[1])

state = backend["state"]
call = backend["call"]

NM = backend["NM"]
ROOT = backend["ROOT"]
DBUS = backend["DBUS"]

PORTAL = backend["PORTAL"]
LIMITED = backend["LIMITED"]

URL = sys.argv[2]


async def command(*args):
    proc = await asyncio.create_subprocess_exec(
        *args,
        stdout=asyncio.subprocess.PIPE,
    )

    try:
        output, _ = await proc.communicate()

        return proc.returncode, output.strip()

    finally:
        if proc.returncode is None:
            proc.kill()
            await proc.wait()


def eligible(info):
    return info and info[1] in (PORTAL, LIMITED)


async def offer(bus, key, status):
    title = "Wi-Fi sign-in detected"

    if status == LIMITED:
        title = "Limited Wi-Fi connectivity — sign-in may be required"

    # Request explicit user consent.
    rc, answer = await command(
        "notify-send",
        "--app-name=Wi-Fi",
        "--icon=network-wireless",
        "--expire-time=60000",
        "--action=allow=Use network DNS",
        "--action=keep=Keep Pi-hole",
        title,
        (
            "Use this Wi-Fi network's DNS for all public "
            "queries for up to 5 minutes?"
        ),
    )

    if rc or answer != b"allow":
        return

    # Reject expired approvals.
    current = await state(bus)

    if not eligible(current) or current[0] != key:
        return

    # Request authorization through systemd and PolicyKit.
    unit = f"hkk-portal@{key}.service"

    rc, _ = await command(
        "systemctl",
        "--system",
        "start",
        unit,
    )

    if rc:
        await command(
            "notify-send",
            "--app-name=Wi-Fi",
            "--icon=network-error",
            "Wi-Fi sign-in",
            "DNS request cancelled or failed.",
        )

        return

    # Verify the connection again after authorization.
    current = await state(bus)

    if eligible(current) and current[0] == key:
        await command(
            "xdg-open",
            URL,
        )


async def main():
    bus = await MessageBus(
        bus_type=BusType.SYSTEM
    ).connect()

    changed = asyncio.Event()

    def event(msg):
        if msg.message_type != MessageType.SIGNAL:
            return

        if msg.member == "NameOwnerChanged":
            changed.set()

        elif msg.member == "PropertiesChanged" and msg.body[0] in (
            NM,
            NM + ".Device",
            NM + ".Connection.Active",
            NM + ".DHCP4Config",
        ):
            changed.set()

    bus.add_message_handler(event)

    # Subscribe to NetworkManager events.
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

    last = None
    pending = None

    while True:
        changed.clear()

        info = await state(bus)
        key = info[0] if eligible(info) else None

        if key != last:
            # Cancel pending actions from previous sessions.
            if pending is not None and not pending.done():
                pending.cancel()
                await asyncio.gather(
                    pending,
                    return_exceptions=True,
                )

            last = key
            pending = None

            if key is not None:
                pending = asyncio.create_task(
                    offer(bus, key, info[1])
                )

        # Wait for the next D-Bus event without polling.
        await changed.wait()


if __name__ == "__main__":
    asyncio.run(main())
