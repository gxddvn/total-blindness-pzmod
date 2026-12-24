#!/usr/bin/env python3
"""Run Project Zomboid on its own for tests and drive it from the terminal or as an MCP server. See README.md.

The game runs in a folder of its own (~/Zomboid-bridge, or PZBRIDGE_HOME): its own saves, settings and mods, no Steam,
no sound, and its window off the screen. The mod and the test kit are copied there from this checkout at each start.
Standard library only; macOS only.
"""
import argparse
import base64
import json
import os
import re
import secrets
import shutil
import signal
import socket
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CLASSES = ROOT / "build" / "pzbridge"
APP = Path.home() / "Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents"
HOME = Path(os.environ.get("PZBRIDGE_HOME", Path.home() / "Zomboid-bridge"))
SOCKET = HOME / "bridge.sock"
PID = HOME / "bridge.pid"
CONSOLES = HOME / "console.txt", HOME / "server-console.txt"
FILMS = HOME / "Films"
SECRET = Path.home() / "Zomboid-bridge" / "server.secret"  # the passwords of the server for tests, one for all
PORT = 26261  # not the game's own 16261, so that a server of the player's can run next to it
OWN = Path.home() / "Zomboid"  # the player's folder: read for the settings, never written
MODS = {
    "TotalBlindness": ROOT / "Contents" / "mods" / "TotalBlindness",
    "TotalBlindnessTestKit": ROOT / "tools" / "testkit" / "TotalBlindnessTestKit",
}
# The player's settings with these changes: it goes on without the focus, in a small window.
OPTIONS = {"focusloss": "false", "fullScreen": "false", "borderless": "false", "width": "1280", "height": "720",
           "showWelcomeMessage2": "false", "showSurvivalGuide": "false", "showFirstTimeSneakTutorial": "false",
           "showFirstTimeSearchTutorial": "false", "vsync": "false"}
SPOT = (10862, 10290, 0)  # open ground in Muldraugh
# No zombies but those a scene puts there; "Zombies": 6 (none at all) would stop the scenes from adding any.
SANDBOX = {"Zombies": 5, "ZombieConfig.PopulationMultiplier": 0.0}
CLOTHES = ["Base.Tshirt_WhiteTINT", "Base.Trousers_Denim", "Base.Shoes_Black"]


class GameError(Exception):
    pass


def running():
    """The process id of the game started here, or None. The number alone could belong to another program by now."""
    try:
        pid = int(PID.read_text())
    except (OSError, ValueError):
        return None
    command = subprocess.run(["ps", "-o", "command=", "-p", str(pid)], capture_output=True, text=True).stdout
    return pid if f"-Dpzbridge.socket={SOCKET}" in command else None


def ask(command, body="", timeout=90):
    """Sends one command to the running game and returns its answer."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.settimeout(timeout)
        try:
            s.connect(str(SOCKET))
        except OSError as error:
            raise GameError("the game is not running (pz.py up)") from error
        s.sendall((command + "\n" + body).encode())
        s.shutdown(socket.SHUT_WR)
        parts = []
        while chunk := s.recv(65536):
            parts.append(chunk)
    head, _, text = b"".join(parts).decode().partition("\n")
    if head != "OK":
        raise GameError(text or "no answer")
    return text


def wait_for(state, seconds):
    """Waits until the game is in a state (a class name, or its beginning); returns the status."""
    deadline = time.time() + seconds
    status = "nothing"
    while time.time() < deadline:
        if running() is None:
            raise GameError("the game has ended; the end of its log:\n" + log(25))
        try:
            status = ask("status")
            if status.startswith("state " + state):
                return status
        except GameError:
            pass
        time.sleep(0.5)
    raise GameError(f"no {state} in {seconds} s; now: {status}")


def log(lines=60, only=None):
    """The end of the game's log; with `only`, the lines matching that regular expression."""
    files = [f for f in CONSOLES if f.exists()]
    if not files:
        return ""
    text = max(files, key=lambda f: f.stat().st_mtime).read_text(errors="replace").splitlines()
    if only:
        text = [line for line in text if re.search(only, line)]
    return "\n".join(text[-lines:])


