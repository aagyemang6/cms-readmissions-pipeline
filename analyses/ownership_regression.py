"""Does the for-profit readmissions gap survive once we control for state, size, patients and star rating?

Section 2 of FINDINGS compares ownership groups one at a time. But ownership overlaps with other
things: for-profit hospitals are more common in some states, differ in size, and serve different
shares of low-income patients. This script fits a weighted regression that holds those fixed.

Data: one row per hospital per condition with a published excess readmission ratio (11,523 rows,
hospitals in the FY 2026 HRRP payment file; Maryland is exempt and hospitals that closed are left out).

Outcome: how far the hospital is from expected, in percent: (ratio - 1) x 100. A coefficient of +1.0
means 1 percentage point more readmissions than expected than the reference group.

Weights: eligible discharges for that hospital and condition, from the HRRP payment file. A ratio
based on 900 patients is more reliable than one based on 30, so it counts for more. (The public
file hides discharges at low volumes, so the payment file's counts are used instead.)

Standard errors: clustered by hospital, because the up-to-six ratios of one hospital are not
independent of each other.

Models, each adding to the one before:
  1. ownership + condition
  2. + state
  3. + hospital size (log of eligible discharges across all conditions) + peer group
     (CMS's quintile of dual-eligible, low-income patients)
  4. + CMS star rating. Readmissions are one input to the star rating, so this model partly
     controls for the outcome itself; read it as a lower bound for the ownership gap.
Plus model 3 again without weights, as a check that the weights don't drive the result.

Uses only the Python standard library, so the math is all here to read. Before fitting, it checks
the solver against weighted group means it can compute directly.

Run after export_for_tableau.py, with the CMS files in cms_data/ (see load_cms.py):

    python analyses/ownership_regression.py
"""
import csv
import math
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXPORTS = ROOT / "dashboard" / "data"
PAYMENT_FILE = ROOT / "cms_data" / "hrrp_supplemental" / "FR FY 2026.txt"

# payment file measure codes -> condition names used everywhere else in the project
CONDITIONS = {
    "AMI": "Heart attack",
    "COPD": "COPD",
    "HF": "Heart failure",
    "pneumonia": "Pneumonia",
    "CABG": "Bypass surgery (CABG)",
    "THA/TKA": "Hip/knee replacement",
}

# reference (left-out) category for each categorical variable
REFERENCE = {
    "ownership": "Non-profit",
    "condition": "Heart failure",
    "state": "CA",
    "peer_group": "3",
    "stars": "3",
}


# ---------------------------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------------------------

def number(text: str) -> float:
    """The payment file writes large counts with a thousands separator: '1,218'."""
    return float(text.replace(",", ""))


def load_rows() -> list[dict]:
    """One dict per hospital-condition ratio, with everything the models need."""
    with PAYMENT_FILE.open(newline="", encoding="cp1252") as f:
        lines = list(csv.reader(f, delimiter="\t"))
    headers = [h.strip() for h in lines[1]]
    payment = {}
    for line in lines[2:]:
        record = dict(zip(headers, line))
        if record["Hospital CCN"].isdigit():  # skips the "End of worksheet" footer
            payment[record["Hospital CCN"]] = record

    with (EXPORTS / "readmissions_by_condition.csv").open(newline="") as f:
        public = [r for r in csv.DictReader(f) if r["excess_readmission_ratio"]]

    rows = []
    for r in public:
        p = payment.get(r["facility_id"])
        if p is None or not r["ownership_group"]:
            continue  # not in the FY 2026 program, or no ownership on file
        code = next(k for k, v in CONDITIONS.items() if v == r["condition"])
        rows.append({
            "hospital": r["facility_id"],
            "y": (float(r["excess_readmission_ratio"]) - 1) * 100,
            "weight": number(p[f"Number of eligible discharges for {code}"]),
            "ownership": r["ownership_group"],
            "condition": r["condition"],
            "state": r["state"],
            "stars": r["hospital_overall_rating"] or "No rating",
            "peer_group": p["Peer group assignment"],
        })

    # hospital size: eligible discharges summed over the six conditions
    size = defaultdict(float)
    for code in CONDITIONS:
        for ccn, p in payment.items():
            value = p[f"Number of eligible discharges for {code}"]
            if value not in (".", ""):
                size[ccn] += number(value)
    for row in rows:
        row["log_size"] = math.log(size[row["hospital"]])
    return rows


