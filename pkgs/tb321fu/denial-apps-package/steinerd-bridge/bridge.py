# Bridge iio-sensor-proxy (net.hadess.SensorProxy) to the Phonewave steinerd
# D-Bus API used by Denial for auto-rotation, auto-brightness and call
# proximity.  Denial talks to org.steinerd on the system bus; this service
# keeps a root claim on the real sensors and mirrors their readings.
import asyncio
import logging

from dbus_next.constants import BusType, PropertyAccess
from dbus_next.aio import MessageBus
from dbus_next.service import ServiceInterface, dbus_property, method

LOG = logging.getLogger("tb321fu-steinerd")

SERVICE_NAME = "org.steinerd"
OBJECT_PATH = "/org/steinerd"
INTERFACE = "org.steinerd.Sensors1"

IIO_SERVICE = "net.hadess.SensorProxy"
IIO_PATH = "/net/hadess/SensorProxy"
IIO_INTERFACE = "net.hadess.SensorProxy"


class Sensors(ServiceInterface):
    def __init__(self):
        super().__init__(INTERFACE)
        self._has_orientation = False
        self._orientation = "undefined"
        self._has_light = False
        self._light = 0.0
        self._has_proximity = False
        self._near = False

    @method()
    def Claim(self, sensor: 's'):
        LOG.info("Denial claimed %s", sensor)

    @method()
    def Release(self, sensor: 's'):
        LOG.info("Denial released %s", sensor)

    @dbus_property(access=PropertyAccess.READ)
    def HasOrientation(self) -> 'b':
        return self._has_orientation

    @dbus_property(access=PropertyAccess.READ)
    def Orientation(self) -> 's':
        return self._orientation

    @dbus_property(access=PropertyAccess.READ)
    def HasLight(self) -> 'b':
        return self._has_light

    @dbus_property(access=PropertyAccess.READ)
    def Light(self) -> 'd':
        return self._light

    @dbus_property(access=PropertyAccess.READ)
    def HasProximity(self) -> 'b':
        return self._has_proximity

    @dbus_property(access=PropertyAccess.READ)
    def Near(self) -> 'b':
        return self._near

    def update(
        self,
        has_orientation,
        orientation,
        has_light,
        light,
        has_proximity,
        near,
    ):
        changed = {}
        if self._has_orientation != has_orientation:
            self._has_orientation = has_orientation
            changed["HasOrientation"] = has_orientation
        if self._orientation != orientation:
            self._orientation = orientation
            changed["Orientation"] = orientation
        if self._has_light != has_light:
            self._has_light = has_light
            changed["HasLight"] = has_light
        if self._light != light:
            self._light = light
            changed["Light"] = light
        if self._has_proximity != has_proximity:
            self._has_proximity = has_proximity
            changed["HasProximity"] = has_proximity
        if self._near != near:
            self._near = near
            changed["Near"] = near
        if changed:
            self.emit_properties_changed(changed)

    def unavailable(self):
        self.update(False, "undefined", False, 0.0, False, False)


async def connect_sensor(bus):
    introspection = await bus.introspect(IIO_SERVICE, IIO_PATH)
    obj = bus.get_proxy_object(IIO_SERVICE, IIO_PATH, introspection)
    proxy = obj.get_interface(IIO_INTERFACE)

    for claim in (
        "call_claim_accelerometer",
        "call_claim_light",
        "call_claim_proximity",
    ):
        try:
            await getattr(proxy, claim)()
        except Exception as error:  # sensor hardware may be absent
            LOG.warning("iio-sensor-proxy %s failed: %s", claim, error)
    LOG.info("connected to iio-sensor-proxy")
    return proxy


async def read_sensor(proxy):
    has_orientation = await proxy.get_has_accelerometer()
    orientation = await proxy.get_accelerometer_orientation()
    has_light = await proxy.get_has_ambient_light()
    light = await proxy.get_light_level()
    has_proximity = await proxy.get_has_proximity()
    near = await proxy.get_proximity_near()
    return (
        bool(has_orientation),
        str(orientation),
        bool(has_light),
        float(light),
        bool(has_proximity),
        bool(near),
    )


async def main():
    bus = await MessageBus(bus_type=BusType.SYSTEM).connect()
    sensors = Sensors()
    # dbus-next's export() is synchronous; only request_name() is a coroutine.
    bus.export(OBJECT_PATH, sensors)
    await bus.request_name(SERVICE_NAME)
    LOG.info("providing %s on the system bus", SERVICE_NAME)

    proxy = None
    while True:
        if proxy is None:
            try:
                proxy = await connect_sensor(bus)
            except Exception as error:
                LOG.warning("waiting for iio-sensor-proxy: %s", error)
                sensors.unavailable()
                await asyncio.sleep(2)
                continue

        try:
            sensors.update(*await read_sensor(proxy))
        except Exception as error:
            LOG.warning("sensor read failed, reconnecting: %s", error)
            proxy = None
            sensors.unavailable()
            await asyncio.sleep(2)
            continue

        await asyncio.sleep(0.25)


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )
    asyncio.run(main())
