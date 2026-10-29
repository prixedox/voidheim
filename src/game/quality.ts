// What each graphics preset turns on. Low is for integrated GPUs (it has to hold 60 fps on an Intel UHD 620),
// High is the full look. Low and Medium hold their frame rate by lowering the render scale when they must.
import type { Quality } from '../sim/settings';

export interface QualityPreset {
  /** Render scale bounds, in device pixels per CSS pixel (capped by the screen's own). */
  maxPixelRatio: number;
  minPixelRatio: number;
  /** Frame rate the render scale is lowered to hold; null keeps it at the maximum. */
  targetFps: number | null;
  /** Height fog, sun scatter and light shafts as a post pass; without it the scene's own linear fog stands in. */
  air: boolean;
  bloom: boolean;
  /** Sun shadow map size in texels; null for no sun shadows. */
  shadowMap: number | null;
  /** Terrain texture tiles per layer: 2 hides repetition, 1 reads half the textures. */
  terrainTiles: 1 | 2;
  /** Lit surface detail on the ground (its normal maps). */
  terrainNormals: boolean;
  /** Trees, rocks and set pieces further than this aren't drawn (metres). */
  viewDistance: number;
  /** Share of the full ground cover and of the air's motes. */
  grass: number;
  motes: number;
}

export const QUALITY: Record<Quality, QualityPreset> = {
  low: { maxPixelRatio: 1, minPixelRatio: 0.5, targetFps: 60, air: false, bloom: false, shadowMap: null, terrainTiles: 1, terrainNormals: false, viewDistance: 200, grass: 0.4, motes: 0.3 },
  medium: { maxPixelRatio: 1, minPixelRatio: 0.6, targetFps: 45, air: true, bloom: false, shadowMap: 1024, terrainTiles: 2, terrainNormals: true, viewDistance: 260, grass: 0.7, motes: 0.6 },
  high: { maxPixelRatio: 2, minPixelRatio: 2, targetFps: null, air: true, bloom: true, shadowMap: 2048, terrainTiles: 2, terrainNormals: true, viewDistance: 320, grass: 1, motes: 1 },
};
