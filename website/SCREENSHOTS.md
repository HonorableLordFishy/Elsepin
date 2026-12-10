# Website screenshot sources

The hero shows a prepared route and the route planner. The gallery shows the map, route planner, active trip, and Library. Each screenshot opens within its card. The images come from native iPhone UI journeys using sample places. Keep device, test and build provenance in this developer inventory.

| Website asset | Source capture | Contents |
| --- | --- | --- |
| `public/screenshots/route.webp` | `guided-13-prepared-route.png` | A route prepared on the map |
| `public/screenshots/planner.webp` | `guided-12-planner.png` | The route planner and its stops |
| `public/screenshots/active-route.webp` | `guided-11-active-route.png` | An active trip with turn instructions and playback controls |
| `public/screenshots/library.webp` | `guided-10-library-saved.png` | Saved places in Library |

To reproduce, put the four original 1206 × 2622 PNG files together and run the following from the repository root. The renderer uses Node.js with Playwright, Chromium and ImageMagick. Set `NODE_PATH` to the directory containing Playwright if it is installed outside this project.

```sh
python3 scripts/compose_website_screenshots.py /path/to/guided-captures
python3 website/build.py
```

The renderer places each capture within a graphite device frame and exports a transparent 720 × 1420 WebP. It preserves native text, map attribution, and screen contents. Use `scripts/compose_store_screenshots.cjs` for the separate App Store set.

## Verified capture

[GitHub Actions run 48661815160](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48661815160) captured build 115 on iOS 26.5. The Library capture includes the corrected category dividers. Original capture SHA-256 values follow.

- `guided-10-library-saved.png` · `629f7d84121a5fd510c7d1cd81e2ecf9632ad8531f93575fc573f1190d8768fd`
- `guided-11-active-route.png` · `a6fb7e7ff0a74eba58267f75226cad6d90626e83f7701681c41d1780274616e3`
- `guided-12-planner.png` · `2c1998992718b42166776450360c05468c5203f0645cd6acb35d799de2342e65`
- `guided-13-prepared-route.png` · `c90de896466176713ad31339941cf0adf1710d22c4382f8426d3e2327b8bd703`

## App Store and GitHub exports

The standalone PNGs in `screenshots/` are 1320 × 2868 and share one continuous ribbon. Use `screenshots/github-screenshot-strip.jpg` for the three-panel GitHub preview.

Run the `guided-welcome` focus of Validate Elsepin and download the `Elsepin-product-screenshots` artifact. The dedicated capture mode uses sample data and hides diagnostic chrome at capture time. Keep test/build provenance in the run record. Map attribution stays in the native screenshots.

Render from the three clean captures with a Node environment containing Playwright and Sharp.

```sh
node scripts/compose_store_screenshots.cjs \
  --route app-screens/guided-13-prepared-route.png \
  --planner app-screens/guided-12-planner.png \
  --library app-screens/guided-10-library-saved.png \
  --output screenshots
```

The three headlines describe actions visible in the app. The artwork omits prices, ratings, awards, and build labels. Apple accepts the portrait export size for 6.9-inch displays. [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/)
