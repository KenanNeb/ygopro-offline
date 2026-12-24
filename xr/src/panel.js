// Where the words of the headset's floating panel go: the line about the prompt and the buttons under it.
// Short words keep the usual three buttons in a row; long ones (an effect's whole text) are wrapped, then
// get wider buttons, then smaller letters, until everything is on the panel.

const MARGIN = 28, GAP_X = 16, GAP_Y = 14, TITLE_TOP = 66, BUTTONS_TOP = 116, BUTTON_H = 70, BOTTOM = 14, PAD = 8;
const STEP = 1.2; // from one line of text to the next, times the letter size

// Splits a text into lines no wider than width; measure(text, size) gives the width of a text.
export function wrapLines(text, width, size, measure) {
  const lines = [];
  for (const part of String(text ?? '').split(/\r?\n/)) {
    let line = '';
    for (const word of part.split(' ')) {
      const longer = line ? `${line} ${word}` : word;
      if (line && measure(longer, size) > width) { lines.push(line); line = word; } else line = longer;
    }
    lines.push(line);
  }
  return lines;
}

function cut(line, width, size, measure) {
  if (measure(line, size) <= width) return line;
  let t = line;
  while (t.length > 1 && measure(`${t}…`, size) > width) t = t.slice(0, -1);
  return `${t}…`;
}

function place({ title, labels, width, height, measure }, cols, titleSize, labelSize) {
  const inner = width - MARGIN * 2;
  const titleLines = wrapLines(title, inner, titleSize, measure);
  let y = Math.max(BUTTONS_TOP, TITLE_TOP + titleLines.length * titleSize * STEP + 12);
  const w = (inner - GAP_X * (cols - 1)) / cols;
  const buttons = [];
  let fits = titleLines.every(l => measure(l, titleSize) <= inner);
  for (let row = 0; row < labels.length; row += cols) {
    const part = labels.slice(row, row + cols).map(label => {
      const size = Math.min(labelSize, label.length > 18 ? 20 : 28);
      return { size, lines: wrapLines(label, w - PAD * 2, size, measure) };
    });
    const h = Math.max(BUTTON_H, ...part.map(b => b.lines.length * b.size * STEP + PAD * 2));
    part.forEach((b, i) => {
      if (b.lines.some(l => measure(l, b.size) > w - PAD * 2)) fits = false;
      buttons.push({ ...b, x: MARGIN + i * (w + GAP_X), y, w, h });
    });
    y += h + GAP_Y;
  }
  return { title: { lines: titleLines, size: titleSize, x: MARGIN, y: TITLE_TOP }, buttons, fits: fits && y - GAP_Y <= height - BOTTOM };
}

// panel: { title, labels, width, height, measure }
export function layoutPanel(panel) {
  const few = panel.labels.length <= 6;
  for (const titleSize of [26, 22, 18, 15]) {
    for (const [cols, labelSize] of [[3, 28], ...(few ? [[2, 28], [1, 28]] : []), [3, 16], ...(few ? [[1, 16], [1, 13]] : [])]) {
      const out = place(panel, cols, titleSize, labelSize);
      if (out.fits) return out;
    }
  }
  // too much for any of these (many long names): one line each, cut with an ellipsis
  const { width, measure } = panel;
  const short = place({ ...panel, title: '', labels: panel.labels.map(() => '') }, 3, 26, 20);
  const line = (text, w, size) => [cut(String(text ?? '').replace(/\s+/g, ' '), w, size, measure)];
  short.title.lines = line(panel.title, width - MARGIN * 2, 26);
  short.buttons.forEach((b, i) => { b.size = 20; b.lines = line(panel.labels[i], b.w - PAD * 2, 20); });
  return short;
}
