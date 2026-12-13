.pragma library

// Monitor layout maths for Settings > Monitors (pure functions, tested with node in tests/test_monitor_snap.py).
// A rect is {name, x, y, w, h} in logical pixels (the size already divided by the scale and rotated).

function overlap(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Position along a shared edge: free, but the two monitors must still touch (at least 1 px), and it sticks to
// the aligned positions (same start, same end, centered) when it is within `threshold` of them.
function along(p, size, oPos, oSize, threshold) {
    const lo = oPos - size + 1;
    const hi = oPos + oSize - 1;
    let v = Math.max(lo, Math.min(hi, p));
    const aligned = [oPos, oPos + oSize - size, oPos + (oSize - size) / 2];
    for (let i = 0; i < aligned.length; i++) {
        if (Math.abs(v - aligned[i]) <= threshold) {
            v = aligned[i];
            break;
        }
    }
    return Math.round(v);
}

// Where does monitor `name` end up when it is dropped with its top-left corner at (px, py)? It is glued to the
// side of the nearest other monitor (like Windows): never overlapping, never floating apart.
function snap(rects, name, px, py, threshold) {
    let me = null;
    const others = [];
    for (let i = 0; i < rects.length; i++) {
        if (rects[i].name === name)
            me = rects[i];
        else
            others.push(rects[i]);
    }
    if (!me)
        return { x: Math.round(px), y: Math.round(py) };
    if (others.length === 0)
        return { x: me.x, y: me.y };
    let best = null;
    let bestD = Infinity;
    for (let i = 0; i < others.length; i++) {
        const o = others[i];
        const cands = [
            { x: o.x + o.w, y: along(py, me.h, o.y, o.h, threshold) },
            { x: o.x - me.w, y: along(py, me.h, o.y, o.h, threshold) },
            { x: along(px, me.w, o.x, o.w, threshold), y: o.y - me.h },
            { x: along(px, me.w, o.x, o.w, threshold), y: o.y + o.h }
        ];
        for (let c = 0; c < cands.length; c++) {
            const r = { x: cands[c].x, y: cands[c].y, w: me.w, h: me.h };
            let clash = false;
            for (let j = 0; j < others.length; j++) {
                if (overlap(r, others[j])) {
                    clash = true;
                    break;
                }
            }
            if (clash)
                continue;
            const d = (r.x - px) * (r.x - px) + (r.y - py) * (r.y - py);
            if (d < bestD) {
                bestD = d;
                best = cands[c];
            }
        }
    }
    return best ? { x: best.x, y: best.y } : { x: me.x, y: me.y };
}

// Same layout with the top-left corner moved to 0,0 (positions stay small and positive).
function normalize(rects) {
    let mx = Infinity;
    let my = Infinity;
    for (let i = 0; i < rects.length; i++) {
        mx = Math.min(mx, rects[i].x);
        my = Math.min(my, rects[i].y);
    }
    const out = [];
    for (let i = 0; i < rects.length; i++)
        out.push({ name: rects[i].name, x: rects[i].x - mx, y: rects[i].y - my, w: rects[i].w, h: rects[i].h });
    return out;
}

// Logical size of an output: pixels / scale, swapped when it is rotated by 90 or 270 degrees (transform 1, 3, 5, 7).
function logicalSize(width, height, scale, transform) {
    let w = Math.round(width / (scale || 1));
    let h = Math.round(height / (scale || 1));
    if (transform % 2 === 1) {
        const t = w;
        w = h;
        h = t;
    }
    return { w: w, h: h };
}

// A mode list ("2560x1440@144", ...) as {resolutions: [...], rates: {"2560x1440": [144, 60]}}, biggest first.
function modeTable(modes) {
    const rates = {};
    const res = [];
    for (let i = 0; i < modes.length; i++) {
        const m = /^(\d+x\d+)@([\d.]+)/.exec(modes[i]);
        if (!m)
            continue;
        if (!rates[m[1]]) {
            rates[m[1]] = [];
            res.push(m[1]);
        }
        const r = Math.round(parseFloat(m[2]));
        if (rates[m[1]].indexOf(r) < 0)
            rates[m[1]].push(r);
    }
    res.sort(function (a, b) {
        const pa = a.split("x");
        const pb = b.split("x");
        return pb[0] * pb[1] - pa[0] * pa[1];
    });
    for (const k in rates)
        rates[k].sort(function (a, b) { return b - a; });
    return { resolutions: res, rates: rates };
}
