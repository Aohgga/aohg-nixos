machine.start()

machine.wait_for_console_text("dinit-initrd: switch_root to")
machine.wait_for_console_text("dinit-stage2: handing PID 1 to dinit")
machine.wait_for_console_text("dinit: boot service tree is up")

with subtest("turnstiled"):
    print(machine.succeed("dinitctl status turnstiled"))
    machine.succeed("grep -q pam_turnstile /etc/pam.d/su")

with subtest("login spawns a user dinit instance"):
    # opening a PAM session must make turnstiled start dinit --user
    machine.succeed("su - tester -c 'sleep 20' >/tmp/su.log 2>&1 &")
    machine.wait_until_succeeds("test -S /run/user/1000/dinitctl", timeout=30)
    print(machine.succeed("dinitctl --socket-path /run/user/1000/dinitctl list"))
    machine.wait_until_succeeds("test -S /run/user/1000/bus", timeout=30)
    machine.succeed("dinitctl --socket-path /run/user/1000/dinitctl is-started dbus")
    print(machine.execute("dinitctl --socket-path /run/user/1000/dinitctl catlog dbus || true")[1])

machine.shutdown()
