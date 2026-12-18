#!/usr/bin/env python3
"""
Builds a static, colour-coded HTML dependency map for a project.

Usage: python3 project_map.py <project-root> [output.html]
"""
import os
import re
import sys
import json
import glob

RISK_PATTERNS = [
    (r"(auth|security|payment|encrypt)", "critical"),
    (r"(database|migration|schema|concurrency|lock)", "high"),
    (r"(forecast|model|train|ml_engine|ai_)", "high"),
    (r"(api|route|endpoint)", "medium"),
    (r"(test_|_test|spec)", "low"),
]

IMPORT_PATTERNS = {
    ".py": re.compile(r"^\s*(?:from\s+([\w.]+)\s+import|import\s+([\w.]+))", re.M),
    ".js": re.compile(r"(?:import .* from ['\"]([^'\"]+)['\"]|require\(['\"]([^'\"]+)['\"]\))"),
    ".ts": re.compile(r"(?:import .* from ['\"]([^'\"]+)['\"]|require\(['\"]([^'\"]+)['\"]\))"),
    ".tsx": re.compile(r"(?:import .* from ['\"]([^'\"]+)['\"]|require\(['\"]([^'\"]+)['\"]\))"),
    ".sh": re.compile(r"(?:\.\s+|source\s+)([\w./\-]+)|(?:bash|sh)\s+([\w./\-]+\.sh)"),
    ".md": re.compile(r"\[[^\]]*\]\(([^)]+\.(?:md|py|js|ts|tsx|sh))\)|`([\w./\-]+\.(?:md|py|js|ts|tsx|sh))`"),
}

SHEBANG_RE = re.compile(r"^#!.*\b(?:bash|sh)\b")

def risk_for(path: str) -> str:
    lower = path.lower()
    for pattern, level in RISK_PATTERNS:
        if re.search(pattern, lower):
            return level
    return "unclassified"

def is_shebang_script(path: str) -> bool:
    try:
        with open(path, encoding="utf-8", errors="ignore") as fh:
            first_line = fh.readline()
    except OSError:
        return False
    return bool(SHEBANG_RE.match(first_line))

def find_source_files(root: str):
    exts = tuple(IMPORT_PATTERNS.keys())
    skip_dirs = {"node_modules", ".git", "__pycache__", ".venv", "venv", "dist", "build", ".next"}
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in skip_dirs]
        for f in filenames:
            full = os.path.join(dirpath, f)
            if f.endswith(exts):
                yield full
            elif "." not in f and os.access(full, os.X_OK) and is_shebang_script(full):
                yield full

def load_performance_notes(root: str):
    notes = {}
    for path in glob.glob(os.path.join(root, "workflow", "tasks", "*", "AGENT_PERFORMANCE.md")):
        try:
            text = open(path, encoding="utf-8", errors="ignore").read()
        except OSError:
            continue
        bad = any(w in text.lower() for w in ["fabricat", "fail", "disqualif", "scope violation"])
        for line in text.splitlines():
            m = re.search(r"([.\w/\\-]+\.(?:py|js|ts|tsx))", line)
            if m:
                fname = m.group(1)
                notes.setdefault(fname, []).append("bad" if bad else "ok")
    return notes

def build_graph(root: str):
    files = list(find_source_files(root))
    rel_files = [os.path.relpath(f, root) for f in files]
    nodes = []
    edges = []
    notes = load_performance_notes(root)

    for full, rel in zip(files, rel_files):
        ext = os.path.splitext(full)[1]
        if not ext and is_shebang_script(full):
            ext = ".sh"
        try:
            text = open(full, encoding="utf-8", errors="ignore").read()
        except OSError:
            text = ""
        risk = risk_for(rel)
        history = notes.get(os.path.basename(rel), [])
        status = "unknown"
        if history:
            status = "flagged" if "bad" in history else "clean"
        module = rel.split(os.sep)[0] if os.sep in rel else "(root)"
        nodes.append({"id": rel, "risk": risk, "status": status, "size": len(text.splitlines()), "module": module})

        pattern = IMPORT_PATTERNS.get(ext)
        if not pattern:
            continue
        for match in pattern.finditer(text):
            target = next((g for g in match.groups() if g), None)
            if not target:
                continue
            candidates = [r for r in rel_files if os.path.splitext(r)[0].replace(os.sep, ".").endswith(
                target.replace("./", "").replace("../", "").replace("/", ".")
            )]
            for c in candidates:
                if c != rel:
                    edges.append({"source": rel, "target": c})
    return {"nodes": nodes, "edges": edges}

