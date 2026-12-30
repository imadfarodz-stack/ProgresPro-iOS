import SwiftUI
import SceneKit
import CoreMotion

final class Tilt: ObservableObject {
    private let motion = CMMotionManager()
    private var origin: Double?
    func start(_ apply:@escaping (Double,Double)->Void) {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        origin = nil
        motion.deviceMotionUpdateInterval = 1/40
        motion.startDeviceMotionUpdates(to:.main) { [weak self] sample,_ in
            guard let self,let a = sample?.attitude else { return }
            if self.origin == nil { self.origin = a.pitch }
            apply(min(1,max(-1,a.roll * 1.6)),min(1,max(-1,(a.pitch-(self.origin ?? 0))*2)))
        }
    }
    func stop() { motion.stopDeviceMotionUpdates() }
    deinit { motion.stopDeviceMotionUpdates() }
}
enum Skins {
    static let colors:[UIColor] = [
        UIColor(red:0.01,green:0.53,blue:0.36,alpha:1),
        UIColor(red:0.04,green:0.22,blue:0.18,alpha:1),
        UIColor(red:0.46,green:0.87,blue:0.70,alpha:1),
        UIColor(white:0.94,alpha:1),UIColor.systemOrange,UIColor.systemRed,
        UIColor(red:0.1,green:0.11,blue:0.16,alpha:1)]
    static var names:[String] { [tr("Jade","يشم"),tr("Pine","صنوبر"),tr("Mint","نعناع"),tr("Ivory","عاج"),tr("Gold","ذهبي"),tr("Red","أحمر"),tr("Midnight","ليلي")] }
}
struct Cap: UIViewRepresentable {
    var spinning = false
    var entrance = false
    var onHold:(()->Void)? = nil
    @AppStorage("skin") private var skin = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    init(spinning:Bool = false, entrance:Bool = false, onHold:(()->Void)? = nil) {
        self.spinning = spinning
        self.entrance = entrance
        self.onHold = onHold
    }
    final class Model: NSObject {
        let tilt = Tilt()
        let pivot = SCNNode(), body = SCNNode()
        let fabric = SCNMaterial()
        var held:(()->Void)?
        var reduced = false
        var looping = false
        @objc func hold(_ sender:UILongPressGestureRecognizer) {
            if sender.state == .began { held?() }
        }
        @objc func rotate() {
            if reduced || body.action(forKey:"turn") != nil { return }
            let turn = SCNAction.rotateBy(x:0,y:CGFloat.pi*2,z:0,duration:0.95)
            turn.timingMode = .easeInEaseOut
            body.runAction(turn,forKey:"turn")
        }
        func scene() -> SCNScene {
            let scene = SCNScene()
            scene.rootNode.addChildNode(pivot)
            pivot.addChildNode(body)
            pivot.eulerAngles.x = 0.40
            body.eulerAngles.y = -0.08
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.usesOrthographicProjection = true
            camera.camera?.orthographicScale = 5.3
            camera.position = SCNVector3(0,0,10)
            scene.rootNode.addChildNode(camera)
            fabric.lightingModel = .blinn
            fabric.specular.contents = UIColor(white:0.3,alpha:1)
            let gold = SCNMaterial()
            gold.diffuse.contents = UIColor(red:1,green:0.71,blue:0.19,alpha:1)
            gold.specular.contents = UIColor.white
            func add(_ shape:SCNGeometry,_ x:Float,_ y:Float,_ z:Float,_ material:SCNMaterial) -> SCNNode {
                shape.materials = [material]
                let node = SCNNode(geometry:shape)
                node.position = SCNVector3(x,y,z)
                body.addChildNode(node)
                return node
            }
            _ = add(SCNCone(topRadius:1.16,bottomRadius:1.01,height:1.22),0,-0.31,0,fabric)
            _ = add(SCNTorus(ringRadius:1.01,pipeRadius:0.023),0,-0.90,0,gold)
            let top = add(SCNBox(width:3.15,height:0.15,length:3.15,chamferRadius:0.055),0,0.36,0,fabric)
            top.eulerAngles.y = Float.pi/4
            _ = add(SCNSphere(radius:0.115),0,0.45,0,gold)
            let cord = add(SCNCylinder(radius:0.032,height:2.22),1.11,0.46,0,gold)
            cord.eulerAngles.z = Float.pi/2
            _ = add(SCNCylinder(radius:0.032,height:1.46),2.22,-0.27,0,gold)
            _ = add(SCNSphere(radius:0.10),2.22,-0.98,0,gold)
            _ = add(SCNCone(topRadius:0.055,bottomRadius:0.16,height:0.62),2.22,-1.34,0,gold)
            for (type,power,x,y) in [(SCNLight.LightType.ambient,380,0,0),(.directional,850,-45,-30),(.directional,360,30,115)] {
                let lamp = SCNNode()
                lamp.light = SCNLight()
                lamp.light?.type = type
                lamp.light?.intensity = CGFloat(power)
                lamp.eulerAngles = SCNVector3(Float(x)*0.01745,Float(y)*0.01745,0)
                scene.rootNode.addChildNode(lamp)
            }
            return scene
        }
    }
    func makeCoordinator() -> Model { Model() }
    func makeUIView(context:Context) -> SCNView {
        let v = SCNView()
        let model = context.coordinator
        v.scene = model.scene()
        v.backgroundColor = .clear
        v.isOpaque = false
        v.preferredFramesPerSecond = UIScreen.main.maximumFramesPerSecond
        v.antialiasingMode = .multisampling2X
        let hold = UILongPressGestureRecognizer(target:model,action:#selector(Model.hold(_:)))
        let tap = UITapGestureRecognizer(target:model,action:#selector(Model.rotate))
        tap.require(toFail:hold)
        v.addGestureRecognizer(hold)
        v.addGestureRecognizer(tap)
        if entrance && !reduce { model.rotate() }
        return v
    }
    func updateUIView(_ v:SCNView,context:Context) {
        let m = context.coordinator
        m.held = onHold
        m.reduced = reduce
        m.fabric.diffuse.contents = Skins.colors[min(max(0,skin),Skins.colors.count-1)]
        if reduce { m.tilt.stop(); m.body.removeAllActions(); m.body.eulerAngles.y = -0.08; return }
        m.tilt.start { [weak m] x,y in
            m?.pivot.eulerAngles = SCNVector3(0.4+Float(y)*0.28,Float(x)*0.58,0)
        }
        if spinning && !m.looping {
            m.body.removeAllActions()
            m.body.runAction(.repeatForever(.rotateBy(x:0,y:CGFloat.pi*2,z:0,duration:1.5)),forKey:"turn")
        } else if !spinning && m.looping {
            m.body.removeAllActions()
            let end = SCNAction.rotateTo(x:0,y:-0.08,z:0,duration:0.4,usesShortestUnitArc:true)
            end.timingMode = .easeOut
            m.body.runAction(end)
        }
        m.looping = spinning
    }
    static func dismantleUIView(_ view:SCNView,coordinator:Model) {
        coordinator.tilt.stop()
        view.scene = nil
    }
}
