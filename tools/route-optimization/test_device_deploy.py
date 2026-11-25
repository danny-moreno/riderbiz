import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch
import zipfile

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('device_deploy', HERE / 'device_deploy.py')
device = importlib.util.module_from_spec(spec)
spec.loader.exec_module(device)


class DeviceDeploymentTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        sources = ['apps/mobile/lib/main.dart',
                   'apps/mobile/lib/features/dashboard/dashboard_screen.dart',
                   'apps/mobile/lib/features/onboarding/riderbiz_native_app.dart',
                   'apps/mobile/lib/features/onboarding/territory_selector.dart',
                   'apps/mobile/lib/features/onboarding/riderbiz_onboarding.dart',
                   'apps/mobile/lib/theme/riderbiz_logo.dart',
                   'apps/mobile/lib/real_label_probe_main.dart',
                   'apps/mobile/lib/features/workspace/workday_screen.dart',
                   'apps/mobile/lib/features/dashboard/dashboard_shortcut_grid.dart',
                   'apps/mobile/lib/features/dashboard/dashboard_work_actions.dart',
                   'apps/mobile/lib/features/onboarding/native_access_screen.dart',
                   'apps/mobile/lib/features/workspace/vehicle_editor.dart',
                   'apps/mobile/lib/features/workspace/next_stop_sheet.dart',
                   'apps/mobile/lib/features/workspace/zone_load_card.dart',
                   'apps/mobile/assets/brand/riderbiz-color-light.png',
                   'apps/mobile/assets/brand/riderbiz-color-dark.png']
        for name in sources:
            p = self.root / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text('unit source fixture ' + name)
        self.stamp = json.dumps({'revision': device.REVISION, 'entry': 'lib/main.dart',
                                'sources': {n: hashlib.sha256((self.root/n).read_bytes()).hexdigest()
                                            for n in sources}}).encode()
        p = self.root / device.STAMP
        p.parent.mkdir(parents=True)
        p.write_bytes(self.stamp)
        self.apk = self.root / 'apps/mobile/build/app/outputs/flutter-apk/app-profile.apk'
        self.apk.parent.mkdir(parents=True)
        with zipfile.ZipFile(self.apk, 'w') as z:
            z.writestr(device.APK_ASSET, self.stamp)
            for name in sources:
                if name.startswith('apps/mobile/assets/'):
                    z.writestr('assets/flutter_assets/' + name.removeprefix('apps/mobile/'), (self.root/name).read_bytes())
        self.digest = hashlib.sha256(self.apk.read_bytes()).hexdigest()
        self.db = self.root / 'user-data.sqlite'
        self.db.write_bytes(b'keep existing user data')
        self.commands = []
        self.receipts = []
        self.hash_match = True
        self.authorized = True
        self.install_ok = True
        self.stage = 'access'
        self.runner = Mock()

    def process(self, args, **kwargs):
        self.commands.append(args)
        text = 'Success\n'
        code = 0
        if 'get-state' in args:
            text = 'device\n' if self.authorized else 'unauthorized\n'
        elif 'install' in args and not self.install_ok:
            code, text = 1, 'INSTALL_FAILED_UPDATE_INCOMPATIBLE'
        elif 'path' in args:
            text = 'package:/data/app/~~random/com.example.riderbiz/base.apk\n'
        elif 'sha256sum' in args:
            text = (self.digest if self.hash_match else '0'*64) + '  /data/app/base.apk\n'
        elif 'start' in args:
            text = 'Status: ok\n'
        elif 'pidof' in args:
            text = '1234\n'
        elif 'logcat' in args:
            text = '' if self.stage is None else f'I/flutter (1234): RB_UI_STAGE build={device.REVISION} stage={self.stage}\n'
        return subprocess.CompletedProcess(args, code, stdout=text, stderr='')

    def deploy(self, **kwargs):
        clock = iter(range(100)).__next__
        with patch.object(device, 'find_adb', return_value='/sdk/adb'):
            return device.deploy(self.root, ['fvm', 'flutter'], 'RF8M204LPGA', {}, self.runner,
                                 lambda r: self.receipts.append(dict(r)), process=self.process,
                                 monotonic=clock, pause=lambda _: None, **kwargs)

    def test_apk_with_old_logo_bytes_is_rejected_before_installation(self):
        with zipfile.ZipFile(self.apk, 'w') as archive:
            archive.writestr(device.APK_ASSET, self.stamp)
            archive.writestr('assets/flutter_assets/assets/brand/riderbiz-color-light.png', b'old logo')
            archive.writestr('assets/flutter_assets/assets/brand/riderbiz-color-dark.png', b'old logo')
        with self.assertRaises(RuntimeError):
            device.require_apk_stamp(self.apk, self.stamp)

    def test_changed_entry_is_rejected_before_compilation(self):
        (self.root/'apps/mobile/lib/main.dart').write_text('old dashboard')
        with self.assertRaises(RuntimeError): self.deploy()
        self.runner.assert_not_called()
        self.assertEqual(self.commands, [])

    def test_stamp_must_include_dashboard_not_just_a_revision_string(self):
        data = json.loads(self.stamp)
        del data['sources']['apps/mobile/lib/features/dashboard/dashboard_screen.dart']
        (self.root/device.STAMP).write_text(json.dumps(data))
        with self.assertRaises(RuntimeError): device.require_source_stamp(self.root)

    def test_apk_missing_or_old_identity_is_rejected(self):
        for content in [None, b'{"revision":"old"}']:
            with zipfile.ZipFile(self.apk, 'w') as z:
                if content is not None: z.writestr(device.APK_ASSET, content)
            with self.assertRaises(RuntimeError): device.require_apk_stamp(self.apk, self.stamp)

    def test_unauthorized_phone_does_not_trigger_build_or_install(self):
        self.authorized = False
        with self.assertRaises(RuntimeError): self.deploy()
        self.runner.assert_not_called()
        self.assertFalse(any('install' in c for c in self.commands))

    def test_build_failure_does_not_install_preexisting_apk(self):
        self.runner.side_effect = RuntimeError('build failed')
        with self.assertRaises(RuntimeError): self.deploy()
        self.assertFalse(any('install' in c for c in self.commands))

    def test_rejected_signature_does_not_uninstall_or_clear_data(self):
        self.install_ok = False
        with self.assertRaises(RuntimeError): self.deploy()
        self.assertFalse(any('uninstall' in c or 'clear' in c for c in self.commands))
        self.assertEqual(self.db.read_bytes(), b'keep existing user data')

    def test_installed_hash_mismatch_does_not_launch_or_claim_success(self):
        self.hash_match = False
        with self.assertRaises(RuntimeError): self.deploy()
        self.assertFalse(any('start' in c for c in self.commands))
        self.assertNotEqual(self.receipts[-1]['status'], 'APPROVED_NATIVE_ENTRY_VERIFIED')

    def test_launch_verifies_exact_entry_target_and_records_access_without_claiming_dashboard(self):
        result = self.deploy()
        command = self.runner.call_args.args[0]
        self.assertIn('build', command)
        self.assertEqual(command[command.index('-t') + 1], 'lib/main.dart')
        self.assertIn('--dart-define=APPROVED_UI=true', command)
        self.assertEqual(result['status'], 'APPROVED_NATIVE_ENTRY_VERIFIED')
        self.assertFalse(result['dashboard_observed'])
        self.assertEqual(result['stage'], 'access')
        logs = [c for c in self.commands if 'logcat' in c]
        self.assertTrue(all('--pid=1234' in c for c in logs))
        self.assertFalse(any('uninstall' in c or 'clear' in c for c in self.commands))
        self.assertEqual(self.db.read_bytes(), b'keep existing user data')

    def test_matching_runtime_dashboard_is_separately_confirmed(self):
        self.stage = 'dashboard'
        self.assertTrue(self.deploy()['dashboard_observed'])

    def test_missing_runtime_marker_does_not_claim_dashboard(self):
        self.stage = None
        with self.assertRaises(RuntimeError): self.deploy()
        self.assertEqual(self.receipts[-1]['status'], 'APK_INSTALLED_ENTRY_UNOBSERVED')
        self.assertFalse(self.receipts[-1]['dashboard_observed'])

    def test_old_revision_log_cannot_pass(self):
        self.assertIsNone(device.parse_stage('RB_UI_STAGE build=RB-UI-004 stage=dashboard'))
        self.assertIsNone(device.parse_stage('old dashboard rendered'))
        self.assertIsNone(device.parse_stage(f'RB_UI_STAGE build={device.REVISION} stage=dashboard_loaded'))

    def test_unsafe_android_apk_path_is_rejected(self):
        with self.assertRaises(RuntimeError):
            device.verify_installed_hash('package:/data/app/base.apk;echo bad\n', self.digest, self.digest)

    @staticmethod
    def visible_xml(labels, package=device.PACKAGE_ID, bounds='[0,0][100,40]'):
        import html
        return '<hierarchy>' + ''.join(
            '<node package="' + package + '" bounds="' + bounds + '" text="' +
            html.escape(label, quote=True) + '"/>' for label in labels) + '</hierarchy>'

    def test_uid_fallback_reads_all_priorities_and_fresh_main_and_crash_buffers(self):
        self.stage = None
        original = self.process

        def process(args, **kwargs):
            if 'logcat' in args and '--uid=10345' in args:
                self.commands.append(args)
                self.assertEqual(args[args.index('-T') + 1], '1800000001.000')
                self.assertIn('*:V', args)
                self.assertIn('main', args)
                self.assertIn('crash', args)
                return subprocess.CompletedProcess(args, 0, 'W/otherTag: RB_UI_STAGE build=RB-UI-018 stage=access', '')
            result = original(args, **kwargs)
            if 'packages' in args:
                result.stdout = 'package:' + device.PACKAGE_ID + ' uid:10345\n'
            elif 'date' in args:
                result.stdout = '1800000000\n'
            return result

        with patch.object(self, 'process', side_effect=process):
            result = self.deploy()
        self.assertEqual(result['verification_method'], 'application_log')
        self.assertFalse(result['dashboard_observed'])
        self.assertFalse(any('flutter:I' in c or '-c' in c for c in self.commands))

    def test_visible_access_can_verify_a_running_app_when_log_markers_are_absent(self):
        self.stage = None
        original = self.process

        def process(args, **kwargs):
            result = original(args, **kwargs)
            if 'dumpsys' in args:
                result.stdout = 'mCurrentFocus=Window{1 u0 ' + device.PACKAGE_ID + '/.MainActivity}'
            elif 'cat' in args:
                result.stdout = self.visible_xml(['Acceso a RiderBiz', 'Entrar en revisión local'])
            return result

        with patch.object(self, 'process', side_effect=process):
            result = self.deploy()
        self.assertEqual(result['stage'], 'access')
        self.assertEqual(result['verification_method'], 'visible_ui')
        self.assertFalse(result['dashboard_observed'])
        self.assertTrue(any('rm' in c and '-f' in c for c in self.commands))
        self.assertFalse(any('uninstall' in c or 'clear' in c for c in self.commands))

    def test_dashboard_ui_requires_navigation_and_exact_revision(self):
        labels = ['Inicio', 'Jornada', 'Reparto', 'Equipo', 'Más']
        self.assertIsNone(device.parse_visible_stage(self.visible_xml(labels), device.PACKAGE_ID, device.REVISION))
        self.assertIsNone(device.parse_visible_stage(self.visible_xml(labels + ['Revisión OLD']), device.PACKAGE_ID, device.REVISION))
        self.assertEqual(device.parse_visible_stage(
            self.visible_xml(labels + ['Revisión ' + device.REVISION]), device.PACKAGE_ID, device.REVISION), 'dashboard')

    def test_ui_cannot_accept_other_packages_hidden_nodes_or_broken_xml(self):
        labels = ['Acceso a RiderBiz', 'Entrar en revisión local']
        for xml in [self.visible_xml(labels, package='other.app'),
                    self.visible_xml(labels, bounds='[0,0][0,0]'),
                    self.visible_xml(labels).replace('<node ', '<node visible-to-user="false" '), '<not-closed',
                    self.visible_xml(['Acceso a RiderBiz'])]:
            self.assertIsNone(device.parse_visible_stage(xml, device.PACKAGE_ID, device.REVISION))

    def test_another_foreground_app_does_not_trigger_ui_dump(self):
        commands = []

        def capture(args, timeout=30):
            commands.append(args)
            return 'mCurrentFocus=Window{1 other.app/.MainActivity}'

        self.assertIsNone(device.observe_visible_stage(capture, device.PACKAGE_ID, device.REVISION))
        self.assertFalse(any('uiautomator' in c for c in commands))

    def test_current_process_logs_are_not_limited_to_flutter_tag(self):
        result = self.deploy()
        self.assertEqual(result['verification_method'], 'process_log')
        for command in self.commands:
            if 'logcat' in command:
                self.assertIn('--pid=1234', command)
                self.assertIn('*:V', command)
                self.assertNotIn('-s', command[command.index('logcat') + 1:])

    def test_multiple_app_processes_do_not_hide_the_entry(self):
        original = self.process

        def process(args, **kwargs):
            result = original(args, **kwargs)
            if 'pidof' in args:
                result.stdout = '1234 1235\n'
            return result

        with patch.object(self, 'process', side_effect=process):
            self.assertEqual(self.deploy()['process_id'], '1234')

    def test_fatal_crash_is_reported_even_if_a_stage_marker_is_present(self):
        original = self.process

        def process(args, **kwargs):
            result = original(args, **kwargs)
            if 'logcat' in args:
                result.stdout += '\nE/AndroidRuntime: FATAL EXCEPTION: main\n'
            return result

        with patch.object(self, 'process', side_effect=process):
            with self.assertRaisesRegex(RuntimeError, 'se cerró durante el arranque'):
                self.deploy()
        self.assertEqual(self.receipts[-1]['status'], 'APP_CRASHED_DURING_STARTUP')
        self.assertFalse(self.receipts[-1]['dashboard_observed'])

    def test_recheck_existing_apk_neither_compiles_nor_installs(self):
        with patch.object(device, 'find_adb', return_value='/sdk/adb'):
            result = device.verify_installed(self.root, 'RF8M204LPGA', {},
                lambda r: self.receipts.append(dict(r)), process=self.process,
                monotonic=iter(range(100)).__next__, pause=lambda _: None)
        self.assertTrue(result['recheck_only'])
        self.assertEqual(result['stage'], 'access')
        self.assertFalse(any('install' in c or 'uninstall' in c or 'clear' in c for c in self.commands))
        self.runner.assert_not_called()
        self.assertEqual(self.db.read_bytes(), b'keep existing user data')

    def test_recheck_rejects_a_different_installed_apk_before_launch(self):
        self.hash_match = False
        with patch.object(device, 'find_adb', return_value='/sdk/adb'):
            with self.assertRaises(RuntimeError):
                device.verify_installed(self.root, 'RF8M204LPGA', {},
                    lambda r: self.receipts.append(dict(r)), process=self.process)
        self.assertFalse(any('start' in c or 'install' in c for c in self.commands))


if __name__ == '__main__': unittest.main()
