machine.start()

machine.wait_for_console_text("dinit-initrd: switch_root to")
machine.wait_for_console_text("dinit-stage2: handing PID 1 to dinit")
machine.wait_for_console_text("dinit: boot service tree is up")

with subtest("dinit is PID 1"):
    print("PID 1:", machine.succeed("cat /proc/1/comm").strip())
    machine.succeed("! grep -lqx finit /proc/[0-9]*/comm")
    machine.fail("command -v finit")

with subtest("desktop stack"):
    for svc in ["dbusd", "polkitd", "seatd", "greetd", "accounts-daemon"]:
        print(machine.succeed(f"dinitctl status {svc}"))
    machine.succeed("test -S /run/dbus/system_bus_socket")
    machine.succeed("test -S /run/seatd.sock")
    machine.succeed("pgrep -x greetd")
    machine.succeed("pgrep -x seatd")
    print(machine.succeed("dinitctl list"))

machine.shutdown()
