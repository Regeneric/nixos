import asyncio
import sys

from dbus_next import BusType
from dbus_next.aio import MessageBus


UPOWER = "org.freedesktop.UPower"
PROFILES = "org.freedesktop.UPower.PowerProfiles"
PROPERTIES = "org.freedesktop.DBus.Properties"

AC, BATTERY, LOW_BATTERY = sys.argv[1:4]
LOW_LEVEL = int(sys.argv[4])


async def main():
    bus = await MessageBus(bus_type=BusType.SYSTEM).connect()

    async def proxy(name, path):
        node = await bus.introspect(name, path)
        return bus.get_proxy_object(name, path, node)

    manager = await proxy(UPOWER, "/org/freedesktop/UPower")
    device = await proxy(UPOWER, "/org/freedesktop/UPower/devices/DisplayDevice")
    daemon = await proxy(PROFILES, "/org/freedesktop/UPower/PowerProfiles")

    power = manager.get_interface(UPOWER)
    battery = device.get_interface(f"{UPOWER}.Device")
    profiles = daemon.get_interface(PROFILES)

    update = asyncio.Event()
    previous = None

    def changed(interface, values, invalidated):
        watched = {"OnBattery", "Percentage", "ActiveProfileHolds", "Profiles"}

        if watched.intersection(values) or watched.intersection(invalidated):
            update.set()

    for obj in (manager, device, daemon):
        obj.get_interface(PROPERTIES).on_properties_changed(changed)

    update.set()

    while True:
        await update.wait()
        update.clear()

        if not await power.get_on_battery():
            state = "AC"
            target = AC
        elif await battery.get_percentage() <= LOW_LEVEL:
            state = "lowBattery"
            target = LOW_BATTERY
        else:
            state = "battery"
            target = BATTERY

        if state == previous:
            continue

        if await profiles.get_active_profile_holds():
            continue

        available = {
            profile["Profile"].value
            for profile in await profiles.get_profiles()
        }

        if target not in available:
            target = "balanced"

        if await profiles.get_active_profile() != target:
            await profiles.set_active_profile(target)

        previous = state


if __name__ == "__main__":
    asyncio.run(main())