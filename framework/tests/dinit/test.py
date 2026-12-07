machine.start()

machine.wait_for_console_text("dinit-initrd: switch_root to")
machine.wait_for_console_text("dinit-stage2: handing PID 1 to dinit")
machine.wait_for_console_text("dinit: boot service tree is up")

with subtest("dinit is PID 1"):
    print("PID 1:", machine.succeed("cat /proc/1/comm").strip())
    machine.succeed("! grep -lqx finit /proc/[0-9]*/comm")

with subtest("finit is gone"):
    machine.fail("command -v finit")

with subtest("core services"):
    for svc in ["tmpfiles", "mdevd", "dbusd", "getty-ttyS0"]:
        print(machine.succeed(f"dinitctl status {svc}"))
    machine.succeed("test -S /run/dbus/system_bus_socket")
    machine.succeed(
        "dbus-send --system --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.ListNames"
    )
    print(machine.succeed("dinitctl list"))

with subtest("console getty"):
    # agetty already has the tty as stdin/stdout/stderr and is running the
    # configured login program.  (the login prompt has no trailing newline,
    # which the test driver's line-based console matcher cannot see.)
    machine.succeed("dinitctl is-started getty-ttyS0")
    machine.succeed("pgrep -x agetty")
    print(machine.succeed("ls -l /proc/$(pgrep -x agetty)/fd/0"))

machine.shutdown()
