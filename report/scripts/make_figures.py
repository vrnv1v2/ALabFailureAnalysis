"""Figures for the Roper IPA machine-failure report (clear-visuals style).
All values are results computed earlier in the project (see report); no simulated data."""
import sys
try:
    # Style helpers from the clear-visuals skill (Computer Modern serif, cobalt accent)
    sys.path.insert(0, "/mnt/skills/plugins/clear-visuals/scripts")
    from visual_style import mpl_style, palette, export_figure
except ImportError:
    # Fallback with the same colours if the skill is not installed
    from pathlib import Path
    def palette(theme="light", purpose="paper"):
        return {"primary": "#164BAE", "data": "#8A8A8A", "highlight": "#408440", "text": "#000000", "grid": "#DEDEDE"}
    def mpl_style(theme="light", purpose="paper"):
        return {"font.family": "serif", "font.size": 9, "axes.spines.top": False, "axes.spines.right": False,
                "axes.edgecolor": "#DEDEDE", "pdf.fonttype": 42, "savefig.dpi": 300}
    def export_figure(fig, stem, formats=("pdf", "png")):
        stem = Path(stem); stem.parent.mkdir(parents=True, exist_ok=True)
        for fmt in formats:
            fig.savefig(stem.with_suffix("." + fmt), dpi=300)

import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

plt.rcParams.update(mpl_style("light", "paper"))
P = palette("light", "paper")
CO, GR, GN, BK, GD = P["primary"], P["data"], P["highlight"], P["text"], P["grid"]
LIGHT = "#D4D4D4"
W = 6.5

def panel(ax, letter, title):
    ax.set_title(f"$\\mathbf{{{letter}}}$   {title}", loc="left", fontsize=9, pad=6)

def clean(ax, grid_axis="x"):
    ax.grid(axis=grid_axis, color=GD, lw=0.6); ax.set_axisbelow(True)

# ---------------- Figure 2: what fails ----------------
fig, axs = plt.subplots(1, 3, figsize=(W, 2.5), gridspec_kw={"width_ratios": [1.25, 1.1, 1.0]})
cats = ["Stock-out", "Mechanical", "User behavior", "Incomplete", "Operational", "Electronics"]
vals = [41.1, 38.8, 10.1, 6.0, 3.4, 0.6]
ax = axs[0]; y = np.arange(len(cats))[::-1]
ax.barh(y, vals, color=[CO, CO] + [LIGHT] * 4, height=0.62)
for yi, v in zip(y, vals): ax.text(v + 1, yi, f"{v:.1f}%", va="center", fontsize=8)
ax.set_yticks(y, cats); ax.set_xlim(0, 52); ax.set_xlabel("Share of 7.88M failed uses (%)"); clean(ax)
panel(ax, "a", "Failure categories")
mech = ["Door blocked", "Other mechanical", "Door left open", "Door not locked"]
mv = [15.0, 10.7, 8.4, 4.7]
ax = axs[1]; y = np.arange(len(mech))[::-1]
ax.barh(y, mv, color=[CO, LIGHT, CO, CO], height=0.62)
for yi, v in zip(y, mv): ax.text(v + 0.4, yi, f"{v:.1f}%", va="center", fontsize=8)
ax.set_yticks(y, mech); ax.set_xlim(0, 19); ax.set_xlabel("Share of all failed uses (%)"); clean(ax)
panel(ax, "b", "Mechanical, by kind")
fam = ["scrubEx", "Linen Center", "scrubBank", "alEx SD"]
uses = [83.5, 14.4, 1.2, 0.4]; fails = [76.4, 21.4, 0.8, 1.0]
ax = axs[2]; y = np.arange(len(fam))[::-1]; h = 0.36
ax.barh(y + h / 2, uses, height=h, color=LIGHT, label="Share of uses")
ax.barh(y - h / 2, fails, height=h, color=CO, label="Share of failures")
ax.set_yticks(y, fam); ax.set_xlim(0, 112); ax.set_xticks([0, 50, 100]); ax.set_xlabel("Share (%)"); clean(ax)
for yi, a, b in zip(y, uses, fails):
    if a < 5: ax.text(max(a, b) + 2, yi, f"{a:.1f}% / {b:.1f}%", va="center", fontsize=7)
