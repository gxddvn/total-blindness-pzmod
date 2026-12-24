import java.io.*;
import java.lang.reflect.*;
import java.net.StandardProtocolFamily;
import java.net.UnixDomainSocketAddress;
import java.nio.*;
import java.nio.channels.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.nio.file.attribute.PosixFilePermissions;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import org.lwjgl.glfw.*;
import org.lwjgl.opengl.GL11;
import org.lwjgl.opengl.GL12;
import org.lwjgl.PointerBuffer;
import org.lwjgl.system.JNI;
import org.lwjgl.system.MemoryStack;
import org.lwjgl.system.MemoryUtil;
import org.lwjgl.system.macosx.*;

/**
 * Starts Project Zomboid and answers commands about it on a Unix socket, for tests (tools/pzbridge/README.md).
 *
 * It is a main class of its own in front of the game's: no file of the game is changed or replaced. Commands run where
 * the game itself runs them: Lua through MainThread's queue, the window and its input through RenderThread's queue.
 * Keys and buttons go to the game window's own view inside this process, so the computer's keyboard and mouse are never
 * touched. macOS only.
 *
 * With pzbridge.server it starts the dedicated server instead, which has no window and no queue of its own: there the
 * commands (status and lua only) run in a function the bridge adds to the server's OnTickEvenPaused.
 *
 * A request is text up to the end of the stream: the command and its arguments on the first line, then a body.
 * The answer starts with a line "OK" or "ERR".
 */
public final class PzBridge {
    private static final long WAIT_SECONDS = 60;
    private static final int CG_FLAGS_CHANGED = 12;
    private static final int ACCESSORY = 1;                  // NSApplicationActivationPolicyAccessory: no Dock icon
    private static final long KEEP_AWAKE = 0xFF00FFFFFFL;    // NSActivityUserInitiated and LatencyCritical: no App Nap
    private static final Map<String, Integer> KEYS = new HashMap<>();
    private static final Map<String, Long> MODIFIERS = new HashMap<>();
    private static final boolean SERVER = Boolean.getBoolean("pzbridge.server");
    private static final Queue<Runnable> forServer = new ConcurrentLinkedQueue<>();
    private static volatile boolean serverReady = false;
    private static long held = 0; // the flags of the modifier keys now down

    static {
        String row = "a0 s1 d2 f3 h4 g5 z6 x7 c8 v9 b11 q12 w13 e14 r15 y16 t17 1:18 2:19 3:20 4:21 6:22 5:23 =:24 9:25 "
            + "7:26 -:27 8:28 0:29 ]:30 o31 u32 [:33 i34 p35 return:36 l37 j38 k40 ;:41 ,:43 /:44 n45 m46 .:47 tab:48 "
            + "space:49 `:50 backspace:51 escape:53 cmd:55 shift:56 capslock:57 alt:58 ctrl:59 f5:96 f6:97 f7:98 f3:99 "
            + "f8:100 f9:101 f11:103 f10:109 f12:111 home:115 pageup:116 delete:117 f4:118 end:119 f2:120 pagedown:121 "
            + "f1:122 left:123 right:124 down:125 up:126";
        for (String entry : row.split(" ")) {
            int cut = entry.indexOf(':', 1);
            KEYS.put(cut > 0 ? entry.substring(0, cut) : entry.substring(0, 1),
                Integer.parseInt(entry.substring(cut > 0 ? cut + 1 : 1)));
        }
        MODIFIERS.put("shift", 0x20002L);
        MODIFIERS.put("ctrl", 0x40001L);
        MODIFIERS.put("alt", 0x80020L);
        MODIFIERS.put("cmd", 0x100008L);
    }

    public static void main(String[] args) throws Throwable {
        Path socket = Paths.get(System.getProperty("pzbridge.socket"));
        Thread thread = new Thread(() -> serve(socket), "PzBridge");
        thread.setDaemon(true);
        thread.start();
        if (SERVER) {
            Thread hook = new Thread(PzBridge::hookServer, "PzBridge hook");
            hook.setDaemon(true);
            hook.start();
        } else if (!Boolean.getBoolean("pzbridge.show")) {
            Thread hider = new Thread(PzBridge::hideWhenOpen, "PzBridge window");
            hider.setDaemon(true);
            hider.start();
        }
        if (Boolean.getBoolean("pzbridge.mute")) {
            Thread silencer = new Thread(PzBridge::silenceWhenReady, "PzBridge silence");
            silencer.setDaemon(true);
            silencer.start();
        }
        try {
            type(SERVER ? "zombie.network.GameServer" : "zombie.gameStates.MainScreenState").getMethod("main", String[].class).invoke(null, (Object) args);
        } catch (InvocationTargetException e) {
            throw e.getCause();
        }
    }

