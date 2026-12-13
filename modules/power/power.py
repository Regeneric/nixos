import asyncio
import os
import sys
import time
from pathlib import Path

from dbus_next import BusType
from dbus_next.aio import MessageBus


SUPPLIES = Path("/sys/class/power_supply")
ACTIVE = Path(os.environ["RUNTIME_DIRECTORY"]) / "active"

UPOWER = "org.freedesktop.UPower"


def write(path, value):
    if int(path.read_text()) == value:
        return

    path.write_text(f"{value}\n")

    for _ in range(10):
        if int(path.read_text()) == value:
            return

        time.sleep(0.1)

    raise RuntimeError(f"{path} did not accept {value}")


def limits(start, stop):
    found = False
    errors = []

    for battery in SUPPLIES.glob("BAT[0-9]*"):
        low = battery / "charge_control_start_threshold"
        high = battery / "charge_control_end_threshold"

        if not (low.exists() and high.exists()):
            continue

        found = True

        try:
            if start >= int(high.read_text()):
                write(high, stop)
                write(low, start)
            else:
                write(low, start)
                write(high, stop)

        except (OSError, ValueError, RuntimeError) as error:
            errors.append(str(error))

    if errors or not found:
        raise RuntimeError(", ".join(errors) or "No supported battery")


async def full():
    bus = await MessageBus(bus_type=BusType.SYSTEM).connect()

    path = "/org/freedesktop/UPower"

    node = await bus.introspect(UPOWER, path)
    obj = bus.get_proxy_object(UPOWER, path, node)

    power = obj.get_interface(UPOWER)
    props = obj.get_interface("org.freedesktop.DBus.Properties")

    unplugged = asyncio.Event()

    def changed(interface, values, invalidated):
        if (
            interface == UPOWER
            and "OnBattery" in values
            and values["OnBattery"].value
        ):
            unplugged.set()

    props.on_properties_changed(changed)

    if await power.get_on_battery() or unplugged.is_set():
        return

    limits(99, 100)

    ACTIVE.touch()

    while not unplugged.is_set() and not await power.get_on_battery():
        try:
            await asyncio.wait_for(unplugged.wait(), 30)
        except TimeoutError:
            pass


if __name__ == "__main__":
    if sys.argv[1] == "full":
        asyncio.run(full())

    elif sys.argv[1] == "restore":
        ACTIVE.unlink(missing_ok=True)

        limits(
            int(sys.argv[2]),
            int(sys.argv[3]),
        )
