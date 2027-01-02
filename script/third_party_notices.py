#!/usr/bin/env python3
"""Write or check the license notices of the libraries compiled into the app.

The engine comes from the pinned dust3d-core package, so each notice is read from that checkout. `--check` fails when
the bundled file differs from the checkout, or when the checkout holds a library or license file not listed here.
"""
import argparse
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'Sources/Dust3DRendering/ApplicationThirdPartyNotices.txt'
SEPARATOR = '=' * 72

INTRODUCTION = '''Mote3D contains the software listed below. Each part stays under its own license.

The source of every part is in the third_party, dust3d and native folders of
https://github.com/dalbrecht/dust3d-core
Choose Build Diagnostics in the app menu to see the exact core revision in this copy.'''

EIGEN = 'third_party/eigen/'
MIT_TEXT = ('third_party/json/LICENSE.MIT', r'^Permission is hereby granted', None)

# Each notice has a title, an optional explanation, and its texts. A text is a whole file, or a file with the patterns
# of its first and last lines (None means the end of the file). Comment markers are removed from excerpts.
NOTICES = (
    ('Eigen 5.0.1', '''Eigen is under the Mozilla Public License 2.0, except for the parts listed after it.
Its source code is available at no charge from the address above, in third_party/eigen,
and from https://gitlab.com/libeigen/eigen''', (EIGEN + 'COPYING.MPL2',)),
    ('Eigen: Intel MKL support', None, (EIGEN + 'COPYING.BSD',)),
    ('Eigen: 4x4 matrix inverse', None, (
        (EIGEN + 'Eigen/src/LU/arch/InverseSize4.h', r'Copyright \(c\) 2001 Intel Corporation\.', r'LEGAL\.TXT'),)),
    ('Eigen: half-precision conversion', None, (
        (EIGEN + 'Eigen/src/Core/arch/Default/Half.h', r'^// Copyright \(c\) Fabian Giesen, 2016', r'SUCH DAMAGE'),)),
    ('Eigen: AlignedBox::transform', None, (
        (EIGEN + 'Eigen/src/Geometry/AlignedBox.h', r'Software License Agreement', r'POSSIBILITY OF SUCH DAMAGE'),)),
    ('Eigen: COLAMD', 'Eigen contains a modified version of COLAMD.', (
        (EIGEN + 'Eigen/src/OrderingMethods/Eigen_Colamd.h', r'The authors of the code itself', r'suitesparse\.com'),)),
    ('Eigen: SuperLU', '''Eigen's sparse LU files are modified versions of SuperLU files, versions 2.0 to 4.1.
They carry this notice, with the version and date of each original.''', (
        (EIGEN + 'Eigen/src/SparseCore/SparseColEtree.h', r'SuperLU routine', r'the code was modified'),)),
    ('Eigen: CSparse and LDL', None, (
        (EIGEN + 'Eigen/src/OrderingMethods/Amd.h', r'^NOTE: this routine', r'as stated at the top'),
        (EIGEN + 'Eigen/src/SparseCholesky/SimplicialCholesky_impl.h', r'^NOTE: these functions',
         r'as stated at the top'))),
    ('Eigen: bfloat16', None, (
        (EIGEN + 'Eigen/src/Core/arch/Default/BFloat16.h', r'^/\* Copyright 2017', r'limitations under the License'),
        EIGEN + 'COPYING.APACHE')),
    ('AutoRemesher', None, ('third_party/autoremesher/LICENSE',)),
    ('Isotropic Remesher', None, ('third_party/autoremesher/thirdparty/isotropicremesher/LICENSE',)),
    ('Point in polygon test', '''Used by the engine and by Isotropic Remesher.
Translated from https://wrf.ecse.rpi.edu/Research/Short_Notes/pnpoly.html''', (
        ('dust3d/base/vector2.h', r'Copyright \(c\) 1970-2003', r'THE SOFTWARE IS PROVIDED'),)),
    ('Triangle-triangle overlap test', '''By Philippe Guigue and Olivier Devillers, from "Fast and Robust Triangle-Triangle
Overlap Test Using Orientation Predicates", Journal of Graphics Tools, 8(1), 2003.
The source names no copyright holder. It was published in the journal's code archive,
https://github.com/erich666/jgt-code, under the MIT License:''', (MIT_TEXT,)),
    ('Earcut', None, ('third_party/earcut.hpp/LICENSE',)),
    ('RapidXML 1.13', None, ('third_party/rapidxml-1.13/license.txt',)),
    ('JSON for Modern C++', None, ('third_party/json/LICENSE.MIT',)),
    ('JSON for Modern C++: number and text conversion', '''The Grisu2 implementation is Copyright (c) 2009 Florian Loitsch.
The UTF-8 decoder is Copyright (c) 2008-2009 Bjoern Hoehrmann <bjoern@hoehrmann.de>.
Both are under the MIT License:''', (MIT_TEXT,)),
    ('FBX file footer', None, (
        ('native/Engine/FbxDocument.cc', r'^MIT License', r'^SOFTWARE\.'),)),
)

