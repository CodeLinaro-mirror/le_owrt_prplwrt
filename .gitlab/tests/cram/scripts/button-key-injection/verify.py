#!/usr/bin/env python3
"""Check that each injected key reaches only its button's Pressed action."""

import json
import os
import re
import shlex
import signal
import struct
import subprocess
import time

remote_command = shlex.split(os.environ["CRAM_REMOTE_COMMAND"])
buttons = {
    "Reset": (0x0198, "Buttons.Button.1.Event.1.", "InjectionResetPress"),
    "WPS": (0x0211, "Buttons.Button.2.Event.1.", "InjectionWpsPress"),
}
marker = 22222
message = {"parameters": {"Min": marker}}


# Run the same SSH command as the other Cram tests.
def remote(command):
    return subprocess.check_output(
        [*remote_command, command], text=True, timeout=20
    ).strip()


def cli(expression, query=False):
    options = " --less --json " if query else " "
    output = remote("ba-cli" + options + shlex.quote(expression))
    if not query:
        return output
    data = json.loads(output)
    if not isinstance(data, list) or len(data) != 1 or not isinstance(data[0], dict):
        raise RuntimeError(f"Unexpected readback for {expression}: {output}")
    return data[0]


def events():
    result = {}
    for number in (1, 2):
        path = f"Buttons.Button.{number}.Event."
        result.update(
            {
                key: fields
                for key, fields in cli(path + "?", query=True).items()
                if re.fullmatch(re.escape(path) + r"[0-9]+\.", key)
            }
        )
    return result


def actions():
    return {
        fields["Alias"]: fields
        for path, fields in cli("Buttons.Action.?", query=True).items()
        if re.fullmatch(r"Buttons\.Action\.[0-9]+\.", path)
    }


def action_ref(alias):
    return f"Buttons.Action.{alias}"


# Require a matching enable state for every event in the snapshot.
def check_events(original, enabled):
    data = events()
    enables = {path: fields["Enable"] for path, fields in data.items()}
    if enables != {path: int(path in enabled) for path in original}:
        raise RuntimeError(f"Unexpected event enable state: {enables}")
    return data


def disable_events(original):
    for number in (1, 2):
        cli(f"Buttons.Button.{number}.Event.*.Enable=0")
    return check_events(original, ())


def check_markers(data):
    current_actions = actions()
    for _, path, alias in buttons.values():
        event = data[path]
        action = current_actions[alias]
        if (event["Type"], event["ActionsReference"], event["Min"]) != (
            "Pressed",
            action_ref(alias),
            0,
        ):
            raise RuntimeError(f"Unexpected marker event {path}: {event}")
        if (action["Object"], action["Method"], json.loads(action["Message"])) != (
            path,
            "Set",
            message,
        ):
            raise RuntimeError(f"Unexpected marker action {alias}: {action}")


# Linux prints key bitmap words most significant word first.
def key_node(devices, code, word_bits):
    owners = []
    word, bit = divmod(code, word_bits)
    for block in devices.split("\n\n"):
        bitmap = re.search(r"^B: KEY=(.+)$", block, re.M)
        handlers = re.search(r"^H: Handlers=(.*)$", block, re.M)
        if bitmap and handlers:
            words = bitmap[1].split()[::-1]
            if word < len(words) and int(words[word], 16) & (1 << bit):
                owners.extend(re.findall(r"\bevent[0-9]+\b", handlers[1]))
    if len(owners) != 1:
        raise RuntimeError(f"Expected one input device for key 0x{code:04x}: {owners}")
    return "/dev/input/" + owners[0]


def inject(layout, code, node):
    frame = b"".join(
        layout.pack(*event)
        for event in ((1, code, 1), (0, 0, 0), (1, code, 0), (0, 0, 0))
    )
    octal = "".join(f"\\{byte:03o}" for byte in frame)
    # Stage one record so dd gets a full block even if a pipe read would be short.
    result = remote(
        "set -eu; payload=$(mktemp); trap 'rm -f \"$payload\"' EXIT; "
        f"printf '{octal}' > \"$payload\"; "
        f'test "$(wc -c < "$payload")" -eq {len(frame)}; '
        f'dd if="$payload" of={node} bs={len(frame)} count=1 2>&1'
    )
    if "1+0 records out" not in result.splitlines():
        raise RuntimeError(f"Incomplete input write to {node}: {result}")


