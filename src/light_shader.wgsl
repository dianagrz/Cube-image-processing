// shader.wgsl
// The uniform struct and vertex pipeline are already wired up for you.
// model_id values:
//   0 = Flat implemented
//   1 = Gouraud TODO
//   2 = Phong TODO
//   3 = Blinn-Phong TODO
//
// Useful WGSL built-ins:
//   normalize(v) — returns unit vector
//   dot(a, b) — scalar dot product
//   reflect(I, N) — reflects incident vector I around normal N
//   max(a, b) — component-wise max
//   pow(base, exp) — power function
//   dpdx(v), dpdy(v) — screen-space partial derivatives (fragment stage only)
//   cross(a, b)— cross product

// ── Uniform block
struct Uniforms {
  mvp        : mat4x4<f32>,  // Model-View-Projection matrix
  model      : mat4x4<f32>,  // Model matrix (object -> world space)
  normalMat  : mat4x4<f32>,  // transpose(inverse(model)) — keeps normals correct under scale

  lightPos   : vec3<f32>,    // Light position in world space
  _p0        : f32,

  lightColor : vec3<f32>,    // RGB light colour
  _p1        : f32,

  ambient    : f32,          // Ka — ambient coefficient
  diffuse    : f32,          // Kd — diffuse coefficient
  specular   : f32,          // Ks — specular coefficient
  shininess  : f32,          // n  — specular exponent 

  camPos     : vec3<f32>,    // Camera position in world space
  model_id   : u32,          // Which lighting model to use (0–3)

  objectColor : vec3<f32>,   // Base colour of the object
  time        : f32,         // Elapsed seconds
};

@group(0) @binding(0) var<uniform> u : Uniforms;

//Data from geometry buffer
@group(1) @binding(0) var gbuf_pos      : texture_2d<f32>;
@group(1) @binding(1) var gbuf_normal   : texture_2d<f32>;
@group(1) @binding(2) var gbuf_albedo   : texture_2d<f32>;
@group(1) @binding(3) var gbuf_material : texture_2d<f32>;
@group(1) @binding(4) var gbuf_wireframe : texture_2d<f32>;

struct VSIn {
  @builtin(vertex_index) vi : u32,
};

struct VSOut {
  @builtin(position) clipPos : vec4<f32>,
};

struct FSOut {
  @location(0) color : vec4<f32>,
};

//Flat shading
// Flat shading uses ONE normal per triangle face instead of per-vertex normals.
// We derive it in the fragment shader using screen-space derivatives:
//   dpdx(p) = how much world-position changes horizontally across one pixel
//   dpdy(p) = how much world-position changes vertically
//   cross(dpdx, dpdy) gives the face normal pointing toward the camera.

fn flatShading(fragWorldPos: vec3<f32>) -> vec3<f32> {
  // Derive the face normal from position derivatives
  let dx    = dpdx(fragWorldPos);
  let dy    = dpdy(fragWorldPos);
  let faceN = normalize(cross(dx, dy));

  // ── Standard lighting terms
  let L = normalize(u.lightPos - fragWorldPos);  // direction TO the light
  let V = normalize(u.camPos   - fragWorldPos);  // direction TO the camera

  // Ambient: constant low-level light so dark side isn't pure black
  let ambientC = u.ambient * u.lightColor;

  // Diffuse: Lambertian — cos(angle between N and L), clamped to [0,1]
  let NdotL    = max(dot(faceN, L), 0.0);
  let diffuseC = u.diffuse * NdotL * u.lightColor;

  // Specular: Phong reflection — angle between reflected light and view direction
  var specularC = vec3<f32>(0.0);
  if NdotL > 0.0 {
    let R = reflect(-L, faceN);                              // perfect mirror direction
    let RdotV = max(dot(R, V), 0.0);
    specularC = u.specular * pow(RdotV, u.shininess) * u.lightColor;
  }

  return (ambientC + diffuseC + specularC) * u.objectColor;
}

// Phong shading 
// Called ONCE PER FRAGMENT in fs_main.
fn phongLighting(N: vec3<f32>, fragWorldPos: vec3<f32>) -> vec3<f32> {
  // N is the interpolated normal

  // Compute L and V from fragWorldPos
  let L = normalize(u.lightPos - fragWorldPos);  // direction TO the light
  let V = normalize(u.camPos   - fragWorldPos); 

  // Ambient
  let ambientC = u.ambient * u.lightColor;

  // Diffuse
  let NdotL    = max(dot(N, L), 0.0);
  let diffuseC = u.diffuse * NdotL * u.lightColor;

  // Specular Phong reflection
  var specularC = vec3<f32>(0.0);
  if NdotL > 0.0 {
    let R = reflect(-L, N); // perfect mirror direction
    let RdotV = max(dot(R, V), 0.0);
    specularC = u.specular * pow(RdotV, u.shininess) * u.lightColor;
  }

  return (ambientC + diffuseC + specularC) * u.objectColor;
}

