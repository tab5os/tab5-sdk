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
        perms = ", ".join(f'"storage:k{i}"' for i in range(13))
        rep = self.check(BASE.replace('version', f'permissions = [{perms}]\nversion'))
        self.assertTrue(any("drops storage:k12" in e for e in rep.errors))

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
