// The printed map's pixels for a square of ground: posterised height bands with inked contours, coloured by
// biome, acid in its own ink. Pure apart from the colour table; used by the map worker for zoomed-in tiles
// and once, coarse, for the whole world.
import { rgb, P } from '../game/palette';
import { ACID_LEVEL, type Biome } from '../sim/terrain';

const BIOME_RGB: Record<Biome, [number, number, number]> = {
  plains: rgb(P.sage), forest: rgb(P.violet), marsh: rgb(P.teal), frost: rgb(P.ice), wastes: rgb(P.ochre), edge: rgb(P.plum),
};
/** Height bands of the printed map, in metres. */
const MAP_BAND = 6;

/** RGBA for a `px`×`px` image of the square from (x0, z0), `span` metres wide. */
export function mapPixels(
  height: (x: number, z: number) => number,
  biome: (x: number, z: number) => Biome,
  x0: number,
  z0: number,
  span: number,
  px: number,
): Uint8ClampedArray<ArrayBuffer> {
  const out = new Uint8ClampedArray(px * px * 4);
  const scale = span / px;
  for (let j = 0; j < px; j++) {
    for (let i = 0; i < px; i++) {
      const x = x0 + (i + 0.5) * scale;
      const z = z0 + (j + 0.5) * scale;
      const h = height(x, z);
      // Every band edge is inked as a contour line; contours read every few metres however far you zoom.
      const band = Math.floor(h / MAP_BAND);
      const reach = Math.max(scale, 1.5);
      const contour = Math.floor(height(x + reach, z) / MAP_BAND) !== band || Math.floor(height(x, z + reach) / MAP_BAND) !== band;
      const shade = contour ? 0.45 : 0.7 + Math.max(-0.2, Math.min(0.3, band * 0.06));
      const b0 = biome(x, z);
      const [r, g, b] = b0 === 'marsh' && h < ACID_LEVEL ? rgb(P.acid) : BIOME_RGB[b0];
      out.set([r * shade, g * shade, b * shade, 255], (j * px + i) * 4);
    }
  }
  return out;
}