// Blinn-Phong shading 
// Called ONCE PER FRAGMENT in fs_main.
fn blinnPhongLighting(N: vec3<f32>, fragWorldPos: vec3<f32>) -> vec3<f32> {
 //Compute the half-vector: H = normalize(L + V) — the bisector between light and view directions.
//Specular: pow(max(dot(N, H), 0), shininess) — replace reflect() with dot(N, H).
//Return (ambientC + diffuseC + specularC) * u.objectColor.
  // N is the interpolated normal

  // Compute L and V from fragWorldPos
  let L = normalize(u.lightPos - fragWorldPos);  // direction TO the light
  let V = normalize(u.camPos   - fragWorldPos); 

  // Ambient
  let ambientC = u.ambient * u.lightColor;

  // Diffuse
  let NdotL    = max(dot(N, L), 0.0);
  let diffuseC = u.diffuse * NdotL * u.lightColor;

  // Specular Phong reflection
  var specularC = vec3<f32>(0.0);
  if NdotL > 0.0 {
    let H = normalize(L + V); //the bisector between light and view directions.
    let NdotH = max(dot(N, H), 0.0);
    specularC = u.specular * pow(NdotH, u.shininess) * u.lightColor;
  }

  return (ambientC + diffuseC + specularC) * u.objectColor;
}
// ── Vertex shader
// Transforms geometry to clip space and prepares interpolated data for the fragment shader.
// Vertex processing was moved to geometry pass
/*
@vertex
fn vs_main(input: VSIn) -> VSOut {
  var out: VSOut;

  let worldPos4    = u.model    * vec4<f32>(input.position, 1.0);
  let worldNormal4 = u.normalMat * vec4<f32>(input.normal, 0.0);

  out.clipPos     = u.mvp * vec4<f32>(input.position, 1.0);
  out.worldPos    = worldPos4.xyz;
  out.worldNormal = normalize(worldNormal4.xyz);
  out.uv          = input.uv;

  // When model_id == 1u, compute lighting per vertex so the fragment shader can just read out.gouraudColor directly without any extra work.
  if u.model_id == 1u {
    out.gouraudColor = gouraudLighting(out.worldNormal, out.worldPos);
  } else {
    out.gouraudColor = vec3<f32>(0.0);
  }

  return out;
}
*/
@vertex
fn vs_main(input: VSIn) -> VSOut {
  var out: VSOut;
  
  // Two triangles forming a fullscreen quad, packed into 4 vertices
  var pos = array<vec2<f32>, 4>(
    vec2<f32>(-1.0, -1.0),
    vec2<f32>( 1.0, -1.0),
    vec2<f32>(-1.0,  1.0),
    vec2<f32>( 1.0,  1.0),
  );
  
  out.clipPos = vec4<f32>(pos[input.vi], 0.0, 1.0);
  return out;
}

// ── Fragment shader
// Dispatches to the correct lighting function based on model_id
// Do NOT need to modify the switch
@fragment
fn fs_main(input: VSOut) -> FSOut {
  var out: FSOut;
  
  let coord = vec2<i32>(i32(input.clipPos.x), i32(input.clipPos.y));

  let posData  = textureLoad(gbuf_pos,      coord, 0);
  let normData = textureLoad(gbuf_normal,   coord, 0);
  let albData  = textureLoad(gbuf_albedo,   coord, 0);
  let matData  = textureLoad(gbuf_material, coord, 0);
  let barData  = textureLoad(gbuf_wireframe, coord, 0);

  if posData.w == 0.0 { discard; }

  let fragWorldPos = posData.xyz;
  let N            = normalize(normData.xyz);
  let albedo       = albData.xyz;

  if u.model_id == 5u {
    let dist = min(min(barData.x, barData.y), barData.z);
    if dist < 0.01 {
      out.color = vec4<f32>(1.0, 1.0, 1.0, 1.0); // edge
    } else {
      discard; // transparent 
    }
    return out;
  }

  switch u.model_id {
    case 0u: { // Flat 
      out.color = vec4<f32>(flatShading(fragWorldPos), 1.0);
    }
    case 1u: { // Gouraud 
      out.color = vec4<f32>(albedo, 1.0);
    }
    case 2u: { // Phong 
      out.color = vec4<f32>(phongLighting(N, fragWorldPos), 1.0);
    }
    case 3u: { // Blinn-Phong
      out.color = vec4<f32>(blinnPhongLighting(N, fragWorldPos), 1.0);
    } 
    case 4u: {
      out.color = vec4<f32>(albedo, 1.0);
    }
    case 6u: {
      out.color = vec4<f32>(albedo, 1.0);
    }
    default: {
      out.color = vec4<f32>(1.0, 0.0, 1.0, 1.0); 
    }
  }

  return out;
}
