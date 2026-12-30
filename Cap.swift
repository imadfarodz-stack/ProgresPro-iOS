import SwiftUI
import CoreMotion

extension UIColor {
    convenience init(rgb:Int) {
        self.init(red:CGFloat((rgb >> 16) & 255)/255,green:CGFloat((rgb >> 8) & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:1)
    }
}
extension Color {
    init(hex:Int) { self.init(uiColor:UIColor(rgb:hex)) }
    static func pair(_ day:Int,_ night:Int) -> Color {
        Color(uiColor:UIColor { UIColor(rgb:$0.userInterfaceStyle == .dark ? night : day) })
    }
}
let ink = Color.pair(0x12211d,0xedf6f1)
let paper = Color.pair(0xffffff,0x0d1412)
let muted = Color.pair(0x52695f,0xa7bdb4)
let tileColor = Color.pair(0xedf4f0,0x1b2823)
let soft = Color.pair(0xf3f6f5,0x18241f)
let deep = Color(hex:0x0f3a2e)
let rule = Color.pair(0xe1e9e5,0x2b4037)

func faceName(_ weight:Int, _ arabic:Bool) -> String {
    let suffix = [400:"Regular",500:"Medium",600:"SemiBold",700:"Bold"][weight] ?? "Regular"
    return (arabic ? "IBMPlexSansArabic-" : "ProgresInter-") + suffix
}
func face(_ size:CGFloat,_ weight:Int = 500) -> Font {
    .custom(faceName(weight,UserDefaults.standard.bool(forKey:"arabic")),size:size)
}
func step(_ t:Double) -> Double {
    let p = min(1,max(0,t))
    return p*p*(3-2*p)
}

final class Tilt: ObservableObject {
    private let motion = CMMotionManager()
    func start(card:Bool = false,_ apply:@escaping (Double,Double,Double)->Void) {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        var base: (Double,Double,Double)?
        var x = 0.0, y = 0.0, swing = 0.0, velocity = 0.0, previous = 0.0
        func wrap(_ a:Double) -> Double { atan2(sin(a),cos(a)) }
        func aim(_ a:Double,_ gain:Double) -> Double {
            min(1,max(0,abs(a)-0.009)*gain)*(a < 0 ? -1 : 1)
        }
        motion.deviceMotionUpdateInterval = 1/90
        motion.startDeviceMotionUpdates(to:.main) { sample,_ in
            guard let s = sample else { return }
            let a = s.attitude
            guard let b = base else { base = (s.gravity.x,a.pitch,a.yaw); previous = s.timestamp; return }
            let dt = min(0.033,max(0.001,s.timestamp-previous))
            previous = s.timestamp
            let tx = aim(s.gravity.x-b.0+0.85*wrap(a.yaw-b.2),card ? 1.68 : 3.65)
            let ty = aim(wrap(a.pitch-b.1),card ? 1.68 : 3.15)
            let k = 1-exp(-dt/(card ? 0.124 : 0.075))
            let dx = (tx-x)*k, dy = (ty-y)*k
            if abs(tx-x)+abs(ty-y) < 0.003 && abs(swing) < 0.15 && abs(velocity) < 1.7 { return }
            x += dx; y += dy
            if !card {
                velocity -= 245*dx+65*dy
                velocity += (-148*swing-10*velocity)*dt
                swing = max(-21,min(21,swing+velocity*dt))
            }
            apply(x,y,swing)
        }
    }
    func stop() { motion.stopDeviceMotionUpdates() }
    deinit { motion.stopDeviceMotionUpdates() }
}

enum Skins {
    static let fabric = [
        [0x60646e,0x343741,0x1d2028],[0x66b99c,0x166657,0x092d29],
        [0x608bcc,0x234370,0x101f3c],[0xc77a85,0x76213f,0x3e1022],
        [0xfaf6e7,0xe1d4b4,0x897d68],[0xaf95da,0x563887,0x2b1b50],
        [0xd7fbff,0x69accf,0x28486d],[0xffda87,0xec7a4e,0x833856]]
    static let colors = fabric.map { UIColor(rgb:$0[1]) }
    static var names:[String] {
        [tr("Graphite","غرافيت"),tr("Jade","يشمي"),tr("Oxford","كحلي"),tr("Burgundy","عنابي"),
         tr("Pearl","لؤلؤي"),tr("Amethyst","بنفسجي"),tr("Snowfall","ثلج"),tr("Sunset","غروب")]
    }
}

// The same 440 × 376 projection as Hat.java. All parts share the board's pose.
struct HatPose {
    var x = 0.0, y = 0.0, sway = 0.0, angle = 0.0, speed = 0.0, shine = 0.0
    private static let arcPoints = (0...24).map { (-cos(Double($0)*Double.pi/24),sin(Double($0)*Double.pi/24)) }
    func draw(_ c:CGContext,_ size:CGSize,_ skin:Int) {
        let scale = min(size.width/440,size.height/376)
        c.translateBy(x:(size.width-440*scale)/2,y:(size.height-376*scale)/2)
        c.scaleBy(x:scale,y:scale)
        c.setLineJoin(.round); c.setLineCap(.round)
        let color = Skins.fabric[min(max(0,skin),7)]
        let s = sin(angle), a = 0.79+x*0.39+angle, b = 0.38+y*0.17+0.068*s, r = -0.055+x*0.065-0.047*s
        let ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b), cr = cos(r), sr = sin(r)
        let axis = 202+12*(1-cos(angle))
        func point(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:x,y:y) }
        func screen(_ u:Double,_ v:Double,_ z:Double) -> CGPoint {
            let h = cb*v+sb*z, k = 1/(1-(z*cb-v*sb)/1250)
            return point(axis+k*(u*cr-h*sr),130+k*(h*cr+u*sr))
        }
        func project(_ u:Double,_ v:Double,_ z:Double) -> CGPoint { screen(ca*u-sa*z,v,sa*u+ca*z) }
        func arc(_ h:Double,_ radius:Double) -> [CGPoint] {
            Self.arcPoints.map { screen($0.0*radius,h+$0.1*6,$0.1*radius) }
        }
        func path(_ pts:[CGPoint],closed:Bool = true) -> CGPath {
            let p = CGMutablePath(); p.addLines(between:pts)
            if closed { p.closeSubpath() }
            return p
        }
        func solid(_ p:CGPath,_ rgb:Int) {
            c.addPath(p); c.setFillColor(UIColor(rgb:rgb).cgColor); c.fillPath()
        }
        func line(_ p:CGPath,_ rgb:Int,_ width:CGFloat,_ alpha:CGFloat = 1) {
            c.addPath(p); c.setStrokeColor(UIColor(rgb:rgb).withAlphaComponent(alpha).cgColor)
            c.setLineWidth(width); c.strokePath()
        }
        func tint(_ p:CGPath,_ values:[Int],_ start:CGPoint,_ end:CGPoint,_ alpha:[CGFloat] = []) {
            let colors = values.enumerated().map { UIColor(rgb:$0.element).withAlphaComponent(alpha.isEmpty ? 1 : alpha[$0.offset]).cgColor }
            guard let g = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:nil) else { return }
            c.saveGState(); c.addPath(p); c.clip()
            c.drawLinearGradient(g,start:start,end:end,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
            c.restoreGState()
        }
        let pts = (0..<8).map { j -> CGPoint in
            let i = j%4
            return project((i == 1 || i == 2) ? 127 : -127,j < 4 ? -8 : 8,i < 2 ? -127 : 127)
        }
        let depth = sin(a - .pi/4), side = cos(a - .pi/4)
        let edge = pts[1]
        func cord(_ p:CGPath) { line(p,0xb68232,8); line(p,0xffe5a2,3) }
        func tassel() {
            let u = edge.x+5*side+0.4*sway+speed*depth*9, v = 210+x*16+depth*58
            let swing = 8*side+x*16+sway+speed*depth*21
            let string = CGMutablePath()
            string.move(to:edge)
            string.addQuadCurve(to:point(u,v),control:point(edge.x+3*side+sway*0.09,(edge.y+v)*0.5))
            cord(string)
            c.saveGState(); c.translateBy(x:u,y:v); c.scaleBy(x:1+depth*0.083,y:1+depth*0.05)
            let gold = [0xc9943b,0xffdc83,0xebaf46,0xffe99a]
            for i in stride(from:-18,through:18,by:3) {
                let j = Double(i)
                line(path([point(j*0.22,0),point(swing*0.5+j*0.58,54),point(swing+j,98-abs(j)*0.18)],closed:false),gold[abs(i)%4],4)
            }
            let knot = CGMutablePath()
            knot.addEllipse(in:CGRect(x:-11,y:-11,width:22,height:22))
            knot.addRect(CGRect(x:-9,y:9,width:22,height:12))
            tint(knot,[0xb0761e,0xffedab,0xc4872a],point(-10,0),point(12,0))
            c.restoreGState()
        }
        if depth < 0 { tassel() }
        tint(path(arc(0,105)+arc(124,94).reversed()),[color[2],color[1],color[2],color[2],color[1]],point(axis-94,0),point(axis+94,0))
        solid(path(arc(110,95)+arc(124,94).reversed()),0x14171e)
        line(path(arc(112,95),closed:false),0x4d515a,1.7)
        line(path(arc(123,94),closed:false),0x080b11,4)
        solid(path([project(0,54,0)]+arc(0,105)),0x151820)
        for i in 0..<4 {
            let j = (i+1)%4
            let sidePath = path([pts[i],pts[j],pts[j+4],pts[i+4]])
            solid(sidePath,pts[j].y > pts[i].y ? 0x0a0e16 : 0x181b23)
            line(sidePath,0x090d12,4)
        }
        let board = path(Array(pts.prefix(4))), dx = x*36+s*42
        tint(board,color,point(39+dx,96-30*s),point(345+dx,196-30*s))
        line(board,0x454853,2)
        if shine > 0 && shine < 1 {
            let shift = -115+665*shine
            tint(board,[0xd3fff0,0xd3fff0,0xe4fff8,0xe4fff8,0xd3fff0],point(shift-102,80),point(shift+102,165),[0,0.05,0.26,0.067,0])
        }
        c.saveGState(); c.translateBy(x:axis,y:130); c.scaleBy(x:0.938,y:0.938); c.translateBy(x:-axis,y:-130)
        c.setLineDash(phase:0,lengths:[2.4,2.8]); line(board,0xffffff,0.8,0.25); c.restoreGState()
        if skin >= 6 {
            let count = skin == 6 ? 6 : 10
            for i in 0..<count {
                let t = Double(i)*2*Double.pi/Double(count), u = cos(t), v = sin(t)
                func stitch(_ radius:Double,_ offset:Double = 0) -> CGPoint { project(-63+radius*u+offset*v,-9,53+radius*v-offset*u) }
                line(path([stitch(skin == 6 ? 0 : 24),stitch(34)],closed:false),0xfff9ef,4)
                if skin == 6 { line(path([stitch(26,9),stitch(19),stitch(26,-9)],closed:false),0xfff9ef,4) }
            }
            if skin == 7 {
                let sun = (0..<20).map { j -> CGPoint in
                    let t = Double(j)*0.1*Double.pi
                    return project(-63+17*cos(t),-9,53+17*sin(t))
                }
                solid(path(sun),0xffedb4)
            }
        }
        if depth >= 0 { tassel() }
        let pin = project(0,-17,0), thread = CGMutablePath()
        thread.move(to:pin)
        thread.addCurve(to:edge,control1:point(pin.x+52*side,pin.y+(edge.y-pin.y)*0.33-2),control2:point(edge.x-2*side,edge.y-3))
        cord(thread)
        c.translateBy(x:pin.x,y:pin.y); c.rotate(by:-14 * .pi/180)
        tint(CGPath(ellipseIn:CGRect(x:-16,y:-10,width:32,height:20),transform:nil),[0x777b72,0x101113],point(0,-10),point(0,6))
    }
}