def design(rows: list[dict], categoricals: list[str], numerics: list[str]):
    """Sparse design matrix: each row is a list of (column index, value). Column 0 is the intercept."""
    names = ["Intercept"]
    index = {}
    for var in categoricals:
        for level in sorted({r[var] for r in rows} - {REFERENCE[var]}):
            index[(var, level)] = len(names)
            names.append(f"{var}={level}")
    for var in numerics:
        index[(var, None)] = len(names)
        names.append(var)
    # center numerics so the intercept stays readable
    means = {v: sum(r[v] for r in rows) / len(rows) for v in numerics}

    X = []
    for r in rows:
        x = [(0, 1.0)]
        for var in categoricals:
            if r[var] != REFERENCE[var]:
                x.append((index[(var, r[var])], 1.0))
        for var in numerics:
            x.append((index[(var, None)], r[var] - means[var]))
        X.append(x)
    return X, names


# ---------------------------------------------------------------------------------------------
# Linear algebra (small dense matrices, sparse rows)
# ---------------------------------------------------------------------------------------------

def invert(A: list[list[float]]) -> list[list[float]]:
    """Gauss-Jordan inverse with partial pivoting."""
    n = len(A)
    M = [row[:] + [1.0 if i == j else 0.0 for j in range(n)] for i, row in enumerate(A)]
    for col in range(n):
        pivot = max(range(col, n), key=lambda r: abs(M[r][col]))
        if abs(M[pivot][col]) < 1e-12:
            raise ValueError(f"design matrix is singular at column {col}")
        M[col], M[pivot] = M[pivot], M[col]
        p = M[col][col]
        M[col] = [v / p for v in M[col]]
        for r in range(n):
            if r != col and M[r][col] != 0.0:
                factor = M[r][col]
                M[r] = [a - factor * b for a, b in zip(M[r], M[col])]
    return [row[n:] for row in M]


def fit(rows: list[dict], X: list, weighted: bool = True) -> dict:
    """Weighted least squares with standard errors clustered by hospital (CR1 small-sample correction)."""
    k = max(j for x in X for j, _ in x) + 1
    w = [r["weight"] if weighted else 1.0 for r in rows]
    y = [r["y"] for r in rows]

    XtWX = [[0.0] * k for _ in range(k)]
    XtWy = [0.0] * k
    for x, wi, yi in zip(X, w, y):
        for a, va in x:
            XtWy[a] += wi * va * yi
            for b, vb in x:
                XtWX[a][b] += wi * va * vb
    bread = invert(XtWX)
    beta = [sum(bread[i][j] * XtWy[j] for j in range(k)) for i in range(k)]

    # residuals, R-squared, and per-hospital score sums for the clustered "meat"
    scores = defaultdict(lambda: [0.0] * k)
    ss_res = ss_tot = 0.0
    y_bar = sum(wi * yi for wi, yi in zip(w, y)) / sum(w)
    for r, x, wi, yi in zip(rows, X, w, y):
        e = yi - sum(beta[j] * v for j, v in x)
        ss_res += wi * e * e
        ss_tot += wi * (yi - y_bar) ** 2
        s = scores[r["hospital"]]
        for j, v in x:
            s[j] += wi * v * e
    meat = [[0.0] * k for _ in range(k)]
    for s in scores.values():
        nz = [(j, v) for j, v in enumerate(s) if v != 0.0]
        for a, va in nz:
            for b, vb in nz:
                meat[a][b] += va * vb

    n, g = len(rows), len(scores)
    correction = g / (g - 1) * (n - 1) / (n - k)
    bm = [[sum(bread[i][m] * meat[m][j] for m in range(k)) for j in range(k)] for i in range(k)]
    cov = [[correction * sum(bm[i][m] * bread[m][j] for m in range(k)) for j in range(k)] for i in range(k)]
    se = [math.sqrt(cov[i][i]) for i in range(k)]
    return {"beta": beta, "se": se, "r2": 1 - ss_res / ss_tot, "n": n, "clusters": g, "k": k}


