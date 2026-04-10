import type { Mat4, Vec3 } from "./math";
import { mat4, vec3 } from "./math";

export class Camera {
  // Arcball parameters
  private rotation: Mat4 = mat4.identity();
  private targetCenter: Vec3 = [0, 0, 0];
  private boundingRadius: number = 6.0;
  
  private isClicking = false;
  private lastSpherePos: Vec3 = [0, 0, 1];
  private curSpherePos: Vec3 = [0, 0, 1];

  private canvas: HTMLCanvasElement;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    canvas.addEventListener("mousedown", this.handleMouseDown);
    canvas.addEventListener("mousemove", this.handleMouseMove);
    canvas.addEventListener("mouseup", this.handleMouseUp);
  }

  // Public methods to configure the camera for an object
  setTarget(center: Vec3, radius: number) {
    this.targetCenter = center;
    this.boundingRadius = radius;
  }

  handleMouseDown = (e: MouseEvent) => {
    this.isClicking = true;
    this.lastSpherePos = this.projectToSphere(e.clientX, e.clientY);
  };

  handleMouseUp = (_e: MouseEvent) => {
    this.isClicking = false;
  };

  handleMouseMove = (e: MouseEvent) => {
    if (!this.isClicking) return;
    
    this.curSpherePos = this.projectToSphere(e.clientX, e.clientY);
    
    // Arcball rotation: compute axis and angle from sphere positions
    const axis = vec3.normalize(vec3.cross(this.lastSpherePos, this.curSpherePos));
    const dotProduct = vec3.dot(this.lastSpherePos, this.curSpherePos);
    const angle = Math.acos(Math.max(-1, Math.min(1, dotProduct)));
    
    if (angle > 0.001) {
      const deltaRotation = mat4.rotationAxisAngle(axis, angle);
      this.rotation = mat4.multiply(deltaRotation, this.rotation);
    }
    
    this.lastSpherePos = this.curSpherePos;
  };

  private projectToSphere(x: number, y: number): Vec3 {
    const rect = this.canvas.getBoundingClientRect();
    
    // Normalize to [-1, 1]
    let nx = (2 * (x - rect.left)) / rect.width - 1;
    let ny = 1 - (2 * (y - rect.top)) / rect.height;
    
    const len2 = nx * nx + ny * ny;
    
    if (len2 <= 1) {
      return [nx, ny, Math.sqrt(1 - len2)];
    } else {
      const norm = Math.sqrt(len2);
      return [nx / norm, ny / norm, 0];
    }
  }

  getViewMatrix(): Mat4 {
    const initialPos: Vec3 = [0, 0, 2*this.boundingRadius];
    
    const rotPos: Vec3 = [
      this.rotation[0] * initialPos[0] + this.rotation[4] * initialPos[1] + this.rotation[8] * initialPos[2],
      this.rotation[1] * initialPos[0] + this.rotation[5] * initialPos[1] + this.rotation[9] * initialPos[2],
      this.rotation[2] * initialPos[0] + this.rotation[6] * initialPos[1] + this.rotation[10] * initialPos[2],
    ];
    
    const cameraPos: Vec3 = vec3.add(this.targetCenter, rotPos);
    
    return mat4.lookAt(cameraPos, this.targetCenter, [0, 1, 0]);
  }

  getPosition(): Vec3 {
    // Compute current camera position on bounding sphere
    const initialPos: Vec3 = [0, 0, this.boundingRadius];
    const rotPos: Vec3 = [
      this.rotation[0] * initialPos[0] + this.rotation[4] * initialPos[1] + this.rotation[8] * initialPos[2],
      this.rotation[1] * initialPos[0] + this.rotation[5] * initialPos[1] + this.rotation[9] * initialPos[2],
      this.rotation[2] * initialPos[0] + this.rotation[6] * initialPos[1] + this.rotation[10] * initialPos[2],
    ];
    return vec3.add(this.targetCenter, rotPos);
  }

  update(_keys: Set<string>, _dt: number) {
    // Arcball handles all rotation via mouse
  }
}

export type BoundingSphere = { center: Vec3; radius: number };

export function calculateBoundingSphere(vertices: Vec3[]): BoundingSphere {
  if (vertices.length === 0) {
    return { center: [0, 0, 0], radius: 1 };
  }

  let min: Vec3 = [Infinity,  Infinity,  Infinity];
  let max: Vec3 = [-Infinity, -Infinity, -Infinity];

  for (const v of vertices) {
    min = [Math.min(min[0], v[0]), Math.min(min[1], v[1]), Math.min(min[2], v[2])];
    max = [Math.max(max[0], v[0]), Math.max(max[1], v[1]), Math.max(max[2], v[2])];
  }

  // Center is the midpoint of the AABB
  const center: Vec3 = [
    (min[0] + max[0]) / 2,
    (min[1] + max[1]) / 2,
    (min[2] + max[2]) / 2,
  ];

  // Radius is the distance from center to the farthest vertex
  let radius = 0;
  for (const v of vertices) {
    const dist = vec3.length(vec3.sub(v, center));
    radius = Math.max(radius, dist);
  }

  return { center, radius };
}