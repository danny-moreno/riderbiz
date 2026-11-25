#!/usr/bin/env python3
"""Run Flutter analysis and every test, refusing skips and missing services."""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from runtime_rutas import ensure_runtime
from device_deploy import deploy


def require_complete_result(summary, done):
    if not done or summary['passed'] == 0 or summary['skipped'] or summary['failed']:
        counts = {key: summary[key] for key in ['passed', 'skipped', 'failed']}
        raise RuntimeError('La batería no ha terminado sin omisiones: ' + json.dumps(counts))


def parse_test_event(line):
    try:
        event = json.loads(line)
    except ValueError:
        return None
    return event if isinstance(event, dict) else None


def project_root():
    current = Path.cwd().resolve()
    if (current / 'apps/mobile/pubspec.yaml').is_file():
        return current
    if (current / 'pubspec.yaml').is_file() and current.name == 'mobile':
        return current.parent.parent
    raise RuntimeError('Ejecuta desde riderbiz o riderbiz/apps/mobile.')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--device')
    parser.add_argument('--records-dir', type=Path)
    parser.add_argument('--offline', action='store_true', help='Usar únicamente dependencias ya disponibles')
    parser.add_argument('--no-pub', action='store_true', help='Usar una resolución de dependencias ya preparada')
    args = parser.parse_args()
    root = project_root()
    mobile = root / 'apps/mobile'
    flutter = ['fvm', 'flutter'] if shutil.which('fvm') else ['flutter']
    if not shutil.which(flutter[0]):
        raise RuntimeError('Flutter/FVM no está disponible en este terminal.')
    records = args.records_dir or Path.home() / 'Desktop/registros'
    records.mkdir(parents=True, exist_ok=True)
    stem = 'riderbiz_pruebas_completas_' + datetime.now().strftime('%Y%m%d_%H%M%S_%f')
    env = dict(os.environ, CI='true', BOT='true', FLUTTER_SUPPRESS_ANALYTICS='true')
    summary = {'status': 'RUNNING', 'passed': 0, 'skipped': 0, 'failed': 0}
    summary_path = records / (stem + '.json')
    with (records / (stem + '.txt')).open('w', encoding='utf-8') as log:
        def run(command, cwd=root, machine=False):
            print('> ' + ' '.join(command), flush=True)
            log.write('\n> ' + ' '.join(command) + '\n');log.flush()
            process = subprocess.Popen(command, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                       stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
            done = False
            suites = {}
            tests = {}
            try:
                for line in process.stdout:
                    log.write(line);log.flush()
                    if not machine:
                        print(line, end='', flush=True)
                        continue
                    event = parse_test_event(line)
                    if event is None:
                        print(line, end='', flush=True)
                        continue
                    if event.get('type') == 'suite':
                        suites[event['suite']['id']] = event['suite']['path']
                    if event.get('type') == 'testStart':
                        tests[event['test']['id']] = event['test']
                    if event.get('type') == 'testDone' and not event.get('hidden', False):
                        test = tests.get(event['testID'], {})
                        summary.setdefault('cases', []).append({
                            'name': test.get('name'), 'suite': suites.get(test.get('suiteID')),
                            'result': event.get('result'), 'skipped': event.get('skipped', False),
                        })
                        if event.get('skipped'):
                            summary['skipped'] += 1
                        elif event.get('result') == 'success':
                            summary['passed'] += 1
                        else:
                            summary['failed'] += 1
                        completed = summary['passed'] + summary['skipped'] + summary['failed']
                        if completed % 10 == 0 or event.get('skipped') or event.get('result') != 'success':
                            print(f"Pruebas completadas: {completed} · omitidas: {summary['skipped']} · fallidas: {summary['failed']}", flush=True)
                    if event.get('type') == 'error':
                        print(event.get('error', 'Error Flutter'), flush=True)
                    if event.get('type') == 'done':
                        done = event.get('success') is True
                result = process.wait()
            except BaseException:
                if process.poll() is None:
                    process.terminate()
                    process.wait()
                raise
            if result:
                raise RuntimeError('La comprobación falló: ' + ' '.join(command))
            if machine:
                require_complete_result(summary, done)

        try:
            run(flutter + ['--version'], cwd=mobile)
            if not args.no_pub:
                run(flutter + ['pub', 'get'] + (['--offline'] if args.offline else []), cwd=mobile)
            run(flutter + ['analyze', '--no-pub'], cwd=mobile)
            summary['runtime'] = ensure_runtime(root, run)
            run(flutter + ['test', '--no-pub', '--machine', '--concurrency=1', '--timeout=2m',
                           '--dart-define=RUN_LOCAL_VROOM=true'], cwd=mobile, machine=True)
            summary['status'] = 'PASSED_WITH_ZERO_SKIPS'
            summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')
            print(json.dumps({key: value for key, value in summary.items() if key != 'cases'}, ensure_ascii=False), flush=True)
            if args.device:
                devices = subprocess.run(flutter + ['devices', '--machine'], cwd=mobile, env=env,
                                         capture_output=True, text=True, encoding='utf-8')
                if devices.returncode or not any(d.get('id') == args.device and d.get('isSupported', True)
                                                for d in json.loads(devices.stdout)):
                    raise RuntimeError('El dispositivo no está conectado; la app no se ha abierto.')
                def record_device(receipt):
                    summary['deployment'] = dict(receipt)
                    summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')
                    log.write('\nDEVICE ' + json.dumps(receipt, ensure_ascii=False) + '\n')
                    log.flush()
                summary['deployment'] = deploy(root, flutter, args.device, env, run, record_device)
                summary['status'] = 'PASSED_WITH_ZERO_SKIPS_AND_DEVICE_ENTRY_VERIFIED'
                summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')
                print('Actualización Android terminada. Revisión RB-UI-005 verificada; los datos se conservan.', flush=True)
        except (RuntimeError, OSError, ValueError, KeyboardInterrupt) as error:
            summary['status'] = 'FAILED_OR_INCOMPLETE'
            summary['error'] = str(error)
            summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding='utf-8')
            raise
        finally:
            print('Registros: ' + str(records / (stem + '.txt')), flush=True)


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyboardInterrupt) as error:
        print('Validación detenida: ' + str(error), file=sys.stderr)
        sys.exit(1)