LIBRARIES = {'GuigueDevillers03', 'autoremesher', 'earcut.hpp', 'eigen', 'json', 'rapidxml-1.13'}
# License files with no notice of their own.
UNUSED = {
    EIGEN + 'COPYING.README',  # Only points to the other files.
    EIGEN + 'COPYING.MINPACK',  # Covers Eigen's unsupported nonlinear solvers, which dust3d-core does not contain.
}
LICENSE_NAME = re.compile(r'licen[sc]e|copying|notice|copyright', re.IGNORECASE)


class NoticeError(Exception):
    """The core checkout does not match the notices listed here."""


def read(core, source):
    """Return a license file, or the excerpt of a source file that `source` selects."""
    path, first, last = (source, None, None) if isinstance(source, str) else source
    try:
        text = (core / path).read_text(encoding='utf-8')
    except (OSError, UnicodeError) as error:
        raise NoticeError(f'Cannot read {path}: {error}') from error
    lines = [line.rstrip() for line in text.splitlines()]
    if first is not None:
        begin = next((i for i, line in enumerate(lines) if re.search(first, line)), None)
        if begin is None:
            raise NoticeError(f'{path} no longer contains "{first}"')
        end = len(lines) - 1
        if last is not None:
            end = next((i for i in range(begin, len(lines)) if re.search(last, lines[i])), None)
            if end is None:
                raise NoticeError(f'{path} no longer contains "{last}"')
        lines = [re.sub(r'^\s*(?://|/?\*)\s?', '', line) for line in lines[begin:end + 1]]
    elif lines and lines[0] == '/*' and lines[-1] == '*/':
        lines = lines[1:-1]
    text = '\n'.join(lines).strip('\n')
    if not text.strip():
        raise NoticeError(f'{path} is empty')
    return text


def check_inventory(core):
    """Reject a library or license file in the core that has no notice here."""
    third_party = core / 'third_party'
    if not third_party.is_dir():
        raise NoticeError(f'{third_party} is missing')
    unlisted = {path.name for path in third_party.iterdir() if path.is_dir()} - LIBRARIES
    if unlisted:
        raise NoticeError('No notice for these libraries: ' + ', '.join(sorted(unlisted)))
    listed = {source if isinstance(source, str) else source[0] for _, _, sources in NOTICES for source in sources}
    found = {path.relative_to(core).as_posix() for path in third_party.rglob('*')
             if path.is_file() and LICENSE_NAME.search(path.name)}
    unlisted = found - listed - UNUSED
    if unlisted:
        raise NoticeError('No notice for these license files: ' + ', '.join(sorted(unlisted)))


def render(core):
    """Return the bundled text for the libraries in this core checkout."""
    check_inventory(core)
    sections = [INTRODUCTION]
    for title, explanation, sources in NOTICES:
        texts = [explanation] if explanation else []
        texts += [read(core, source) for source in sources]
        sections.append('\n\n'.join([f'{SEPARATOR}\n{title}\n{SEPARATOR}', *texts]))
    return '\n\n'.join(sections) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--core', type=Path, required=True, help='dust3d-core checkout')
    parser.add_argument('--output', type=Path, default=OUTPUT)
    parser.add_argument('--check', action='store_true', help='compare instead of writing')
    arguments = parser.parse_args()
    try:
        text = render(arguments.core)
        if not arguments.check:
            arguments.output.write_text(text, encoding='utf-8')
        elif arguments.output.read_text(encoding='utf-8') != text:
            raise NoticeError(f'{arguments.output} does not match the core. Run script/third_party_notices.py --core '
                              f'{arguments.core}')
    except (NoticeError, OSError, UnicodeError) as error:
        print(f'Third-party notices: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
