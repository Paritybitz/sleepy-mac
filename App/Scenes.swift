// The two scenes: running with coffee (Mac kept awake) and asleep on the couch (normal sleep).
// Every pose depends only on the time, and both scenes repeat every 8 seconds.
import AppKit
import SceneKit

let loopSeconds = 8.0
private let tau = CGFloat.pi * 2

private func mat(_ contents: Any, shiny: Bool = false) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = shiny ? .blinn : .lambert
    m.diffuse.contents = contents
    m.diffuse.mipFilter = .linear
    m.diffuse.maxAnisotropy = 8
    if shiny { m.specular.contents = NSColor(white: 0.35, alpha: 1); m.shininess = 0.4 }
    return m
}

private func flat(_ image: CGImage) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.diffuse.contents = image
    m.writesToDepthBuffer = false
    return m
}

private extension SCNNode {
    @discardableResult func add(_ g: SCNGeometry, _ m: SCNMaterial, _ x: CGFloat = 0, _ y: CGFloat = 0, _ z: CGFloat = 0,
                                scale: SCNVector3 = SCNVector3(1, 1, 1), rot: SCNVector3 = SCNVector3Zero) -> SCNNode {
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = SCNVector3(x, y, z); n.scale = scale; n.eulerAngles = rot
        addChildNode(n)
        return n
    }
    func group(_ x: CGFloat = 0, _ y: CGFloat = 0, _ z: CGFloat = 0) -> SCNNode {
        let n = SCNNode(); n.position = SCNVector3(x, y, z); addChildNode(n); return n
    }
    func shadowless() { enumerateHierarchy { n, _ in n.castsShadow = false } }
}

private func ball(_ r: CGFloat) -> SCNSphere { let s = SCNSphere(radius: r); s.segmentCount = 32; return s }
private func block(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ c: CGFloat) -> SCNBox {
    let b = SCNBox(width: w, height: h, length: l, chamferRadius: c); b.chamferSegmentCount = 8; return b
}
private func slab(_ w: CGFloat, _ h: CGFloat, corner: CGFloat, depth: CGFloat) -> SCNShape {
    let p = NSBezierPath(roundedRect: NSRect(x: -w / 2, y: -h / 2, width: w, height: h), xRadius: corner, yRadius: corner)
    p.flatness = 0.004
    let s = SCNShape(path: p, extrusionDepth: depth); s.chamferRadius = 0.03; return s
}

/// A two-part arm or leg that hangs down from its joint.
private struct Limb {
    let root: SCNNode, bend: SCNNode, end: SCNNode
    init(on parent: SCNNode, x: CGFloat, y: CGFloat, z: CGFloat, part: CGFloat, radius r: CGFloat, _ m: SCNMaterial) {
        root = parent.group(x, y, z)
        root.add(SCNCapsule(capRadius: r, height: part + 2 * r), m, 0, -part / 2)
        bend = root.group(0, -part)
        bend.add(SCNCapsule(capRadius: r, height: part + 2 * r), m, 0, -part / 2)
        end = bend.group(0, -part)
    }
    func pose(_ a: CGFloat, _ b: CGFloat, out: CGFloat = 0) {
        root.eulerAngles = SCNVector3(a, 0, out)
        bend.eulerAngles = SCNVector3(b, 0, 0)
    }
}

/// The MacBook creature. Its origin is the hinge; it faces +z.
private final class MacCreature {
    let root = SCNNode(), lid: SCNNode
    let armL: Limb, armR: Limb, legL: Limb, legR: Limb
    let face: SCNMaterial

