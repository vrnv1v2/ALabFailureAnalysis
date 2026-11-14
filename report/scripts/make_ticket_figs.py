"""Repair and repeat-ticket figures, unplanned tickets only (Notebook 03 results)."""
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
import numpy as np, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
plt.rcParams.update(mpl_style("light", "paper"))
P = palette("light", "paper"); CO, GN, GD = P["primary"], P["highlight"], P["grid"]; LIGHT = "#D4D4D4"

# ---- Figure: fault-rate change after a ticket
rc = [("SAM (arm)", -71), ("Deposit Door", -67), ("User Door", -47), ("Loading Error", -41), ("Counterweight", -39),
      ("Uncategorized", -37), ("Main Door", -35), ("Packer", -30), ("Power Supply", -28), ("Curtain", -26), ("Badge Reader", -22),
      ("Network Intermittent", -16), ("No Trouble Found", -16), ("Power", -11), ("Computer Board", -11), ("Network Settings", -8),
      ("Service Door", -7), ("Touchscreen", -4)]
notrec = {"Touchscreen", "Computer Board", "Network Settings", "Network Intermittent", "Power", "No Trouble Found", "Service Door"}
fam = [("alEx SD", -56, 45), ("scrubBank", -47, 75), ("scrubEx", -38, 3143), ("Linen Center", -21, 859)]
fig, axs = plt.subplots(1, 2, figsize=(6.5, 3.5), gridspec_kw={"width_ratios": [1.35, 1.0]})
ax = axs[0]; y = np.arange(len(rc))[::-1]
ax.barh(y, [abs(v) for _, v in rc], color=[LIGHT if n in notrec else CO for n, _ in rc], height=0.66)
for yi, (_, v) in zip(y, rc): ax.text(abs(v) + 1, yi, f"−{abs(v)}%", va="center", fontsize=6.8)
ax.set_yticks(y, [n for n, _ in rc], fontsize=7); ax.set_xlim(0, 84)
ax.set_xlabel("Median drop in fault rate after a ticket (%)"); ax.grid(axis="x", color=GD, lw=0.6); ax.set_axisbelow(True)
ax.text(36, y[[n for n, _ in rc].index("Curtain")], "← Linen Center curtain", va="center", fontsize=7, color=GN)
ax.set_title("$\\mathbf{a}$   By ticket category", loc="left", fontsize=9, pad=6)
ax = axs[1]; yy = np.arange(len(fam))[::-1]
ax.barh(yy, [abs(v) for _, v, _ in fam], color=[CO, CO, CO, LIGHT], height=0.6)
for yi, (_, v, n) in zip(yy, fam): ax.text(abs(v) + 1.5, yi, f"−{abs(v)}%  ({n:,} tickets)", va="center", fontsize=7, bbox=dict(fc="white", ec="none", pad=0.6), zorder=5)
ax.set_yticks(yy, [f for f, _, _ in fam], fontsize=7.5); ax.set_xlim(0, 118)
ax.set_xlabel("Median drop in fault rate (%)"); ax.grid(axis="x", color=GD, lw=0.6); ax.set_axisbelow(True)
ax.axvline(33, color="black", lw=0.8, ls="--", zorder=1); ax.text(34, -0.75, "all: −33%", fontsize=7)
ax.set_ylim(-1.1, len(fam) - 0.4)
ax.set_title("$\\mathbf{b}$   By family", loc="left", fontsize=9, pad=6)
fig.subplots_adjust(left=0.18, right=0.98, bottom=0.13, top=0.92, wspace=0.55)
export_figure(fig, "figures/fig08_repairs_unplanned"); plt.close(fig)

# ---- Figure: repeat tickets
fams = ["Linen\nCenter", "scrubEx", "scrubBank", "alEx SD"]
data = {"30 days": ([37, 32, 38, 20], [23, 20, 33, 23]), "60 days": ([46, 40, 44, 20], [32, 27, 45, 31])}
fig, axs = plt.subplots(1, 2, figsize=(6.5, 2.7), sharey=True)
x = np.arange(4); h = 0.36
for ax, letter, (win, (w, o)) in zip(axs, "ab", data.items()):
    ax.bar(x - h / 2, w, width=h, color=CO, label="Worst 10%")
    ax.bar(x + h / 2, o, width=h, color=LIGHT, label="Other 90%")
    for xi, a, b in zip(x, w, o):
        ax.text(xi - h / 2, a + 1, f"{a}", ha="center", fontsize=7.5); ax.text(xi + h / 2, b + 1, f"{b}", ha="center", fontsize=7.5)
    ax.set_xticks(x, fams, fontsize=8); ax.set_ylim(0, 56)
    ax.grid(axis="y", color=GD, lw=0.6); ax.set_axisbelow(True)
    ax.set_title(f"$\\mathbf{{{letter}}}$   Another unplanned ticket within {win}", loc="left", fontsize=9, pad=6)
axs[0].set_ylabel("Share of closed tickets (%)")
axs[0].legend(frameon=False, fontsize=7.5, loc="upper right")
fig.subplots_adjust(left=0.09, right=0.99, bottom=0.17, top=0.88, wspace=0.12)
export_figure(fig, "figures/fig09_repeat_unplanned"); plt.close(fig)
print("ok")
