# WebGPU Deferred Shading Lab

An interactive, browser-based 3D model viewer built from scratch with **WebGPU**, **WGSL** and **TypeScript**: no rendering engine, no math library. Load any `.obj` model, orbit around it with an arcball camera, and compare classic lighting models side by side through a **deferred shading** pipeline with a hand-built G-buffer.

**[▶ Live demo](https://dianagrz.github.io/Cube-image-processing/)** · requires a WebGPU-capable browser (recent Chrome, Edge, or Safari 18+).

<!-- Add a screenshot or GIF here, e.g.:
![Blinn-Phong shading on a sphere](docs/screenshot.png)
-->

---

## Highlights

- **Deferred rendering pipeline.** A geometry pass writes surface data into five render targets (the G-buffer); a second, full-screen lighting pass reads them back per pixel and computes the final color.
- **Seven visualization modes.** Flat, Gouraud, Phong and Blinn-Phong shading, plus a normal-buffer view, a barycentric wireframe and texture mapping, all switchable at runtime.
- **Custom OBJ loader.** Parses arbitrary `.obj` files uploaded from disk, triangulates n-gon faces, and computes face and per-vertex normals itself instead of trusting the file.
- **Arcball camera with automatic framing.** Mouse-driven rotation on a virtual trackball; the camera recenters and zooms to fit every model using its bounding sphere.
- **Procedural spherical UV mapping**, so textures can be applied to models that ship without UV coordinates.
- **Everything hand-written:** vector and 4×4 matrix math (perspective, look-at, axis-angle rotation, normal matrix), buffer layouts and uniform packing.

---

## Rendering pipeline

```mermaid
flowchart LR
    A[".obj file"] --> B["OBJ parser<br/>triangulation + normals"]
    B --> C["Vertex buffer<br/>pos · normal · uv · barycentric"]
    C --> D["Geometry pass<br/>(geometry_buffer.wgsl)"]
    D --> G1["World position<br/>rgba32float"]
    D --> G2["Normal<br/>rgba16float"]
    D --> G3["Albedo<br/>rgba8unorm"]
    D --> G4["Material Ka Kd Ks n<br/>rgba8unorm"]
    D --> G5["Barycentrics<br/>rgba16float"]
    G1 & G2 & G3 & G4 & G5 --> E["Lighting pass<br/>full-screen quad<br/>(light_shader.wgsl)"]
    E --> F["Canvas"]
```

**Geometry pass.** Each vertex carries 11 floats (position, normal, UV, barycentric coordinate). The vertex shader transforms positions with the MVP matrix and normals with the normal matrix (inverse-transpose of the model matrix); the fragment shader does no lighting and only writes surface attributes to the G-buffer.

**Lighting pass.** A four-vertex triangle strip covers the screen. For every pixel, the fragment shader fetches the G-buffer texels with `textureLoad`, discards empty pixels, and dispatches to the selected lighting model. Lighting cost therefore depends on screen resolution, not on scene complexity.

The G-buffer textures are recreated whenever the window is resized, and the device is requested with a raised `maxColorAttachmentBytesPerSample` limit to fit five color attachments.

---

## Visualization modes

| Mode | How it works |
|---|---|
| **Flat** | The face normal is reconstructed in the fragment shader from screen-space derivatives of world position, `normalize(cross(dpdx(p), dpdy(p)))`, giving one color per triangle. |
| **Gouraud** | Ambient + diffuse + specular evaluated in the geometry pass and stored in the albedo target, then output directly by the lighting pass. |
| **Phong** | Full lighting per pixel with interpolated normals; specular term from the reflection vector, `dot(reflect(-L, N), V)ⁿ`. |
| **Blinn-Phong** | Same as Phong, but the specular term uses the half-vector `H = normalize(L + V)`, giving `dot(N, H)ⁿ`. |
| **Normals** | Visualizes the normal buffer by mapping each component from [-1, 1] to RGB [0, 1]. |
| **Wireframe** | Each triangle's vertices receive the barycentric coordinates (1,0,0), (0,1,0), (0,0,1); a pixel is drawn as an edge when its smallest interpolated coordinate falls below a threshold, with no extra geometry or line primitives. |
| **Texture** | Samples an image texture with linear filtering and repeat addressing. |

All lighting models share the same equation and differ only in where it runs and which normal it uses:

```
ambient  = Ka · lightColor
diffuse  = Kd · max(N·L, 0) · lightColor
specular = Ks · (specular term)ⁿ · lightColor
color    = (ambient + diffuse + specular) · objectColor
```

---

## Geometry processing

**Normal computation.** The parser ignores `vn` lines and derives normals from the geometry: each triangle's face normal comes from the cross product of two edges, and every vertex normal is the normalized sum of the face normals of the triangles that share it.

**Triangulation.** Polygonal faces (quads, n-gons) are split into triangles with a fan from the first vertex, so models exported from most 3D tools load without preprocessing.

**Bounding sphere.** The center is the midpoint of the axis-aligned bounding box and the radius is the distance to the farthest vertex. It is used both to frame the camera and as the origin for spherical UV mapping.

**Spherical UV parametrization.** For models other than the built-in cube, UVs are generated from the direction of each vertex relative to the bounding-sphere center:

```
u = 0.5 + atan2(z, x) / 2π
v = 0.5 − asin(y) / π
```

**Robust texture loading.** If the texture image fails to load, the renderer generates a procedural checkerboard texture on the GPU instead of crashing.

---

## Controls

| Input | Action |
|---|---|
| Click + drag | Rotate the model (arcball) |
| Shading buttons | Switch between the seven visualization modes |
| Geometry buttons | Switch between the built-in cube and sphere |
| File picker | Upload your own `.obj` model |
| Material sliders | Ambient (Ka), diffuse (Kd), specular (Ks), shininess (n) |
| Light sliders | Light position (X, Y, Z), with optional auto-rotation |
| Color pickers | Object color and light color |

---

## Getting started

```bash
git clone https://github.com/dianagrz/Cube-image-processing.git
cd Cube-image-processing
npm install
npm run dev
```

Open the URL printed in the terminal (usually `http://localhost:5173`) in a browser with WebGPU enabled.

To build and publish to GitHub Pages:

```bash
npm run build
npm run deploy   # pushes dist/ to the gh-pages branch
```

---

## Project structure

```
src/
├── main.ts                 WebGPU setup, G-buffer, pipelines, vertex buffers, render loop
├── geometry_buffer.wgsl    Geometry pass: transforms and writes surface data to the G-buffer
├── light_shader.wgsl       Lighting pass: full-screen quad, lighting models, wireframe
├── object.ts               OBJ parser, triangulation, face and vertex normals
├── camera.ts               Arcball camera and bounding-sphere computation
├── math.ts                 Vec3 and column-major Mat4 utilities
├── gui.ts                  Control panel and shared UI state
├── style.css               UI styling
└── assets/                 Built-in cube.obj and sphere.obj
public/textures/            Sample textures
```

---

## Tech stack

**WebGPU** · **WGSL** · **TypeScript** · **Vite** · deployed with **GitHub Pages**

---

## What I learned

- Structuring a multi-pass renderer: choosing G-buffer formats, packing material data, and managing GPU resource lifetimes across resizes.
- The practical differences between per-vertex and per-pixel lighting, and between reflection-based and half-vector specular highlights.
- Matching byte-exact uniform layouts between TypeScript and WGSL, including alignment padding.
- Deriving geometric data (normals, bounding volumes, UVs) instead of relying on what the asset provides.