    init(face image: CGImage, glow: CGFloat, hipZ: CGFloat, leg: CGFloat) {
        let metal = mat(rgb(0xE4E7F0), shiny: true), skin = mat(rgb(0xD3D7E4))
        lid = root.group()
        lid.add(slab(1.74, 1.26, corner: 0.2, depth: 0.13), metal, 0, 0.64, 0)
        face = mat(image)
        face.emission.contents = image
        face.emission.intensity = glow
        let plane = SCNPlane(width: 1.62, height: 1.13); plane.cornerRadius = 0.14
        lid.add(plane, face, 0, 0.645, 0.068)

        root.add(slab(1.74, 1.02, corner: 0.2, depth: 0.14), metal, 0, -0.02, 0.5, rot: SCNVector3(-CGFloat.pi / 2, 0, 0))
        let keys = SCNPlane(width: 1.6, height: 0.88); keys.cornerRadius = 0.12
        root.add(keys, mat(Art.keyboard), 0, 0.053, 0.5, rot: SCNVector3(-CGFloat.pi / 2, 0, 0))

        armL = Limb(on: lid, x: -0.9, y: 0.42, z: 0, part: 0.27, radius: 0.085, skin)
        armR = Limb(on: lid, x: 0.9, y: 0.42, z: 0, part: 0.27, radius: 0.085, skin)
        legL = Limb(on: root, x: -0.38, y: -0.06, z: hipZ, part: leg, radius: 0.11, skin)
        legR = Limb(on: root, x: 0.38, y: -0.06, z: hipZ, part: leg, radius: 0.11, skin)
        for a in [armL, armR] { a.end.add(ball(0.125), skin) }
        for l in [legL, legR] {
            l.end.add(ball(0.17), mat(rgb(0xF0605A)), 0, -0.02, 0.07, scale: SCNVector3(0.95, 0.78, 1.35))
            l.end.add(ball(0.165), mat(rgb(0xFFF7E8)), 0, -0.085, 0.07, scale: SCNVector3(1, 0.42, 1.42))
        }
    }
}

class LoopScene {
    let scene = SCNScene(), camera = SCNNode()
    init(eye: SCNVector3, target: SCNVector3, fov: CGFloat) {
        let c = SCNCamera()
        c.fieldOfView = fov; c.zNear = 0.5; c.zFar = 60
        camera.camera = c
        camera.position = eye
        camera.look(at: target)
        scene.rootNode.addChildNode(camera)
    }
    func light(_ type: SCNLight.LightType, _ color: NSColor, _ intensity: CGFloat, at p: SCNVector3 = SCNVector3Zero,
               to t: SCNVector3 = SCNVector3Zero, shadow: CGFloat = 0) {
        let l = SCNLight(); l.type = type; l.color = color; l.intensity = intensity
        if shadow > 0 {
            l.castsShadow = true
            l.shadowMode = .deferred
            l.shadowColor = NSColor(white: 0, alpha: shadow)
            l.shadowMapSize = CGSize(width: 1024, height: 1024)
            l.shadowRadius = 5; l.shadowSampleCount = 16
            l.orthographicScale = 6; l.zNear = 1; l.zFar = 30
            l.spotInnerAngle = 40; l.spotOuterAngle = 95
        }
        let n = SCNNode(); n.light = l
        scene.rootNode.addChildNode(n)
        if type != .ambient { n.position = p; n.look(at: t) }
    }
    func update(_ time: Double) {}
}

// MARK: Awake

final class AwakeScene: LoopScene {
    private let mac = MacCreature(face: Art.face(.open), glow: 0.4, hipZ: 0.42, leg: 0.29)
    private let world = SCNNode(), mug: SCNNode
    private var steam: [SCNNode] = [], petals: [SCNNode] = [], dust: [SCNNode] = [], clouds: [SCNNode] = []
    private let open = Art.face(.open), blink = Art.face(.blink)
    private var blinking = false
    private let R: CGFloat = 9

