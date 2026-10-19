#!/usr/bin/env python3
"""Prints the bytecode of methods in the installed game's Java classes.

The game ships no Java sources and its runtime has no javap. This reads a class straight from
projectzomboid.jar and prints each method's instructions with their constant-pool references resolved
(field, method and class names, strings, numbers). A string concatenation shows its template, with {} for
each argument, e.g. `"media/textures/{}"`. That is enough to answer "what does the engine do with this
value" questions; docs/game-api.md tags the answers `[bytecode]`.

Usage:
    python3 tools/disasm_class.py zombie/iso/SearchMode '$PlayerSearchMode' update getShaderRadius
    python3 tools/disasm_class.py zombie/iso/weather/WeatherShader startMainThread
    python3 tools/disasm_class.py --jar path/to/projectzomboid.jar zombie/ui/UI3DModel

The class name is the path inside the jar without ".class"; nested classes are "Outer$Inner" (quote
the "$" in the shell). With no method names, every method is printed. A switch lists its cases as
`value->target` (a string switch is a lookupswitch on hashCode followed by equals checks).
"""
import argparse
import os
import struct
import sys
import zipfile

DEFAULT_JAR = os.path.expanduser(
    "~/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/"
    "Contents/Java/projectzomboid.jar")

# opcode -> (mnemonic, operand bytes)
OPCODES = {}


def _define_opcodes():
    def op(code, name, size=0):
        OPCODES[code] = (name, size)

    simple = ("nop aconst_null iconst_m1 iconst_0 iconst_1 iconst_2 iconst_3 iconst_4 iconst_5 lconst_0 "
              "lconst_1 fconst_0 fconst_1 fconst_2 dconst_0 dconst_1").split()
    for i, name in enumerate(simple):
        op(i, name)
    op(0x10, "bipush", 1)
    op(0x11, "sipush", 2)
    op(0x12, "ldc", 1)
    op(0x13, "ldc_w", 2)
    op(0x14, "ldc2_w", 2)
    for i, name in enumerate("iload lload fload dload aload".split()):
        op(0x15 + i, name, 1)
    for i, name in enumerate(f"{t}load_{n}" for t in "ilfda" for n in range(4)):
        op(0x1a + i, name)
    for i, name in enumerate("iaload laload faload daload aaload baload caload saload".split()):
        op(0x2e + i, name)
    for i, name in enumerate("istore lstore fstore dstore astore".split()):
        op(0x36 + i, name, 1)
    for i, name in enumerate(f"{t}store_{n}" for t in "ilfda" for n in range(4)):
        op(0x3b + i, name)
    arithmetic = ("iastore lastore fastore dastore aastore bastore castore sastore pop pop2 dup dup_x1 dup_x2 "
                  "dup2 dup2_x1 dup2_x2 swap iadd ladd fadd dadd isub lsub fsub dsub imul lmul fmul dmul idiv "
                  "ldiv fdiv ddiv irem lrem frem drem ineg lneg fneg dneg ishl lshl ishr lshr iushr lushr iand "
                  "land ior lor ixor lxor").split()
    for i, name in enumerate(arithmetic):
        op(0x4f + i, name)
    op(0x84, "iinc", 2)
    conversions = ("i2l i2f i2d l2i l2f l2d f2i f2l f2d d2i d2l d2f i2b i2c i2s lcmp fcmpl fcmpg dcmpl "
                   "dcmpg").split()
    for i, name in enumerate(conversions):
        op(0x85 + i, name)
    branches = ("ifeq ifne iflt ifge ifgt ifle if_icmpeq if_icmpne if_icmplt if_icmpge if_icmpgt if_icmple "
                "if_acmpeq if_acmpne goto jsr").split()
    for i, name in enumerate(branches):
        op(0x99 + i, name, 2)
    op(0xa9, "ret", 1)
    op(0xaa, "tableswitch")
    op(0xab, "lookupswitch")
    for i, name in enumerate("ireturn lreturn freturn dreturn areturn return".split()):
        op(0xac + i, name)
    for i, name in enumerate("getstatic putstatic getfield putfield invokevirtual invokespecial "
                             "invokestatic".split()):
        op(0xb2 + i, name, 2)
    op(0xb9, "invokeinterface", 4)
    op(0xba, "invokedynamic", 4)
    op(0xbb, "new", 2)
    op(0xbc, "newarray", 1)
    op(0xbd, "anewarray", 2)
    op(0xbe, "arraylength")
    op(0xbf, "athrow")
    op(0xc0, "checkcast", 2)
    op(0xc1, "instanceof", 2)
    op(0xc2, "monitorenter")
    op(0xc3, "monitorexit")
    op(0xc4, "wide")
    op(0xc5, "multianewarray", 3)
    op(0xc6, "ifnull", 2)
    op(0xc7, "ifnonnull", 2)
    op(0xc8, "goto_w", 4)