    // The game by reflection: its classes are for a newer Java than the one this is compiled with ---------------------

    private static Class<?> type(String name) throws ClassNotFoundException {
        return Class.forName(name);
    }

    private static Object field(String owner, String name, Object of) throws Exception {
        Field field = type(owner).getDeclaredField(name);
        field.setAccessible(true);
        return field.get(of);
    }

    private static Object call(String owner, String name) throws Exception {
        return type(owner).getMethod(name).invoke(null);
    }

    private interface Job {
        String run() throws Exception;
    }

    private static String on(String owner, String queue, Job job) throws Exception {
        CompletableFuture<String> done = new CompletableFuture<>();
        Runnable run = () -> {
            try {
                done.complete(job.run());
            } catch (Throwable t) {
                done.completeExceptionally(t);
            }
        };
        if (SERVER) {
            forServer.add(run);
        } else {
            type(owner).getMethod(queue, Runnable.class).invoke(null, run);
        }
        try {
            return done.get(WAIT_SECONDS, TimeUnit.SECONDS);
        } catch (TimeoutException e) {
            throw new IOException("the game did not answer in " + WAIT_SECONDS + " s");
        } catch (ExecutionException e) {
            Throwable cause = e.getCause();
            throw cause instanceof Exception ? (Exception) cause : new Exception(cause);
        }
    }

    /** Once the server listens: a Lua handler that calls back here, on the server's own thread, each of its ticks. */
    private static void hookServer() {
        try {
            while (field("zombie.network.GameServer", "udpEngine", null) == null) {
                Thread.sleep(200);
            }
            Class<?> function = type("se.krka.kahlua.vm.JavaFunction");
            Object tick = Proxy.newProxyInstance(function.getClassLoader(), new Class<?>[] {function}, (self, method, a) -> {
                if (!method.getName().equals("call")) {
                    return method.getName().equals("hashCode") ? (Object) System.identityHashCode(self)
                        : method.getName().equals("equals") ? (Object) (self == a[0]) : "PzBridgeTick";
                }
                serverReady = true;
                for (Runnable job = forServer.poll(); job != null; job = forServer.poll()) {
                    job.run();
                }
                return 0;
            });
            Class<?> table = type("se.krka.kahlua.vm.KahluaTable"), thread = type("se.krka.kahlua.vm.KahluaThread");
            Object env = field("zombie.Lua.LuaManager", "env", null);
            table.getMethod("rawset", Object.class, Object.class).invoke(env, "PzBridgeTick", tick);
            Object closure = type("se.krka.kahlua.luaj.compiler.LuaCompiler").getMethod("loadstring", String.class,
                String.class, table).invoke(null, "Events.OnTickEvenPaused.Add(function() PzBridgeTick() end)", "bridge", env);
            // A thread of its own: the server's is in use by the server
            Object own = thread.getConstructor(type("se.krka.kahlua.vm.Platform"), table)
                .newInstance(field("zombie.Lua.LuaManager", "platform", null), env);
            Object[] result = (Object[]) thread.getMethod("pcall", Object.class).invoke(own, closure);
            System.out.println("[PzBridge] hooked: " + Arrays.toString(result));
        } catch (Exception e) {
            System.out.println("[PzBridge] ERROR: no hook into the server: " + (e.getCause() == null ? e : e.getCause()));
        }
    }

    private static String onGame(Job job) throws Exception {
        return on("zombie.MainThread", "queueInvokeOnMainThread", job);
    }

    private static String onWindow(Job job) throws Exception {
        return on("zombie.core.opengl.RenderThread", "queueInvokeOnRenderContext", job);
    }

    // Commands --------------------------------------------------------------------------------------------------------