    init() {
        mug = mac.armL.end.group()
        super.init(eye: SCNVector3(0, 1.5, 7.8), target: SCNVector3(0, 1.1, 0), fov: 27.5)
        let root = scene.rootNode
        scene.background.contents = Art.gradient([rgb(0xFFF3DC), rgb(0xBDEBF0), rgb(0x7FD0EE)])
        light(.ambient, rgb(0xE4F0FF), 560)
        light(.directional, rgb(0xFFF4DE), 640, at: SCNVector3(-3.5, 8, 6), shadow: 0.32)

        // A round world that rolls under its feet.
        root.addChildNode(world)
        world.position = SCNVector3(0, -R, 0)
        let grass = mat(Art.grass)
        grass.diffuse.wrapS = .repeat; grass.diffuse.wrapT = .repeat
        grass.diffuse.contentsTransform = SCNMatrix4MakeScale(28, 7, 1)
        let hill = SCNCylinder(radius: R, height: 16); hill.radialSegmentCount = 160
        world.add(hill, grass, 0, 0, -2, rot: SCNVector3(CGFloat.pi / 2, 0, 0))
        let path = SCNCylinder(radius: R + 0.012, height: 1.5); path.radialSegmentCount = 160
        world.add(path, mat(rgb(0xF0D6A0)), 0, 0, 0.2, rot: SCNVector3(CGFloat.pi / 2, 0, 0))

        // The same quarter four times, so the loop has no seam.
        for q in 0..<4 {
            let at = { (deg: CGFloat, z: CGFloat) -> SCNNode in
                let a = (deg + CGFloat(q) * 90) * .pi / 180
                let n = SCNNode()
                n.position = SCNVector3(sin(a) * self.R, cos(a) * self.R, z)
                n.eulerAngles.z = -a
                self.world.addChildNode(n)
                return n
            }
            blossomTree(at(4, -2.3), 1.0); fruitTree(at(20, -3.4), 1.05); blossomTree(at(37, -2.9), 1.15)
            fruitTree(at(54, -2.2), 0.9); blossomTree(at(70, -3.6), 1.1); house(at(82, -3.9))
            for (d, z, c) in [(9, -1.1, 0xFF6F7D), (12, -1.35, 0xFFD34F), (28, -1.2, 0xFFFFFF), (31, -1.0, 0xFF9EC4),
                              (46, -1.1, 0xFFD34F), (62, -1.25, 0xFF6F7D), (65, -1.0, 0xFFFFFF), (78, -1.2, 0xFF9EC4),
                              (2, 1.55, 0xFFFFFF), (24, 1.6, 0xFF6F7D), (43, 1.5, 0xFF9EC4), (67, 1.6, 0xFFD34F)]
                as [(CGFloat, CGFloat, UInt32)] { flower(at(d, z), c) }
            for (d, z) in [(16, -1.5), (50, -1.6), (58, 1.6)] as [(CGFloat, CGFloat)] {
                at(d, z).add(ball(0.2), mat(rgb(0xB9BCC6)), 0, 0.06, 0, scale: SCNVector3(1.2, 0.8, 1))
            }
        }
        for (x, y, s) in [(-1.9, 4.3, 1.0), (1.8, 5.0, 0.8), (4.8, 4.4, 1.1)] as [(CGFloat, CGFloat, CGFloat)] {
            let c = root.group(x, y, -9), m = mat(rgb(0xFFFFFF)); m.emission.contents = NSColor(white: 0.35, alpha: 1)
            c.add(ball(0.5), m); c.add(ball(0.36), m, -0.55, -0.1); c.add(ball(0.4), m, 0.55, -0.08)
            c.scale = SCNVector3(s, s * 0.8, s); c.shadowless(); clouds.append(c)
        }

        root.addChildNode(mac.root)

        let cup = mat(rgb(0xFF8A5C)), cream = mat(rgb(0xFFF7E8))
        mug.add(SCNCone(topRadius: 0.2, bottomRadius: 0.15, height: 0.4), cream, 0, 0.12, 0.1)
        mug.add(SCNCone(topRadius: 0.19, bottomRadius: 0.17, height: 0.19), cup, 0, 0.11, 0.1)
        mug.add(SCNCylinder(radius: 0.215, height: 0.06), mat(rgb(0x7A4B34)), 0, 0.34, 0.1)
        for _ in 0..<3 { steam.append(sprite(Art.puff, 0.26)) }
        for _ in 0..<3 { dust.append(sprite(Art.puff, 0.34)) }
        let pink = mat(rgb(0xFFB3CB)); pink.isDoubleSided = true
        for _ in 0..<7 {
            let p = SCNPlane(width: 0.12, height: 0.085); p.cornerRadius = 0.04; pink.emission.contents = rgb(0x8A4A60)
            let n = root.add(p, pink); n.castsShadow = false; petals.append(n)
        }
    }

