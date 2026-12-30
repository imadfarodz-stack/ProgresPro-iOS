import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

// Keep the bilingual artwork in the original 1000 × 630 design space, even in RTL.
enum CardArt {
    static func bitmap(_ file:String) -> UIImage? {
        guard let path = Bundle.main.path(forResource:file,ofType:"png") else { return nil }
        return UIImage(contentsOfFile:path)
    }
    static let base = bitmap("id_base")
    static let crest = bitmap("university")
    static let context = CIContext()
    static func qr(_ number:String) -> UIImage? {
        guard !number.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(number.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,let cg = context.createCGImage(output,from:output.extent) else { return nil }
        return UIImage(cgImage:cg)
    }
    static func render(_ d:Semester,_ photo:UIImage?,_ code:UIImage?,sample:Bool) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        return UIGraphicsImageRenderer(size:CGSize(width:1000,height:630),format:format).image { renderer in
            let c = renderer.cgContext
            func fill(_ rect:CGRect,_ color:Int,_ radius:CGFloat = 0) {
                UIColor(rgb:color).setFill()
                UIBezierPath(roundedRect:rect,cornerRadius:radius).fill()
            }
            func label(_ str:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ width:CGFloat,_ align:NSTextAlignment,_ ar:Bool = false) {
                guard !str.isEmpty else { return }
                let raw = str as NSString
                let face = UIFont(name:faceName(600,ar),size:size) ?? UIFont.systemFont(ofSize:size,weight:.semibold)
                let w = raw.size(withAttributes:[.font:face]).width
                let font = face.withSize(size*min(1,width/max(w,1)))
                let measure = raw.size(withAttributes:[.font:font]).width
                let offset:CGFloat = align == .right ? measure : align == .center ? measure/2 : 0
                raw.draw(at:CGPoint(x:x-offset,y:y-font.ascender),withAttributes:[.font:font,.foregroundColor:UIColor(rgb:0x10304f)])
            }
            let bounds = CGRect(x:0,y:0,width:1000,height:630)
            fill(bounds,0xf6fdfd)
            base?.draw(in:bounds)
            if d.school.localizedStandardContains("Medea") || d.schoolAr?.contains("المدية") == true {
                fill(CGRect(x:810,y:30,width:169,height:145),0xf6fdfd)
                crest?.draw(in:CGRect(x:804,y:15,width:176,height:169))
            }
            label("الجمهورية الجزائرية الديمقراطية الشعبية",500,48,29,584,.center,true)
            label("وزارة التعليم العالي والبحث العلمي",500,84,26,580,.center,true)
            label(d.schoolAr?.isEmpty == false ? d.schoolAr! : d.school,500,126,30,580,.center,true)
            label("بطاقة الطالب",500,196,47,565,.center,true)
            fill(CGRect(x:27,y:238,width:186,height:193),0xffffff,12)
            if let code {
                c.saveGState(); c.interpolationQuality = .none
                code.draw(in:CGRect(x:44,y:258,width:152,height:152)); c.restoreGState()
            } else { label("—",120,344,26,110,.center) }
            label((d.last ?? "").uppercased(),240,286,30,266,.left)
            label((d.first ?? d.name).uppercased(),240,355,30,266,.left)
            label("اللقب",709,245,22,175,.right,true)
            label(d.lastAr ?? "",709,286,31,190,.right,true)
            label("الاسم",709,316,22,175,.right,true)
            label(d.firstAr ?? d.nameAr ?? "",709,355,31,190,.right,true)
            label("الشعبة",709,390,22,450,.right,true)
            label(d.programAr?.isEmpty == false ? d.programAr! : d.program,709,428,30,460,.right,true)
            label("السنة الجامعية",709,464,22,450,.right,true)
            label(d.year,709,506,28,450,.right)
            label(code == nil ? "PROGRES PRO" : "ID  "+d.number,46,599,26,425,.left)
            label(sample ? "SAMPLE   ·   NOT VALID ID" : "PROGRES PRO  ·  STUDENT CARD",952,599,24,520,.right)
            if let photo,photo.size.width > 0,photo.size.height > 0 {
                let box = CGRect(x:765,y:225,width:192,height:277)
                let zoom = max(box.width/photo.size.width,box.height/photo.size.height)
                let w = photo.size.width*zoom,h = photo.size.height*zoom
                c.saveGState(); c.clip(to:box)
                photo.draw(in:CGRect(x:box.midX-w/2,y:box.midY-h/2,width:w,height:h))
                c.restoreGState()
            } else {
                fill(CGRect(x:818,y:290,width:86,height:86),0x8abcbf,43)
                fill(CGRect(x:790,y:386,width:142,height:90),0x8abcbf,36)
            }
        }
    }
}