    private static void serve(Path path) {
        try {
            Files.deleteIfExists(path);
            ServerSocketChannel server = ServerSocketChannel.open(StandardProtocolFamily.UNIX);
            server.bind(UnixDomainSocketAddress.of(path));
            Files.setPosixFilePermissions(path, PosixFilePermissions.fromString("rw-------"));
            while (true) {
                try (SocketChannel client = server.accept()) {
                    ByteArrayOutputStream in = new ByteArrayOutputStream();
                    ByteBuffer buffer = ByteBuffer.allocate(65536);
                    while (client.read(buffer.clear()) >= 0) {
                        in.write(buffer.array(), 0, buffer.position());
                    }
                    String answer;
                    try {
                        answer = "OK\n" + answer(in.toString(StandardCharsets.UTF_8));
                    } catch (Throwable t) {
                        Throwable cause = t instanceof InvocationTargetException ? t.getCause() : t;
                        answer = "ERR\n" + cause;
                    }
                    ByteBuffer out = ByteBuffer.wrap(answer.getBytes(StandardCharsets.UTF_8));
                    while (out.hasRemaining()) {
                        client.write(out);
                    }
                } catch (IOException e) {
                    System.out.println("[PzBridge] a client left: " + e);
                }
            }
        } catch (IOException e) {
            System.out.println("[PzBridge] ERROR: no socket: " + e);
        }
    }

    private static String answer(String request) throws Exception {
        int cut = request.indexOf('\n');
        String[] words = (cut < 0 ? request : request.substring(0, cut)).trim().split("\\s+");
        String body = cut < 0 ? "" : request.substring(cut + 1);
        switch (words[0]) {
            case "status": return status();
            case "lua": return onGame(() -> lua(body));
            case "shot": return shot(words[1]);
            case "start": return onGame(PzBridge::clickToStart);
            case "key": return key(words[1].toLowerCase(Locale.ROOT), words.length > 2 ? words[2] : "tap");
            case "mouse": return onWindow(() -> move(Double.parseDouble(words[1]), Double.parseDouble(words[2])));
            case "button": return button(words[1], words.length > 2 ? words[2] : "tap");
            case "record": return record(words[1], Integer.parseInt(words[2]));
            case "cut": return cut();
            case "size": return onWindow(() -> size(Integer.parseInt(words[1]), Integer.parseInt(words[2])));
            case "hide": return onWindow(PzBridge::hide);
            case "show": return onWindow(PzBridge::show);
            default: throw new IllegalArgumentException("unknown command " + words[0]);
        }
    }

    private static Object state() throws Exception {
        Object states = field("zombie.GameWindow", "states", null);
        return states == null ? null : field("zombie.gameStates.GameStateMachine", "current", states);
    }

    private static String status() throws Exception {
        if (SERVER) {
            return "state " + (serverReady ? "Server" : "starting");
        }
        Object now = state();
        String name = now == null ? "starting" : now.getClass().getSimpleName();
        if (name.equals("GameLoadingState") && (Boolean) field(now.getClass().getName(), "showedClickToSkip", null)) {
            name += " (waiting for a click: start)";
        }
        return "state " + name + "\nwindow " + call("org.lwjglx.opengl.Display", "getWidth") + "x"
            + call("org.lwjglx.opengl.Display", "getHeight");
    }

    /** The loading screen waits for a click of the real mouse; this is what that click sets. */
    private static String clickToStart() throws Exception {
        Object now = state();
        if (now == null || !now.getClass().getSimpleName().equals("GameLoadingState")) {
            throw new IllegalStateException("no loading screen");
        }
        Field done = now.getClass().getDeclaredField("forceDone");
        done.setAccessible(true);
        done.set(now, true);
        return "started";
    }

    private static String lua(String code) throws Exception {
        Class<?> table = type("se.krka.kahlua.vm.KahluaTable");
        Object env = field("zombie.Lua.LuaManager", "env", null);
        Object closure = type("se.krka.kahlua.luaj.compiler.LuaCompiler")
            .getMethod("loadstring", String.class, String.class, table).invoke(null, code, "bridge", env);
        Object caller = field("zombie.Lua.LuaManager", "caller", null);
        Object thread = field("zombie.Lua.LuaManager", "thread", null);
        Object result = caller.getClass().getMethod("protectedCall", type("se.krka.kahlua.vm.KahluaThread"),
            Object.class, Object[].class).invoke(caller, thread, closure, new Object[0]);
        Class<?> back = type("se.krka.kahlua.integration.LuaReturn");
        if (!(Boolean) back.getMethod("isSuccess").invoke(result)) {
            throw new Exception(back.getMethod("getErrorString").invoke(result) + "\n"
                + back.getMethod("getLuaStackTrace").invoke(result));
        }
        StringBuilder out = new StringBuilder();
        int size = (Integer) back.getMethod("size").invoke(result);
        for (int i = 0; i < size; i++) {
            write(out, back.getMethod("get", int.class).invoke(result, i), 0);
            out.append(i + 1 < size ? "\n" : "");
        }
        return out.toString();
    }

