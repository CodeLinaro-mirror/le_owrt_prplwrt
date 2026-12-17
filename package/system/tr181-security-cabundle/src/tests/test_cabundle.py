# SPDX-FileCopyrightText: Copyright (c) 2026 Consult Red
# SPDX-License-Identifier: GPL-2.0-only
"""Unit tests for tr181-security-cabundle. Run: python3 -m unittest discover -s tests"""

import importlib.machinery
import importlib.util
import io
import os
import shutil
import subprocess
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "tr181-security-cabundle")
_loader = importlib.machinery.SourceFileLoader("cabundle", SCRIPT)
_spec = importlib.util.spec_from_loader("cabundle", _loader)
cabundle = importlib.util.module_from_spec(_spec)
_loader.exec_module(cabundle)

DEFAULT_ODL = """%populate {
    object Security.CABundle {
        instance add ("default") {
            parameter Enable = true;
            parameter Name = "default";
            parameter CADirURI = "file:///etc/ssl/certs";
            parameter CAFileURI = "file:///etc/ssl/certs/ca-certificates.crt";
        }
    }
}
"""

TEST_ODL = """%populate {
    object Security.CABundle {
        instance add ("test") {
            parameter Enable = true;
            parameter Name = "test";
            parameter CADirURI = "file:///usr/share/ca-certificates/test";
            parameter CAFileURI = "file:///usr/share/ca-certificates/test/ca-certificate.crt";
        }
    }
}
"""