def compile_bridge():
    source, target = HERE / "PzBridge.java", CLASSES / "PzBridge.class"
    if not target.exists() or target.stat().st_mtime < source.stat().st_mtime:
        CLASSES.mkdir(parents=True, exist_ok=True)
        subprocess.run(["javac", "--release", "17", "-Xlint:-options", "-cp", APP / "Java" / "projectzomboid.jar",
                        "-d", CLASSES, source], check=True)
    source, target = HERE / "encode.swift", CLASSES / "encode"
    if not target.exists() or target.stat().st_mtime < source.stat().st_mtime:
        subprocess.run(["swiftc", "-O", source, "-o", target], check=True, stderr=subprocess.DEVNULL)


def prepare(changes):
    """The game's folder: settings from the player's own, and the mods of this checkout copied and switched on.
    Copied, not linked: with a link the check of the mods between a server and its clients fails (NetChecksum)."""
    HOME.mkdir(mode=0o700, exist_ok=True)
    mods = HOME / "mods"
    mods.mkdir(exist_ok=True)
    for name, source in MODS.items():
        copy = mods / name
        if copy.is_symlink():
            copy.unlink()
        elif copy.exists():
            shutil.rmtree(copy)
        shutil.copytree(source, copy)
    on = "".join(f"    mod = {name},\n" for name in MODS)
    (mods / "default.txt").write_text("VERSION = 1,\n\nmods\n{\n" + on + "}\n\nmaps\n{\n}\n")
    marker = OWN / "mods" / "reset-mods-42_00.txt"
    if marker.exists():
        shutil.copy(marker, mods / marker.name)
    lines = (OWN / "options.ini").read_text().splitlines()
    options = {**OPTIONS, **changes}
    kept = [line for line in lines if line.partition("=")[0] not in options]
    (HOME / "options.ini").write_text("\n".join(kept + [f"{k}={v}" for k, v in options.items()]) + "\n")


def start(java_options, options):
    """Starts the game's Java with the bridge in front."""
    SOCKET.unlink(missing_ok=True)
    java = APP / "PlugIns" / ("jre-aarch64" if os.uname().machine == "arm64" else "jre-x86_64") / "Contents/Home/bin/java"
    command = [java, "-Djava.awt.headless=true", "--enable-native-access=ALL-UNNAMED",
               "--add-exports=java.base/jdk.internal.misc=ALL-UNNAMED", "-Dzomboid.steam=0", "-Dzomboid.znetlog=1",
               "-Xmx3072m", "-XX:+UseZGC", "-XX:-OmitStackTraceInFastThrow", "-Djava.library.path=.",
               f"-Dpzbridge.socket={SOCKET}", *java_options, "-cp", f"projectzomboid.jar:{CLASSES}", "PzBridge",
               f"-cachedir={HOME}", "-nosteam", *options]
    with open(HOME / "java.log", "w") as out:
        game = subprocess.Popen(command, cwd=APP / "Java", stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                start_new_session=True)
    PID.write_text(str(game.pid))


def up(show=False, sound=False, debug=False, film=False, language=None):
    """Starts the game. `sound`: from the speakers. `film`: 1920x1080, with the sound kept for the recordings only."""
    if running():
        return "already running; " + ask("status")
    compile_bridge()
    prepare({"language": language} if language else {})
    start(["-XstartOnFirstThread", f"-Dpzbridge.show={str(show).lower()}",
           f"-Dpzbridge.mute={str(film and not sound).lower()}", f"-Dpzbridge.encoder={CLASSES / 'encode'}"],
          ["-novoip"] + ([] if sound or film else ["-nosound"]) + (["-debug"] if debug else []))
    status = wait_for("MainScreenState", 180)
    if film:
        ask("size 1920 1080")  # wider than the screen of a MacBook: a window can only be asked for it once it is there
        time.sleep(1)
        status = ask("status")
    return status


def down():
    pid = running()
    if pid is None:
        return "not running"
    os.kill(pid, signal.SIGTERM)
    for _ in range(40):
        try:
            os.waitpid(pid, os.WNOHANG)  # when this very process started it
        except ChildProcessError:
            pass
        if running() is None:
            return "stopped"
        time.sleep(0.25)
    os.kill(pid, signal.SIGKILL)
    return "killed: it did not stop in 10 s"


