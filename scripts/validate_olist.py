"""Run the real Stage 3 suite and document failures separately from source warnings."""
import unittest
from clean_olist import ROOT, DOC


class Results(unittest.TextTestResult):
    """Retain successful case names for the Markdown audit."""
    def startTest(self, test):
        super().startTest(test)
        self.executed.append(test.id())

    def startTestRun(self):
        self.executed = []


def main() -> int:
    """Exit nonzero if any integrity or reproducibility check failed."""
    suite = unittest.defaultTestLoader.discover(str(ROOT / "tests"), pattern="test_data_quality.py")
    result = unittest.TextTestRunner(verbosity=2, resultclass=Results).run(suite)
    errors = {case.id(): trace.strip().splitlines()[-1] for case, trace in result.errors + result.failures}
    lines = ["# Stage 3 validation", "",
             f"Executed {result.testsRun} tests. PASS {result.testsRun-len(errors)} · FAIL {len(errors)}.",
             "", "Each test checks the pinned release or an isolated synthetic fixture. "
             "Reproducibility requires two completed cleaning runs and verifies the current files against both manifests.",
             "", "| Check | Outcome |", "|---|---|"]
    for name in result.executed:
        lines.append(f"| {name.replace('test_data_quality.', '')} | {'FAIL' if name in errors else 'PASS'} |")
    for name, reason in errors.items():
        lines.append(f"\nFAIL · {name} · unresolved · {reason}")
    if result.wasSuccessful():
        lines.extend(["", "## WARNING · Source issues", "",
                      "These six groups are observations, separate from test outcomes. Root causes beyond the recorded data are unknown.",
                      "", "| Evidence | Treatment |","|---|---|",
                      "| Reversed event times or missing delivery events | Durations suppressed where unreliable. Source events retained. |",
                      "| Absent line items, payments or reviews | Presence indicators and null measures. No imputation. |",
                      "| Amount differences and unusual payment details | Retained for investigation. No balancing entries. |",
                      "| Missing translations and incomplete product attributes | Fallback labels and flags. Four zero weights retained. |",
                      "| Reused review IDs and multiple reviews | Composite key validated. Mean calculated per order. |",
                      "| Repeated coordinates, conflicting localities and unmatched prefixes | Deduplicated before aggregation. Ambiguous labels null. |",
                      "", "See [cleaning report](cleaning_report.md) for counts. No unresolved test failures."])
    (DOC / "validation_report.md").write_text("\n".join(lines)+"\n",encoding="utf-8")
    return int(not result.wasSuccessful())


if __name__ == "__main__":
    raise SystemExit(main())