def make_cert(path, subject):
    subprocess.run(["openssl", "req", "-x509", "-newkey", "ec",
                    "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes",
                    "-keyout", "/dev/null", "-out", path, "-days", "1",
                    "-subj", subject],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def openssl_hash(path):
    return subprocess.run(["openssl", "x509", "-hash", "-noout", "-in", path],
                          check=True, stdout=subprocess.PIPE,
                          universal_newlines=True).stdout.strip()


class Base(unittest.TestCase):
    def setUp(self):
        self.root = tempfile.mkdtemp()

    def tearDown(self):
        shutil.rmtree(self.root)

    def bundle_dir(self, dev_dir, certs):
        path = os.path.join(self.root, dev_dir.lstrip("/"))
        os.makedirs(path, exist_ok=True)
        for name, subject in certs:
            make_cert(os.path.join(path, name), subject)
        return path

    def read(self, *parts):
        with open(os.path.join(self.root, *parts)) as f:
            return f.read()


class TestBundleFile(Base):
    def test_concatenated_in_name_order(self):
        d = self.bundle_dir("/usr/share/ca-certificates/test",
                            [("b.crt", "/CN=B"), ("a.crt", "/CN=A")])
        cabundle.generate(self.root, "test", "/usr/share/ca-certificates/test", "01")
        with open(os.path.join(d, "a.crt")) as a, open(os.path.join(d, "b.crt")) as b:
            expected = a.read() + b.read()
        self.assertEqual(self.read(d, "ca-certificate.crt"), expected)

    def test_bundle_file_skipped_on_rerun(self):
        d = self.bundle_dir("/usr/share/ca-certificates/test", [("a.crt", "/CN=A")])
        cabundle.generate(self.root, "test", "/usr/share/ca-certificates/test", "01")
        first = self.read(d, "ca-certificate.crt")
        names, _ = cabundle.generate(self.root, "test", "/usr/share/ca-certificates/test", "01")
        self.assertEqual(names, ["a.crt"])
        self.assertEqual(self.read(d, "ca-certificate.crt"), first)

    def test_no_bundle_file_with_file_option(self):
        d = self.bundle_dir("/etc/ssl/certs", [("a.crt", "/CN=A")])
        cabundle.generate(self.root, "default", "/etc/ssl/certs", "00",
                          "/etc/ssl/certs/ca-certificates.crt")
        self.assertFalse(os.path.exists(os.path.join(d, "ca-certificate.crt")))
        self.assertFalse(os.path.exists(os.path.join(d, "ca-certificates.crt")))


class TestHashLinks(Base):
    def test_one_link_per_certificate(self):
        d = self.bundle_dir("/etc/ssl/certs", [("a.crt", "/CN=A"), ("b.crt", "/CN=B")])
        cabundle.generate(self.root, "default", "/etc/ssl/certs", "00",
                          "/etc/ssl/certs/ca-certificates.crt")
        for name in ("a.crt", "b.crt"):
            link = os.path.join(d, openssl_hash(os.path.join(d, name)) + ".0")
            self.assertEqual(os.readlink(link), name)

    def test_shared_hash_suffixes(self):
        certs = [("c%d.crt" % i, "/CN=Same") for i in range(3)]
        d = self.bundle_dir("/etc/ssl/certs", certs)
        h = openssl_hash(os.path.join(d, "c0.crt"))
        cabundle.generate(self.root, "default", "/etc/ssl/certs", "00",
                          "/etc/ssl/certs/ca-certificates.crt")
        targets = sorted(os.readlink(os.path.join(d, "%s.%d" % (h, i))) for i in range(3))
        self.assertEqual(targets, ["c0.crt", "c1.crt", "c2.crt"])

    def test_more_than_ten_shared_hashes_fails(self):
        self.bundle_dir("/etc/ssl/certs", [("c%02d.crt" % i, "/CN=Same") for i in range(11)])
        with self.assertRaises(cabundle.CABundleError):
            cabundle.generate(self.root, "default", "/etc/ssl/certs", "00")

    def test_rerun_creates_no_new_links(self):
        d = self.bundle_dir("/etc/ssl/certs", [("a.crt", "/CN=A")])
        for _ in range(2):
            cabundle.generate(self.root, "default", "/etc/ssl/certs", "00",
                              "/etc/ssl/certs/ca-certificates.crt")
        self.assertEqual(len([n for n in os.listdir(d) if cabundle.LINK_RE.match(n)]), 1)


class TestODL(Base):
    def test_default_bundle_matches_handwritten_file(self):
        self.bundle_dir("/etc/ssl/certs", [("a.crt", "/CN=A")])
        _, odl = cabundle.generate(self.root, "default", "/etc/ssl/certs", "00",
                                   "/etc/ssl/certs/ca-certificates.crt")
        self.assertEqual(odl, "/etc/amx/tr181-security/defaults.d/00_default.odl")
        self.assertEqual(self.read(odl.lstrip("/")), DEFAULT_ODL)

    def test_test_bundle_matches_handwritten_file(self):
        self.bundle_dir("/usr/share/ca-certificates/test/", [("ca.crt", "/CN=Test CA")])
        _, odl = cabundle.generate(self.root, "test", "/usr/share/ca-certificates/test/", "01")
        self.assertEqual(odl, "/etc/amx/tr181-security/defaults.d/01_test.odl")
        self.assertEqual(self.read(odl.lstrip("/")), TEST_ODL)


class TestErrors(Base):
    def check_error(self, *args):
        with self.assertRaises(cabundle.CABundleError):
            cabundle.generate(self.root, *args)

    def test_invalid_name(self):
        self.bundle_dir("/c", [("a.crt", "/CN=A")])
        for name in ("1abc", "", "a.b", "a b"):
            self.check_error(name, "/c", "01")

    def test_invalid_order(self):
        self.bundle_dir("/c", [("a.crt", "/CN=A")])
        for order in ("1", "001", "ab"):
            self.check_error("c", "/c", order)

    def test_relative_paths(self):
        self.bundle_dir("/c", [("a.crt", "/CN=A")])
        self.check_error("c", "c", "01")
        self.check_error("c", "/c", "01", "c/bundle.crt")

    def test_missing_or_empty_directory(self):
        self.check_error("c", "/missing", "01")
        os.makedirs(os.path.join(self.root, "empty"))
        self.check_error("c", "/empty", "01")

    def test_unreadable_certificate(self):
        d = self.bundle_dir("/c", [])
        with open(os.path.join(d, "bad.crt"), "w") as f:
            f.write("not a certificate\n")
        self.check_error("c", "/c", "01")

    def test_main_exit_codes(self):
        self.bundle_dir("/c", [("a.crt", "/CN=A")])
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            ok = cabundle.main(["--root", self.root, "--name", "c", "--dir", "/c", "--order", "05"])
            bad = cabundle.main(["--root", self.root, "--name", "9", "--dir", "/c", "--order", "05"])
        self.assertEqual((ok, bad), (0, 1))
        self.assertIn("c: 1 certificate(s), /etc/amx/tr181-security/defaults.d/05_c.odl",
                      out.getvalue())
        self.assertIn("error", err.getvalue())


class TestReproducibility(Base):
    def test_same_input_same_output(self):
        d = self.bundle_dir("/c", [("a.crt", "/CN=A"), ("b.crt", "/CN=B")])
        other = tempfile.mkdtemp()
        try:
            shutil.copytree(d, os.path.join(other, "c"))
            cabundle.generate(self.root, "c", "/c", "03")
            cabundle.generate(other, "c", "/c", "03")
            for rel in ("c/ca-certificate.crt", "etc/amx/tr181-security/defaults.d/03_c.odl"):
                with open(os.path.join(self.root, rel)) as a, open(os.path.join(other, rel)) as b:
                    self.assertEqual(a.read(), b.read())
            links = sorted((n, os.readlink(os.path.join(d, n))) for n in os.listdir(d)
                           if cabundle.LINK_RE.match(n))
            other_links = sorted((n, os.readlink(os.path.join(other, "c", n)))
                                 for n in os.listdir(os.path.join(other, "c"))
                                 if cabundle.LINK_RE.match(n))
            self.assertEqual(links, other_links)
        finally:
            shutil.rmtree(other)


if __name__ == "__main__":
    unittest.main()