def secret():
    """The password of the server for tests, for its admin and its players: made here, kept in a file, never shown."""
    if not SECRET.exists():
        SECRET.parent.mkdir(mode=0o700, exist_ok=True)
        SECRET.touch(mode=0o600)
        SECRET.write_text(secrets.token_hex(16))
    return SECRET.read_text()


def serve(sandbox=None, settings=None, new=False):
    """Starts the game's dedicated server for this computer alone (127.0.0.1): no Steam, not public, no router asked."""
    if running():
        return "already running; " + ask("status")
    compile_bridge()
    prepare({})
    folder = HOME / "Server"
    folder.mkdir(exist_ok=True)
    if new:
        for old in (HOME / "Saves" / "Multiplayer" / "bridge", HOME / "db"):
            shutil.rmtree(old, ignore_errors=True)
    ini = {"Mods": ";".join(MODS), "Map": "Muldraugh, KY", "DefaultPort": PORT, "UDPPort": PORT + 1, "Public": "false",
           "UPnP": "false", "Open": "true", "Password": secret(), "RCONPassword": "", "DiscordEnable": "false",
           "PauseEmpty": "true", "SafetySystem": "false", "VoiceEnable": "false", "BackupsOnStart": "false",
           "SpawnPoint": ",".join(map(str, SPOT)), **(settings or {})}
    (folder / "bridge.ini").touch(mode=0o600)
    (folder / "bridge.ini").write_text("".join(f"{k}={v}\n" for k, v in ini.items()))
    tables = {"VERSION": 6}
    for name, value in {**SANDBOX, **(sandbox or {})}.items():
        table, _, option = name.rpartition(".")
        (tables.setdefault(table, {}) if table else tables)[option] = value
    (folder / "bridge_SandboxVars.lua").write_text(f"SandboxVars = {lua_value(tables)}\n")
    start(["-Dpzbridge.server=true"], ["-servername", "bridge", "-ip", "127.0.0.1", "-port", str(PORT), "-udpport",
                                       str(PORT + 1), "-adminpassword", secret()])
    return wait_for("Server", 240)


def join(user):
    """From the main menu onto the server for tests, with a new character if this user has none there."""
    ask("lua", f"""ConnectToServer.instance:connect(MainScreen.instance.multiplayer, "bridge", {lua_value(user)},
        {lua_value(secret())}, "127.0.0.1", "", "{PORT}", {lua_value(secret())}, false, true, 1)""")
    for _ in range(240):
        now = ask("lua", """local connecting = ConnectToServer.instance
            if connecting.failMessage then return "failed: " .. tostring(connecting.failMessage) end
            local main = MainScreen.instance
            if (MapSpawnSelect.instance:getIsVisible() or main.charCreationProfession:getIsVisible()) and isClient() then
                MapSpawnSelect.instance:setVisible(false)
                main.charCreationProfession:setVisible(false)
                MapSpawnSelect.instance:useDefaultSpawnRegion()
                main.desc = SurvivorFactory.CreateSurvivor()
                getWorld():setMap("Muldraugh, KY")
                GameWindow.doRenderEvent(false)
                forceChangeState(LoadingQueueState.new())
                return "loading"
            end
            return "connecting" """) if ask("status").startswith("state MainScreenState") else "loading"
        if now.startswith("failed"):
            raise GameError(now)
        if now == "loading":
            return enter()
        time.sleep(0.5)
    raise GameError("no connection in 2 min")


def lua_value(value):
    if isinstance(value, dict):
        return "{ " + ", ".join(f"[{lua_value(k)}] = {lua_value(v)}" for k, v in value.items()) + " }"
    if isinstance(value, bool):
        return str(value).lower()
    return json.dumps(value) if isinstance(value, str) else str(value)


def world(spot=SPOT, sandbox=None):
    """A new world with a new character, up to the moment they can act."""
    name = time.strftime("bridge-%Y%m%d-%H%M%S")
    spec = {"name": name, "x": spot[0], "y": spot[1], "z": spot[2], "sandbox": {**SANDBOX, **(sandbox or {})}}
    ask("lua", f"local spec = {lua_value(spec)}\n" + (HERE / "new_world.lua").read_text())
    status = enter()
    ask("lua", f"""for _, name in ipairs({{ {", ".join(map(lua_value, CLOTHES))} }}) do
        local item = getPlayer():getInventory():AddItem(name)
        getPlayer():setWornItem(item:getBodyLocation(), item)
    end
    getPlayer():resetModelNextFrame()
    getPlayerInfoPanel(0):close() -- the character window opens by itself in a new world
    getPlayer():teleportTo({spot[0]}.5, {spot[1]}.5, {spot[2]}) -- the game may have chosen another place""")
    time.sleep(2)  # the ground there loads
    return name + ": " + status


