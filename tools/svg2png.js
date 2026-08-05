// Converts assets/svg/*.svg -> assets/png/*.png
// Usage: node tools/svg2png.js
const sharp = require('sharp');
const fs = require('fs');
const path = require('path');

const svgDir = path.join(__dirname, '..', 'assets', 'svg');
const pngDir = path.join(__dirname, '..', 'assets', 'png');

fs.mkdirSync(pngDir, { recursive: true });

const files = fs.readdirSync(svgDir).filter(f => f.endsWith('.svg'));

(async () => {
  for (const f of files) {
    const name = path.basename(f, '.svg');
    const out = path.join(pngDir, name + '.png');
    try {
      await sharp(path.join(svgDir, f))
        .png({ compressionLevel: 9, palette: true, quality: 100 })
        .toFile(out);
      const size = fs.statSync(out).size;
      console.log(`OK  ${name}.png (${size} bytes)`);
    } catch (e) {
      console.error(`ERR ${name}: ${e.message}`);
      process.exitCode = 1;
    }
  }
})();
