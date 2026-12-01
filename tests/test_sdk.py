"""SDK self-tests: python -m unittest discover -s tests (from the repo root, SDK installed or src/ on PYTHONPATH)."""
import hashlib
import os
import tempfile
import unittest
import zipfile

from tab5 import manifest, package, project

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def write(folder, files):
    for rel, text in files.items():
        p = os.path.join(folder, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as f:
            f.write(text)


BASE = 'id = "com.t.app"\nname = "App"\nversion = "1.0.0"\n'


class ManifestTest(unittest.TestCase):
    def check(self, toml, files=None):
        with tempfile.TemporaryDirectory() as d:
            write(d, {"manifest.toml": toml, "main.lua": "print(1)\n", **(files or {})})
            return manifest.check(d)[1]

    @staticmethod
    def warns(rep):
        """Warnings other than the no-luac one (it depends on the machine)."""
        return [w for w in rep.warnings if "luac" not in w]

    def test_minimal_ok(self):
        self.assertEqual(self.check(BASE).errors, [])

    def test_missing_fields(self):
        errs = self.check('name = "x"\n').errors
        self.assertTrue(any("`id` is missing" in e for e in errs))
        self.assertTrue(any("`version` is missing" in e for e in errs))

    def test_limits(self):
        long_title = "x" * 48
        rep = self.check(BASE + f'[[commands]]\nid = "a"\ntitle = "{long_title}"\n')
        self.assertTrue(any("`title` is 48 bytes" in e for e in rep.errors))
        perms = ", ".join(f'"storage:k{i}"' for i in range(17))
        rep = self.check(BASE.replace('version', f'permissions = [{perms}]\nversion'))
        self.assertTrue(any("drops storage:k16" in e for e in rep.errors))

    def test_permissions(self):
        rep = self.check(BASE + 'permissions = ["net", "gpio:bus", "system", "bogus", "usb.raw:303a:1001"]\n')
        self.assertTrue(any("`system`: only built-in" in e for e in rep.errors))
        self.assertTrue(any("`bogus`: unknown" in e for e in rep.errors))
        self.assertFalse(any("gpio:bus" in e or "usb.raw" in e for e in rep.errors))
        self.assertTrue(any("usb.raw:303a:1001" in w for w in rep.warnings))

    def test_requires(self):
        rep = self.check(BASE, {"main.lua": 'require "tb.settings"\nrequire "lib.util"\nrequire("missing")\n',
                                "lib/util.lua": "return {}\n"})
        self.assertTrue(any("tb.settings" in e for e in rep.errors))
        self.assertTrue(any('"missing"' in e for e in rep.errors))
        self.assertFalse(any("lib.util" in e for e in rep.errors))

    def test_handlers_ok(self):
        rep = self.check(BASE + '[[handlers]]\next = ["MP3", ".flac", "*"]\ntitle = "Play"\n'
                         '[[handlers]]\next = "folder"\ncommand = "show"\n',
                         {"main.lua": "function on_command(id, path) end\n"})
        self.assertEqual(rep.errors, [])
        self.assertEqual(self.warns(rep), [])

    def test_handlers_errors(self):
        rep = self.check(BASE + '[[handlers]]\ntitle = "No ext"\n')
        self.assertTrue(any("handlers[1]: `ext` is missing" in e for e in rep.errors))
        rep = self.check(BASE + '[[handlers]]\next = ["", "."]\n')
        self.assertTrue(any("no extensions" in e for e in rep.errors))
        rep = self.check(BASE + "".join('[[handlers]]\next = ["a"]\n' for _ in range(4)))
        self.assertTrue(any("4 handlers; the device keeps the first 3" in e for e in rep.errors))
        rep = self.check(BASE + '[[handlers]]\next = ["a"]\ntitle = "' + "t" * 24 + '"\ncommand = "' + "c" * 16 + '"\n')
        self.assertTrue(any("handlers[1]: `title` is 24 bytes; the device keeps 23" in e for e in rep.errors))
        self.assertTrue(any("handlers[1]: `command` is 16 bytes; the device keeps 15" in e for e in rep.errors))
        rep = self.check(BASE + '[[handlers]]\next = 3\n')
        self.assertTrue(any("`ext` must be a list of strings" in e for e in rep.errors))
        rep = self.check(BASE + 'handlers = "mp3"\n')
        self.assertTrue(any("use [[handlers]]" in e for e in rep.errors))

    def test_handlers_ext_limits(self):
        # 94 bytes with a comma after each: 23 four-letter extensions (5 bytes each) fit 115 > 94,
        # so the device keeps 18 (90 bytes) and drops the rest.
        exts = [f"e{i:03d}" for i in range(23)]
        rep = self.check(BASE + "[[handlers]]\next = [" + ", ".join(f'"{e}"' for e in exts) + "]\n")
        msg = [e for e in rep.errors if "over 94 bytes" in e]
        self.assertEqual(len(msg), 1)
        self.assertIn("drops " + ", ".join(exts[18:]), msg[0])
        rep = self.check(BASE + "[[handlers]]\next = [" + ", ".join('"a"' for _ in range(25)) + "]\n")
        self.assertTrue(any("25 extensions; the device keeps the first 24" in e for e in rep.errors))
        rep = self.check(BASE + '[[handlers]]\next = ["' + "x" * 32 + '"]\n')
        self.assertTrue(any("longer than 31 bytes" in e for e in rep.errors))
        rep = self.check(BASE + '[[handlers]]\next = ["tar.gz", "mp3"]\nicon = "x"\n')
        self.assertTrue(any("'tar.gz'" in w for w in rep.warnings))
        self.assertTrue(any("handlers[1]: unknown key `icon`" in w for w in rep.warnings))
        self.assertTrue(any("without an `on_command`" in w for w in rep.warnings))

    def test_icon_color(self):
        rep = self.check(BASE + 'icon = "audio"\ncolor = "#3b82F6"\n')
        self.assertEqual((rep.errors, self.warns(rep)), ([], []))
        rep = self.check(BASE + 'icon = "Hi"\n')
        self.assertEqual((rep.errors, self.warns(rep)), ([], []))
        rep = self.check(BASE + 'icon = "music"\n')
        self.assertTrue(any("`icon` 'music' isn't an icon name" in w for w in rep.warnings))
        rep = self.check(BASE + 'icon = "' + "x" * 12 + '"\n')
        self.assertTrue(any("`icon` is 12 bytes; the device keeps 11" in e for e in rep.errors))
        for bad in ('"3b82f6"', '"#3b82f"', '"#zzzzzz"', "0x3b82f6"):
            with self.subTest(bad):
                rep = self.check(BASE + f"color = {bad}\n")
                self.assertTrue(any("`color`" in e and "#rrggbb" in e for e in rep.errors))

    def test_apps_module_open_to_all(self):
        rep = self.check(BASE, {"main.lua": 'local apps = require "tb.apps"\nrequire "tb.term"\n'})
        self.assertFalse(any("tb.apps" in e for e in rep.errors))
        self.assertTrue(any("tb.term" in e for e in rep.errors))

    def test_service(self):
        rep = self.check(BASE + '[service]\nentry = "svc.lua"\nstart = "later"\ntriggers = ["timer:5x"]\n')
        self.assertTrue(any("svc.lua" in e for e in rep.errors))
        self.assertTrue(any("`start`" in e for e in rep.errors))
        self.assertTrue(any("timer:5x" in e for e in rep.errors))


class PackageTest(unittest.TestCase):
    def test_pack_reproducible_and_filtered(self):
        with tempfile.TemporaryDirectory() as d:
            write(d, {"manifest.toml": BASE, "main.lua": "x\n", "lib/a.lua": "y\n", ".luarc.json": "{}",
                      ".tab5/types/tb/ui.lua": "", "dist/old.tba": "", "notes.md": "", ".tab5ignore": "*.md\n"})
            a, b = os.path.join(d, "a.tba"), os.path.join(d, "b.tba")
            files = package.pack(d, a)
            os.utime(os.path.join(d, "main.lua"), (0, 0))
            package.pack(d, b)
            self.assertEqual(files, ["lib/a.lua", "main.lua", "manifest.toml"])
            self.assertEqual(hashlib.sha256(open(a, "rb").read()).digest(),
                             hashlib.sha256(open(b, "rb").read()).digest())
            self.assertEqual(sorted(zipfile.ZipFile(a).namelist()), files)

    def test_sign_verify(self):
        with tempfile.TemporaryDirectory() as d:
            package.KEY_DIR = os.path.join(d, "keys")
            _, pub = package.keygen("t")
            write(d, {"app/manifest.toml": BASE, "app/main.lua": "x\n"})
            tba = os.path.join(d, "app.tba")
            package.pack(os.path.join(d, "app"), tba)
            package.sign(tba, "t")
            h = package.verify(tba, pub=pub)
            self.assertEqual((h["name"], h["version"], h["kind"]), ("com.t.app", "1.0.0", package.KIND["package"]))
            with open(tba, "ab") as f:
                f.write(b"tamper")
            with self.assertRaises(SystemExit):
                package.verify(tba, pub=pub)


class ProjectTest(unittest.TestCase):
    def test_template_passes_check(self):
        with tempfile.TemporaryDirectory() as d:
            app = os.path.join(d, "my-app")
            project.new(app, "com.t.myapp")
            for n in ("manifest.toml", "main.lua", ".gitignore", ".luarc.json", ".tab5ignore"):
                self.assertTrue(os.path.exists(os.path.join(app, n)), n)
            m, rep = manifest.check(app, project.known_modules())
            self.assertEqual(rep.errors, [])
            self.assertEqual(m["name"], "My App")
            self.assertNotIn("{{", open(os.path.join(app, "main.lua")).read())

    def test_examples_pass_check(self):
        ex = os.path.join(ROOT, "examples")
        for n in sorted(os.listdir(ex)):
            with self.subTest(n):
                self.assertEqual(manifest.check(os.path.join(ex, n))[1].errors, [])


if __name__ == "__main__":
    unittest.main()
