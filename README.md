# Spherical

An iPhone app that guides you through photographing everything around you,
stitches the photos into a 360° × 180° equirectangular panorama
(8192 × 4096), and saves it to your photo library.

(A full sphere spans 360° around and 180° from straight down to straight up,
which is why the image is twice as wide as it is tall.)

## Using it

1. Face what you want in the center of the panorama and tap **Start**.
   Then tap the dot you want to begin with, or **Begin at Yellow Dot**. You
   can tap another dot at any time to do it next.
2. Point at each yellow dot and hold still; the photo is taken automatically.
3. Turn the phone around its own position rather than around your body.
   This matters most when things are close to you.
4. Tap **Stitch**, then **Save to Photos**. If any area is missing, a second
   copy ending in `_cropped` is saved, trimmed to the part the photos covered.
5. Tap **View on Sphere** to see it wrapped on a globe. Switch between
   **Outside** and **Inside** (the view from the center), drag to look around
   flick to keep it gliding,
   and pinch to zoom. A wireframe shows wherever nothing covers the sphere.

**View an Image** on the camera screen puts any picture from Photos or Files
on the sphere. An equirectangular one (twice as wide as tall, or tagged as
such) wraps the whole sphere. Any other covers 45° along its longer side, which looks about half as wide as
the sphere.

You don't have to cover the whole sphere. Directions you skip are left
transparent (alpha 0).

Panoramas are saved as PNG files named for the time you save them, such as
`Spherical_2026-12-24_14.05.09.png`.

## Saved shoots

Every shoot's photos and camera poses are kept in the Files app, under
**On My iPhone → Spherical → Shoots**. Delete them there when you no longer
need them.

To stitch one again on a Mac, copy its folder over (AirDrop works), then run
this with your folder and Simulator:

```bash
TEST_RUNNER_SHOOT_DIR="$HOME/Downloads/2026-12-24 09.30.00" xcodebuild test \
  -project Spherical.xcodeproj -scheme Spherical \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -only-testing:SphericalTests/RestitchTests
```

The result is written into that folder as `restitched.png`.

## How it works

- ARKit supplies each photo's orientation and lens measurements.
- `RotationRefiner` corrects small tracking errors by matching overlaps.
- `ExposureCompensator` evens out brightness between photos, and darkening
  toward their corners, by comparing overlaps.
- `SeamFinder` runs the joins between photos where they agree, so that a
  nearby object comes whole from one photo.
- `PanoramaStitcher` projects the photos onto the sphere with Metal.
- The saved file carries Photo Sphere (GPano) metadata for 360° viewers. The
  Photos app shows it as a flat image.

## Requirements

iOS 27 or later on a physical iPhone. The Simulator has no AR tracking, so it
can only run the unit tests.

## Shared code

The sphere view and image loading come from the `SphericalCommon` package,
which must sit beside this folder.