struct CardSurface:View {
    let artwork:UIImage
    let width:CGFloat
    var body:some View {
        let edge = RoundedRectangle(cornerRadius:width*0.051,style:.circular)
        Image(uiImage:artwork).renderingMode(.original).resizable()
            .frame(width:width,height:width*0.63).clipShape(edge)
            .overlay(edge.strokeBorder(Color(hex:0xb5d8d8),lineWidth:1))
            .shadow(color:.black.opacity(0.17),radius:6,y:3)
    }
}

struct CardZoom {
    let artwork:UIImage
    let origin:CGRect
    let x:Double,y:Double
}

struct EnlargedCard:View {
    let card:CardZoom
    let dismiss:()->Void
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var original:CGFloat?
    @State private var open = false
    @State private var closing = false
    func light(_ full:Bool) {
        if full && original == nil { original = UIScreen.main.brightness; UIScreen.main.brightness = 1 }
        if !full,let original { UIScreen.main.brightness = original; self.original = nil }
    }
    func close() {
        guard !closing else { return }
        closing = true
        withAnimation(reduce ? nil : .timingCurve(0.26,0.66,0.23,1,duration:0.345),completionCriteria:.logicallyComplete) {
            open = false
        } completion: { dismiss() }
    }
    var body:some View {
        GeometryReader { g in
            let box = g.frame(in:.global)
            let w = min(box.height-48,(box.width-26)/0.63)
            ZStack {
                Color(hex:0x0c1511).opacity(open ? 0.95 : 0)
                CardSurface(artwork:card.artwork,width:w)
                    .rotation3DEffect(.degrees(open ? 0 : card.x),axis:(x:0,y:1,z:0))
                    .rotation3DEffect(.degrees(open ? 0 : -card.y),axis:(x:1,y:0,z:0))
                    .rotationEffect(.degrees(open ? 90 : 0))
                    .scaleEffect(open ? 1 : card.origin.width/w)
                    .position(x:open ? box.width/2 : card.origin.midX-box.minX,
                              y:open ? box.height/2 : card.origin.midY-box.minY)
            }.contentShape(Rectangle()).onTapGesture { close() }
        }.ignoresSafeArea()
        .overlay(alignment:.topTrailing) {
            Button(action:close) { Image(systemName:"xmark").frame(width:44,height:44).background(.white,in:Circle()).foregroundStyle(pine) }
                .accessibilityLabel(tr("Close","إغلاق")).padding(20).opacity(open ? 1 : 0)
        }
        .onAppear {
            light(phase == .active)
            withAnimation(reduce ? nil : .timingCurve(0.26,0.66,0.23,1,duration:0.44)) { open = true }
        }.onDisappear { light(false) }.onChange(of:phase) { light(phase == .active) }
    }
}