    private static void write(StringBuilder out, Object value, int depth) throws Exception {
        Class<?> table = type("se.krka.kahlua.vm.KahluaTable");
        if (!table.isInstance(value)) {
            if (value instanceof Double && (Double) value == Math.rint((Double) value) && Math.abs((Double) value) < 1e15) {
                out.append(((Double) value).longValue());
            } else {
                out.append(value);
            }
        } else if (depth >= 4) {
            out.append("{...}");
        } else {
            Object each = table.getMethod("iterator").invoke(value);
            Class<?> iterator = type("se.krka.kahlua.vm.KahluaTableIterator");
            out.append("{");
            int count = 0;
            while ((Boolean) iterator.getMethod("advance").invoke(each)) {
                if (++count > 200) {
                    out.append(", ...");
                    break;
                }
                out.append(count > 1 ? ", " : "");
                write(out, iterator.getMethod("getKey").invoke(each), 4);
                out.append(" = ");
                write(out, iterator.getMethod("getValue").invoke(each), depth + 1);
            }
            out.append("}");
        }
    }

    /** The game's own screenshot of its own window, into Screenshots/ of its folder. */
    private static String shot(String name) throws Exception {
        Object core = call("zombie.core.Core", "getInstance");
        type("zombie.core.Core").getMethod("TakeFullScreenshot", String.class).invoke(core, name);
        return name;
    }

    // Recording: the window's pictures to encode.swift, the game's sound to a file ------------------------------------

    private static final int NO_SOUND = 2, SOUND_TO_FILE = 3; // FMOD_OUTPUTTYPE
    private static Recording recording;

    private static final class Recording {
        final AtomicInteger dropped = new AtomicInteger();
        final AtomicBoolean asked = new AtomicBoolean();
        final BlockingQueue<ByteBuffer> free = new LinkedBlockingQueue<>(), full = new LinkedBlockingQueue<>();
        final ScheduledExecutorService clock = Executors.newSingleThreadScheduledExecutor();
        final CompletableFuture<Long> firstFrame = new CompletableFuture<>();
        Process encoder;
        Thread writer;
        long soundFrom;
    }