ax.text(uses[0] + 2, y[0] + h / 2, "uses", va="center", fontsize=7)
ax.text(fails[0] + 2, y[0] - h / 2, "failures", va="center", fontsize=7)
panel(ax, "c", "Families")
fig.subplots_adjust(left=0.13, right=0.97, bottom=0.2, top=0.87, wspace=0.75)
export_figure(fig, "figures/fig02_what_fails"); plt.close(fig)

# ---------------- Figure 3: top codes per family ----------------
top = {
    "Linen Center": [("15 Blocked door", 67.0), ("26 Open-door dispense", 21.6), ("16 Bad weight", 6.8), ("81 Opening door blocked", 2.4), ("11 Door did not open", 2.0)],
    "scrubEx": [("03 Item not available", 32.3), ("77 Item not stocked", 20.2), ("01 Incomplete", 7.8), ("19 Deposit door not opened", 5.7), ("79 Receiver door open", 4.8)],
    "alEx SD": [("03 Item not available", 29.9), ("18 SAM did not extend", 18.6), ("05 Already dispensed", 15.2), ("35 Lower SAM extended", 5.9), ("34 Upper SAM extended", 5.4)],
    "scrubBank": [("03 Item not available", 70.7), ("59 Bottom door not locked", 6.9), ("66 Not horizontal", 6.4), ("27 Door did not lock", 4.1), ("61 Bottom door not opened", 3.4)],
}
mechcodes = {"15", "26", "16", "81", "11", "18", "35", "34", "59", "66", "27", "79", "05"}
fig, axs = plt.subplots(2, 2, figsize=(W, 3.9))
for ax, (letter, (name, rows)) in zip(axs.flat, zip("abcd", top.items())):
    labels = [r[0] for r in rows]; v = [r[1] for r in rows]; y = np.arange(5)[::-1]
    cols = [CO if l.split()[0] in mechcodes else LIGHT for l in labels]
    ax.barh(y, v, color=cols, height=0.62)
    for yi, vv in zip(y, v): ax.text(vv + 1, yi, f"{vv:.1f}%", va="center", fontsize=7.5)
    ax.set_yticks(y, labels, fontsize=7.5); ax.set_xlim(0, 84); clean(ax)
    ax.set_xlabel("Share of family's failed uses (%)", fontsize=8)
    panel(ax, letter, name)
axs[0, 0].text(83, 0, "Codes 15 + 26:\n89% of failures", ha="right", va="center", fontsize=8, color=GN)
fig.subplots_adjust(left=0.24, right=0.97, bottom=0.1, top=0.93, wspace=1.15, hspace=0.62)
export_figure(fig, "figures/fig03_top_codes"); plt.close(fig)

# ---------------- Figure 4: worst 10% ----------------
types = ["scrubex-1", "alex2.0-3", "alex2.0-1", "scrubex-2", "scrubex2.0-5", "sbsx-51", "scrubex2.0-2", "scrubex2.0-3",
         "scrubex2.0-4", "scrubex-5", "scrubex-4", "mlc-1", "sbsx-49", "sd-49", "alex2.0-4"]
