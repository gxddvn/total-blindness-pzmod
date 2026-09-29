"""Tests for tools/disasm_class.py against a hand-built class file (and the game jar when installed)."""
import os
import struct
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import disasm_class  # noqa: E402


def utf8(text):
    raw = text.encode()
    return b"\x01" + struct.pack(">H", len(raw)) + raw


def tiny_class():
    """class T { static float f() { return 2.5f; } } with one field reference in a second method."""
    pool = [
        utf8("T"),                                # 1
        b"\x07" + struct.pack(">H", 1),           # 2 Class T
        utf8("java/lang/Object"),                 # 3
        b"\x07" + struct.pack(">H", 3),           # 4 Class Object
        utf8("f"),                                # 5
        utf8("()F"),                              # 6
        utf8("Code"),                             # 7
        b"\x04" + struct.pack(">f", 2.5),         # 8 Float 2.5
        utf8("x"),                                # 9
        utf8("I"),                                # 10
        b"\x0c" + struct.pack(">HH", 9, 10),      # 11 NameAndType x:I
        b"\x09" + struct.pack(">HH", 2, 11),      # 12 Fieldref T.x:I
        utf8("g"),                                # 13
        utf8("()I"),                              # 14
    ]

    def method(name, descriptor, code):
        attribute = struct.pack(">HHI", 0, 1, len(code)) + code + struct.pack(">HH", 0, 0)
        return (struct.pack(">HHHH", 0x0009, name, descriptor, 1)
                + struct.pack(">HI", 7, len(attribute)) + attribute)

    f_code = bytes([0x12, 8, 0xae])                                  # ldc #8; freturn
    g_code = bytes([0xb2]) + struct.pack(">H", 12) + bytes([0x99]) + struct.pack(">h", 4) \
        + bytes([0x04, 0xac, 0x03, 0xac])                             # getstatic; ifeq +4; iconst_1; ...
    return (b"\xca\xfe\xba\xbe" + struct.pack(">HH", 0, 52)
            + struct.pack(">H", len(pool) + 1) + b"".join(pool)
            + struct.pack(">HHH", 0x0021, 2, 4)
            + struct.pack(">HH", 0, 0)
            + struct.pack(">H", 2) + method(5, 6, f_code) + method(13, 14, g_code)
            + struct.pack(">H", 0))


def concat_class(call="makeConcatWithConstants"):
    """class T { static String f(String s) { return "media/textures/" + s; } } as javac 9+ compiles it.

    With another `call`, the same String argument belongs to some other bootstrap method (e.g. a switch on strings).
    """
    pool = [
        utf8("T"),                                           # 1
        b"\x07" + struct.pack(">H", 1),                      # 2 Class T
        utf8("java/lang/Object"),                            # 3
        b"\x07" + struct.pack(">H", 3),                      # 4 Class Object
        utf8("f"),                                           # 5
        utf8("(Ljava/lang/String;)Ljava/lang/String;"),      # 6
        utf8("Code"),                                        # 7
        utf8("media/textures/\x01"),                         # 8 the recipe; \x01 marks an argument
        b"\x08" + struct.pack(">H", 8),                      # 9 String #8
        utf8(call),                                          # 10
        b"\x0c" + struct.pack(">HH", 10, 6),                 # 11 NameAndType
        b"\x12" + struct.pack(">HH", 0, 11),                 # 12 InvokeDynamic, bootstrap method 0
        utf8("BootstrapMethods"),                            # 13
        b"\x0f\x06" + struct.pack(">H", 1),                  # 14 MethodHandle (not decoded)
    ]
    code = bytes([0x2a, 0xba]) + struct.pack(">H", 12) + bytes([0, 0, 0xb0])  # aload_0; invokedynamic; areturn
    attribute = struct.pack(">HHI", 1, 1, len(code)) + code + struct.pack(">HH", 0, 0)
    method = struct.pack(">HHHH", 0x0009, 5, 6, 1) + struct.pack(">HI", 7, len(attribute)) + attribute
    bootstrap = struct.pack(">HHHH", 1, 14, 1, 9)  # one method: handle #14, one argument: String #9
    return (b"\xca\xfe\xba\xbe" + struct.pack(">HH", 0, 52)
            + struct.pack(">H", len(pool) + 1) + b"".join(pool)
            + struct.pack(">HHH", 0x0021, 2, 4)
            + struct.pack(">HH", 0, 0)
            + struct.pack(">H", 1) + method
            + struct.pack(">H", 1) + struct.pack(">HI", 13, len(bootstrap)) + bootstrap)


class DisasmTests(unittest.TestCase):
    def test_methods_and_constants_are_resolved(self):
        classfile = disasm_class.ClassFile(tiny_class())
        names = [(name, descriptor) for name, descriptor, _ in classfile.methods]
        self.assertEqual(names, [("f", "()F"), ("g", "()I")])
        self.assertEqual((classfile.name, classfile.super_name), ("T", "java/lang/Object"))
        f_lines = disasm_class.disassemble(classfile, classfile.methods[0][2])
        self.assertEqual(f_lines, ["    0 ldc 2.5", "    2 freturn"], "ldc has a one-byte operand")

    def test_member_references_and_branch_targets(self):
        classfile = disasm_class.ClassFile(tiny_class())
        g_lines = disasm_class.disassemble(classfile, classfile.methods[1][2])
        self.assertEqual(g_lines[0], "    0 getstatic T.x:I")
        self.assertEqual(g_lines[1], "    3 ifeq 7", "branch offsets are absolute")
        self.assertEqual(g_lines[2], "    6 iconst_1")

    def test_string_concatenation_shows_its_literal(self):
        classfile = disasm_class.ClassFile(concat_class())
        lines = disasm_class.disassemble(classfile, classfile.methods[0][2])
        self.assertEqual(lines[1], '    1 invokedynamic dynamic makeConcatWithConstants:'
                                   '(Ljava/lang/String;)Ljava/lang/String; "media/textures/{}"')

    def test_other_bootstrap_methods_show_no_template(self):
        classfile = disasm_class.ClassFile(concat_class(call="typeSwitch"))
        lines = disasm_class.disassemble(classfile, classfile.methods[0][2])
        self.assertEqual(lines[1], "    1 invokedynamic dynamic typeSwitch:(Ljava/lang/String;)Ljava/lang/String;")

    def test_rejects_other_files(self):
        with self.assertRaises(ValueError):
            disasm_class.ClassFile(b"PK\x03\x04 not a class")

    @unittest.skipUnless(os.path.exists(disasm_class.DEFAULT_JAR), "game not installed")
    def test_reads_the_installed_game(self):
        classfile = disasm_class.ClassFile(disasm_class.read_class(disasm_class.DEFAULT_JAR, "zombie/iso/SearchMode"))
        names = {name for name, _, _ in classfile.methods}
        self.assertIn("setOverrideSearchManager", names)

    @unittest.skipUnless(os.path.exists(disasm_class.DEFAULT_JAR), "game not installed")
    def test_reads_concatenation_recipes_in_the_installed_game(self):
        classfile = disasm_class.ClassFile(disasm_class.read_class(disasm_class.DEFAULT_JAR,
                                                                   "zombie/core/textures/Texture"))
        code = next(code for name, _, code in classfile.methods if name == "trygetTexture")
        self.assertIn('"media/textures/{}"', "\n".join(disasm_class.disassemble(classfile, code)))


if __name__ == "__main__":
    unittest.main()
