machine.start()

machine.wait_for_console_text("dinit-initrd: switch_root to")
machine.wait_for_console_text("dinit-stage2: handing PID 1 to dinit")
machine.wait_for_console_text("dinit: boot service tree is up")

with subtest("turnstiled"):
    print(machine.succeed("dinitctl status turnstiled"))
    machine.succeed("grep -q pam_turnstile /etc/pam.d/su")

with subtest("login spawns a user dinit instance"):
    # opening a PAM session must make turnstiled start dinit --user
    machine.succeed("su - aohg -c 'sleep 20' >/tmp/su.log 2>&1 &")
    machine.wait_until_succeeds("test -S /run/user/1000/dinitctl", timeout=30)
    print(machine.succeed("dinitctl --socket-path /run/user/1000/dinitctl list"))
    machine.wait_until_succeeds("test -S /run/user/1000/bus", timeout=30)
    machine.succeed("dinitctl --socket-path /run/user/1000/dinitctl is-started dbus")
    print(machine.execute("dinitctl --socket-path /run/user/1000/dinitctl catlog dbus || true")[1])

with subtest("umbriel user services"):
    machine.succeed("test -f /etc/dinit/user/umbriel")
    machine.succeed("test -f /etc/dinit/user/umbriel-session")
    machine.succeed("grep -q UMBRIEL_DINIT_READY_FD /etc/dinit/user/umbriel")
    # start-umbriel probes the user manager exactly like this
    print(machine.succeed("su - aohg -c 'dinitctl --user list'"))

machine.shutdown()
