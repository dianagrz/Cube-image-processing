struct Uniforms {
  mvp        : mat4x4<f32>,
  model      : mat4x4<f32>,
  normalMat  : mat4x4<f32>,

  lightPos   : vec3<f32>,
  _p0        : f32,

  lightColor : vec3<f32>,
  _p1        : f32,

  ambient    : f32,
  diffuse    : f32,
  specular   : f32,
  shininess  : f32,

  camPos     : vec3<f32>,
  model_id   : u32,

  objectColor : vec3<f32>,
  time        : f32,
};

@group(0) @binding(0) var<uniform> u : Uniforms;
@group(0) @binding(1) var texture_sampler      : sampler;
@group(0) @binding(2) var gbuf_albedo   : texture_2d<f32>;


struct VSIn {
  @location(0) position : vec3<f32>,
  @location(1) normal   : vec3<f32>,
  @location(2) uv       : vec2<f32>,
  @location(3) barycentric : vec3<f32>,
};

struct VSOut {
  @builtin(position) clipPos : vec4<f32>,
  @location(0) worldPos      : vec3<f32>,
  @location(1) worldNormal   : vec3<f32>,
  @location(2) uv            : vec2<f32>,
  @location(3) barycentric   : vec3<f32>,
};

// G-Buffer output — one slot per render target.
// The CPU must create 4 separate TextureView attachments for these.
struct GBufferOut {
  @location(0) worldPos  : vec4<f32>,  
  @location(1) normal    : vec4<f32>,  
  @location(2) albedo    : vec4<f32>,  // xyz = object color,   w = 1
  @location(3) material  : vec4<f32>,  // x=ambient, y=diffuse, z=specular, w=shininess
  @location(4) barycentric : vec4<f32>, // for wireframe rendering
};


// Gouraud shading
// Called ONCE PER VERTEX in vs_main, not per fragment.
fn gouraudLighting(N: vec3<f32>, vertWorldPos: vec3<f32>) -> vec3<f32> {
  //function is called with the passed vertex normal

  // ── Standard lighting terms
  let L = normalize(u.lightPos - vertWorldPos);  // direction TO the light
  let V = normalize(u.camPos   - vertWorldPos);  // direction TO the camera

  // Ambient: constant low-level light so dark side isn't pure black
  let ambientC = u.ambient * u.lightColor;

  // Diffuse: Lambertian — cos(angle between N and L), clamped to [0,1]
  let NdotL    = max(dot(N, L), 0.0);
  let diffuseC = u.diffuse * NdotL * u.lightColor;

  // Specular: Phong reflection — angle between reflected light and view direction
  var specularC = vec3<f32>(0.0);
  if NdotL > 0.0 {
    let R = reflect(-L, N);                              // perfect mirror direction
    let RdotV = max(dot(R, V), 0.0);
    specularC = u.specular * pow(RdotV, u.shininess) * u.lightColor;
  }

  return (ambientC + diffuseC + specularC) * u.objectColor;
}

fn normalColors(N: vec3<f32>) -> vec3<f32> {
  // Normals are in [-1,1] and textures in [0,1]
  return N * 0.5 + 0.5;
}

@vertex
fn vs_main(input: VSIn) -> VSOut {
  var out: VSOut;

  let worldPos4    = u.model     * vec4<f32>(input.position, 1.0);
  let worldNormal4 = u.normalMat * vec4<f32>(input.normal,   0.0);

  out.clipPos     = u.mvp * vec4<f32>(input.position, 1.0);
  out.worldPos    = worldPos4.xyz;
  out.worldNormal = normalize(worldNormal4.xyz);
  out.uv          = input.uv;
  out.barycentric = input.barycentric;

  return out;
}

@fragment
fn fs_main(input: VSOut) -> GBufferOut {
  var out: GBufferOut;

  // Just store surface data — zero lighting work here
  out.worldPos = vec4<f32>(input.worldPos, 1.0);
  out.normal   = vec4<f32>(normalize(input.worldNormal), 0.0);
  out.albedo   = vec4<f32>(u.objectColor, 1.0);
  out.material = vec4<f32>(u.ambient, u.diffuse, u.specular, u.shininess / 255.0);
  out.barycentric = vec4<f32>(input.barycentric, 0.0);

  if u.model_id == 1u {
    out.albedo = vec4<f32>(gouraudLighting(input.worldNormal, input.worldPos), 1.0);
  } 
  else if u.model_id == 4u  {
    out.albedo = vec4<f32>(normalColors(input.worldNormal), 1.0);
  }
  //5 is wireframe, we don't need to change the albedo
  else if u.model_id == 6u {
    out.albedo = vec4<f32>(textureSample(gbuf_albedo, texture_sampler, input.uv).xyz, 1.0);
  }
  else {
    out.albedo = vec4<f32>(u.objectColor, 1.0);
  }

  return out;
}