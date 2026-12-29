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
    generation = 0

    def changed(interface, values, invalidated):
        nonlocal generation
        keys = set(values) | set(invalidated)
        if keys & {"ActiveProfileHolds", "Profiles"}:
            generation += 1
        if keys & {"OnBattery", "Percentage", "ActiveProfileHolds", "Profiles"}:
            update.set()

    for obj in (manager, device, daemon):
        obj.get_interface(PROPERTIES).on_properties_changed(changed)

    update.set()

    while True:
        await update.wait()
        update.clear()
        current = generation

        if not await power.get_on_battery():
            state = "AC"
            target = AC
        elif await battery.get_percentage() <= LOW_LEVEL:
            state = "lowBattery"
            target = LOW_BATTERY
        else:
            state = "battery"
            target = BATTERY

        if (state, current) == previous:
            continue

        available = {
            profile["Profile"].value
            for profile in await profiles.get_profiles()
        }

        if target not in available:
            target = "balanced"

        selected = await profiles.get_active_profile()
        if await profiles.get_active_profile_holds() or generation != current:
            continue

        if selected != target:
            await profiles.set_active_profile(target)

        previous = (state, current)


if __name__ == "__main__":
    asyncio.run(main())