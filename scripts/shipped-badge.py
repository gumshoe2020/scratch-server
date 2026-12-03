"""Write a Shields endpoint from the whole-tree Nix coverage report."""
import argparse
import json
from pathlib import Path

CONFIG = Path(__file__).resolve().parents[1] / "coverage" / "ci.json"


def endpoint(report, thresholds):
    # The badge claims all runtime code. The shipped tree counts only code classified
    # security-relevant, so refuse to publish if anything was classified otherwise.
    every = report["summary"]["all"]
    if every["everything_else"]["sloc"] or any(every[k]["unknown_dependency_sizes"] for k in every):
        raise ValueError("some runtime code is outside the shipped tree or unsized")
    totals = report["shipped_tree"]["total"]
    counts = [totals[key] for key in ("proven", "tested", "trusted", "unverified")]
    if any(type(count) is not int or count < 0 for count in counts) or not sum(counts):
        raise ValueError("expected nonnegative shipped line counts and a positive total")
    percentage = 100 * totals["proven"] / sum(counts)
    colors = ("brightgreen", "green", "yellow", "orange")
    color = next((c for floor, c in zip(thresholds, colors) if percentage >= floor), "red")
    return dict(schemaVersion=1, label="shipped proven", message=f"{percentage:.2f}%", color=color)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("coverage", type=Path, help="Nix coverage output directory")
    parser.add_argument("output", type=Path, help="destination endpoint JSON")
    args = parser.parse_args()
    try:
        report = json.loads((args.coverage / "report.json").read_text())
        config = json.loads(CONFIG.read_text())
        badge = endpoint(report, config.get("proven_thresholds", [90, 75, 50, 25]))
        args.output.write_text(json.dumps(badge) + "\n")
    except (ValueError, OSError, KeyError, TypeError) as exc:
        parser.exit(1, f"shipped badge: {exc}\n")
    print(badge["message"])


if __name__ == "__main__":
    main()
