import { OrbitControls } from '@react-three/drei'
import { Canvas } from '@react-three/fiber'
import { useMemo } from 'react'
import type { PanelInfo } from '../types'
import { panelToBox, sceneBounds } from '../three/scene'

interface Props {
  panels: PanelInfo[]
}

/** Khung 3D: mỗi tấm của /preview là một khối hộp. Chỉ được tải lười từ PreviewPanel (React.lazy). */
export default function Preview3D({ panels }: Props) {
  const boxes = useMemo(() => {
    const b = sceneBounds(panels)
    return b ? panels.map((p) => panelToBox(p, b)) : []
  }, [panels])

  return (
    <div className="preview-3d" data-mesh-count={boxes.length}>
      <Canvas camera={{ position: [2, 1.6, 3.2], fov: 40 }}>
        <ambientLight intensity={0.7} />
        <directionalLight position={[3, 5, 4]} intensity={1.2} />
        {boxes.map((box, i) => (
          <mesh key={i} position={box.center}>
            <boxGeometry args={box.size} />
            <meshStandardMaterial color="#e9dfcf" />
          </mesh>
        ))}
        <OrbitControls makeDefault />
      </Canvas>
    </div>
  )
}