struct StudentCard:View {
    let d:Semester
    @Binding var zoom:CardZoom?
    @EnvironmentObject var store:Store
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("arabic") var ar = false
    @StateObject private var motion = Tilt()
    @State private var x = 0.0
    @State private var y = 0.0
    @State private var code:UIImage?
    @State private var artwork:UIImage?
    @State private var showCode = false
    @State private var frame = CGRect.zero
    func expand() {
        if let artwork, frame.width > 0 { zoom = CardZoom(artwork:artwork,origin:frame,x:x,y:y) }
    }
    func track() {
        motion.stop()
        guard !reduce,zoom == nil,phase == .active,!showCode else { x = 0; y = 0; return }
        motion.start(card:true) { a,b,_ in x = a*5.5; y = b*4.5 }
    }
    func update() {
        code = CardArt.qr(d.number)
        artwork = CardArt.render(d,store.photo,code,sample:store.preview)
    }
    func pair(_ title:String,_ value:String) -> some View {
        VStack(spacing:0) {
            Divider()
            HStack(alignment:.firstTextBaseline) {
                Text(title).foregroundStyle(muted)
                Spacer(minLength:6)
                Text(value).font(face(16,600)).multilineTextAlignment(.trailing)
            }.font(face(16)).padding(.vertical,10).frame(minHeight:48)
        }
    }
    func localized(_ value:String,_ arabic:String?) -> String {
        if ar,let arabic,!arabic.isEmpty { return arabic }
        return value
    }
    var body:some View {
        VStack(alignment:.leading,spacing:20) {
            HStack {
                Text(tr("Student card","بطاقة الطالب")).font(face(35,600)).tracking(ar ? 0 : -1.3).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                Button(action:expand) { Image(systemName:"viewfinder").font(.title2).frame(width:44,height:44).background(tileColor,in:Circle()) }
                    .foregroundStyle(ink).accessibilityLabel(tr("Expand","تكبير"))
            }
            GeometryReader { g in
                let rect = g.frame(in:.global)
                if let artwork {
                    Button(action:expand) { CardSurface(artwork:artwork,width:g.size.width) }.buttonStyle(.plain)
                        .accessibilityLabel(tr("Student card","بطاقة الطالب")).accessibilityHint(tr("Personal copy. Use your university card for identification.","استخدم بطاقة الجامعة لإثبات الهوية."))
                        .rotation3DEffect(.degrees(x),axis:(x:0,y:1,z:0))
                        .rotation3DEffect(.degrees(-y),axis:(x:1,y:0,z:0))
                        .opacity(zoom == nil ? 1 : 0)
                        .onChange(of:rect,initial:true) { frame = rect }
                        .task {
                            #if DEBUG && targetEnvironment(simulator)
                            if store.preview && previewPage == "expanded" {
                                try? await Task.sleep(for:.milliseconds(500))
                                if !Task.isCancelled { expand() }
                            }
                            #endif
                        }
                }
            }.aspectRatio(1000.0/630,contentMode:.fit)
            VStack(alignment:.leading,spacing:9) {
                Text(tr("Enrollment details","بيانات التسجيل")).font(face(16)).foregroundStyle(muted)
                VStack(spacing:0) {
                    Button { showCode = true } label: {
                        HStack {
                            Image(systemName:"square.grid.2x2").frame(width:34,height:34).background(soft,in:RoundedRectangle(cornerRadius:11))
                            Text(tr("Student QR code","رمز الطالب")).font(face(17,600))
                            Spacer()
                            Image(systemName:"chevron.forward").font(.caption)
                        }.frame(minHeight:54)
                    }.buttonStyle(.plain).disabled(code == nil)
                    pair(tr("Student ID","رقم الطالب"),d.number.isEmpty ? tr("Not provided","غير متوفر") : d.number)
                    pair(tr("Student","الطالب"),localized(d.name,d.nameAr))
                    pair(tr("University","الجامعة"),localized(d.school,d.schoolAr))
                    pair(tr("Program","الشعبة"),localized(d.program,d.programAr))
                    pair(tr("Academic year","السنة الجامعية"),d.year)
                }.padding(.horizontal,15).overlay(RoundedRectangle(cornerRadius:22).stroke(rule))
            }
        }.onAppear { update(); track() }.onDisappear { motion.stop() }
        .onChange(of:store.photo) { update() }
        .onChange(of:phase) { track() }.onChange(of:reduce) { track() }
        .onChange(of:zoom != nil) { track() }.onChange(of:showCode) { track() }
        .sheet(isPresented:$showCode) {
            if let code {
                VStack(spacing:16) {
                    Text(tr("Student QR code","رمز الطالب")).font(face(22,600))
                    Image(uiImage:code).interpolation(.none).resizable().frame(width:210,height:210).padding(32).background(.white,in:RoundedRectangle(cornerRadius:20))
                    Text(d.number).font(face(19,600))
                }.presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
            }
        }
    }
}