    private func sprite(_ i: CGImage, _ size: CGFloat) -> SCNNode {
        let n = scene.rootNode.add(SCNPlane(width: size, height: size), flat(i))
        n.constraints = [SCNBillboardConstraint()]; n.castsShadow = false
        return n
    }
    private func trunk(_ n: SCNNode) {
        n.add(SCNCone(topRadius: 0.13, bottomRadius: 0.2, height: 1.0), mat(rgb(0x9A6A4A)), 0, 0.45)
    }
    private func crown(_ n: SCNNode, _ dark: UInt32, _ light: UInt32) {
        let a = mat(rgb(dark)), b = mat(rgb(light))
        n.add(ball(0.62), a, 0, 1.2, 0, scale: SCNVector3(1.12, 0.85, 1))
        n.add(ball(0.42), a, -0.45, 1.05, 0.12); n.add(ball(0.42), a, 0.45, 1.05, 0.12)
        n.add(ball(0.46), b, 0, 1.62, 0, scale: SCNVector3(1.1, 0.9, 1))
    }
    private func blossomTree(_ n: SCNNode, _ s: CGFloat) {
        n.scale = SCNVector3(s, s, s); trunk(n); crown(n, 0xFF9FBE, 0xFFBFD3)
    }
    private func fruitTree(_ n: SCNNode, _ s: CGFloat) {
        n.scale = SCNVector3(s, s, s); trunk(n); crown(n, 0x4FAE5C, 0x6CC46A)
        for (x, y, z) in [(-0.4, 1.05, 0.5), (0.42, 1.0, 0.5), (0.02, 1.35, 0.62)] as [(CGFloat, CGFloat, CGFloat)] {
            n.add(ball(0.13), mat(rgb(0xFF8B3D)), x, y, z)
        }
    }
    private func flower(_ n: SCNNode, _ c: UInt32) {
        n.add(SCNCylinder(radius: 0.022, height: 0.24), mat(rgb(0x4FA257)), 0, 0.1)
        for i in 0..<5 {
            let a = CGFloat(i) / 5 * tau
            n.add(ball(0.065), mat(rgb(c)), cos(a) * 0.075, 0.25 + sin(a) * 0.075, 0, scale: SCNVector3(1, 1, 0.6))
        }
        n.add(ball(0.05), mat(rgb(c == 0xFFD34F ? 0xE98B2A : 0xFFC93C)), 0, 0.25, 0.04)
    }
    private func house(_ n: SCNNode) {
        n.add(block(1.5, 1.1, 1.2, 0.08), mat(rgb(0xFFF1D6)), 0, 0.5)
        let roof = SCNPyramid(width: 1.95, height: 0.8, length: 1.6)
        n.add(roof, mat(rgb(0x4B8FCB)), 0, 1.02)
        n.add(block(0.36, 0.62, 0.08, 0.04), mat(rgb(0xA9683F)), -0.3, 0.34, 0.6)
        n.add(block(0.36, 0.36, 0.08, 0.04), mat(rgb(0xFFD873)), 0.34, 0.56, 0.6)
    }

