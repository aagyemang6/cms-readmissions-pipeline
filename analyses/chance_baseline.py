"""How many "consistently worse" hospitals would we find by chance alone?

A hospital is "consistently worse" when every condition it is measured on (at least 3) has an excess
readmission ratio above a threshold. About half of all ratios are above 1.0, so some hospitals will
clear that bar by luck. This script measures how many.

Method (a permutation test): within each condition, shuffle the ratios randomly across hospitals,
keeping which conditions each hospital is measured on. Each condition keeps its real spread of
ratios, but any link between a hospital's conditions is broken. Count the consistently worse
hospitals in the shuffled data, and repeat 1,000 times. If the real count is far above the shuffled
counts, hospitals really are consistently worse, not just unlucky.

Reads the dashboard exports, so it needs no database. Run after export_for_tableau.py:

    python analyses/chance_baseline.py
"""
import csv
import random
from collections import defaultdict
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "dashboard" / "data"
THRESHOLDS = [1.00, 1.01, 1.02, 1.03, 1.05]
MIN_CONDITIONS = 3
SHUFFLES = 1000
SEED = 42  # fixed, so every run gives the same numbers


def load_ratios() -> dict[str, dict[str, float]]:
    """facility_id -> {condition: ratio}, for hospitals with ratios for at least 3 conditions."""
    ratios: dict[str, dict[str, float]] = defaultdict(dict)
    with (DATA / "readmissions_by_condition.csv").open(newline="") as f:
        for row in csv.DictReader(f):
            if row["excess_readmission_ratio"]:
                ratios[row["facility_id"]][row["condition"]] = float(row["excess_readmission_ratio"])
    return {h: c for h, c in ratios.items() if len(c) >= MIN_CONDITIONS}


def load_penalties() -> dict[str, float]:
    """facility_id -> estimated FY 2026 penalty in dollars (0 when there is no estimate)."""
    with (DATA / "hospitals.csv").open(newline="") as f:
        return {r["facility_id"]: float(r["est_penalty_dollars"] or 0) for r in csv.DictReader(f)}


def consistently_worse(ratios: dict[str, dict[str, float]], threshold: float) -> list[str]:
    return [h for h, by_condition in ratios.items() if all(r > threshold for r in by_condition.values())]


def shuffled(ratios: dict[str, dict[str, float]], rng: random.Random) -> dict[str, dict[str, float]]:
    """The same hospitals and conditions, with each condition's ratios shuffled across hospitals."""
    slots = [(h, c) for h, by_condition in ratios.items() for c in by_condition]
    by_condition: dict[str, list[float]] = defaultdict(list)
    for h, c in slots:
        by_condition[c].append(ratios[h][c])
    for values in by_condition.values():
        rng.shuffle(values)
    draws = {c: iter(v) for c, v in by_condition.items()}
    result: dict[str, dict[str, float]] = defaultdict(dict)
    for h, c in slots:
        result[h][c] = next(draws[c])
    return result


def main() -> None:
    ratios = load_ratios()
    penalties = load_penalties()
    total_penalty = sum(penalties.values())

    rng = random.Random(SEED)
    shuffles = [shuffled(ratios, rng) for _ in range(SHUFFLES)]

    print(f"{len(ratios):,} hospitals with ratios for at least {MIN_CONDITIONS} conditions, {SHUFFLES:,} shuffles\n")
    print("| Worse means ratio above | Hospitals found | Expected by chance (95% range) | Found / chance | Share not explained by chance | Shuffles reaching the real count | Penalty dollars | Share of all penalty dollars |")
    print("|---|---|---|---|---|---|---|---|")
    for t in THRESHOLDS:
        found = consistently_worse(ratios, t)
        counts = sorted(len(consistently_worse(s, t)) for s in shuffles)
        expected = sum(counts) / len(counts)
        low, high = counts[int(0.025 * SHUFFLES)], counts[int(0.975 * SHUFFLES) - 1]
        reached = sum(c >= len(found) for c in counts)
        dollars = sum(penalties.get(h, 0) for h in found)
        print(
            f"| {t:.2f} | {len(found)} | {expected:.0f} ({low} to {high}) | {len(found) / expected:.1f}x "
            f"| {100 * (1 - expected / len(found)):.0f}% | {reached} of {SHUFFLES:,} "
            f"| ${dollars / 1e6:.1f}M | {100 * dollars / total_penalty:.1f}% |"
        )


if __name__ == "__main__":
    main()
