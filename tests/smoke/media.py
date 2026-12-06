from pathlib import Path

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

PLAYER = "org.mpris.MediaPlayer2.Player"
BASE = "org.mpris.MediaPlayer2"


class MediaFixture(dbus.service.Object):
    def __init__(self, bus):
        name = dbus.service.BusName(BASE + ".BarScrollFixture", bus=bus)
        super().__init__(name, "/org/mpris/MediaPlayer2")
        self.properties = {
            BASE: {"Identity": "Bar Scroll fixture", "CanQuit": False, "CanRaise": False},
            PLAYER: {
                "CanControl": True,
                "CanPlay": True,
                "CanPause": True,
                "CanGoNext": True,
                "CanGoPrevious": True,
                "CanSeek": True,
                "PlaybackStatus": "Playing",
                "Position": dbus.Int64(15_000_000),
                "Metadata": dbus.Dictionary({
                    "mpris:trackid": dbus.ObjectPath("/org/mpris/MediaPlayer2/track/fixture"),
                    "mpris:length": dbus.Int64(90_000_000),
                    "xesam:title": "Fixture",
                }, signature="sv"),
            },
        }

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.properties.get(interface, {})

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        return self.properties[interface][name]

    @dbus.service.method(PLAYER)
    def Next(self):
        self.record("Next")

    @dbus.service.method(PLAYER)
    def Previous(self):
        self.record("Previous")

    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, offset):
        self.record(f"Seek {offset}")

    @staticmethod
    def record(action):
        with Path("media.log").open("a", encoding="utf-8") as log:
            log.write(action + "\n")


DBusGMainLoop(set_as_default=True)
fixture = MediaFixture(dbus.SessionBus())
Path("media.ready").touch()
GLib.MainLoop().run()
