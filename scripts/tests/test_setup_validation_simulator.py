import importlib.util
import io
import json
import os
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / "setup_validation_simulator.py"
SPEC = importlib.util.spec_from_file_location("setup_validation_simulator", SCRIPT)
setup = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(setup)

OLD = "11111111-1111-4111-8111-111111111111"
NEW = "22222222-2222-4222-8222-222222222222"
MODEL = "com.apple.CoreSimulator.SimDeviceType.iPhone-17"
RUNTIME = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"


class SimulatorSetupTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.directory = Path(self.temp.name)
        self.app = self.directory / "ElsepinValidation.app"
        self.app.mkdir()
        with (self.app / "Info.plist").open("wb") as stream:
            plistlib.dump({"CFBundleIdentifier": setup.BUNDLE}, stream)
        self.result = self.directory / "result.json"
        self.output = self.directory / "outputs.txt"
        self.environment = self.directory / "environment.txt"
        env = {
            "VALIDATION_SIMULATOR": OLD,
            "VALIDATION_SIMULATOR_DEVICE_TYPE": MODEL,
            "VALIDATION_SIMULATOR_RUNTIME": RUNTIME,
            "GITHUB_OUTPUT": str(self.output),
            "GITHUB_ENV": str(self.environment),
        }
        patcher = patch.dict(os.environ, env)
        patcher.start()
        self.addCleanup(patcher.stop)
        patcher = patch.object(setup, "APP", self.app)
        patcher.start()
        self.addCleanup(patcher.stop)

    def success(self, command, **kwargs):
        if command[2] == "list":
            output = json.dumps({"devices": {RUNTIME: [{
                "udid": OLD, "name": setup.DISPOSABLE_NAME, "state": "Booted",
            }]}}).encode()
        elif command[2] == "create":
            output = (NEW + "\n").encode()
        else:
            output = b"PRIVATE COMMAND OUTPUT"
        return subprocess.CompletedProcess(command, 0, output, b"PRIVATE STDERR")

    def run_mode(self, mode, effect=None):
        output = io.StringIO()
        with patch.object(setup.subprocess, "run", side_effect=effect or self.success) as command, redirect_stdout(output):
            result = setup.run_setup(mode, self.result)
        self.assertNotIn("PRIVATE", output.getvalue())
        return result, command.call_args_list, output.getvalue()

    def permit_retry(self, phase="install"):
        setup.write_result(self.result, 1, phase, "timed_out")

    def test_initial_success_has_strict_deadlines_and_preserves_current_device(self):
        result, calls, output = self.run_mode("install")
        self.assertEqual(result, 0)
        self.assertEqual([c.args[0][2] for c in calls], ["install", "privacy"])
        self.assertEqual([c.kwargs["timeout"] for c in calls], [120, 20])
        self.assertTrue(all(c.args[0][3] == OLD for c in calls))
        self.assertFalse(self.environment.exists())
        self.assertEqual(setup.read_result(self.result)["status"], "ready")
        self.assertIn('"phase": "privacy"', output)
        with redirect_stdout(io.StringIO()):
            self.assertEqual(setup.verify(self.result), 0)

    def test_install_timeout_skips_privacy_and_records_only_timeout_as_retryable(self):
        def timeout(command, **kwargs):
            raise subprocess.TimeoutExpired(command, kwargs["timeout"], output=b"PRIVATE")
        result, calls, output = self.run_mode("install", timeout)
        self.assertEqual(result, 1)
        self.assertEqual(len(calls), 1)
        self.assertEqual(setup.read_result(self.result)["phase"], "install")
        self.assertEqual(setup.read_result(self.result)["status"], "timed_out")
        self.assertTrue(self.output.read_text().endswith("retryable=true\n"))
        self.assertIn('"status": "timed_out"', output)

    def test_privacy_timeout_is_recorded_separately(self):
        def timeout(command, **kwargs):
            if command[2] == "privacy":
                raise subprocess.TimeoutExpired(command, kwargs["timeout"])
            return self.success(command, **kwargs)
        result, calls, _ = self.run_mode("install", timeout)
        self.assertEqual(result, 1)
        self.assertEqual(len(calls), 2)
        self.assertEqual(setup.read_result(self.result)["phase"], "privacy")
        self.assertTrue(self.output.read_text().endswith("retryable=true\n"))

    def test_real_command_error_never_retries_or_discloses_error_payload(self):
        for phase in ("install", "privacy"):
            def failed(command, **kwargs):
                if command[2] == phase:
                    return subprocess.CompletedProcess(command, 17, b"PRIVATE", b"PRIVATE")
                return self.success(command, **kwargs)
            result, _, _ = self.run_mode("install", failed)
            self.assertEqual(result, 1)
            self.assertEqual(setup.read_result(self.result)["exit_code"], 17)
            self.assertTrue(self.output.read_text().endswith("retryable=false\n"))
            result, calls, _ = self.run_mode("recover")
            self.assertEqual(result, 1)
            self.assertEqual(calls, [])

    def test_invalid_app_identity_stops_before_any_simulator_command(self):
        (self.app / "Info.plist").write_bytes(plistlib.dumps({"CFBundleIdentifier": "wrong.bundle"}))
        result, calls, _ = self.run_mode("install")
        self.assertEqual(result, 1)
        self.assertEqual(calls, [])
        self.assertEqual(setup.read_result(self.result)["status"], "invalid_app_bundle")

    def test_confirmed_shutdown_error_allows_one_verified_fresh_device_recovery(self):
        diagnostic = (b"An error was encountered processing the command "
                      b"(domain=com.apple.CoreSimulator.SimError, code=405):\n"
                      b"Unable to lookup in current state: Shutdown\nPRIVATE PATH\n")
        for phase in ("install", "privacy"):
            with self.subTest(phase=phase):
                def failed(command, **kwargs):
                    if command[2] == phase:
                        return subprocess.CompletedProcess(command, 149, b"PRIVATE", diagnostic)
                    return self.success(command, **kwargs)
                result, _, output = self.run_mode("install", failed)
                self.assertEqual(result, 1)
                self.assertEqual(setup.read_result(self.result)["status"], "device_shutdown")
                self.assertTrue(self.output.read_text().endswith("retryable=true\n"))
                result, calls, _ = self.run_mode("recover")
                self.assertEqual(result, 0)
                self.assertEqual(calls[0].args[0][2:], ["list", "devices", "--json"])
                self.assertEqual(setup.read_result(self.result)["attempt"], 2)
                result, calls, _ = self.run_mode("recover")
                self.assertEqual(result, 1)
                self.assertEqual(calls, [])

    def test_exit_149_alone_or_partial_state_message_does_not_authorize_retry(self):
        for diagnostic in (b"PRIVATE", b"Unable to lookup in current state: Shutdown",
                           b"An error was encountered processing the command (domain=com.apple.CoreSimulator.SimError, code=405):\nPRIVATE",
                           b"An error was encountered processing the command (domain=PRIVATE, code=405):\nUnable to lookup in current state: Shutdown"):
            def failed(command, **kwargs):
                return subprocess.CompletedProcess(command, 149, b"PRIVATE", diagnostic)
            result, _, _ = self.run_mode("install", failed)
            self.assertEqual(result, 1)
            self.assertTrue(self.output.read_text().endswith("retryable=false\n"))
            result, calls, _ = self.run_mode("recover")
            self.assertEqual(result, 1)
            self.assertEqual(calls, [])

    def test_error_categories_are_bounded_and_never_publish_raw_messages(self):
        self.assertEqual(setup.classify_failure(b"An error was encountered processing the command (domain=MIInstallerErrorDomain, code=13):\nPRIVATE"), "installer_error_13")
        for diagnostic in (None, b"PRIVATE" * 20000,
                           b"An error was encountered processing the command (domain=PRIVATE, code=13):",
                           b"An error was encountered processing the command (domain=MIInstallerErrorDomain, code=123456):"):
            self.assertEqual(setup.classify_failure(diagnostic), "command_failed")

    def test_shutdown_error_during_recovery_cannot_loop_and_cleans_only_new_device(self):
        self.permit_retry()
        def fail(command, **kwargs):
            if command[2] == "install":
                return subprocess.CompletedProcess(command, 149, b"PRIVATE",
                    b"An error was encountered processing the command (domain=com.apple.CoreSimulator.SimError, code=405):\nUnable to lookup in current state: Shutdown")
            return self.success(command, **kwargs)
        result, calls, _ = self.run_mode("recover", fail)
        self.assertEqual(result, 1)
        self.assertEqual([c.args[0][2:] for c in calls[-2:]], [["shutdown", NEW], ["delete", NEW]])
        self.assertTrue(self.output.read_text().endswith("retryable=false\n"))
        result, calls, _ = self.run_mode("recover")
        self.assertEqual(result, 1)
        self.assertEqual(calls, [])

    def test_recovery_uses_same_model_runtime_and_only_publishes_ready_uuid(self):
        self.permit_retry()
        result, calls, _ = self.run_mode("recover")
        self.assertEqual(result, 0)
        commands = [c.args[0] for c in calls]
        self.assertEqual([c[2] for c in commands],
                         ["list", "shutdown", "create", "boot", "bootstatus", "install", "privacy"])
        self.assertEqual(commands[1][3], OLD)
        self.assertEqual(commands[2][-2:], [MODEL, RUNTIME])
        self.assertTrue(all(c[3] == NEW for c in commands[3:]))
        self.assertEqual([c.kwargs["timeout"] for c in calls], [20, 30, 30, 60, 270, 180, 30])
        self.assertEqual(self.environment.read_text(), "VALIDATION_SIMULATOR=" + NEW + "\n")
        self.assertEqual(setup.read_result(self.result)["attempt"], 2)

    def test_failed_recovery_cleans_only_created_uuid_and_cannot_retry_again(self):
        self.permit_retry("privacy")
        def fail(command, **kwargs):
            if command[2] == "install":
                raise subprocess.TimeoutExpired(command, kwargs["timeout"])
            return self.success(command, **kwargs)
        result, calls, _ = self.run_mode("recover", fail)
        self.assertEqual(result, 1)
        self.assertFalse(self.environment.exists())
        self.assertEqual([c.args[0][2:] for c in calls[-2:]], [["shutdown", NEW], ["delete", NEW]])
        self.assertEqual(setup.read_result(self.result)["status"], "timed_out")
        self.assertEqual(setup.read_result(self.result)["attempt"], 2)
        result, calls, _ = self.run_mode("recover")
        self.assertEqual(result, 1)
        self.assertEqual(calls, [])

    def test_missing_or_non_timeout_result_cannot_authorize_recovery(self):
        for result in (None, {}, {"version": 1, "attempt": 1, "status": "started", "phase": "install"},
                       {"version": 1, "attempt": 1, "status": "timed_out", "phase": "boot"},
                       {"version": 1, "attempt": True, "status": "timed_out", "phase": "install"}):
            if result is None:
                self.result.unlink(missing_ok=True)
            else:
                self.result.write_text(json.dumps(result))
            code, calls, _ = self.run_mode("recover")
            self.assertEqual(code, 1)
            self.assertEqual(calls, [])

    def test_recovery_requires_exact_disposable_identity_and_verified_state(self):
        self.permit_retry()
        def wrong_device(command, **kwargs):
            result = self.success(command, **kwargs)
            if command[2] == "list":
                data = json.loads(result.stdout)
                data["devices"][RUNTIME][0]["name"] = "Unrelated device"
                result.stdout = json.dumps(data).encode()
            return result
        result, calls, _ = self.run_mode("recover", wrong_device)
        self.assertEqual(result, 1)
        self.assertEqual(len(calls), 1)
        self.assertFalse(self.environment.exists())

    def test_already_shutdown_device_skips_shutdown_after_inventory_confirmation(self):
        self.permit_retry()
        def shutdown(command, **kwargs):
            result = self.success(command, **kwargs)
            if command[2] == "list":
                data = json.loads(result.stdout)
                data["devices"][RUNTIME][0]["state"] = "Shutdown"
                result.stdout = json.dumps(data).encode()
            return result
        result, calls, _ = self.run_mode("recover", shutdown)
        self.assertEqual(result, 0)
        self.assertNotIn("shutdown", [c.args[0][2] for c in calls])

    def test_real_shutdown_error_stops_before_create(self):
        self.permit_retry()
        def fail(command, **kwargs):
            if command[2] == "shutdown":
                return subprocess.CompletedProcess(command, 2, b"", b"PRIVATE")
            return self.success(command, **kwargs)
        result, calls, _ = self.run_mode("recover", fail)
        self.assertEqual(result, 1)
        self.assertEqual([c.args[0][2] for c in calls], ["list", "shutdown"])

    def test_invalid_create_output_is_not_used_or_published(self):
        self.permit_retry()
        def invalid(command, **kwargs):
            if command[2] == "create":
                return subprocess.CompletedProcess(command, 0, (NEW + "\nPRIVATE").encode(), b"")
            return self.success(command, **kwargs)
        result, calls, _ = self.run_mode("recover", invalid)
        self.assertEqual(result, 1)
        self.assertEqual([c.args[0][2] for c in calls], ["list", "shutdown", "create"])
        self.assertFalse(self.environment.exists())

    def test_verification_never_accepts_missing_started_or_failed_setup(self):
        with redirect_stdout(io.StringIO()):
            self.assertEqual(setup.verify(self.result), 1)
            for status in ("started", "command_failed", "timed_out"):
                setup.write_result(self.result, 1, "install", status)
                self.assertEqual(setup.verify(self.result), 1)


if __name__ == "__main__":
    unittest.main()
