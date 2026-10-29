// Builds terrain tiles off the main thread: sampling a tile's few thousand vertices takes tens of
// milliseconds, which would hitch a frame.
import { sampleTile, type TileRequest } from './terrainsample';

self.onmessage = (e: MessageEvent<TileRequest & { id: number }>) => {
  const s = sampleTile(e.data);
  (self as unknown as Worker).postMessage({ id: e.data.id, ...s }, [s.heights.buffer, s.colors.buffer, s.weights.buffer, s.acid.buffer, s.normals.buffer]);
};