    override func update(_ time: Double) {
        let t = CGFloat(time.truncatingRemainder(dividingBy: loopSeconds))
        let step = t / 0.5 * tau                      // two footfalls per half second
        let s = sin(step), hop = abs(cos(step))

        world.eulerAngles.z = t / CGFloat(loopSeconds) * .pi / 2
        let m = mac.root
        m.position = SCNVector3(-0.12, 0.74 + hop * 0.14, 0.1)
        m.eulerAngles = SCNVector3(0.06, 0.68, s * 0.045)
        let squash = 1 - (1 - hop) * 0.045
        m.scale = SCNVector3(1 / squash, squash, 1 / squash)
        mac.lid.eulerAngles.x = -0.12 + 0.05 * cos(step * 2)

        for (leg, k) in [(mac.legL, s), (mac.legR, -s)] {
            leg.pose(-0.2 - k * 0.95, max(0, -k) * 1.35 + 0.15)
        }
        mac.armR.pose(-0.1 - s * 0.85, -1.25, out: 0.28)
        let lift = 0.07 * s
        mac.armL.pose(-0.42 + lift, -1.0, out: -0.5)
        mug.eulerAngles = SCNVector3(1.42 - lift + 0.06 * cos(step), 0, 0.42)

        let lidShut = t.truncatingRemainder(dividingBy: 4) > 3.82
        if lidShut != blinking {
            blinking = lidShut
            mac.face.diffuse.contents = blinking ? blink : open
            mac.face.emission.contents = blinking ? blink : open
        }

        let top = mug.convertPosition(SCNVector3(0, 0.45, 0.1), to: nil)
        for (i, n) in steam.enumerated() {
            let p = (t + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
            n.position = SCNVector3(top.x - p * 0.55, top.y + p * 0.5, top.z)
            n.scale = SCNVector3(0.5 + p, 0.5 + p, 1); n.opacity = sin(p * .pi) * 0.75
        }
        for (i, n) in dust.enumerated() {
            let p = (t / 0.75 * 0.75 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
            n.position = SCNVector3(-0.45 - p * 1.0, 0.1 + p * 0.22, 0.45)
            n.scale = SCNVector3(0.4 + p, 0.4 + p, 1); n.opacity = (1 - p) * 0.7
        }
        for (i, n) in petals.enumerated() {
            let k = CGFloat(i), p = (t / 4 + k * 0.37).truncatingRemainder(dividingBy: 1)
            n.position = SCNVector3(2.6 - p * 5 + k * 0.12, 2.9 - p * 2.6 + sin(p * tau + k) * 0.18 - k * 0.1,
                                    (k.truncatingRemainder(dividingBy: 3) - 1) * 0.9)
            n.eulerAngles = SCNVector3(p * tau * 2 + k, p * tau, k)
        }
        for (i, n) in clouds.enumerated() { n.position.y = [4.3, 5.0, 4.4][i] + 0.06 * sin(t / 4 * tau + CGFloat(i)) }
    }
}

// MARK: Asleep

final class AsleepScene: LoopScene {
    private let mac = MacCreature(face: Art.face(.asleep), glow: 0.3, hipZ: 0.98, leg: 0.21)
    private var zs: [SCNNode] = []
    private let bubble = SCNNode()

    init() {
        super.init(eye: SCNVector3(0.45, 2.45, 7.7), target: SCNVector3(0, 1.3, 0), fov: 30)
        let root = scene.rootNode
        scene.background.contents = rgb(0x3D4A7A)
        light(.ambient, rgb(0xB4BFF2), 520)
        light(.spot, rgb(0xFFE3B8), 820, at: SCNVector3(3.2, 5.6, 4.6), to: SCNVector3(-0.3, 0.5, 0), shadow: 0.42)

        let wood = mat(Art.floor)
        wood.diffuse.wrapS = .repeat; wood.diffuse.wrapT = .repeat
        wood.diffuse.contentsTransform = SCNMatrix4MakeScale(3, 4, 1)
        root.add(SCNPlane(width: 12, height: 9), wood, 0, 0, 1.5, rot: SCNVector3(-CGFloat.pi / 2, 0, 0))
        let paper = mat(Art.wall)
        paper.diffuse.wrapS = .repeat; paper.diffuse.contentsTransform = SCNMatrix4MakeScale(5, 1, 1)
        root.add(SCNPlane(width: 12, height: 6), paper, 0, 3, -1.5)
        root.add(block(12, 0.22, 0.12, 0.03), mat(rgb(0xF4E6CC)), 0, 0.1, -1.45)
        let rug = SCNCylinder(radius: 1.9, height: 0.04); rug.radialSegmentCount = 72
        root.add(rug, mat(rgb(0xF7E3C3)), 0, 0.02, 0.9)
        let rim = SCNCylinder(radius: 1.62, height: 0.05); rim.radialSegmentCount = 72
        root.add(rim, mat(rgb(0xF2B8A0)), 0, 0.02, 0.9)

        // Round window with the moon.
        let glass = SCNPlane(width: 1.36, height: 1.36); glass.cornerRadius = 0.68
        let sky = flat(Art.night); sky.writesToDepthBuffer = true
        root.add(glass, sky, -1.0, 2.52, -1.46)
        let ring = SCNTorus(ringRadius: 0.69, pipeRadius: 0.075); ring.ringSegmentCount = 72
        let frame = mat(rgb(0xF4E6CC))
        root.add(ring, frame, -1.0, 2.52, -1.44, rot: SCNVector3(CGFloat.pi / 2, 0, 0))
        root.add(block(0.05, 1.36, 0.05, 0.02), frame, -1.0, 2.52, -1.44)
        root.add(block(1.36, 0.05, 0.05, 0.02), frame, -1.0, 2.52, -1.44)

        // Lamp.
        let lamp = root.group(1.66, 0, -1.0)
        lamp.add(SCNCylinder(radius: 0.26, height: 0.07), mat(rgb(0x8A5A3C)), 0, 0.04)
        lamp.add(SCNCylinder(radius: 0.035, height: 2.1), mat(rgb(0x8A5A3C)), 0, 1.05)
        let shade = mat(rgb(0xFFE2A0)); shade.emission.contents = rgb(0xFFC766); shade.emission.intensity = 0.75
        lamp.add(SCNCone(topRadius: 0.24, bottomRadius: 0.42, height: 0.52), shade, 0, 2.2)
        lamp.shadowless()
        let halo = lamp.add(SCNPlane(width: 3.2, height: 3.2), flat(Art.halo), 0, 2.15, -0.35)
        halo.castsShadow = false

        // Couch.
        let couch = root.group(0, 0, -0.25)
        let a = mat(rgb(0xF58F74)), b = mat(rgb(0xFBAA90))
        couch.add(block(2.9, 0.42, 1.3, 0.14), a, 0, 0.36, 0.1)
        couch.add(block(2.9, 1.35, 0.46, 0.22), a, 0, 0.95, -0.55)
        couch.add(block(1.16, 0.3, 1.2, 0.13), b, -0.57, 0.6, 0.16)
        couch.add(block(1.16, 0.3, 1.2, 0.13), b, 0.57, 0.6, 0.16)
        for s in [-1, 1] as [CGFloat] {
            couch.add(block(0.44, 0.86, 1.42, 0.21), a, s * 1.37, 0.58, 0.08)
            for z in [-0.4, 0.55] as [CGFloat] {
                couch.add(SCNCone(topRadius: 0.09, bottomRadius: 0.06, height: 0.2), mat(rgb(0x8A5A3C)), s * 1.25, 0.08, z)
            }
        }

        root.addChildNode(mac.root)
        mac.root.position = SCNVector3(0, 0.83, -0.22)
        mac.legL.pose(-0.75, 0.6, out: -0.08); mac.legR.pose(-0.75, 0.6, out: 0.08)

        let film = mat(rgb(0xCFF1FF, 1), shiny: true)
        film.transparency = 0.6; film.specular.contents = NSColor.white; film.shininess = 0.9
        bubble.add(ball(0.16), film, 0.1, -0.1, 0.05)
        bubble.shadowless()
        mac.lid.addChildNode(bubble)
        bubble.position = SCNVector3(0.06, 0.52, 0.08)

        for _ in 0..<3 {
            let n = root.add(SCNPlane(width: 0.52, height: 0.52), flat(Art.z))
            n.castsShadow = false; n.constraints = [SCNBillboardConstraint()]
            zs.append(n)
        }
    }

    override func update(_ time: Double) {
        let t = CGFloat(time.truncatingRemainder(dividingBy: loopSeconds))
        let breath = 0.5 - 0.5 * cos(t / 4 * tau)     // 0 = out, 1 = in
        mac.root.scale = SCNVector3(1 + breath * 0.012, 1 + breath * 0.035, 1)
        mac.lid.eulerAngles = SCNVector3(-0.2 - breath * 0.05, 0, 0.075 + 0.015 * sin(t / 4 * tau))
        mac.armL.pose(-0.5 - breath * 0.06, -0.45, out: 0.02)
        mac.armR.pose(-0.5 - breath * 0.06, -0.45, out: -0.02)
        let b = 0.35 + 0.95 * (1 - breath)
        bubble.scale = SCNVector3(b, b, b)
        for (i, n) in zs.enumerated() {
            let p = (t / 4 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1)
            n.position = SCNVector3(0.7 + p * 0.3 + 0.08 * sin(p * tau), 2.12 + p * 0.85, 0.3)
            let s = 0.45 + p * 0.75
            n.scale = SCNVector3(s, s, 1); n.opacity = min(1, sin(p * .pi) * 1.6)
        }
    }
}
