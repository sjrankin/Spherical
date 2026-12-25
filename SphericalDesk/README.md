# SphericalDesk
Stuart Rankin\
December 2026

## Summary
macOS app to display images on a 3D sphere. Intended to be used for displaying iOS [Spherical](https://github.com/sjrankin/Spherical) images. SphericalDesk has no code to take images and relies on 360° panoramas from Spherical.

Spherical and SphericalDesk share a great deal of common code in the Swift Package [SphericalCommon](https://github.com/sjrankin/SphericalCommon).

SphericalDesk can load non-360° images as well.

SphericalDesk does not have any image recording functionality - it is intended solely as a way to view 360° images. Additionally SphericalDesk will display 360° images from any source. SphericalDesk can also display non-360° images but the size of the image as projected onto the sphere will not necessarily be correct.

## Example
For the example videos below, this image was captured by the iOS Spherical app. (The sample image was converted from .png to .jpg due to the large size of the .png file.)

<img src="Images/SphericalSample.jpg" alt="Image used to test Spherical Desk." width="1024">

Video that shows SphericalDesk loading an image created by Spherical and displaying it on the outside of a sphere, as well as in the inside of a sphere.

https://github.com/user-attachments/assets/469711e7-e02b-482a-b84a-340b3b0d6725

The next video shows SphericalDesk loading a single, non-360° image and displaying it with the sphere.

https://github.com/user-attachments/assets/dcf44003-3bcf-4280-8e7e-9c39234acb6b


