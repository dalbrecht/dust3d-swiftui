"""Keep the bundled license notices complete for the libraries in the core checkout."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
_specification = importlib.util.spec_from_file_location(
    'third_party_notices', ROOT / 'script/third_party_notices.py')
notices = importlib.util.module_from_spec(_specification)
_specification.loader.exec_module(notices)

EXCERPTS = {
    'Eigen/src/LU/arch/InverseSize4.h': '// Copyright (c) 2001 Intel Corporation.\n// See LEGAL.TXT\n',
    'Eigen/src/Core/arch/Default/Half.h': '// Copyright (c) Fabian Giesen, 2016\n// SUCH DAMAGE.\n',
    'Eigen/src/Geometry/AlignedBox.h': '// Software License Agreement\n// POSSIBILITY OF SUCH DAMAGE.\n',
    'Eigen/src/OrderingMethods/Eigen_Colamd.h':
        '//   The authors of the code itself\n//       http://www.suitesparse.com\n',
    'Eigen/src/SparseCore/SparseColEtree.h': ' * -- SuperLU routine --\n * the code was modified\n',
    'Eigen/src/OrderingMethods/Amd.h': 'NOTE: this routine\nas stated at the top\n',
    'Eigen/src/SparseCholesky/SimplicialCholesky_impl.h': 'NOTE: these functions\nas stated at the top\n',
    'Eigen/src/Core/arch/Default/BFloat16.h': '/* Copyright 2017\nlimitations under the License.\n',
}


class ThirdPartyNoticesTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.directory = Path(directory.name)
        self.core = self.directory / 'core'
        for path, text in EXCERPTS.items():
            self.write('third_party/eigen/' + path, '#pragma once\n' + text + 'int code;\n')
        for name in ('MPL2', 'BSD', 'APACHE', 'README', 'MINPACK'):
            self.write('third_party/eigen/COPYING.' + name, f'/*\n{name} text\n*/\n')
        for path in ('autoremesher/LICENSE', 'autoremesher/thirdparty/isotropicremesher/LICENSE', 'earcut.hpp/LICENSE'):
            self.write('third_party/' + path, path + ' text\n')
        self.write('third_party/rapidxml-1.13/license.txt', 'RapidXML\r\ntext\r\n')
        self.write('third_party/json/LICENSE.MIT', 'Niels Lohmann\n\nPermission is hereby granted\nEND\n')
        self.write('third_party/GuigueDevillers03/tri_tri_intersect.c', 'int code;\n')
        self.write('dust3d/base/vector2.h',
                   ' *  Copyright (c) 1970-2003, Wm. Randolph Franklin\n\n *  THE SOFTWARE IS PROVIDED\n */\n')
        self.write('native/Engine/FbxDocument.cc', '/*\nMIT License\nJakub Skořepa\nSOFTWARE.\n*/\n')

    def write(self, path, text):
        target = self.core / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(text.encode('utf-8'))

    def assert_rejected(self, message):
        with self.assertRaisesRegex(notices.NoticeError, message):
            notices.render(self.core)

    def test_includes_each_license_without_code_or_comment_markers(self):
        text = notices.render(self.core)
        for expected in ('MPL2 text', 'BSD text', 'APACHE text', 'autoremesher/LICENSE text', 'RapidXML\ntext',
                         'Niels Lohmann', 'Jakub Skořepa', '\n Copyright (c) 1970-2003, Wm. Randolph Franklin\n',
                         '\nSee LEGAL.TXT\n'):
            self.assertIn(expected, text)
        for unexpected in ('int code', '#pragma', 'MINPACK', '/*', '*/', '\r'):
            self.assertNotIn(unexpected, text)

    def test_rejects_a_new_library_without_a_notice(self):
        self.write('third_party/newlib/code.h', 'int code;\n')
        self.assert_rejected('newlib')

    def test_rejects_a_new_license_file_in_a_known_library(self):
        self.write('third_party/autoremesher/thirdparty/other/LICENSE', 'Other text\n')
        self.assert_rejected('thirdparty/other/LICENSE')

    def test_rejects_a_missing_or_moved_notice(self):
        self.write('native/Engine/FbxDocument.cc', 'int code;\n')
        self.assert_rejected('FbxDocument.cc no longer contains')
        (self.core / 'native/Engine/FbxDocument.cc').unlink()
        self.assert_rejected('Cannot read native/Engine/FbxDocument.cc')

    def test_command_checks_the_bundled_file(self):
        output = self.directory / 'notices.txt'
        command = [sys.executable, '-B', str(ROOT / 'script/third_party_notices.py'),
                   '--core', str(self.core), '--output', str(output)]
        self.assertEqual(subprocess.run(command).returncode, 0)
        self.assertEqual(subprocess.run([*command, '--check']).returncode, 0)
        self.write('third_party/earcut.hpp/LICENSE', 'Changed text\n')
        result = subprocess.run([*command, '--check'], text=True, capture_output=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn('does not match the core', result.stderr)


if __name__ == '__main__':
    unittest.main()
