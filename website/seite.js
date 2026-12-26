// Die Zeichenfläche auf der Startseite. Formen und Maße wie in Sources/Kritzelglas/Drawing.swift.
const svg = document.getElementById('flaeche');
if (svg) {
  const layer = document.getElementById('zeichnung'), sheet = svg.parentElement, bar = document.querySelector('.bar');
  const state = { tool: 'pen', color: '#FF3B30', width: 6 };
  let draft = null, points = [], input = null;

  const make = (name, attributes) => {
    const e = document.createElementNS('http://www.w3.org/2000/svg', name);
    for (const [k, v] of Object.entries(attributes)) e.setAttribute(k, v);
    return e;
  };
  const at = event => {
    const p = new DOMPoint(event.clientX, event.clientY).matrixTransform(svg.getScreenCTM().inverse());
    return [p.x, p.y];
  };
  const path = (tool, width) => {
    const [x, y] = points[0], [u, v] = points.at(-1);
    if (tool === 'pen') return `M${points.map(p => p.join(' ')).join('L')}${points.length === 1 ? 'h.01' : ''}`;
    if (points.length === 1) return '';
    if (tool === 'line') return `M${x} ${y}L${u} ${v}`;
    if (tool === 'rect') return `M${x} ${y}H${u}V${v}H${x}Z`;
    if (tool === 'ellipse') {
      const a = Math.abs(u - x) / 2, b = Math.abs(v - y) / 2, m = (y + v) / 2;
      return `M${Math.min(x, u)} ${m}a${a} ${b} 0 1 0 ${2 * a} 0a${a} ${b} 0 1 0 ${-2 * a} 0Z`;
    }
    const angle = Math.atan2(v - y, u - x), length = Math.min(width * 3 + 8, Math.hypot(u - x, v - y));
    const back = (turn, d) => `${u - d * Math.cos(angle + turn)} ${v - d * Math.sin(angle + turn)}`;
    const head = `M${u} ${v}L${back(Math.PI / 7, length)}L${back(-Math.PI / 7, length)}Z`;
    return `M${x} ${y}L${back(0, length * .7)}${head}`;
  };

  const commitText = () => {
    if (!input) return;
    const field = input;
    input = null;
    if (field.value.trim()) {
      const text = make('text', { x: field.dataset.x, y: field.dataset.y, fill: state.color, 'font-size': state.width * 2 + 12, class: 'geschrieben' });
      text.textContent = field.value;
      layer.append(text);
    }
    field.remove();
  };
  const styleText = () => {
    if (!input) return;
    const scale = svg.getScreenCTM().a, size = state.width * 2 + 12;
    Object.assign(input.style, { color: state.color, fontSize: `${size * scale}px`, left: `${input.dataset.x * scale}px`, top: `${(input.dataset.y - size) * scale}px` });
  };
  const beginText = ([x, y]) => {
    input = document.createElement('input');
    input.setAttribute('aria-label', svg.dataset.text);
    Object.assign(input.dataset, { x, y: y + (state.width * 2 + 12) * .4 });
    input.onkeydown = e => {
      if (e.key === 'Enter') { commitText(); svg.focus(); }
      if (e.key === 'Escape') { input.value = ''; commitText(); svg.focus(); }
      e.stopPropagation();
    };
    input.onblur = e => { if (!bar.contains(e.relatedTarget)) commitText(); };
    sheet.append(input);
    styleText();
    input.focus();
  };

  svg.onpointerdown = event => {
    if (event.button) return;
    event.preventDefault();
    commitText();
    if (state.tool === 'text') return beginText(at(event));
    svg.focus({ preventScroll: true });
    svg.setPointerCapture(event.pointerId);
    points = [at(event)];
    draft = make('path', { fill: 'none', stroke: state.color, 'stroke-width': state.width, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', d: path(state.tool, state.width) });
    if (state.tool === 'arrow') { draft.setAttribute('fill', state.color); draft.setAttribute('stroke-linejoin', 'miter'); }
    layer.append(draft);
  };
  svg.onpointermove = event => {
    if (!draft) return;
    if (state.tool === 'pen') points.push(at(event)); else points[1] = at(event);
    draft.setAttribute('d', path(state.tool, state.width));
  };
  svg.onpointerup = svg.onpointercancel = () => {
    if (draft && !draft.getAttribute('d')) draft.remove();
    draft = null;
  };

  const choose = (kind, value) => {
    state[kind] = value;
    for (const b of bar.querySelectorAll(`[data-${kind}]`)) b.setAttribute('aria-pressed', b.dataset[kind] === String(value));
    styleText();
  };
  bar.onclick = event => {
    const button = event.target.closest('button');
    if (!button) return;
    const [kind, value] = Object.entries(button.dataset)[0];
    if (kind === 'tool') commitText();
    choose(kind, kind === 'width' ? Number(value) : value);
    if (input) input.focus();
  };
  const undo = () => { layer.lastElementChild?.remove(); };
  svg.onkeydown = event => {
    if ((event.metaKey || event.ctrlKey) && event.key === 'z') { event.preventDefault(); return undo(); }
    if (event.metaKey || event.ctrlKey || event.altKey) return;
    const button = bar.querySelector(`[data-key="${CSS.escape(event.key.toLowerCase())}"]`);
    if (button) choose('tool', button.dataset.tool);
  };
  document.getElementById('zurueck').onclick = undo;
}
