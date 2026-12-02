import importlib.util
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from contextlib import redirect_stdout
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / "responsiveness_ci.py"
SPEC = importlib.util.spec_from_file_location("responsiveness_ci", SCRIPT)
ci = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(ci)


class ResponsivenessRunTests(unittest.TestCase):
    def test_xcodebuild_uses_focused_selections_and_time_allowances(self):
        selected_by_focus = {}
        for focus, default, maximum, process_timeout in (
            ("startup", "240", "240", 480),
            ("navigation", "180", "240", 1200),
            ("performance", "180", "240", 1200),
            ("regressions", "180", "240", 1200),
            ("selective-backup", "180", "900", 1200),
        ):
            with self.subTest(focus=focus), tempfile.TemporaryDirectory() as temp:
                with (patch.dict(os.environ, {"VALIDATION_SIMULATOR": "disposable-device"}),
                      patch.object(ci.subprocess, "Popen") as popen,
                      redirect_stdout(io.StringIO())):
                    process = popen.return_value
                    process.stdout = io.BytesIO()
                    process.wait.return_value = 0
                    self.assertEqual(ci.run_ui(Path(temp), focus), 0)
                    process.wait.assert_called_once_with(timeout=process_timeout)

                command = popen.call_args.args[0]
                for flag, value in (
                    ("-test-timeouts-enabled", "YES"),
                    ("-default-test-execution-time-allowance", default),
                    ("-maximum-test-execution-time-allowance", maximum),
                ):
                    self.assertEqual(command[command.index(flag) + 1], value)
                prefix = "-only-testing:LocusValidationUITests/"
                selected_by_focus[focus] = [
                    argument.removeprefix(prefix) for argument in command if argument.startswith(prefix)
                ]

        self.assertEqual(selected_by_focus["selective-backup"], [
            "ElsepinBackupUITests/testSettingsExportFileSelectiveImportAndRelaunch",
        ])
        self.assertEqual(selected_by_focus["startup"], [ci.STARTUP])
        self.assertEqual(selected_by_focus["navigation"], [ci.NATIVE, ci.LOADING])
        self.assertEqual(selected_by_focus["performance"], [ci.TABS, ci.LAUNCH])
        self.assertCountEqual(
            selected_by_focus["startup"] + selected_by_focus["navigation"]
            + selected_by_focus["regressions"] + selected_by_focus["selective-backup"],
            [
                ci.STARTUP, ci.NATIVE, ci.LOADING,
                ci.FLOW + "testFirstLaunchCanDeferSetupAndSaveASearchedPin",
                ci.FLOW + "testMovingPauseResumeAndStop",
                ci.FLOW + "testRepeatedPlaceSearchReusesProviderResponse",
                ci.FLOW + "testSearchCancellationRejectsLateResults",
                ci.FLOW + "testRouteJumpHintDismissesAfterPlacingMarker",
                ci.FLOW + "testSelectedCustomPinRefreshesItsSavedAndRecentAddresses",
                "ElsepinBackupUITests/testSettingsExportFileSelectiveImportAndRelaunch",
                "ElsepinBackupUITests/testUnreadableTripsBlockBothTripExportsButAllowSettings",
                ci.TABS, ci.LAUNCH,
            ],
        )