HTML_TEMPLATE = """<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>Project Map</title>
<script src="https://cdn.jsdelivr.net/npm/d3@7/dist/d3.min.js"></script>
<style>
  * { box-sizing: border-box; }
  html, body {
    margin:0; padding:0; overflow:hidden; width:100%; height:100%;
    font-family: -apple-system, "Segoe UI", system-ui, sans-serif;
    background: radial-gradient(ellipse at 50% 40%, #1a1d24 0%, #0d0f13 70%);
    color:#e8e8ec;
  }
  svg { position:fixed; top:0; left:0; width:100vw; height:100vh; display:block; }
  #legend {
    position:fixed; top:16px; left:16px;
    background: rgba(24,26,32,0.85); backdrop-filter: blur(8px);
    padding:14px 16px; border-radius:10px; font-size:12.5px;
    border: 1px solid rgba(255,255,255,0.08);
    box-shadow: 0 8px 24px rgba(0,0,0,0.4);
  }
  #legend b { font-size:11px; text-transform:uppercase; letter-spacing:0.06em; color:#9a9fae; font-weight:600; }
  .legend-item { display:flex; align-items:center; gap:8px; margin:5px 0; }
  .swatch { width:11px; height:11px; border-radius:50%; flex-shrink:0; }
  #hint {
    position:fixed; bottom:16px; left:16px; font-size:11.5px; color:#6b7080;
    background: rgba(24,26,32,0.7); padding:6px 10px; border-radius:6px;
  }
  text {
    fill:#c7cad3; font-size:10.5px; font-weight:500; pointer-events:none;
    text-shadow: 0 1px 3px rgba(0,0,0,0.9);
  }
  .link { stroke:#4a4e5c; stroke-opacity:0.45; fill:none; }
  circle { cursor:grab; }
  circle:active { cursor:grabbing; }
</style></head>
<body>
<div id="legend">
  <b>Risk</b>
  <div class="legend-item"><div class="swatch" style="background:#ff5c5c"></div>Critical</div>
  <div class="legend-item"><div class="swatch" style="background:#ff9f43"></div>High</div>
  <div class="legend-item"><div class="swatch" style="background:#ffd93d"></div>Medium</div>
  <div class="legend-item"><div class="swatch" style="background:#4ade80"></div>Low</div>
  <div class="legend-item"><div class="swatch" style="background:#6b7080"></div>Unclassified</div>
  <b style="display:block;margin-top:10px;">Ring = agent history</b>
  <div class="legend-item"><div class="swatch" style="background:none;border:2.5px solid #ff5c5c"></div>Flagged run</div>
  <div class="legend-item"><div class="swatch" style="background:none;border:2.5px solid #4ade80"></div>Clean run</div>
</div>
<div id="hint">Scroll to zoom · Drag background to pan · Drag a node to reposition</div>
<svg width="100%" height="100%"></svg>
<script>
const data = __DATA__;
const colors = {critical:"#ff5c5c", high:"#ff9f43", medium:"#ffd93d", low:"#4ade80", unclassified:"#6b7080"};
const borders = {flagged:"#ff5c5c", clean:"#4ade80", unknown:"rgba(255,255,255,0.15)"};
const svg = d3.select("svg");
const width = window.innerWidth, height = window.innerHeight;
const defs = svg.append("defs");

const riskGradients = {critical:"#ff5c5c", high:"#ff9f43", medium:"#ffd93d", low:"#4ade80", unclassified:"#6b7080"};
Object.entries(riskGradients).forEach(([key, color]) => {
  const g = defs.append("radialGradient").attr("id", "grad-" + key).attr("cx","35%").attr("cy","35%");
  g.append("stop").attr("offset","0%").attr("stop-color", d3.color(color).brighter(0.7));
  g.append("stop").attr("offset","100%").attr("stop-color", color);
});

const dropShadow = defs.append("filter").attr("id","drop-shadow").attr("x","-50%").attr("y","-50%").attr("width","200%").attr("height","200%");
dropShadow.append("feDropShadow").attr("dx",0).attr("dy",2).attr("stdDeviation",3).attr("flood-color","#000").attr("flood-opacity",0.5);

const viewport = svg.append("g").attr("class","viewport");
svg.call(d3.zoom().scaleExtent([0.15, 4]).on("zoom", (e) => viewport.attr("transform", e.transform)));
const modules = [...new Set(data.nodes.map(d => d.module))];
const moduleColor = d3.scaleOrdinal(d3.schemeTableau10).domain(modules);
const moduleCenters = {};
const angleStep = (2 * Math.PI) / Math.max(modules.length, 1);
const spreadRadius = Math.max(300, Math.min(width, height) * 0.4);
modules.forEach((m, i) => {
  moduleCenters[m] = {
    x: width/2 + Math.cos(i * angleStep) * spreadRadius,
    y: height/2 + Math.sin(i * angleStep) * spreadRadius
  };
});

const sim = d3.forceSimulation(data.nodes)
  .force("link", d3.forceLink(data.edges).id(d=>d.id).distance(60).strength(0.15))
  .force("charge", d3.forceManyBody().strength(-350))
  .force("center", d3.forceCenter(width/2, height/2))
  .force("collide", d3.forceCollide(d => Math.min(6 + Math.sqrt(d.size)/2, 24) + 8))
  .force("clusterX", d3.forceX(d => moduleCenters[d.module].x).strength(0.15))
  .force("clusterY", d3.forceY(d => moduleCenters[d.module].y).strength(0.15));

for (let i = 0; i < 300; i++) sim.tick();
const link = viewport.append("g").selectAll("path").data(data.edges).join("path").attr("class","link");
const nodeGroup = viewport.append("g").selectAll("g").data(data.nodes).join("g");

nodeGroup.append("circle")
  .attr("r", d => Math.min(6 + Math.sqrt(d.size)/2, 24) + 5)
  .attr("fill", "none")
  .attr("stroke", d => moduleColor(d.module))
  .attr("stroke-width", 3)
  .attr("stroke-opacity", 0.6);

const node = nodeGroup.append("circle")
  .attr("r", d => Math.min(6 + Math.sqrt(d.size)/2, 24))
  .attr("fill", d => "url(#grad-" + (d.risk in riskGradients ? d.risk : "unclassified") + ")")
  .attr("filter", "url(#drop-shadow)")
  .attr("stroke", d => borders[d.status] || "rgba(255,255,255,0.15)")
  .attr("stroke-width", d => d.status === "unknown" ? 1.5 : 3)
;
nodeGroup.call(d3.drag().on("start",(e,d)=>{if(!e.active)sim.alphaTarget(0.3).restart();d.fx=d.x;d.fy=d.y;})
    .on("drag",(e,d)=>{d.fx=e.x;d.fy=e.y;})
    .on("end",(e,d)=>{if(!e.active)sim.alphaTarget(0);d.fx=null;d.fy=null;}));
nodeGroup.append("title").text(d => d.id + " — module: " + d.module + " — risk: " + d.risk + " — " + d.status);
const label = viewport.append("g").selectAll("text").data(data.nodes).join("text")
  .text(d => d.id.split("/").pop()).attr("dy", d => -(Math.min(6 + Math.sqrt(d.size)/2, 24) + 8)).attr("text-anchor","middle");
sim.on("tick", () => {
  link.attr("d", d => {
    const dx = d.target.x - d.source.x, dy = d.target.y - d.source.y;
    const dr = Math.sqrt(dx*dx + dy*dy) * 1.4;
    return `M${d.source.x},${d.source.y} A${dr},${dr} 0 0,1 ${d.target.x},${d.target.y}`;
  });
  nodeGroup.attr("transform", d => `translate(${d.x},${d.y})`);
  label.attr("x",d=>d.x).attr("y",d=>d.y);
});
</script></body></html>"""

def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    root = os.path.abspath(sys.argv[1])
    out = sys.argv[2] if len(sys.argv) > 2 else "project_map.html"
    graph = build_graph(root)
    html = HTML_TEMPLATE.replace("__DATA__", json.dumps(graph))
    with open(out, "w", encoding="utf-8") as f:
        f.write(html)
    print(f"Wrote {out} — {len(graph['nodes'])} nodes, {len(graph['edges'])} edges")

if __name__ == "__main__":
    main()