_define_opcodes()

CP_REFERENCES = {"ldc_w", "ldc2_w", "getstatic", "putstatic", "getfield", "putfield", "invokevirtual",
                 "invokespecial", "invokestatic", "invokeinterface", "invokedynamic", "new", "anewarray",
                 "checkcast", "instanceof", "multianewarray"}


class ClassFile:
    """The parts of a class file needed to list methods: constant pool and method code."""

    def __init__(self, data):
        if data[:4] != b"\xca\xfe\xba\xbe":
            raise ValueError("not a Java class file")
        self.data = data
        self.pos = 8
        self.pool = self._read_pool()
        self.pos += 2  # access flags
        self.name, self.super_name = self.text(self._u2()), self.text(self._u2())
        self.pos += 2 + 2 * self._u2()  # interfaces
        self._read_members()  # fields
        self.methods = self._read_members()
        self.bootstrap_args = self._read_bootstrap_args()

    def _u2(self):
        value = struct.unpack(">H", self.data[self.pos:self.pos + 2])[0]
        self.pos += 2
        return value

    def _u4(self):
        value = struct.unpack(">I", self.data[self.pos:self.pos + 4])[0]
        self.pos += 4
        return value

    def _read_pool(self):
        count = self._u2()
        pool = [None] * count
        index = 1
        while index < count:
            tag = self.data[self.pos]
            self.pos += 1
            if tag == 1:  # Utf8
                length = self._u2()
                pool[index] = ("utf8", self.data[self.pos:self.pos + length].decode("utf-8", "replace"))
                self.pos += length
            elif tag in (3, 4):  # Integer, Float
                fmt = ">f" if tag == 4 else ">i"
                pool[index] = ("value", struct.unpack(fmt, self.data[self.pos:self.pos + 4])[0])
                self.pos += 4
            elif tag in (5, 6):  # Long, Double take two slots
                fmt = ">d" if tag == 6 else ">q"
                pool[index] = ("value", struct.unpack(fmt, self.data[self.pos:self.pos + 8])[0])
                self.pos += 8
                index += 1
            elif tag in (7, 8, 16, 19, 20):  # Class, String, MethodType, Module, Package
                pool[index] = ("name", self._u2(), tag)
            elif tag in (9, 10, 11, 12, 17, 18):  # member refs, NameAndType, (Invoke)Dynamic
                pool[index] = ("pair", tag, self._u2(), self._u2())
            elif tag == 15:  # MethodHandle
                self.pos += 3
                pool[index] = ("handle",)
            else:
                raise ValueError(f"unknown constant pool tag {tag}")
            index += 1
        return pool

    def _read_members(self):
        members = []
        for _ in range(self._u2()):
            self.pos += 2  # access flags
            name, descriptor = self.text(self._u2()), self.text(self._u2())
            code = None
            for _ in range(self._u2()):
                attribute, length = self.text(self._u2()), self._u4()
                if attribute == "Code":
                    code_length = struct.unpack(">I", self.data[self.pos + 4:self.pos + 8])[0]
                    code = self.data[self.pos + 8:self.pos + 8 + code_length]
                self.pos += length
            members.append((name, descriptor, code))
        return members

    def _read_bootstrap_args(self):
        """Constant-pool indices of each bootstrap method's static arguments (class attribute BootstrapMethods)."""
        methods = []
        for _ in range(self._u2()):
            attribute, length = self.text(self._u2()), self._u4()
            end = self.pos + length
            if attribute == "BootstrapMethods":
                for _ in range(self._u2()):
                    self.pos += 2  # the bootstrap method handle
                    methods.append([self._u2() for _ in range(self._u2())])
            self.pos = end
        return methods

    def concat_recipe(self, bootstrap_index):
        """The recipe of a string concatenation (javac's makeConcatWithConstants), with {} for each argument.

        Without it, `"media/textures/" + name` shows up as a bare invokedynamic and the literal is lost.
        """
        args = self.bootstrap_args[bootstrap_index] if bootstrap_index < len(self.bootstrap_args) else []
        entry = self.pool[args[0]] if args and 0 < args[0] < len(self.pool) else None
        if entry is None or entry[0] != "name" or entry[2] != 8:  # the first argument must be a String
            return None
        recipe = self.text(args[0]).replace("\x01", "{}").replace("\x02", "{const}")
        return (recipe.replace("\\", "\\\\").replace('"', '\\"')
                .replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t"))

    def text(self, index):
        """A constant-pool entry as readable text."""
        entry = self.pool[index] if 0 < index < len(self.pool) else None
        if entry is None:
            return "?"
        kind = entry[0]
        if kind == "utf8":
            return entry[1]
        if kind == "value":
            return repr(entry[1])
        if kind == "name":
            return self.text(entry[1])
        if kind == "pair":
            tag, first, second = entry[1], entry[2], entry[3]
            if tag == 12:
                return self.text(first) + ":" + self.text(second)
            if tag in (17, 18):
                call = self.text(second)
                recipe = self.concat_recipe(first) if tag == 18 and call.startswith("makeConcatWithConstants:") else None
                suffix = f' "{recipe}"' if recipe is not None else ""
                return "dynamic " + call + suffix
            return self.text(first) + "." + self.text(second)
        return "?"


def disassemble(classfile, code):
    """Lines "offset mnemonic operand" for one method's bytecode."""
    lines = []
    pc = 0
    while pc < len(code):
        opcode = code[pc]
        name, size = OPCODES.get(opcode, (f"op_{opcode:#04x}", 0))
        if name in ("tableswitch", "lookupswitch"):
            # Operands start at the next multiple of 4 from the method's start; targets are relative to pc.
            at = pc + 1 + (-(pc + 1)) % 4
            default = pc + struct.unpack(">i", code[at:at + 4])[0]
            if name == "tableswitch":
                low, high = struct.unpack(">ii", code[at + 4:at + 12])
                targets = struct.unpack(f">{high - low + 1}i", code[at + 12:at + 12 + 4 * (high - low + 1)])
                cases = [f"{low + k}->{pc + t}" for k, t in enumerate(targets)]
                end = at + 12 + 4 * len(targets)
            else:
                (pairs,) = struct.unpack(">i", code[at + 4:at + 8])
                cases = []
                for k in range(pairs):
                    match, target = struct.unpack(">ii", code[at + 8 + 8 * k:at + 16 + 8 * k])
                    cases.append(f"{match}->{pc + target}")
                end = at + 8 + 8 * pairs
            lines.append(f"{pc:5} {name} {' '.join(cases)} default->{default}")
            pc = end
            continue
        if name == "wide":
            widened = OPCODES.get(code[pc + 1], ("?", 0))[0]
            operand_size = 4 if widened == "iinc" else 2
            raw = code[pc + 2:pc + 2 + operand_size]
            lines.append(f"{pc:5} wide {widened} {' '.join(str(b) for b in raw)}")
            pc += 2 + operand_size
            continue
        raw = code[pc + 1:pc + 1 + size]
        operand = ""
        if name == "ldc":
            operand = classfile.text(raw[0])
        elif name in CP_REFERENCES:
            operand = classfile.text(struct.unpack(">H", raw[:2])[0])
        elif name.startswith("if") or name in ("goto", "jsr"):
            operand = str(pc + struct.unpack(">h", raw)[0])
        elif name == "goto_w":
            operand = str(pc + struct.unpack(">i", raw)[0])
        elif name == "sipush":
            operand = str(struct.unpack(">h", raw)[0])
        elif name == "bipush":
            operand = str(struct.unpack(">b", raw)[0])
        elif size:
            operand = " ".join(str(b) for b in raw)
        lines.append(f"{pc:5} {name} {operand}".rstrip())
        pc += 1 + size
    return lines


def read_class(jar, class_name):
    with zipfile.ZipFile(jar) as archive:
        return archive.read(class_name + ".class")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--jar", default=DEFAULT_JAR, help="game jar (default: the installed macOS game)")
    parser.add_argument("class_name", help='path inside the jar without ".class", e.g. zombie/iso/SearchMode')
    parser.add_argument("nested", nargs="?", default="",
                        help='optional "$Inner" suffix, kept separate so the shell does not expand it')
    parser.add_argument("methods", nargs="*", help="method names to print (default: all)")
    args = parser.parse_args(argv)

    nested, methods = args.nested, list(args.methods)
    if nested and not nested.startswith("$"):
        methods.insert(0, nested)
        nested = ""
    classfile = ClassFile(read_class(args.jar, args.class_name + nested))
    print(f"class {classfile.name} extends {classfile.super_name}")
    for name, descriptor, code in classfile.methods:
        if methods and name not in methods:
            continue
        print(f"== {name}{descriptor}")
        if code is not None:
            print("\n".join(disassemble(classfile, code)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
