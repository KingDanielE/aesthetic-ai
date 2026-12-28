# Capture Specification

## Subject preparation

- Neutral expression
- Eyes open
- Glasses removed
- Hair clear of cheeks and jawline
- Soft, even frontal light
- Plain background when possible

## Motion

The patient holds the iPhone at eye level with the front camera facing them. Their head remains still while the phone moves slowly in a horizontal arc from one profile, through frontal, to the other profile.

## Completion

A session completes only when every target angle has an accepted image. The interface shows completed, current, and missing bins continuously. Duplicate or low-quality angles do not advance progress.

## Output

- Anonymous session ID
- Nineteen ordered JPEG images
- Per-image quality and pose metadata
- Per-image ARKit face geometry and camera calibration metadata
- Optional STL scan generated on device from TrueDepth frames

## Initial acceptance checks

- The face remains inside the guide throughout capture.
- The phone stays near eye level and within the target distance.
- Every angle bin is visibly accounted for.
- The gallery orders images consistently from left profile to right profile.
- Deleting a session removes all associated images and metadata.
- No capture data appears in Photos, iCloud, analytics, or logs.
