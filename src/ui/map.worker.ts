// Draws zoomed-in map tiles off the main thread: a tile is tens of thousands of terrain samples.
import { biomeAt, terrainHeight } from '../sim/terrain';
import { mapPixels } from './mapsample';

interface MapJob {
  id: number;
  seed: number;
  x0: number;
  z0: number;
  span: number;
  px: number;
}

self.onmessage = (e: MessageEvent<MapJob>) => {
  const { id, seed, x0, z0, span, px } = e.data;
  const pixels = mapPixels((x, z) => terrainHeight(seed, x, z), (x, z) => biomeAt(seed, x, z), x0, z0, span, px);
  (self as unknown as Worker).postMessage({ id, pixels }, [pixels.buffer]);
};
