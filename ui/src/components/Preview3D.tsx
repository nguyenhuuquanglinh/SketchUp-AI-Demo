import { Edges, OrbitControls } from '@react-three/drei'
import { Canvas, useThree } from '@react-three/fiber'
import { type ComponentRef, type RefObject, useEffect, useMemo, useRef, useState } from 'react'
import type { PerspectiveCamera } from 'three'
import type { PanelInfo } from '../types'
import { type Bounds, fitCamera, panelToBox, roleStyle, sceneBounds } from '../three/scene'

interface Props {
  panels: PanelInfo[]
}

type Controls = ComponentRef<typeof OrbitControls>

const FOV = 40

/** Đặt camera về góc nhìn mặc định khi món đồ đổi (AS-7.8) hoặc khi bấm "Đặt lại góc nhìn" (AS-7.3). */
function CameraRig({ bounds, resetKey, controls }: { bounds: Bounds; resetKey: number; controls: RefObject<Controls | null> }) {
  const get = useThree((s) => s.get)
  useEffect(() => {
    const { camera, size } = get()
    const aspect = size.width > 0 && size.height > 0 ? size.width / size.height : 1.5
    const fit = fitCamera(bounds, FOV, aspect)
    const cam = camera as PerspectiveCamera
    cam.position.set(...fit.position)
    cam.near = fit.near
    cam.far = fit.far
    cam.updateProjectionMatrix()
    const c = controls.current
    if (c) {
      c.target.set(...fit.target)
      c.update()
    } else {
      cam.lookAt(...fit.target)
    }
  }, [bounds, resetKey, controls, get])
  return null
}

/** Khung 3D: mỗi tấm của /preview là một khối hộp. Chỉ được tải lười từ PreviewPanel (React.lazy). */
export default function Preview3D({ panels }: Props) {
  const bounds = useMemo(() => sceneBounds(panels), [panels])
  const boxes = useMemo(
    () => (bounds ? panels.map((p) => ({ ...panelToBox(p, bounds), style: roleStyle(p.role) })) : []),
    [panels, bounds],
  )
  const [resetKey, setResetKey] = useState(0)
  const controls = useRef<Controls | null>(null)

  return (
    <div className="preview-3d" data-mesh-count={boxes.length}>
      <Canvas camera={{ fov: FOV, position: [2, 1.6, 3.2] }}>
        <ambientLight intensity={0.7} />
        <directionalLight position={[3, 5, 4]} intensity={1.2} />
        {boxes.map((box, i) => (
          <mesh key={i} position={box.center}>
            <boxGeometry args={box.size} />
            <meshStandardMaterial
              color={box.style.color}
              transparent={box.style.opacity < 1}
              opacity={box.style.opacity}
              // khối trong suốt không ghi depth để thấy đợt, hộp hộc phía sau cánh
              depthWrite={box.style.opacity >= 1}
            />
            <Edges color="#5b5b5b" />
          </mesh>
        ))}
        <OrbitControls ref={controls} makeDefault />
        {bounds && <CameraRig bounds={bounds} resetKey={resetKey} controls={controls} />}
      </Canvas>
      <div className="preview-3d-bar">
        <span className="muted">Kéo để xoay · lăn chuột để phóng to · chuột phải (hoặc Shift + kéo) để dời</span>
        <button onClick={() => setResetKey((k) => k + 1)}>Đặt lại góc nhìn</button>
      </div>
    </div>
  )
}