# Restore the original bindings while their events are disabled.
def restore(original):
    disable_events(original)
    for _, path, _ in buttons.values():
        saved = original[path]
        for field in ("ActionsReference", "Min", "Max", "Timeout"):
            cli(f"{path}{field}={json.dumps(saved[field])}")
    current_actions = actions()
    for _, _, alias in buttons.values():
        if alias in current_actions:
            cli(action_ref(alias) + ".-")
    if events() != {path: dict(fields, Enable=0) for path, fields in original.items()}:
        raise RuntimeError(
            "Event configuration differs from the snapshot before re-enable"
        )
    for number in (1, 2):
        cli(f"Buttons.Button.{number}.Event.*.Enable=1")
    current_actions = actions()
    if events() != original or any(
        alias in current_actions for _, _, alias in buttons.values()
    ):
        raise RuntimeError("Button configuration was not fully restored")


# Establish the fixture, then check delivery for each physical key.
def test_buttons():
    statuses = cli("Buttons.Button.*.Status?", query=True)
    if statuses != {f"Buttons.Button.{n}.": {"Status": "Released"} for n in (1, 2)}:
        raise RuntimeError(f"Expected two released buttons: {statuses}")

    arch = remote("uname -m")
    word_bits = {"aarch64": 64, "x86_64": 64, "armv7l": 32, "armv8l": 32}.get(arch)
    if word_bits is None:
        raise RuntimeError(f"Unsupported input_event architecture: {arch}")
    layout = struct.Struct("<16xHHi" if word_bits == 64 else "<8xHHi")
    devices = remote("cat /proc/bus/input/devices")
    nodes = {
        name: key_node(devices, code, word_bits)
        for name, (code, _, _) in buttons.items()
    }

    original = events()
    pressed = {path for _, path, _ in buttons.values()}
    required = pressed | {"Buttons.Button.1.Event.2.", "Buttons.Button.1.Event.3."}
    if not required <= original.keys() or any(
        fields["Enable"] != 1 for fields in original.values()
    ):
        raise RuntimeError(f"Expected the default enabled button events: {original}")
    current_actions = actions()
    if any(alias in current_actions for _, _, alias in buttons.values()):
        raise RuntimeError("A temporary marker action already exists")
    try:
        # Disable all events and read back their state before changing bindings.
        disabled = disable_events(original)

        # Bind and verify the harmless Pressed markers while events are disabled.
        escaped_message = json.dumps(json.dumps(message, separators=(",", ":")))
        escaped_message = escaped_message.replace("{", r"\{").replace("}", r"\}")
        for _, path, alias in buttons.values():
            if disabled[path]["Type"] != "Pressed":
                raise RuntimeError(f"{path} is not a Pressed event")
            cli(
                f'Buttons.Action.+{{Alias="{alias}",Name="{alias}",Object="{path}",'
                f'Method="Set",Message={escaped_message}}}'
            )
            cli(f'{path}ActionsReference="{action_ref(alias)}"')
            cli(f"{path}Min=0")
        check_markers(check_events(original, ()))

        # Enable only the Pressed markers and verify them before each write.
        for path in sorted(pressed):
            cli(f"{path}Enable=1")

        for name, (code, path, _) in buttons.items():
            check_markers(check_events(original, pressed))
            inject(layout, code, nodes[name])
            time.sleep(2)
            data = events()
            after = {
                button: data[event]["Min"] for button, (_, event, _) in buttons.items()
            }
            expected = {button: marker if button == name else 0 for button in buttons}
            if after != expected:
                raise RuntimeError(
                    f"{name}: key 0x{code:04x} on {nodes[name]}: "
                    f"expected markers {expected}, got {after}"
                )
            print(f"{name}: only its Pressed marker changed")
            cli(f"{path}Min=0")
    finally:
        # Restore the saved event configuration on success or failure.
        restore(original)


# Let the finally block run when the test receives a catchable signal.
def interrupted(signum, _frame):
    raise SystemExit(128 + signum)


signal.signal(signal.SIGTERM, interrupted)
signal.signal(signal.SIGHUP, interrupted)
try:
    test_buttons()
except BaseException:
    print("/proc/bus/input/devices:")
    try:
        print(remote("cat /proc/bus/input/devices"))
        for line in cli("Buttons.Button.?").splitlines():
            if re.match(r"^Buttons\.Button\.\d+\.Device=", line.strip()):
                print(line.strip())
    except (OSError, subprocess.SubprocessError) as error:
        print(f"Could not collect button diagnostics: {error}")
    raise
