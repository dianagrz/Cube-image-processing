import type { Vec2 } from "./math";
import type { Vec3 } from "./math";
import { vec3 } from "./math";

export type FaceVertex = {
  vertexIndex: number;
  uvIndex: number;
  normalIndex: number;
};

export type Face = {
  vertices: FaceVertex[];
};

export type ObjData = {
  vertices: Vec3[];
  uvs: Vec2[];
  face_normals: Vec3[];
  normals: Vec3[];
  faces: Face[];
  barycentrics : Vec3[];
};

function triangulate(face: FaceVertex[]): FaceVertex[][] {
  const triangles: FaceVertex[][] = [];

  for (let i = 1; i < face.length - 1; i++) {
    triangles.push([
      face[0],
      face[i],
      face[i + 1],
    ]);
  }

  return triangles;
}

export function parseObjFile(objFileContents: string): ObjData {
  const vertices: Vec3[] = [];
  const uvs: Vec2[] = [];
  const face_normals: Vec3[] = [];
  const faces: Face[] = [];
  const barycentrics: Vec3[] = [];

  const lines = objFileContents.split("\n");
  for (const line of lines) {
    const t = line.trim().split(/\s+/);
    if (t[0] === "v") {
      vertices.push(
        [parseFloat(t[1]), parseFloat(t[2]), parseFloat(t[3])] as Vec3
      );
    } else if (t[0] === "vt") {
      uvs.push([parseFloat(t[1]), parseFloat(t[2])] as Vec2);
    } else if (t[0] === "vn") {
      /*
      normals.push(
        [parseFloat(t[1]), parseFloat(t[2]), parseFloat(t[3])] as Vec3
      );
      */
    } else if (t[0] === "f") {
      const face: FaceVertex[] = [];
      for (let i = 1; i < t.length; i++) {
        const v = t[i].split("/");
        const vertexIndex = parseInt(v[0]) - 1;
        const uvIndex = v[1] ? parseInt(v[1]) - 1 : -1;
        const normalIndex = v[2] ? parseInt(v[2]) - 1 : -1;
        face.push({ vertexIndex, uvIndex, normalIndex });
      }
      faces.push({ vertices: face });
    }
  }

  const triangles: Face[] = [];
  const normals: Vec3[] = Array(vertices.length).fill([0, 0, 0] as Vec3);
  for (const f of faces) {
    const tris = triangulate(f.vertices);
    for (const t of tris) {
      triangles.push({ vertices: t });
      const v1 = t[0].vertexIndex;
      const v2 = t[1].vertexIndex;
      const v3 = t[2].vertexIndex;
      //calculate face normals
      const fn = vec3.normalize(vec3.cross(
        vec3.sub(vertices[v2], vertices[v1]),
        vec3.sub(vertices[v3], vertices[v1])
      ));
      //add face normals to each vertex normal
      face_normals.push(fn);
      normals[v1] = vec3.add(normals[v1], fn);
      normals[v2] = vec3.add(normals[v2], fn);
      normals[v3] = vec3.add(normals[v3], fn);
    }
  }
  //normalize vertex normals to get average
  for (let i = 0; i < normals.length; i++) {
    normals[i] = vec3.normalize(normals[i]);
  }

  
  return { vertices, uvs, face_normals, normals, faces: triangles, barycentrics };
}