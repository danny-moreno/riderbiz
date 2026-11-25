#!/usr/bin/env python3
"""Prepare and probe the real, pinned local routing services."""
import hashlib
import json
import platform
from pathlib import Path
import shutil
import subprocess
import time
import urllib.error
import urllib.request

OSRM_IMAGE = 'ghcr.io/project-osrm/osrm-backend@sha256:b0045097b8b4ad5e72dce6b900326cd6ee0e98c729709214e674d0472b463f49'
MAP_URL = 'https://download.geofabrik.de/europe/spain/navarra-latest.osm.pbf'


def request_json(url, payload=None, timeout=5):
    body = None if payload is None else json.dumps(payload).encode()
    request = urllib.request.Request(url, data=body, headers={'Content-Type': 'application/json'})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        data = response.read(2 * 1024 * 1024 + 1)
        if len(data) > 2 * 1024 * 1024:
            raise RuntimeError('La respuesta de preparación excede el límite.')
        return json.loads(data)


def probe():
    try:
        route = request_json('http://127.0.0.1:5000/route/v1/driving/-1.6458,42.8125;-1.6400,42.8100?overview=false')
        if route.get('code') != 'Ok' or not route.get('routes'):
            return False
        # /health executes the actual VROOM binary; it is not just an open port.
        with urllib.request.urlopen('http://127.0.0.1:3000/health', timeout=5) as response:
            if response.status != 200:
                return False
        return True
    except (OSError, ValueError, urllib.error.URLError):
        return False


def verify_optimization():
    result = request_json('http://127.0.0.1:3000/', {
        'vehicles': [{'id': 1, 'profile': 'car', 'start': [-1.6458, 42.8125]}],
        'jobs': [{'id': 1, 'location': [-1.6400, 42.8100], 'service': 120},
                 {'id': 2, 'location': [-1.6350, 42.8150], 'service': 120}],
    }, timeout=40)
    if result.get('code') != 0 or result.get('unassigned') or len(result.get('routes', [])) != 1:
        raise RuntimeError('VROOM responde, pero no resuelve la comprobación sintética completa.')
    jobs = [s.get('id') for s in result['routes'][0]['steps'] if s.get('type') == 'job']
    if sorted(jobs) != [1, 2]:
        raise RuntimeError('La comprobación de VROOM no conserva ambas tareas sintéticas.')
    return {'osrm': 'http://127.0.0.1:5000', 'vroom': 'http://127.0.0.1:3000',
            'real_optimization_probe': True, 'assigned_synthetic_jobs': jobs}


def ensure_runtime(root, run):
    if probe():
        return verify_optimization()
    if not shutil.which('docker'):
        raise RuntimeError('Falta Docker y no hay servicios locales disponibles. Instala/inicia el entorno documentado de RiderBiz; no se ejecutará una batería incompleta.')
    docker = ['docker']
    if platform.system() == 'Darwin' and shutil.which('colima'):
        if subprocess.run(['colima', 'status', 'riderbiz'], capture_output=True).returncode:
            run(['colima', 'start', 'riderbiz'])
        docker += ['--context', 'colima-riderbiz']
    run(docker + ['info', '--format', '{{.ServerVersion}}'])
    compose_file = root / 'tools/route-optimization/compose.yml'
    if not compose_file.is_file():
        raise RuntimeError('No se encontró tools/route-optimization/compose.yml.')
    if subprocess.run(docker + ['compose', 'version'], capture_output=True).returncode == 0:
        compose = docker + ['compose']
    elif shutil.which('docker-compose'):
        compose = (['env', 'DOCKER_CONTEXT=colima-riderbiz', 'docker-compose']
                   if '--context' in docker else ['docker-compose'])
    else:
        raise RuntimeError('Falta Docker Compose. No se omitirán las pruebas de rutas.')
    folder = compose_file.parent
    data = folder / 'data'
    base = data / 'navarra-latest.osrm'
    ready = all(Path(str(base) + suffix).is_file() for suffix in ['.partition', '.cells', '.mldgr', '.cell_metrics'])
    if not ready:
        # Never rewrite files while an existing project service is running.
        status = subprocess.run(compose + ['-f', str(compose_file), 'ps', '-q', '--status', 'running'], capture_output=True, text=True)
        if status.returncode or status.stdout.strip():
            raise RuntimeError('El mapa no está preparado o hay servicios en marcha. Detén solo este entorno antes de preparar su mapa; no se sobrescribirá una red en uso.')
        data.mkdir(parents=True, exist_ok=True)
        source = data / 'navarra-latest.osm.pbf'
        if not source.is_file():
            temporary = source.with_suffix('.pbf.part')
            print('Descargando el mapa público de Navarra para OSRM...', flush=True)
            with urllib.request.urlopen(MAP_URL, timeout=60) as response, temporary.open('wb') as output:
                shutil.copyfileobj(response, output)
            temporary.replace(source)
        run(docker + ['pull', OSRM_IMAGE])
        common = docker + ['run', '--rm', '--platform', 'linux/arm64',
                           '--mount', f'type=bind,source={data},target=/data', OSRM_IMAGE]
        run(common + ['osrm-extract', '-t', '2', '-p', '/opt/car.lua', '/data/navarra-latest.osm.pbf'])
        run(common + ['osrm-partition', '-t', '2', '/data/navarra-latest.osrm'])
        run(common + ['osrm-customize', '-t', '2', '/data/navarra-latest.osrm'])
        (data / 'riderbiz-map-source.json').write_text(json.dumps({
            'source': MAP_URL, 'sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
            'note': 'latest es variable; esta huella identifica los datos de esta preparación.',
        }, indent=2), encoding='utf-8')
    run(compose + ['-f', str(compose_file), 'config', '--quiet'])
    # --build includes the pinned runtime-library verification and access-log patch.
    run(compose + ['-f', str(compose_file), 'up', '-d', '--build'])
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        if probe():
            return verify_optimization()
        time.sleep(1)
    raise RuntimeError('OSRM/VROOM no superan la comprobación de salud. No se lanzará una batería incompleta.')
