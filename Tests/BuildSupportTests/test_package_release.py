"""The release script must merge both processor types, sign inside out, and notarize only with credentials."""
import hashlib
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
EXTENSIONS = ['Dust3DQuickLookExtension', 'Dust3DThumbnailExtension']

BUILD = r'''#!/usr/bin/env bash
set -euo pipefail
echo "build $DUST3D_TARGET_ARCH $DUST3D_PACKAGE_CONFIGURATION $*" >> "$RELEASE_TEST_LOG"
app="$DUST3D_APP_OUTPUT_DIR/Dust3DEditor.app"
for bundle in "$app" "$app/Contents/PlugIns/Dust3DQuickLookExtension.appex" "$app/Contents/PlugIns/Dust3DThumbnailExtension.appex"; do
    name="$(basename "${bundle%.*}")"
    mkdir -p "$bundle/Contents/MacOS"
    echo "$DUST3D_TARGET_ARCH" > "$bundle/Contents/MacOS/$name"
    printf '<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>%s</string></dict></plist>' "$name" > "$bundle/Contents/Info.plist"
done
'''
TOOLS = {
    'codesign': 'echo "codesign $*" >> "$RELEASE_TEST_LOG"\n',
    'xattr': '',
    'xcrun': '''echo "xcrun $*" >> "$RELEASE_TEST_LOG"
if [ "$1" = notarytool ]; then exit "${RELEASE_TEST_NOTARY_STATUS:-0}"; fi
''',
    # The merged file is a script that stands in for the editor's command-line export.
    'lipo': '''if [ "$1" = -create ]; then
    if cmp -s "$2" "$3"; then echo "both inputs have the same processor type" >&2; exit 1; fi
    cat > "$5" <<'APP'
#!/usr/bin/env bash
echo "export $RELEASE_TEST_ARCH" >> "$RELEASE_TEST_LOG"
for ((i = 0; i < ${RELEASE_TEST_VERTICES:-42}; ++i)); do echo "v 0 0 0"; done > "$3"
for ((i = 0; i < 48; ++i)); do echo "f 1 2 3"; done >> "$3"
APP
    chmod +x "$5"
fi
''',
    'hdiutil': '''echo "hdiutil $1" >> "$RELEASE_TEST_LOG"
last="${!#}"
case "$1" in
    create)
        while [ "$1" != -srcfolder ]; do shift; done
        cp -R "$2" "$last.contents"
        echo image > "$last"
        ;;
    attach) cp -R "$last.contents/." "$RELEASE_TEST_MOUNTED"; mount="$6"; cp -R "$last.contents/." "$mount" ;;
esac
''',
    'arch': '''if [ "$1" = "-${RELEASE_TEST_UNSUPPORTED_ARCH:-none}" ]; then exit 1; fi
export RELEASE_TEST_ARCH="${1#-}"
shift
"$@"
''',
    'shasum': 'exec python3 -c "import hashlib,sys; print(hashlib.sha256(open(sys.argv[1], \'rb\').read()).hexdigest() + \'  \' + sys.argv[1])" "$3"\n',
}


class PackageReleaseTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.temporary = Path(temporary.name)
        root = self.temporary / 'source'
        scripts = root / 'script'
        scripts.mkdir(parents=True)
        shutil.copyfile(ROOT / 'script/package_release.sh', scripts / 'package_release.sh')
        self.write_tool(scripts / 'build_and_run.sh', BUILD)
        self.write_tool(scripts / 'check_file_preview_bundles.sh', '#!/usr/bin/env bash\necho check-previews >> "$RELEASE_TEST_LOG"\n')
        tools = self.temporary / 'tools'
        tools.mkdir()
        for name, body in TOOLS.items():
            self.write_tool(tools / name, '#!/usr/bin/env bash\nset -euo pipefail\n' + body)
        self.script = scripts / 'package_release.sh'
        self.log = self.temporary / 'log'
        self.log.touch()
        self.mounted = self.temporary / 'mounted'
        self.mounted.mkdir()
        self.output = self.temporary / 'output'
        (self.temporary / 'work').mkdir()
        self.environment = {name: value for name, value in os.environ.items() if not name.startswith('DUST3D_')}
        self.environment.update(
            PATH=str(tools) + os.pathsep + os.environ['PATH'], TMPDIR=str(self.temporary / 'work'),
            DUST3D_RELEASE_OUTPUT_DIR=str(self.output), RELEASE_TEST_LOG=str(self.log),
            RELEASE_TEST_MOUNTED=str(self.mounted))

    @staticmethod
    def write_tool(path, text):
        path.write_text(text)
        path.chmod(0o755)

    def run_script(self, *arguments, **environment):
        result = subprocess.run(['bash', str(self.script), *arguments], env=dict(self.environment, **environment),
                                capture_output=True, text=True)
        return result, self.log.read_text().splitlines()

    def test_unsigned_release_holds_both_processor_types_and_one_version(self):
        result, log = self.run_script('1.2.3', DUST3D_BUILD_NUMBER='7')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(log[:2], ['build arm64 release --editor --build-only', 'build x86_64 release --editor --build-only'])
        app = self.mounted / 'Dust3DEditor.app'
        for bundle in [app, *(app / 'Contents/PlugIns' / (name + '.appex') for name in EXTENSIONS)]:
            metadata = plistlib.loads((bundle / 'Contents/Info.plist').read_bytes())
            self.assertEqual((metadata['CFBundleShortVersionString'], metadata['CFBundleVersion']), ('1.2.3', '7'))
        self.assertEqual(os.readlink(self.mounted / 'Applications'), '/Applications')
        signatures = [line for line in log if line.startswith('codesign --force')]
        self.assertEqual([Path(line.split()[-1]).name for line in signatures],
                         [name + '.appex' for name in EXTENSIONS] + ['Dust3DEditor.app'])
        for line in signatures:
            self.assertIn('--options runtime --sign - ', line)
            self.assertNotIn('--timestamp', line)
        self.assertEqual(sum('FilePreview.entitlements' in line for line in signatures), 2)
        self.assertFalse([line for line in log if line.startswith('xcrun')])
        self.assertEqual([line for line in log if line.startswith('export')], ['export arm64', 'export x86_64'])
        image = self.output / 'Dust3D-Editor-1.2.3.dmg'
        self.assertEqual((self.output / (image.name + '.sha256')).read_text().split(),
                         [hashlib.sha256(image.read_bytes()).hexdigest(), image.name])
        self.assertIn('Ad-hoc signed', result.stderr)
        self.assertEqual(list((self.temporary / 'work').iterdir()), [])

    def test_developer_identity_is_timestamped_then_notarized_and_stapled(self):
        identity = 'Developer ID Application: Example (TEAM)'
        result, log = self.run_script('1.2.3', DUST3D_SIGNING_IDENTITY=identity, DUST3D_NOTARY_PROFILE='profile')
        self.assertEqual(result.returncode, 0, result.stderr)
        signatures = [line for line in log if line.startswith('codesign --force')]
        self.assertEqual(len(signatures), 4)
        self.assertTrue(all('--timestamp' in line and identity in line for line in signatures))
        self.assertTrue(signatures[-1].endswith('.dmg'))
        steps = [' '.join(line.split()[1:3]) for line in log if line.startswith('xcrun')]
        self.assertEqual([step.split()[0] for step in steps], ['notarytool', 'stapler', 'stapler'])
        self.assertLess(log.index(signatures[-1]), next(i for i, line in enumerate(log) if 'notarytool' in line))
        self.assertNotIn('Ad-hoc signed', result.stderr)

    def test_rejected_notarization_keeps_the_previous_release(self):
        self.output.mkdir()
        previous = self.output / 'Dust3D-Editor-1.2.3.dmg'
        previous.write_bytes(b'previous')
        result, _ = self.run_script('1.2.3', DUST3D_SIGNING_IDENTITY='Developer ID', DUST3D_NOTARY_PROFILE='profile',
                                    RELEASE_TEST_NOTARY_STATUS='69')
        self.assertEqual(result.returncode, 69)
        self.assertEqual(previous.read_bytes(), b'previous')

    def test_failed_packaged_export_publishes_nothing(self):
        result, _ = self.run_script('1.2.3', RELEASE_TEST_VERTICES='41')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.output.exists())

    def test_unsupported_processor_type_is_reported(self):
        result, log = self.run_script('1.2.3', RELEASE_TEST_UNSUPPORTED_ARCH='x86_64')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Skipping the x86_64 launch check', result.stderr)
        self.assertEqual([line for line in log if line.startswith('export')], ['export arm64'])

    def test_invalid_input_stops_before_building(self):
        for arguments, environment in [([], {}), (['1.2'], {}), (['v1.2.3'], {}),
                                       (['1.2.3'], {'DUST3D_BUILD_NUMBER': '0'}),
                                       (['1.2.3'], {'DUST3D_NOTARY_PROFILE': 'profile'})]:
            with self.subTest(arguments=arguments, environment=environment):
                result, log = self.run_script(*arguments, **environment)
                self.assertEqual(result.returncode, 2)
                self.assertEqual(log, [])


if __name__ == '__main__':
    unittest.main()
