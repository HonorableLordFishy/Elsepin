# Website screenshot sources

The hero uses a prepared route and the route planner. The gallery enlarges saved places and the route planner inside their original cards. Screens come from real native iPhone UI journeys using sample places. Keep device, test and build provenance in this developer inventory.

| Website asset | Source capture | Contents |
| --- | --- | --- |
| `public/screenshots/route.webp` | `guided-13-prepared-route.png` | A route prepared on the map |
| `public/screenshots/planner.webp` | `guided-12-planner.png` | The route planner and its stops |
| `public/screenshots/library.webp` | `guided-10-library-saved.png` | Saved places in Library |

To reproduce, put those three original 1206 × 2622 PNG files together and run the following from the repository root. The renderer uses Node.js with Playwright, Chromium and ImageMagick. Set `NODE_PATH` to the directory containing Playwright if it is installed outside this project.

```sh
python3 scripts/compose_website_screenshots.py /path/to/guided-captures
python3 website/build.py
```

The renderer places each capture within a graphite device frame and exports a transparent 720 × 1420 WebP. It preserves native text, map attribution, and screen contents. Use `scripts/compose_store_screenshots.cjs` for the separate App Store set.

## Verified capture

[GitHub Actions run 48648656378](https://github.com/HonorableLordFishy/Elsepin/actions/runs/48648656378) used app source `bc48b74203b22d6fea3a59ea843851aeba96859f`. Original capture SHA-256 values follow.

- `guided-10-library-saved.png` · `66bcc80b0c1c1da9904abe5ed78cc1b3bcf40e7a1eafbb29cd07f2b93795ee43`
- `guided-12-planner.png` · `1315e04baa410bed7cb3e0f1a94e56f7541cc807d688861756bb1131e8e927c1`
- `guided-13-prepared-route.png` · `254d28fad57af01bdec9bd98d2302ba2fe0432fdfa69321c32ef83060c5d41e1`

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