share = [59, 56, 53, 46, 44, 44, 42, 42, 40, 34, 31, 30, 29, 25, 19]
typewide = {"mlc-1", "sd-49"}
fig, axs = plt.subplots(1, 2, figsize=(W, 3.2), gridspec_kw={"width_ratios": [1.3, 1.0]})
ax = axs[0]; y = np.arange(len(types))[::-1]
ax.barh(y, share, color=[LIGHT if t in typewide else CO for t in types], height=0.66)
ax.axvline(10, color=BK, lw=0.9, ls="--"); ax.text(11, y[-1] - 0.9, "10%: an even share", fontsize=7.5)
for yi, v in zip(y, share): ax.text(v + 1, yi, f"{v}%", va="center", fontsize=7)
ax.set_yticks(y, types, fontsize=7.5); ax.set_xlim(0, 68); ax.set_ylim(-1.6, len(types) - 0.4)
ax.set_xlabel("Share of the type's machine faults from its worst 10% (%)"); clean(ax)
ax.text(38, y[types.index("mlc-1")], "← type-wide", va="center", fontsize=7)
ax.text(33, y[types.index("sd-49")], "← type-wide", va="center", fontsize=7)
panel(ax, "a", "Worst 10% of machines, share of faults")
ft = ["scrubex-1", "alex2.0-3", "alex2.0-1", "scrubex-2", "scrubex2.0-3", "scrubex2.0-2", "scrubex2.0-5", "scrubex2.0-4", "scrubex-4", "mlc-1", "sd-49"]
fx = [12.1, 11.2, 8.8, 7.7, 6.9, 6.4, 6.3, 6.2, 5.1, 4.9, 4.0]
ax = axs[1]; y = np.arange(len(ft))[::-1]
ax.barh(y, fx, color=CO, height=0.62)
for yi, v in zip(y, fx): ax.text(v + 0.2, yi, f"{v:.1f}$\\times$", va="center", fontsize=7)
ax.set_yticks(y, ft, fontsize=7.5); ax.set_xlim(0, 14.5); clean(ax)
ax.set_xlabel("Fault rate, worst 10% ÷ other 90%")
panel(ax, "b", "How much worse they fault")
fig.subplots_adjust(left=0.13, right=0.97, bottom=0.14, top=0.92, wspace=0.62)
export_figure(fig, "figures/fig04_worst10"); plt.close(fig)

# ---------------- Figure 5: fault kinds that separate worst ----------------
kt = [("sbsx-51", "Door not locked", 85, 28), ("scrubex-1", "Arm / slot", 80, 52), ("scrubex-2", "Arm / slot", 79, 60),
      ("sd-49", "Other mechanical", 84, 57), ("mlc-1", "Door blocked", 72, 57), ("scrubex2.0-2", "Arm / slot", 89, 76),
      ("scrubex2.0-4", "Door left open", 68, 55), ("scrubex2.0-5", "Door left open", 71, 60), ("alex2.0-3", "Other mechanical", 14, 2),
      ("scrubex2.0-3", "Door left open", 99.7, 99.0)]
fig, ax = plt.subplots(figsize=(W, 2.9))
y = np.arange(len(kt))[::-1]
for yi, (t, k, w, o) in zip(y, kt):
    ax.plot([o, w], [yi, yi], color=LIGHT, lw=2.2, zorder=1)
    ax.scatter(o, yi, s=26, color=GR, zorder=2, marker="o")
    ax.scatter(w, yi, s=30, color=CO, zorder=3, marker="D")
ax.set_yticks(y, [f"{t}  ({k})" for t, _, k in [(a, 0, b) for a, b, _, _ in kt]], fontsize=7.5)
ax.set_xlim(0, 104); ax.set_xlabel("Share of the group's machine faults of that kind (%)"); clean(ax)
ax.scatter([], [], s=30, color=CO, marker="D", label="Worst 10%"); ax.scatter([], [], s=26, color=GR, label="Other 90%")
ax.legend(frameon=False, fontsize=7.5, loc="upper left")
panel(ax, "", "The fault kind that most separates the worst machines from the rest")
fig.subplots_adjust(left=0.3, right=0.98, bottom=0.16, top=0.9)
export_figure(fig, "figures/fig05_fault_kinds"); plt.close(fig)

# ---------------- Figure 6: service gap ----------------
st = ["scrubex-1", "alex2.0-3", "alex2.0-1", "scrubex-2", "scrubex2.0-3", "scrubex2.0-2", "scrubex2.0-5", "scrubex2.0-4", "scrubex-4", "mlc-1", "sd-49"]
fx = [12.1, 11.2, 8.8, 7.7, 6.9, 6.4, 6.3, 6.2, 5.1, 4.9, 4.0]
tx = [1.2, 2.1, 1.6, 2.2, 2.5, 2.1, 1.8, 2.1, 1.2, 1.5, 0.7]
nt_w = [46, 46, 46, 35, 10, 25, 40, 25, 53, 36, 40]
nt_o = [59, 59, 57, 57, 52, 51, 59, 54, 67, 55, 44]
fig, axs = plt.subplots(1, 2, figsize=(W, 3.0))
ax = axs[0]; y = np.arange(len(st))[::-1]
for yi, a, b in zip(y, fx, tx):
    ax.plot([b, a], [yi, yi], color=LIGHT, lw=2.2, zorder=1)