    /** Pictures to file.mov, fps a second, until cut; the sound goes to fmodoutput.wav next to it. */
    private static String record(String file, int fps) throws Exception {
        if (recording != null) {
            throw new IllegalStateException("already recording");
        }
        int width = (Integer) call("org.lwjglx.opengl.Display", "getWidth");
        int height = (Integer) call("org.lwjglx.opengl.Display", "getHeight");
        Recording r = new Recording();
        for (int i = 0; i < 12; i++) {
            r.free.add(ByteBuffer.allocateDirect(8 + width * height * 4).order(ByteOrder.LITTLE_ENDIAN));
        }
        r.encoder = new ProcessBuilder(System.getProperty("pzbridge.encoder"), "frames", "" + width, "" + height, file)
            .redirectErrorStream(true).start();
        r.writer = new Thread(() -> {
            byte[] bytes = new byte[8 + width * height * 4];
            try (OutputStream out = r.encoder.getOutputStream()) {
                for (ByteBuffer frame = r.full.take(); frame.capacity() > 0; frame = r.full.take()) {
                    frame.clear();
                    frame.get(bytes);
                    r.free.add(frame);
                    out.write(bytes);
                }
            } catch (Exception e) {
                System.out.println("[PzBridge] the recording broke off: " + e);
            }
        }, "PzBridge film");
        r.writer.start();
        r.soundFrom = soundTo(SOUND_TO_FILE, Path.of(file).getParent().toString()) ? System.nanoTime() : 0;
        java.lang.reflect.Method queue = type("zombie.core.opengl.RenderThread").getMethod("queueInvokeOnRenderContext",
            Runnable.class);
        Runnable grab = () -> {
            r.asked.set(false);
            ByteBuffer frame = r.free.poll();
            if (frame == null) {
                r.dropped.incrementAndGet();
                return;
            }
            long now = System.nanoTime();
            frame.clear();
            frame.putLong(now);
            GL11.glPixelStorei(GL11.GL_PACK_ALIGNMENT, 1);
            GL11.glReadBuffer(GL11.GL_FRONT);
            GL11.glReadPixels(0, 0, width, height, GL12.GL_BGRA, GL11.GL_UNSIGNED_BYTE, frame);
            r.firstFrame.complete(now);
            r.full.add(frame);
        };
        r.clock.scheduleAtFixedRate(() -> {
            try {
                if (r.asked.compareAndSet(false, true)) {
                    queue.invoke(null, grab);
                } else {
                    r.dropped.incrementAndGet();
                }
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        }, 0, 1_000_000_000L / fps, TimeUnit.NANOSECONDS);
        recording = r;
        return "recording " + width + "x" + height;
    }

    /** Ends the recording: the encoder's words, the frames missed, and how much later than the pictures the sound began. */
    private static String cut() throws Exception {
        Recording r = recording;
        if (r == null) {
            throw new IllegalStateException("not recording");
        }
        recording = null;
        r.clock.shutdown();
        r.clock.awaitTermination(2, TimeUnit.SECONDS);
        onWindow(() -> ""); // the last frame asked for is in by then
        soundTo(NO_SOUND, null);
        r.full.add(ByteBuffer.allocate(0));
        r.writer.join();
        String words = new String(r.encoder.getInputStream().readAllBytes(), StandardCharsets.UTF_8).trim();
        if (r.encoder.waitFor() != 0) {
            throw new IOException("the encoder failed: " + words);
        }
        double delay = r.soundFrom == 0 ? 0 : (r.soundFrom - r.firstFrame.getNow(r.soundFrom)) / 1e9;
        return words + "\ndropped " + r.dropped.get() + "\nsound " + (r.soundFrom == 0 ? "none" : delay);
    }

    /** Sends the game's sound elsewhere than the speakers (FMOD can change its output while it runs). */
    private static boolean soundTo(int output, String folder) throws Exception {
        Object manager = field("fmod.fmod.FMODManager", "instance", null);
        long group = manager == null ? 0 : (Long) field("fmod.fmod.FMODManager", "channelGroupInGameNonBankSounds", manager);
        if (group == 0) {
            return false;
        }
        try (MemoryStack stack = MemoryStack.stackPush()) {
            long library = DynamicLinkLoader.dlopen(Path.of("libfmod.dylib").toRealPath().toString(),
                DynamicLinkLoader.RTLD_NOW);
            PointerBuffer system = stack.mallocPointer(1);
            int result = JNI.invokePPI(group, system.address(),
                DynamicLinkLoader.dlsym(library, "FMOD_ChannelGroup_GetSystemObject"));
            if (result == 0) {
                // FMOD writes its file into the working folder, which is the game's own: this thread alone moves out of it
                long mac = DynamicLinkLoader.dlopen("/usr/lib/libSystem.B.dylib", DynamicLinkLoader.RTLD_NOW);
                if (folder != null && JNI.invokePI(MemoryUtil.memAddress(stack.UTF8(folder)),
                        DynamicLinkLoader.dlsym(mac, "pthread_chdir_np")) != 0) {
                    throw new IOException("cannot use " + folder);
                }
                result = JNI.invokePI(system.get(0), output, DynamicLinkLoader.dlsym(library, "FMOD_System_SetOutput"));
                if (folder != null) {
                    JNI.invokeI(-1, DynamicLinkLoader.dlsym(mac, "pthread_fchdir_np"));
                }
            }
            if (result != 0) {
                throw new IOException("FMOD says " + result);
            }
        }
        return true;
    }

    private static void silenceWhenReady() {
        try {
            for (int i = 0; i < 6000 && !soundTo(NO_SOUND, null); i++) {
                Thread.sleep(10);
            }
        } catch (Exception e) {
            System.out.println("[PzBridge] ERROR: the sound goes to the speakers: " + e);
        }
    }

    // Window and input, on the thread the window belongs to -----------------------------------------------------------

    private static long window() throws Exception {
        return (Long) call("org.lwjglx.opengl.Display", "getWindow");
    }

    private static long selector(String name) {
        return ObjCRuntime.sel_getUid(name);
    }

    private static long send() {
        return ObjCRuntime.getLibrary().getFunctionAddress("objc_msgSend");
    }

    private static long application() {
        return JNI.invokePPP(ObjCRuntime.objc_getClass("NSApplication"), selector("sharedApplication"), send());
    }

    private static void hideWhenOpen() {
        try {
            while (!(Boolean) call("zombie.core.opengl.RenderThread", "isRunning")) {
                Thread.sleep(50);
            }
            onWindow(PzBridge::hide);
        } catch (Exception e) {
            System.out.println("[PzBridge] the window stays visible: " + e);
        }
    }

    /** Off the screen, out of the Dock, the focus back to whoever had it, and still running at full speed. */
    private static String hide() throws Exception {
        long process = JNI.invokePPP(ObjCRuntime.objc_getClass("NSProcessInfo"), selector("processInfo"), send());
        try (MemoryStack stack = MemoryStack.stackPush()) {
            long reason = JNI.invokePPPP(ObjCRuntime.objc_getClass("NSString"), selector("stringWithUTF8String:"),
                MemoryUtil.memAddress(stack.UTF8("mod tests")), send());
            long activity = JNI.invokePPPPP(process, selector("beginActivityWithOptions:reason:"), KEEP_AWAKE, reason,
                send());
            JNI.invokePPP(activity, selector("retain"), send());
        }
        GLFW.glfwHideWindow(window());
        JNI.invokePPPP(application(), selector("setActivationPolicy:"), (long) ACCESSORY, send());
        JNI.invokePPPP(application(), selector("hide:"), 0L, send());
        return "hidden";
    }

    /** Any size: macOS keeps a window with a title bar within the screen, one without it not. */
    private static String size(int width, int height) throws Exception {
        GLFW.glfwSetWindowAttrib(window(), GLFW.GLFW_DECORATED, GLFW.GLFW_FALSE);
        GLFW.glfwSetWindowSizeLimits(window(), GLFW.GLFW_DONT_CARE, GLFW.GLFW_DONT_CARE, GLFW.GLFW_DONT_CARE,
            GLFW.GLFW_DONT_CARE);
        GLFW.glfwSetWindowSize(window(), width, height);
        return "asked for " + width + "x" + height;
    }

    private static String show() throws Exception {
        JNI.invokePPP(application(), selector("unhideWithoutActivation"), send());
        GLFW.glfwShowWindow(window());
        return "shown";
    }

    private static void toView(String message, long cgEvent) throws Exception {
        long event = JNI.invokePPPP(ObjCRuntime.objc_getClass("NSEvent"), selector("eventWithCGEvent:"), cgEvent, send());
        JNI.invokePPPV(GLFWNativeCocoa.glfwGetCocoaView(window()), selector(message), event, send());
        CoreFoundation.CFRelease(cgEvent);
    }

    private static String press(String name, boolean down) throws Exception {
        Integer code = KEYS.get(name);
        if (code == null) {
            throw new IllegalArgumentException("unknown key " + name);
        }
        long event = CoreGraphics.CGEventCreateKeyboardEvent(0L, code.shortValue(), down);
        Long modifier = MODIFIERS.get(name);
        if (modifier != null) {
            held = down ? held | modifier : held & ~modifier;
            CoreGraphics.CGEventSetType(event, CG_FLAGS_CHANGED);
        }
        CoreGraphics.CGEventSetFlags(event, held);
        toView(modifier != null ? "flagsChanged:" : down ? "keyDown:" : "keyUp:", event);
        return name + (down ? " down" : " up");
    }

    /** down, up, tap, or how many milliseconds to hold. */
    private static String key(String name, String how) throws Exception {
        if (!how.equals("up")) {
            onWindow(() -> press(name, true));
        }
        if (!how.equals("up") && !how.equals("down")) {
            Thread.sleep(how.equals("tap") ? 60 : Long.parseLong(how));
        }
        if (!how.equals("down")) {
            onWindow(() -> press(name, false));
        }
        return name + " " + how;
    }

    /** The game's cursor, in pixels of its window from the top left. */
    private static String move(double x, double y) throws Exception {
        type("org.lwjglx.input.Mouse").getMethod("addMoveEvent", double.class, double.class).invoke(null, x, y);
        return "mouse " + x + " " + y;
    }

    private static String button(String which, String how) throws Exception {
        boolean right = which.equals("right");
        Job[] steps = new Job[2];
        for (int i = 0; i < 2; i++) {
            boolean down = i == 0;
            steps[i] = () -> {
                try (MemoryStack stack = MemoryStack.stackPush()) {
                    int kind = right ? (down ? 3 : 4) : (down ? 1 : 2);
                    long event = CoreGraphics.CGEventCreateMouseEvent(0L, kind, CGPoint.calloc(stack), right ? 1 : 0);
                    CoreGraphics.CGEventSetFlags(event, held);
                    toView((right ? "rightMouse" : "mouse") + (down ? "Down:" : "Up:"), event);
                }
                return "";
            };
        }
        if (!how.equals("up")) {
            onWindow(steps[0]);
        }
        if (!how.equals("up") && !how.equals("down")) {
            Thread.sleep(how.equals("tap") ? 60 : Long.parseLong(how));
        }
        if (!how.equals("down")) {
            onWindow(steps[1]);
        }
        return which + " " + how;
    }
}
