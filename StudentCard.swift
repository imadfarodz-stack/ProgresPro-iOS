import SwiftUI
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

struct StudentCard:View {
    let d:Semester
    @EnvironmentObject var store:Store
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    @StateObject private var motion = Tilt()
    @State private var x = 0.0
    @State private var y = 0.0
    @State private var code:UIImage?
    @State private var expanded = false
    @State private var original:CGFloat?
    func restore() {
        if let original { UIScreen.main.brightness = original; self.original = nil }
    }
    func motionStart() {
        guard !reduce && !expanded else { return }
        motion.start { a,b in x = a*4; y = b*3 }
    }
    func card(_ width:CGFloat) -> some View {
        let scale = width/340
        return ZStack {
            Image("id_base").resizable()
            VStack(spacing:3) {
                Text("الجمهورية الجزائرية الديمقراطية الشعبية").font(.system(size:10,weight:.semibold))
                Text("وزارة التعليم العالي والبحث العلمي").font(.system(size:9))
                Text(d.schoolAr?.isEmpty == false ? (d.schoolAr ?? "") : d.school).font(.system(size:10,weight:.bold))
                Text("بطاقة الطالب").font(.system(size:17,weight:.bold))
            }.lineLimit(1).minimumScaleFactor(0.55).frame(width:210).position(x:170,y:41)
            if d.school.lowercased().contains("médéa") || d.schoolAr?.contains("المدية") == true {
                Image("university").resizable().scaledToFit().frame(width:49,height:49).position(x:305,y:34)
            }
            if let code {
                Image(uiImage:code).interpolation(.none).resizable().frame(width:53,height:53)
                    .padding(6).background(.white).position(x:42,y:125)
            }
            VStack(alignment:.trailing,spacing:4) {
                Text(d.nameAr ?? "").bold()
                Text(d.name).bold()
                Text(d.programAr?.isEmpty == false ? (d.programAr ?? "") : d.program)
                Text(d.year)
            }.font(.system(size:11)).minimumScaleFactor(0.58).lineLimit(1)
                .frame(width:160,alignment:.trailing).position(x:165,y:133)
            Group {
                if let photo = store.photo { Image(uiImage:photo).resizable().scaledToFill() }
                else { Image(systemName:"person.fill").resizable().scaledToFit().foregroundStyle(.teal.opacity(0.5)).padding(9) }
            }.frame(width:66,height:93).background(Color.white.opacity(0.6)).clipShape(RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).stroke(.teal.opacity(0.4),lineWidth:3)).position(x:292,y:128)
            HStack {
                Text(d.number)
                Spacer()
                Text("PROGRES PRO")
            }.font(.system(size:9,weight:.semibold)).frame(width:308).position(x:170,y:201)
        }.environment(\.layoutDirection,.leftToRight).foregroundStyle(pine)
        .frame(width:340,height:214).background(Color.white).clipShape(RoundedRectangle(cornerRadius:17))
        .overlay(RoundedRectangle(cornerRadius:17).stroke(.teal.opacity(0.4)))
        .scaleEffect(scale).frame(width:width,height:214*scale).shadow(color:.black.opacity(0.14),radius:6,y:4)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:22) {
            HStack {
                Text(tr("Student card","بطاقة الطالب")).font(.largeTitle.bold())
                Spacer()
                Button { expanded = true } label: { Image(systemName:"viewfinder").font(.title2) }
            }
            GeometryReader { g in
                Button { expanded = true } label: { card(g.size.width) }.buttonStyle(.plain)
                    .rotation3DEffect(.degrees(x),axis:(x:0,y:1,z:0))
                    .rotation3DEffect(.degrees(-y),axis:(x:1,y:0,z:0))
            }.aspectRatio(340.0/214,contentMode:.fit)
            Text(tr("Enrollment details","بيانات التسجيل")).font(.headline)
            Group {
                LabeledContent(tr("Student ID","رقم الطالب"),value:d.number)
                LabeledContent(tr("Student","الطالب"),value:d.name)
                LabeledContent(tr("University","الجامعة"),value:d.school)
                LabeledContent(tr("Program","التخصص"),value:d.program)
                LabeledContent(tr("Academic year","السنة الجامعية"),value:d.year)
            }.font(.subheadline)
            Text(tr("Personal copy. Use your university ID for identification.","نسخة شخصية. استخدم بطاقة الجامعة لإثبات الهوية.")).font(.footnote).foregroundStyle(.secondary)
        }.onAppear { motionStart() }.onDisappear { motion.stop(); restore() }
        .task(id:d.number) {
            guard !d.number.isEmpty else { return }
            let filter = CIFilter.qrCodeGenerator()
            filter.message = Data(d.number.utf8)
            if let img = filter.outputImage,let cg = CIContext().createCGImage(img,from:img.extent) { code = UIImage(cgImage:cg) }
        }
        .fullScreenCover(isPresented:$expanded,onDismiss:{ restore(); motionStart() }) {
            GeometryReader { g in
                ZStack {
                    Color.white.ignoresSafeArea()
                    card(min(g.size.height-48,(g.size.width-24)*340/214)).rotationEffect(.degrees(90))
                    Button { expanded = false } label: { Image(systemName:"xmark.circle.fill").font(.title) }
                        .padding().frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing)
                }.frame(width:g.size.width,height:g.size.height).clipped()
            }.onAppear {
                motion.stop()
                original = UIScreen.main.brightness
                UIScreen.main.brightness = 1
            }.onDisappear { restore() }
            .onChange(of:phase) { _,v in if v != .active { restore() } }
        }
    }
}
