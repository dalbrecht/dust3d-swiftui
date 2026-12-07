"""Contracts for isolated local-core builds."""
import importlib.util
import json
from pathlib import Path
import tempfile
import signal
import subprocess
import sys
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[2] / 'script' / 'local_core_integration.py'
sys.path.insert(0, str(SCRIPT.parent))
spec = importlib.util.spec_from_file_location('local_core_integration', SCRIPT)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class LocalCoreIntegrationTests(unittest.TestCase):
    def test_xctest_only_discovery_switch_is_supported(self):
        self.assertEqual(module.validate_arguments(['test', '--disable-swift-testing']), [])

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.resolved = self.root / 'Package.resolved'
        self.snapshot = self.root / 'snapshot'
        self.resolved.write_bytes(b'{"pins":[{"identity":"dust3d-core","state":{"revision":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}}]}\n')
        module.save_resolved(self.resolved, self.snapshot)

    def test_test_workspace_is_removed_on_success_and_failure(self):
        app, core, builds = (self.root / name for name in ('app', 'core', 'builds'))
        app.mkdir()
        core.mkdir()
        (core / 'source').write_text('keep')
        for failure in (None, ValueError('test failed')):
            with self.subTest(failure=failure):
                def execute(app, core, work, *_, **options):
                    (work / 'artifact').write_text('discard')
                    (work / 'linked-core').symlink_to(core, target_is_directory=True)
                    if failure:
                        raise failure

                with patch.object(module, 'verify_core_inputs'), patch.object(module, 'identity'), \
                        patch.object(module, 'run_in_workspace', side_effect=execute):
                    if failure:
                        with self.assertRaisesRegex(ValueError, 'test failed'):
                            module.run(app, core, builds, ['test'])
                    else:
                        module.run(app, core, builds, ['test'])
                self.assertEqual(list(builds.iterdir()), [])
                self.assertEqual((core / 'source').read_text(), 'keep')

    def test_explicit_retention_and_artifact_commands_keep_workspace(self):
        app, core, builds = (self.root / name for name in ('app', 'core', 'builds'))
        app.mkdir()
        core.mkdir()
        for arguments, keep_work in [
            (['test'], True),
            (['test', '--enable-code-coverage'], False),
            (['build'], False),
        ]:
            with self.subTest(arguments=arguments, keep_work=keep_work):
                with patch.object(module, 'verify_core_inputs'), patch.object(module, 'identity'), \
                        patch.object(module, 'run_in_workspace') as execute:
                    module.run(app, core, builds, arguments, keep_work=keep_work)
                self.assertTrue(execute.call_args.args[2].is_dir())

    def test_cleanup_failure_preserves_original_command_status(self):
        def fail(_work, _execute):
            raise subprocess.CalledProcessError(23, ['swift'])

        with patch.object(module.shutil, 'rmtree', side_effect=OSError('cleanup failed')):
            with self.assertRaises(subprocess.CalledProcessError) as failure:
                module.run_disposable_test(self.root, fail)
        self.assertEqual(failure.exception.returncode, 23)

    def test_termination_stops_the_child_group_before_removing_scratch(self):
        def execute(work, run_command):
            self.assertTrue(work.exists())
            run_command(['swift'], check=True)

        for interrupted_by in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT):
            with self.subTest(interrupted_by=interrupted_by):
                with patch.object(module.subprocess, 'Popen') as popen, patch.object(module.os, 'killpg') as kill:
                    child = popen.return_value.__enter__.return_value
                    child.pid = 1234
                    child.poll.return_value = 0

                    def wait():
                        # The group can still contain workers after its leader exits.
                        signal.raise_signal(interrupted_by)
                        self.assertEqual(len(list(self.root.glob('local-core-*'))), 1)
                        return 0

                    child.wait.side_effect = wait
                    with self.assertRaises(SystemExit) as termination:
                        module.run_disposable_test(self.root, execute)
                    kill.assert_called_once_with(1234, signal.SIGKILL)
                    popen.assert_called_once_with(['swift'], start_new_session=True)
                self.assertEqual(termination.exception.code, 128 + interrupted_by)
                self.assertEqual(list(self.root.glob('local-core-*')), [])

    def test_interrupt_during_spawn_still_stops_the_child_group(self):
        with patch.object(module.subprocess, 'Popen') as popen, patch.object(module.os, 'killpg') as kill:
            child = popen.return_value
            child.pid = 1234

            def enter():
                signal.raise_signal(signal.SIGINT)
                return child

            child.__enter__.side_effect = enter
            with self.assertRaises(SystemExit) as termination:
                module.run_disposable_test(
                    self.root, lambda _work, execute: execute(['swift'], check=True))
            kill.assert_called_once_with(1234, signal.SIGKILL)
            child.__exit__.assert_called_once()
        self.assertEqual(termination.exception.code, 128 + signal.SIGINT)
        self.assertEqual(list(self.root.glob('local-core-*')), [])

    def test_invalid_pin_is_rejected_before_snapshot(self):
        for state in [None, [], "bad"]:
            self.resolved.write_text(json.dumps({"pins": [{"identity": "dust3d-core", "state": state}]}))
            with self.assertRaisesRegex(ValueError, 'dust3d-core'):
                module.save_resolved(self.resolved, self.root / 'invalid')

    def test_missing_resolved_is_restored_exactly(self):
        self.resolved.unlink()
        module.restore_resolved(self.resolved, self.snapshot)
        self.assertEqual(self.resolved.read_bytes(), b'{"pins":[{"identity":"dust3d-core","state":{"revision":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"}}]}\n')

    def test_changed_resolved_and_corrupt_snapshot_are_rejected(self):
        self.resolved.write_bytes(b'changed')
        with self.assertRaisesRegex(ValueError, 'changed'):
            module.restore_resolved(self.resolved, self.snapshot)
        self.resolved.unlink()
        self.snapshot.write_bytes(b'corrupt')
        with self.assertRaisesRegex(ValueError, 'corrupt'):
            module.restore_resolved(self.resolved, self.snapshot)
        self.assertFalse(self.resolved.exists())

    def test_selection_requires_one_edited_dependency_at_exact_path(self):
        state = self.root / 'workspace-state.json'
        core = self.root / 'core'
        core.mkdir()
        def write(path, name='edited'):
            state.write_text(json.dumps({'object': {'dependencies': [{'packageRef': {'identity': 'dust3d-core'}, 'state': {'name': name, 'path': str(path)}}]}}))
        write(core)
        module.verify_selection(state, core)
        write(self.root / 'other')
        with self.assertRaisesRegex(ValueError, 'selected'):
            module.verify_selection(state, core)
        write(core, 'sourceControlCheckout')
        with self.assertRaisesRegex(ValueError, 'selected'):
            module.verify_selection(state, core)

    def test_snapshot_comparison_rejects_changed_copied_file(self):
        source = self.root / 'source'
        target = self.root / 'copy'
        source.mkdir()
        target.mkdir()
        (source / 'input').write_text('original')
        (target / 'input').write_text('original')
        module.verify_snapshot(source, target, [b'input'])
        (target / 'input').write_text('changed')
        with self.assertRaisesRegex(ValueError, 'snapshot'):
            module.verify_snapshot(source, target, [b'input'])

    def test_cli_rejects_path_or_cache_overrides(self):
        for args in [['build', '--package-path=/tmp/other'], ['build', '--chdir', '/tmp'],
                     ['test', '--scratch-path=/tmp/cache'], ['build', '-Xlinker', 'evil']]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                module.validate_arguments(args)
        module.validate_arguments(['test', '--filter', 'ExampleTests'])

    def test_animation_flags_are_recorded_for_the_local_build(self):
        self.assertEqual(module.validate_arguments([
            'test', '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_FISH_IDLE',
            '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_GENERATED_RIG'
        ]), ['MOTE3D_EXPERIMENTAL_FISH_IDLE', 'MOTE3D_EXPERIMENTAL_GENERATED_RIG'])

    def test_animation_product_is_enabled_after_local_core_selection(self):
        features = ['MOTE3D_EXPERIMENTAL_FISH_IDLE', 'MOTE3D_EXPERIMENTAL_GENERATED_RIG']
        original = {'DUST3D_EXPERIMENTAL_ANIMATION': '1', 'OTHER': 'retained'}
        for command, selected, enabled in [
            ('package', features, False), ('build', features, True), ('test', features, True),
            ('test', features[:1], False), ('test', features[1:], False), ('build', [], False),
        ]:
            with self.subTest(command=command, selected=selected):
                result = module.environment_for_swift_command(original, command, selected)
                self.assertEqual(result.get('DUST3D_EXPERIMENTAL_ANIMATION'), '1' if enabled else None)
                self.assertEqual(result['OTHER'], 'retained')
        self.assertEqual(original['DUST3D_EXPERIMENTAL_ANIMATION'], '1')

    def test_generated_rig_flag_is_distinct_and_recorded(self):
        self.assertEqual(module.validate_arguments([
            'test', '--filter', 'GeneratedRigTests', '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_GENERATED_RIG'
        ]), ['MOTE3D_EXPERIMENTAL_GENERATED_RIG'])

    def test_rig_template_compiler_flag_is_recorded_for_isolated_candidate(self):
        self.assertEqual(module.validate_arguments([
            'test', '--filter', 'RigTemplateMeshTests', '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_RIG_TEMPLATE'
        ]), ['MOTE3D_EXPERIMENTAL_RIG_TEMPLATE'])

    def test_hollow_compiler_flag_is_explicit_and_returned_for_build_identity(self):
        self.assertEqual(module.validate_arguments([
            'test', '--filter', 'HollowNativeHistoryTests', '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_HOLLOW'
        ]), ['MOTE3D_EXPERIMENTAL_HOLLOW'])
        self.assertEqual(module.validate_arguments(['build', '--product', 'Dust3DEditor']), [])
        for args in [
            ['build', '-Xswiftc', '-DOTHER_FEATURE'], ['build', '-Xswiftc'],
            ['build', '-Xswiftc', '-DMOTE3D_EXPERIMENTAL_HOLLOW', '-Xswiftc', '-DOTHER_FEATURE'],
        ]:
            with self.subTest(args=args), self.assertRaises(ValueError):
                module.validate_arguments(args)

    def test_gitlink_directory_is_a_non_compiled_input(self):
        from unittest.mock import patch
        source, target = self.root / 'source', self.root / 'copy'
        source.mkdir()
        (source / '.standards').mkdir()
        (source / '.standards' / 'ignored').write_text('not compiled')
        with patch.object(module.build_identity, 'git', return_value=b'.standards\0'):
            module.copy_source(source, target, {b'.standards': b'a' * 40})
        self.assertTrue((target / '.standards').is_dir())
        self.assertEqual(list((target / '.standards').iterdir()), [])
        module.verify_snapshot(source, target, [b'.standards'], {b'.standards': b'a' * 40})
        with self.assertRaises(ValueError):
            module.verify_snapshot(source, target, [b'.standards'], {})

    def test_failed_command_runs_validation_and_preserves_command_status(self):
        import subprocess
        calls = []
        def fail():
            raise subprocess.CalledProcessError(23, ['swift'])
        def validate():
            calls.append('validated')
            raise ValueError('snapshot changed')
        with self.assertRaises(subprocess.CalledProcessError) as failure:
            module.run_guarded(fail, validate)
        self.assertEqual(failure.exception.returncode, 23)
        self.assertEqual(calls, ['validated'])

    def test_selected_package_link_must_target_core(self):
        core = self.root / 'core'
        core.mkdir()
        link = self.root / 'link'
        link.symlink_to(core)
        module.verify_package_link(link, core)
        link.unlink()
        link.symlink_to(self.root)
        with self.assertRaisesRegex(ValueError, 'selected'):
            module.verify_package_link(link, core)

    def test_absolute_internal_symlink_cannot_write_through_snapshot(self):
        from unittest.mock import patch
        source, target = self.root / 'source', self.root / 'copy'
        source.mkdir()
        (source / 'original').write_text('safe')
        (source / 'link').symlink_to(source / 'original')
        with patch.object(module.build_identity, 'git', return_value=b'link\0original\0'):
            with self.assertRaisesRegex(ValueError, 'symlink'):
                module.copy_source(source, target, {})
        self.assertEqual((source / 'original').read_text(), 'safe')
        self.assertFalse((target / 'link').is_symlink())

    def test_reentering_relative_app_link_is_rejected(self):
        from unittest.mock import patch
        source, target = self.root.resolve() / 'source', self.root.resolve() / 'copy'
        source.mkdir()
        (source / 'original').write_text('safe')
        # Relative, but climbs to filesystem root before re-entering this checkout.
        reentry = '../' * len(source.parts) + str(source / 'original').lstrip('/')
        (source / 'link').symlink_to(reentry)
        self.assertEqual((source / 'link').resolve(), source / 'original')
        with patch.object(module.build_identity, 'git', return_value=b'link\0original\0'):
            with self.assertRaisesRegex(ValueError, 'symlink'):
                module.copy_source(source, target, {})
        self.assertFalse((target / 'link').is_symlink())

    def test_core_symlinked_external_or_ignored_input_is_rejected(self):
        from unittest.mock import patch
        core = self.root / 'core'
        core.mkdir()
        hidden = self.root / 'ignored-target'
        hidden.write_text('first')
        (core / 'source.cc').symlink_to(hidden)
        with patch.object(module.build_identity, 'git', return_value=b'source.cc\0'):
            with self.assertRaisesRegex(ValueError, 'symlink'):
                module.verify_no_input_symlinks(core)
            hidden.write_text('second')
            with self.assertRaisesRegex(ValueError, 'symlink'):
                module.verify_no_input_symlinks(core)

    def test_core_input_under_symlinked_parent_is_rejected(self):
        from unittest.mock import patch
        core, outside = self.root / 'core', self.root / 'outside'
        core.mkdir()
        outside.mkdir()
        (outside / 'source.cc').write_text('code')
        (core / 'linked').symlink_to(outside, target_is_directory=True)
        with patch.object(module.build_identity, 'git', return_value=b'linked/source.cc\0'):
            with self.assertRaisesRegex(ValueError, 'symlink'):
                module.verify_no_input_symlinks(core)

    def test_core_ignored_swift_input_is_rejected(self):
        import subprocess
        core = self.root / 'real-core'
        core.mkdir()
        subprocess.run(['git', 'init', '-q', str(core)], check=True)
        (core / '.gitignore').write_text('ignored.swift\n')
        (core / 'ignored.swift').write_text('let hidden = 1\n')
        with self.assertRaisesRegex(ValueError, 'ignored'):
            module.verify_core_inputs(core)
        (core / 'ignored.swift').unlink()
        module.verify_core_inputs(core)
        (core / 'ignored.swift').write_text('let hidden = 2\n')
        with self.assertRaisesRegex(ValueError, 'ignored'):
            module.verify_core_inputs(core)

    def test_corrupt_workspace_state_fails_closed(self):
        state = self.root / 'workspace-state.json'
        state.write_text('{}')
        with self.assertRaises(ValueError):
            module.verify_selection(state, self.root)
