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
P = palette("light", "paper"); CO, BK, GD = P["primary"], P["text"], P["grid"]; LIGHT = "#D4D4D4"
W = 6.5
types = ["scrubex-1", "scrubex2.0-2", "scrubex-2", "sd-49", "scrubex-5", "sbsx-49", "scrubex-4", "scrubex2.0-5", "scrubex2.0-4", "sbsx-51"]
c03 = [34.6, 32.0, 34.7, 52.4, 34.0, 44.5, 29.3, 18.3, 20.3, 25.2]
c77 = [22.3, 23.5, 18.8, 0.1, 10.7, 0.0, 11.6, 15.8, 12.3, 0.1]
fig, axs = plt.subplots(1, 2, figsize=(W, 3.2), gridspec_kw={"width_ratios": [1.45, 1.0]})
ax = axs[0]; y = np.arange(len(types))[::-1]
ax.barh(y, c03, color=CO, height=0.62, label="03 item not available (ran out)")
ax.barh(y, c77, left=c03, color=LIGHT, height=0.62, label="77 item not stocked")
for yi, a, b in zip(y, c03, c77): ax.text(a + b + 1, yi, f"{a + b:.1f}", va="center", fontsize=7, bbox=dict(fc="white", ec="none", pad=0.6), zorder=5)
ax.axvline(47.3, color=BK, lw=0.8, ls="--", zorder=1); ax.text(48, -1.05, "47.3: all dispensing machines", fontsize=7)
ax.set_yticks(y, types, fontsize=7.5); ax.set_xlim(0, 72); ax.set_ylim(-1.5, len(types) - 0.4)
ax.set_xlabel("Stock-outs per 1,000 uses"); ax.grid(axis="x", color=GD, lw=0.6); ax.set_axisbelow(True)
ax.legend(frameon=False, fontsize=7, loc="upper center", bbox_to_anchor=(0.45, -0.2), ncol=2)
ax.set_title("$\\mathbf{a}$   Stock-out rate by type", loc="left", fontsize=9, pad=6)
ax = axs[1]
grp = ["Mostly code 77\n(setup, requests)", "Mostly code 03\n(restocking)", "Mixed"]
ex = [232, 117, 100]; n = [12, 7, 6]
yy = np.arange(3)[::-1]
ax.barh(yy, ex, color=[CO, LIGHT, LIGHT], height=0.6)
for yi, v, k in zip(yy, ex, n): ax.text(v + 6, yi, f"{v}k ({k} sites)", va="center", fontsize=7.5)
ax.set_yticks(yy, grp, fontsize=7.5); ax.set_xlim(0, 400)
ax.set_xlabel("Excess stock-outs (thousands)"); ax.grid(axis="x", color=GD, lw=0.6); ax.set_axisbelow(True)
ax.set_title("$\\mathbf{b}$   Top 25 hotspot sites", loc="left", fontsize=9, pad=6)
fig.subplots_adjust(left=0.13, right=0.97, bottom=0.27, top=0.91, wspace=0.75)
export_figure(fig, "figures/fig_stockouts"); plt.close(fig)
print("ok")