# ---------------------------------------------------------------------------------------------
# Self-check and report
# ---------------------------------------------------------------------------------------------

def check_solver(rows: list[dict]) -> None:
    """With only ownership in the model, each coefficient must equal the weighted mean of its group
    minus the weighted mean of non-profits. Stop if the solver disagrees."""
    totals = defaultdict(lambda: [0.0, 0.0])
    for r in rows:
        totals[r["ownership"]][0] += r["weight"] * r["y"]
        totals[r["ownership"]][1] += r["weight"]
    means = {o: s / w for o, (s, w) in totals.items()}
    X, names = design(rows, ["ownership"], [])
    beta = fit(rows, X)["beta"]
    for name, b in zip(names[1:], beta[1:]):
        group = name.split("=", 1)[1]
        expected = means[group] - means["Non-profit"]
        assert abs(b - expected) < 1e-8, f"solver check failed for {group}: {b} vs {expected}"
    print("Solver check passed: ownership-only coefficients equal the weighted group mean differences.\n")


MODELS = [
    ("1. Ownership + condition", ["ownership", "condition"], [], True),
    ("2. + state", ["ownership", "condition", "state"], [], True),
    ("3. + size + peer group", ["ownership", "condition", "state", "peer_group"], ["log_size"], True),
    ("4. + star rating", ["ownership", "condition", "state", "peer_group", "stars"], ["log_size"], True),
    ("3 again, unweighted", ["ownership", "condition", "state", "peer_group"], ["log_size"], False),
]


def ci(b: float, se: float) -> str:
    return f"{b:+.2f} ({b - 1.96 * se:+.2f} to {b + 1.96 * se:+.2f})"


def main() -> None:
    rows = load_rows()
    print(f"{len(rows):,} hospital-condition ratios from {len({r['hospital'] for r in rows}):,} hospitals\n")
    check_solver(rows)

    results = []
    for label, cats, nums, weighted in MODELS:
        X, names = design(rows, cats, nums)
        results.append((label, names, fit(rows, X, weighted)))

    print("Ownership gap vs non-profit, in percentage points of readmissions vs expected (95% CI, clustered by hospital)\n")
    print("| Model | For-profit | Government | Physician-owned | R-squared |")
    print("|---|---|---|---|---|")
    for label, names, res in results:
        cells = []
        for group in ["For-profit", "Government", "Physician-owned"]:
            j = names.index(f"ownership={group}")
            cells.append(ci(res["beta"][j], res["se"][j]))
        print(f"| {label} | {' | '.join(cells)} | {res['r2']:.3f} |")

    # the other drivers, from models 3 and 4
    for label, names, res in (results[2], results[3]):
        print(f"\nModel {label}: size, peer group and star rating terms")
        print("| Term | Coefficient (95% CI) |")
        print("|---|---|")
        for j, name in enumerate(names):
            if name.startswith(("log_size", "peer_group", "stars")):
                print(f"| {name} | {ci(res['beta'][j], res['se'][j])} |")

    # how much does state matter? the spread of state effects in model 3
    label, names, res = results[2]
    states = sorted(((res["beta"][j], n.split("=", 1)[1]) for j, n in enumerate(names) if n.startswith("state=")))
    print(f"\nModel 3 state effects vs CA: lowest {states[0][1]} {states[0][0]:+.2f}, "
          f"highest {states[-1][1]} {states[-1][0]:+.2f}")
    print(f"\nRows: {res['n']:,}, hospitals (clusters): {res['clusters']:,}, parameters in model 4: {results[3][2]['k']}")


if __name__ == "__main__":
    main()