class ResponsivenessReportTests(unittest.TestCase):
    def metric(self, test=ci.LAUNCH, values=None):
        return [{
            "testIdentifier": test + "()",
            "device": {"deviceName": "PRIVATE DEVICE NAME"},
            "testRuns": [{
                "device": {"deviceId": "PRIVATE DEVICE ID"},
                "metrics": [{
                    "identifier": "com.apple.dt.XCTMetric_ApplicationLaunch.duration",
                    "displayName": "PRIVATE DISPLAY NAME",
                    "baselineName": "PRIVATE BASELINE NAME",
                    "unitOfMeasurement": "s",
                    "measurements": [0.8, 0.9, 1.0] if values is None else values,
                }],
            }],
        }]

    def test_numeric_metrics_exclude_device_names_and_arbitrary_payloads(self):
        metrics = ci.metric_records(self.metric(), [ci.LAUNCH])
        self.assertEqual(len(metrics), 1)
        self.assertEqual(metrics[0]["samples"], [0.8, 0.9, 1.0])
        self.assertAlmostEqual(metrics[0]["mean"], 0.9)
        self.assertNotIn("PRIVATE", json.dumps(metrics))
        self.assertTrue(ci.numeric_metrics_complete([ci.LAUNCH], metrics))

    def test_rejects_unknown_tests_metrics_units_and_nonfinite_samples(self):
        self.assertEqual(ci.metric_records(self.metric("Private/test"), [ci.LAUNCH]), [])
        for field, value in (
            ("identifier", "private.metric"),
            ("identifier", "com.apple.dt.XCTMetric_Launch\nPRIVATE"),
            ("unitOfMeasurement", "private units"),
            ("unitOfMeasurement", {"private": "data"}),
            ("measurements", [True, 1, 2]),
            ("measurements", [1, float("nan"), 2]),
            ("measurements", [1, float("inf"), 2]),
            ("measurements", [1e308, 1e308, 1e308]),
            ("measurements", [10 ** 400, 1, 2]),
            ("measurements", []),
        ):
            data = self.metric()
            data[0]["testRuns"][0]["metrics"][0][field] = value
            self.assertEqual(ci.metric_records(data, [ci.LAUNCH]), [], (field, value))

    def test_known_launch_alias_and_display_fallback_never_forward_input_strings(self):
        data = self.metric()
        metric = data[0]["testRuns"][0]["metrics"][0]
        metric["identifier"] = "com.apple.dt.XCTMetric_ApplicationLaunch-AppLaunch.duration"
        records = ci.metric_records(data, [ci.LAUNCH])
        self.assertTrue(ci.numeric_metrics_complete([ci.LAUNCH], records))
        self.assertEqual(records[0]["metric"], "application_launch")
        metric["identifier"] = "PRIVATE FUTURE IDENTIFIER"
        metric["displayName"] = "Application Launch"
        records = ci.metric_records(data, [ci.LAUNCH])
        self.assertTrue(ci.numeric_metrics_complete([ci.LAUNCH], records))
        self.assertNotIn("PRIVATE", json.dumps(records))

    def test_launch_family_projects_validated_identifier_and_milliseconds(self):
        data = self.metric(values=[800, 900, 1000])
        metric = data[0]["testRuns"][0]["metrics"][0]
        identifier = "com.apple.dt.XCTMetric_ApplicationLaunch-FirstFrame_2-Kit.duration"
        metric.update(identifier=identifier, unitOfMeasurement="ms")
        records = ci.metric_records(data, [ci.LAUNCH])
        self.assertEqual(len(records), 1)
        self.assertEqual(records[0]["metric"], "application_launch_family_duration")
        self.assertEqual(records[0]["framework_identifier"], identifier)
        self.assertEqual(records[0]["unit"], "ms")
        self.assertEqual(records[0]["samples"], [800, 900, 1000])
        self.assertNotIn("PRIVATE", json.dumps(records))
        self.assertTrue(ci.numeric_metrics_complete([ci.LAUNCH], records))
        self.assertEqual(ci.metric_records(data, [ci.TABS]), [])
        data[0]["testIdentifier"] = ci.TABS
        self.assertEqual(ci.metric_records(data, [ci.TABS]), [])

    def test_launch_family_rejects_invalid_identifiers(self):
        data = self.metric()
        metric = data[0]["testRuns"][0]["metrics"][0]
        prefix = "com.apple.dt.XCTMetric_ApplicationLaunch"
        for identifier in (
            "org.private.XCTMetric_ApplicationLaunch-Test.duration",
            prefix + "Like-Test.duration",
            prefix + "-.duration",
            prefix + "-a/b.duration",
            prefix + "-" + chr(0x010D) + ".duration",
            prefix + "-Test.duration\n",
            prefix + "-Test.duration.extra",
            prefix + "-" + "a" * 81 + ".duration",
        ):
            with self.subTest(identifier=identifier):
                metric["identifier"] = identifier
                self.assertEqual(ci.metric_records(data, [ci.LAUNCH]), [])

    def test_numeric_completion_requires_exact_aliases_and_positive_time_samples(self):
        data = self.metric(ci.TABS, values=[50, 100, 150])
        metric = data[0]["testRuns"][0]["metrics"][0]
        metric.update(identifier="com.apple.dt.XCTMetric_Clock.time.monotonic", unitOfMeasurement="ms")
        records = ci.metric_records(data, [ci.TABS])
        self.assertTrue(ci.numeric_metrics_complete([ci.TABS], records))
        self.assertFalse(ci.numeric_metrics_complete([ci.TABS], [
            dict(records[0], metric="unrelated_clock"),
        ]))
        self.assertFalse(ci.numeric_metrics_complete([ci.LAUNCH], [
            dict(records[0], test=ci.LAUNCH, metric="unrelated_launch"),
        ]))
        for values in ([0, 100, 150], [-1, 100, 150], [50, 100], [50, 100, float("inf")]):
            with self.subTest(values=values):
                metric["measurements"] = values
                self.assertFalse(ci.numeric_metrics_complete([ci.TABS], ci.metric_records(data, [ci.TABS])))

    def test_launch_requires_actual_launch_samples_not_clock_or_test_duration(self):
        self.assertFalse(ci.numeric_metrics_complete([ci.LAUNCH], []))
        data = self.metric(values=[0.1, 0.2])
        self.assertFalse(ci.numeric_metrics_complete([ci.LAUNCH], ci.metric_records(data, [ci.LAUNCH])))
        data = self.metric()
        data[0]["testRuns"][0]["metrics"][0]["identifier"] = "com.apple.dt.XCTMetric_Clock.time"
        self.assertFalse(ci.numeric_metrics_complete([ci.LAUNCH], ci.metric_records(data, [ci.LAUNCH])))

    def test_log_projection_never_forwards_raw_diagnostics(self):
        lines = [
            "raw diagnostic PRIVATE USER DATA",
            "ELSEPIN_UI_PHASE native_tabs banner_ready elapsed_seconds=1.250",
            "ELSEPIN_UI_PHASE native_tabs private_location elapsed_seconds=2.0",
            "ELSEPIN_UI_PHASE native_tabs map_ready elapsed_seconds=3.0 PRIVATE TOKEN",
            "Test Case '-[LocusValidationUITests.ElsepinFlowUITests testNativeTabsStartupControl]' passed (2.5 seconds).",
            "RESPONSIVENESS_BENCHMARK checkpoint points=80000 samples=31 legacy_p50_us=8.0 current_p50_us=4.0 secret=123",
            "SAVED_SEARCH_BENCH query pins=1000 batches_per_trial=3 trials=3 original_ms=[1.2, 1.3, 1.1] prepared_ms=[0.1, 0.2, 0.1] private=12",
        ]
        records = ci.safe_log_records(lines)
        rendered = json.dumps(records)
        self.assertEqual(len(records), 4)
        self.assertNotIn("PRIVATE", rendered)
        self.assertNotIn("secret", rendered)
        self.assertNotIn("private", rendered)
        self.assertIn("CHECKPOINT_BENCHMARK", rendered)
        self.assertIn("SAVED_SEARCH_BENCHMARK", rendered)
        self.assertEqual(len(ci.safe_log_records(["ELSEPIN_UI_PHASE native_tabs map_ready elapsed_seconds=1"] * 1000)), 200)

    def test_search_arrays_preserve_each_scenario_and_reject_invalid_payloads(self):
        for scenario in ("query", "naming", "naming_same_latitude"):
            records = ci.safe_log_records([
                "SAVED_SEARCH_BENCH " + scenario +
                " pins=1000 results=40 batches_per_trial=3 trials=3 original_ms=[1.2, 1.3, 1.1]" +
                " prepared_ms=[0.1, 0.2, 0.1] latitude_filter_ms=[0.2, 0.3, 0.2]"
            ])
            self.assertEqual(len(records), 1)
            self.assertEqual(records[0][0], "SAVED_SEARCH_BENCHMARK")
            self.assertEqual(records[0][1]["scenario"], scenario)
            self.assertEqual(records[0][1]["original_ms"], [1.2, 1.3, 1.1])
            self.assertEqual(records[0][1]["latitude_filter_ms"], [0.2, 0.3, 0.2])
            self.assertEqual(records[0][1]["batches_per_trial"], 3)
        invalid = ["[]", "[true, 1]", '["PRIVATE", 1]', "[NaN, 1]", "[Infinity, 1]",
                   "[1e309, 1]", "[" + str(10 ** 400) + ", 1]",
                   json.dumps([1] * 51), "[[1], 2]", "[broken]"]
        for raw in invalid:
            records = ci.safe_log_records([
                "SAVED_SEARCH_BENCH naming_same_latitude pins=1000 original_ms=" + raw
            ])
            self.assertEqual(len(records), 1)
            self.assertNotIn("original_ms", records[0][1], raw)
            self.assertNotIn("PRIVATE", json.dumps(records))
        self.assertEqual(ci.safe_log_records([
            "SAVED_SEARCH_BENCH PRIVATE pins=1000 original_ms=[1, 2, 3]"
        ]), [])

    def test_framework_prefix_and_compiler_errors_are_safely_projected(self):
        records = ci.safe_log_records([
            "2026-12-02 XCTest[PRIVATE] ELSEPIN_UI_PHASE native_tabs map_ready elapsed_seconds=1.2",
            "/private/PRIVATE.swift:123:5: error: cannot find 'PRIVATE TOKEN' in scope",
            "Executed 725 tests, with 0 failures (0 unexpected) in 2.5 seconds"
        ])
        self.assertEqual([kind for kind, _ in records], ["UI_PHASE", "SWIFT_COMPILE_ERROR", "SWIFT_COUNTS"])
        self.assertEqual(records[1][1], {"category": "missing_symbol", "line": 123, "column": 5})
        self.assertEqual(records[2][1], {"executed": 725, "failed": 0})
        self.assertNotIn("PRIVATE", json.dumps(records))

    def test_assertion_locations_keep_known_source_and_drop_private_payloads(self):
        prefix = "/PRIVATE/ElsepinFlowUITests.swift:42: error: -[LocusValidationUITests."
        suffix = " testNativeTabsStartupControl] : XCTAssertTrue failed - PRIVATE PAYLOAD"
        records = ci.safe_log_records([prefix + "ElsepinFlowUITests" + suffix])
        self.assertEqual(records, [("UI_ASSERTION", {
            "test": ci.STARTUP, "source": "Validation/UITests/ElsepinFlowUITests.swift",
            "line": 42, "category": "assertion_failure",
        })])
        self.assertNotIn("PRIVATE", json.dumps(records))
        self.assertEqual(ci.safe_log_records([prefix + "ElsepinBackupUITests" + suffix]), [])
        self.assertEqual(ci.safe_log_records([
            (prefix + "ElsepinFlowUITests" + suffix).replace("testNativeTabsStartupControl", "testPrivateName")
        ]), [])
        self.assertEqual(ci.safe_log_records([
            (prefix + "ElsepinFlowUITests" + suffix).replace(".swift:42:", ".swift:0:")
        ]), [])

    def test_counts_are_strict_and_failures_are_classified_without_echo(self):
        self.assertIsNone(ci.summary_counts({}))
        self.assertIsNone(ci.summary_counts({"passedTests": True, "failedTests": 0, "skippedTests": 0}))
        self.assertEqual(ci.summary_counts({"passedTests": 3, "failedTests": 0, "skippedTests": 0}), (3, 0, 0))
        self.assertEqual(ci.failure_category("PRIVATE: Test exceeded execution time allowance of 3 minutes"),
                         "test_time_allowance")
        self.assertEqual(ci.failure_category("PRIVATE: Failed matching snapshots, Timed out"),
                         "accessibility_snapshot_timeout")

    def report_fixture(self, passed=2, failed=0, skipped=0, exit_code=0, metrics=None):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            (directory / "tests.xcresult").mkdir()
            (directory / "exit.json").write_text(json.dumps({"exit_code": exit_code, "timed_out": False}))
            summary = {"passedTests": passed, "failedTests": failed, "skippedTests": skipped}
            with patch.object(ci, "xcresult_json", side_effect=[summary, metrics]), redirect_stdout(io.StringIO()):
                return ci.report(directory, "navigation")

    def test_missing_skipped_failed_or_failed_process_never_become_success(self):
        self.assertEqual(self.report_fixture(), 0)
        self.assertEqual(self.report_fixture(passed=1, skipped=1), 1)
        self.assertEqual(self.report_fixture(passed=1, failed=1), 1)
        self.assertEqual(self.report_fixture(exit_code=65), 1)
        self.assertEqual(self.report_fixture(passed=0), 1)
        with tempfile.TemporaryDirectory() as temp, redirect_stdout(io.StringIO()):
            self.assertEqual(ci.report(Path(temp), "navigation"), 1)

    def test_rejects_oversized_json_and_preserves_sample_count_when_bounded(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "metrics.json"
            path.write_text('{"safe": 1}')
            with patch.object(ci, "MAX_JSON_BYTES", 2):
                self.assertIsNone(ci.read_json(path))
        records = ci.metric_records(self.metric(values=[0.5] * 60), [ci.LAUNCH])
        self.assertEqual(records[0]["sample_count"], 60)
        self.assertEqual(len(records[0]["samples"]), 50)
        self.assertTrue(records[0]["samples_truncated"])


if __name__ == "__main__":
    unittest.main()