def enter():
    """From the loading screen into the world."""
    wait_for("GameLoadingState (waiting", 240)
    ask("start")
    return wait_for("IngameState", 60)


def load(name, copy=False):
    """Continues a Sandbox save of the bridge's folder; with `copy`, a fresh copy of the player's save of that name,
    with the bridge's mods switched on in it."""
    target = HOME / "Saves" / "Sandbox" / name
    if copy:
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(OWN / "Saves" / "Sandbox" / name, target)
    if not target.exists():
        raise GameError(f"no save {name}")
    # A world the bridge made has no mods in its list, and without the mod its character cannot be loaded.
    shutil.copy(HOME / "mods" / "default.txt", target / "mods.txt")
    try:
        ask("lua", f"""MainScreen.continueLatestSave('Sandbox', {lua_value(name)})
        local question = MainScreen.instance.checkSavefileModal
        if question ~= nil then -- a save of an older version: convert it
            question:destroy()
            MainScreen.instance.checkSavefileModal = nil
            MainScreen.continueLatestSaveAux(false, false)
        end""")
    except GameError as error:
        if "lua was reset" not in str(error): # the save's mods differ from the menu's: the game reloads Lua and goes on
            raise
    return name + ": " + enter()


def menu():
    """Saves the world and leaves it for the main menu."""
    if "IngameState" not in ask("status"): # quitting while a world loads breaks the game until it is restarted
        raise GameError("no world is open")
    ask("lua", "getCore():quit()")
    return wait_for("MainScreenState", 60)


def shot(name=None):
    """A picture of the game's window, by the game itself. Returns the file."""
    name = name or time.strftime("shot-%H%M%S")
    path = HOME / "Screenshots" / (name + ".png")
    path.unlink(missing_ok=True)
    ask("shot " + path.name)
    size = -1
    for _ in range(100):
        if path.exists() and path.stat().st_size == size > 0:
            return path
        size = path.stat().st_size if path.exists() else -1
        time.sleep(0.1)
    raise GameError("no picture in 10 s")


def record(name, fps=60):
    """Starts filming the window; cut() ends it."""
    FILMS.mkdir(exist_ok=True)
    (HOME / "film").write_text(name)
    return ask(f"record {FILMS / (name + '.mov')} {fps}")


def cut():
    """Ends the film: Films/<name>.mp4, with the game's sound if the game runs with `up --film`."""
    words = ask("cut")
    name = (HOME / "film").read_text()
    pictures, film, sound = FILMS / (name + ".mov"), FILMS / (name + ".mp4"), FILMS / "fmodoutput.wav"
    delay = words.rpartition("sound ")[2]
    if delay == "none":
        pictures.rename(film)
    else:
        subprocess.run([CLASSES / "encode", "join", pictures, sound, delay, film], check=True, capture_output=True)
        pictures.unlink()
        sound.unlink()
    return f"{film}\n{words}"


def tool(description, required=(), **properties):
    return {"description": description, "inputSchema": {
        "type": "object", "properties": {k: {"type": t, "description": d} for k, (t, d) in properties.items()},
        "required": list(required)}}