struct CapArt:View {
    let pose:HatPose
    var style:Int? = nil
    @AppStorage("skin") private var skin = 0
    @Environment(\.layoutDirection) private var direction
    var body:some View {
        Canvas { context,size in
            context.withCGContext { pose.draw($0,size,style ?? skin) }
        }.scaleEffect(x:direction == .rightToLeft ? -1 : 1,y:1)
    }
}

struct Cap:View {
    var spinning = false
    var entrance = false
    var tour = false
    var page = 0
    var onHold:(()->Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.layoutDirection) private var direction
    @Environment(\.scenePhase) private var phase
    @StateObject private var motion = Tilt()
    @State private var sensor = HatPose()
    @State private var birth:Date?
    @State private var glide:Date?
    @State private var tapped:Date?
    @State private var turn:Date?
    @State private var stop:Date?
    @State private var visible = false
    private func updateMotion() {
        motion.stop()
        if visible && phase == .active && !reduce {
            motion.start { x,y,sway in
                let m = direction == .rightToLeft ? -1.0 : 1.0
                sensor = HatPose(x:m*x,y:y,sway:m*sway)
            }
        } else { sensor = HatPose() }
    }
    private func draw(_ now:Date) -> some View {
        var pose = sensor, scale = 1.0, down = 0.0
        if let birth,!reduce {
            let u = min(1,max(0,now.timeIntervalSince(birth)/(tour ? 0.57 : 1.05))), decay = (1-u)*(1-u)
            scale = 1-0.91*exp(-6.3*u)*cos(6.4*u)
            down = 54*decay
            pose.x -= 1.26*cos(u*3.2 * .pi)*decay
            pose.y -= 0.8*cos(u*4.2 * .pi)*decay
            pose.sway += 30*sin(5 * .pi*u)*decay
            if tour {
                scale = 1-exp(-6*u)*cos(6.9*u)*decay
                pose = HatPose(x:-0.95*decay,sway:13*decay)
                down = 38*decay
            }
        }
        if let glide,!reduce {
            let t = min(1,max(0,now.timeIntervalSince(glide)/0.275))
            pose.angle += 0.20*sin(.pi*t)
            pose.shine = t
            down -= 7*sin(.pi*t)
        }
        if let tapped,!reduce {
            let t = min(1,max(0,now.timeIntervalSince(tapped)/0.59)), e = (1-t)*(1-t)
            pose.angle = 1.05*sin(2.12 * .pi*t)*e
            pose.sway += 17*sin(3 * .pi*t)*e
            pose.shine = t
        }
        if let turn,!reduce {
            let fraction = max(0,(stop ?? now).timeIntervalSince(turn)/1.5)
            let k = stop.map { step(now.timeIntervalSince($0)/0.46) } ?? 0
            pose.angle = 2 * .pi*(fraction+(ceil(fraction)-fraction)*k)
            pose.speed = 1-k
        }
        return CapArt(pose:pose).scaleEffect(scale).offset(y:down)
    }
    var body:some View {
        TimelineView(.animation(paused:reduce || phase != .active || (birth == nil && tapped == nil && turn == nil && glide == nil))) { t in
            draw(t.date)
        }
        .contentShape(Rectangle())
        .onTapGesture { if !reduce && tapped == nil { tapped = Date() } }
        .onLongPressGesture { onHold?() }
        .accessibilityLabel(tr("Graduation cap","قبعة التخرج"))
        .onAppear { visible = true; updateMotion(); if entrance && !reduce { birth = Date() } }
        .onDisappear { visible = false; motion.stop() }
        .onChange(of:phase) { updateMotion() }
        .onChange(of:reduce) { updateMotion() }
        .onChange(of:page) { if tour && !reduce { glide = Date() } }
        .task(id:glide) {
            if glide != nil { try? await Task.sleep(for:.milliseconds(275)); if !Task.isCancelled { glide = nil } }
        }
        .task(id:birth) {
            if birth != nil { try? await Task.sleep(for:.milliseconds(1050)); if !Task.isCancelled { birth = nil } }
        }
        .task(id:tapped) {
            if tapped != nil { try? await Task.sleep(for:.milliseconds(590)); if !Task.isCancelled { tapped = nil } }
        }
        .task(id:spinning) {
            if spinning && !reduce { turn = Date(); stop = nil }
            else if turn != nil {
                stop = Date()
                try? await Task.sleep(for:.milliseconds(470))
                if !Task.isCancelled { turn = nil; stop = nil }
            }
        }
    }
}
