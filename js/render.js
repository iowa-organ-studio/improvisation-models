let lastGoodPageWidth = null;

export async function createToolkit(timeout = 20000) {
  const start = performance.now();
  let lastErr;
  while (performance.now() - start < timeout) {
    try {
      if (typeof window.verovio?.toolkit === 'function') {
        const tk = new window.verovio.toolkit();
        tk.getVersion();          // throws if the module isn't really ready
        return tk;
      }
    } catch (err) {
      lastErr = err;
    }
    await new Promise(r => setTimeout(r, 50));
  }
  throw lastErr || new Error('Timed out waiting for Verovio');
}

async function waitForVerovio(timeout = 10000) {

  return new Promise((resolve, reject) => {

    const start = performance.now();

    function poll() {

      if (window.verovio && window.verovio.toolkit) {
        resolve();
        return;
      }

      if (performance.now() - start > timeout) {
        reject(new Error("Verovio failed to load"));
        return;
      }

      setTimeout(poll, 40);
    }

    poll();
  });
}

function svgIntrinsicWidthPx(targetElement) {

  const svg = targetElement.querySelector('svg');

  if (!svg) return 0;

  const widthAttr =
    parseFloat(svg.getAttribute('width') || '0');

  if (widthAttr > 0) return widthAttr;

  try {
    return svg.getBBox().width || 0;
  }
  catch {
    return 0;
  }
}

function viewerAvailableWidth(targetElement) {

  const rect =
    targetElement.getBoundingClientRect();

  const width = Math.max(
    340,
    Math.floor(rect.width || 0)
  );

  console.log('available width:', width, rect);

  return Math.max(
    340,
    Math.floor(rect.width || 0)
  );


}

async function renderWithPageWidth(
  toolkit,
  krnText,
  targetElement,
  options,
  pageWidth,
  transposeValue = ''
) {
console.log('rendering with pageWidth:', pageWidth);
  toolkit.setOptions({

    scale: options.scale,

    pageWidth: Math.round(pageWidth * (100 / options.scale)),

    transpose: transposeValue,

    adjustPageHeight: true,

    spacingLinear: options.spacing,

    spacingNonLinear: 0.46,

    pageMarginTop: 10,
    pageMarginBottom: 10,
    pageMarginLeft: 65,
    pageMarginRight: 12,

    noJustification: false,
    justifyVertically: false,

    breaks: "auto"
  });

  toolkit.loadData(krnText);

  const svg =
    toolkit.renderToSVG(1, {});

  targetElement.innerHTML = svg;

  // Highlight the cantus firmus staff in each measure, behind the notation.
  if (options.highlightCantus) {
    const voiceCount = Number(krnText.match(/^!!!\s*Voices:\s*([45])\s*$/m)?.[1]);
    const cantusSpine = voiceCount === 5 ? 3 : voiceCount === 4 ? 2 : 0;
    for (const measure of targetElement.querySelectorAll('g.measure')) {
      const staves = Array.from(measure.querySelectorAll('g.staff'));
      // Humdrum spines run bottom-to-top; SVG staves run top-to-bottom.
      const staff = cantusSpine && staves.length === voiceCount
        ? staves[voiceCount - cantusSpine] : null;
      if (!staff) continue;
      const lines = Array.from(staff.children).filter(el => el.localName === 'path');
      if (!lines.length) continue;
      const bounds = lines.map(line => line.getBBox());
      const x = Math.min(...bounds.map(b => b.x));
      const y = Math.min(...bounds.map(b => b.y));
      const right = Math.max(...bounds.map(b => b.x + b.width));
      const bottom = Math.max(...bounds.map(b => b.y + b.height));
      if (right <= x || bottom <= y) continue;
      const rect = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
      rect.setAttribute('x', x);
      rect.setAttribute('y', y - (bottom - y) / 8);
      rect.setAttribute('width', right - x);
      rect.setAttribute('height', (bottom - y) * 1.25);
      rect.setAttribute('fill', '#f8edc7');
      rect.setAttribute('pointer-events', 'none');
      staff.insertBefore(rect, staff.firstChild);
    }
  }
}

export async function renderKrn(
  toolkit,
  krnText,
  targetElement,
  options,
  transposeValue = ''
) {
  const rect = targetElement.getBoundingClientRect();

  // Use the actual available container width.
  const availableWidth = Math.max(
    100,
    Math.floor(rect.width)
  );

  console.log('Verovio rendering at width:', availableWidth);

  await renderWithPageWidth(
    toolkit,
    krnText,
    targetElement,
    options,
    availableWidth,
    transposeValue
  );
}