HOW = ("string", "tap (the default), down, up, or milliseconds to hold")
TOOLS = {
    "pz_up": tool("Start Project Zomboid for tests, off the screen, up to its main menu.",
                  show=("boolean", "leave its window on the screen"), debug=("boolean", "the game's own debug mode"),
                  film=("boolean", "1920x1080, and the sound kept for the recordings"),
                  language=("string", "EN or UA; the player's by default")),
    "pz_down": tool("Stop the game started by pz_up."),
    "pz_status": tool("What the game is doing."),
    "pz_world": tool("Make a new world with a new character and enter it (from the main menu).",
                     x=("integer", "map square"), y=("integer", "map square"), z=("integer", "floor"),
                     sandbox=("object", "sandbox options: name to value")),
    "pz_load": tool("Continue a Sandbox save of the bridge's folder (from the main menu).", ["name"],
                    name=("string", "the save"), copy=("boolean", "a fresh copy of the player's own save of that name")),
    "pz_menu": tool("Save the world and leave it for the main menu."),
    "pz_lua": tool("Run Lua in the game, on its own thread; `return` gives the answer.", ["code"],
                   code=("string", "the code")),
    "pz_shot": tool("A picture of the game's window.", name=("string", "the file's name, without .png")),
    "pz_record": tool("Start filming the game's window.", ["name"], name=("string", "the film's name"),
                      fps=("integer", "60 by default")),
    "pz_cut": tool("End the film; answers with its file."),
    "pz_key": tool("Press a key in the game.", ["name"], name=("string", "w, shift, escape, f1, ..."), how=HOW),
    "pz_mouse": tool("Move the game's cursor (window pixels).", ["x", "y"], x=("integer", ""), y=("integer", "")),
    "pz_button": tool("Press a mouse button in the game.", ["which"], which=("string", "left or right"), how=HOW),
    "pz_log": tool("The end of the game's log.", lines=("integer", "how many, 60 by default"),
                   only=("string", "a regular expression the lines must match")),
}


def call(name, a):
    """Runs one tool of the MCP server and returns the content of its answer."""
    if name == "pz_shot":
        path = shot(a.get("name"))
        return [{"type": "image", "mimeType": "image/png", "data": base64.b64encode(path.read_bytes()).decode()},
                {"type": "text", "text": str(path)}]
    if name == "pz_up":
        text = up(a.get("show", False), False, a.get("debug", False), a.get("film", False), a.get("language"))
    elif name == "pz_down":
        text = down()
    elif name == "pz_status":
        text = ask("status")
    elif name == "pz_world":
        text = world((a.get("x", SPOT[0]), a.get("y", SPOT[1]), a.get("z", SPOT[2])), a.get("sandbox"))
    elif name == "pz_load":
        text = load(a["name"], a.get("copy", False))
    elif name == "pz_menu":
        text = menu()
    elif name == "pz_lua":
        text = ask("lua", a["code"])
    elif name == "pz_record":
        text = record(a["name"], a.get("fps", 60))
    elif name == "pz_cut":
        text = cut()
    elif name == "pz_key":
        text = ask(f"key {a['name']} {a.get('how', 'tap')}")
    elif name == "pz_mouse":
        text = ask(f"mouse {a['x']} {a['y']}")
    elif name == "pz_button":
        text = ask(f"button {a['which']} {a.get('how', 'tap')}")
    elif name == "pz_log":
        text = log(a.get("lines", 60), a.get("only"))
    else:
        raise GameError("no tool " + name)
    return [{"type": "text", "text": text}]