ax.scatter(fx, y, color=CO, marker="D", s=26, zorder=3, label="Faults (×)")
ax.scatter(tx, y, color=GR, marker="o", s=24, zorder=3, label="Tickets (×)")
ax.axvline(1, color=BK, lw=0.8, ls="--")
ax.set_yticks(y, st, fontsize=7.5); ax.set_xlim(0, 13.5); clean(ax)
ax.set_xlabel("Worst 10% ÷ other 90%")
ax.legend(frameon=False, fontsize=7.5, loc="lower right")
panel(ax, "a", "Faults vs. service tickets")
ax = axs[1]
for yi, a, b in zip(y, nt_w, nt_o):
    ax.plot([a, b], [yi, yi], color=LIGHT, lw=2.2, zorder=1)
ax.scatter(nt_w, y, color=CO, marker="D", s=26, zorder=3, label="Worst 10%")
ax.scatter(nt_o, y, color=GR, marker="o", s=24, zorder=3, label="Other 90%")
ax.set_yticks(y, st, fontsize=7.5); ax.set_xlim(0, 75); clean(ax)
ax.set_xlabel("Machines with no ticket all year (%)")
ax.legend(frameon=False, fontsize=7.5, loc="lower left")
panel(ax, "b", "Machines never ticketed")
fig.subplots_adjust(left=0.13, right=0.99, bottom=0.16, top=0.9, wspace=0.55)
export_figure(fig, "figures/fig06_service_gap"); plt.close(fig)

# ---------------- Figure 7: persistence + unticketed faults ----------------
pt = ["mlc-1", "alex2.0-3", "scrubex-2", "scrubex-5", "scrubex-1", "alex2.0-1", "scrubex2.0-2", "scrubex-4", "scrubex2.0-4", "scrubex2.0-3", "scrubex2.0-5"]
pv = [67.5, 65.0, 59.2, 57.1, 50.0, 42.9, 41.8, 36.4, 34.2, 28.7, 25.0]
fig, axs = plt.subplots(1, 2, figsize=(W, 2.9), gridspec_kw={"width_ratios": [1.35, 1.0]})
ax = axs[0]; y = np.arange(len(pt))[::-1]
ax.barh(y, pv, color=CO, height=0.62)
ax.axvline(10, color=BK, lw=0.9, ls="--"); ax.text(11, -1.05, "10%: chance", fontsize=7.5)
for yi, v in zip(y, pv): ax.text(v + 1, yi, f"{v:.0f}%", va="center", fontsize=7)
ax.set_yticks(y, pt, fontsize=7.5); ax.set_xlim(0, 80); ax.set_ylim(-1.5, len(pt) - 0.4); clean(ax)
ax.set_xlabel("First-half worst 10% still worst in second half (%)")
panel(ax, "a", "Bad machines stay bad")
ax = axs[1]
lab = ["Machines", "Machine faults"]
ax.bar([0, 1], [53, 37], color=[LIGHT, CO], width=0.55)
for x, v in zip([0, 1], [53, 37]): ax.text(x, v + 1.5, f"{v}%", ha="center", fontsize=9)
ax.set_xticks([0, 1], lab); ax.set_ylim(0, 65); ax.set_ylabel("Share on never-ticketed machines (%)"); clean(ax, "y")
ax.text(1, 18, "about 1.1M\nfaults", ha="center", fontsize=7.5, color="white")
panel(ax, "b", "Never-ticketed machines")
fig.subplots_adjust(left=0.13, right=0.98, bottom=0.17, top=0.9, wspace=0.45)
export_figure(fig, "figures/fig07_persistence_unticketed"); plt.close(fig)

print("done")
