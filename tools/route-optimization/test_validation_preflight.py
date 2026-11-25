import importlib.util
from pathlib import Path
import unittest
from unittest.mock import Mock, patch

HERE = Path(__file__).resolve().parent


def load(name):
    spec = importlib.util.spec_from_file_location(name, HERE / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


runtime = load('runtime_rutas')
validator = load('validate_complete')


class ValidationPreflightTest(unittest.TestCase):
    def test_unreachable_services_are_not_ready(self):
        with patch.object(runtime, 'request_json', side_effect=OSError('unavailable')):
            self.assertFalse(runtime.probe())

    def test_partial_optimization_is_not_readiness(self):
        response = {'code': 0, 'unassigned': [{'id': 2}], 'routes': [{'steps': [{'type': 'job', 'id': 1}]}]}
        with patch.object(runtime, 'request_json', return_value=response):
            with self.assertRaises(RuntimeError):
                runtime.verify_optimization()

    def test_duplicate_job_does_not_pass_readiness(self):
        response = {'code': 0, 'unassigned': [], 'routes': [{'steps': [{'type': 'job', 'id': 1}, {'type': 'job', 'id': 1}]}]}
        with patch.object(runtime, 'request_json', return_value=response):
            with self.assertRaises(RuntimeError):
                runtime.verify_optimization()

    def test_two_distinct_jobs_pass_the_probe(self):
        response = {'code': 0, 'unassigned': [], 'routes': [{'steps': [{'type': 'job', 'id': 2}, {'type': 'job', 'id': 1}]}]}
        with patch.object(runtime, 'request_json', return_value=response):
            self.assertTrue(runtime.verify_optimization()['real_optimization_probe'])

    def test_healthy_services_do_not_restart_docker(self):
        run = Mock()
        with patch.object(runtime, 'probe', return_value=True), patch.object(runtime, 'verify_optimization', return_value={'ready': True}):
            self.assertEqual(runtime.ensure_runtime(HERE, run), {'ready': True})
        run.assert_not_called()

    def test_missing_docker_and_missing_services_stop_validation(self):
        run = Mock()
        with patch.object(runtime, 'probe', return_value=False), patch.object(runtime.shutil, 'which', return_value=None):
            with self.assertRaises(RuntimeError):
                runtime.ensure_runtime(HERE, run)
        run.assert_not_called()

    def test_exit_success_with_a_skip_is_still_rejected(self):
        with self.assertRaises(RuntimeError):
            validator.require_complete_result({'passed': 305, 'skipped': 28, 'failed': 0}, True)

    def test_empty_or_unfinished_runs_are_rejected(self):
        for count, done in [(0, True), (10, False)]:
            with self.subTest(count=count, done=done), self.assertRaises(RuntimeError):
                validator.require_complete_result({'passed': count, 'skipped': 0, 'failed': 0}, done)

    def test_failed_tests_are_rejected(self):
        with self.assertRaises(RuntimeError):
            validator.require_complete_result({'passed': 10, 'skipped': 0, 'failed': 1}, True)

    def test_complete_success_is_accepted(self):
        validator.require_complete_result({'passed': 333, 'skipped': 0, 'failed': 0}, True)

    def test_json_arrays_from_native_asset_hooks_are_not_test_events(self):
        self.assertIsNone(validator.parse_test_event('[{"native_asset":"sqlite"}]'))

    def test_machine_event_remains_readable_after_non_json_output(self):
        self.assertIsNone(validator.parse_test_event('Preparing native assets'))
        self.assertEqual(validator.parse_test_event('{"type":"done","success":true}'),
                         {'type': 'done', 'success': True})


if __name__ == '__main__':
    unittest.main()