def mcp():
    """The MCP server: JSON-RPC, one message a line, on the standard streams."""
    for line in sys.stdin:
        if not line.strip():
            continue
        message = json.loads(line)
        if "id" not in message:
            continue  # a notification
        method, params = message.get("method"), message.get("params") or {}
        answer = {"jsonrpc": "2.0", "id": message["id"]}
        if method == "initialize":
            answer["result"] = {"protocolVersion": params.get("protocolVersion", "2025-06-18"),
                                "capabilities": {"tools": {}}, "serverInfo": {"name": "pzbridge", "version": "1"}}
        elif method == "tools/list":
            answer["result"] = {"tools": [{"name": name, **spec} for name, spec in TOOLS.items()]}
        elif method == "tools/call":
            try:
                answer["result"] = {"content": call(params["name"], params.get("arguments") or {})}
            except (GameError, OSError, KeyError, subprocess.CalledProcessError) as error:
                answer["result"] = {"content": [{"type": "text", "text": f"{type(error).__name__}: {error}"}],
                                    "isError": True}
        elif method == "ping":
            answer["result"] = {}
        else:
            answer["error"] = {"code": -32601, "message": f"no method {method}"}
        print(json.dumps(answer), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("up", help="start the game, up to its main menu")
    p.add_argument("--show", action="store_true", help="leave its window on the screen")
    p.add_argument("--sound", action="store_true")
    p.add_argument("--debug", action="store_true", help="the game's own debug mode")
    p.add_argument("--film", action="store_true", help="1920x1080, and the sound kept for the recordings")
    p.add_argument("--language", help="the game's language, EN or UA (default: the player's)")
    sub.add_parser("down", help="stop it")
    sub.add_parser("status")
    p = sub.add_parser("world", help="a new world with a new character")
    p.add_argument("--at", type=int, nargs=3, default=SPOT, metavar=("X", "Y", "Z"))
    p.add_argument("--set", action="append", default=[], metavar="OPTION=VALUE", help="a sandbox option")
    p = sub.add_parser("serve", help="start the dedicated server instead of the game (README: Multiplayer)")
    p.add_argument("--set", action="append", default=[], metavar="OPTION=VALUE", help="a sandbox option")
    p.add_argument("--ini", action="append", default=[], metavar="NAME=VALUE", help="a setting of the server")
    p.add_argument("--new", action="store_true", help="forget its world and players")
    p = sub.add_parser("join", help="enter the server for tests from the main menu")
    p.add_argument("user")
    p = sub.add_parser("load", help="continue a Sandbox save of the bridge's folder")
    p.add_argument("name")
    p.add_argument("--copy", action="store_true", help="a fresh copy of the player's own save of that name")
    sub.add_parser("menu", help="save the world and leave it for the main menu")
    p = sub.add_parser("lua", help="run Lua in the game; `return` gives the answer")
    p.add_argument("code", help="the code, or @file")
    p = sub.add_parser("shot", help="a picture of the game's window")
    p.add_argument("name", nargs="?")
    p = sub.add_parser("record", help="start filming the window")
    p.add_argument("name")
    p.add_argument("--fps", type=int, default=60)
    sub.add_parser("cut", help="end the film")
    p = sub.add_parser("key", help="a key of the game's keyboard")
    p.add_argument("name")
    p.add_argument("how", nargs="?", default="tap", help="tap, down, up, or milliseconds to hold")
    p = sub.add_parser("mouse", help="move the game's cursor")
    p.add_argument("x", type=int)
    p.add_argument("y", type=int)
    p = sub.add_parser("button", help="a button of the game's mouse")
    p.add_argument("which", choices=["left", "right"])
    p.add_argument("how", nargs="?", default="tap")
    p = sub.add_parser("log", help="the end of the game's log")
    p.add_argument("lines", type=int, nargs="?", default=60)
    p.add_argument("--only", help="a regular expression")
    sub.add_parser("show", help="put the window on the screen")
    sub.add_parser("hide", help="take it off")
    sub.add_parser("mcp", help="serve the same commands to an MCP client")
    a = parser.parse_args()
    try:
        if a.command == "mcp":
            mcp()
        elif a.command == "up":
            print(up(a.show, a.sound, a.debug, a.film, a.language))
        elif a.command == "down":
            print(down())
        elif a.command == "serve":
            sandbox = {k: json.loads(v) for k, _, v in (item.partition("=") for item in a.set)}
            print(serve(sandbox, dict(item.split("=", 1) for item in a.ini), a.new))
        elif a.command == "join":
            print(join(a.user))
        elif a.command == "world":
            sandbox = {k: json.loads(v) for k, _, v in (item.partition("=") for item in a.set)}
            print(world(tuple(a.at), sandbox))
        elif a.command == "load":
            print(load(a.name, a.copy))
        elif a.command == "menu":
            print(menu())
        elif a.command == "lua":
            print(ask("lua", Path(a.code[1:]).read_text() if a.code.startswith("@") else a.code))
        elif a.command == "shot":
            print(shot(a.name))
        elif a.command == "record":
            print(record(a.name, a.fps))
        elif a.command == "cut":
            print(cut())
        elif a.command == "key":
            print(ask(f"key {a.name} {a.how}"))
        elif a.command == "mouse":
            print(ask(f"mouse {a.x} {a.y}"))
        elif a.command == "button":
            print(ask(f"button {a.which} {a.how}"))
        elif a.command == "log":
            print(log(a.lines, a.only))
        else:
            print(ask(a.command))
    except GameError as error:
        sys.exit(f"ERROR: {error}")


if __name__ == "__main__":
    main()
