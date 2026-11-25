#!/usr/bin/env python3
"""Build, install without deleting user data, and verify the Android entry point."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time
import zipfile
import uuid
import xml.etree.ElementTree as ET

REVISION = 'RB-UI-018'
PACKAGE_ID = 'com.example.riderbiz.riderbiz_mobile'
STAMP = Path('apps/mobile/assets/metadata/riderbiz-build.json')
APK_ASSET = 'assets/flutter_assets/assets/metadata/riderbiz-build.json'


def find_adb():
    candidates = [shutil.which('adb'), str(Path.home() / 'Library/Android/sdk/platform-tools/adb')]
    candidates += [str(Path(os.environ[k]) / 'platform-tools/adb')
                   for k in ('ANDROID_SDK_ROOT', 'ANDROID_HOME') if os.environ.get(k)]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return candidate
    raise RuntimeError('No se encontró adb. Revisa Android SDK/platform-tools; no se ha instalado nada en el teléfono.')


def require_source_stamp(root):
    raw = (root / STAMP).read_bytes()
    stamp = json.loads(raw)
    if stamp.get('revision') != REVISION or stamp.get('entry') != 'lib/main.dart' or not stamp.get('sources'):
        raise RuntimeError('La carpeta no corresponde al Dashboard RB-UI-018. No se compilará una entrada antigua.')
    mandatory = {'apps/mobile/lib/main.dart', 'apps/mobile/lib/features/dashboard/dashboard_screen.dart',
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
                 'apps/mobile/assets/brand/riderbiz-color-dark.png'}
    if not mandatory.issubset(stamp['sources']):
        raise RuntimeError('Falta comprobar la entrada o el Dashboard de esta revisión.')
    for name, expected in stamp['sources'].items():
        relative = Path(name)
        path = root / relative
        if relative.is_absolute() or '..' in relative.parts or not path.resolve().is_relative_to(root.resolve()):
            raise RuntimeError('Ruta no válida en la identidad de compilación.')
        if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
            raise RuntimeError('La fuente no coincide con la revisión: ' + name + '. No se ha sustituido ningún cambio local.')
    if stamp.get('documentScannerDependency'):
        scripts = [root / ('apps/mobile/android/app/' + name) for name in ('build.gradle.kts', 'build.gradle')]
        scripts = [p for p in scripts if p.is_file()]
        coordinate = stamp['documentScannerDependency']
        if len(scripts) != 1 or scripts[0].read_text().count('implementation("' + coordinate + '")') != 1:
            raise RuntimeError('La dependencia del escáner PDF no coincide. No se compilará.')
    return raw


def require_apk_stamp(apk, expected):
    try:
        with zipfile.ZipFile(apk) as archive:
            if archive.read(APK_ASSET) != expected:
                raise RuntimeError('El APK no contiene la identidad de esta revisión. No se instalará.')
            for name, digest in json.loads(expected)['sources'].items():
                if name.startswith('apps/mobile/assets/'):
                    packaged = 'assets/flutter_assets/' + name.removeprefix('apps/mobile/')
                    if hashlib.sha256(archive.read(packaged)).hexdigest() != digest:
                        raise RuntimeError('El APK no contiene los recursos visuales de esta revisión. No se instalará.')
    except (OSError, KeyError, zipfile.BadZipFile) as error:
        raise RuntimeError('El APK no contiene la identidad de esta revisión. No se instalará.') from error
    return hashlib.sha256(apk.read_bytes()).hexdigest()


def verify_installed_hash(path_output, hash_output, expected_hash):
    paths = [line[8:].strip() for line in path_output.splitlines() if line.startswith('package:')]
    if len(paths) != 1 or not re.fullmatch(r'/[A-Za-z0-9_~=/+.-]+\.apk', paths[0]):
        raise RuntimeError('No se pudo identificar un único APK instalado. No se declarará actualizado.')
    observed = hash_output.split()[0] if hash_output.split() else ''
    if not re.fullmatch('[0-9a-fA-F]{64}', observed) or observed.lower() != expected_hash:
        raise RuntimeError('El APK instalado no coincide con el recién compilado. No se declarará actualizado.')
    return paths[0]


def parse_stage(log, revision=REVISION):
    stages = re.findall(r'RB_UI_STAGE build=' + re.escape(revision) + r' stage=(onboarding|access|dashboard)\b', log)
    return stages[-1] if stages else None


def parse_visible_stage(xml, package, revision):
    """Accept only recognizable, non-empty nodes owned by this application."""
    if len(xml) > 2 * 1024 * 1024:
        return None
    try:
        root = ET.fromstring(xml)
    except ET.ParseError:
        return None
    labels = set()
    for node in root.iter('node'):
        if node.get('package') != package or node.get('visible-to-user') == 'false':
            continue
        bounds = re.fullmatch(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node.get('bounds', ''))
        if not bounds:
            continue
        left, top, right, bottom = map(int, bounds.groups())
        if right <= left or bottom <= top:
            continue
        for attr in ('text', 'content-desc'):
            labels.update(line.strip() for line in node.get(attr, '').splitlines() if line.strip())
    if 'Acceso a RiderBiz' in labels and labels.intersection({
        'Entrar en revisión local', 'Acceder con contraseña · sin conectar',
    }):
        return 'access'
    navigation = {'Inicio', 'Jornada', 'Reparto', 'Equipo', 'Más'}
    if navigation.issubset(labels) and f'Revisión {revision}' in labels:
        return 'dashboard'
    return None


def observe_visible_stage(capture, package, revision):
    focused = capture(['shell', 'dumpsys', 'window', 'windows'], timeout=8)
    focus = [line for line in focused.splitlines() if 'mCurrentFocus=' in line]
    # A locked device, another app or an unavailable focus is never evidence.
    if len(focus) != 1 or not re.search(re.escape(package) + r'(?=[/}\s])', focus[0]):
        return None
    path = '/data/local/tmp/riderbiz_entry_' + uuid.uuid4().hex + '.xml'
    try:
        capture(['shell', 'uiautomator', 'dump', '--compressed', path], timeout=8)
        xml = capture(['exec-out', 'cat', path], timeout=8)
        return parse_visible_stage(xml, package, revision)
    finally:
        try:
            capture(['shell', 'rm', '-f', path], timeout=5)
        except RuntimeError:
            pass


def observe_entry(capture, receipt, record, package, revision, parse_stage,
                  monotonic=time.monotonic, pause=time.sleep):
    # Fresh launch, without deleting data or clearing logs from any application.
    capture(['shell', 'am', 'force-stop', package])
    uid = None
    since = None
    errors = []
    try:
        identity = capture(['shell', 'pm', 'list', 'packages', '-U', package])
        match = re.search(r'^package:' + re.escape(package) + r'\s+uid:(\d+)(?:\s|$)',
                          identity, re.M)
        if match:
            uid = match.group(1)
        epoch = capture(['shell', 'date', '+%s']).strip()
        if re.fullmatch(r'\d{9,12}', epoch):
            # Start in the next device second so older UID logs cannot pass.
            since = str(int(epoch) + 1) + '.000'
            pause(1.1)
    except RuntimeError as error:
        errors.append(str(error))
    launch = capture(['shell', 'am', 'start', '-W', '-n', package + '/.MainActivity'])
    if 'Status: ok' not in launch:
        raise RuntimeError('APK instalado y verificado, pero Android no confirmó la apertura. ' + launch[-800:])
    deadline = monotonic() + 30
    attempt = 0
    last_log = ''
    while monotonic() < deadline:
        attempt += 1
        pid = None
        try:
            candidate = capture(['shell', 'pidof', package]).strip()
            if re.fullmatch(r'[0-9]+(?:\s+[0-9]+)*', candidate):
                pid = candidate.split()[0]
        except RuntimeError as error:
            errors.append(str(error))
        scopes = []
        if pid:
            scopes.append(('--pid=' + pid, 'process_log'))
        if uid and since:
            scopes.append(('--uid=' + uid, 'application_log'))
        for scope, method in scopes:
            try:
                args = ['logcat', scope, '-d', '-b', 'main', '-b', 'crash', '-v', 'brief']
                if since:
                    args += ['-T', since]
                # Override inherited host tag filters, retaining the app scope.
                log = capture(args + ['*:V'], timeout=8)
                if log:
                    last_log = '\n'.join(log.splitlines()[-80:])[-12000:]
                if re.search(r'FATAL EXCEPTION:|Fatal signal \d+', log):
                    receipt.update(status='APP_CRASHED_DURING_STARTUP',
                                   entry_diagnostic=last_log, dashboard_observed=False)
                    record(receipt)
                    raise EntryCrash('APK instalado y verificado, pero la app se cerró durante el arranque.\n' + last_log)
                stage = parse_stage(log)
                if stage and pid:
                    return entry_verified(receipt, record, stage, method, pid, revision)
            except EntryCrash:
                raise
            except RuntimeError as error:
                errors.append(str(error))
        if pid and (attempt == 1 or attempt % 6 == 0):
            try:
                stage = observe_visible_stage(capture, package, revision)
                # Confirm the process is still alive after the UI observation.
                current_pid = capture(['shell', 'pidof', package]).strip()
                if stage and pid in current_pid.split():
                    return entry_verified(receipt, record, stage, 'visible_ui', pid, revision)
            except RuntimeError as error:
                errors.append(str(error))
        pause(.5)
    receipt.update(status='APK_INSTALLED_ENTRY_UNOBSERVED', dashboard_observed=False,
                   entry_diagnostic=last_log,
                   entry_check_errors=list(dict.fromkeys(errors))[-4:])
    record(receipt)
    detail = last_log or '\n'.join(receipt['entry_check_errors'])
    raise RuntimeError('APK instalado y verificado; no se pudo verificar su pantalla de entrada. '
                       'La instalación permanece confirmada.\n' + detail[-12000:])


class EntryCrash(RuntimeError):
    pass


def entry_verified(receipt, record, stage, method, pid, revision):
    receipt.update(status='APPROVED_NATIVE_ENTRY_VERIFIED', stage=stage,
                   dashboard_observed=stage == 'dashboard', process_id=pid,
                   verification_method=method)
    record(receipt)
    print('APK verificado y entrada nativa ' + revision + ' observada: ' + stage, flush=True)
    if stage == 'access':
        print('Pulsa Entrar en revisión local para abrir el Dashboard.', flush=True)
    elif stage == 'onboarding':
        print('Completa la configuración inicial para abrir el Dashboard.', flush=True)
    return receipt


def deploy(root, flutter, device, env, run, record, process=subprocess.run,
           monotonic=time.monotonic, pause=time.sleep):
    root = Path(root).resolve()
    expected = require_source_stamp(root)
    adb = find_adb()
    receipt = {'revision': REVISION, 'device': device, 'package_id': PACKAGE_ID,
               'status': 'SOURCE_VERIFIED', 'dashboard_observed': False}
    record(receipt)

    def capture(arguments, timeout=30):
        try:
            result = process(arguments, cwd=root / 'apps/mobile', env=env,
                             capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise RuntimeError('Se interrumpió la comunicación Android; el estado del dispositivo no está confirmado.') from error
        if result.returncode:
            raise RuntimeError('Falló la comprobación del dispositivo: ' + ' '.join(arguments[:5])
                               + '\n' + (result.stdout + result.stderr)[-1600:])
        return result.stdout

    if capture([adb, '-s', device, 'get-state']).strip() != 'device':
        raise RuntimeError('El Samsung no está autorizado/conectado por USB. No se ha instalado la nueva revisión.')
    build_flags = [
        '--dart-define=APPROVED_UI=true', '--dart-define=LOCAL_UI_REVIEW=true',
        '--dart-define=OCR_GUIDED_RECIPIENT=true',
        '--dart-define=ENABLE_REAL_OCR_PROBE=true', '--dart-define=ENABLE_SYNTHETIC_OCR=false',
        '--dart-define=OCR_VISIBLE_FIXTURE_GATE=false', '--dart-define=OCR_DIAGNOSTICS=true',
        '--dart-define=OCR_DIRECT_FRAMES=true', '--dart-define=OCR_FAST_CAPTURE=true',
        '--dart-define=OCR_ENHANCE_LUMA=true', '--dart-define=OCR_AUTO_LIGHT=true',
        '--dart-define=OCR_FAST_INPUT=false', '--dart-define=OCR_SMALL_TEXT=true',
        '--dart-define=OCR_VISUAL_OPERATORS=true', '--dart-define=OCR_HIGH_DETAIL=true',
    ]
    # Build a fresh profile APK with the approved native main entry, then inspect it.
    run(flutter + ['build', 'apk', '--profile', '--no-pub', '-t', 'lib/main.dart'] + build_flags,
        cwd=root / 'apps/mobile')
    apk = root / 'apps/mobile/build/app/outputs/flutter-apk/app-profile.apk'
    apk_hash = require_apk_stamp(apk, expected)
    receipt.update(status='APK_BUILT_NOT_INSTALLED', apk_sha256=apk_hash)
    record(receipt)
    for port in (3000, 5000):
        capture([adb, '-s', device, 'reverse', f'tcp:{port}', f'tcp:{port}'])
    # -r updates the existing package. Never uninstall or clear app data.
    install_output = capture([adb, '-s', device, 'install', '-r', str(apk)], timeout=180)
    if 'Success' not in install_output:
        raise RuntimeError('Android no confirmó la actualización. No se desinstala ni borra la app anterior.')
    paths = capture([adb, '-s', device, 'shell', 'pm', 'path', PACKAGE_ID])
    candidates = [line[8:].strip() for line in paths.splitlines() if line.startswith('package:')]
    if len(candidates) != 1 or not re.fullmatch(r'/[A-Za-z0-9_~=/+.-]+\.apk', candidates[0]):
        raise RuntimeError('No se puede verificar el APK instalado; se conserva el estado sin confirmar.')
    digest = capture([adb, '-s', device, 'shell', 'sha256sum', candidates[0]])
    installed_path = verify_installed_hash(paths, digest, apk_hash)
    receipt.update(status='APK_INSTALLED_HASH_VERIFIED', installed_apk=installed_path)
    record(receipt)
    def scoped_capture(arguments, timeout=30):
        return capture([adb, '-s', device] + arguments, timeout=timeout)
    return observe_entry(scoped_capture, receipt, record, PACKAGE_ID, REVISION,
                         parse_stage, monotonic=monotonic, pause=pause)


def verify_installed(root, device, env, record, process=subprocess.run,
                     monotonic=time.monotonic, pause=time.sleep):
    root = Path(root).resolve()
    expected = require_source_stamp(root)
    apk = root / 'apps/mobile/build/app/outputs/flutter-apk/app-profile.apk'
    expected_hash = require_apk_stamp(apk, expected)
    adb = find_adb()

    def capture(arguments, timeout=30):
        try:
            result = process([adb, '-s', device] + arguments,
                             cwd=root / 'apps/mobile', env=env, capture_output=True,
                             text=True, encoding='utf-8', errors='replace', timeout=timeout)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise RuntimeError('Se interrumpió la comunicación Android.') from error
        if result.returncode:
            raise RuntimeError('Falló la comprobación Android: ' +
                               (result.stdout + result.stderr)[-1600:])
        return result.stdout

    if capture(['get-state']).strip() != 'device':
        raise RuntimeError('El Samsung no está conectado/autorizado.')
    paths = capture(['shell', 'pm', 'path', PACKAGE_ID])
    candidates = [line[8:].strip() for line in paths.splitlines() if line.startswith('package:')]
    if len(candidates) != 1 or not re.fullmatch(r'/[A-Za-z0-9_~=/+.-]+\.apk', candidates[0]):
        raise RuntimeError('No se pudo identificar un único APK instalado.')
    digest = capture(['shell', 'sha256sum', candidates[0]])
    installed_path = verify_installed_hash(paths, digest, expected_hash)
    receipt = {'revision': REVISION, 'device': device, 'package_id': PACKAGE_ID,
               'status': 'APK_INSTALLED_HASH_VERIFIED', 'dashboard_observed': False,
               'apk_sha256': expected_hash, 'installed_apk': installed_path,
               'recheck_only': True}
    record(receipt)
    return observe_entry(capture, receipt, record, PACKAGE_ID, REVISION,
                         parse_stage, monotonic=monotonic, pause=pause)
